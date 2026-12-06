import 'dart:io';
import 'dart:isolate';

import 'package:bao_remote/local.dart' show SessionIndexStore;
import 'package:path/path.dart' as p;

import '../kernel/claude_code/claude_environment.dart';
import 'conversation_search.dart';

/// Searches the active branch of sessions under `<config>/projects/*/*.jsonl`.
/// Keeps results for unchanged files in memory; no transcript text is saved
/// outside its original file by this search.
class ClaudeConversationSearch implements ConversationSearch {
  ClaudeConversationSearch({this.configDir});

  /// Claude Code's config folder; by default as its kernel finds it.
  final String? configDir;

  final Map<String, _Kept> _kept = {};
  Future<void>? _preparing;

  @override
  Future<void> prepare() =>
      _preparing ??= _prepare().whenComplete(() => _preparing = null);

  Future<void> _prepare() async {
    final root = p.join(
      configDir ?? await ClaudeEnvironment.configDir(),
      'projects',
    );
    final known = {
      for (final MapEntry(:key, :value) in _kept.entries)
        key: (size: value.size, modified: value.modified),
    };
    final read = await Isolate.run(() => _readChanged(root, known));
    _kept.removeWhere((path, _) => !read.present.contains(path));
    for (final session in read.changed) {
      _kept[session.path] = _Kept(
        session.size,
        session.modified,
        session.text,
        session.text.toLowerCase(),
      );
    }
  }

  @override
  Future<List<ConversationHit>> search(String query, {int limit = 50}) async {
    final needle = query.trim();
    if (needle.isEmpty || limit <= 0) return const [];
    await prepare();
    final sessions = _kept.entries.toList()
      ..sort((a, b) => b.value.modified.compareTo(a.value.modified));
    final hits = <ConversationHit>[];
    for (final MapEntry(key: path, value: kept) in sessions) {
      final name = p.basename(path);
      final id = name.substring(0, name.length - '.jsonl'.length);
      final hit = findIn(id, kept.text, needle, lower: kept.lower);
      if (hit == null) continue;
      hits.add(hit);
      if (hits.length >= limit) break;
    }
    return hits;
  }
}

class _Kept {
  _Kept(this.size, this.modified, this.text, this.lower);

  final int size;
  final int modified;
  final String text;
  final String lower;
}

typedef _Read = ({
  Set<String> present,
  List<({String path, int size, int modified, String text})> changed,
});

/// The current sessions under [root] and indexed text for those changed.
_Read _readChanged(String root, Map<String, ({int size, int modified})> known) {
  final present = <String>{};
  final changed = <({String path, int size, int modified, String text})>[];
  final dir = Directory(root);
  if (!dir.existsSync()) return (present: present, changed: changed);
  const store = SessionIndexStore();
  for (final project in dir.listSync().whereType<Directory>()) {
    for (final file in project.listSync().whereType<File>()) {
      if (!file.path.endsWith('.jsonl')) continue;
      try {
        final stat = file.statSync();
        if (stat.type != FileSystemEntityType.file) continue;
        final size = stat.size;
        final modified = stat.modified.microsecondsSinceEpoch;
        final was = known[file.path];
        if (was == null || was.size != size || was.modified != modified) {
          final index = store.openSync(
            file.path,
            fileSize: size,
            fileModified: modified,
          );
          changed.add((
            path: file.path,
            size: size,
            modified: modified,
            text: index.searchableText(),
          ));
        }
        present.add(file.path);
      } on FileSystemException {
        // A transcript can disappear between listing and reading. Drop its
        // cached text now and retry it on the next scan if it reappears.
        continue;
      }
    }
  }
  return (present: present, changed: changed);
}
