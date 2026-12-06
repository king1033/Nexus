import 'dart:async';
import 'dart:io';

import 'acp_connection.dart';
import 'agy_runtime.dart';

/// The elapsed times are measured on the machine running ACP.
class AgyProbeAnswer {
  const AgyProbeAnswer(
    this.text,
    this.firstText,
    this.lastText,
    this.outputTokens,
  );

  factory AgyProbeAnswer.fromJson(Map<String, Object?> json) => AgyProbeAnswer(
    json['text'] as String,
    Duration(microseconds: json['firstTextUs'] as int),
    Duration(microseconds: json['lastTextUs'] as int),
    json['outputTokens'] as int?,
  );

  final String text;
  final Duration firstText;
  final Duration lastText;
  final int? outputTokens;

  Map<String, Object?> toJson() => {
    'text': text,
    'firstTextUs': firstText.inMicroseconds,
    'lastTextUs': lastText.inMicroseconds,
    'outputTokens': ?outputTokens,
  };
}

class AgyProbeCancelled implements Exception {
  const AgyProbeCancelled();
}

/// Runs one timed prompt in an isolated ACP session without MCP servers or
/// interactive permissions. The same probe is used on the desktop and SSH host.
Future<AgyProbeAnswer> probeAgyModel(
  AgySessionRuntime runtime, {
  required String model,
  required String system,
  required String prompt,
  required Future<void> Function(String) deleteSession,
  Future<void>? cancel,
  Duration setupTimeout = const Duration(seconds: 60),
  Duration timeout = const Duration(minutes: 3),
}) async {
  if (model.trim().isEmpty) {
    throw const AgyUnavailable('Select an Antigravity model to test');
  }
  var cancelled = false;
  var finished = false;
  AcpConnection? connection;
  Directory? directory;
  String? sessionId;
  final cancellation = cancel?.then<Never>((_) {
    cancelled = true;
    if (sessionId case final id? when !finished) {
      connection?.notify('session/cancel', {'sessionId': id});
    }
    throw const AgyProbeCancelled();
  })?..ignore();
  void checkCancelled() {
    if (cancelled) throw const AgyProbeCancelled();
  }

  Future<T> wait<T>(Future<T> work, Duration limit) =>
      (cancellation == null ? work : Future.any<T>([work, cancellation]))
          .timeout(limit);

  try {
    directory = await Directory.systemTemp.createTemp('nexus-agy-test-');
    final cwd = await directory.resolveSymbolicLinks();
    checkCancelled();
    final transport = await wait(
      runtime.start(cwd).then((transport) {
        // Process startup can complete after its deadline or cancellation.
        if (finished || cancelled) {
          transport.close();
          throw const AgyProbeCancelled();
        }
        return transport;
      }),
      setupTimeout,
    );
    final clock = Stopwatch();
    final reply = StringBuffer();
    Duration? firstText;
    Duration? lastText;
    int? streamedOutputTokens;
    final acp = connection = AcpConnection(
      transport,
      onRequest: _rejectInteraction,
      onNotification: (method, params) {
        if (!clock.isRunning ||
            method != 'session/update' ||
            params['sessionId'] != sessionId) {
          return;
        }
        switch (params['update']) {
          case {
                'sessionUpdate': 'agent_message_chunk',
                'content': {'type': 'text', 'text': final String text},
              }
              when text.isNotEmpty:
            final at = clock.elapsed;
            firstText ??= at;
            lastText = at;
            reply.write(text);
          case {'sessionUpdate': 'usage_update', 'outputTokens': final num n}
              when n.isFinite && n > 0:
            streamedOutputTokens = (streamedOutputTokens ?? 0) + n.toInt();
        }
      },
    );
    checkCancelled();
    await wait(acp.request('initialize', agyHello), setupTimeout);
    checkCancelled();
    final started = await wait(
      acp
          .request('session/new', {
            'cwd': cwd,
            'mcpServers': const [],
            if (system.isNotEmpty)
              '_meta': {
                'antigravity': {
                  'systemPrompt': {'append': system},
                },
              },
          })
          .then((started) {
            // Remember the ID for cleanup even if cancellation wins the race.
            if (started['sessionId'] case final String id when id.isNotEmpty) {
              sessionId = id;
            }
            return started;
          }),
      setupTimeout,
    );
    final id = sessionId;
    checkCancelled();
    if (id == null || started['sessionId'] != id) {
      throw const AgyUnavailable('Antigravity started no session');
    }

    final Map<String, Object?> selected;
    try {
      selected = await wait(
        acp.request('session/set_config_option', {
          'sessionId': id,
          'configId': 'model',
          'value': model,
        }),
        setupTimeout,
      );
    } on AcpError catch (error) {
      final detail = _errorText(error);
      if (error.closed || isAgySignInRequired(detail)) rethrow;
      throw AgyUnavailable(
        'Antigravity could not select model $model',
        detail: detail,
      );
    }
    checkCancelled();
    if (selected['configOptions'] case final List options) {
      for (final option in options) {
        if (option case {'id': 'model', 'currentValue': final String value}
            when value != model) {
          throw AgyUnavailable('Antigravity could not select model $model');
        }
      }
    }

    clock.start();
    final response = await wait(
      acp.request('session/prompt', {
        'sessionId': id,
        'prompt': [
          {'type': 'text', 'text': prompt},
        ],
      }),
      timeout,
    );
    clock.stop();
    checkCancelled();
    final reason = response['stopReason'];
    if (reason != 'end_turn' && reason != 'max_tokens') {
      throw const AgyUnavailable(
        'Antigravity did not complete the test prompt',
      );
    }
    final text = reply.toString();
    final first = firstText;
    final last = lastText;
    if (first == null || last == null || text.trim().isEmpty) {
      throw const AgyUnavailable('Antigravity gave no answer');
    }
    final outputTokens = switch (response['usage']) {
      {'outputTokens': final num n} when n.isFinite && n > 0 => n.toInt(),
      _ => streamedOutputTokens,
    };
    return AgyProbeAnswer(text, first, last, outputTokens);
  } on TimeoutException {
    checkCancelled();
    throw const AgyUnavailable('Antigravity model test timed out');
  } on AcpError catch (error) {
    checkCancelled();
    var detail = _errorText(error);
    if (error.closed && connection != null) {
      try {
        final exit = await connection.exited.timeout(
          const Duration(seconds: 1),
        );
        if (exit.stderr.trim().isNotEmpty) detail = exit.stderr.trim();
      } on Object {
        // Exit diagnostics are best-effort.
      }
    }
    checkCancelled();
    if (isAgySignInRequired(detail)) {
      throw const AgyUnavailable('Antigravity sign-in required', signIn: true);
    }
    throw AgyUnavailable('Antigravity model test failed', detail: detail);
  } on AgyUnavailable {
    checkCancelled();
    rethrow;
  } finally {
    finished = true;
    connection?.close();
    try {
      await connection?.exited.timeout(const Duration(seconds: 3));
    } on Object {
      // Best effort before removing the test's data.
    }
    if (sessionId case final id?) {
      try {
        await deleteSession(id);
      } on Object {
        // Session data may already be gone.
      }
    }
    try {
      await directory?.delete(recursive: true);
    } on FileSystemException {
      // The CLI may still be releasing the directory.
    }
    checkCancelled();
  }
}

Future<Object?> _rejectInteraction(
  String method,
  Map<String, Object?> params,
) async {
  if (method == 'elicitation/create') return const {'action': 'decline'};
  if (method == 'session/request_permission') {
    final options = params['options'];
    if (options is List) {
      for (final kind in ['reject_once', 'reject_always']) {
        for (final option in options) {
          if (option
              case {'kind': final String value, 'optionId': final String id}
              when value == kind) {
            return {
              'outcome': {'outcome': 'selected', 'optionId': id},
            };
          }
        }
      }
    }
    return const {
      'outcome': {'outcome': 'cancelled'},
    };
  }
  throw AcpError(-32601, 'Method not found: $method');
}

String _errorText(AcpError error) => switch (error.data) {
  final String detail when detail.isNotEmpty => '${error.message}: $detail',
  {'details': final String detail} when detail.isNotEmpty =>
    '${error.message}: $detail',
  _ => error.message,
};
