import 'dart:async';
import 'dart:convert';

import 'package:baocode/chat/chat_screen.dart';
import 'package:baocode/chat/composer/composer.dart';
import 'package:baocode/chat/panels/plugin_slot_bar.dart';
import 'package:baocode/customize/customization_disk.dart';
import 'package:baocode/customize/customization_store.dart';
import 'package:baocode/customize/plugin_ui_slots.dart';
import 'package:baocode/remote/remote_customization_disk.dart';
import 'package:baocode/remote/ssh_host.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../encoding_shots.dart';

const _project = '/workspace/project';
const _config = '/home/test/.claude';
const _manifest = '.claude-plugin/plugin.json';

class _Disk implements CustomizationDisk {
  final files = <String, String>{};
  final reads = <String>[];
  Future<void>? pending;
  int mutations = 0;

  @override
  bool get isLocal => false;
  @override
  p.Context get paths => p.Context(style: p.Style.posix);
  @override
  Future<String> configDir() async => _config;
  @override
  Future<String?> homeDir() async => '/home/test';
  @override
  Future<String?> read(String path) async {
    reads.add(path);
    await pending;
    return files[path];
  }

  @override
  Future<List<({String path, bool directory})>> children(String path) async =>
      const [];
  @override
  Future<bool?> isDirectory(String path) async => null;
  @override
  Future<void> write(String path, String text) async => mutations++;
  @override
  Future<void> delete(String path) async => mutations++;

  void put(String path, Object data) => files[path] = jsonEncode(data);
}

Map<String, Object?> _button(String label) => {
  'slot': 'abovePrompt',
  'type': 'button',
  'label': label,
  'action': {'type': 'http', 'url': 'http://127.0.0.1:1/unavailable'},
};

Map<String, Object?> _manifestWith(List<Object?> slots) => {
  'ui': {'slots': slots},
};

_Disk _disk(String label) => _Disk()
  ..put('$_config/plugins/installed_plugins.json', {
    'plugins': {
      'sample@market': {'installPath': '/plugins/sample'},
      'disabled@market': {'installPath': '/plugins/disabled'},
    },
  })
  ..put('$_config/settings.json', {
    'enabledPlugins': {'sample@market': true},
  })
  ..put('/plugins/sample/$_manifest', _manifestWith([_button(label)]));

class _Host extends SshHost {
  _Host(SshConnector connect) : super('fixture', connect: connect);

  @override
  SshHostState state = SshHostState.idle;

  void setState(SshHostState value) {
    state = value;
    notifyListeners();
  }
}

