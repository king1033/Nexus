import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:path/path.dart' as p;

import 'agy_brain_files.dart';

final _taskId = RegExp(
  r'^\s*(?:Tool is running as a )?background task with task id:[ \t]*([A-Za-z0-9._/-]{1,128})[ \t]*\r?$',
  caseSensitive: false,
  multiLine: true,
);
final _taskName = RegExp(r'^[A-Za-z0-9_-][A-Za-z0-9._-]*$');

String? agyBackgroundTaskId(String? output, String? session) {
  final id = _taskId.firstMatch(output ?? '')?.group(1);
  if (id == null) return null;
  final parts = id.split('/');
  if (parts.length > 2 || !_taskName.hasMatch(parts.last)) return null;
  if (parts.length == 2 && parts.first != session) return null;
  return id;
}

String? agyBackgroundCommand(Map args) {
  final raw = args['CommandLine'] ?? args['command'];
  if (raw is! String) return null;
  final command = raw.trim();
  return command.isEmpty ? null : command;
}

/// Only consumes records appended to this session's main Antigravity log
/// after the prompt begins. No log paths or commands in records are opened.
class AgyBackgroundLog {
  AgyBackgroundLog(String brainDir, String session)
    : _brainDir = brainDir,
      _session = session,
      _path = p.join(
        brainDir,
        session,
        '.system_generated',
        'logs',
        'transcript.jsonl',
      );

  final String _brainDir;
  final String _session;
  final String _path;
  int _offset = 0;
  String? _source;
  bool _skipPartial = false;
  List<int> _previous = const [];
  List<String?> _pending = const [];

  static const _limit = 256 * 1024;
  static const _checkpointBytes = 32;

  Future<void> start() => Isolate.run(_baseline).then(_adopt);

  Future<List<({String command, String task})>> poll() async {
    final (next, found) = await Isolate.run(_poll);
    _adopt(next);
    return found;
  }

  void _adopt(AgyBackgroundLog next) {
    _offset = next._offset;
    _source = next._source;
    _skipPartial = next._skipPartial;
    _previous = next._previous;
    _pending = next._pending;
  }

  AgyBackgroundLog _baseline() {
    final file = resolveAgyBrainFile(_brainDir, _path);
    if (file == null) return this;
    try {
      final input = file.openSync();
      try {
        _rebase(file, input, input.lengthSync());
      } finally {
        input.closeSync();
      }
    } on FileSystemException {
      // Disappeared while opening. A later poll can pick up a new file.
    }
    return this;
  }

  (AgyBackgroundLog, List<({String command, String task})>) _poll() {
    final file = resolveAgyBrainFile(_brainDir, _path);
    if (file == null) return (this, const []);
    try {
      final input = file.openSync();
      try {
        final size = input.lengthSync();
        // An uncertain rewrite cannot establish a live association.
        if (_changed(file, input, size) || size - _offset > _limit) {
          _rebase(file, input, size);
          return (this, const []);
        }
        _source = file.path;
        if (size <= _offset) return (this, const []);
        input.setPositionSync(_offset);
        final bytes = input.readSync(size - _offset);
        final end = bytes.lastIndexOf(0x0a);
        if (end < 0) return (this, const []);
        final first = _skipPartial ? bytes.indexOf(0x0a) + 1 : 0;
        _skipPartial = false;
        _offset += end + 1;
        _previous = _checkpoint(input);
        final found = <({String command, String task})>[];
        if (first <= end) {
          final text = utf8.decode(
            bytes.sublist(first, end),
            allowMalformed: true,
          );
          for (final line in const LineSplitter().convert(text)) {
            if (_consume(line) case final match?) found.add(match);
          }
        }
        return (this, found);
      } finally {
        input.closeSync();
      }
    } on FileSystemException {
      return (this, const []);
    }
  }

  bool _changed(File file, RandomAccessFile input, int size) {
    if (_source != null && _source != file.path || size < _offset) return true;
    if (_previous.isEmpty) return false;
    final current = _checkpoint(input);
    for (var i = 0; i < _previous.length; i++) {
      if (i >= current.length || current[i] != _previous[i]) return true;
    }
    return false;
  }

  List<int> _checkpoint(RandomAccessFile input) {
    final count = _offset > _checkpointBytes ? _checkpointBytes : _offset;
    input.setPositionSync(_offset - count);
    return input.readSync(count);
  }

  void _rebase(File file, RandomAccessFile input, int size) {
    _source = file.path;
    _offset = size;
    _pending = const [];
    _previous = _checkpoint(input);
    _skipPartial = _previous.isNotEmpty && _previous.last != 0x0a;
  }

  ({String command, String task})? _consume(String line) {
    try {
      switch (jsonDecode(line)) {
        case {'type': 'PLANNER_RESPONSE', 'tool_calls': final List calls}:
          _pending = [for (final entry in calls) _plannerCommand(entry)];
        case {
          'type': 'GENERIC',
          'status': final String status,
          'content': final String content,
        }:
          if (_pending.isEmpty) return null;
          final command = _pending.first;
          _pending = _pending.sublist(1);
          // DONE rows can contain the old detach message after a process
          // exited. They cannot establish that work is still running.
          if (status != 'RUNNING' || command == null) return null;
          final id = agyBackgroundTaskId(content, _session);
          if (id != null) return (command: command, task: id);
        default:
          _pending = const [];
      }
    } on FormatException {
      _pending = const [];
    }
    return null;
  }

  static String? _plannerCommand(Object? entry) {
    if (entry case {'name': 'run_command', 'args': final Map args}) {
      final value = agyBackgroundCommand(args);
      if (value == null || !value.startsWith('"')) return value;
      try {
        final decoded = jsonDecode(value);
        return decoded is String ? decoded.trim() : value;
      } on FormatException {
        return value;
      }
    }
    return null;
  }
}
