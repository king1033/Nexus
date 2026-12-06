import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bao_remote/client.dart';
import 'package:flutter_test/flutter_test.dart';

class _SshResult implements Process {
  _SshResult(int code, {String output = '', String error = ''})
    : exitCode = Future.value(code),
      stdout = Stream.value(utf8.encode(output)),
      stderr = Stream.value(utf8.encode(error)) {
    final input = StreamController<List<int>>(sync: true);
    input.stream.listen(received.addAll);
    stdin = IOSink(input.sink);
  }

  final received = <int>[];

  @override
  late final IOSink stdin;
  @override
  final Stream<List<int>> stdout;
  @override
  final Stream<List<int>> stderr;
  @override
  final Future<int> exitCode;
  @override
  int get pid => 1;
  @override
  bool kill([ProcessSignal signal = ProcessSignal.sigterm]) => false;
}

class _MissingBuild implements RemoteServerBinaries {
  final requested = <String>[];

  @override
  String get version => '1-test';

  @override
  Future<List<int>?> read(String platform) async {
    requested.add(platform);
    return null;
  }
}

class _BundledBuild extends _MissingBuild {
  @override
  Future<List<int>?> read(String platform) async {
    await super.read(platform);
    return [1, 2, 3];
  }
}

void main() {
  final target = SshTarget.parse('windows.example');
  const missingSh = "'sh' is not recognized as an internal or external command";
  final processes = <_SshResult>[];
  _SshResult start(int code, {String output = '', String error = ''}) {
    final process = _SshResult(code, output: output, error: error);
    processes.add(process);
    return process;
  }

  tearDown(() async {
    for (final process in processes) {
      await process.stdin.close();
    }
    processes.clear();
  });

  // Exercise the POSIX handshake on the Windows client too: no network or
  // remote shell is needed to check the exact upload and error handling.
  for (final gzip in [true, false]) {
    test('POSIX first upload sends ${gzip ? 'gzip' : 'raw'} bytes', () async {
      final binaries = _BundledBuild();
      late _SshResult remote;
      var connections = 0;
      final launcher = SshLauncher(
        ssh: 'fake-ssh',
        binaries: binaries,
        start: (_, args, {environment}) async {
          if (args.first == '-G') return start(0);
          expect(args.last, 'sh -s');
          connections++;
          return remote = start(
            1,
            output:
                'BAOCODE-PROBE Linux x86_64\n'
                '${gzip ? 'BAOCODE-GZIP\n' : ''}'
                'BAOCODE-HEADC\nBAOCODE-NEED\nBAOCODE-SEND\n',
            error: 'fixture could not write the build',
          );
        },
      );
      await expectLater(
        launcher.connect(target),
        throwsA(
          isA<SshConnectException>()
              .having((error) => error.failure, 'failure', SshFailure.server)
              .having(
                (error) => error.detail,
                'detail',
                contains('could not write the build'),
              ),
        ),
      );
      expect(connections, 1);
      expect(binaries.requested, ['linux-x64']);
      final bytes = gzip ? GZipCodec(level: 6).encode([1, 2, 3]) : [1, 2, 3];
      final trailer = [
        ...utf8.encode('${gzip ? 'gz' : 'raw'} ${bytes.length}\n'),
        ...bytes,
      ];
      expect(
        remote.received.sublist(remote.received.length - trailer.length),
        trailer,
      );
    });
  }

  test('cmd without sh falls back to probing the Windows host', () async {
    final commands = <String>[];
    final binaries = _MissingBuild();
    late _SshResult bootstrap;
    final launcher = SshLauncher(
      ssh: 'fake-ssh',
      binaries: binaries,
      start: (_, args, {environment}) async {
        if (args.first == '-G') return start(0);
        final command = args.last;
        commands.add(command);
        if (command.startsWith('powershell ')) {
          return start(0, output: 'BAOCODE-PROBE Windows AMD64\n');
        }
        // cmd returns 1 for bare sh and 255 for the inline bootstrap.
        return bootstrap = start(
          command == 'sh -s' ? 1 : 255,
          error: missingSh,
        );
      },
    );

    // Stop before uploading. Requesting a build proves PowerShell ran.
    await expectLater(
      launcher.connect(target),
      throwsA(
        isA<SshConnectException>().having(
          (error) => error.message,
          'message',
          contains('no server for Windows x64'),
        ),
      ),
    );
    expect(commands, [
      'sh -s',
      SshLauncher.powershellCommand(launcher.windowsProbeScript),
    ]);
    expect(utf8.decode(bootstrap.received), contains('BAOCODE-PROBE'));
    expect(binaries.requested, ['windows-x64']);
  });

  test(
    'first Windows upload and startup use the Nexus build directory',
    () async {
      final batches = <String>[];
      final commands = <String>[];
      final binaries = _BundledBuild();
      final launcher = SshLauncher(
        ssh: 'fake-ssh',
        binaries: binaries,
        useNexusBuildRoot: true,
        start: (executable, args, {environment}) async {
          if (args.first == '-G') return start(0);
          final batch = args.indexOf('-b');
          if (batch >= 0) {
            batches.add(await File(args[batch + 1]).readAsString());
            return start(0);
          }
          final command = args.last;
          commands.add(command);
          if (commands.length == 2) {
            return start(0, output: 'BAOCODE-PROBE Windows AMD64\n');
          }
          if (commands.length == 3) {
            return start(1, error: 'fixture stops here');
          }
          return start(1, error: missingSh);
        },
      );

      await expectLater(
        launcher.connect(target),
        throwsA(isA<SshConnectException>()),
      );
      expect(binaries.requested, ['windows-x64']);
      expect(launcher.serverPath, '.nexus-server-builds/1-test/baocode-server');
      expect(
        launcher.windowsServerPath,
        r'.nexus-server-builds\1-test\baocode-server.exe',
      );
      expect(launcher.windowsProbeScript, contains(launcher.windowsServerPath));
      expect(commands, hasLength(3));
      expect(batches.single, contains('-mkdir .nexus-server-builds\n'));
      expect(
        batches.single,
        contains('".nexus-server-builds/1-test/baocode-server.exe"'),
      );
      expect(
        launcher.windowsSessionScript('0123456789abcdef'),
        allOf(
          contains(launcher.windowsServerPath),
          contains(r'.baocode-server\run'),
        ),
      );
    },
  );

  for (final (error, failure) in [
    ('Permission denied (publickey).', SshFailure.authentication),
    ('Host key verification failed.', SshFailure.hostKey),
    ('Connection refused', SshFailure.unreachable),
  ]) {
    test('does not probe with PowerShell on $failure', () async {
      final commands = <String>[];
      final binaries = _MissingBuild();
      final launcher = SshLauncher(
        ssh: 'fake-ssh',
        binaries: binaries,
        start: (_, args, {environment}) async {
          if (args.first == '-G') return start(0);
          commands.add(args.last);
          return start(255, error: error);
        },
      );

      await expectLater(
        launcher.connect(target),
        throwsA(
          isA<SshConnectException>().having(
            (error) => error.failure,
            'failure',
            failure,
          ),
        ),
      );
      expect(commands, ['sh -s']);
      expect(binaries.requested, isEmpty);
    });
  }
}
