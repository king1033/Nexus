import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bao_agent/bao_agent.dart'
    show AgentPaths, ForeignBrief, SessionStore, newUuid;
import 'package:meta/meta.dart' show visibleForTesting;
import 'package:path/path.dart' as p;

import 'acp_connection.dart';
import 'mcp_endpoint.dart';
import 'mcp_http_server.dart';
import '../claude/claude_unavailable.dart';
import 'agy_background_log.dart';
import 'agy_compact_log.dart';
import 'agy_search_sources.dart';
import 'agy_handoff_file.dart';
import 'agy_subagent_log.dart';
import 'agy_subagent_tools.dart';
import 'agy_task_output.dart';
import 'agy_launch.dart';
import '../claude/claude_environment.dart';
import 'claude_exit.dart';
import 'control_channel.dart';
import 'acp_to_claude.dart';
import 'agy_context.dart';
import 'agy_runtime.dart';
import 'swarm_model.dart' show SwarmMemberRole, SwarmSnapshot, WorkerUsageEntry;
import 'swarm_watcher.dart' show SwarmWatcher;
import 'handoff.dart';

/// A session on Google's Antigravity CLI (`agy acp`), spoken to as Claude
/// Code is: what agy does turned into what the CLI prints (stream-json),
/// what the kernel asks into ACP. The conversation is kept as Claude Code
/// keeps its own (the session's jsonl, its tools as Claude Code's), so the
/// chat reads it back as any, and a model of another upstream goes on with
/// it; agy's own session is noted beside it (`antigravity-session`), with
/// the last message it saw: what came after, it is told as it takes the
/// conversation up again ([handoffReminder]).
///
/// agy is started on the first message, not as the conversation opens, and
/// ended once idle a while; started again, it resumes its session.
class AgyTransportCore {
  AgyTransportCore._(
    this.launch,
    this._runtime,
    this._store,
    this._environment,
    this._brainDir,
  ) {
    _mode = launch.permissionMode ?? 'default';
    _model = launch.model;
    _effort = launch.effort;
    _sdkServers = [...launch.sdkServers];
    if (_syncLine case final line?) {
      _agySession = line.session;
      _synced = line.synced;
      _handedOff = line.handedOff;
      if (line.synced case final synced? when _onChain(synced)) {
        _used = line.used;
        if (line.model == _model) _size = line.size;
      }
    }
    _running[_runningKey] = this;
  }

  /// Those open, by the conversation's session id.
  static final Map<(String, String), AgyTransportCore> _running = {};

  (String, String) get _runningKey =>
      (p.normalize(AgentPaths.from(_environment).configDir), _store.sessionId);

  /// Deletes what agy keeps of the conversation [sessionId] (Claude Code's
  /// session, kept under [configDir]), its process ended first: each
  /// session of agy's its file notes. The file itself is left to delete.
  static Future<void> forget(
    String sessionId,
    String configDir, {
    required Future<void> Function(String sessionId) deleteSession,
  }) async {
    await _running[(p.normalize(configDir), sessionId)]?.stop();
    final ids = <String>{};
    final projects = Directory('$configDir/projects');
    if (projects.existsSync()) {
      for (final project in projects.listSync().whereType<Directory>()) {
        final file = File('${project.path}/$sessionId.jsonl');
        if (!file.existsSync()) continue;
        final List<String> lines;
        try {
          lines = await file.readAsLines(
            encoding: const Utf8Codec(allowMalformed: true),
          );
        } on FileSystemException {
          continue;
        }
        for (final line in lines) {
          if (!line.contains('"$syncType"')) continue;
          try {
            if (jsonDecode(line) case {
              'type': syncType,
              'agySessionId': final String id,
            }) {
              ids.add(id);
            }
          } on FormatException {
            // Cut short: no id in it.
          }
        }
      }
    }
    for (final id in ids) {
      await deleteSession(id);
    }
  }

  /// Closes it, and waits a while for agy to be gone: its files are let
  /// go of then.
  Future<void>? _stopping;

  Future<void> stop() => _stopping ??= () async {
    final starting = _starting;
    close();
    try {
      await Future.wait([
        ..._ending,
        ..._closingEndpoints,
        if (starting != null)
          starting.then<void>((_) {}, onError: (Object _) {}),
      ]).timeout(const Duration(seconds: 5));
    } on TimeoutException {
      // Do not hang shutdown if an unresponsive process holds files.
    }
  }();

  final AgyLaunch launch;
  final AgySessionRuntime _runtime;
  final SessionStore _store;
  final Map<String, String> _environment;

  final String? _brainDir;
  late final DateTime _usageSince = _floorUtcSecond(DateTime.now());
  SwarmWatcher? _swarmWatcher;
  SwarmSnapshot? _swarm;

  static DateTime _floorUtcSecond(DateTime time) {
    final utc = time.toUtc();
    return DateTime.utc(
      utc.year,
      utc.month,
      utc.day,
      utc.hour,
      utc.minute,
      utc.second,
    );
  }

  static Future<AgyTransportCore> start(
    AgyLaunch launch, {
    required AgySessionRuntime runtime,
    String? brainDir,
    String notInstalledDetail =
        'Install it in Settings → Models → Antigravity.',
  }) async {
    if (!Directory(launch.cwd).existsSync()) {
      throw ClaudeFolderGone(launch.cwd);
    }
    if (await runtime.version() == null) {
      throw ClaudeUnavailable(
        'Antigravity is not installed',
        detail: notInstalledDetail,
      );
    }
    final base = await ClaudeEnvironment.of();
    final environment = {...base, ...ClaudeEnvironment.stateDirectory(base)};
    final id = launch.resume ?? newUuid();
    final paths = AgentPaths.from(environment);
    final file = paths.sessionFile(launch.cwd, id);
    SessionStore resume(String path) => SessionStore.resume(
      sessionId: id,
      cwd: launch.cwd,
      file: path,
      persist: launch.persist,
    );
    SessionStore? previous;
    if (launch.resume != null) {
      if (File(file).existsSync()) {
        previous = resume(file);
      } else if (paths.findSession(id) case final other?) {
        // A symlink or junction may have been used in the earlier turn.
        // Don't reuse an unrelated project's transcript just by its UUID.
        final candidate = resume(other);
        final realCwd = _realPath(launch.cwd);
        if (realCwd != null &&
            candidate.chain.any(
              (entry) => switch (entry['cwd']) {
                final String cwd => p.equals(_realPath(cwd) ?? cwd, realCwd),
                _ => false,
              },
            )) {
          previous = candidate;
        } else {
          throw const ClaudeUnavailable(
            'The Antigravity session belongs to another project',
          );
        }
      }
    }
    final store =
        previous ??
        SessionStore(
          sessionId: id,
          cwd: launch.cwd,
          file: launch.persist ? file : null,
        );
    // Booted while the user writes, for the first message to go at once.
    runtime.warm();
    return AgyTransportCore._(launch, runtime, store, environment, brainDir);
  }

  static String? _realPath(String path) {
    try {
      return p.normalize(Directory(path).resolveSymbolicLinksSync());
    } on FileSystemException {
      return null;
    }
  }

  /// What the kernel reads: asynchronous, as a process's output is.
  final StreamController<Map<String, Object?>> _out =
      StreamController.broadcast();

  Stream<Map<String, Object?>> get messages => _out.stream;

  Future<void> get exited => _out.done;

  void _emit(Map<String, Object?> message) {
    if (!_out.isClosed) {
      _out.add({...message, 'session_id': _store.sessionId});
    }
  }

  /// What this asks the kernel: tools' approvals, the edit watch's hooks,
  /// the app's MCP servers.
  late final ControlChannel _kernel = ControlChannel(_emit);

  late String _mode;
  String? _model;
  bool _selectingModel = false;
  AcpError? _modelSelectionError;
  String? _effort;
  List<String> _sdkServers = const [];

  /// The hooks the kernel has called back (`initialize`'s), by event.
  Map<String, Object?> _hooks = const {};

  // --- What the kernel says ------------------------------------------------------

  void write(Map<String, Object?> message) {
    if (_closed) return;
    switch (message['type']) {
      case 'control_request':
        unawaited(
          _control(
            message['request_id'] as String,
            (message['request'] as Map).cast<String, Object?>(),
          ),
        );
      case 'control_response':
        _kernel.receive(message);
      case 'user':
        if ((_queue.isEmpty || message['priority'] == 'now') &&
            _steer(message)) {
          return;
        }
        _queue.add((message: message, plan: _mode == 'plan'));
        _next();
    }
  }

  void _respond(String id, [Map<String, Object?> payload = const {}]) => _emit({
    'type': 'control_response',
    'response': {'subtype': 'success', 'request_id': id, 'response': payload},
  });

  void _refuse(String id, String error) => _emit({
    'type': 'control_response',
    'response': {'subtype': 'error', 'request_id': id, 'error': error},
  });

  Future<void> _control(String id, Map<String, Object?> request) async {
    switch (request['subtype']) {
      case 'initialize':
        _hooks = (request['hooks'] as Map? ?? const {}).cast<String, Object?>();
        if (request['sdkMcpServers'] case final List<Object?> servers) {
          _sdkServers = [for (final name in servers) '$name'];
        }
        _respond(id, {
          'commands': _commandList,
          'models': const [],
          'current_permission_mode': _mode,
        });
      case 'set_model':
        final previous = _model;
        _model = switch (request['model']) {
          final String model when model.isNotEmpty && model != 'default' =>
            model,
          _ => previous,
        };
        if (_model != previous) _size = null;
        _selectingModel = true;
        _modelSelectionError = null;
        try {
          await _applyOption('model', _model, strict: true);
          _respond(id);
        } on AcpError catch (error) {
          _model = previous;
          _size = null;
          _modelSelectionError = error;
          _refuse(id, error.message);
        } on TimeoutException {
          _model = previous;
          _size = null;
          const error = AcpError(
            -32000,
            'Antigravity timed out while selecting the model',
          );
          _modelSelectionError = error;
          _refuse(id, error.message);
        } finally {
          _selectingModel = false;
          _next();
        }
      case 'apply_flag_settings':
        final settings = request['settings'] as Map? ?? const {};
        if (settings['effortLevel'] case final String effort) {
          _effort = effort;
          unawaited(_applyOption('thought_level', _effort));
        }
        _respond(id);
      case 'get_settings':
        _respond(id, {
          'applied': {'model': _model, 'effort': _effort},
        });
      case 'set_permission_mode':
        _mode = request['mode'] as String? ?? _mode;
        if (_mode != 'plan') _slashPlan = false;
        _respond(id, {'mode': _mode});
      case 'interrupt':
        _respond(id);
        _interrupt();
      case 'rename_session':
        final title = '${request['title'] ?? ''}'.trim();
        if (title.isEmpty) {
          _refuse(id, 'A title is required');
          return;
        }
        _store.note({'type': 'custom-title', 'customTitle': title});
        _respond(id);
        _emit({
          'type': 'system',
          'subtype': 'session_title_changed',
          'title': title,
        });
      case 'get_context_usage':
        _respond(id, _contextUsage());
      case 'rewind_conversation':
        _respond(id, await _rewind(request));
      case 'mcp_status':
        _respond(id, {'mcpServers': const []});
      case 'cancel_async_message':
        final uuid = request['message_uuid'];
        final queued = _queue.indexWhere((m) => m.message['uuid'] == uuid);
        if (queued >= 0) {
          _queue.removeAt(queued);
          _emit({
            'type': 'command_lifecycle',
            'command_uuid': uuid,
            'state': 'cancelled',
          });
        }
        _respond(id, {'cancelled': queued >= 0});
        if (queued == 0) _drainSteerableQueued();
      default:
        _refuse(id, 'Not supported on Antigravity');
    }
  }

