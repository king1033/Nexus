import 'package:baocode/kernel/mock/mock_kernels.dart';
import 'package:baocode/workspace/preference_store.dart';
import 'package:baocode/workspace/workspace.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a launcher can reopen only exact saved visible SSH projects', () {
    const listed = 'ssh://dev/srv/app';
    const recent = 'ssh://dev/srv/recent';
    const hidden = 'ssh://dev/srv/hidden';
    final workspace = Workspace(
      kernels: [MockKernels.claudeCode],
      projects: const [Project('app', listed)],
    );
    addTearDown(workspace.dispose);
    workspace.noteIdeFolder(recent);
    workspace.noteIdeFolder(hidden);
    workspace.hideProject(const Project('hidden', hidden));

    expect(workspace.isSavedVisibleRemoteProject(listed), isTrue);
    expect(workspace.isSavedVisibleRemoteProject(recent), isTrue);
    for (final rejected in [
      hidden,
      '$listed/subdir',
      'ssh:///srv/app',
      '/tmp',
    ]) {
      expect(workspace.isSavedVisibleRemoteProject(rejected), isFalse);
    }
    expect(workspace.savedRemoteFoldersOn('dev'), [recent, listed]);
  });

  test(
    'removing an SSH host hides its recent-only folders across reloads',
    () async {
      const recent = 'ssh://dev/srv/recent';
      const hidden = 'ssh://dev/srv/hidden';
      const recentFile = '$recent/main.dart';
      final preferences = MemoryPreferenceStore({
        'sidebar': {
          'sshHosts': ['dev'],
        },
        'ide': {
          'recentFolders': [recent, hidden],
          'recentFiles': [recentFile],
        },
      });
      Future<Workspace> load() async {
        final workspace = Workspace(
          kernels: [MockKernels.claudeCode],
          preferences: preferences,
        );
        addTearDown(workspace.dispose);
        await workspace.load();
        return workspace;
      }

      final workspace = await load();
      workspace.hideProject(const Project('hidden', hidden));
      expect(workspace.isSavedVisibleRemoteFile(recentFile), isTrue);
      expect(workspace.isSavedVisibleRemoteFile('$recent/other.dart'), isFalse);
      workspace.removeSshHost('dev');
      expect(workspace.isSavedVisibleRemoteProject(recent), isFalse);
      expect(workspace.isSavedVisibleRemoteFile(recentFile), isFalse);

      final reopened = await load();
      expect(reopened.recentFolders, isEmpty);
      expect(reopened.isSavedVisibleRemoteProject(recent), isFalse);
      expect(reopened.isSavedVisibleRemoteFile(recentFile), isFalse);
      reopened.addSshHost('dev');
      expect(reopened.recentFolders, [recent]);
      expect(reopened.isSavedVisibleRemoteProject(recent), isTrue);
      expect(reopened.isSavedVisibleRemoteProject(hidden), isFalse);
      expect(reopened.isSavedVisibleRemoteFile(recentFile), isTrue);
    },
  );
}
