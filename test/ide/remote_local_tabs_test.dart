import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:baocode/ide/file_encoding.dart';
import 'package:baocode/ide/file_service.dart';
import 'package:baocode/ide/ide_tab_bar.dart';
import 'package:baocode/ide/ide_workspace.dart';
import 'package:baocode/ide/lsp/language_features.dart';
import 'package:baocode/ide/lsp/lsp_protocol.dart';
import 'package:baocode/ide/search/text_search.dart' show IdeTextQuery;
import 'package:baocode/ide/services/editors.dart';
import 'package:baocode/ide/services/navigation_history.dart';
import 'package:bao_editor/monaco/vs/editor/common/core/position.dart';
import 'package:baocode/ide/workbench/editor_panes.dart';
import 'package:baocode/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../encoding_shots.dart';
import 'workbench/fake_files.dart' show ReadWriteOnlyFiles;
import 'workbench/services/fake_host.dart';

class _MemoryFiles with ReadWriteOnlyFiles implements IdeFileService {
  _MemoryFiles(this.contents);

  final Map<String, String> contents;
  final List<String> readPaths = [];
  final List<String> createdPaths = [];
  final List<String> writtenPaths = [];
  bool failNextRead = false;

  @override
  Future<List<IdeFile>> list(String directory) async => const [];

  @override
  Future<String> read(String path, {bool force = false}) async {
    readPaths.add(path);
    if (failNextRead && !force) {
      failNextRead = false;
      throw IdeBinaryFileException(path);
    }
    return contents[path] ?? (throw IdeFileNotFoundException(path));
  }

  @override
  Future<void> create(String path, {bool directory = false}) async {
    createdPaths.add(path);
    if (contents.containsKey(path)) throw IdeFileExistsException(path);
    contents[path] = '';
  }

  @override
  Future<void> write(String path, String text, {String? expectedText}) async {
    writtenPaths.add(path);
    if (expectedText != null && contents[path] != expectedText) {
      throw IdeFileConflictException(path);
    }
    contents[path] = text;
  }
}

class _RemoteHostFiles extends _MemoryFiles implements IdeHostFiles {
  _RemoteHostFiles(super.contents);

  @override
  Future<Uint8List> readBytes(String path) async => Uint8List(0);

  @override
  Stream<void> watchDirectory(String directory) => const Stream.empty();

  @override
  Future<IdeFileListing> listProject(String root, {int limit = 50000}) async =>
      IdeFileListing(const [], truncated: false);

  @override
  Stream<Object> searchText(String root, IdeTextQuery query) =>
      const Stream.empty();
}