  // --- Turns -----------------------------------------------------------------------

  /// Messages waiting for the turn running to end (as the user would have
  /// them, or the turn not yet prompted; see [_steer]).
  final List<({Map<String, Object?> message, bool plan})> _queue = [];
  _Turn? _turn;
  bool _awaitingPlan = false;
  // A queued /plan also governs subsequent messages already in the queue.
  bool _slashPlan = false;

  void _next() {
    if (_turn != null || _selectingModel || _queue.isEmpty || _closed) return;
    final queued = _queue.removeAt(0);
    final startsPlan = queued.message['agy_start_plan'] == true;
    if (startsPlan) _slashPlan = false;
    unawaited(
      _run(
        queued.message,
        plan: !startsPlan && (queued.plan || _awaitingPlan || _slashPlan),
      ),
    );
  }

  static List<Map<String, Object?>> _contentOf(Map<String, Object?> message) =>
      ((message['message'] as Map?)?['content'] as List? ?? [])
          .whereType<Map<Object?, Object?>>()
          .map((block) => block.cast<String, Object?>())
          .toList();

  /// The user's message [uuid] kept, and told as taken up.
  void _takeUp(
    String uuid,
    List<Map<String, Object?>> content, {
    bool localOnly = false,
  }) {
    final entry = _store.append({
      'type': 'user',
      'message': {'role': 'user', 'content': content},
      'uuid': uuid,
      if (localOnly) 'agyLocalOnly': true,
    });
    _emit({
      'type': 'user',
      'message': entry['message'],
      'parent_tool_use_id': null,
      'uuid': uuid,
      'isReplay': true,
      'timestamp': entry['timestamp'],
    });
    _emit({
      'type': 'command_lifecycle',
      'command_uuid': uuid,
      'state': 'started',
    });
  }

  bool get _hasForegroundTools =>
      _turn?.calls.any((id) {
        final call = _calls[id];
        return call != null &&
            call.parent == null &&
            !call.background &&
            !call.done &&
            call.acp.running;
      }) ??
      false;

  void _drainSteerableQueued() {
    if (_queue.isEmpty || _queue.first.plan || !_steer(_queue.first.message)) {
      return;
    }
    _queue.removeAt(0);
  }

  /// Folds [message] into the turn running, where the user would have it
  /// so (`priority` next or now, as the CLI folds one in between its tool
  /// calls): agy takes a prompt sent mid-turn in, ending the one before at
  /// once, the turn going on in the new one's. Not while a question or an
  /// approval waits on the user.
  bool _steer(Map<String, Object?> message) {
    final turn = _turn;
    final connection = _connection;
    final session = _agySession;
    final priority = message['priority'];
    if (_selectingModel || _modelSelectionError != null) return false;
    if (priority != 'next' && priority != 'now') return false;
    if (priority == 'next' && _hasForegroundTools) return false;
    if (turn == null ||
        turn.cancelled ||
        turn.finishing ||
        turn.compacting ||
        turn.plan ||
        _awaitingPlan ||
        _mode == 'plan' ||
        (_acpMode != null && _acpMode != 'default') ||
        turn.prompt == null ||
        !_open ||
        connection == null ||
        session == null ||
        _asked.isNotEmpty) {
      return false;
    }
    final uuid = message['uuid'] as String? ?? newUuid();
    final content = _contentOf(message);
    if (_slashIn(content)?.name case 'compact' || 'plan') return false;
    if (_queue.any(
      (queued) => _slashIn(_contentOf(queued.message))?.name == 'plan',
    )) {
      return false;
    }
    _closeOpen();
    _takeUp(uuid, content);
    turn
      ..begun = DateTime.now()
      ..prompt = connection.request('session/prompt', {
        'sessionId': session,
        'prompt': _acpPrompt(content),
      });
    return true;
  }

  Future<void> _run(Map<String, Object?> message, {required bool plan}) async {
    final uuid = message['uuid'] as String? ?? newUuid();
    final content = _contentOf(message);
    final slash = _slashIn(content);
    final slashPlan = slash?.name == 'plan';
    final barePlan =
        slashPlan &&
        slash!.args.isEmpty &&
        !content.any((block) => block['type'] == 'image');
    if (slashPlan) {
      _slashPlan = true;
      // As with the picker this is the requested mode. Even if refused,
      // keep following prompts guarded until the user explicitly leaves it.
      _mode = 'plan';
    }
    final turn = _turn = _Turn(
      uuid,
      compacting: slash?.name == 'compact',
      plan: plan || slashPlan,
      model: _model,
    );
    _idleTimer?.cancel();
    _emit({
      'type': 'system',
      'subtype': 'init',
      'cwd': launch.cwd,
      'model': _model,
      'effort': _effort,
      'permissionMode': _mode,
      'tools': const <String>[],
    });
    _emit({
      'type': 'system',
      'subtype': 'session_state_changed',
      'state': 'running',
    });
    // What agy has not seen: the conversation as it was before this.
    final before = [..._store.chain];
    if (!barePlan) {
      await _syncCredentials(hasHistory: before.isNotEmpty);
    }
    final startsPlan = !turn.plan && message['agy_start_plan'] == true;
    final deferPlanTask = _slashPlan && turn.plan && !barePlan;
    var tookUp = false;
    if (!startsPlan && !deferPlanTask) {
      _takeUp(uuid, content, localOnly: barePlan);
      tookUp = true;
    }
    int? beforeUsed;
    int? beforeHandedOff;
    String? compactSummary;
    var compactPromptSeen = false;
    if (turn.compacting) _compactStatus('compacting');
    String? error;
    var signInRequired = false;
    String? stopReason;
    var checked = DateTime.now();
    final watchdog = Timer.periodic(checkEvery, (_) {
      final now = DateTime.now();
      // Woken from sleep: the time asleep is not agy's silence.
      final slept = now.difference(checked) > checkEvery + _sleepTolerance;
      checked = now;
      if (slept || _waiting(turn)) {
        turn.heard = now;
        return;
      }
      final limit = _hasActiveBackgroundAgents
          ? backgroundStallAfter
          : stallAfter;
      if (now.difference(turn.heard) < limit) return;
      turn.stalled = true;
      _interrupt();
      _dropConnection();
    });
    try {
      if (_modelSelectionError case final error?) throw error;
      final session = await _session();
      final connection = _connection;
      if (!barePlan) await _prepareCommandLog(session);
      if (connection == null ||
          connection.done ||
          !identical(connection, _connection)) {
        throw const AcpError(AcpError.closedCode, 'Agent stopped');
      }
      if (!turn.cancelled) await _setTurnMode(connection, session, turn);
      AgyCompactLog? checkpoint;
      if (_brainDir case final brain?
          when !turn.cancelled &&
              !barePlan &&
              _conversationId.hasMatch(session)) {
        checkpoint = await AgyCompactLog.start(brain, session);
      }
      String? transcriptFile;
      if (_brainDir case final brain?
          when !turn.cancelled &&
              !barePlan &&
              _conversationId.hasMatch(session) &&
              before.isNotEmpty &&
              before.last['uuid'] != _synced &&
              !connection.done &&
              identical(connection, _connection)) {
        transcriptFile = await writeAgyHandoffFile(
          brain,
          session,
          before,
          _synced,
        );
      }
      if (!turn.cancelled &&
          (connection.done || !identical(connection, _connection))) {
        throw const AcpError(AcpError.closedCode, 'Agent stopped');
      }
      if (turn.cancelled) {
        stopReason = 'cancelled';
      } else if (!barePlan) {
        _awaitingPlan = false;
        if (!tookUp) {
          _takeUp(uuid, content);
          tookUp = true;
        }
        final handoff = handoffReminder(
          before,
          syncedUuid: _synced,
          transcriptFile: transcriptFile,
        );
        if (handoff != null) {
          beforeHandedOff = _handedOff;
          _handedOff += agyTokens(handoff);
        }
        beforeUsed = _used;
        turn.log = checkpoint;
        turn.prompt = connection.request('session/prompt', {
          'sessionId': session,
          'prompt': _acpPrompt(content, handoff: handoff),
        });
        // Ended by one the user folded in ([_steer]): on in that one.
        while (true) {
          final prompt = turn.prompt!;
          final response = await prompt;
          while (true) {
            final pending = turn.pendingUpdate;
            if (pending == null) break;
            await pending;
          }
          _usageOf(response['usage']);
          if (!identical(prompt, turn.prompt)) continue;
          stopReason = response['stopReason'] as String?;
          break;
        }
        turn.finishing = true;
        if (stopReason == 'end_turn' && checkpoint != null) {
          compactSummary = await _readCompactSummary(
            checkpoint,
            turn,
            connection,
            session,
            // On ordinary turns, only a reported reduction justifies waiting
            // for a late flush. The reduction by itself is never proof.
            retry: turn.compacting || _lowerUsage(beforeUsed) != null,
          );
          if (!turn.compacting &&
              compactSummary != null &&
              !turn.cancelled &&
              !connection.done &&
              identical(connection, _connection)) {
            try {
              // Keep the still-open reply after the boundary for model replay.
              _recordCompaction(
                compactSummary,
                beforeUsed,
                before,
                manual: false,
              );
            } on FileSystemException {
              // Optional detection must not fail an otherwise successful reply.
            }
          }
        }
        if (turn.compacting && !turn.cancelled && stopReason != 'cancelled') {
          // An acknowledged command must not be replayed in the next handoff
          // merely because its local summary could not be verified.
          compactPromptSeen =
              stopReason == 'end_turn' &&
              !turn.cancelled &&
              !connection.done &&
              identical(connection, _connection);
          if (compactSummary == null && !turn.cancelled) {
            error = 'Antigravity did not produce a fresh compaction summary.';
          }
        }
      }
    } on TimeoutException {
      error = 'Antigravity did not finish initializing.';
    } on AgyUnavailable catch (unavailable) {
      signInRequired = unavailable.signIn;
      error = signInRequired ? launch.signInHint : '$unavailable';
    } on AcpError catch (failure) {
      error = turn.stalled
          ? 'Antigravity stopped answering, and was restarted.'
          : failure.closed && turn.cancelled
          ? null
          : _said(failure.message, failure.data);
      if (error != null && isAgySignInRequired(error)) {
        signInRequired = true;
        error = launch.signInHint;
      }
      if (failure.closed || signInRequired) _dropConnection();
    } on FileSystemException catch (failure) {
      error = failure.message;
    } finally {
      watchdog.cancel();
    }
    if (deferPlanTask && !tookUp) {
      // Keep the request in the transcript, but never replay it to Agent.
      _takeUp(uuid, content, localOnly: true);
    }
    _closeOpen();
    final interrupted = turn.cancelled || stopReason == 'cancelled';
    _settleCalls(
      interrupted: interrupted || error != null,
      failed: error != null,
    );
    if (interrupted) {
      _appendUser('[Request interrupted by user]');
    }
    if (turn.compacting) {
      if (!interrupted && error == null && compactSummary != null) {
        try {
          _recordCompaction(compactSummary, beforeUsed, before, manual: true);
        } on FileSystemException catch (failure) {
          error = 'Could not save the compaction summary: ${failure.message}';
        }
      }
      _compactStatus(null);
    } else if (!interrupted && error == null && stopReason == 'end_turn') {
      _presentPlan(turn);
    }
    if (!interrupted &&
        (error == null || compactPromptSeen) &&
        turn.prompt != null &&
        _agySession != null) {
      _synced = _store.leaf;
      _store.note({
        'type': syncType,
        'agySessionId': _agySession,
        'syncedUuid': _synced,
        'handedOff': _handedOff,
        'used': ?_used,
        'size': ?_size,
        'model': ?_model,
      });
    } else if (beforeHandedOff != null) {
      _handedOff = beforeHandedOff;
    }
    _turn = null;
    final size = _size;
    _emit({
      'type': 'result',
      'subtype': interrupted || error != null
          ? 'error_during_execution'
          : 'success',
      'is_error': error != null,
      'result': ?error,
      if (signInRequired) 'agy_error': 'sign_in_required',
      'duration_ms': DateTime.now().difference(turn.begun).inMilliseconds,
      'usage': {
        'input_tokens': barePlan
            ? 0
            : turn.inputTokens ?? (turn.compacting ? 0 : _used ?? 0),
        'output_tokens': turn.outputTokens ?? 0,
        'cache_read_input_tokens': turn.cacheRead,
        'cache_creation_input_tokens': turn.cacheWrite,
        'reasoning_tokens': turn.thought,
      },
      if (_model case final model?)
        'modelUsage': {
          model: {'contextWindow': ?size},
        },
    });
    _emit({
      'type': 'system',
      'subtype': 'session_state_changed',
      'state': 'idle',
    });
    _idleSoon();
    _next();
  }

