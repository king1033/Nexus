import 'package:bao_remote/client.dart';
import 'package:baocode/l10n/l10n.dart';
import 'package:baocode/remote/open_remote.dart';
import 'package:baocode/remote/remote_browser.dart';
import 'package:baocode/remote/remote_status.dart';
import 'package:baocode/remote/ssh_host.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'a jump pin mismatch offers editing, never removing the target key',
    () async {
      final host = SshHosts(
        connect: (target, {onProgress}) async =>
            throw const SshConnectException(
              SshFailure.jumpHostKey,
              'The jump host fingerprint did not match.',
            ),
      );
      addTearDown(host.closeAll);
      final requests = <RemoteBrowseRequest>[];
      final editing = <String>[];
      final flow = OpenRemoteFlow(
        show: (_) {},
        browse: (request) async {
          requests.add(request);
          return null;
        },
        l10n: englishLocalizations,
        onOpen: (_) {},
        onEdit: editing.add,
        onForgetHostKey: (_) async => fail('Cannot clear the target key'),
        hosts: host,
        configHosts: () async => const [],
      );
      flow.startAt('me@target');
      final model = RemoteBrowserModel(requests.single);
      addTearDown(model.dispose);
      await model.connect();
      expect(model.phase, RemoteBrowserPhase.failed);
      expect(
        sshErrorText(model.connectError, englishLocalizations).$1,
        startsWith('The jump host Ed25519 fingerprint'),
      );
      final edit = model.failureActions.single;
      expect(edit.label, 'Edit');
      await edit.run();
      expect(editing, ['me@target']);
    },
  );
}
