import 'dart:async';

import 'package:path/path.dart' as p;

import '../../ide/file_service.dart';
import '../../ide/ide_quick_open.dart';
import '../../kernel/kernel_types.dart';
import 'composer_embeds.dart' show fileSuggestion;
import 'composer_mock_data.dart';

/// Where an `@` looks files up: the project's listing (an [IdeFileIndex],
/// the search palette's, listed once and kept), which covers each folder of
/// a multi-folder workspace where the kernel sees its own folder alone; any
/// file by a path from a root (`/…`, `~/…`, `C:\…`), on the project's host;
/// and the kernel's own suggestions (folders among them).
class FileMentions {
  FileMentions({
    required this.files,
    required this.paths,
    required this.index,
    this.home,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  /// The project's host's files.
  final IdeFileService files;

  /// How its host spells paths.
  final p.Context paths;

  /// The project's listing.
  final IdeFileIndex index;

  /// What `~` stands for, looked up after the host's handshake when needed.
  final String? Function()? home;

  final DateTime Function() _now;

  static const _limit = 50;

  /// Listed again past this, as the next `@` is typed.
  static const _maxAge = Duration(minutes: 1);
  DateTime? _listedAt;

  /// A listed directory is reused for this long while typing a path.
  static const _dirCacheMaxAge = Duration(seconds: 5);
  final Map<String, _DirCacheEntry> _dirCache = {};

  /// The kernel's answer is waited for this long once the listing's is in.
  static const _kernelWait = Duration(milliseconds: 800);

  /// Files and folders for [query] (what follows the `@`), tags of them
  /// referring to them from [root] (the conversation's directory) when in
  /// it, else by their absolute paths; [kernel] the kernel's lookup.
  Future<List<Suggestion>> suggest(
    String query, {
    String? root,
    Future<List<FileSuggestion>> Function(String query)? kernel,
  }) async {
    final windows = paths.style == p.Style.windows;
    final homeRelative =
        query.startsWith('~/') || (windows && query.startsWith(r'~\'));
    final rooted = paths.isAbsolute(query) || homeRelative;
    final cut = windows
        ? query.lastIndexOf(RegExp(r'[\\/]'))
        : query.lastIndexOf('/');
    final explicitRelative =
        query.startsWith('./') ||
        query.startsWith('../') ||
        (windows && (query.startsWith(r'.\') || query.startsWith(r'..\')));
    // A Windows drive-less or drive-relative path has no unambiguous root.
    if (windows &&
        (paths.isRootRelative(query) ||
            (!rooted && RegExp(r'^[A-Za-z]:').hasMatch(query)))) {
      return const [];
    }
    if (cut >= 0 && (rooted || explicitRelative || cut == query.length - 1)) {
      var directory = query.substring(0, cut + 1);
      if (homeRelative) {
        final base = home?.call();
        if (base == null || base.isEmpty || !paths.isAbsolute(base)) {
          return const [];
        }
        final rest = directory
            .substring(2)
            .replaceFirst(windows ? RegExp(r'^[\\/]+') : RegExp(r'^/+'), '');
        directory = rest.isEmpty ? base : paths.join(base, rest);
      } else if (!rooted) {
        if (root == null) return const [];
        directory = paths.join(root, directory);
      }
      return _inDirectory(
        paths.normalize(directory),
        query.substring(cut + 1),
        query,
        root,
      );
    }
    final asked = _safely(
      Future(() => kernel?.call(query) ?? const <FileSuggestion>[]),
    );
    final now = DateTime.now();
    final listedAt = _listedAt;
    if (!index.loaded ||
        query.isEmpty ||
        listedAt == null ||
        now.difference(listedAt) > _maxAge) {
      _listedAt = now;
      unawaited(index.refresh());
    }
    if (!index.loaded) {
      // The first listing of a large project takes a while: the kernel's
      // answer meanwhile, unless it has none.
      final kernelFiles = await asked;
      if (kernelFiles.isNotEmpty) return [..._kernelSuggestions(kernelFiles)];
      await index.refresh();
    }
    final kernelFiles = await asked.timeout(
      _kernelWait,
      onTimeout: () => const [],
    );
    final merged = await _merge(query, root, kernelFiles);
    if (root != null &&
        cut > 0 &&
        (merged.isEmpty || query.substring(cut + 1).startsWith('.'))) {
      final entries = await _inDirectory(
        paths.normalize(paths.join(root, query.substring(0, cut + 1))),
        query.substring(cut + 1),
        query,
        root,
      );
      final seen = {for (final entry in entries) _key(entry.value)};
      return [
        ...entries,
        ...merged.where((s) => seen.add(_key(s.value))),
      ].take(_limit).toList();
    }
    return merged;
  }

  /// The listing's matches, then the kernel's not among them.
  Future<List<Suggestion>> _merge(
    String query,
    String? root,
    List<FileSuggestion> kernelFiles,
  ) async {
    final filter = query.replaceAll(r'\', '/');
    final seen = <String>{};
    final suggestions = <Suggestion>[];
    if (filter.isEmpty) {
      // A workspace's folders, which the kernel's directory is none of.
      for (final folder in index.roots ?? const <String>[]) {
        final reference = _reference(folder, root);
        if (!seen.add(_key(reference))) continue;
        suggestions.add(
          Suggestion(
            kind: SuggestionKind.folder,
            label: paths.basename(folder),
            path: reference,
          ),
        );
      }
    } else {
      // The files matching, and the folders whose names match, best first;
      // a folder first of the two where they match as well. Root entries
      // listed live supplement the index so empty or gitignored folders and
      // files are still found by name.
      final plainRoot =
          root != null && !_isSeparator(query[0]) && !filter.contains('/');
      final rootsToList = plainRoot
          ? (index.roots ?? [root])
          : const <String>[];
      final (files, folders, listed) = await (
        index.find(filter, limit: _limit),
        index.findFolders(filter, limit: _maxFolders, minScore: _nameMatch),
        Future.wait([
          for (final folder in rootsToList)
            _listDirectory(folder).then((entries) => (folder, entries)),
        ]),
      ).wait;
      final ranked = <({String path, String relative, int score, bool folder})>[
        for (final (:path, :relative) in files)
          (
            path: path,
            relative: relative,
            score: scoreFilePath(filter, relative)?.score ?? 0,
            folder: false,
          ),
        for (final (folder: (:path, :relative), :score) in folders)
          (path: path, relative: relative, score: score, folder: true),
      ];
      final hidden = filter.startsWith('.');
      for (final (folder, entries) in listed) {
        if (entries == null) continue;
        for (final entry in entries) {
          if (!hidden && entry.name.startsWith('.')) continue;
          final path = paths.join(folder, entry.name);
          final relative = index.relativeOf(path);
          final score = scoreFilePath(filter, relative)?.score ?? 0;
          if (score < _nameMatch) continue;
          ranked.add((
            path: path,
            relative: relative,
            score: score,
            folder: entry.isDirectory,
          ));
        }
      }
      ranked.sort((a, b) {
        final byScore = b.score.compareTo(a.score);
        if (byScore != 0) return byScore;
        if (a.folder != b.folder) return a.folder ? -1 : 1;
        return a.relative.length.compareTo(b.relative.length);
      });
      for (final (:path, :relative, score: _, :folder) in ranked) {
        if (suggestions.length >= _limit) break;
        final reference = _reference(path, root);
        if (!seen.add(_key(reference))) continue;
        final slash = relative.lastIndexOf('/');
        suggestions.add(
          Suggestion(
            kind: folder ? SuggestionKind.folder : SuggestionKind.file,
            label: relative.substring(slash + 1),
            detail: slash < 0 ? '' : relative.substring(0, slash),
            path: reference,
          ),
        );
      }
    }
    for (final suggestion in _kernelSuggestions(kernelFiles)) {
      if (suggestions.length >= _limit) break;
      if (seen.add(_key(suggestion.value))) suggestions.add(suggestion);
    }
    return suggestions;
  }

  /// At most this many folders among the files.
  static const _maxFolders = 10;

  /// What [scoreFilePath] gives a match of the name, not only of the path.
  static const _nameMatch = 1000;

  Iterable<Suggestion> _kernelSuggestions(List<FileSuggestion> files) =>
      files.map(fileSuggestion);

  /// [path] as a tag refers to it: from [root] when in it.
  String _reference(String path, String? root) =>
      root != null && paths.isWithin(root, path)
      ? paths.relative(path, from: root)
      : path;

  static String _key(String path) {
    var key = path.replaceAll(r'\', '/');
    if (key.endsWith('/')) key = key.substring(0, key.length - 1);
    return key;
  }

  bool _isSeparator(String char) =>
      char == '/' || (paths.style == p.Style.windows && char == r'\');

  Future<List<IdeFile>?> _listDirectory(String directory) {
    final key = paths.normalize(directory);
    final now = _now();
    if (_dirCache[key] case final cached?
        when now.difference(cached.listedAt) <= _dirCacheMaxAge) {
      return cached.entries;
    }
    _dirCache.removeWhere(
      (_, entry) => now.difference(entry.listedAt) > _dirCacheMaxAge,
    );
    final entry = _DirCacheEntry(now);
    _dirCache[key] = entry;
    entry.entries = () async {
      try {
        return await files.list(key);
      } on Object {
        if (identical(_dirCache[key], entry)) _dirCache.remove(key);
        return null;
      }
    }();
    return entry.entries;
  }

  /// The entries of [directory] whose names match [prefix], those starting
  /// with it first; hidden ones only when [prefix] starts with a dot.
  Future<List<Suggestion>> _inDirectory(
    String directory,
    String prefix,
    String query,
    String? root,
  ) async {
    final entries = await _listDirectory(directory);
    if (entries == null) return const [];
    final lower = prefix.toLowerCase();
    final hidden = prefix.startsWith('.');
    final ranked = <({IdeFile entry, int score})>[];
    for (final entry in entries) {
      if (!hidden && entry.name.startsWith('.')) continue;
      final name = entry.name.toLowerCase();
      final score = name.startsWith(lower)
          ? 2
          : fuzzyMatch(entry.name, prefix) != null
          ? 1
          : 0;
      if (score > 0) ranked.add((entry: entry, score: score));
    }
    ranked.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      if (byScore != 0) return byScore;
      // Folders first, as a listing shows them.
      if (a.entry.isDirectory != b.entry.isDirectory) {
        return a.entry.isDirectory ? -1 : 1;
      }
      return a.entry.name.toLowerCase().compareTo(b.entry.name.toLowerCase());
    });
    // Where it is as typed (`~/Documents`), its trailing separator off.
    final shown = query.substring(0, query.length - prefix.length);
    final String detail;
    if (shown.isEmpty) {
      detail = '';
    } else {
      final trimmed = shown.substring(0, shown.length - 1);
      detail = trimmed.isEmpty || trimmed.endsWith(':') ? shown : trimmed;
    }
    return [
      for (final (:entry, score: _) in ranked.take(_limit))
        Suggestion(
          kind: entry.isDirectory ? SuggestionKind.folder : SuggestionKind.file,
          label: entry.name,
          detail: detail,
          path: _reference(paths.join(directory, entry.name), root),
          folderQuery: entry.isDirectory
              ? '$shown${entry.name}${shown[shown.length - 1]}'
              : null,
        ),
    ];
  }

  static Future<List<FileSuggestion>> _safely(
    Future<List<FileSuggestion>> asked,
  ) async {
    try {
      return await asked;
    } on Object {
      return const [];
    }
  }
}

class _DirCacheEntry {
  _DirCacheEntry(this.listedAt);

  final DateTime listedAt;
  late final Future<List<IdeFile>?> entries;
}