  void _compactStatus(String? status) =>
      _emit({'type': 'system', 'subtype': 'status', 'status': status});

  Future<String?> _readCompactSummary(
    AgyCompactLog log,
    _Turn turn,
    AcpConnection connection,
    String session, {
    required bool retry,
  }) async {
    bool current() =>
        !_closed &&
        !turn.cancelled &&
        identical(_turn, turn) &&
        identical(_connection, connection) &&
        !connection.done &&
        _agySession == session;
    // The transcript can flush just after the prompt response.
    final attempts = retry ? 4 : 1;
    for (var attempt = 0; attempt < attempts && current(); attempt++) {
      if (attempt > 0) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      if (!current()) break;
      final summary = await log.summary();
      if (summary != null && current()) return summary;
    }
    return null;
  }

  int? _lowerUsage(int? beforeUsed) => switch ((beforeUsed, _used)) {
    (final before?, final after?) when after > 0 && after < before => after,
    _ => null,
  };

  void _recordCompaction(
    String summary,
    int? beforeUsed,
    List<Map<String, Object?>> before, {
    required bool manual,
  }) {
    final trigger = manual ? 'manual' : 'auto';
    int? afterUsed = manual ? null : _lowerUsage(beforeUsed);
    if (afterUsed == null && beforeUsed != null && beforeUsed > 0) {
      final usage = agyContextUsage(
        used: beforeUsed,
        size: _size ?? 0,
        brief: _toldBrief ??= _brief(),
        chain: before,
        handedOff: _handedOff,
      );
      var estimate = agyTokens(summary);
      for (final category in usage['categories'] as List) {
        if (category
            case {
              'name': final String name,
              'kind': 'used',
              'tokens': final int tokens,
            }
            when name != 'Messages') {
          estimate += tokens;
        }
      }
      if (estimate > 0 && estimate < beforeUsed) afterUsed = estimate;
    }
    final id = _store.appendCompaction({
      'trigger': trigger,
      'preTokens': ?beforeUsed,
      'postTokens': ?afterUsed,
      'contextWindow': ?_size,
    }, summary);
    _handedOff = 0;
    // The old count no longer describes the context after the checkpoint.
    _used = afterUsed;
    _emit({
      'type': 'system',
      'subtype': 'compact_boundary',
      'uuid': id,
      'compact_metadata': {
        'trigger': trigger,
        'pre_tokens': ?beforeUsed,
        'post_tokens': ?afterUsed,
        'context_window': ?_size,
      },
    });
  }

  static final _slashPattern = RegExp(r'^/([\w:-]+)(?:\s+[\s\S]*)?$');

  static bool _reminderText(String text) =>
      text.trimLeft().startsWith('<system-reminder>');

  ({int index, String name, String text, String args})? _slashIn(
    List<Map<String, Object?>> content,
  ) {
    // The kernel appends what the user typed after its synthetic blocks.
    for (var index = content.length - 1; index >= 0; index--) {
      final block = content[index];
      if (block case {'type': 'text', 'text': final String raw}) {
        final text = raw.trim();
        if (text.isEmpty || _reminderText(text)) continue;
        final name = _slashPattern.firstMatch(text)?.group(1);
        if (name == null) return null;
        if (name == 'compact' || _commandList.any((c) => c['name'] == name)) {
          return (
            index: index,
            name: name,
            text: text,
            args: text.substring(name.length + 1).trimLeft(),
          );
        }
        // A bare POSIX path or prose starting with a slash is not a command.
        return null;
      }
    }
    return null;
  }

  static Map<String, Object?>? _acpBlock(Map<String, Object?> block) =>
      switch (block) {
        {'type': 'text', 'text': final String text} => {
          'type': 'text',
          'text': text,
        },
        {
          'type': 'image',
          'source': {
            'type': 'base64',
            'media_type': final String type,
            'data': final String data,
          },
        } =>
          {'type': 'image', 'mimeType': type, 'data': data},
        _ => null,
      };

  /// ACP recognizes slash commands only before the handoff and attachments.
  List<Map<String, Object?>> _acpPrompt(
    List<Map<String, Object?>> content, {
    String? handoff,
  }) {
    final slash = _slashIn(content);
    if (slash == null) {
      return [
        if (handoff != null) {'type': 'text', 'text': handoff},
        for (final block in content) ?_acpBlock(block),
      ];
    }
    Map<String, Object?> following(String text) => {
      'type': 'text',
      'text': text.startsWith('\n') ? text : '\n$text',
    };
    return [
      if (slash.name != 'plan')
        {'type': 'text', 'text': slash.text}
      else if (slash.args.isNotEmpty)
        {
          'type': 'text',
          'text': slash.args.startsWith('/')
              ? 'Plan this request:\n${slash.args}'
              : slash.args,
        },
      if (handoff != null) following(handoff),
      for (var i = 0; i < content.length; i++)
        if (i != slash.index)
          ?switch (content[i]) {
            {'type': 'text', 'text': final String text} =>
              text.isEmpty || (slash.name == 'compact' && _reminderText(text))
                  ? null
                  : following(text),
            final block => _acpBlock(block),
          },
    ];
  }

  static String _said(String message, Object? data) => switch (data) {
    final String detail when detail.isNotEmpty => '$message: $detail',
    {'details': final String detail} when detail.isNotEmpty =>
      '$message: $detail',
    _ => message,
  };

  /// How long a turn goes without a word from agy, nothing waited on,
  /// before it is taken to hang: Google's models take a minute or two at
  /// times, retrying when busy, saying nothing meanwhile.
  @visibleForTesting
  static Duration stallAfter = const Duration(minutes: 15);

  /// How long a turn goes without any ACP or background-agent activity while
  /// background subagents or native swarm workers are active before it is
  /// taken to hang: a subagent with a large context or long output may retry
  /// across transient network drops for 20+ minutes without writing a new
  /// transcript step.
  @visibleForTesting
  static Duration backgroundStallAfter = const Duration(minutes: 45);

  /// How often a turn's silence is checked.
  @visibleForTesting
  static Duration checkEvery = const Duration(minutes: 1);

  /// A check this much later than due: the machine slept in between.
  static const _sleepTolerance = Duration(seconds: 10);

  /// How long agy has to end a turn cancelled, before its process is
  /// ended (a known fault of agy's: a cancel not heard).
  @visibleForTesting
  static Duration cancelGrace = const Duration(seconds: 15);

  /// Whether agy's silence in [turn] is a wait, not a hang: on the user
  /// (an approval), on a tool or non-daemon background command running (a long
  /// command; with no limit, as a build or tests may take long), or on one of
  /// the app's MCP servers.
  bool _waiting(_Turn turn) =>
      _asked.isNotEmpty ||
      _mcpOpen > 0 ||
      turn.calls.any((id) {
        final call = _calls[id];
        if (call == null || !call.acp.running) return false;
        // A daemon command running in the background is not waited on.
        return !(call.background &&
            call.name == 'Bash' &&
            call.acp.input['IsDaemon'] == true);
      });

  /// Whether background subagents or native swarm workers are still active
  /// while the main turn waits on them.
  bool get _hasActiveBackgroundAgents =>
      _subagentLogs.isNotEmpty || (_swarm?.hasActiveWorkers ?? false);

  void _noteBackgroundActivity() {
    _turn?.heard = DateTime.now();
  }

  void _interrupt() {
    final turn = _turn;
    if (turn == null || turn.cancelled) return;
    turn.cancelled = true;
    _stopSubagentLogs();
    for (final asked in [..._asked.values]) {
      if (!asked.isCompleted) asked.complete(null);
    }
    _asked.clear();
    if (_agySession case final session?) {
      _connection?.notify('session/cancel', {'sessionId': session});
    }
    Timer(cancelGrace, () {
      if (identical(_turn, turn)) _dropConnection();
    });
  }

  Future<Map<String, Object?>> _rewind(Map<String, Object?> request) async {
    final target = request['target_message_uuid'] as String?;
    if (target == null) return {'rewound': false, 'error': 'No message given'};
    if (_turn case final turn?) {
      if (request['interrupt_if_running'] != true) {
        return {'rewound': false, 'error': 'A turn is running'};
      }
      _interrupt();
      while (identical(_turn, turn)) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    }
    if (!_store.rewindTo(target)) {
      return {'rewound': false, 'error': 'Message not found: $target'};
    }
    // agy saw what is rewound: it starts over, told the rest.
    if (_synced != null && !_onChain(_synced!)) {
      _synced = null;
      _agySession = null;
      _handedOff = 0;
      _used = null;
      _size = null;
    }
    return {'rewound': true};
  }

  bool _onChain(String uuid) => _store.chain.any((e) => e['uuid'] == uuid);

  // --- agy -------------------------------------------------------------------------

  /// How the session is noted beside the conversation.
  static const syncType = 'antigravity-session';

  /// The last note of agy's session in the conversation's file.
  ({
    String session,
    String? synced,
    int handedOff,
    int? used,
    int? size,
    String? model,
  })?
  get _syncLine {
    for (final entry in _store.extras.reversed) {
      if (entry case {'type': syncType, 'agySessionId': final String id}) {
        return (
          session: id,
          synced: entry['syncedUuid'] as String?,
          handedOff: (entry['handedOff'] as num?)?.toInt() ?? 0,
          used: switch (entry['used']) {
            final int used when used >= 0 => used,
            _ => null,
          },
          size: switch (entry['size']) {
            final int size when size > 0 => size,
            _ => null,
          },
          model: entry['model'] is String ? entry['model'] as String : null,
        );
      }
    }
    return null;
  }

  AcpConnection? _connection;
  Future<String>? _starting;
  String? _acpMode;
  int _modeUpdates = 0;

  void _readMode(Map<String, Object?> info) {
    if (info case {'modes': {'currentModeId': final String mode}}) {
      _acpMode = mode;
    }
  }

