import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'acp_connection.dart';

class AgyProcessTransport implements AcpTransport {
  AgyProcessTransport(this._process, {void Function()? onExit}) {
    unawaited(_process.stdin.done.catchError((Object _) {}));
    _process.stdout
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter())
        .listen(
          _line,
          onError: (Object error) => _stderrLine('$error'),
          onDone: _stdoutDone,
        );
    _process.stderr
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter())
        .listen(
          _stderrLine,
          onError: (Object error) => _stderrLine('$error'),
          onDone: () {
            _stderrClosed = true;
            _finish();
          },
        );
    unawaited(
      _process.exitCode.then((code) {
        _code = code;
        onExit?.call();
        _finish();
      }),
    );
  }

  final Process _process;
  final StreamController<Map<String, Object?>> _messages =
      StreamController.broadcast();
  final List<String> _stderr = [];
  final Completer<AcpExit> _exit = Completer();
  int? _code;
  bool _stdoutClosed = false;
  bool _stderrClosed = false;

  @override
  Stream<Map<String, Object?>> get messages => _messages.stream;

  @override
  Future<AcpExit> get exited => _exit.future;

  void _line(String line) {
    if (line.trim().isEmpty) return;
    try {
      if (jsonDecode(line) case final Map<String, Object?> message) {
        _messages.add(message);
        return;
      }
    } on FormatException {
      // Not protocol: kept to say why it failed.
    }
    _stderrLine(line);
  }

  void _stderrLine(String line) {
    _stderr.add(line);
    if (_stderr.length > 30) _stderr.removeAt(0);
  }

  void _stdoutDone() {
    _stdoutClosed = true;
    _finish();
  }

  /// Whether it is gone, or going.
  bool get ended => _code != null || _closing;
  bool _closing = false;

  void _finish() {
    final code = _code;
    if (code == null || !_stdoutClosed || !_stderrClosed || _exit.isCompleted) {
      return;
    }
    _exit.complete(AcpExit(code, _stderr.join('\n')));
    unawaited(_messages.close());
  }

  @override
  void write(Map<String, Object?> message) {
    if (ended) return;
    try {
      _process.stdin.writeln(jsonEncode(message));
    } on StateError {
      // Closed under us: the exit follows.
    }
  }

  @override
  void close() {
    if (ended) return;
    _closing = true;
    unawaited(_process.stdin.close().catchError((_) {}));
    if (Platform.isWindows) {
      unawaited(
        Process.run('taskkill', [
          '/pid',
          '${_process.pid}',
          '/T',
          '/F',
        ]).then<void>(
          (result) {
            if (result.exitCode != 0 && _code == null) _process.kill();
          },
          onError: (Object _) {
            if (_code == null) _process.kill();
          },
        ),
      );
    } else {
      _process.kill();
      unawaited(
        _process.exitCode.timeout(
          const Duration(seconds: 2),
          onTimeout: () {
            _process.kill(ProcessSignal.sigkill);
            return -1;
          },
        ),
      );
    }
  }
}
