import 'package:bao_remote/client.dart' show SshCore, SshServer;
import 'package:baocode/kernel/agent_kernel.dart';
import 'package:baocode/kernel/claude_code/claude_code_kernel.dart';
import 'package:baocode/kernel/claude_code/claude_core_setting.dart';
import 'package:baocode/kernel/claude_code/mock_claude_code_transport.dart';
import 'package:baocode/kernel/mock/mock_kernels.dart';
import 'package:baocode/models/model_provider.dart';
import 'package:baocode/models/model_providers.dart';
import 'package:baocode/remote/remote_location.dart';
import 'package:baocode/remote/ssh_host.dart';
import 'package:baocode/workspace/preference_store.dart';
import 'package:baocode/workspace/workspace.dart';
import 'package:flutter_test/flutter_test.dart';

import '../kernel_test.dart' show FakeCli;

void main() {
  test(
    'a delayed SSH catalog cannot populate another host or the local picker',
    () async {
      final previous = (
        ClaudeCore.current,
        SshHosts.instance,
        ClaudeCodeKernel.modelCache,
      );
      addTearDown(() {
        ClaudeCore.current = previous.$1;
        SshHosts.instance = previous.$2;
        ClaudeCodeKernel.modelCache = previous.$3;
      });
      ClaudeCore.current = () => ClaudeCore.cli;
      ClaudeCodeKernel.modelCache = null;
      const destination = SshServer(
        hostName: 'example.invalid',
        core: SshCore.cli,
      );
      SshHosts.instance = SshHosts()
        ..savedServers = () => {'alpha': destination, 'beta': destination};
      final providers = ModelProviders.memory();
      final launches = <String?>[];
      ClaudeCodeKernel kernel(
        String? host, {
        String? savedModel,
        String? listed,
      }) {
        final result = ClaudeCodeKernel(
          MockKernels.claudeCode,
          KernelContext(
            cwd: host == null
                ? '/fixtures/app'
                : RemoteLocation.of(host, '/fixtures/app'),
            settings: {'model': ?savedModel},
          ),
          start: (launch) async {
            launches.add(launch.model);
            return FakeCli(
              answers: {
                'initialize': {
                  'commands': const [],
                  'models': [
                    if (listed != null)
                      {'value': listed, 'displayName': listed},
                  ],
                },
              },
            );
          },
          providers: providers,
        );
        addTearDown(result.dispose);
        return result;
      }

      Iterable<String> models(ClaudeCodeKernel value) =>
          value.model.options.map((o) => o.id);

      final local = kernel(null, listed: 'local-only');
      local.prepare();
      await pumpEventQueue();
      expect(models(local), contains('local-only'));
      final alpha = kernel(
        'alpha',
        savedModel: 'alpha-only',
        listed: 'alpha-only',
      );
      expect(alpha.model.selected, 'alpha-only');
      expect(models(alpha), isNot(contains('local-only')));
      alpha.prepare();
      await pumpEventQueue();
      expect(launches.last, 'alpha-only');
      expect(models(alpha), contains('alpha-only'));
      expect(models(kernel('beta')), ['default']);
      expect(models(kernel(null)), contains('local-only'));
      expect(models(kernel(null)), isNot(contains('alpha-only')));
    },
  );

  test(
    'local and identical SSH destinations remember separate models',
    () async {
      final previous = (
        ClaudeCore.current,
        SshHosts.instance,
        ModelProviders.current,
      );
      addTearDown(() {
        ClaudeCore.current = previous.$1;
        SshHosts.instance = previous.$2;
        ModelProviders.current = previous.$3;
      });
      ClaudeCore.current = () => ClaudeCore.cli;
      const destination = SshServer(
        hostName: 'example.invalid',
        core: SshCore.cli,
      );
      SshHosts.instance = SshHosts()
        ..savedServers = () => {'alpha': destination, 'beta': destination};
      final providers = ModelProviders.current = ModelProviders.memory(
        providers: [
          const ModelProvider(
            id: 'fixture',
            name: 'Fixture',
            protocol: ProviderProtocol.anthropic,
            models: [
              ProviderModel(id: 'one'),
              ProviderModel(id: 'two'),
            ],
          ),
        ],
      );
      await providers.setBuiltinHidden(true);
      final descriptor = KernelDescriptor(
        id: 'claude-code',
        label: 'Claude Code',
        description: '',
        icon: MockKernels.claudeCode.icon,
        create: (context) => ClaudeCodeKernel(
          MockKernels.claudeCode,
          context,
          start: (_) async => MockClaudeCodeTransport(),
          providers: providers,
        ),
      );
      final store = MemoryPreferenceStore();
      const local = Project('Local', '/fixtures/app');
      final alpha = Project(
        'Alpha',
        RemoteLocation.of('alpha', '/fixtures/app'),
      );
      final beta = Project('Beta', RemoteLocation.of('beta', '/fixtures/app'));

      Future<Workspace> open() async {
        final workspace = Workspace(
          projects: [local, alpha, beta],
          kernels: [descriptor],
          preferences: store,
        );
        addTearDown(workspace.dispose);
        await workspace.load();
        return workspace;
      }

      final workspace = await open();
      final localModel = workspace.startAgent(local).session.models!;
      expect(localModel.selected.id, modelRef('fixture', 'one'));
      localModel.onSelected(
        localModel.options.firstWhere(
          (o) => o.id == modelRef('fixture', 'two'),
        ),
      );

      final remoteModel = workspace.startAgent(alpha).session.models!;
      expect(remoteModel.selected.id, 'default');
      expect(
        remoteModel.options.any((o) => o.group?.id == builtinProviderId),
        isTrue,
      );
      remoteModel.onSelected(
        remoteModel.options.firstWhere(
          (o) => o.id == modelRef('fixture', 'one'),
        ),
      );
      await pumpEventQueue();

      final reloaded = await open();
      expect(reloaded.newAgentModelFor(local.path), modelRef('fixture', 'two'));
      expect(reloaded.newAgentModelFor(alpha.path), modelRef('fixture', 'one'));
      expect(reloaded.newAgentModelFor(beta.path), isNull);
      expect(
        reloaded.startAgent(local).session.models!.selected.id,
        modelRef('fixture', 'two'),
      );
      expect(
        reloaded.startAgent(alpha).session.models!.selected.id,
        modelRef('fixture', 'one'),
      );
      expect(reloaded.startAgent(beta).session.models!.selected.id, 'default');
    },
  );
}
