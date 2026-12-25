import 'dart:io';

import 'package:bao_agent/src/config/settings.dart';
import 'package:bao_agent/src/permissions/decision.dart';
import 'package:bao_agent/src/permissions/permission_engine.dart';
import 'package:bao_agent/src/permissions/rules.dart';
import 'package:bao_agent/src/permissions/shell_command.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../support/harness.dart';

void main() {
  group('ShellCommand', () {
    test('split at operators outside quotes', () {
      final parsed = ShellCommand.parse(
        'cd src && npm test || echo "a && b"; ls | wc -l & true\nfalse',
      );
      expect(parsed.commands, [
        'cd src',
        'npm test',
        'echo "a && b"',
        'ls',
        'wc -l',
        'true',
        'false',
      ]);
      expect(parsed.hasSubstitution, isFalse);
      expect(parsed.unbalanced, isFalse);
    });

    test('substitutions, redirects, open quotes, comments', () {
      expect(ShellCommand.parse(r'echo $(whoami)').hasSubstitution, isTrue);
      expect(ShellCommand.parse('echo `id`').hasSubstitution, isTrue);
      expect(
        ShellCommand.parse('diff <(ls a) <(ls b)').hasSubstitution,
        isTrue,
      );
      expect(ShellCommand.parse(r"echo '$(not)'").hasSubstitution, isFalse);
      final redirected = ShellCommand.parse('ls > out.txt 2>/dev/null >> log');
      expect(redirected.redirects, ['out.txt', '/dev/null', 'log']);
      expect(redirected.redirectsOnlyToNull, isFalse);
      expect(ShellCommand.parse('ls 2>/dev/null').redirectsOnlyToNull, isTrue);
      expect(ShellCommand.parse('ls 2>&1').redirects, isEmpty);
      expect(ShellCommand.parse('echo "open').unbalanced, isTrue);
      expect(ShellCommand.parse('ls # && rm -rf /').commands, ['ls']);
      expect(ShellCommand.parse('echo a\\\nb').commands, ['echo ab']);
    });

    test('a heredoc is input: its lines are not commands', () {
      final commit = ShellCommand.parse(
        "git commit -F - <<'MSG'\nFix it; rm -rf /\n\n"
        'Co-Authored-By: A <a@b.c>\nMSG\ngit status',
      );
      expect(commit.commands, ["git commit -F - <<'MSG'", 'git status']);
      expect(commit.redirects, isEmpty);
      expect(commit.hasSubstitution, isFalse);
      // Unquoted, it is expanded: a substitution in it runs.
      expect(
        ShellCommand.parse('cat <<END\n\$(whoami)\nEND').hasSubstitution,
        isTrue,
      );
      expect(
        ShellCommand.parse("cat <<'END'\n\$(whoami)\nEND").hasSubstitution,
        isFalse,
      );
      final written = ShellCommand.parse(
        'cat <<-END > out.txt\n\tx\n\tEND\nls',
      );
      expect(written.commands, ['cat <<-END > out.txt', 'ls']);
      expect(written.redirects, ['out.txt']);
      expect(ShellCommand.parse("cat <<< 'a b'\nls").commands, [
        "cat <<< 'a b'",
        'ls',
      ]);
    });

    test(
      'words: quotes taken off, assignments before the program left out',
      () {
        expect(ShellCommand.tokenize(r'''grep -r "a b" 'c d' e\ f'''), [
          'grep',
          '-r',
          'a b',
          'c d',
          'e f',
        ]);
        expect(
          ShellCommand.parse('FOO=1 BAR="x y" npm run build').words.single,
          ['npm', 'run', 'build'],
        );
      },
    );

    test('double-quoted backslashes only escape what the shell escapes', () {
      expect(ShellCommand.tokenize(r'ls "C:\work\app\lib"'), [
        'ls',
        r'C:\work\app\lib',
      ]);
      expect(ShellCommand.parse(r'ls "C:\work\app\lib"').words.single, [
        'ls',
        r'C:\work\app\lib',
      ]);
      expect(ShellCommand.tokenize(r'echo "a\"b \$c \\d `e"'), [
        'echo',
        r'a"b $c \d `e',
      ]);
      expect(
        ShellCommand.parse(r'ls "C:\work\app\lib" > "D:\out\a.txt"').redirects,
        [r'D:\out\a.txt'],
      );
    });

    test('the prefix a rule is made of', () {
      expect(ShellCommand.prefix('git commit -m "x"'), 'git commit');
      expect(ShellCommand.prefix('npm run build -- --prod'), 'npm run build');
      expect(ShellCommand.prefix('python3 -m pytest -q'), 'python3 -m pytest');
      expect(ShellCommand.prefix('git --no-pager log'), 'git');
      expect(ShellCommand.prefix('NODE_ENV=x node app.js'), 'node');
      expect(ShellCommand.prefix('make'), 'make');
    });

    test('what only reads', () {
      for (final command in [
        'ls -la',
        'cat a | grep b | head -5',
        'git status && git log --oneline -5',
        'git -C sub diff HEAD~1',
        'git branch',
        'git branch --list "feat/*"',
        'git remote -v',
        'git config --get user.name',
        'git stash list',
        'find . -name "*.dart"',
        'sed -n 1,5p file',
        'npm ls',
        'gh pr view 12',
        'docker ps',
        'command -v flutter',
        'xargs cat',
        'printenv PATH',
        'ls 2>/dev/null',
      ]) {
        expect(isReadOnlyCommand(command), isTrue, reason: command);
      }
      for (final command in [
        'rm a',
        'git commit -m x',
        'git branch new-one',
        'git branch -D old',
        'git config user.name x',
        'git stash',
        'git tag v1',
        'find . -delete',
        'find . -exec rm {} \\;',
        'sed -i s/a/b/ f',
        'sed -ni p f',
        'sort -o out in',
        'ls > out.txt',
        r'echo $(rm x)',
        'env rm x',
        'npm install',
        'xargs rm',
        'echo "unbalanced',
        '',
      ]) {
        expect(isReadOnlyCommand(command), isFalse, reason: command);
      }
    });

    test('what is dangerous', () {
      bool dangerous(String command) =>
          ShellCommand.parse(command).words
              .any((w) => isDangerousWords(w, home: '/Users/me'));
      for (final command in [
        'rm -rf /',
        'rm -rf ~',
        'rm -fr /Users/me',
        r'rm -r $HOME',
        'rm -rf *',
        'rm -rf .',
        'sudo ls',
        'dd if=/dev/zero of=/dev/disk2',
        'mkfs.ext4 /dev/sda1',
        'cd x && rm -rf /*',
      ]) {
        expect(dangerous(command), isTrue, reason: command);
      }
      for (final command in [
        'rm -rf build',
        'rm file',
        'dd if=a of=b',
        'ls /',
      ]) {
        expect(dangerous(command), isFalse, reason: command);
      }
    });
  });

  group('rules', () {
    PermissionRule rule(String text, [String behavior = 'allow']) =>
        PermissionRule.parse(SourcedRule(text, behavior, SettingsSource.user));

    test('parsed: the tool, its content, aliases', () {
      final bash = rule('Bash(npm run test:*)');
      expect(bash.tool, 'Bash');
      expect(bash.content, 'npm run test:*');
      expect(bash.wholeTool, isFalse);
      expect(rule('Bash(*)').wholeTool, isTrue);
      expect(rule('Bash()').wholeTool, isTrue);
      expect(rule('WebFetch').wholeTool, isTrue);
      expect(rule('Task(Explore)').isFor('Agent'), isTrue);
      expect(rule('mcp__github').isFor('mcp__github__create_issue'), isTrue);
      expect(rule('mcp__github__*').isFor('mcp__github__create_issue'), isTrue);
      expect(
        rule('mcp__github__x').isFor('mcp__github__create_issue'),
        isFalse,
      );
      expect(rule('mcp__git').isFor('mcp__github__create_issue'), isFalse);
    });

    test('Bash rules: prefixes, wildcards, assignments', () {
      expect(
        bashRuleMatches('npm run test:*', 'npm run test -- --watch'),
        isTrue,
      );
      expect(bashRuleMatches('npm run test:*', 'npm run test'), isTrue);
      expect(bashRuleMatches('npm run test:*', 'npm run testing'), isFalse);
      expect(bashRuleMatches('git log *', 'git log --oneline'), isTrue);
      expect(bashRuleMatches('git log *', 'git log'), isTrue);
      expect(bashRuleMatches('ls', 'ls'), isTrue);
      expect(bashRuleMatches('ls', 'ls -la'), isFalse);
      expect(bashRuleMatches('* --version', 'node --version'), isTrue);
      expect(bashRuleMatches('npm test:*', 'CI=1 npm test'), isTrue);
    });

    test('path rules: from the root, home, settings folder, anywhere', () {
      bool matches(String content, String path, {String? root}) =>
          pathRuleMatches(
            content,
            path: path,
            cwd: '/work/app',
            home: '/home/me',
            root: root,
          );
      expect(matches('//etc/hosts', '/etc/hosts'), isTrue);
      expect(matches('~/.ssh/**', '/home/me/.ssh/id_rsa'), isTrue);
      expect(matches('/secrets/**', '/conf/secrets/a', root: '/conf'), isTrue);
      expect(matches('/secrets/**', '/work/app/secrets/a'), isTrue);
      expect(matches('.env', '/work/app/deep/.env'), isTrue);
      expect(matches('./.env', '/work/app/deep/.env'), isFalse);
      expect(matches('./.env', '/work/app/.env'), isTrue);
      expect(matches('src/**/*.ts', '/work/app/src/a/b.ts'), isTrue);
      expect(matches('src/**/*.ts', '/work/app/lib/b.ts'), isFalse);
      expect(matches('build/', '/work/app/x/build/out.js'), isTrue);
      expect(matches('//tmp/x', '/tmp/x/inner/file'), isTrue);
      expect(matches('', '/a'), isFalse);
      expect(matches('//c/Users/me/**', 'C:/Users/me/a.txt'), isTrue);
      if (Platform.isMacOS) {
        expect(matches('//ETC/hosts', '/etc/hosts'), isTrue);
      }
    });

    test('domains and plain values', () {
      expect(
        domainRuleMatches('domain:example.com', 'https://example.com/a'),
        isTrue,
      );
      expect(
        domainRuleMatches('domain:example.com', 'https://docs.example.com/a'),
        isFalse,
      );
      expect(
        domainRuleMatches('domain:*.example.com', 'https://docs.example.com/a'),
        isTrue,
      );
      expect(
        domainRuleMatches('domain:*.example.com', 'https://example.com/a'),
        isTrue,
      );
      expect(domainRuleMatches('example.com', 'https://example.com'), isFalse);
      expect(domainRuleMatches('domain:x.com', 'not a url'), isFalse);
      expect(plainRuleMatches('Explore', 'Explore'), isTrue);
      expect(plainRuleMatches('pdf:*', 'pdf:fill'), isTrue);
      expect(plainRuleMatches('re*', 'review'), isTrue);
      expect(plainRuleMatches('re*', 'are'), isFalse);
    });

    test('a folder as a rule', () {
      expect(folderRule('Read', '/Users/me/x/'), 'Read(//Users/me/x/**)');
      expect(folderRule('Edit', r'C:\Users\me'), 'Edit(//c/Users/me/**)');
    });

    test('decisions as the protocol has them', () {
      expect(
        ruleString({'toolName': 'Bash', 'ruleContent': 'ls:*'}),
        'Bash(ls:*)',
      );
      expect(ruleString({'toolName': 'WebFetch'}), 'WebFetch');
      final suggestion = addRulesSuggestion(['Bash(npm test:*)', 'Read']);
      expect(suggestion['type'], 'addRules');
      expect(suggestion['rules'], [
        {'toolName': 'Bash', 'ruleContent': 'npm test:*'},
        {'toolName': 'Read'},
      ]);
      expect(addDirectoriesSuggestion(['/x'])['directories'], ['/x']);
      expect(setModeSuggestion('acceptEdits')['mode'], 'acceptEdits');
    });

    test('checkBashAutoAllow: read-only, acceptEdits, dangerous, outside paths, and Windows', () {
      BashAutoAllow posix(
        String cmd, {
        String cwd = '/work/app',
        String mode = 'default',
        Iterable<String>? dirs,
      }) => checkBashAutoAllow(
        cmd,
        cwd: cwd,
        home: '/home/me',
        mode: mode,
        workingDirectories: dirs,
        windows: false,
      );

      for (final mode in const ['default', 'plan', 'acceptEdits', 'dontAsk']) {
        expect(posix('ls -la', mode: mode).allowed, isTrue);
        expect(posix('rg foo lib/ | head -n 5', mode: mode).reason, 'readOnly');
        expect(posix('git status 2>/dev/null', mode: mode).allowed, isTrue);
        expect(posix('find . -name "*.dart"', mode: mode).allowed, isTrue);
      }

      // Redirects, substitution, unbalanced, mutating, and dangerous commands.
      expect(posix('echo hi > out.txt').allowed, isFalse);
      expect(posix('echo \$(id)').allowed, isFalse);
      expect(posix('echo `id`').allowed, isFalse);
      final unbal = posix('echo "unterminated');
      expect(unbal.allowed, isFalse);
      expect(unbal.unbalanced, isTrue);
      expect(posix('npm test').allowed, isFalse);
      expect(posix('find . -delete').allowed, isFalse);
      final danger = posix('rm -rf /', mode: 'acceptEdits');
      expect(danger.allowed, isFalse);
      expect(danger.dangerous, isTrue);
      expect(danger.reason, 'safetyCheck');
      expect(posix('sudo ls').dangerous, isTrue);

      // Outside-cwd paths and explicit cwd outside workingDirectories.
      final outside = posix('cat /etc/passwd');
      expect(outside.allowed, isFalse);
      expect(outside.outsidePath, '/etc/passwd');
      expect(outside.reason, 'workingDir');
      expect(posix('cat ~/secret').allowed, isFalse);
      expect(posix('cat ../sibling').allowed, isFalse);
      expect(posix('cat a/../..').allowed, isFalse);
      expect(
        posix(
          'cat ../extra/f.txt',
          dirs: const ['/work/app', '/work/extra'],
        ).allowed,
        isTrue,
      );
      final outsideCwd = posix('ls', cwd: '/etc', dirs: const ['/work/app']);
      expect(outsideCwd.allowed, isFalse);
      expect(outsideCwd.reason, 'workingDir');
      expect(outsideCwd.outsidePath, '/etc');

      // acceptEdits safe filesystem programs.
      expect(posix('mkdir -p build/out', mode: 'default').allowed, isFalse);
      final fsOk = posix('mkdir -p build/out', mode: 'acceptEdits');
      expect(fsOk.allowed, isTrue);
      expect(fsOk.reason, 'acceptEdits');
      expect(posix('mkdir ../escape', mode: 'acceptEdits').allowed, isFalse);
      expect(posix('mv a b > /tmp/x', mode: 'acceptEdits').allowed, isFalse);
      expect(posix('rm -rf .', mode: 'acceptEdits').dangerous, isTrue);

      // Windows paths evaluated from a POSIX or Windows host.
      BashAutoAllow win(
        String cmd, {
        String cwd = r'C:\work\app',
        String mode = 'default',
        Iterable<String>? dirs,
      }) => checkBashAutoAllow(
        cmd,
        cwd: cwd,
        home: r'C:\Users\me',
        mode: mode,
        workingDirectories: dirs,
        windows: true,
      );

      expect(win('ls /c/work/app/lib').allowed, isTrue);
      expect(win('ls C:/work/app/lib').allowed, isTrue);
      expect(win(r'ls "C:\work\app\lib"').allowed, isTrue);
      expect(win('cat foo 2> NUL').allowed, isTrue);
      // ShellCommand.redirectsOnlyToNull only recognizes uppercase `NUL`
      // (upstream behavior), so lowercase `nul` stays conservative.
      expect(win('cat foo 2> nul').allowed, isFalse);
      expect(win('ls /c/other').allowed, isFalse);
      expect(win(r'ls "C:\other"').allowed, isFalse);
      expect(win(r'ls "\\server\share"').allowed, isFalse);
      expect(win(r'ls "..\other"').allowed, isFalse);
      expect(win(r'ls "a\..\.."').allowed, isFalse);
      expect(win('ls C:relative').allowed, isFalse);
      expect(win('rm -rf C:/Users/me').dangerous, isTrue);
      expect(
        win(
          r'ls "D:\shared\a"',
          dirs: const [r'C:\work\app', r'D:\shared'],
        ).allowed,
        isTrue,
      );
      expect(
        win(r'ls "D:\other" > "C:relative.txt"', mode: 'acceptEdits').allowed,
        isFalse,
      );
    });

    test(
      'PermissionEngine keeps rule priority and asks for outside Windows paths',
      () async {
        final h = await Harness.start(
          settings: {
            'permissions': {
              'deny': ['Bash(curl:*)'],
              'ask': ['Bash(ls:*)'],
              'allow': [
                if (Platform.isWindows)
                  'Read(//c/outside-shared/**)'
                else
                  'Read(//outside-shared/**)',
              ],
            },
          },
        );
        addTearDown(h.dispose);
        final engine = h.engine.session.permissions;
        final cwd = h.cwd;

        // Deny and ask rules keep their priority over read-only commands.
        final denied = engine.checkBash('curl https://x', cwd, 'acceptEdits');
        expect(denied, isA<PermissionDeny>());
        expect((denied as PermissionDeny).reasonType, 'rule');
        final askedByRule = engine.checkBash('ls -la', cwd, 'default');
        expect(askedByRule, isA<PermissionAsk>());
        expect((askedByRule as PermissionAsk).matchedAskRule, 'Bash(ls:*)');

        // A normal project path is read-only allowed.
        final inside = engine.checkBash(
          'cat "${p.join(cwd, 'lib', 'a.txt')}"',
          cwd,
          'default',
        );
        expect(inside, isA<PermissionAllow>());
        expect((inside as PermissionAllow).reason, 'readOnly');

        // An allow path rule still lets a read-only outside path through.
        final shared = Platform.isWindows
            ? r'C:\outside-shared\a.txt'
            : '/outside-shared/a.txt';
        final allowedPath = engine.checkBash('cat "$shared"', cwd, 'default');
        expect(allowedPath, isA<PermissionAllow>());

        // An outside path is asked about rather than silently allowed.
        final outside = Platform.isWindows ? r'C:\other\a.txt' : '/other/a.txt';
        final escaped = engine.checkBash('cat "$outside"', cwd, 'default');
        expect(escaped, isA<PermissionAsk>());

        if (Platform.isWindows) {
          final driveRelative = engine.checkBash(
            r'cat "C:relative.txt"',
            cwd,
            'default',
          );
          expect(driveRelative, isA<PermissionAsk>());

          for (final command in [
            r'cat "..\other\a.txt"',
            r'cat "\\server\share\a.txt"',
            r'cat "a\..\..\other"',
          ]) {
            final decision = engine.checkBash(command, cwd, 'default');
            expect(decision, isA<PermissionAsk>(), reason: command);
          }

          // NUL is the null device, not an outside path; acceptEdits stays
          // within working folders.
          expect(
            engine.checkBash(r'cat foo 2> NUL', cwd, 'default'),
            isA<PermissionAllow>(),
          );
          expect(
            engine.checkBash(r'cat foo 2> nul', cwd, 'default'),
            isA<PermissionAsk>(),
          );
          expect(
            engine.checkBash(r'touch a.txt 2> NUL', cwd, 'acceptEdits'),
            isA<PermissionAllow>(),
          );
          final escape = engine.checkBash(
            r'mkdir "C:\escape"',
            cwd,
            'acceptEdits',
          );
          expect(escape, isA<PermissionAsk>());
        }
      },
    );
  });
}
