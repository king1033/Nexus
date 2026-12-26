import 'dart:async';

import 'package:baocode/chat/composer/composer_mock_data.dart';
import 'package:baocode/chat/composer/file_mentions.dart';
import 'package:baocode/ide/file_service.dart';
import 'package:baocode/ide/ide_quick_open.dart';
import 'package:baocode/kernel/kernel_types.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../ide/workbench/fake_files.dart';

class _HostFiles extends TreeFiles {
  _HostFiles(this.paths, super.contents);

  final p.Context paths;
  Object? failure;

  @override
  Future<List<IdeFile>> list(String directory) async {
    if (failure case final error?) throw error;
    final entries = <String, bool>{};
    for (final path in [...contents.keys, ...folders]) {
      if (!paths.isWithin(directory, path)) continue;
      final parts = paths.split(paths.relative(path, from: directory));
      entries[parts.first] = parts.length > 1 || folders.contains(path);
    }
    return [
      for (final MapEntry(:key, :value) in entries.entries)
        IdeFile(paths.join(directory, key), key, isDirectory: value),
    ];
  }
}

class _CountingFiles extends _HostFiles {
  _CountingFiles(super.paths, super.contents);

  Future<void>? gate;
  bool failNext = false;

  @override
  Future<List<IdeFile>> list(String directory) async {
    listCalls++;
    if (gate case final wait?) await wait;
    if (failNext) {
      failNext = false;
      throw StateError('transient ssh failure');
    }
    return super.list(directory);
  }
}

