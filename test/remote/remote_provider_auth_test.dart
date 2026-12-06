import 'package:baocode/chat/chat_models.dart';
import 'package:baocode/kernel/agent_kernel.dart';
import 'package:baocode/kernel/claude_code/claude_code_kernel.dart';
import 'package:baocode/kernel/claude_code/claude_code_transport.dart';
import 'package:baocode/kernel/kernel_event.dart';
import 'package:baocode/kernel/kernel_types.dart';
import 'package:baocode/kernel/mock/mock_kernels.dart';
import 'package:baocode/models/model_provider.dart';
import 'package:baocode/models/model_providers.dart';
import 'package:baocode/remote/remote_location.dart';
import 'package:flutter_test/flutter_test.dart';

import '../kernel_test.dart' show FakeCli;

const _providers = [
  ModelProvider(
    id: 'agy',
    name: 'Antigravity',
    protocol: ProviderProtocol.agy,
    models: [ProviderModel(id: 'fixture-model')],
  ),
  ModelProvider(
    id: 'gateway',
    name: 'Gateway',
    protocol: ProviderProtocol.anthropic,
    baseUrl: 'https://gateway.invalid',
    models: [ProviderModel(id: 'fixture-model')],
  ),
];

void main() {
  const authError = 'Authentication required';
  for (final model in [
    'default',
    '@gateway/fixture-model',
    '@agy/fixture-model',
  ]) {
    final agy = model.startsWith('@agy/');
    // SSH ACP is not yet exposed in the model picker. Its transport is
    // covered separately; use locally selectable ACP for the kernel notices.
    final cwd = agy
        ? '/project'
        : RemoteLocation.of('fixture-host', '/project');
    for (final exits in [false, true]) {
      test(
        '$model uses the right hint on ${exits ? 'exit' : 'failed turn'}',
        () async {
          final cli = FakeCli();
          final launches = <ClaudeLaunch>[];
          final kernel = ClaudeCodeKernel(
            MockKernels.claudeCode,
            KernelContext(cwd: cwd, settings: {'model': model}),
            start: (launch) async {
              launches.add(launch);
              return cli;
            },
            providers: ModelProviders.memory(providers: _providers),
            providerEnvironment: (_, _) async => {},
          );
          addTearDown(kernel.dispose);
          final notices = <String>[];
          final listener = kernel.events.listen((event) {
            if (event case ItemUpserted(item: NoticeItem(:final text))) {
              notices.add(text);
            }
          });
          addTearDown(listener.cancel);
          kernel.send(const KernelTurn(id: 'turn', text: 'test'));
          await pumpEventQueue();
          expect(launches.single.agy, agy);
          expect(cli.users, hasLength(1));
          cli.push(
            exits
                ? {'type': ClaudeExit.type, 'code': 1, 'stderr': authError}
                : {
                    'type': 'result',
                    'subtype': 'error_during_execution',
                    'is_error': true,
                    'result': authError,
                    if (agy) 'agy_error': 'sign_in_required',
                  },
          );
          await pumpEventQueue();
          final text = exits ? kernel.health.message : notices.last;
          if (model == 'default') {
            expect(
              text,
              contains('Claude Code on fixture-host is not logged in'),
            );
          } else if (agy) {
            expect(text, contains('Sign in to Antigravity in Settings'));
            expect(text, isNot(contains('Claude Code')));
            if (exits) {
              expect(notices, contains('Antigravity stopped unexpectedly'));
            }
          } else {
            expect(text, exits ? 'Claude Code stopped' : authError);
          }
        },
      );
    }
  }
}