class _FakeLanguages extends ChangeNotifier
    implements LanguageFeatures, LanguageDocumentSync {
  final List<String> opened = [];
  final List<String> saved = [];
  final List<String> closed = [];

  @override
  void openDocument(String path, String text, {int version = 1}) =>
      opened.add(path);

  @override
  void changeDocument(
    String path,
    String text, {
    required int version,
    List<LspTextDocumentContentChange>? changes,
  }) {}

  @override
  void saveDocument(String path, String text) => saved.add(path);

  @override
  void closeDocument(String path) => closed.add(path);

  @override
  Future<void> shutdown() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('remote workspace opens, edits, saves, and isolates local tabs', () async {
    final remote = _RemoteHostFiles({
      '/root/docker-compose.yml': 'services: {}',
      '/etc/hosts': '127.0.0.1 remote-host',
    });
    final localPath = p.normalize(p.absolute('/tmp/baocode-local/app.conf'));
    final sharedPath = p.normalize(p.absolute('/etc/hosts'));
    final local = _MemoryFiles({
      localPath: 'server = local',
      sharedPath: '127.0.0.1 local-host',
    });
    final remoteWatched = <String>[];
    final localWatched = <String>[];
    final languages = _FakeLanguages();
    final savedCallbacks = <String>[];

    final workspace = IdeWorkspace(
      '/root',
      files: remote,
      localFiles: local,
      languages: languages,
      paths: p.posix,
      watch: (dir) {
        remoteWatched.add(dir);
        return const Stream.empty();
      },
      watchLocal: (dir) {
        localWatched.add(dir);
        return const Stream.empty();
      },
    )..onSaved = savedCallbacks.add;
    addTearDown(workspace.dispose);

    // Open a remote file and a local file.
    await workspace.open('/root/docker-compose.yml');
    await workspace.open(localPath, local: true);

    expect(remote.readPaths, ['/root/docker-compose.yml']);
    expect(local.readPaths, [localPath]);
    expect(remoteWatched, ['/root']);
    expect(localWatched, [p.dirname(localPath)]);
    expect(languages.opened, ['/root/docker-compose.yml']);

    final localDoc = workspace.active!;
    expect(localDoc.isLocal, isTrue);
    expect(localDoc.path, localPath);
    expect(localDoc.text, 'server = local');
    expect(workspace.isLocalDocument(localDoc), isTrue);
    expect(workspace.filesFor(localDoc), same(local));
    expect(workspace.activePath, isNull);

    // Edit and save the local file — must write only locally and skip remote hooks.
    workspace.editDocument(localDoc, 'server = updated');
    await workspace.save(localDoc);
    expect(local.writtenPaths, [localPath]);
    expect(local.contents[localPath], 'server = updated');
    expect(remote.writtenPaths, isEmpty);
    expect(languages.saved, isEmpty);
    expect(savedCallbacks, isEmpty);

    // Open the same path (/etc/hosts) on BOTH remote and local — no collision.
    await workspace.open('/etc/hosts');
    await workspace.open(sharedPath, local: true);
    expect(workspace.documents, hasLength(4));

    final remoteHosts = workspace.documents[2];
    final localHosts = workspace.documents[3];
    expect(remoteHosts.isLocal, isFalse);
    expect(localHosts.isLocal, isTrue);
    expect(remoteHosts.key, isNot(localHosts.key));
    expect(remoteHosts.text, '127.0.0.1 remote-host');
    expect(localHosts.text, '127.0.0.1 local-host');

    // Editing & saving local /etc/hosts does not touch remote /etc/hosts.
    workspace.editDocument(localHosts, '127.0.0.1 local-edited');
    await workspace.save(localHosts);
    expect(local.contents[sharedPath], '127.0.0.1 local-edited');
    expect(remote.contents['/etc/hosts'], '127.0.0.1 remote-host');

    // Remote reload does not touch local tab; local reload does not touch remote tab.
    remote.contents['/etc/hosts'] = '127.0.0.1 remote-reloaded';
    local.contents[sharedPath] = '127.0.0.1 local-reloaded';
    await workspace.reload(['/etc/hosts']);
    expect(remoteHosts.text, '127.0.0.1 remote-reloaded');
    expect(localHosts.text, '127.0.0.1 local-edited');
    await workspace.reload([sharedPath], local: true);
    expect(localHosts.text, '127.0.0.1 local-reloaded');

    // Remote explorer move/delete ignores local tabs.
    expect(workspace.documentsIn('/etc/hosts'), [remoteHosts]);
    workspace.moved('/etc/hosts', '/etc/hosts.bak');
    expect(workspace.documents.where((d) => d.isLocal).map((d) => d.path), [
      localPath,
      sharedPath,
    ]);

    // openAt distinguishes local vs remote tabs of the same path.
    const range = LspRange(LspPosition(0, 2), LspPosition(0, 6));
    await workspace.openAt(sharedPath, range, local: true);
    expect(workspace.active, same(localHosts));
    expect(workspace.takeReveal(), range);
  });

  test(
    'reopen and state save/restore preserve local tabs in a remote workspace',
    () async {
      final remote = _RemoteHostFiles({'/root/a.txt': 'remote-a'});
      final localPath = p.normalize(p.absolute('/tmp/baocode-local/bin.conf'));
      final local = _MemoryFiles({localPath: 'local-bin'})..failNextRead = true;

      final workspace = IdeWorkspace(
        '/root',
        files: remote,
        localFiles: local,
        paths: p.posix,
        watch: (_) => const Stream.empty(),
        watchLocal: (_) => const Stream.empty(),
      );
      addTearDown(workspace.dispose);

      // Reopen unopenable local tab with force: true reads from local files.
      await workspace.open(localPath, local: true);
      expect(workspace.active!.openError, isA<IdeBinaryFileException>());
      expect(workspace.active!.isLocal, isTrue);

      await workspace.reopen(workspace.active!, force: true);
      expect(workspace.active!.openError, isNull);
      expect(workspace.active!.isLocal, isTrue);
      expect(workspace.active!.text, 'local-bin');
      expect(remote.readPaths, isEmpty);

      // Save editor state and restore into a fresh remote workspace.
      await workspace.open('/root/a.txt');
      workspace.select(workspace.documents.first.key);
      final editors = EditorService(
        host: FakeWorkbenchHost(),
        panes: EditorPaneRegistry(),
        workspace: () => workspace,
        layout: () => workspace.layout,
        history: () => null,
        focusWorkbench: () {},
      );
      addTearDown(editors.dispose);

      final savedState = <String, Object?>{};
      editors.saveState(savedState);
      expect(savedState['editors'], [
        '${IdeDocument.localPrefix}$localPath',
        '/root/a.txt',
      ]);
      expect(savedState['active'], '${IdeDocument.localPrefix}$localPath');

      final restored = IdeWorkspace(
        '/root',
        files: _RemoteHostFiles({'/root/a.txt': 'remote-a'}),
        localFiles: _MemoryFiles({localPath: 'local-bin'}),
        paths: p.posix,
        watch: (_) => const Stream.empty(),
        watchLocal: (_) => const Stream.empty(),
      );
      addTearDown(restored.dispose);

      await restored.restore(
        (savedState['editors']! as List<Object?>).cast<String>(),
        active: savedState['active'] as String?,
      );
      expect(restored.documents, hasLength(2));
      expect(restored.documents[0].isLocal, isTrue);
      expect(restored.documents[0].text, 'local-bin');
      expect(restored.documents[1].isLocal, isFalse);
      expect(restored.documents[1].text, 'remote-a');
      expect(restored.active, same(restored.documents[0]));
    },
  );

  testWidgets('same-path navigation and reopening preserve the host', (
    tester,
  ) async {
    final path = p.normalize(p.absolute('same.txt'));
    final workspace = IdeWorkspace(
      p.dirname(path),
      files: _RemoteHostFiles({path: 'remote'}),
      localFiles: _MemoryFiles({path: 'local'}),
      watch: (_) => const Stream.empty(),
      watchLocal: (_) => const Stream.empty(),
    );
    addTearDown(workspace.dispose);
    final editors = EditorService(
      host: FakeWorkbenchHost(),
      panes: EditorPaneRegistry(),
      workspace: () => workspace,
      layout: () => workspace.layout,
      history: () => null,
      focusWorkbench: () {},
    );
    addTearDown(editors.dispose);
    final history = NavigationHistoryService(
      workspace: workspace,
      caret: () => const Position(1, 1),
      open: (location) => editors.openLocation(location, record: false),
      select: editors.select,
    );
    addTearDown(history.dispose);

    await workspace.open(path, local: true);
    final local = workspace.active!;
    history.activeChanged(local);
    await workspace.open(path);
    final remote = workspace.active!;
    history.activeChanged(remote);
    expect(history.navigate(back: true), isTrue);
    await tester.pumpAndSettle();
    expect(workspace.active, same(local));
    expect(history.navigate(back: false), isTrue);
    await tester.pumpAndSettle();
    expect(workspace.active, same(remote));
    workspace.close(local);
    history.editorClosed(local);
    expect(history.takeClosed(), (path, true));
  });

  test(
    'same-path encoding changes and Save As affect only the local file',
    () async {
      final dir = await Directory.systemTemp.createTemp('nexus-local-tab-');
      addTearDown(() => dir.delete(recursive: true));
      final path = p.join(dir.path, 'shared.txt');
      final copy = p.join(dir.path, 'copy.txt');
      const original = '远程服务端脚本配置\r\n';
      final file = File(path)
        ..writeAsBytesSync(TextEncodings.encode(original, 'gbk'));
      final remote = _RemoteHostFiles({
        path: 'remote text',
        copy: 'remote copy',
      });
      final overrides = FileEncodingOverrides.instance;
      addTearDown(() => overrides.set(path, null));
      addTearDown(() => overrides.set(copy, null));
      final workspace = IdeWorkspace(
        dir.path,
        files: remote,
        localFiles: IdeFileService(dir.path),
        watch: (_) => const Stream.empty(),
        watchLocal: (_) => const Stream.empty(),
      );
      addTearDown(workspace.dispose);
      await workspace.open(path);
      final remoteDoc = workspace.active!;
      await workspace.open(path, local: true);
      final localDoc = workspace.active!;
      await workspace.reopenWithEncoding(localDoc, 'gbk');
      expect(localDoc.text, original);
      expect(remoteDoc.text, 'remote text');
      workspace.editDocument(localDoc, '$original😀');
      await expectLater(workspace.save(localDoc), throwsA(isA<Exception>()));
      expect(file.readAsBytesSync(), TextEncodings.encode(original, 'gbk'));
      workspace.editDocument(localDoc, '$original更新\r\n');
      final saved = await workspace.saveTo(localDoc, copy, encoding: 'utf16be');
      expect(saved!.isLocal, isTrue);
      expect(
        File(copy).readAsBytesSync(),
        TextEncodings.encode(saved.text, 'utf16be'),
      );
      expect(file.readAsBytesSync(), TextEncodings.encode(original, 'gbk'));
      expect(remote.contents[copy], 'remote copy');
      expect(remote.writtenPaths, isEmpty);
    },
  );

  testWidgets('IdeTabBar labels local tabs inside a remote window', (
    tester,
  ) async {
    final remoteDoc = IdeDocument('/root/docker-compose.yml', 'services: {}');
    final localDoc = IdeDocument(
      '/Users/me/profile.conf',
      'key = value',
      isLocal: true,
    );

    Widget app(Locale locale) => MaterialApp(
      debugShowCheckedModeBanner: false,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: locale,
      home: Scaffold(
        body: IdeTabBar(
          documents: [remoteDoc, localDoc],
          active: localDoc,
          root: '/root',
          local: false,
          onSelect: (_) {},
          onClose: (_) {},
          onAction: (_, _) {},
        ),
      ),
    );
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await loadEncodingShotFonts(tester);
    await tester.pumpWidget(app(const Locale('zh')));

    expect(find.text('docker-compose.yml'), findsOneWidget);
    expect(
      find.textContaining('profile.conf', findRichText: true),
      findsOneWidget,
    );
    expect(find.textContaining('本机', findRichText: true), findsOneWidget);

    // Context menu on the local tab hides remote Explorer reveal.
    await tester.tap(
      find.textContaining('profile.conf', findRichText: true),
      buttons: 2,
    );
    await tester.pumpAndSettle();
    expect(find.text('在资源管理器视图中显示'), findsNothing);
    // Dismiss menu and check remote tab context menu still offers Explorer reveal.
    await tester.tapAt(const Offset(5, 200));
    await tester.pumpAndSettle();
    await tester.tap(find.text('docker-compose.yml'), buttons: 2);
    await tester.pumpAndSettle();
    expect(find.text('在资源管理器视图中显示'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await tester.pumpWidget(app(const Locale('en')));
    expect(
      find.textContaining('This Computer', findRichText: true),
      findsOneWidget,
    );
    await encodingShot(
      tester,
      'local-tab-ssh-window',
      region: const Rect.fromLTWH(0, 0, 600, 60),
    );
  });
}
