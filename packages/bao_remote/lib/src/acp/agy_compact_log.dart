import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:path/path.dart' as p;

import 'agy_brain_files.dart';

/// Snapshot of the host-local ACP transcript for the current prompt. Reads
/// only complete appended rows, rejecting rewrites and redirected files.
class AgyCompactLog {
  const AgyCompactLog._(this._brain, this._parts, this._offset, this._tail);

  final String _brain;
  final List<String> _parts;
  final int _offset;
  final List<int> _tail;

  static const _limit = 512 * 1024;
  static const _tailLimit = 256;

  static Future<AgyCompactLog?> start(String brain, String session) =>
      Isolate.run(() => _baseline(brain, session));

  static AgyCompactLog? _baseline(String brain, String session) {
    final parts = [session, '.system_generated', 'logs', 'transcript.jsonl'];
    try {
      final file = resolveCanonicalAgyBrainFile(brain, parts);
      if (file == null) {
        final path = p.joinAll([brain, ...parts]);
        if (FileSystemEntity.typeSync(path, followLinks: false) ==
            FileSystemEntityType.notFound) {
          return AgyCompactLog._(brain, parts, 0, const []);
        }
        return null;
      }
      final input = file.openSync();
      try {
        final size = input.lengthSync();
        final tailStart = size > _tailLimit ? size - _tailLimit : 0;
        input.setPositionSync(tailStart);
        final tail = input.readSync(size - tailStart);
        if (tail.length != size - tailStart) return null;
        return AgyCompactLog._(brain, parts, size, tail);
      } finally {
        input.closeSync();
      }
    } on FileSystemException {
      return null;
    }
  }

  Future<String?> summary() => Isolate.run(_readSummary);

  String? _readSummary() {
    for (final line in appendedLines().reversed) {
      if (!line.contains('"CHECKPOINT"')) continue;
      try {
        if (jsonDecode(line)
            case {
              'type': 'CHECKPOINT',
              'status': 'DONE',
              'content': final String summary,
            }
            when summary.trim().isNotEmpty) {
          return summary;
        }
      } on FormatException {
        // An unreadable row cannot supply a summary.
      }
    }
    return null;
  }

  File? stepOutput(int step) => resolveCanonicalAgyBrainFile(_brain, [
    _parts.first,
    '.system_generated',
    'steps',
    '$step',
    'output.txt',
  ]);

  List<String> appendedLines() {
    final file = resolveCanonicalAgyBrainFile(_brain, _parts);
    if (file == null) return const [];
    try {
      final input = file.openSync();
      try {
        final added = input.lengthSync() - _offset;
        if (added <= 0 || added > _limit) return const [];
        input.setPositionSync(_offset - _tail.length);
        final previous = input.readSync(_tail.length);
        if (previous.length != _tail.length) return const [];
        for (var i = 0; i < _tail.length; i++) {
          if (previous[i] != _tail[i]) return const [];
        }
        final bytes = input.readSync(added);
        final end = bytes.lastIndexOf(0x0a);
        final first = _tail.isNotEmpty && _tail.last != 0x0a
            ? bytes.indexOf(0x0a) + 1
            : 0;
        if (end < first) return const [];
        return const LineSplitter().convert(
          utf8.decode(bytes.sublist(first, end), allowMalformed: true),
        );
      } finally {
        input.closeSync();
      }
    } on FileSystemException {
      return const [];
    }
  }
}