  Future<void> _setTurnMode(
    AcpConnection connection,
    String session,
    _Turn turn,
  ) async {
    final target = turn.plan ? 'plan' : 'default';
    if (_acpMode == target || (_acpMode == null && !turn.plan)) return;
    final updates = _modeUpdates;
    try {
      await connection
          .request('session/set_mode', {'sessionId': session, 'modeId': target})
          .timeout(const Duration(seconds: 15));
    } on TimeoutException {
      if (identical(connection, _connection)) _dropConnection();
      if (turn.cancelled) return;
      throw AcpError(-32603, 'Antigravity did not confirm $target mode.');
    } on AcpError catch (error) {
      if (turn.cancelled) return;
      if (error.closed) rethrow;
      throw AcpError(
        error.code,
        'Antigravity could not enter $target mode: ${error.message}',
      );
    }
    if (!identical(connection, _connection) || connection.done) {
      if (turn.cancelled) return;
      throw const AcpError(AcpError.closedCode, 'Antigravity stopped');
    }
    if (_modeUpdates != updates && _acpMode != target) {
      if (turn.cancelled) return;
      throw AcpError(-32603, 'Antigravity did not stay in $target mode.');
    }
    _acpMode = target;
  }

  /// agy's session; the last message of the conversation it saw.
  String? _agySession;
  String? _synced;

  /// What its session was told of turns on other models, in tokens as
  /// estimated ([agyTokens]): for what fills its context to be told.
  int _handedOff = 0;

  /// The instructions and skills its session was told as it started; the
  /// user's as they are now, for one resumed.
  ForeignBrief? _toldBrief;

  /// Whether [_agySession] is open on [_connection].
  bool _open = false;

  final List<McpEndpoint> _endpoints = [];

  /// Last credential fingerprint observed by this conversation, so multiple
  /// open conversations sharing a singleton [AgyRuntime] each detect account
  /// switches independently.
  String? _credentialFingerprint;

  /// Syncs external or local credentials before a turn starts. When the
  /// active account switches mid-conversation, drops the live ACP connection,
  /// clears the previous account's session state so the next turn hands off
  /// cleanly via `session/new`, and records a masked `account_switch` divider
  /// before the new prompt.
  Future<void> _syncCredentials({required bool hasHistory}) async {
    if (_runtime case final AgyCredentialSync sync) {
      final AgyCredentialSyncResult result;
      try {
        result = await sync.syncCredentials();
      } on Object {
        return;
      }
      final prevFingerprint = _credentialFingerprint;
      final nextFingerprint = result.fingerprint;
      if (nextFingerprint != null) _credentialFingerprint = nextFingerprint;
      final fingerprintSwitched =
          prevFingerprint != null &&
          nextFingerprint != null &&
          nextFingerprint != prevFingerprint;
      final changed = result.changed || fingerprintSwitched;
      final switched = result.switched || fingerprintSwitched;
      if (!changed) return;
      if (_connection != null) _dropConnection();
      if (!switched) return;
      _agySession = null;
      _synced = null;
      if (!hasHistory) return;
      final account = result.account?.trim();
      final masked = (account == null || account.isEmpty)
          ? null
          : maskEmail(account);
      final entry = _store.append({
        'type': 'system',
        'subtype': 'account_switch',
        'kernel': 'antigravity-acp',
        'account': ?masked,
      });
      _emit({
        'type': 'system',
        'subtype': 'account_switch',
        'kernel': 'antigravity-acp',
        'account': ?masked,
        'uuid': entry['uuid'] as String? ?? newUuid(),
      });
    }
  }

  /// agy's session, on an agy started (or resumed) for it.
  Future<String> _session() {
    if (_open && _connection?.done == false && _agySession != null) {
      return Future.value(_agySession);
    }
    return _starting ??= _startSession().whenComplete(() => _starting = null);
  }

  Future<String> _startSession() async {
    _dropConnection();
    _evictIdleConnections();
    final transport = await _runtime.start(launch.cwd);
    if (_closed) {
      transport.close();
      await transport.exited;
      throw const AcpError(AcpError.closedCode, 'Antigravity stopped');
    }
    late final AcpConnection connection;
    connection = AcpConnection(
      transport,
      onRequest: (method, params) async {
        await _turn?.pendingUpdate;
        if (!identical(_connection, connection)) {
          throw const AcpError(AcpError.closedCode, 'Agent stopped');
        }
        return _agentRequest(method, params);
      },
      onNotification: (method, params) =>
          _dispatchNotification(connection, method, params),
    );
    _connection = connection;
    _liveConnections.add(this);
    _evictIdleConnections(reserve: 0);
    unawaited(
      connection.exited.then((_) {
        if (identical(_connection, connection)) _dropConnection();
      }),
    );
    try {
      await connection
          .request('initialize', agyHello)
          .timeout(const Duration(seconds: 30));
      final base = <String, Object?>{
        'cwd': launch.cwd,
        'mcpServers': await _mcpServers(),
        if (launch.directories.isNotEmpty)
          'additionalDirectories': launch.directories,
      };
      var resumed = false;
      if ((_agySession, _synced) case (final id?, final synced?)
          when _onChain(synced)) {
        try {
          final info = await connection.request('session/resume', {
            ...base,
            'sessionId': id,
          });
          if (identical(connection, _connection)) {
            _readMode(info);
            _bindCommands(id, info);
          }
          resumed = true;
        } on AcpError catch (error) {
          if (error.closed ||
              isAgySignInRequired(_said(error.message, error.data))) {
            rethrow;
          }
          // Gone (deleted, another account's): a new one, told all of it.
        }
      }
      if (!resumed) {
        _earlyCommands.clear();
        final started = await connection.request('session/new', {
          ...base,
          '_meta': {
            'antigravity': {
              'systemPrompt': {'append': _appendedPrompt()},
            },
          },
        });
        if (!identical(connection, _connection)) {
          throw const AcpError(AcpError.closedCode, 'Antigravity stopped');
        }
        final id = started['sessionId'];
        if (id is! String || id.isEmpty) {
          throw const AcpError(-32603, 'Antigravity started no session');
        }
        // A replacement session has not advertised any of the prior one's commands.
        final before = _commandList;
        if (_agySession != id) _commands = const [];
        _agySession = id;
        _synced = null;
        _handedOff = 0;
        _used = null;
        _size = null;
        _readMode(started);
        _bindCommands(id, started, before: before);
      }
      if (!identical(connection, _connection) || connection.done) {
        throw const AcpError(AcpError.closedCode, 'Antigravity stopped');
      }
      _open = true;
      _watchSwarm();
      await _applyOption('model', _model);
      await _applyOption('thought_level', _effort);
      return _agySession!;
    } on Object {
      if (identical(_connection, connection)) _dropConnection();
      rethrow;
    }
  }

  void _watchSwarm() {
    final brainDir = _brainDir;
    final session = _agySession;
    if (brainDir == null ||
        session == null ||
        !_conversationId.hasMatch(session)) {
      return;
    }
    _swarmWatcher?.dispose();
    _swarm = null;
    _swarmWatcher = SwarmWatcher(
      brainDir: brainDir,
      swarmId: session,
      activeSince: DateTime.now(),
      recordUsageSince: launch.resume != null ? _usageSince : null,
      onSnapshot: (snapshot) {
        if (_closed || _agySession != session) return;
        final hadSwarm = _swarm != null;
        _swarm = snapshot;
        if (hadSwarm || snapshot.hasActiveWorkers) {
          _noteBackgroundActivity();
        }
        _emit({
          'type': 'system',
          'subtype': 'swarm_update',
          'swarm': snapshot.toJson(),
        });
      },
      onWorkerUsage: (events) {
        if (_closed || _agySession != session) return;
        if (events.isNotEmpty) _noteBackgroundActivity();
        for (final event in events) {
          _emitSubagentUsage(
            source: 'swarm',
            convId: event.conversationId,
            agentId: 'swarm-worker:${event.memberName}',
            agentType: event.memberName,
            task: event.brief,
            fallbackModel: event.memberModel,
            usage: event.usage,
          );
        }
      },
    )..startAsync();
  }

  void _emitSubagentUsage({
    required String source,
    required String convId,
    required String agentId,
    required String? agentType,
    String? task,
    String? fallbackModel,
    required WorkerUsageEntry usage,
  }) {
    if (_closed || usage.totalTokens <= 0) return;
    final model = (usage.model != null && usage.model!.isNotEmpty)
        ? usage.model!
        : (fallbackModel != null && fallbackModel.isNotEmpty)
        ? fallbackModel
        : (_model ?? 'antigravity');
    _emit({
      'type': 'system',
      'subtype': 'agy_subagent_usage',
      'source': source,
      'conv_id': convId,
      'agent_id': agentId,
      if (agentType != null && agentType.isNotEmpty) 'agent_type': agentType,
      if (task != null && task.isNotEmpty) 'task': task,
      'step_index': usage.stepIndex,
      if (usage.time != null && usage.time!.isNotEmpty) 'at': usage.time,
      'model': model,
      'input_tokens': usage.inputTokens,
      'cache_read_tokens': usage.cacheReadTokens,
      'cache_write_tokens': usage.cacheWriteTokens,
      'output_tokens': usage.outputTokens,
      'reasoning_tokens': usage.reasoningTokens,
    });
  }

  /// What agy is told past its own prompt, as the session starts: how the
  /// chat cites code and draws Markdown, the workspace's instructions, and
  /// the user's rules, project memory and skills as Claude Code has them.
  String _appendedPrompt() => [
    launch.appendedSystemPrompt,
    if (launch.instructions case final text? when text.isNotEmpty) text,
    ?(_toldBrief = _brief(prepareAutoMemory: true)).text,
    'Notes from BaoCode, the app you run in, come in <system-reminder> '
        'tags in the user\'s messages: take them in, without mentioning '
        'them to the user. One may tell you what was said and done in this '
        'conversation with another model while you were not in it.',
  ].join('\n\n');

  ForeignBrief _brief({bool prepareAutoMemory = false}) {
    try {
      return ForeignBrief.of(
        prepareAutoMemory: prepareAutoMemory,
        environment: _environment,
        cwd: launch.cwd,
        additional: launch.directories,
        readAdditional: launch.folderInstructions,
        flagSettings: launch.flagSettings,
      );
    } on Object {
      return const ForeignBrief();
    }
  }

  Future<void> _applyOption(
    String id,
    String? value, {
    bool strict = false,
  }) async {
    final connection = _connection;
    final session = _agySession;
    if (value == null || connection == null || session == null || !_open) {
      return;
    }
    try {
      final change = connection.request('session/set_config_option', {
        'sessionId': session,
        'configId': id,
        'value': value,
      });
      await (strict ? change.timeout(const Duration(seconds: 15)) : change);
    } on AcpError {
      if (strict) rethrow;
      // Not one agy has (a level the model lacks): its own stays.
    }
  }

  /// The app's own MCP servers, served to agy over HTTP on this machine:
  /// each message to them asked of the kernel (`mcp_message`), as the
  /// CLI asks it.
  Future<List<Map<String, Object?>>> _mcpServers() async {
    if (_endpoints.isEmpty) {
      for (final name in _sdkServers) {
        final endpoint = await McpHttpServer.start(
          (message) => _mcp(name, message),
        );
        if (_closed) {
          await endpoint.close();
          throw const AcpError(AcpError.closedCode, 'Antigravity stopped');
        }
        _endpoints.add(endpoint);
      }
    }
    return [
      for (final (i, endpoint) in _endpoints.indexed)
        {
          'type': 'http',
          'name': _sdkServers[i],
          'url': '${endpoint.url}',
          'headers': [
            for (final MapEntry(:key, :value) in endpoint.headers.entries)
              {'name': key, 'value': value},
          ],
        },
    ];
  }

