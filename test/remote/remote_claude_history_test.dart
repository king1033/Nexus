import 'dart:convert';
import 'dart:io';

import 'package:bao_remote/claude.dart' show ClaudeHistoryPage;
import 'package:bao_remote/client.dart' show RemoteException;
import 'package:bao_remote/local.dart' show ClaudeEnvironment;
import 'package:bao_remote/protocol.dart' show RemoteProtocol;
import 'package:baocode/kernel/agent_kernel.dart' show SessionRecord;
import 'package:baocode/remote/remote_claude.dart';
import 'package:baocode/remote/remote_location.dart';
import 'package:baocode/remote/ssh_host.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'remote_harness.dart';

void main() {
  late Directory temp;
  late Directory config;
  late String root;

  setUp(() {
    final sandbox = Directory.systemTemp.createTempSync(
      'nexus-remote-history-',
    );
    temp = Directory(sandbox.resolveSymbolicLinksSync());
    addTearDown(() => sandbox.deleteSync(recursive: true));
    final project = Directory(p.join(temp.path, 'project'))..createSync();
    root = project.path;
    config = Directory(p.join(temp.path, '.claude'))..createSync();
    ClaudeEnvironment.use({'CLAUDE_CONFIG_DIR': config.path});
    addTearDown(() => ClaudeEnvironment.use(null));
  });

  test('sessions match whether the remote project is opened via symlink or physical path', () async {
    final dataDir = Directory(p.join(temp.path, 'server'))..createSync();
    final previous = SshHosts.instance;
    final hosts = SshHosts.instance = SshHosts(
      connect: MemoryConnector(dataDir.path).call,
    );
    addTearDown(() async {
      await hosts.closeAll();
      SshHosts.instance = previous;
    });
    final symlink = Link(p.join(temp.path, 'home-link'))..createSync(root);

    void writeRemoteSession(
      String folder,
      String id,
      String cwd,
      String text,
      String timestamp,
    ) {
      File(p.join(config.path, 'projects', folder, '$id.jsonl'))
        ..createSync(recursive: true)
        ..writeAsStringSync(
          '${jsonEncode({
            'type': 'user',
            'uuid': 'u-$id',
            'sessionId': id,
            'cwd': cwd,
            'timestamp': timestamp,
            'message': {'role': 'user', 'content': text},
          })}\n',
        );
    }

    // Session recorded by Claude Code CLI with physical cwd.
    writeRemoteSession(
      'physical',
      'phys-only',
      root,
      'Recorded under physical path',
      '2026-10-01T10:00:00Z',
    );
    // Duplicate id across both dirs: newer copy should win.
    writeRemoteSession(
      'physical',
      'dup',
      root,
      'Older physical copy',
      '2026-10-02T10:00:00Z',
    );
    writeRemoteSession(
      'link',
      'dup',
      symlink.path,
      'Newer symlink copy',
      '2026-10-03T10:00:00Z',
    );
    // Session recorded with symlink cwd.
    writeRemoteSession(
      'link',
      'link-only',
      symlink.path,
      'Recorded under symlink path',
      '2026-10-04T10:00:00Z',
    );

    const catalog = ClaudeCatalog();
    final viaSymlink = RemoteLocation.of('dev', symlink.path);
    final viaPhysical = RemoteLocation.of('dev', root);

    final fromSymlink = await catalog.sessionsIn(viaSymlink);
    expect(
      [for (final s in fromSymlink) s.id],
      ['link-only', 'dup', 'phys-only'],
    );
    expect(fromSymlink[1].title, 'Newer symlink copy');
    expect(fromSymlink.every((s) => s.cwd == viaSymlink), isTrue);
    expect(await readClaudeHistory(fromSymlink.last), isNotEmpty);

    final fromPhysical = await catalog.sessionsIn(viaPhysical);
    expect(
      [for (final s in fromPhysical) s.id],
      ['link-only', 'dup', 'phys-only'],
    );
    expect(fromPhysical.every((s) => s.cwd == viaPhysical), isTrue);

    // Deleting a session discovered through the symlink removes it on the host.
    await catalog.delete('phys-only');
    expect(
      File(p.join(config.path, 'projects', 'physical', 'phys-only.jsonl'))
          .existsSync(),
      isFalse,
    );
  });

  File transcript() {
    final folder = Directory(p.join(config.path, 'projects', '-x'))
      ..createSync(recursive: true);
    return File(p.join(folder.path, 'search.jsonl'))..writeAsStringSync(
      [
        for (var i = 1; i <= 3; i++)
          jsonEncode({
            'type': 'user',
            'uuid': 'u$i',
            if (i > 1) 'parentUuid': 'u${i - 1}',
            'cwd': root,
            'message': {'role': 'user', 'content': 'Needle $i'},
          }),
      ].join('\n'),
    );
  }

  SessionRecord session(File file, String cwd) => SessionRecord(
    id: 'search',
    title: 'Search',
    updatedAt: DateTime(2026),
    cwd: cwd,
    path: file.path,
  );

  test('local history search stops using an index when its source moves or is deleted', () async {
    final file = transcript();
    final original = session(file, root);
    final pattern = RegExp('needle', caseSensitive: false);
    final hits = await searchClaudeEarlierHistory(
      original,
      pattern,
      before: 'u2',
    );
    expect(hits.map((hit) => (hit.promptUuid, hit.occurrences)), [('u1', 1)]);

    final destination = Directory(p.join(config.path, 'projects', '-moved'))
      ..createSync();
    final moved = file.renameSync(p.join(destination.path, 'search.jsonl'));
    expect(
      await searchClaudeEarlierHistory(original, pattern, before: 'u2'),
      isEmpty,
    );
    final relocated = session(moved, root);
    expect(
      await searchClaudeEarlierHistory(relocated, pattern, before: 'u2'),
      hasLength(1),
    );
    moved.deleteSync();
    expect(
      await searchClaudeEarlierHistory(relocated, pattern, before: 'u2'),
      isEmpty,
    );
  });

  test(
    'remote history search uses the owning host and preserves cursor and case',
    () async {
      final file = transcript();
      final dataDir = Directory(p.join(temp.path, 'search-server'))
        ..createSync();
      final previous = SshHosts.instance;
      final connector = MemoryConnector(dataDir.path);
      final hosts = SshHosts.instance = SshHosts(connect: connector.call);
      addTearDown(() async {
        await hosts.closeAll();
        SshHosts.instance = previous;
      });
      final remote = session(file, RemoteLocation.of('dev', root));
      final hits = await searchClaudeEarlierHistory(
        remote,
        RegExp('needle', caseSensitive: false),
        before: 'u3',
      );
      expect(connector.attempts, 1);
      expect(hits.map((hit) => (hit.promptUuid, hit.occurrences)), [
        ('u1', 1),
        ('u2', 1),
      ]);
      expect(
        await searchClaudeEarlierHistory(
          remote,
          RegExp('needle'),
          before: 'u3',
        ),
        isEmpty,
      );
      expect(
        await searchClaudeEarlierHistory(
          remote,
          RegExp('Needle'),
          before: 'missing',
        ),
        isEmpty,
      );

      // Same protocol as a server installed before this optional method.
      connector.links.single.server.peer.handlers.remove(
        RemoteProtocol.claudeSearchEarlier,
      );
      expect(
        await searchClaudeEarlierHistory(
          remote,
          RegExp('Needle'),
          before: 'u3',
        ),
        isEmpty,
      );
    },
  );

  test(
    'remote history search rejects non-session files and invalid patterns',
    () async {
      final file = transcript();
      final remote = await RemoteHarness.start();
      addTearDown(remote.close);
      final client = remote.client;
      final outside = file.copySync(p.join(temp.path, 'outside.jsonl'));
      await expectLater(
        client.claudeSearchEarlier(
          outside.path,
          RegExp('Needle'),
          before: 'u2',
        ),
        throwsA(
          isA<RemoteException>().having(
            (error) => error.message,
            'message',
            contains('Not a Claude project history file'),
          ),
        ),
      );
      await expectLater(
        client.peer.request(RemoteProtocol.claudeSearchEarlier, {
          'path': file.path,
          'pattern': '[',
          'before': 'u2',
        }),
        throwsFormatException,
      );
      expect(
        await client.claudeSearchEarlier(
          file.path,
          RegExp('x' * 4097),
          before: 'u2',
        ),
        isEmpty,
      );
    },
  );

  test('a turn the agent worked long at is cut within it, its calls '
      'with their results', () async {
    final remote = await RemoteHarness.start();
    addTearDown(remote.close);
    final client = remote.client;
    final sessions = Directory(p.join(config.path, 'projects', '-x'))
      ..createSync(recursive: true);
    final lines = <Map<String, Object?>>[];
    String? last;
    void add(String uuid, Map<String, Object?> entry) {
      lines.add({'uuid': uuid, 'parentUuid': ?last, ...entry});
      last = uuid;
    }

    Map<String, Object?> said(String message, Map<String, Object?> block) => {
      'type': 'assistant',
      'message': {
        'id': message,
        'role': 'assistant',
        'content': [block],
      },
    };
    Map<String, Object?> result(String call) => {
      'type': 'user',
      'message': {
        'role': 'user',
        'content': [
          {'type': 'tool_result', 'tool_use_id': call, 'content': 'x' * 400},
        ],
      },
    };

    add('u1', {
      'type': 'user',
      'cwd': root,
      'message': {'role': 'user', 'content': 'Go'},
    });
    for (var step = 1; step <= 4; step++) {
      // Two calls at once, a line each, the first answered before the
      // second is kept.
      add('a${step}a', said('m$step', {'type': 'tool_use', 'id': 't${step}a'}));
      add('r${step}a', result('t${step}a'));
      add('a${step}b', said('m$step', {'type': 'tool_use', 'id': 't${step}b'}));
      add('r${step}b', result('t${step}b'));
    }
    final file = File(p.join(sessions.path, 'long.jsonl'))
      ..writeAsStringSync(lines.map(jsonEncode).join('\n'));
    final projects = await client.claudeProjects();
    final path = projects.single.sessions.single.path;
    List<Object?> ids(ClaudeHistoryPage page) => [
      for (final entry in page.entries) entry['uuid'],
    ];

    // A single turn over `bytes` but under `maxSingleTurnBytes` stays whole.
    final whole = await client.claudeHistoryPage(path, turns: 10, bytes: 2000);
    expect(whole.earlier, isNull);
    expect(ids(whole), [for (final line in lines) line['uuid']]);

    // Past `maxSingleTurnBytes`, cut within the turn at the first line of a
    // message: not between a message's lines.
    final last2 = await client.claudeHistoryPage(
      path,
      turns: 10,
      bytes: 2000,
      maxSingleTurnBytes: 2000,
    );
    expect(ids(last2), [
      'a3a',
      'r3a',
      'a3b',
      'r3b',
      'a4a',
      'r4a',
      'a4b',
      'r4b',
    ]);
    expect(last2.earlier, 'a3a');

    final rest = await client.claudeHistoryPage(
      path,
      turns: 10,
      before: last2.earlier,
      bytes: 1 << 20,
    );
    expect(ids(rest), [
      'u1',
      'a1a',
      'r1a',
      'a1b',
      'r1b',
      'a2a',
      'r2a',
      'a2b',
      'r2b',
    ]);
    expect(rest.earlier, isNull);

    add('u2', {
      'type': 'user',
      'cwd': root,
      'message': {'role': 'user', 'content': 'Continue'},
    });
    add('a5', said('m5', {'type': 'text', 'text': 'Done'}));
    // End the old line first, then write a complete newer turn.
    file.writeAsStringSync(
      '\n${lines.skip(lines.length - 2).map(jsonEncode).join('\n')}',
      mode: FileMode.append,
    );
    final latest = await client.claudeHistoryPage(path, turns: 10, bytes: 2000);
    expect(ids(latest), ['u2', 'a5']);
    expect(latest.earlier, 'u2');
    final earlier = await client.claudeHistoryPage(
      path,
      turns: 10,
      before: latest.earlier,
      bytes: 2000,
    );
    expect(ids(earlier), ids(whole));
    expect(earlier.earlier, isNull);
  });
}
