// Run with Dart from the repository root:
//   dart packages/bao_remote/tool/server_builds_test.dart
// Compiles the CLI and applies pruning only under a disposable fixture home.
import 'dart:convert';
import 'dart:io';

import 'package:bao_remote/server.dart';
import 'package:path/path.dart' as p;

void check(bool condition, String message) {
  if (!condition) throw StateError(message);
}

Future<void> main() async {
  final repository = File.fromUri(Platform.script).parent.parent.parent.parent;
  final temporary = Directory(p.join(repository.path, '.tmp'))
    ..createSync(recursive: true);
  final home = temporary.createTempSync('server-builds-test-');
  try {
    await exercise(home, repository);
    stdout.writeln('Nexus server build retention fixture passed.');
  } finally {
    await home.delete(recursive: true);
  }
}

Future<void> exercise(Directory home, Directory repository) async {
  final root = Directory(p.join(home.path, nexusServerBuildRoot));
  final binaryName = Platform.isWindows
      ? 'baocode-server.exe'
      : 'baocode-server';
  File binary(String name) => File(p.join(root.path, name, binaryName));
  final executable = binary('current');
  await executable.parent.create(recursive: true);
  final compiled = await Process.run(Platform.resolvedExecutable, [
    'compile',
    'exe',
    '-o',
    executable.path,
    'packages/bao_remote/bin/baocode_server.dart',
  ], workingDirectory: repository.path);
  check(compiled.exitCode == 0, '${compiled.stdout}\n${compiled.stderr}');

  final environment = {'HOME': home.path, 'USERPROFILE': home.path};
  Future<ProcessResult> run(List<String> arguments) => Process.run(
    executable.path,
    arguments,
    environment: environment,
    workingDirectory: home.path,
  );
  final onlyApply = await run(['--apply']);
  check(
    onlyApply.exitCode == 64,
    'Standalone --apply must return a usage error',
  );
  final extra = await run(['--prune-builds', '--apply', '--session']);
  check(extra.exitCode == 64, 'Apply accepts only its exact invocation');
  final unregistered = await run(['--prune-builds']);
  check(
    unregistered.exitCode != 0,
    'Pruning requires a registered current build',
  );
  check(
    (await root.list().length) == 1,
    'Pre-registration preview wrote metadata',
  );

  Future<File> own(String name, int day) async {
    final file = binary(name);
    await file.create(recursive: true);
    await file.writeAsString('fixture binary');
    final build = await ServerBuilds.forExecutable(file.path, home.path);
    await (await build!.lease()).close();
    await file.setLastModified(DateTime.utc(2020, 1, day));
    return file;
  }

  final old = await own('old', 1);
  final newest = await own('newest', 4);
  final tieWinner = await own('tie-z', 3);
  final tieLoser = await own('tie-a', 3);
  final extraFile = await own('with-extra', 1);
  final note = File(p.join(extraFile.parent.path, 'notes.txt'));
  await note.writeAsString('untouched');
  final unowned = await binary('unregistered').create(recursive: true);
  final legacy = await File(
    p.join(home.path, '.baocode-server', '1', binaryName),
  ).create(recursive: true);
  check(
    await ServerBuilds.forExecutable(legacy.path, home.path) == null,
    'Shared BaoCode root must be ignored',
  );

  final outside = await Directory(p.join(home.path, 'outside')).create();
  final linked = await Link(p.join(root.path, 'linked-dir'))
      .create(outside.path);
  final outsideNote = await File(p.join(outside.path, 'notes.txt')).create();
  final linkedBinary = await own('linked-binary', 1);
  await linkedBinary.delete();
  final ordinaryLink = await Link(linkedBinary.path).create(outsideNote.path);
  await executable.setLastModified(DateTime.utc(2020));

  final server = await Process.start(
    executable.path,
    const [],
    environment: environment,
    workingDirectory: home.path,
  );
  final errors = server.stderr.transform(utf8.decoder).join();
  try {
    final hello = server.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .first;
    server.stdin.writeln(
      jsonEncode({
        'jsonrpc': '2.0',
        'id': 1,
        'method': RemoteProtocol.initialize,
      }),
    );
    await server.stdin.flush();
    final line = await hello.timeout(const Duration(seconds: 15));
    check(
      (jsonDecode(line) as Map)['result'] != null,
      'Normal startup failed: $line',
    );
    check(await old.exists(), 'Normal startup removed a build');

    final preview = await run(['--prune-builds']);
    final plan = '${preview.stdout}';
    check(preview.exitCode == 0, '${preview.stderr}');
    check(plan.contains('Keep current: ${executable.parent.path}'), plan);
    check(plan.contains('Keep rollback: ${newest.parent.path}'), plan);
    check(plan.contains('Keep rollback: ${tieWinner.parent.path}'), plan);
    check(plan.contains('Would remove: ${old.parent.path}'), plan);
    check(plan.contains('Would remove: ${tieLoser.parent.path}'), plan);
    check(RegExp('Would remove:').allMatches(plan).length == 2, plan);
    check(
      await old.exists() && await tieLoser.exists(),
      'Preview removed a build',
    );

    final busy = await run(['--prune-builds', '--apply']);
    check(
      busy.exitCode != 0 &&
          '${busy.stderr}'.contains('Cannot lock Nexus builds'),
      'Apply did not report an active lease: ${busy.stdout} ${busy.stderr}',
    );
    check(await old.exists(), 'Busy apply removed a build');
  } finally {
    await server.stdin.close();
    final stopped = await server.exitCode.timeout(
      const Duration(seconds: 15),
      onTimeout: () {
        server.kill();
        return server.exitCode;
      },
    );
    check(stopped == 0, 'Normal server exit $stopped: ${await errors}');
  }

  final lock = File(p.join(root.path, '.retention-lock'));
  final savedLock = await lock.rename('${lock.path}.saved');
  final lockLink = await Link(lock.path).create(outsideNote.path);
  final invalidLock = await run(['--prune-builds', '--apply']);
  check(
    invalidLock.exitCode != 0 && '${invalidLock.stderr}'.contains('invalid'),
    'Apply accepted a linked lock: ${invalidLock.stdout} ${invalidLock.stderr}',
  );
  check(
    await old.exists() && await outsideNote.exists(),
    'Invalid lock changed files',
  );
  await lockLink.delete();
  await savedLock.rename(lock.path);

  final applied = await run(['--prune-builds', '--apply']);
  check(applied.exitCode == 0, '${applied.stderr}');
  check(
    !await old.parent.exists() && !await tieLoser.parent.exists(),
    '${applied.stdout}',
  );
  for (final file in [
    executable,
    newest,
    tieWinner,
    note,
    unowned,
    legacy,
    outsideNote,
  ]) {
    check(await file.exists(), 'Apply removed ${file.path}');
  }
  check(
    await linked.exists() && await ordinaryLink.exists(),
    'Apply removed a link',
  );
  final repeated = await run(['--prune-builds', '--apply']);
  check(
    repeated.exitCode == 0 && !'${repeated.stdout}'.contains('Removed:'),
    'Repeated apply changed the result: ${repeated.stdout} ${repeated.stderr}',
  );
}