  Future<Map<String, Object?>?> _mcp(
    String server,
    Map<String, Object?> message,
  ) async {
    _mcpOpen++;
    try {
      final response = await _kernel.request('mcp_message', {
        'server_name': server,
        'message': message,
      }, const Duration(hours: 1));
      if (!message.containsKey('id')) return null;
      final answer = (response['mcp_response'] as Map?)
          ?.cast<String, Object?>();
      _noteMcpResult(server, message, answer);
      return answer;
    } finally {
      _mcpOpen--;
    }
  }

  /// Messages to the app's MCP servers not answered yet.
  int _mcpOpen = 0;

  /// What a tool of [server]'s answered, kept for its call to show: agy
  /// tells none of it. Its message names no call, so the first of that
  /// tool's not answered yet takes it; not one of a subagent's (another
  /// conversation of agy's), whose calls are not this session's.
  void _noteMcpResult(
    String server,
    Map<String, Object?> message,
    Map<String, Object?>? answer,
  ) {
    if (message['method'] != 'tools/call') return;
    if (answer?['result'] case final Map<Object?, Object?> result) {
      final params = message['params'] as Map? ?? const {};
      final meta = params['_meta'] as Map? ?? const {};
      final conversation = meta['antigravity.google/conversation_id'];
      if (conversation != null && conversation != _agySession) return;
      final name = 'mcp__${server}__${params['name']}';
      final call = _calls.values
          .where(
            (c) => c.told && !c.done && c.parent == null && c.mcpResult == null,
          )
          .where((c) => c.name == name)
          .firstOrNull;
      call?.mcpResult = result.cast();
    }
  }

  /// Ends agy's process: the session stays agy's, resumed on the next.
  final Set<Future<void>> _ending = {};

  void _dropConnection() {
    _commandLog = null;
    _claimedDiskTasks.clear();
    for (final watch in _taskOutputWatches.values) {
      watch.dispose();
    }
    _taskOutputWatches.clear();
    _commandLogTimer?.cancel();
    _commandLogTimer = null;
    _swarmWatcher?.dispose();
    _swarmWatcher = null;
    _swarm = null;
    final connection = _connection;
    _idleTimer?.cancel();
    _liveConnections.remove(this);
    _connection = null;
    _open = false;
    _acpMode = null;
    _earlyCommands.clear();
    _backgroundBlockTimer?.cancel();
    _backgroundBlockTimer = null;
    _stopSubagentLogs();
    _subagentParents.clear();
    if (_turn == null && connection != null) {
      _settleCalls(interrupted: true, failed: !_closed);
    }
    if (connection == null) return;
    final done = connection.exited.then<void>((_) {});
    _ending.add(done);
    unawaited(done.whenComplete(() => _ending.remove(done)));
    connection.close();
  }

  // --- Ended when idle -------------------------------------------------------------

  Timer? _idleTimer;

  static final _liveConnections = <AgyTransportCore>{};

  @visibleForTesting
  static int maxLiveProcesses = 6;

  bool get _idleEvictable =>
      _open &&
      _turn == null &&
      _asked.isEmpty &&
      _mcpOpen == 0 &&
      !_calls.values.any((call) => call.acp.running && !call.done) &&
      !(_swarm?.hasActiveWorkers ?? false) &&
      _subagentLogs.isEmpty &&
      _taskOutputWatches.isEmpty;

  void _evictIdleConnections({int reserve = 1}) {
    if (maxLiveProcesses <= 0) return;
    for (final candidate in _liveConnections.toList()) {
      if (_liveConnections.length + reserve <= maxLiveProcesses) return;
      if (!identical(candidate, this) && candidate._idleEvictable) {
        candidate._dropConnection();
      }
    }
  }

  /// How long agy is kept once a turn is over: its process is big.
  static const idleFor = Duration(minutes: 10);

  void _idleSoon() {
    if (_liveConnections.remove(this)) _liveConnections.add(this);
    _evictIdleConnections(reserve: 0);
    _idleTimer?.cancel();
    if (_connection == null) return;
    _idleTimer = Timer(idleFor, () {
      if (!_idleEvictable) {
        _idleSoon();
        return;
      }
      _dropConnection();
    });
  }

  // --- What agy asks ---------------------------------------------------------------

  final Map<String, Completer<Map<String, Object?>?>> _asked = {};

  /// Rules the user gave to allow a tool from now on ("always allow").
  final List<({String tool, String? content})> _allowed = [];

  Future<Object?> _agentRequest(
    String method,
    Map<String, Object?> params,
  ) async {
    if (method == 'elicitation/create') return _elicit(params);
    if (method != 'session/request_permission') {
      throw AcpError(-32601, 'Method not found: $method');
    }
    final options = [
      for (final option in params['options'] as List? ?? const [])
        if (option is Map) option.cast<String, Object?>(),
    ];
    String? optionOf(String kind) => options
        .where((option) => option['kind'] == kind)
        .map((option) => option['optionId'] as String?)
        .firstOrNull;
    final allow = optionOf('allow_once') ?? optionOf('allow_always');
    final reject = optionOf('reject_once') ?? optionOf('reject_always');
    Map<String, Object?> selected(String? id) => id == null
        ? const {
            'outcome': {'outcome': 'cancelled'},
          }
        : {
            'outcome': {'outcome': 'selected', 'optionId': id},
          };
    final update = (params['toolCall'] as Map?)?.cast<String, Object?>();
    // Not a tool to approve: a question (a subagent's), its options the
    // answers.
    if (update?['toolCallId'] case final String id
        when id.startsWith(
          'interaction_',
          _childPrefix.firstMatch(id)?.end ?? 0,
        )) {
      if (!_canRequestTool(id)) return selected(null);
      final labels = {
        for (final option in options)
          if (option['optionId'] case final String id)
            '${option['name'] ?? id}': id,
      };
      final question = '${update!['title'] ?? 'Choose an option.'}';
      if (_childConversation(id) == null) _closeOpen();
      final answer = await _canUseTool({
        'tool_name': 'AskUserQuestion',
        'input': {
          'questions': [
            {
              'question': question,
              'header': '',
              'options': [
                for (final label in labels.keys)
                  {'label': label, 'description': ''},
              ],
              'multiSelect': false,
            },
          ],
        },
        'tool_use_id': claudeToolId(id),
        'permission_suggestions': const [],
      });
      final picked = switch (answer?['updatedInput']) {
        {'answers': final Map<Object?, Object?> answers} => answers[question],
        _ => null,
      };
      return selected(labels[picked]);
    }
    final call = update == null ? null : _toolCall(update);
    if (call == null || !_canRequestTool(call.acp.id)) return selected(null);
    if (call.parent == null) _closeOpen();
    _tell(call);
    final allowed = await _allows(call);
    if (!allowed) return selected(reject);
    // An edit allowed: the edit watch told before it lands.
    if (call.edits && !call.preHooked) {
      call.preHooked = true;
      await _hook('PreToolUse', call);
    }
    return selected(allow);
  }

  bool _canRequestTool(String? id) {
    if (_closed || _turn?.cancelled == true) return false;
    if (_turn != null) return true;
    final conversation = id == null ? null : _childConversation(id);
    return conversation != null && _parentOfChild(conversation) != null;
  }

  /// Whether [call] may go ahead: as the mode says, else as the user does.
  Future<bool> _allows(_Call call) async {
    final input = call.input;
    if (call.edits && _planFile(call) != null) return true;
    if (_mode == 'bypassPermissions') return true;
    if (call.edits && (_mode == 'acceptEdits' || _mode == 'auto')) return true;
    if (call.acp.kind case 'read' || 'search' || 'fetch' || 'think') {
      return true;
    }
    final command = input['command'] as String?;
    for (final rule in _allowed) {
      if (rule.tool != call.name) continue;
      final content = rule.content;
      if (content == null) return true;
      if (command == null) continue;
      if (content == command) return true;
      if (content.endsWith(':*') &&
          command.startsWith(content.substring(0, content.length - 2))) {
        return true;
      }
    }
    final answer = await _canUseTool({
      'tool_name': call.name,
      'input': input,
      'tool_use_id': call.claudeId,
      'permission_suggestions': [
        if (call.name == 'Bash' && command != null)
          {
            'type': 'addRules',
            'rules': [
              {'toolName': 'Bash', 'ruleContent': command},
            ],
            'behavior': 'allow',
            'destination': 'session',
          }
        else if (call.edits)
          {'type': 'setMode', 'mode': 'acceptEdits', 'destination': 'session'},
      ],
    });
    if (answer == null || answer['behavior'] != 'allow') {
      _emit({
        'type': 'system',
        'subtype': 'permission_denied',
        'tool_use_id': call.claudeId,
        'tool_name': call.name,
      });
      if (call.edits) await _hook('PermissionDenied', call);
      return false;
    }
    for (final raw in answer['updatedPermissions'] as List? ?? const []) {
      if (raw is! Map) continue;
      switch (raw['type']) {
        case 'setMode':
          if (raw['mode'] case final String mode) {
            final changed = mode != _mode;
            _mode = mode;
            if (changed) {
              _emit({
                'type': 'system',
                'subtype': 'status',
                'permissionMode': _mode,
              });
            }
          }
        case 'addRules' || 'replaceRules' when raw['behavior'] == 'allow':
          for (final rule in raw['rules'] as List? ?? const []) {
            if (rule case {'toolName': final String tool}) {
              _allowed.add((
                tool: tool,
                content: rule['ruleContent'] as String?,
              ));
            }
          }
      }
    }
    return true;
  }

  int _requests = 0;

  /// Asks the kernel `can_use_tool` [request], as the CLI does: its answer
  /// (`behavior`, `updatedInput`, …), null for the turn cancelled first.
  Future<Map<String, Object?>?> _canUseTool(
    Map<String, Object?> request,
  ) async {
    final requestId = 'agy-perm-${++_requests}';
    final asked = _asked[requestId] = Completer();
    unawaited(
      _kernel
          .request('can_use_tool', request, const Duration(days: 1))
          .then<void>(
            (answer) {
              if (!asked.isCompleted) asked.complete(answer);
            },
            onError: (Object _) {
              if (!asked.isCompleted) asked.complete(null);
            },
          ),
    );
    final answer = await asked.future;
    _asked.remove(requestId);
    return answer;
  }

  /// A form agy asks the user to fill in (its ask_question's), put to them
  /// as Claude Code's AskUserQuestion; what they picked given back as the
  /// form has it.
  Future<Map<String, Object?>> _elicit(Map<String, Object?> params) async {
    final form = AgyQuestionForm.of(params['requestedSchema']);
    final toolId = params['toolCallId'];
    if (!_canRequestTool(toolId is String ? toolId : null)) {
      return const {'action': 'cancel'};
    }
    if (form == null) return const {'action': 'decline'};
    final call = toolId is String ? _calls[toolId] : null;
    if (toolId is! String || _childConversation(toolId) == null) _closeOpen();
    if (call != null) _tell(call);
    final answer = await _canUseTool({
      'tool_name': 'AskUserQuestion',
      'input': {'questions': form.questions},
      'tool_use_id': call?.claudeId ?? claudeToolId('ask_${_requests + 1}'),
      'permission_suggestions': const [],
    });
    if (answer == null) return const {'action': 'cancel'};
    if (answer['behavior'] != 'allow') return const {'action': 'decline'};
    final given = switch (answer['updatedInput']) {
      {'answers': final Map<Object?, Object?> answers} => answers,
      _ => const <Object?, Object?>{},
    };
    final answers = {
      for (final MapEntry(:key, :value) in given.entries) '$key': '$value',
    };
    call?.answers = answers;
    return {'action': 'accept', 'content': form.content(answers)};
  }

