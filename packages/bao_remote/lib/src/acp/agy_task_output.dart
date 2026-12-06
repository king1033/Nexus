import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'agy_brain_files.dart';

final _sessionId = RegExp(
  r'^[a-fA-F0-9]{8}(?:-[a-fA-F0-9]{4}){3}-[a-fA-F0-9]{12}$',
);
final _taskName = RegExp(r'^task-[0-9]{1,20}$');
final _terminalEscape = RegExp(
  r'\x1b(?:\[[0-?]*[ -/]*[@-~]|\][^\x07\x1b]*(?:\x07|\x1b\\))',
);
final _control = RegExp(r'[\x00-\x08\x0b-\x0c\x0e-\x1f\x7f-\x9f]');

/// Reads only the canonical tool output for this pair of CLI IDs. The
/// transcript's optional `file:` URL is never consulted or sent to the UI.
Future<String?> Function()? agyTaskOutputReader(
  String brain,
  String session,
  String task,
) {
  final prefix = '$session/';
  final name = task.startsWith(prefix) ? task.substring(prefix.length) : task;
  if (!_sessionId.hasMatch(session) || !_taskName.hasMatch(name)) return null;
  return () => Isolate.run(() => _readTail(brain, session, name));
}

/// At most 32 KiB, even if the process is continuously appending.
String? _readTail(String brain, String session, String name) {
  const limit = 32 * 1024;
  try {
    final file = resolveCanonicalAgyBrainFile(brain, [
      session,
      '.system_generated',
      'tasks',
      '$name.log',
    ]);
    if (file == null) return null;
    final input = file.openSync();
    try {
      final length = input.lengthSync();
      final start = length > limit ? length - limit : 0;
      input.setPositionSync(start);
      final data = input.readSync(length - start);
      var first = 0;
      if (start > 0) {
        final newline = data.indexOf(0x0a);
        if (newline >= 0 && newline < data.length - 1) {
          first = newline + 1;
        } else {
          while (first < data.length && (data[first] & 0xc0) == 0x80) {
            first++;
          }
        }
      }
      final text = utf8.decode(data.sublist(first), allowMalformed: true);
      // This is a read-only text log, not a terminal control channel.
      return text
          .replaceAll(_terminalEscape, '')
          .replaceAll(_control, '')
          .replaceAll('\r\n', '\n')
          .replaceAll('\r', '\n');
    } finally {
      input.closeSync();
    }
  } on FileSystemException {
    return null;
  }
}

/// One read in flight, changed snapshots only, with one last read on normal
/// completion. An old read cannot publish after disconnect/dispose.
class AgyTaskOutputWatch {
  AgyTaskOutputWatch(this._read, this.onOutput);

  final Future<String?> Function() _read;
  final void Function(String) onOutput;
  static const _interval = Duration(seconds: 1);
  Timer? _timer;
  Future<void>? _reading;
  String? _last;
  bool _closed = false;

  void start() {
    if (_closed) return;
    unawaited(_poll());
    _timer = Timer.periodic(_interval, (_) => unawaited(_poll()));
  }

  Future<void> _poll() =>
      _reading ??= _readOnce().whenComplete(() => _reading = null);

  Future<void> _readOnce() async {
    try {
      final text = await _read();
      if (!_closed && text != null && text != _last) {
        _last = text;
        onOutput(text);
      }
    } on Exception {
      // Optional CLI output must not affect the command or connection state.
    }
  }

  Future<void> finish() async {
    _timer?.cancel();
    await _reading;
    if (!_closed) await _poll();
    dispose();
  }

  void dispose() {
    _closed = true;
    _timer?.cancel();
  }
}