void main() {
  test('passive customization reads never initiate SSH', () async {
    var attempts = 0;
    final host = _Host((_, {onProgress}) async {
      attempts++;
      throw Exception('unexpected connection');
    });
    addTearDown(host.dispose);
    final disk = RemoteCustomizationDisk(host, connectedOnly: true);
    await expectLater(disk.configDir(), throwsException);
    await expectLater(disk.read('/config/settings.json'), throwsException);
    expect(attempts, 0);
  });

  testWidgets('remote labels only load while the owning host is connected', (
    tester,
  ) async {
    final host = _Host((_, {onProgress}) => throw Exception('unexpected dial'));
    addTearDown(host.dispose);
    final disk = _disk('Remote label');
    await tester.pumpWidget(
      MaterialApp(
        home: ChatScreen(
          pluginStore: CustomizationStore(disk: disk),
          pluginProject: _project,
          pluginHost: host,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(disk.reads, isEmpty);
    host.setState(SshHostState.connected);
    await tester.pumpAndSettle();
    expect(find.text('sample · Remote label'), findsOneWidget);
    host.setState(SshHostState.reconnecting);
    await tester.pumpAndSettle();
    expect(find.text('sample · Remote label'), findsNothing);
  });
  test(
    'enabled project overrides and installed scopes stay on the owning host',
    () async {
      final disk = _disk('User');
      final store = CustomizationStore(disk: disk);
      disk.put('$_config/plugins/installed_plugins.json', {
        'plugins': {
          'sample@market': [
            {
              'scope': 'local',
              'projectPath': '/workspace/other',
              'installPath': '/plugins/other',
            },
            {'scope': 'user', 'installPath': '/plugins/sample'},
            {
              'scope': 'project',
              'projectPath': _project,
              'installPath': '/plugins/project',
            },
          ],
          'disabled@market': {'installPath': '/plugins/disabled'},
          'broken@market': {'installPath': 4},
        },
      });
      disk.put('$_config/settings.json', {
        'enabledPlugins': {'sample@market': true, 'broken@market': true},
      });
      disk.put(
        '/plugins/project/$_manifest',
        _manifestWith([_button('Project')]),
      );
      expect((await store.promptLabels()).single.text, 'User');
      expect(
        (await store.promptLabels(project: _project)).single.text,
        'Project',
      );
      expect(disk.reads, isNot(contains('/plugins/other/$_manifest')));
      expect(disk.reads, isNot(contains('/plugins/disabled/$_manifest')));
      disk.put('$_project/.claude/settings.local.json', {
        'enabledPlugins': {'sample@market': false},
      });
      expect(await store.promptLabels(project: _project), isEmpty);
    },
  );

  test('skips malformed declarations and bounds plain-text output', () async {
    final disk = _disk('Unused');
    final store = CustomizationStore(disk: disk);
    disk.put(
      '/plugins/sample/$_manifest',
      _manifestWith([
        12,
        {..._button('wrong position'), 'slot': 'statusBar'},
        _button('  '),
        _button('x' * 161),
        _button('hidden${String.fromCharCode(0x202e)}direction'),
        for (var i = 0; i < 20; i++) _button('Line\n$i'),
      ]),
    );
    final labels = await store.promptLabels();
    expect(labels.map((label) => label.text), [
      for (var i = 0; i < PluginPromptLabel.limit; i++) 'Line $i',
    ]);
    disk.files['/plugins/sample/$_manifest'] = '{';
    expect(await store.promptLabels(), isEmpty);
  });

  testWidgets('chat dock shows inert labels in normal and narrow layouts', (
    tester,
  ) async {
    await loadEncodingShotFonts(tester);
    final disk = _disk('Read-only label with a deliberately long description');
    disk.put(
      '/plugins/sample/$_manifest',
      _manifestWith([
        _button('Read-only label with a deliberately long description'),
        {
          'slot': 'abovePrompt',
          'type': 'toggle',
          'label': {'on': 'Live on', 'off': 'Default label'},
          'state': {'file': '/private/state.json', 'key': 'enabled'},
          'on': {
            'type': 'writeFile',
            'file': '/private/state.json',
            'content': '{}',
          },
        },
        for (var i = 0; i < 6; i++) _button('Additional plugin label $i'),
      ]),
    );
    final store = CustomizationStore(disk: disk);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(920, 560);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: ChatScreen(pluginStore: store, pluginProject: _project),
      ),
    );
    await tester.pumpAndSettle();
    final slot = find.byType(PluginSlotBar);
    final label = find.textContaining('Read-only label');
    expect(label, findsOneWidget);
    expect(
      tester.getRect(slot).bottom,
      lessThanOrEqualTo(tester.getRect(find.byType(ChatComposer)).top),
    );
    await tester.tap(label);
    await tester.pumpAndSettle();
    expect(disk.mutations, 0);
    expect(disk.reads, isNot(contains('/private/state.json')));
    expect(find.text('sample · Default label'), findsOneWidget);
    await encodingShot(tester, '4e-plugin-slot-normal');
    tester.view.physicalSize = const Size(360, 560);
    await tester.pumpAndSettle();
    expect(tester.getSize(slot).width, lessThanOrEqualTo(360));
    expect(tester.takeException(), isNull);
    await encodingShot(tester, '4e-plugin-slot-narrow');
    final before = tester.getTopLeft(label).dx;
    await tester.drag(slot, const Offset(-150, 0));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(label).dx, lessThan(before));
  });

  testWidgets('a late result cannot repopulate labels from the previous host', (
    tester,
  ) async {
    final first = _disk('Before');
    final second = _disk('After');
    final firstStore = CustomizationStore(disk: first);
    final secondStore = CustomizationStore(disk: second);
    Widget app(CustomizationStore store) => MaterialApp(
      home: Scaffold(
        body: PluginSlotBar(store: store, project: _project),
      ),
    );
    await tester.pumpWidget(app(firstStore));
    await tester.pumpAndSettle();
    expect(find.text('sample · Before'), findsOneWidget);
    final gate = Completer<void>();
    // Re-enter the first host with a real in-flight load and then switch again.
    first.pending = gate.future;
    await tester.pumpWidget(app(secondStore));
    await tester.pumpWidget(app(firstStore));
    expect(find.text('sample · After'), findsNothing);
    await tester.pumpWidget(app(secondStore));
    await tester.pumpAndSettle();
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('sample · Before'), findsNothing);
    expect(find.text('sample · After'), findsOneWidget);
    second.put('$_project/.claude/settings.json', {
      'enabledPlugins': {'sample@market': false},
    });
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('sample · After'), findsNothing);
  });
}