  /// Calls back the kernel's hooks of [event] for [call], as Claude Code
  /// does, each once the one before is answered.
  Future<void> _hook(String event, _Call call) async {
    for (final raw in _hooks[event] as List? ?? const []) {
      final matcher = (raw as Map).cast<String, Object?>();
      final pattern = matcher['matcher'] as String? ?? '';
      if (pattern.isNotEmpty &&
          !RegExp('^(?:$pattern)\$').hasMatch(call.name)) {
        continue;
      }
      for (final callback in matcher['hookCallbackIds'] as List? ?? const []) {
        try {
          await _kernel.request('hook_callback', {
            'callback_id': callback,
            'input': {
              'hook_event_name': event,
              'tool_name': call.name,
              'tool_input': call.input,
              'tool_use_id': call.claudeId,
            },
            'tool_use_id': call.claudeId,
          }, const Duration(seconds: 15));
        } on ControlError {
          // The edit goes on all the same.
        }
      }
    }
  }

  // --- What agy tells ---------------------------------------------------------------

  void _dispatchNotification(
    AcpConnection connection,
    String method,
    Map<String, Object?> params,
  ) {
    if (!identical(_connection, connection) || method != 'session/update') {
      return;
    }
    final turn = _turn;
    final previous = turn?.pendingUpdate;
    if (previous == null) {
      final work = _notification(params);
      if (turn == null || work == null) return;
      _trackUpdate(turn, work);
    } else {
      _trackUpdate(
        turn!,
        previous.then((_) async {
          if (identical(_turn, turn) && identical(_connection, connection)) {
            await _notification(params);
          }
        }),
      );
    }
  }

  void _trackUpdate(_Turn turn, Future<void> work) {
    final tracked = work.whenComplete(() {
      if (identical(turn.pendingUpdate, work)) turn.pendingUpdate = null;
    });
    turn.pendingUpdate = work;
    unawaited(tracked);
  }

  Future<void>? _notification(Map<String, Object?> params) {
    final id = params['sessionId'];
    final update = params['update'];
    if (id is! String || id.isEmpty || update is! Map<String, Object?>) {
      return null;
    }
    if (update['sessionUpdate'] == 'available_commands_update') {
      final commands = _readCommands(update);
      if (commands.isEmpty) return null;
      if (!_open) {
        // The response must bind this ID before its commands can reach the UI.
        if (_earlyCommands.containsKey(id) || _earlyCommands.length < 16) {
          _earlyCommands[id] = commands;
        }
      } else if (id == _agySession) {
        _updateCommands(commands, before: _commandList);
      }
      return null;
    }
    if (id != _agySession) return null;
    _turn?.heard = DateTime.now();
    switch (update['sessionUpdate']) {
      case 'current_mode_update' when _open:
        if ((update['currentModeId'] ?? update['modeId']) case final String mode
            when mode.isNotEmpty) {
          _acpMode = mode;
          _modeUpdates++;
          if (_turn case final turn?
              when mode != 'plan' &&
                  turn.plan &&
                  turn.prompt != null &&
                  !turn.cancelled) {
            _dropConnection();
          }
        }
      case 'agent_message_chunk':
        _chunk(_BlockKind.text, _text(update['content']));
      case 'agent_thought_chunk':
        _chunk(_BlockKind.thinking, _text(update['content']));
      case 'tool_call' || 'tool_call_update':
        final call = _toolCall(update);
        if (call == null) return null;
        if (call.parent == null) _closeOpen();
        return _progress(call);
      case 'plan':
        _closeOpen();
        _todos(update);
      case 'usage_update':
        _usageOf(update);
      case 'session_info_update':
        if (update['title'] case final String said) {
          final title = withoutReminders(said);
          // agy does not learn of renames, so it keeps sending its own title
          // on resume: only name an untitled session (matching bao_agent).
          if (title.isNotEmpty && _store.title == null) {
            _store.note({'type': 'ai-title', 'aiTitle': title});
            _emit({
              'type': 'system',
              'subtype': 'session_title_changed',
              'title': title,
              'automatic': true,
            });
          }
        }
    }
    return null;
  }

  static String _text(Object? content) => switch (content) {
    {'type': 'text', 'text': final String text} => text,
    _ => '',
  };

  int? _used;
  int? _size;

  Map<String, Object?> _contextUsage() => agyContextUsage(
    used: _used ?? 0,
    size: _size ?? launch.autocompact ?? 0,
    brief: _toldBrief ??= _brief(),
    chain: _store.chain,
    handedOff: _handedOff,
  );

  void _usageOf(Object? usage) {
    if (usage is! Map) return;
    final turn = _turn;
    final beforeUsed = _used;
    final beforeSize = _size;
    final currentModel =
        !_selectingModel && (turn == null || turn.model == _model);
    // The summarization request reports its own input, not retained context.
    if (usage['used'] case final num used
        when currentModel &&
            turn?.compacting != true &&
            (used > 0 || (used == 0 && _used == null))) {
      _used = used.toInt();
    }
    if (usage['size'] case final num size when size > 0 && currentModel) {
      _size = size.toInt();
    }
    if (_open &&
        currentModel &&
        turn?.compacting != true &&
        (_used != beforeUsed || _size != beforeSize)) {
      _emit({
        'type': 'system',
        'subtype': 'context_usage',
        'model': _model,
        'usage': _contextUsage(),
      });
    }
    // A prompt's, added up: a turn the user folded a message into is
    // told in two prompts or more (see [_steer]).
    if (turn == null) return;
    if (usage['inputTokens'] case final num input) {
      turn.inputTokens = (turn.inputTokens ?? 0) + input.toInt();
    }
    if (usage['outputTokens'] case final num output) {
      turn.outputTokens = (turn.outputTokens ?? 0) + output.toInt();
    }
    if (usage['cachedReadTokens'] case final num read) {
      turn.cacheRead += read.toInt();
    }
    if (usage['cachedWriteTokens'] case final num written) {
      turn.cacheWrite += written.toInt();
    }
    if (usage['thoughtTokens'] case final num thought) {
      turn.thought += thought.toInt();
    }
  }

  List<Map<String, Object?>> _commands = const [];
  final _earlyCommands = <String, List<Map<String, Object?>>>{};

  // Only suggest features we already support before the host reports its list.
  static const _defaultCommands = <Map<String, Object?>>[
    {
      'name': 'swarm',
      'description': 'Coordinate agents on a shared board',
      'builtin': true,
      'argumentHint': '',
    },
  ];

  late final _skillCommands = <Map<String, Object?>>[
    for (final skill in _brief().skills)
      {
        'name': skill.name,
        'description': skill.text
            .replaceFirst('- ${skill.name}: ', '')
            .replaceFirst(RegExp(r' \([^\n]*\)$'), ''),
        'builtin': false,
        'argumentHint': '',
      },
  ];

  List<Map<String, Object?>> get _commandList {
    final commands = <Object?, Map<String, Object?>>{
      for (final item in _commands.isEmpty ? _defaultCommands : _commands)
        item['name']: item,
    };
    // The adapter implements /plan, even before ACP reports other commands.
    commands['plan'] = const {
      'name': 'plan',
      'description': 'Enter Plan mode',
      'builtin': true,
      'argumentHint': '[task]',
    };
    for (final skill in _skillCommands) {
      commands.putIfAbsent(skill['name'], () => skill);
    }
    return commands.values.toList();
  }

  static List<Map<String, Object?>> _readCommands(Map<String, Object?> update) {
    final raw = update['availableCommands'];
    if (raw is! List) return const [];
    final commands = <String, Map<String, Object?>>{};
    for (final item in raw) {
      if (item case {'name': final String rawName}) {
        final name = rawName.trim().replaceFirst(RegExp(r'^/+'), '');
        if (name.isEmpty || RegExp(r'\s').hasMatch(name)) continue;
        commands.putIfAbsent(
          name,
          () => {
            'name': name,
            'description': item['description'] is String
                ? item['description']
                : '',
            'builtin': item['builtin'] == true || name == 'swarm',
            'argumentHint': switch (item['input']) {
              {'hint': final String hint} => hint,
              _ => '',
            },
          },
        );
      }
    }
    return commands.values.toList();
  }

  void _bindCommands(
    String id,
    Map<String, Object?> response, {
    List<Map<String, Object?>>? before,
  }) {
    final reported = _earlyCommands[id] ?? _readCommands(response);
    _earlyCommands.clear();
    _updateCommands(reported, before: before ?? _commandList);
  }

  void _updateCommands(
    List<Map<String, Object?>> reported, {
    required List<Map<String, Object?>> before,
  }) {
    if (reported.isNotEmpty) _commands = reported;
    final after = _commandList;
    if (jsonEncode(before) == jsonEncode(after)) return;
    _emit({'type': 'system', 'subtype': 'commands_changed', 'commands': after});
  }

  // --- Text and thoughts ----------------------------------------------------------

  _Block? _block;
  Timer? _backgroundBlockTimer;
  static const _backgroundBlockIdle = Duration(milliseconds: 1500);

  void _flushIdleBackgroundBlock() {
    _backgroundBlockTimer?.cancel();
    if (_block == null || !_calls.values.any((c) => c.background && !c.done)) {
      return;
    }
    _backgroundBlockTimer = Timer(_backgroundBlockIdle, _closeOpen);
  }

  int _messages = 0;

  String _messageId() =>
      'msg_agy_${_store.sessionId.substring(0, 8)}_'
      '${DateTime.now().microsecondsSinceEpoch}_${++_messages}';

  void _event(Map<String, Object?> event) => _emit({
    'type': 'stream_event',
    'event': event,
    'parent_tool_use_id': null,
  });

  void _chunk(_BlockKind kind, String text) {
    if (text.isEmpty) return;
    var block = _block;
    if (block == null || block.kind != kind) {
      _closeOpen();
      block = _block = _Block(kind, _messageId());
      _emit({'type': 'system', 'subtype': 'status', 'status': 'requesting'});
      _event({
        'type': 'message_start',
        'message': {'id': block.id, 'role': 'assistant', 'model': _model},
      });
      _event({
        'type': 'content_block_start',
        'index': 0,
        'content_block': kind == _BlockKind.text
            ? const {'type': 'text', 'text': ''}
            : const {'type': 'thinking', 'thinking': ''},
      });
    }
    block.text.write(text);
    _event({
      'type': 'content_block_delta',
      'index': 0,
      'delta': kind == _BlockKind.text
          ? {'type': 'text_delta', 'text': text}
          : {'type': 'thinking_delta', 'thinking': text},
    });
    _flushIdleBackgroundBlock();
  }

  /// Ends the text or thought being written: the text kept, the thought
  /// shown only (unsigned, a thought would be turned away by Anthropic's
  /// API as the conversation goes on there).
  void _closeOpen() {
    _backgroundBlockTimer?.cancel();
    _backgroundBlockTimer = null;
    final block = _block;
    if (block == null) return;
    _block = null;
    _event({'type': 'content_block_stop', 'index': 0});
    _event({'type': 'message_stop'});
    final text = '${block.text}';
    if (block.kind == _BlockKind.thinking) {
      _emit({
        'type': 'assistant',
        'message': _message(block.id, [
          {'type': 'thinking', 'thinking': text, 'signature': ''},
        ]),
        'parent_tool_use_id': null,
        'uuid': newUuid(),
      });
      return;
    }
    _assistant(block.id, [
      {'type': 'text', 'text': text},
    ]);
  }

  Map<String, Object?> _message(
    String id,
    List<Map<String, Object?>> content,
  ) => {
    'id': id,
    'type': 'message',
    'role': 'assistant',
    'model': _model ?? 'antigravity',
    'content': content,
    'stop_reason': null,
    'stop_sequence': null,
    'usage': const {'input_tokens': 0, 'output_tokens': 0},
  };

