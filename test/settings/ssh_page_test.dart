import 'dart:async';
import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:bao_remote/acp.dart' show AgyModel, AgyUnavailable;
import 'package:bao_remote/client.dart';
import 'package:baocode/ide/ide_input.dart';
import 'package:baocode/l10n/l10n.dart';
import 'package:baocode/models/secret_store.dart';
import 'package:baocode/remote/remote_host_settings.dart';
import 'package:baocode/remote/remote_skills.dart';
import 'package:baocode/remote/ssh_host.dart';
import 'package:baocode/remote/ssh_passwords.dart';
import 'package:baocode/settings/pages/ssh_page.dart';
import 'package:baocode/settings/user_settings.dart';
import 'package:baocode/workspace/preference_store.dart';
import 'package:baocode/workspace/workspace.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../remote/remote_harness.dart';

/// Settings → SSH Servers: the servers the app's form edits, added,
/// edited and removed there; ~/.ssh/config's listed as they are; and
/// whether each one's agents may act on this machine.
void main() {
  final previous = (SshHosts.instance, RemoteHostSettings.instance);
  late Workspace workspace;
  late MemorySecretStore secrets;
  late Directory dir;
  late RemoteHostSettings settings;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('baocode-ssh-page-');
    settings = RemoteHostSettings.instance = RemoteHostSettings(
      file: p.join(dir.path, 'remote-hosts.json'),
    );
    secrets = MemorySecretStore();
    SshHosts.instance = SshHosts(
      passwords: SshPasswords(secrets: secrets),
      // Never connected here.
      connect: (target, {onProgress}) => Completer<SshConnection>().future,
    );
    workspace = Workspace(preferences: MemoryPreferenceStore())
      ..saveSshServer(
        'prod',
        const SshServer(
          hostName: '10.0.0.5',
          user: 'deploy',
          auth: SshAuth.password,
          jump: 'bastion',
          core: SshCore.builtin,
        ),
        name: 'Production',
      )
      ..addSshHost('me@typed')
      ..addSshHost('bastion');
    SshHosts.instance.savedServers = () => workspace.sshServers;
  });
  tearDown(() {
    SshHosts.instance = previous.$1;
    RemoteHostSettings.instance = previous.$2;
    dir.deleteSync(recursive: true);
  });

  final shots = Platform.environment['NEXUS_PHASE5A_SHOTS'];
  const previewKey = ValueKey('ssh-preview');
  Future<void> saveShot(WidgetTester tester, String name) async {
    if (shots == null) return;
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(previewKey),
    );
    await tester.runAsync(() async {
      final image = await boundary.toImage();
      final bytes = await image.toByteData(format: ImageByteFormat.png);
      File(p.join(shots, '$name.png'))
          .writeAsBytesSync(bytes!.buffer.asUint8List());
      image.dispose();
    });
  }

  Future<void> pumpPage(
    WidgetTester tester, {
    Future<bool> Function(Uri)? openAuthorization,
  }) async {
    if (shots != null) {
      await tester.runAsync(() async {
        final font = FontLoader('Snapshot')
          ..addFont(
            File(r'C:\Windows\Fonts\segoeui.ttf')
                .readAsBytes()
                .then(ByteData.sublistView),
          );
        await font.load();
        await (FontLoader(
          'codicon',
        )..addFont(rootBundle.load('assets/codicons/codicon.ttf'))).load();
      });
    }
    tester.view.physicalSize = const Size(1000, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [AppLocalizations.delegate],
        theme: shots == null
            ? null
            : ThemeData.dark().copyWith(
                textTheme: ThemeData.dark().textTheme.apply(
                  fontFamily: 'Snapshot',
                ),
              ),
        builder: shots == null
            ? null
            : (context, child) =>
                  RepaintBoundary(key: previewKey, child: child),
        home: Scaffold(
          body: SshSettingsPage(
            workspace: workspace,
            configHosts: () async => ['bastion', 'gpu'],
            openAgyAuthorization: openAuthorization,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('the servers as saved; ~/.ssh/config\'s apart, not edited '
      'here', (tester) async {
    await pumpPage(tester);
    // Each host is named again under whether it may act on this machine.
    expect(find.text('Production'), findsNWidgets(2));
    expect(
      find.text(
        'Not connected · deploy@10.0.0.5 · Password · through bastion · '
        'Core: Built-in',
      ),
      findsOneWidget,
    );
    expect(find.text('Not connected · As typed'), findsOneWidget);
    expect(find.text('Hosts of ~/.ssh/config'), findsOneWidget);
    // bastion is ~/.ssh/config's: listed there alone, with no Edit.
    expect(find.text('bastion'), findsNWidgets(2));
    expect(find.text('gpu'), findsNWidgets(2));
    expect(find.text('Edit…'), findsNWidgets(2));
  });

  testWidgets('config host core is picked and reloaded per host', (
    tester,
  ) async {
    await pumpPage(tester);
    final gpu = find.bySemanticsLabel('gpu, Core: Automatic');
    expect(gpu, findsOneWidget);
    await tester.tap(gpu);
    await tester.pumpAndSettle();
    await saveShot(tester, 'ssh-core-picker');
    await tester.tap(find.text('Built-in'));
    await tester.pumpAndSettle();

    final reloaded = RemoteHostSettings(
      file: p.join(dir.path, 'remote-hosts.json'),
    );
    addTearDown(reloaded.dispose);
    expect(reloaded.core('gpu'), SshCore.builtin);
    expect(reloaded.core('bastion'), SshCore.auto);
    expect(find.bySemanticsLabel('gpu, Core: Built-in'), findsOneWidget);
    expect(find.bySemanticsLabel('bastion, Core: Automatic'), findsOneWidget);
  });

  testWidgets('refresh stays on its connected host and drops a late reply', (
    tester,
  ) async {
    final connector = MemoryConnector(dir.path);
    final hosts = SshHosts.instance = SshHosts(connect: connector.call)
      ..savedServers = () => workspace.sshServers;
    await pumpPage(tester);
    expect(find.text('Refresh CLI'), findsNothing);
    expect(connector.attempts, 0);
    final gpu = hosts['gpu'];
    final other = hosts['bastion'];
    await gpu.reconnect();
    await other.reconnect();
    final first = connector.links.first.server.peer.handlers;
    final second = connector.links.last.server.peer.handlers;
    first[RemoteProtocol.claudeRefresh] = (_, _) => '/fixture/gpu/claude';
    second.remove(RemoteProtocol.claudeRefresh);
    await tester.pumpAndSettle();

    Future<void> refresh(int row) async {
      await tester.tap(find.text('Refresh CLI').at(row));
      await tester.pumpAndSettle();
    }

    await refresh(1);
    expect(find.text('gpu · Refresh CLI'), findsOneWidget);
    await saveShot(tester, 'ssh-cli-refresh');
    expect(
      find.text('Claude Code found at /fixture/gpu/claude'),
      findsOneWidget,
    );
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    await refresh(0);
    expect(find.text('bastion · Refresh CLI'), findsOneWidget);
    expect(
      find.text('Update the remote server to refresh CLI discovery.'),
      findsOneWidget,
    );
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    final lateReply = Completer<String>();
    first[RemoteProtocol.claudeRefresh] = (_, _) => lateReply.future;
    await refresh(1);
    final closingGpu = gpu.close();
    lateReply.complete('/fixture/gpu/stale');
    await tester.pumpAndSettle();
    await closingGpu;
    expect(find.textContaining('/fixture/gpu/stale'), findsNothing);
    expect(find.text('gpu · Refresh CLI'), findsNothing);
    expect(find.text('Refresh CLI'), findsOneWidget);
    expect(connector.attempts, 2);
    await other.close();
    await tester.pumpAndSettle();
  });

  testWidgets('ACP checks the selected model on the same SSH connection', (
    tester,
  ) async {
    final connector = MemoryConnector(dir.path);
    final hosts = SshHosts.instance = SshHosts(connect: connector.call)
      ..savedServers = () => workspace.sshServers;
    await pumpPage(tester);
    final gpu = hosts['gpu'];
    final other = hosts['bastion'];
    await gpu.reconnect();
    await other.reconnect();
    addTearDown(() async {
      await gpu.close();
      await other.close();
    });
    final first = connector.links.first.server.peer.handlers;
    final second = connector.links.last.server.peer.handlers;
    first[RemoteProtocol.agyModels] = (_, _) => [
      {'id': 'default', 'label': 'Default model', 'efforts': []},
      {'id': 'target', 'label': 'Target model', 'efforts': []},
    ];
    final models = <Object?>[];
    var otherCalls = 0;
    var cancelled = false;
    first[RemoteProtocol.agyTestModel] = (params, call) async {
      models.add((params as Map)['model']);
      if (models.length == 2) {
        await call.cancelled;
        cancelled = true;
        throw const RpcCancelled();
      }
      return {
        'text': 'Reply from target',
        'firstTextUs': 120000,
        'lastTextUs': 170000,
      };
    };
    second[RemoteProtocol.agyTestModel] = (_, _) => ++otherCalls;
    await tester.pumpAndSettle();

    Future<void> testTarget() async {
      await tester.tap(find.text('Check ACP').last);
      await tester.pumpAndSettle();
      expect(models.length, lessThan(2));
      await tester.tap(find.text('Test Connection'));
      await tester.pumpAndSettle();
      await saveShot(tester, 'ssh-agy-test-picker');
      await tester.tap(find.text('Default model (default)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Target model (target)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Test'));
      await tester.pumpAndSettle();
    }

    await testTarget();
    expect(models, ['target']);
    expect(otherCalls, 0);
    expect(find.textContaining('Reply from target'), findsOneWidget);
    expect(find.textContaining('First token 0.12s'), findsOneWidget);
    await saveShot(tester, 'ssh-agy-test-result');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await testTarget();
    expect(models, ['target', 'target']);
    expect(find.text('Connecting…'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(cancelled, isTrue);
    expect(find.textContaining('Reply from target'), findsNothing);
  });

  testWidgets(
    'ACP check uses only its connected host and cancels on disconnect',
    (tester) async {
      final connector = MemoryConnector(dir.path);
      final hosts = SshHosts.instance = SshHosts(connect: connector.call)
        ..savedServers = () => workspace.sshServers;
      await pumpPage(tester);
      expect(find.text('Check ACP'), findsNothing);
      expect(connector.attempts, 0);
      final gpu = hosts['gpu'];
      final other = hosts['bastion'];
      await gpu.reconnect();
      await other.reconnect();
      final first = connector.links.first.server.peer.handlers;
      final second = connector.links.last.server.peer.handlers;
      var gpuCalls = 0;
      first[RemoteProtocol.agyModels] = (_, _) {
        gpuCalls++;
        return [
          {
            'id': 'fixture-gpu',
            'label': 'Fixture GPU',
            'efforts': ['low'],
          },
        ];
      };
      second.remove(RemoteProtocol.agyModels);
      await tester.pumpAndSettle();

      Future<void> check(int row) async {
        await tester.tap(find.text('Check ACP').at(row));
        await tester.pumpAndSettle();
      }

      Future<void> dismiss() async {
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
      }

      await saveShot(tester, 'ssh-agy-check-button');
      tester.view.physicalSize = const Size(450, 1000);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      tester.view.physicalSize = const Size(1000, 1000);
      await tester.pumpAndSettle();
      await check(1);
      expect(find.text('gpu · Antigravity model check'), findsOneWidget);
      expect(
        find.textContaining('1 model available on this host:'),
        findsOneWidget,
      );
      expect(find.textContaining('Fixture GPU (fixture-gpu)'), findsOneWidget);
      expect(gpu.agyModels.map((model) => model.id), ['fixture-gpu']);
      expect(other.agyModels, isEmpty);
      await saveShot(tester, 'ssh-agy-check-result');
      await dismiss();
      await check(0);
      expect(find.text('bastion · Antigravity model check'), findsOneWidget);
      expect(
        find.text('Update the Nexus SSH server to check Antigravity models.'),
        findsOneWidget,
      );
      expect(gpuCalls, 1);
      await dismiss();
      other.publishAgyModels(other.client!, const [AgyModel('old', 'Old')]);
      second[RemoteProtocol.agyModels] = (_, _) =>
          throw const AgyUnavailable('fixture', signIn: true);
      await check(0);
      expect(
        find.text('Sign in to Antigravity on this host, then check again.'),
        findsOneWidget,
      );
      expect(other.agyModels, isEmpty);
      expect(gpu.agyModels.map((model) => model.id), ['fixture-gpu']);
      await dismiss();

      final lateReply = Completer<List<Object?>>();
      var cancelled = false;
      var pendingCalls = 0;
      first[RemoteProtocol.agyModels] = (_, call) {
        pendingCalls++;
        unawaited(call.cancelled.then((_) => cancelled = true));
        return lateReply.future;
      };
      await check(1);
      await check(1);
      expect(pendingCalls, 1);
      final closing = gpu.close();
      await tester.pumpAndSettle();
      await closing;
      expect(cancelled, isTrue);
      lateReply.complete([
        {'id': 'stale', 'label': 'Stale', 'efforts': []},
      ]);
      await tester.pumpAndSettle();
      expect(find.text('gpu · Antigravity model check'), findsNothing);
      expect(gpu.agyModels, isEmpty);
      expect(find.text('Check ACP'), findsOneWidget);
      expect(connector.attempts, 2);
      await other.close();
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'ACP sign-in asks before opening Google and refreshes only its host',
    (tester) async {
      final connector = MemoryConnector(dir.path);
      final hosts = SshHosts.instance = SshHosts(connect: connector.call)
        ..savedServers = () => workspace.sshServers;
      final opened = <Uri>[];
      await pumpPage(
        tester,
        openAuthorization: (url) async {
          opened.add(url);
          return true;
        },
      );
      expect(find.text('Sign in to ACP'), findsNothing);
      final gpu = hosts['gpu'];
      final other = hosts['bastion'];
      await gpu.reconnect();
      await other.reconnect();
      final peer = connector.links.first.server.peer;
      final oldPeer = connector.links.last.server.peer;
      int? attempt;
      var modelReads = 0;
      Object? response;
      var cancelled = false;
      final completion = Completer<void>();
      final url = Uri.https('accounts.google.com', '/o/oauth2/v2/auth', {
        'client_id': 'fixture-client',
        'state': 'fixture-state',
        'redirect_uri': 'https://antigravity.google/oauth-callback',
      });
      peer.handlers[RemoteProtocol.agySignIn] = (params, call) async {
        attempt = (params as Map)['attempt'] as int;
        peer.notify(RemoteProtocol.agyAuthorization, {
          'attempt': attempt,
          'url': url.toString(),
        });
        await Future.any([
          completion.future,
          call.cancelled.then((_) => cancelled = true),
        ]);
        return null;
      };
      peer.handlers[RemoteProtocol.agySignInRespond] = (params, _) {
        response = params;
        completion.complete();
        return null;
      };
      peer.handlers[RemoteProtocol.agyModels] = (_, _) {
        modelReads++;
        return [
          {'id': 'fixture-model', 'label': 'Fixture model', 'efforts': []},
        ];
      };
      oldPeer.handlers.remove(RemoteProtocol.agySignIn);
      oldPeer.handlers[RemoteProtocol.agyModels] = (_, _) {
        fail('Sign-in must not refresh the other host');
      };
      await tester.pumpAndSettle();
      await saveShot(tester, 'ssh-acp-sign-in-entry');

      Future<void> tap(Finder target) async {
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      await tap(find.text('Sign in to ACP').first);
      expect(
        find.text('Update the Nexus SSH server to sign in to Antigravity.'),
        findsOneWidget,
      );
      await tap(find.text('OK'));
      await tap(find.text('Sign in to ACP').last);
      expect(find.text('gpu · Sign in to ACP'), findsOneWidget);
      expect(opened, isEmpty);
      expect(modelReads, 0);
      await saveShot(tester, 'ssh-acp-sign-in-confirmation');
      await tap(find.text('Open browser'));
      expect(opened, [url]);
      final field = find.byWidgetPredicate(
        (widget) => widget is EditableText && widget.obscureText,
      );
      expect(tester.widget<EditableText>(field).obscureText, isTrue);
      await saveShot(tester, 'ssh-acp-sign-in-code');
      await tester.enterText(field, 'fixture-code');
      await tap(find.text('Submit code'));
      expect(response, {'attempt': attempt, 'code': 'fixture-code'});
      expect(cancelled, isFalse);
      expect(modelReads, 1);
      expect(gpu.agyModels.single.id, 'fixture-model');
      expect(other.agyModels, isEmpty);
      expect(
        find.textContaining('Fixture model (fixture-model)'),
        findsOneWidget,
      );
      await tap(find.text('OK'));
      await hosts.closeAll();
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'closing the ACP authorization dialog cancels the active request',
    (tester) async {
      final connector = MemoryConnector(dir.path);
      final hosts = SshHosts.instance = SshHosts(connect: connector.call)
        ..savedServers = () => workspace.sshServers;
      await pumpPage(
        tester,
        openAuthorization: (_) async {
          fail('The browser must not open without confirmation');
        },
      );
      await hosts['gpu'].reconnect();
      final peer = connector.links.single.server.peer;
      var cancelled = false;
      peer.handlers[RemoteProtocol.agySignIn] = (params, call) async {
        peer.notify(RemoteProtocol.agyAuthorization, {
          'attempt': (params as Map)['attempt'],
          'url': Uri.https('accounts.google.com', '/o/oauth2/v2/auth', {
            'client_id': 'fixture-client',
            'state': 'fixture-state',
            'redirect_uri': 'https://antigravity.google/oauth-callback',
          }).toString(),
        });
        await call.cancelled;
        cancelled = true;
        return null;
      };
      await tester.pumpAndSettle();
      final button = find.text('Sign in to ACP');
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.text('Open browser'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(cancelled, isTrue);
      expect(find.text('Open browser'), findsNothing);
      expect(find.text('Sign in to ACP'), findsOneWidget);
      await hosts.closeAll();
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'ACP installation confirms one host, cancels and reports results',
    (tester) async {
      final connector = MemoryConnector(dir.path);
      final hosts = SshHosts.instance = SshHosts(connect: connector.call)
        ..savedServers = () => workspace.sshServers;
      await pumpPage(tester);
      expect(find.text('Install Antigravity'), findsNothing);
      final gpu = hosts['gpu'];
      final old = hosts['bastion'];
      await gpu.reconnect();
      await old.reconnect();
      for (final (index, host) in [(0, gpu), (1, old)]) {
        final hello = host.client!.hello!;
        host.client!.hello = RemoteHello.fromJson({
          ...hello.toJson(),
          'agyInstall': index == 0,
        });
      }
      var calls = 0;
      var wasCancelled = false;
      final install = connector.links.first.server.peer.handlers;
      install[RemoteProtocol.agyInstall] = (params, call) async {
        expectSync(params, {'confirmed': true});
        calls++;
        if (calls == 1) {
          await call.cancelled;
          wasCancelled = true;
          throw const RpcCancelled();
        }
        if (calls == 2) throw const AgyUnavailable('private download failure');
        return '1.2.3';
      };
      final olderHandlers = connector.links.last.server.peer.handlers;
      olderHandlers[RemoteProtocol.agyInstall] = (_, _) {
        fail('Old host must never receive an install request');
      };
      await tester.pumpAndSettle();
      final entry = find.text('Install Antigravity');
      expect(entry, findsOneWidget);
      await tester.ensureVisible(entry);
      await tester.pumpAndSettle();
      await saveShot(tester, 'ssh-agy-install-entry');

      Future<void> open() async {
        await tester.tap(entry);
        await tester.pumpAndSettle();
        expect(find.text('gpu · Install Antigravity'), findsOneWidget);
      }

      Future<void> confirm() async {
        await tester.tap(find.text('Install'));
        await tester.pumpAndSettle();
      }

      await open();
      await saveShot(tester, 'ssh-agy-install-consent');
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(calls, 0);
      await open();
      expect(calls, 0);
      await confirm();
      expect(calls, 1);
      await tester.tap(find.text('Cancel Antigravity install'));
      await tester.pumpAndSettle();
      expect(wasCancelled, isTrue);
      expect(find.text('gpu · Install Antigravity'), findsNothing);

      await open();
      await confirm();
      expect(
        find.textContaining('Could not install Antigravity.'),
        findsOneWidget,
      );
      expect(find.textContaining('private download failure'), findsNothing);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      await open();
      await confirm();
      expect(
        find.textContaining('available on this host (1.2.3)'),
        findsOneWidget,
      );
      expect(calls, 3);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await hosts.closeAll();
      await tester.pumpAndSettle();
    },
  );

  testWidgets('ACP quota reads one host and presents quota windows and errors', (
    tester,
  ) async {
    final connector = MemoryConnector(dir.path);
    final hosts = SshHosts.instance = SshHosts(connect: connector.call)
      ..savedServers = () => workspace.sshServers;
    await pumpPage(tester);
    expect(find.text('ACP Quota'), findsNothing);
    expect(connector.attempts, 0);
    final gpu = hosts['gpu'];
    final other = hosts['bastion'];
    await gpu.reconnect();
    await other.reconnect();
    final gpuHandlers = connector.links.first.server.peer.handlers;
    final otherHandlers = connector.links.last.server.peer.handlers;
    final result = Completer<Map<String, Object?>>();
    var calls = 0;
    gpuHandlers[RemoteProtocol.agyQuota] = (_, _) {
      calls++;
      return result.future;
    };
    otherHandlers.remove(RemoteProtocol.agyQuota);
    await tester.pumpAndSettle();
    expect(calls, 0);

    Future<void> check(int row) async {
      final button = find.text('ACP Quota').at(row);
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    Future<void> dismiss() async {
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
    }

    await saveShot(tester, 'ssh-quota-entry');
    await check(1);
    expect(find.text('Reading quota…'), findsOneWidget);
    await tester.tap(find.text('Reading quota…'));
    await tester.pumpAndSettle();
    expect(calls, 1);
    result.complete({
      'groups': [
        {
          'name': 'Fixture Pro',
          'buckets': [
            {
              'id': 'daily',
              'window': 'daily',
              'remaining_fraction': 0.825,
              'reset_time': '2026-12-10T12:00:00Z',
            },
            {'id': 'weekly', 'window': 'weekly', 'remaining_fraction': 0},
          ],
        },
        {
          'name': 'Fixture Flash',
          'buckets': [
            {'id': '5h', 'window': '5h', 'remaining_fraction': 1},
          ],
        },
      ],
    });
    await tester.pumpAndSettle();
    expect(find.text('gpu · Antigravity quota'), findsOneWidget);
    final detail = find.textContaining('Fixture Pro');
    expect(detail, findsOneWidget);
    final text = tester.widget<EditableText>(detail).controller.text;
    expect(text, contains('Daily · 82.5% remaining'));
    expect(text, contains('Weekly · 0% remaining'));
    expect(text, contains('Fixture Flash\n5h · 100% remaining'));
    final reset = DateTime.utc(2026, 12, 10, 12).toLocal();
    final strings = MaterialLocalizations.of(tester.element(detail));
    expect(
      text,
      contains(
        'Resets ${strings.formatShortDate(reset)} at '
        '${strings.formatTimeOfDay(TimeOfDay.fromDateTime(reset))} (local time)',
      ),
    );
    expect('Resets'.allMatches(text), hasLength(1));
    await saveShot(tester, 'ssh-quota-result');
    await dismiss();

    await check(0);
    expect(find.text('bastion · Antigravity quota'), findsOneWidget);
    expect(
      find.text('Update the Nexus SSH server to view Antigravity quota.'),
      findsOneWidget,
    );
    await dismiss();
    otherHandlers[RemoteProtocol.agyQuota] = (_, _) =>
        throw const AgyUnavailable('private diagnostic', signIn: true);
    await check(0);
    expect(
      find.text('Sign in to Antigravity on this host, then check again.'),
      findsOneWidget,
    );
    expect(find.textContaining('private diagnostic'), findsNothing);
    await dismiss();
    otherHandlers[RemoteProtocol.agyQuota] = (_, _) =>
        throw const AgyUnavailable('private diagnostic', notInstalled: true);
    await check(0);
    expect(
      find.text('Antigravity CLI was not found on this host.'),
      findsOneWidget,
    );
    await dismiss();
    otherHandlers[RemoteProtocol.agyQuota] = (_, _) =>
        throw const AgyUnavailable('private diagnostic');
    await check(0);
    expect(
      find.text('Could not read Antigravity quota on this host.'),
      findsOneWidget,
    );
    expect(find.textContaining('private diagnostic'), findsNothing);
    await dismiss();
    otherHandlers[RemoteProtocol.agyQuota] = (_, _) => {'groups': []};
    await check(0);
    expect(
      find.text('This host returned no Antigravity quota.'),
      findsOneWidget,
    );
    await dismiss();
    expect(calls, 1);
    expect(connector.attempts, 2);

    otherHandlers[RemoteProtocol.agyQuota] = (_, _) => {
      'groups': [
        for (var i = 1; i <= 18; i++)
          {
            'name': 'Fixture Tier $i',
            'buckets': [
              {'id': 'daily', 'window': 'daily', 'remaining_fraction': 0.5},
            ],
          },
      ],
    };
    tester.view.physicalSize = const Size(480, 500);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Hosts of ~/.ssh/config'), 100);
    await check(0);
    final longDetail = find.textContaining('Fixture Tier 18');
    expect(longDetail, findsOneWidget);
    final scroller = find.ancestor(
      of: longDetail,
      matching: find.byType(SingleChildScrollView),
    );
    final position = tester
        .state<ScrollableState>(
          find
              .descendant(
                of: scroller,
                matching: find.byWidgetPredicate(
                  (w) =>
                      w is Scrollable && w.axisDirection == AxisDirection.down,
                ),
              )
              .first,
        )
        .position;
    expect(position.maxScrollExtent, greaterThan(0));
    await tester.drag(scroller, const Offset(0, -120));
    await tester.pumpAndSettle();
    expect(position.pixels, greaterThan(0));
    expect(tester.takeException(), isNull);
    await dismiss();
    await gpu.close();
    await other.close();
    await tester.pumpAndSettle();
  });

  testWidgets('ACP quota cancels on host disconnect and page disposal', (
    tester,
  ) async {
    final connector = MemoryConnector(dir.path);
    final hosts = SshHosts.instance = SshHosts(connect: connector.call)
      ..savedServers = () => workspace.sshServers;
    await pumpPage(tester);
    final gpu = hosts['gpu'];
    final other = hosts['bastion'];
    await gpu.reconnect();
    await other.reconnect();
    var cancelled = 0;
    final lateReplies = [
      for (var i = 0; i < 2; i++) Completer<Map<String, Object?>>(),
    ];
    for (final (i, link) in connector.links.indexed) {
      link.server.peer.handlers[RemoteProtocol.agyQuota] = (_, call) {
        unawaited(call.cancelled.then((_) => cancelled++));
        return lateReplies[i].future;
      };
    }
    await tester.pumpAndSettle();
    await tester.tap(find.text('ACP Quota').last);
    await tester.pumpAndSettle();
    expect(find.text('Reading quota…'), findsOneWidget);
    final closing = gpu.close();
    await tester.pumpAndSettle();
    await closing;
    expect(cancelled, 1);
    lateReplies[0].complete({'groups': []});
    await tester.pumpAndSettle();
    expect(find.text('gpu · Antigravity quota'), findsNothing);
    await tester.tap(find.text('ACP Quota'));
    await tester.pumpAndSettle();
    expect(find.text('Reading quota…'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    expect(cancelled, 2);
    lateReplies[1].complete({'groups': []});
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await other.close();
    await tester.pumpAndSettle();
  });

  testWidgets('edited with the form: what it saves is kept', (tester) async {
    await pumpPage(tester);
    await tester.tap(find.text('Edit…').first);
    await tester.pumpAndSettle();
    expect(find.text('Edit Production'), findsOneWidget);
    await tester.tap(find.text('Automatic').last);
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(workspace.sshServers['prod']!.core, SshCore.auto);
    expect(
      find.text(
        'Not connected · deploy@10.0.0.5 · Password · through bastion · Core: Automatic',
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'older server without claude/update keeps SSH and Core available',
    (tester) async {
      final connector = MemoryConnector(dir.path);
      final hosts = SshHosts.instance = SshHosts(connect: connector.call);
      settings.setCore('gpu', SshCore.cli);
      final gpu = hosts['gpu'];
      await tester.runAsync(() async {
        final client = await gpu.ready;
        expect(client.hello!.protocol, RemoteProtocol.version);
        connector.links.single.server.peer.handlers.remove(
          RemoteProtocol.claudeUpdate,
        );
        expect(await client.claudeUpdate(), isNull);
        expect(await client.claudeUpdate(check: true), isNull);
      });
      await pumpPage(tester);
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
      expect(gpu.state, SshHostState.connected);
      expect(find.text('Connected'), findsOneWidget);
      expect(find.text('CLI Updates'), findsNothing);
      await tester.tap(find.bySemanticsLabel('gpu, Core: Claude Code CLI'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Built-in'));
      await tester.pumpAndSettle();
      expect(settings.core('gpu'), SshCore.builtin);
      await tester.runAsync(gpu.close);
    },
  );

  testWidgets('only a connected CLI has channel and manual checks', (
    tester,
  ) async {
    final connector = MemoryConnector(dir.path);
    final hosts = SshHosts.instance = SshHosts(connect: connector.call);
    settings.setCore('gpu', SshCore.cli);
    final gpu = hosts['gpu'];
    await tester.runAsync(() async {
      await gpu.ready;
    });
    final checks = <Map>[];
    var latest = false;
    connector.links.single.server.peer.handlers[RemoteProtocol.claudeUpdate] =
        (params, _) async {
          final args = params as Map;
          if (args['check'] == true) {
            checks.add(args);
            latest = args['latest'] as bool? ?? latest;
          }
          return {'managed': true, 'latest': latest, 'version': '2.1.357'};
        };
    await pumpPage(tester);
    Future<void> settleRpc() async {
      await tester.pumpAndSettle();
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
    }

    await settleRpc();
    final menu = find.bySemanticsLabel('gpu, Core: Claude Code CLI');
    expect(find.textContaining('2.1.357'), findsOneWidget);
    Future<void> openUpdates() async {
      await tester.tap(find.bySemanticsLabel('gpu, CLI Updates'));
      await tester.pumpAndSettle();
      for (final label in [
        'Only Stable',
        'Always Latest',
        'Check for Updates',
      ]) {
        expect(find.text(label), findsOneWidget);
      }
      double top(String label) => tester.getTopLeft(find.text(label)).dy;
      double left(String label) => tester.getTopLeft(find.text(label)).dx;
      const heading = 'Auto-Update Channel';
      expect(top(heading), lessThan(top('Only Stable')));
      expect(left(heading), left('Check for Updates'));
      expect(left('Only Stable') - left(heading), 20);
      expect(
        left(heading) -
            tester
                .getTopLeft(
                  find
                      .ancestor(
                        of: find.text(heading),
                        matching: find.byType(GestureDetector),
                      )
                      .first,
                )
                .dx,
        lessThanOrEqualTo(10),
      );
      expect(left('Only Stable'), left('Always Latest'));
      expect(top('Only Stable'), lessThan(top('Always Latest')));
      expect(top('Always Latest'), lessThan(top('Check for Updates')));
    }

    expect(checks, isEmpty);
    await openUpdates();
    await tester.tap(find.text('Always Latest'));
    await settleRpc();
    expect(checks.single['latest'], true);
    await openUpdates();
    await tester.tap(find.text('Check for Updates'));
    await settleRpc();
    expect(checks.last, {'check': true});
    expect(checks.length, 2);
    await openUpdates();
    expect(find.text('Always Latest'), findsOneWidget);
    await tester.runAsync(gpu.close);
    await tester.pumpAndSettle();
    expect(find.text('CLI Updates'), findsNothing);
    expect(find.text('Always Latest'), findsNothing);
    await tester.tap(menu);
    await tester.pumpAndSettle();
    expect(find.text('CLI Updates'), findsNothing);
    expect(find.text('Check for Updates'), findsNothing);
    expect(find.textContaining('2.1.357'), findsNothing);
  });

  testWidgets('added from the page', (tester) async {
    await pumpPage(tester);
    await tester.tap(find.text('Add Server…'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byWidgetPredicate(
        (widget) => widget is IdeInputBox && widget.semanticsLabel == 'Host',
      ),
      'root@new.example',
    );
    await tester.enterText(
      find.byWidgetPredicate(
        (widget) =>
            widget is IdeInputBox && widget.semanticsLabel == 'Password',
      ),
      'hunter2',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(workspace.sshServers['root@new.example']!.hostName, 'new.example');
    expect(
      await secrets.read(SshPasswords.serverId('root@new.example')),
      'hunter2',
    );
    expect(find.text('root@new.example'), findsNWidgets(2));
  });

  testWidgets('removed, once asked: its password with it', (tester) async {
    await secrets.write(SshPasswords.serverId('prod'), 'secret');
    await pumpPage(tester);
    await tester.tap(find.text('Remove').first);
    await tester.pumpAndSettle();
    expect(find.text('Remove Production?'), findsOneWidget);
    await tester.tap(find.text('Remove').last);
    await tester.pumpAndSettle();
    expect(workspace.sshServers, isNot(contains('prod')));
    expect(find.text('Production'), findsNothing);
    expect(await secrets.read(SshPasswords.serverId('prod')), isNull);
  });

  testWidgets('each host\'s agents may act on this machine until turned '
      'off; one always allowed asked again', (tester) async {
    await pumpPage(tester);
    expect(find.text('Allow Remote Agents to Act on This Computer'), findsOne);
    expect(settings.localAccess('gpu'), isTrue);
    await tester.tap(find.text('gpu').last);
    await tester.pump();
    expect(settings.localAccess('gpu'), isFalse);
    expect(settings.localAccess('prod'), isTrue);

    settings.setRunsWithoutAsking('prod', true);
    await tester.pump();
    expect(find.text('Runs commands without asking'), findsOneWidget);
    await tester.tap(find.text('Ask Each Time'));
    await tester.pump();
    expect(settings.runsWithoutAsking('prod'), isFalse);
    expect(settings.localAccess('prod'), isTrue);
    expect(find.text('Ask Each Time'), findsNothing);
  });

  testWidgets('sharing local user skills is on by default and toggles in '
      'settings.json', (tester) async {
    final userSettings = UserSettings(p.join(dir.path, 'settings.json'));
    addTearDown(userSettings.dispose);
    await tester.runAsync(() => userSettings.load());

    Future<void> settle(bool Function() done) async {
      for (var i = 0; i < 100; i++) {
        if (done()) {
          await tester.pump();
          return;
        }
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
      fail('timed out');
    }

    tester.view.physicalSize = const Size(1000, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [AppLocalizations.delegate],
        home: Scaffold(
          body: SshSettingsPage(
            workspace: workspace,
            settings: userSettings,
            configHosts: () async => ['bastion'],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Share Local User Skills'), findsOneWidget);
    expect(
      RemoteSkillsSetting.enabled(userSettings[RemoteSkillsSetting.settingKey]),
      isTrue,
    );

    await tester.tap(find.text('Share Local User Skills'));
    await settle(() => userSettings[RemoteSkillsSetting.settingKey] == false);
    expect(
      RemoteSkillsSetting.enabled(userSettings[RemoteSkillsSetting.settingKey]),
      isFalse,
    );

    await tester.tap(find.text('Share Local User Skills'));
    await settle(
      () => !userSettings.values.containsKey(RemoteSkillsSetting.settingKey),
    );
    expect(
      RemoteSkillsSetting.enabled(userSettings[RemoteSkillsSetting.settingKey]),
      isTrue,
    );
  });
}