void main() {
  final paths = p.Context(style: p.Style.posix);
  const workspace = '/ws';
  const app = '/code/app';
  const lib = '/code/lib';

  final files = _HostFiles(paths, {
    '$app/pages/order/fridge-confirm.vue': '',
    '$app/pages/order/list.vue': '',
    '$lib/src/fridge.dart': '',
    '/home/me/notes/todo.md': '',
    '/home/me/notes/.hidden': '',
    '/home/me/Notebook.txt': '',
    '/home/me/目录/含 空格.txt': '',
  });

  FileMentions mentions({
    List<String>? roots,
    String root = app,
    String? Function()? home,
  }) {
    final index = IdeFileIndex(
      files,
      root,
      roots: roots,
      pathContext: paths,
      lister: (files, folder) async => IdeFileListing(
        [
          for (final path in (files as TreeFiles).contents.keys)
            if (paths.isWithin(folder, path)) path,
        ]..sort(),
      ),
    );
    addTearDown(index.dispose);
    return FileMentions(
      files: files,
      paths: paths,
      index: index,
      home: home ?? () => '/home/me',
    );
  }

  test('finds a workspace folder\'s files the kernel does not see', () async {
    final found = await mentions(roots: [app, lib])
        .suggest('fridge-confirm', root: workspace, kernel: (_) async => []);
    expect(found.first.label, 'fridge-confirm.vue');
    expect(found.first.detail, 'app/pages/order');
    // Outside the conversation's directory: by its absolute path.
    expect(found.first.value, '$app/pages/order/fridge-confirm.vue');
  });

  test('an @ alone offers a workspace\'s folders', () async {
    final found = await mentions(roots: [app, lib])
        .suggest('', root: workspace);
    expect(found.map((s) => (s.kind, s.label, s.value)), [
      (SuggestionKind.folder, 'app', app),
      (SuggestionKind.folder, 'lib', lib),
    ]);
  });

  test('finds folders by their names, among the files, a folder first '
      'where they match as well (#223)', () async {
    final found = await mentions().suggest(
      'order',
      root: app,
      kernel: (_) async => [],
    );
    expect(found.first.kind, SuggestionKind.folder);
    expect(found.first.label, 'order');
    expect(found.first.detail, 'pages');
    expect(found.first.value, 'pages/order');
    // Each once; files whose folders alone match after.
    expect(found.where((s) => s.label == 'order'), hasLength(1));
    expect(
      found.skip(1).map((s) => s.label),
      containsAll(['fridge-confirm.vue', 'list.vue']),
    );
    // The project's own folder is not one of them.
    expect(
      (await mentions().suggest(
        'app',
        root: app,
        kernel: (_) async => [],
      )).where((s) => s.kind == SuggestionKind.folder),
      isEmpty,
    );
  });

  test('refers to a file in the conversation\'s directory from it', () async {
    final mention = mentions();
    await mention.index.refresh();
    final found = await mention.suggest(
      'list.vue',
      root: app,
      kernel: (_) async => [const FileSuggestion('pages/')],
    );
    expect(found.map((s) => s.value), ['pages/order/list.vue', 'pages']);
    expect(found.last.kind, SuggestionKind.folder);
  });

  test('keeps the kernel\'s files not listed, once', () async {
    final mention = mentions();
    await mention.index.refresh();
    final found = await mention.suggest(
      'fridge',
      root: app,
      kernel: (_) async => [
        const FileSuggestion('pages/order/fridge-confirm.vue'),
        const FileSuggestion('build/fridge.js'),
      ],
    );
    expect(found.map((s) => s.value), [
      'pages/order/fridge-confirm.vue',
      'build/fridge.js',
    ]);
  });

  test('while first listed, the kernel\'s alone', () async {
    final found = await mentions().suggest(
      'fridge',
      root: app,
      kernel: (_) async => [const FileSuggestion('build/fridge.js')],
    );
    expect(found.map((s) => s.value), ['build/fridge.js']);
  });

  test('a kernel that fails still leaves the listing\'s', () async {
    final found = await mentions().suggest(
      'confirm',
      root: app,
      kernel: (_) async => throw StateError('compacting'),
    );
    expect(found.single.label, 'fridge-confirm.vue');
  });

  test('completes a path from a root, anywhere', () async {
    final found = await mentions().suggest('/home/me/no', root: app);
    expect(found.map((s) => s.label), ['notes', 'Notebook.txt']);
    expect(found.first.kind, SuggestionKind.folder);
    expect(found.first.value, '/home/me/notes');
    expect(found.first.detail, '/home/me');
  });

  test(
    'reads the current home after the handshake, without fuzzy fallback',
    () async {
      String? home;
      final mention = mentions(home: () => home);
      var kernelCalls = 0;
      Future<List<Suggestion>> query() => mention.suggest(
        '~/目录/',
        root: app,
        kernel: (_) async {
          kernelCalls++;
          return [const FileSuggestion('unrelated.txt')];
        },
      );
      expect(await query(), isEmpty);
      home = '/home/me';
      expect((await query()).single.value, '/home/me/目录/含 空格.txt');
      home = null;
      expect(await query(), isEmpty);
      expect(kernelCalls, 0);
    },
  );

  test('uses Windows home, drive and relative paths on that host', () async {
    final windows = p.Context(style: p.Style.windows);
    const home = r'C:\Users\Test User';
    const root = '$home\\work';
    final host = _HostFiles(windows, {
      '$home\\目录\\含 空格.txt': '',
      '$root\\src\\.hidden': '',
    });
    final index = IdeFileIndex(host, root, pathContext: windows);
    addTearDown(index.dispose);
    final mention = FileMentions(
      files: host,
      paths: windows,
      index: index,
      home: () => home,
    );
    expect(
      (await mention.suggest('~//目录/', root: root)).single.value,
      '$home\\目录\\含 空格.txt',
    );
    expect(
      (await mention.suggest(r'~\目', root: root)).single.folderQuery,
      '~\\目录\\',
    );
    expect(
      (await mention.suggest('$root\\src\\.h', root: root)).single.value,
      r'src\.hidden',
    );
    expect(
      (await mention.suggest(r'.\src\.h', root: root)).single.value,
      r'src\.hidden',
    );
    for (final query in [r'\src\', 'C:src', 'C:/missing/']) {
      expect(
        await mention.suggest(
          query,
          root: root,
          kernel: (_) async => throw StateError('must not call kernel'),
        ),
        isEmpty,
      );
    }
    for (final failure in [
      StateError('permission denied'),
      StateError('disconnected'),
    ]) {
      host.failure = failure;
      // A fresh lookup has no cached listing to serve while the host fails.
      final uncached = FileMentions(
        files: host,
        paths: windows,
        index: index,
        home: () => home,
      );
      expect(await uncached.suggest('~/', root: root), isEmpty);
    }
  });

  test('does not escape home on repeated separators', () async {
    final found = await mentions().suggest('~//notes/', root: app);
    expect(found.single.value, '/home/me/notes/todo.md');
  });

  test(
    'lists only direct entries when drilling into a relative folder',
    () async {
      final found = await mentions().suggest(
        'pages/order/',
        root: app,
        kernel: (_) async => [const FileSuggestion('elsewhere.dart')],
      );
      expect(found.map((s) => s.value), [
        'pages/order/fridge-confirm.vue',
        'pages/order/list.vue',
      ]);
    },
  );

  test('completes from the home folder, hidden files when asked', () async {
    final mention = mentions();
    expect((await mention.suggest('~/notes/', root: app)).map((s) => s.value), [
      '/home/me/notes/todo.md',
    ]);
    expect(
      (await mention.suggest('~/notes/.h', root: app)).map((s) => s.value),
      ['/home/me/notes/.hidden'],
    );
  });

  test(
    'finds empty and gitignored root folders and files by plain name (#1441)',
    () async {
      final allFiles = _HostFiles(paths, {
        '$app/lib/builder.dart': '',
        '$app/build/app.js': '',
        '$app/.env': '',
      })..folders.add('$app/empty');
      final index = IdeFileIndex(
        allFiles,
        app,
        pathContext: paths,
        // Simulate git ls-files excluding build/, .env, and empty folders.
        lister: (_, _) async => IdeFileListing(['$app/lib/builder.dart']),
      );
      addTearDown(index.dispose);
      final mention = FileMentions(
        files: allFiles,
        paths: paths,
        index: index,
        home: () => '/home/me',
      );

      final empty = await mention.suggest('empty', root: app);
      expect(empty.map((s) => (s.kind, s.label, s.detail, s.value)), [
        (SuggestionKind.folder, 'empty', '', 'empty'),
      ]);

      // Ignored root folder still ranks ahead of indexed prefix matches.
      final build = await mention.suggest('build', root: app);
      expect(build.first.kind, SuggestionKind.folder);
      expect(build.first.label, 'build');
      expect(build.first.value, 'build');
      expect(build.map((s) => s.value), contains('lib/builder.dart'));

      // Hidden root entries appear only when the query starts with '.'.
      expect(await mention.suggest('env', root: app), isEmpty);
      final env = await mention.suggest('.env', root: app);
      expect(env.map((s) => (s.kind, s.value)), [
        (SuggestionKind.file, '.env'),
      ]);
    },
  );

  test(
    'caches directory listings across keystrokes, coalesces concurrent calls, '
    'expires past TTL, and retries after failures (#1441)',
    () async {
      var now = DateTime(2026, 1, 1, 12);
      final flakyFiles = _CountingFiles(paths, {
        '$app/notes/alpha.md': '',
        '$app/notes/alpine.md': '',
      });
      final index = IdeFileIndex(
        flakyFiles,
        app,
        pathContext: paths,
        lister: (_, _) async => IdeFileListing(const []),
      );
      addTearDown(index.dispose);
      final mention = FileMentions(
        files: flakyFiles,
        paths: paths,
        index: index,
        home: () => '/home/me',
        now: () => now,
      );

      // Consecutive keystrokes share a single directory list call.
      await mention.suggest('./no', root: app);
      await mention.suggest('./not', root: app);
      await mention.suggest('./note', root: app);
      expect(flakyFiles.listCalls, 1);

      // Concurrent requests while in flight also share one call.
      final gate = Completer<void>();
      flakyFiles.gate = gate.future;
      final sub = mention.suggest('notes/a', root: app);
      final sub2 = mention.suggest('notes/al', root: app);
      await Future<void>.delayed(Duration.zero);
      expect(flakyFiles.listCalls, 2);
      gate.complete();
      flakyFiles.gate = null;
      expect((await sub).map((s) => s.label), ['alpha.md', 'alpine.md']);
      expect((await sub2).map((s) => s.label), ['alpha.md', 'alpine.md']);
      expect(flakyFiles.listCalls, 2);

      // Past TTL, the directory is listed again.
      now = now.add(const Duration(seconds: 6));
      await mention.suggest('./no', root: app);
      expect(flakyFiles.listCalls, 3);

      // Failures are not cached so the next attempt retries.
      flakyFiles.failNext = true;
      now = now.add(const Duration(seconds: 6));
      expect(await mention.suggest('./no', root: app), isEmpty);
      expect(flakyFiles.listCalls, 4);
      final recovered = await mention.suggest('./no', root: app);
      expect(recovered.map((s) => s.label), ['notes']);
      expect(flakyFiles.listCalls, 5);
    },
  );
}