  /// An answer's block, kept and told.
  void _assistant(
    String id,
    List<Map<String, Object?>> content, {
    String? parent,
  }) {
    final message = _message(id, content);
    if (parent != null) {
      _emit({
        'type': 'assistant',
        'message': message,
        'parent_tool_use_id': parent,
        'uuid': newUuid(),
      });
      return;
    }
    final entry = _store.append({'type': 'assistant', 'message': message});
    _emit({
      'type': 'assistant',
      'message': entry['message'],
      'parent_tool_use_id': null,
      'uuid': entry['uuid'],
    });
  }

  void _appendUser(String text) => _store.append({
    'type': 'user',
    'message': {
      'role': 'user',
      'content': [
        {'type': 'text', 'text': text},
      ],
    },
  });

  // --- Tool calls -----------------------------------------------------------------

  final Map<String, _Call> _calls = {};
  final _subagentParents = <String, String>{};
  final _subagentLogs = <_Call, AgySubagentLog>{};
  static final _childPrefix = RegExp(
    r'^([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})[:/_]',
    caseSensitive: false,
  );
  static final _conversationId = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
    caseSensitive: false,
  );
  // Whole launch acknowledgements seen in the pinned CLI fixtures, not a
  // Conversation ID mentioned inside arbitrary tool output.
  static final _conversationInOutput = RegExp(
    r'^(?:(?:started subagent[ \t]+)?conversation[ _]?id[ \t]*[:=][ \t]*([0-9a-f-]{36})|subagent started \(conversationId:[ \t]*([0-9a-f-]{36})\))$',
    caseSensitive: false,
  );

  String? _childConversation(String id) {
    final conversation = _childPrefix.firstMatch(id)?.group(1)?.toLowerCase();
    return conversation == _agySession?.toLowerCase() ? null : conversation;
  }

  String? _parentOfChild(String conversation) {
    final subagent = _subagentParents[conversation];
    if (subagent != null) return subagent;
    for (final worker in _swarm?.members ?? const []) {
      if (worker.role == SwarmMemberRole.worker &&
          worker.conversationId.toLowerCase() == conversation) {
        return 'swarm-worker:${worker.name}';
      }
    }
    return null;
  }

  _Call? _toolCall(Map<String, Object?> update) {
    final id = update['toolCallId'];
    if (id is! String) return null;
    final call = _calls.putIfAbsent(id, () => _Call(AcpToolCall(id)));
    if (_childConversation(id) case final conversation?) {
      if (!call.told) {
        call.parent = _parentOfChild(conversation) ?? 'subagent:$conversation';
      }
    } else {
      _turn?.calls.add(id);
    }
    call.acp.merge(update);
    return call;
  }

  void _bindSubagent(_Call call) {
    if (call.subagentConversation != null ||
        (call.acp.name != 'invoke_subagent' &&
            call.acp.name != 'start_subagent')) {
      return;
    }
    final raw = call.acp.rawOutput;
    final structured = raw is Map
        ? raw['conversationId'] ?? raw['conversation_id']
        : null;
    final ack = _conversationInOutput.firstMatch(call.acp.output?.trim() ?? '');
    final id = structured is String
        ? structured.trim()
        : ack?.group(1) ?? ack?.group(2);
    if (id == null || !_conversationId.hasMatch(id)) return;
    final conversation = id.toLowerCase();
    if (conversation == _agySession?.toLowerCase()) return;
    final owner = _parentOfChild(conversation);
    if (owner != null && owner != call.claudeId) return;
    _subagentParents[conversation] = call.claudeId;
    call.subagentConversation = conversation;
    final brain = _brainDir;
    if (brain == null ||
        call.acp.failed ||
        _closed ||
        _turn?.cancelled == true ||
        _subagentLogs.length >= 8) {
      return;
    }
    String textOf(Object? value, String fallback) => switch (value) {
      final String s when s.trim().isNotEmpty => s.trim(),
      _ => fallback,
    };
    final description = textOf(
      call.input['description'],
      call.acp.title ?? 'Subagent',
    );
    final agentType = textOf(call.input['subagent_type'], description);
    final prompt = textOf(call.input['prompt'], description);
    _subagentLogs[call] = AgySubagentLog(
      brain,
      conversation,
      (steps, totalTokens) {
        _noteBackgroundActivity();
        _emit({
          'type': 'system',
          'subtype': 'subagent_transcript',
          'tool_use_id': call.claudeId,
          'steps': [for (final step in steps) step.toJson()],
        });
      },
      () {
        _noteBackgroundActivity();
        _subagentLogs.remove(call);
      },
      onUsage: (entries) {
        if (_closed) return;
        _noteBackgroundActivity();
        for (final entry in entries) {
          _emitSubagentUsage(
            source: 'subagent',
            convId: conversation,
            agentId: call.claudeId,
            agentType: agentType,
            task: prompt,
            usage: entry,
          );
        }
      },
    )..start();
  }

  void _stopSubagentLogs() {
    for (final watch in _subagentLogs.values) {
      watch.dispose();
    }
    _subagentLogs.clear();
  }

  /// [call] as it goes: told once it is known what it does (an edit once
  /// its change is), its result once done.
  Future<void>? _progress(_Call call) {
    if (!call.told &&
        (!call.edits || call.acp.diff != null || !call.acp.running)) {
      _tell(call);
    }
    if (call.told && !call.done && call.parent == null) {
      _bindSubagent(call);
      _reportBackground(call);
      if (_needsDiskTask(call)) _watchCommandLog();
    }
    if (!call.told || call.acp.running || call.done) return null;
    final turn = _turn;
    final connection = _connection;
    final query = _searchQuery(call);
    if (turn != null &&
        connection != null &&
        query != null &&
        call.acp.status == 'completed' &&
        (call.acp.output?.trim().isEmpty ?? true) &&
        turn.log != null &&
        !turn.cancelled &&
        turn.searchReads < 16 &&
        turn.calls.where((id) => _searchQuery(_calls[id]) == query).length ==
            1) {
      turn.searchReads++;
      return _recoverSearch(turn, connection, call, query);
    }
    _finish(call);
    return null;
  }

  String? _searchQuery(_Call? call) {
    if (call == null || call.parent != null || call.acp.name != 'search_web') {
      return null;
    }
    final input = call.acp.input;
    final query = input['query'] ?? input['Query'];
    return query is String && query.trim().isNotEmpty ? query.trim() : null;
  }

  Future<void> _recoverSearch(
    _Turn turn,
    AcpConnection connection,
    _Call call,
    String query,
  ) async {
    bool current() =>
        identical(_turn, turn) &&
        identical(_connection, connection) &&
        !_closed &&
        !turn.cancelled;
    final consumed = {...turn.consumedSearchSteps};
    final log = turn.log!;
    var result = await readAgySearchSources(log, query, consumed);
    if (result == null && current()) {
      await Future<void>.delayed(const Duration(milliseconds: 40));
      if (current()) result = await readAgySearchSources(log, query, consumed);
    }
    if (!current()) return;
    if (result != null) turn.consumedSearchSteps.add(result.step);
    _finish(call, searchSources: result?.sources);
  }

  AgyBackgroundLog? _commandLog;
  Timer? _commandLogTimer;
  bool _readingCommandLog = false;
  final _claimedDiskTasks = <String>{};
  final _taskOutputWatches = <_Call, AgyTaskOutputWatch>{};

  // Reported both as task-N and as <session>/task-N by the CLI.
  String _taskKey(String task) => task.split('/').last;
  static const _commandLogInterval = Duration(milliseconds: 600);

  Future<void> _prepareCommandLog(String session) async {
    final brain = _brainDir;
    if (brain == null || !_conversationId.hasMatch(session)) return;
    final connection = _connection;
    final reader = AgyBackgroundLog(brain, session);
    try {
      await reader.start();
    } on Exception {
      return; // History discovery must never prevent sending a prompt.
    }
    if (!_closed && identical(_connection, connection)) _commandLog = reader;
  }

  bool _isMainCommand(_Call call) =>
      call.parent == null && call.acp.name == 'run_command';

  bool _needsDiskTask(_Call call) =>
      _isMainCommand(call) &&
      call.told &&
      !call.done &&
      call.backgroundTaskId == null &&
      call.acp.status == 'in_progress';

  // Include already reported (or just finished) commands that could have
  // produced the same disk record. A foreground command alone is not proof.
  Iterable<_Call> _diskCommandPeers() => _calls.values.where(
    (call) =>
        _isMainCommand(call) &&
        (!call.done || (_turn?.calls.contains(call.acp.id) ?? false)),
  );

  void _watchCommandLog() {
    if (_commandLog == null || _closed || _commandLogTimer != null) return;
    _commandLogTimer = Timer.periodic(
      _commandLogInterval,
      (_) => _readCommandLog(),
    );
    unawaited(_readCommandLog());
  }

  Future<void> _readCommandLog() async {
    final reader = _commandLog;
    if (_closed || reader == null || _readingCommandLog) return;
    final turn = _turn;
    if (turn == null || turn.cancelled || !_calls.values.any(_needsDiskTask)) {
      _commandLogTimer?.cancel();
      _commandLogTimer = null;
      return;
    }
    final beforeRead = {
      for (final call in _diskCommandPeers())
        call: (
          command: agyBackgroundCommand(call.acp.input),
          eligible: _needsDiskTask(call),
        ),
    };
    _readingCommandLog = true;
    try {
      final found = await reader.poll();
      if (_closed ||
          turn.cancelled ||
          !identical(turn, _turn) ||
          !identical(reader, _commandLog)) {
        return;
      }
      final afterRead = _diskCommandPeers().toList();
      for (final report in found) {
        if (_claimedDiskTasks.contains(_taskKey(report.task)) ||
            found.where((entry) => entry.command == report.command).length !=
                1) {
          continue;
        }
        // Require the same unique peer at both ends of the asynchronous read.
        final before = beforeRead.entries
            .where((entry) => entry.value.command == report.command)
            .toList();
        final after = afterRead
            .where(
              (call) => agyBackgroundCommand(call.acp.input) == report.command,
            )
            .toList();
        if (before.length != 1 || after.length != 1) continue;
        final call = after.single;
        if (!before.single.value.eligible ||
            !identical(call, before.single.key) ||
            !_needsDiskTask(call)) {
          continue;
        }
        if (!call.background) {
          _detachBackground(call, command: true, task: report.task);
        }
        _bindBackgroundTask(call, report.task);
      }
    } on Exception {
      // The optional log can remain unavailable; ACP still decides the turn.
    } finally {
      _readingCommandLog = false;
    }
  }

  void _reportBackground(_Call call) {
    if (call.acp.failed || !call.acp.running) return;
    final command = call.name == 'Bash';
    final agent = call.acp.name == 'start_subagent';
    if (!command && !agent) return;
    final task = command
        ? agyBackgroundTaskId(call.acp.output, _agySession)
        : null;
    if (call.background) {
      if (task != null) _bindBackgroundTask(call, task);
      return;
    }
    if (command && task == null && call.acp.input['IsDaemon'] != true) return;
    if (agent && !_subagentParents.containsValue(call.claudeId)) return;
    _detachBackground(call, command: command, task: task);
    if (task != null) _bindBackgroundTask(call, task);
  }

  void _bindBackgroundTask(_Call call, String task) {
    if (call.backgroundTaskId != null ||
        !_claimedDiskTasks.add(_taskKey(task))) {
      return;
    }
    call.backgroundTaskId = task;
    final brain = _brainDir;
    final session = _agySession;
    if (brain == null || session == null) return;
    final read = agyTaskOutputReader(brain, session, task);
    if (read == null) return;
    final watch = AgyTaskOutputWatch(read, (text) {
      _noteBackgroundActivity();
      _emit({
        'type': 'system',
        'subtype': 'task_updated',
        'task_id': call.claudeId,
        'patch': {'agy_output': text},
      });
    });
    _taskOutputWatches[call] = watch;
    _noteBackgroundActivity();
    watch.start();
  }

  void _detachBackground(_Call call, {required bool command, String? task}) {
    call.background = true;
    _noteBackgroundActivity();
    _emit({
      'type': 'system',
      'subtype': 'task_started',
      'task_id': call.claudeId,
      'tool_use_id': call.claudeId,
      'task_type': command ? 'local_bash' : 'local_agent',
      'description': call.input['description'] ?? call.acp.title ?? call.name,
      'is_backgrounded': true,
      'stoppable': false,
    });
    if (command) {
      call.backgroundResult = true;
      _result(
        call,
        'Command running in background.',
        structured: {'backgroundTaskId': task ?? call.claudeId},
      );
    }
    _flushIdleBackgroundBlock();
    _drainSteerableQueued();
  }

  void _finishBackground(
    _Call call,
    String status, {
    String? summary,
    bool readFinalOutput = false,
  }) {
    if (!call.background) return;
    _noteBackgroundActivity();
    final notification = <String, Object?>{
      'type': 'system',
      'subtype': 'task_notification',
      'task_id': call.claudeId,
      'tool_use_id': call.claudeId,
      'status': status,
      'summary': ?summary,
    };
    if (call.backgroundResult) {
      _store.append({...notification, 'agy_background_result': true});
    }
    _emit(notification);
    if (_taskOutputWatches[call] case final watch?) {
      if (readFinalOutput) {
        unawaited(
          watch.finish().whenComplete(() => _taskOutputWatches.remove(call)),
        );
      } else {
        _taskOutputWatches.remove(call);
        watch.dispose();
      }
    }
  }

  void _tell(_Call call) {
    if (call.told) return;
    final use = claudeToolUse(call.acp, servers: _sdkServers);
    call
      ..told = true
      ..name = use.name
      ..input = use.input;
    final toolKey = call.parent == null
        ? null
        : agySubagentToolKey(call.acp.name ?? '', call.acp.input);
    _assistant(_messageId(), [
      {
        'type': 'tool_use',
        'id': call.claudeId,
        'name': use.name,
        'input': use.input,
        'agy_tool_key': ?toolKey,
      },
    ], parent: call.parent);
  }

  String? _planFile(_Call call) {
    final root = _brainDir;
    final session = _agySession;
    final path = call.acp.path ?? call.acp.diff?.path;
    if (root == null ||
        session == null ||
        !_conversationId.hasMatch(session) ||
        path == null ||
        !p.isAbsolute(path) ||
        call.parent != null ||
        (call.name != 'Write' && call.name != 'Edit')) {
      return null;
    }
    final target = p.normalize(path);
    final name = p.basename(target).toLowerCase();
    if (name == 'task.md' ||
        name == 'walkthrough.md' ||
        !name.endsWith('.md')) {
      return null;
    }
    final metadata = call.acp.input['ArtifactMetadata'];
    if (name != 'implementation_plan.md' &&
        !(metadata is Map && metadata['RequestFeedback'] == true)) {
      return null;
    }
    final dir = p.normalize(p.join(root, session));
    if (!p.equals(p.dirname(target), dir)) return null;
    final resolvedRoot = _realPath(root);
    final resolvedDir = _realPath(dir);
    if (resolvedRoot == null ||
        resolvedDir == null ||
        !p.equals(p.join(resolvedRoot, session), resolvedDir)) {
      return null;
    }
    if (call.acp.diff case final diff?
        when !p.equals(p.normalize(diff.path), target)) {
      return null;
    }
    if (FileSystemEntity.typeSync(target, followLinks: false) ==
        FileSystemEntityType.link) {
      return null;
    }
    return target;
  }

  static const _planPresented =
      'Your plan is now shown to the user, who will start it or say what '
      'should change in their next message. End your turn here without '
      'repeating the plan: do not start implementing it, and do not call '
      'ExitPlanMode again. Approval does not go through this tool: the user '
      'starts the plan in the app, and their message then tells you plan '
      'mode is over.';

  void _presentPlan(_Turn turn) {
    final artifact = turn.planArtifact;
    if (artifact == null) return;
    final path = _planFile(artifact);
    if (path == null) return;
    final file = File(path);
    String text;
    try {
      if (file.lengthSync() > 256 * 1024) return;
      text = file.readAsStringSync();
    } on FileSystemException {
      return;
    } on FormatException {
      return;
    }
    if (text.trim().isEmpty) return;
    _awaitingPlan = true;
    final call = _Call(AcpToolCall('exit_plan_${newUuid()}'));
    _assistant(_messageId(), [
      {
        'type': 'tool_use',
        'id': call.claudeId,
        'name': 'ExitPlanMode',
        'input': {'planFilePath': path, 'plan': text},
      },
    ]);
    _result(call, _planPresented, isError: true);
  }

  void _finish(_Call call, {String? searchSources}) {
    call.done = true;
    if (_turn case final turn?
        when turn.plan &&
            turn.prompt != null &&
            call.acp.status == 'completed' &&
            _planFile(call) != null) {
      turn.planArtifact = call;
    }
    if (call.acp.failed) {
      _subagentLogs.remove(call)?.dispose();
    } else {
      _subagentLogs[call]?.parentCompleted();
    }
    String? fileText;
    final diff = call.edits ? call.acp.diff : null;
    if (diff != null) {
      try {
        fileText = File(diff.path).readAsStringSync();
      } on Object {
        // Gone, or not text: the patch numbered from its start.
      }
    }
    final result = claudeToolResult(
      call.acp,
      call.name,
      fileText: fileText,
      answers: call.answers,
      mcpResult: call.mcpResult,
    );
    if (!call.backgroundResult) {
      _result(
        call,
        searchSources ?? result.content,
        isError: result.isError,
        structured: result.structured,
      );
    }
    _finishBackground(
      call,
      result.isError ? 'failed' : 'completed',
      summary: result.content is String ? result.content as String : null,
      readFinalOutput: true,
    );
    if (call.edits) {
      unawaited(
        _hook(call.acp.failed ? 'PostToolUseFailure' : 'PostToolUse', call),
      );
    }
    if (call.parent == null) _drainSteerableQueued();
  }

  /// [content] is text, or Claude's blocks (an MCP tool's image).
  void _result(
    _Call call,
    Object content, {
    bool isError = false,
    Map<String, Object?>? structured,
  }) {
    final message = {
      'role': 'user',
      'content': [
        {
          'type': 'tool_result',
          'tool_use_id': call.claudeId,
          'content': content,
          if (isError) 'is_error': true,
        },
      ],
    };
    if (call.parent case final parent?) {
      _emit({
        'type': 'user',
        'message': message,
        'parent_tool_use_id': parent,
        'uuid': newUuid(),
        'tool_use_result': ?structured,
      });
      return;
    }
    final entry = _store.append({
      'type': 'user',
      'message': message,
      'toolUseResult': ?structured,
      'agySubagentConversationId': ?call.subagentConversation,
    });
    _emit({
      'type': 'user',
      'message': entry['message'],
      'parent_tool_use_id': null,
      'uuid': entry['uuid'],
      'tool_use_result': ?structured,
    });
  }

  /// The turn is over: the calls told and not done are answered, for the
  /// conversation to stay whole (each call its result); [interrupted], as
  /// stopped.
  void _settleCalls({required bool interrupted, bool failed = false}) {
    for (final call in _calls.values) {
      if (!call.told || call.done) continue;
      if (!interrupted && call.acp.running) continue;
      call.done = true;
      if (!call.backgroundResult) {
        _result(
          call,
          failed
              ? 'Antigravity stopped before this tool call finished.'
              : interrupted
              ? 'The user interrupted this tool call.'
              : call.acp.output ?? '(no output)',
          isError: interrupted,
        );
      }
      _finishBackground(
        call,
        failed
            ? 'failed'
            : interrupted
            ? 'stopped'
            : 'completed',
      );
    }
    if (interrupted) {
      _stopSubagentLogs();
      _calls.clear();
    }
  }

  int _plans = 0;

  void _todos(Map<String, Object?> update) {
    final call = _Call(AcpToolCall('plan_${++_plans}'))
      ..told = true
      ..done = true
      ..name = 'TodoWrite'
      ..input = claudeTodos(update);
    _assistant(_messageId(), [
      {
        'type': 'tool_use',
        'id': call.claudeId,
        'name': call.name,
        'input': call.input,
      },
    ]);
    _result(
      call,
      'Todos have been modified successfully.',
      structured: {'newTodos': call.input['todos']},
    );
  }

  // --- Closing --------------------------------------------------------------------

  bool _closed = false;
  List<Future<void>> _closingEndpoints = const [];

  void close() {
    if (_closed) return;
    _closed = true;
    if (identical(_running[_runningKey], this)) {
      _running.remove(_runningKey);
    }
    _idleTimer?.cancel();
    _interrupt();
    _dropConnection();
    _kernel.failAll('Antigravity stopped');
    _closingEndpoints = [
      for (final endpoint in _endpoints)
        endpoint.close().catchError((Object _) {}),
    ];
    _endpoints.clear();
    if (_out.isClosed) return;
    _out
      ..add(ClaudeExit.message(0, ''))
      ..close();
  }
}

