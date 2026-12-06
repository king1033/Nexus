import 'dart:io';
import 'dart:isolate';

import 'package:path/path.dart' as p;

import 'handoff.dart';

/// Builds a host-local copy of the unseen branch in this ACP session's scratch
/// directory. An unavailable or redirected directory falls back to inline text.
Future<String?> writeAgyHandoffFile(
  String brain,
  String session,
  List<Map<String, Object?>> chain,
  String? syncedUuid,
) => Isolate.run(() => _write(brain, session, chain, syncedUuid));

String? _write(
  String brain,
  String session,
  List<Map<String, Object?>> chain,
  String? syncedUuid,
) {
  if (session.isEmpty ||
      p.basename(session) != session ||
      session == '.' ||
      session == '..') {
    return null;
  }
  final rows = handoffTranscript(chain, syncedUuid: syncedUuid).iterator;
  if (!rows.moveNext()) return null;
  try {
    final brainDir = Directory(brain)..createSync(recursive: true);
    final root = brainDir.resolveSymbolicLinksSync();
    var parent = root;
    for (final component in [session, 'scratch']) {
      final expected = p.join(parent, component);
      if (!p.isWithin(root, expected)) return null;
      final type = FileSystemEntity.typeSync(expected, followLinks: false);
      final dir = Directory(expected);
      if (type == FileSystemEntityType.notFound) {
        dir.createSync();
      } else if (type != FileSystemEntityType.directory) {
        return null;
      }
      // Windows directory junctions can still report directory above.
      if (!p.equals(dir.resolveSymbolicLinksSync(), expected)) {
        return null;
      }
      parent = expected;
    }
    final folder = Directory(parent).createTempSync('nexus-handoff-');
    if (!p.equals(folder.resolveSymbolicLinksSync(), folder.path)) return null;
    final file = File(p.join(folder.path, 'transcript.jsonl'));
    final out = file.openSync(mode: FileMode.writeOnly);
    try {
      do {
        out.writeStringSync('${rows.current}\n');
      } while (rows.moveNext());
    } finally {
      out.closeSync();
    }
    return file.path;
  } on FileSystemException {
    return null;
  }
}
