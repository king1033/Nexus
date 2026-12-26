import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:bao_remote/acp.dart' show AgyModel;
import 'package:bao_remote/client.dart' show SshCore, SshServer;
import 'package:baocode/chat/chat_models.dart' show NoticeItem;
import 'package:baocode/chat/chat_session.dart';
import 'package:baocode/chat/composer/session_model_picker.dart';
import 'package:baocode/kernel/agent_kernel.dart';
import 'package:baocode/kernel/claude_code/claude_code_kernel.dart';
import 'package:baocode/kernel/claude_code/claude_core_setting.dart';
import 'package:baocode/kernel/claude_code/claude_code_transport.dart';
import 'package:baocode/kernel/claude_code/mock_claude_code_transport.dart';
import 'package:baocode/kernel/kernel_event.dart' show ItemUpserted;
import 'package:baocode/kernel/kernel_types.dart' show KernelTurn;
import 'package:baocode/kernel/mock/mock_kernels.dart';
import 'package:baocode/l10n/l10n.dart';
import 'package:baocode/models/model_provider.dart';
import 'package:baocode/models/model_providers.dart';
import 'package:baocode/remote/remote_location.dart';
import 'package:baocode/remote/ssh_host.dart';
import 'package:baocode/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../kernel_test.dart' show FakeCli;
import 'remote_harness.dart';