class _Turn {
  _Turn(this.uuid, {required this.compacting, required this.plan, this.model});

  final String uuid;
  final String? model;
  final bool compacting;
  final bool plan;
  _Call? planArtifact;

  /// When its last message was taken up (one folded in, see
  /// AgyTransportCore._steer): the kernel's turn from there.
  DateTime begun = DateTime.now();
  DateTime heard = DateTime.now();
  bool cancelled = false;
  bool stalled = false;
  bool finishing = false;

  /// The prompt it waits on: the last sent.
  Future<Map<String, Object?>>? prompt;
  AgyCompactLog? log;
  Future<void>? pendingUpdate;
  int searchReads = 0;
  final consumedSearchSteps = <int>{};

  /// The tool calls agy made in it, by id.
  final Set<String> calls = {};
  int? inputTokens;
  int? outputTokens;
  int cacheRead = 0;
  int cacheWrite = 0;
  int thought = 0;
}

enum _BlockKind { text, thinking }

class _Block {
  _Block(this.kind, this.id);

  final _BlockKind kind;
  final String id;
  final StringBuffer text = StringBuffer();
}

/// A tool call of agy's, and what it was told as.
class _Call {
  _Call(this.acp) : claudeId = claudeToolId(acp.id);

  final AcpToolCall acp;
  final String claudeId;

  /// Told as a tool_use; answered with its result.
  bool told = false;
  bool done = false;
  bool background = false;
  bool backgroundResult = false;
  String? backgroundTaskId;
  String? subagentConversation;
  bool preHooked = false;
  String name = '';
  String? parent;
  Map<String, Object?> input = const {};

  /// For a question asked: what the user answered, by the question.
  Map<String, String>? answers;

  /// For a tool of the app's MCP servers: what it answered (`result`).
  Map<String, Object?>? mcpResult;

  /// Whether it changes a file.
  bool get edits => acp.kind == 'edit' || name == 'Edit' || name == 'Write';
}
