import 'dart:io';

import 'package:baocode/kernel/antigravity/agy_runtime.dart';
import 'package:baocode/kernel/antigravity/agy_runtime_io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  test('local ACP model discovery reports its account and supports old CLIs', () async {
    final workspaceTemp = await Directory(p.absolute('.tmp')).create();
    final root = await workspaceTemp.createTemp('agy-account-');
    addTearDown(() => root.delete(recursive: true));
    final suffix = Platform.isWindows ? '.exe' : '';
    final bin = await Directory(p.join(root.path, 'bin', 'test'))
        .create(recursive: true);
    final flutter = Platform.environment['FLUTTER_ROOT'];
    final dart = flutter == null
        ? 'dart$suffix'
        : p.join(flutter, 'bin', 'cache', 'dart-sdk', 'bin', 'dart$suffix');
    final built = await Process.run(dart, [
      'compile',
      'exe',
      'test/fixtures/agy/fake_agent.dart',
      '-o',
      p.join(bin.path, 'antigravity$suffix'),
    ]);
    expect(built.exitCode, 0, reason: '${built.stdout}\n${built.stderr}');
    await File(p.join(root.path, 'bin', 'current')).writeAsString('test');
    final runtime = LocalAgyRuntime(
      root: root.path,
      environment: () async => {
        ...Platform.environment,
        'HOME': root.path,
        'NEXUS_TEST_ACP_TRACE': p.join(root.path, 'trace.jsonl'),
      },
      probeCredential: ({required environment, required geminiDir}) async =>
          null,
    );
    addTearDown(runtime.stopAll);
    await Directory(runtime.home).create();
    final token = File(
      p.join(
        root.path,
        '.gemini',
        'antigravity-cli',
        'antigravity-oauth-token',
      ),
    );
    await token.parent.create(recursive: true);
    await token.writeAsString('synthetic-fixture');
    await File(p.join(runtime.home, 'catalog')).writeAsString('account-model');
    await File(p.join(runtime.home, 'account'))
        .writeAsString('account@example.test');
    expect((await runtime.models()).single.id, 'account-model-fast');
    expect(runtime.signedInAccount, 'account@example.test');

    final quota = await runtime.quota();
    expect(quota.groups.single.buckets.single.remainingFraction, 0.75);
    expect(await runtime.quota(), same(quota));
    expect(runtime.cachedQuota, same(quota));

    final reopened = LocalAgyRuntime(root: root.path);
    expect(reopened.signedInAccount, 'account@example.test');
    expect((await reopened.models()).single.id, 'account-model-fast');

    // A transient network failure while validating the token is not a sign-out.
    final networkError = File(p.join(runtime.home, 'network-auth-error'));
    await networkError.create();
    await expectLater(
      runtime.models(refresh: true),
      throwsA(
        isA<AgyUnavailable>()
            .having((e) => e.signIn, 'signIn', false)
            .having(
              (e) => e.message,
              'message',
              'Antigravity listed no models',
            ),
      ),
    );
    expect(runtime.signedInAccount, 'account@example.test');
    await expectLater(
      runtime.quota(refresh: true),
      throwsA(
        isA<AgyUnavailable>()
            .having((e) => e.signIn, 'signIn', false)
            .having(
              (e) => e.message,
              'message',
              'Antigravity did not report its quota',
            ),
      ),
    );
    expect(runtime.signedInAccount, 'account@example.test');
    expect(runtime.cachedQuota, isNotNull);
    expect(File(p.join(root.path, 'account_cache.json')).existsSync(), isTrue);
    await networkError.delete();

    // Old CLIs without --log-file still report quota through `usage --json`.
    await File(p.join(runtime.home, 'legacy-usage')).create();
    final legacyQuota = await runtime.quota(refresh: true);
    expect(legacyQuota.groups.single.buckets.single.remainingFraction, 0.75);
    await File(p.join(runtime.home, 'legacy-usage')).delete();

    await File(p.join(runtime.home, 'legacy-models')).create();
    final refresh = runtime.models(refresh: true);
    expect(runtime.models(refresh: true), same(refresh));
    expect(await refresh, hasLength(1));
    expect(runtime.signedInAccount, isNull);

    final failed = File(p.join(runtime.home, 'fail-models'));
    await failed.create();
    await expectLater(
      runtime.models(refresh: true),
      throwsA(isA<AgyUnavailable>()),
    );
    expect(await runtime.models(), hasLength(1));
    await failed.delete();
    await File(p.join(runtime.home, 'require-sign-in')).create();
    await expectLater(
      runtime.models(refresh: true),
      throwsA(
        isA<AgyUnavailable>()
            .having((error) => error.signIn, 'signIn', true)
            .having((error) => error.detail, 'detail', isNull),
      ),
    );
    expect(runtime.signedInAccount, isNull);
    expect(runtime.cachedQuota, isNull);
    expect(File(p.join(root.path, 'account_cache.json')).existsSync(), isFalse);
  });
}