void main() {
  late ClaudeCore Function() previousCore;
  late SshHosts previousHosts;

  final agyProvider = ModelProvider(
    id: 'agy',
    name: 'Antigravity',
    protocol: ProviderProtocol.agy,
    models: const [ProviderModel(id: 'gemini-3-pro', label: 'Gemini 3 Pro')],
  );
  final antigravityApiProvider = ModelProvider(
    id: 'ag-api',
    name: 'Antigravity API',
    protocol: ProviderProtocol.antigravity,
    models: const [ProviderModel(id: 'claude-sonnet', label: 'Claude Sonnet')],
  );
  final customApiProvider = ModelProvider(
    id: 'deepseek',
    name: 'DeepSeek',
    protocol: ProviderProtocol.anthropic,
    baseUrl: 'https://api.deepseek.com/anthropic',
    models: const [ProviderModel(id: 'deepseek-chat', label: 'DeepSeek Chat')],
  );

  setUp(() {
    previousCore = ClaudeCore.current;
    previousHosts = SshHosts.instance;
    // Simulate a local computer without Claude CLI (local core is built-in).
    ClaudeCore.current = () => ClaudeCore.builtin;
    SshHosts.instance = SshHosts()
      ..savedServers = () => {
        'dev': const SshServer(hostName: '10.0.0.1', core: SshCore.auto),
        'cli-host': const SshServer(hostName: '10.0.0.2', core: SshCore.cli),
        'builtin-host': const SshServer(
          hostName: '10.0.0.3',
          core: SshCore.builtin,
        ),
      };
  });

  tearDown(() {
    ClaudeCore.current = previousCore;
    SshHosts.instance = previousHosts;
  });

  ClaudeCodeKernel makeKernel({
    required String cwd,
    required ModelProviders providers,
    Map<String, String> settings = const {},
    ClaudeTransportFactory? start,
    KernelWorkspace Function()? workspace,
  }) => ClaudeCodeKernel(
    MockKernels.claudeCode,
    KernelContext(cwd: cwd, settings: settings, workspace: workspace),
    start: start ?? MockClaudeCodeTransport.start,
    providers: providers,
  );

  test('SSH host on Automatic/CLI keeps Claude Code builtin models, Plan mode, '
      'and Approve for me even when local core is built-in and Antigravity is '
      'added', () {
    final providers = ModelProviders.memory(
      providers: [agyProvider, antigravityApiProvider],
    );
    final kernel = makeKernel(
      cwd: RemoteLocation.of('dev', '/home/me/app'),
      providers: providers,
    );
    addTearDown(kernel.dispose);

    // Claude Code's built-in option is offered and selected on SSH.
    expect(kernel.model.selected, 'default');
    expect(
      kernel.model.options.any((o) => o.group?.id == builtinProviderId),
      isTrue,
    );
    // Antigravity ACP is excluded on SSH; API upstream remains available.
    expect(
      kernel.model.options.any((o) => o.group?.id == agyProvider.id),
      isFalse,
    );
    expect(
      kernel.model.options.any((o) => o.group?.id == antigravityApiProvider.id),
      isTrue,
    );
    // Both Plan mode and Approve for me ("auto") stay available.
    expect(kernel.mode.options.map((o) => o.id), contains('plan'));
    expect(kernel.permission.options.map((o) => o.id), contains('auto'));
  });

  test('SSH project ignores a remembered Antigravity ACP model from a local '
      'session and falls back to remote Claude Code', () {
    final providers = ModelProviders.memory(providers: [agyProvider]);
    final kernel = makeKernel(
      cwd: RemoteLocation.of('cli-host', '/home/me/app'),
      providers: providers,
      settings: {
        KernelChoiceKind.model.name: modelRef(agyProvider.id, 'gemini-3-pro'),
      },
    );
    addTearDown(kernel.dispose);

    expect(kernel.model.selected, 'default');
    expect(kernel.mode.options.map((o) => o.id), contains('plan'));
    expect(kernel.permission.options.map((o) => o.id), contains('auto'));
  });

  test('SSH host forced to built-in core does not offer remote Claude Code '
      'and skips Antigravity ACP when picking the first upstream model', () {
    final providers = ModelProviders.memory(
      providers: [agyProvider, customApiProvider],
    );
    final kernel = makeKernel(
      cwd: RemoteLocation.of('builtin-host', '/home/me/app'),
      providers: providers,
    );
    addTearDown(kernel.dispose);

    expect(
      kernel.model.options.any((o) => o.group?.id == builtinProviderId),
      isFalse,
    );
    expect(
      kernel.model.selected,
      modelRef(customApiProvider.id, 'deepseek-chat'),
    );
    expect(kernel.permission.options.map((o) => o.id), isNot(contains('auto')));
  });

  test('SSH host forced to built-in core with only Antigravity ACP has no '
      'runnable model', () {
    final providers = ModelProviders.memory(providers: [agyProvider]);
    final kernel = makeKernel(
      cwd: RemoteLocation.of('builtin-host', '/home/me/app'),
      providers: providers,
    );
    addTearDown(kernel.dispose);

    expect(kernel.model.selected, isNull);
    expect(kernel.model.options, isEmpty);
  });

  test(
    'local project on built-in core still uses Antigravity ACP normally',
    () {
      final providers = ModelProviders.memory(providers: [agyProvider]);
      final kernel = makeKernel(cwd: '/Users/me/app', providers: providers);
      addTearDown(kernel.dispose);

      expect(kernel.model.selected, modelRef(agyProvider.id, 'gemini-3-pro'));
      expect(kernel.mode.options.map((o) => o.id), contains('plan'));
      kernel.mode.select('plan');
      expect(kernel.mode.selected, 'plan');
      expect(
        kernel.permission.options.map((o) => o.id),
        isNot(contains('auto')),
      );
    },
  );

  const gpuModel = AgyModel(
    'fixture-gpu',
    'Fixture GPU',
    efforts: ['low', 'high'],
  );
  const cpuModel = AgyModel('fixture-cpu', 'Fixture CPU');
  final gpuRef = modelRef('ssh-antigravity', gpuModel.id);
  final cpuRef = modelRef('ssh-antigravity', cpuModel.id);

  SshHosts connectedFixtures() {
    final temp = Directory(p.absolute('.tmp')).createTempSync('agy-models-');
    final connector = MemoryConnector(temp.path);
    final hosts = SshHosts.instance = SshHosts(connect: connector.call)
      ..savedServers = () => {
        'dev': const SshServer(hostName: '10.0.0.1'),
        'alias': const SshServer(hostName: '10.0.0.1'),
        'builtin': const SshServer(hostName: '10.0.0.1', core: SshCore.builtin),
      };
    addTearDown(() async {
      await hosts.closeAll();
      temp.deleteSync(recursive: true);
    });
    return hosts;
  }

  Iterable<String> modelIds(ClaudeCodeKernel kernel) =>
      kernel.model.options.map((option) => option.id);

  test('catalog follows the SSH alias and current connection', () async {
    final hosts = connectedFixtures();
    final dev = hosts['dev'];
    final alias = hosts['alias'];
    final devClient = await dev.reconnect();
    final aliasClient = await alias.reconnect();
    final providers = ModelProviders.memory(providers: [agyProvider]);
    final gpu = makeKernel(
      cwd: RemoteLocation.of('dev', '/project'),
      providers: providers,
    );
    final cpu = makeKernel(
      cwd: RemoteLocation.of('alias', '/project'),
      providers: providers,
    );
    final local = makeKernel(cwd: '/project', providers: providers);
    final unattended = makeKernel(
      cwd: RemoteLocation.of('dev', '/project'),
      providers: providers,
      workspace: () => const KernelWorkspace(folders: [], approvesAll: true),
    );
    for (final kernel in [gpu, cpu, local, unattended]) {
      addTearDown(kernel.dispose);
    }
    expect(modelIds(gpu), isNot(contains(gpuRef)));
    dev.publishAgyModels(aliasClient, [gpuModel]);
    expect(modelIds(gpu), isNot(contains(gpuRef)));
    dev.publishAgyModels(devClient, [gpuModel]);
    alias.publishAgyModels(aliasClient, [cpuModel]);
    expect(modelIds(gpu), contains(gpuRef));
    expect(modelIds(gpu), isNot(contains(cpuRef)));
    expect(modelIds(cpu), contains(cpuRef));
    expect(modelIds(cpu), isNot(contains(gpuRef)));
    expect(modelIds(local), isNot(contains(gpuRef)));
    expect(modelIds(unattended), isNot(contains(gpuRef)));
    expect(gpu.model.selected, 'default');
    expect(gpu.effort.optionsFor(gpuRef).map((option) => option.id), [
      'low',
      'high',
    ]);

    await dev.close();
    final replacement = await dev.reconnect();
    expect(modelIds(gpu), isNot(contains(gpuRef)));
    dev.publishAgyModels(devClient, [gpuModel]);
    expect(modelIds(gpu), isNot(contains(gpuRef)));
    dev.publishAgyModels(replacement, [gpuModel]);
    expect(modelIds(gpu), contains(gpuRef));
    expect(modelIds(cpu), contains(cpuRef));
  });

  test('an expired remembered ACP model cannot fall through to Claude Code or an upstream', () async {
    final launches = <ClaudeLaunch>[];
    final kernel = makeKernel(
      cwd: RemoteLocation.of('builtin-host', '/project'),
      providers: ModelProviders.memory(providers: [customApiProvider]),
      settings: {'model': gpuRef},
      start: (launch) async {
        launches.add(launch);
        return FakeCli();
      },
    );
    addTearDown(kernel.dispose);
    kernel.prepare();
    await pumpEventQueue();
    expect(launches, isEmpty);
    expect(kernel.health.message, contains('Check Antigravity'));
    expect(kernel.model.selected, gpuRef);
    expect(
      kernel.model.options.singleWhere((option) => option.id == gpuRef).label,
      contains('unavailable'),
    );
    expect(kernel.effort.optionsFor(gpuRef), isEmpty);
    final notice = kernel.events.firstWhere(
      (event) => event is ItemUpserted && event.item is NoticeItem,
    );
    kernel.send(const KernelTurn(id: 'blocked', text: 'kept here'));
    expect(
      ((await notice as ItemUpserted).item as NoticeItem).text,
      contains('Check Antigravity'),
    );
    await pumpEventQueue();
    expect(launches, isEmpty);
  });

  test('selection and effort launch on the owning host and expiry blocks a live transport', () async {
    final hosts = connectedFixtures();
    final host = hosts['dev'];
    final client = await host.reconnect();
    host.publishAgyModels(client, [gpuModel]);
    final launches = <ClaudeLaunch>[];
    final clis = <FakeCli>[];
    final usage = <String, Object?>{'totalTokens': 42, 'maxTokens': 0};
    final cwd = RemoteLocation.of('dev', '/project');
    final kernel = makeKernel(
      cwd: cwd,
      providers: ModelProviders.memory(),
      start: (launch) async {
        launches.add(launch);
        final cli = FakeCli(answers: {'get_context_usage': usage});
        clis.add(cli);
        return cli;
      },
    );
    addTearDown(kernel.dispose);
    expect(kernel.contextSize.optionsFor(gpuRef), isEmpty);
    kernel.contextSize.select(gpuRef, '400000');
    kernel.effort.select(gpuRef, 'not-offered');
    expect(kernel.model.selected, 'default');
    kernel.effort.select(gpuRef, 'high');
    expect(kernel.model.selected, gpuRef);
    kernel.send(const KernelTurn(id: 'first', text: 'use ACP'));
    await pumpEventQueue();
    expect(launches.single.cwd, cwd);
    expect(launches.single.agy, isTrue);
    expect(launches.single.model, gpuModel.id);
    expect(launches.single.effort, 'high');
    expect(launches.single.autocompact, isNull);
    expect(kernel.contextWindow, 0);
    final cli = clis.single;
    expect(cli.written.where((m) => m['type'] == 'user'), hasLength(1));
    usage['maxTokens'] = 1000000;
    cli.push({'type': 'result', 'subtype': 'success'});
    await pumpEventQueue();
    expect(kernel.contextWindow, 1000000);
    host.publishAgyModels(client, []);
    expect(kernel.contextWindow, 0);
    kernel.send(const KernelTurn(id: 'blocked', text: 'stay here'));
    await pumpEventQueue();
    expect(launches, hasLength(1));
    expect(cli.written.where((m) => m['type'] == 'user'), hasLength(1));
    expect(kernel.model.selected, gpuRef);
    kernel.model.select('default');
    expect(kernel.model.selected, 'default');
    kernel.send(const KernelTurn(id: 'allowed', text: 'switch explicitly'));
    await pumpEventQueue();
    expect(launches, hasLength(2));
    expect(launches.last.agy, isFalse);
    expect(
      clis.last.written.where((m) => m['type'] == 'user').map((m) => m['uuid']),
      ['allowed'],
    );
  });

  test(
    'a host with no other engine can send on the checked model by default',
    () async {
      final hosts = connectedFixtures();
      final host = hosts['builtin'];
      final client = await host.reconnect();
      final launches = <ClaudeLaunch>[];
      final kernel = makeKernel(
        cwd: RemoteLocation.of('builtin', '/project'),
        providers: ModelProviders.memory(),
        start: (launch) async {
          launches.add(launch);
          return FakeCli();
        },
      );
      addTearDown(kernel.dispose);
      expect(kernel.model.options, isEmpty);
      host.publishAgyModels(client, [gpuModel]);
      expect(kernel.model.selected, gpuRef);
      kernel.send(const KernelTurn(id: 'first', text: 'use the only model'));
      host.publishAgyModels(client, []);
      await pumpEventQueue();
      expect(launches, isEmpty);
      expect(kernel.model.selected, gpuRef);
      host.publishAgyModels(client, [gpuModel]);
      kernel.send(
        const KernelTurn(id: 'second', text: 'use the checked model'),
      );
      await pumpEventQueue();
      expect(launches.single.agy, isTrue);
      expect(launches.single.model, gpuModel.id);
    },
  );

  testWidgets('chat model picker displays and selects only this host catalog', (
    tester,
  ) async {
    final hosts = connectedFixtures();
    final shots = Platform.environment['NEXUS_ACP_MODEL_SHOTS'];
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
        await (FontLoader(
          'MaterialIcons',
        )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
      });
    }
    tester.view.physicalSize = const Size(760, 460);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dev = hosts['dev'];
    final alias = hosts['alias'];
    final devClient = await dev.reconnect();
    alias.publishAgyModels(await alias.reconnect(), [cpuModel]);
    final session = ChatSession(
      kernel: MockKernels.claudeCode,
      kernels: [MockKernels.claudeCode],
      kernelContext: KernelContext(cwd: RemoteLocation.of('dev', '/project')),
      historyCount: 0,
    );
    addTearDown(session.dispose);
    const frame = ValueKey('model-picker-frame');
    final theme = buildAppTheme();
    await tester.pumpWidget(
      MaterialApp(
        theme: shots == null
            ? theme
            : theme.copyWith(
                textTheme: theme.textTheme.apply(fontFamily: 'Snapshot'),
              ),
        localizationsDelegates: const [AppLocalizations.delegate],
        builder: (context, child) => RepaintBoundary(key: frame, child: child),
        home: Scaffold(
          body: Center(
            child: ListenableBuilder(
              listenable: session,
              builder: (context, _) => SessionModelPicker(session: session),
            ),
          ),
        ),
      ),
    );
    dev.publishAgyModels(devClient, [gpuModel]);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(SessionModelPicker));
    await tester.pumpAndSettle();
    // Categories: Claude Code's own models first, then Antigravity's host
    // models; viewing a category does not pick a model.
    expect(find.text('Antigravity'), findsOneWidget);
    expect(find.text('Fixture GPU'), findsNothing);
    final pickedBefore = session.models!.selected.id;
    await tester.tap(find.text('Antigravity'));
    await tester.pumpAndSettle();
    expect(session.models!.selected.id, pickedBefore);
    expect(find.text('Fixture GPU'), findsOneWidget);
    expect(find.text('Fixture CPU'), findsNothing);
    if (shots != null) {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(frame),
      );
      await tester.runAsync(() async {
        final image = await boundary.toImage();
        final bytes = await image.toByteData(format: ImageByteFormat.png);
        File(p.join(shots, 'ssh-model-picker.png'))
            .writeAsBytesSync(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }
    await tester.tap(find.text('Fixture GPU'));
    await tester.pumpAndSettle();
    expect(session.models?.selected.id, gpuRef);
    dev.publishAgyModels(devClient, []);
    await tester.pumpAndSettle();
    expect(find.text('fixture-gpu (unavailable)'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
