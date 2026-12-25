import 'package:baocode/chat/chat_models.dart';
import 'package:baocode/chat/chat_session.dart';
import 'package:baocode/chat/reply_suggestions.dart';
import 'package:baocode/kernel/agent_kernel.dart';
import 'package:baocode/kernel/claude_code/claude_code_kernel.dart';
import 'package:baocode/kernel/claude_code/claude_code_transport.dart';
import 'package:baocode/kernel/prompt_suggestions.dart';
import 'package:baocode/link/chat_codec.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../kernel_test.dart' show FakeCli;

const _t = ReplySuggestions.tag;
const _b = ReplySuggestions.buttonTag;

String _said(String text) => '<$_t>$text</$_t>';
String _btn(String text) => '[$_b:$text]';

void main() {
  test('shares one parse for prose and suggestion reads', () {
    final body = '${'正文有 [1] 和 a < b。\n' * 300}结束。';
    final raw = '$body\n\n12. ${_btn('继续优化')} ${_btn('查看差异')}';
    final partial = raw.substring(0, raw.length - 1);
    expect(ReplySuggestions.of(partial), ['继续优化']);
    expect(ReplySuggestions.strip(raw), body);
    final suggestions = ReplySuggestions.of(raw);
    expect(suggestions, ['继续优化', '查看差异']);
    expect(identical(suggestions, ReplySuggestions.of(raw)), isTrue);
  });

  test('cleans standalone body tags without offering them as buttons', () {
    final body =
        '开始\r\n- ${_btn('旧按钮')} ${_btn('再试')}  \r\n'
        '${_said('旧选项\r\n另一项')}\r\n结论';
    expect(ReplySuggestions.strip(body), '开始\r\n结论');
    expect(ReplySuggestions.of(body), isEmpty);
    final withTail = '$body\r\n[$_b：查看]';
    expect(ReplySuggestions.strip(withTail), '开始\r\n结论');
    expect(ReplySuggestions.of(withTail), ['查看']);
  });

  test('keeps code, indented examples and inline markers at the end', () {
    final token = _btn('示例');
    for (final raw in [
      '示例 $token',
      '示例\n    $token',
      '示例\n```text\n$token',
      '示例\n~~~~text\n~~~\n$token',
      '示例\r\n```text\r\n$token\r\n```\r\n结论',
    ]) {
      expect(ReplySuggestions.strip(raw), raw);
      expect(ReplySuggestions.of(raw), isEmpty);
    }
    final closed = '```text\n$token\n```';
    expect(ReplySuggestions.strip('$closed\n$token'), closed);
    expect(ReplySuggestions.of('$closed\n$token'), ['示例']);
  });

  group('in the text (next-button)', () {
    test('space-separated buttons on the last line are extracted', () {
      final raw = '改好了，测试都过了。\n\n${_btn('帮我看看xxx')} ${_btn('创建一个xxx')}\n';
      expect(ReplySuggestions.strip(raw), '改好了，测试都过了。');
      expect(ReplySuggestions.of(raw), ['帮我看看xxx', '创建一个xxx']);
      final item = AssistantTextItem(raw);
      expect(item.raw, raw);
      expect(item.text, '改好了，测试都过了。');
      expect(item.suggestions, ['帮我看看xxx', '创建一个xxx']);
    });

    test('one still being written is hidden, its bracket prefix too', () {
      for (final tail in [
        '[',
        '[n',
        '[next-',
        '[$_b',
        '[$_b:',
        '[$_b:提交',
        '[$_b:Run tests',
      ]) {
        expect(ReplySuggestions.strip('好了\n${_btn('a')} $tail'), '好了');
        expect(ReplySuggestions.strip('好了\n$tail'), '好了');
      }
      expect(ReplySuggestions.of('好了\n${_btn('a')} [$_b:提交'), ['a']);
    });

    test('ordinary brackets, code and mid-text buttons stay', () {
      final middle = '写 ${_btn('x')} 就行，然后接着说。';
      expect(ReplySuggestions.strip(middle), middle);
      expect(ReplySuggestions.of(middle), isEmpty);
      const code = '格式是 `[$_b:跑测试]`';
      expect(ReplySuggestions.strip(code), code);
      const openCode = '格式是 `[$_b:跑测试';
      expect(ReplySuggestions.strip(openCode), openCode);
      const array = 'arr[';
      expect(ReplySuggestions.strip(array), array);
      const other = 'a [b';
      expect(ReplySuggestions.strip(other), other);
      const spaced = '好了\n[n ';
      expect(ReplySuggestions.strip(spaced), spaced);
      expect(
        ReplySuggestions.strip('好了\n${_btn('a')} 后面还有字'),
        '好了\n${_btn('a')} 后面还有字',
      );
      expect(ReplySuggestions.of('好了\n${_btn('a')} 后面还有字'), isEmpty);
    });

    test(
      'multiline, list markers, code, and full-width colon are tolerated',
      () {
        final raw = [
          '改好了。',
          '',
          '- ${_btn('跑 `npm test`')}',
          '2. [$_b：查看 diff]',
          '* ${_btn('先别动（等我看看）')}',
        ].join('\n');
        expect(ReplySuggestions.strip(raw), '改好了。');
        expect(ReplySuggestions.of(raw), [
          '跑 `npm test`',
          '查看 diff',
          '先别动（等我看看）',
        ]);
      },
    );

    test('at most four, none empty or too long', () {
      final raw = [
        'ok',
        '${_btn('a')} ${_btn('')} ${_btn('x' * (ReplySuggestions.maxLength + 1))} '
            '${_btn('b')} ${_btn('c')} ${_btn('d')} ${_btn('e')}',
      ].join('\n');
      expect(ReplySuggestions.strip(raw), 'ok');
      expect(ReplySuggestions.of(raw), ['a', 'b', 'c', 'd']);
    });

    test('write produces button format and empty list leaves text as is', () {
      expect(ReplySuggestions.write('ok', const []), 'ok');
      final written = ReplySuggestions.write('ok', ['跑测试', '提交吧']);
      expect(written, 'ok\n[$_b:跑测试] [$_b:提交吧]');
      expect(ReplySuggestions.strip(written), 'ok');
      expect(ReplySuggestions.of(written), ['跑测试', '提交吧']);
    });

    test('a phone is sent the text without them, and they apart', () {
      final raw = 'ok\n${_btn('a')} ${_btn('b')}';
      final json = ChatCodec.encode(AssistantTextItem(raw));
      expect(json['text'], 'ok');
      expect(json['suggest'], ['a', 'b']);
      final back = ChatCodec.decode(json) as AssistantTextItem;
      expect(back.text, 'ok');
      expect(back.suggestions, ['a', 'b']);
    });

    test('nested square brackets inside buttons are parsed', () {
      final raw =
          '（刚建好的发布单还没部署的话，可以一起推上去再发。）\n\n'
          '${_btn('前后端一起修，补单测，bw-go准备重新发一版')} '
          '${_btn('只修 bw-go 的 dependence.go 先让线上联动生效')} '
          '${_btn('检查全空间还有多少报表用裸 [dependence] 联动')}';
      expect(ReplySuggestions.strip(raw), '（刚建好的发布单还没部署的话，可以一起推上去再发。）');
      expect(ReplySuggestions.of(raw), [
        '前后端一起修，补单测，bw-go准备重新发一版',
        '只修 bw-go 的 dependence.go 先让线上联动生效',
        '检查全空间还有多少报表用裸 [dependence] 联动',
      ]);

      final deeper =
          '好了\n'
          '${_btn('把 [foo] 和 [bar] 都改了')} '
          '${_btn('检查 a[b[0]] 越界')}';
      expect(ReplySuggestions.strip(deeper), '好了');
      expect(ReplySuggestions.of(deeper), [
        '把 [foo] 和 [bar] 都改了',
        '检查 a[b[0]] 越界',
      ]);

      // Multiline tail with nested brackets.
      final lines =
          '改好了。\r\n'
          '- ${_btn('检查裸 [dependence] 联动')}\r\n'
          '2. [$_b：把 [foo] 改成 \\[bar\\]]';
      expect(ReplySuggestions.strip(lines), '改好了。');
      expect(ReplySuggestions.of(lines), [
        '检查裸 [dependence] 联动',
        '把 [foo] 改成 \\[bar\\]',
      ]);

      // Standalone mid-text button line with nested brackets is cleaned, but
      // Nexus only offers suggestions at the tail.
      final mid =
          '前文\n\n'
          '${_btn('方案一')} ${_btn('检查裸 [dependence] 联动')}\n\n'
          '补充说明。';
      expect(ReplySuggestions.strip(mid), '前文\n\n补充说明。');
      expect(ReplySuggestions.of(mid), isEmpty);
    });

    test(
      'unmatched brackets inside inline code spans in a button stay intact',
      () {
        final raw =
            '好了\n'
            '${_btn('把 `[` 改成 `(`')} '
            '${_btn('处理孤立的 `]` 符号')} '
            '${_btn('查一下 ``a]b`` 的解析')} '
            '${_btn('去掉多余的 ` 字符')}';
        expect(ReplySuggestions.strip(raw), '好了');
        expect(ReplySuggestions.of(raw), [
          '把 `[` 改成 `(`',
          '处理孤立的 `]` 符号',
          '查一下 ``a]b`` 的解析',
          '去掉多余的 ` 字符',
        ]);
      },
    );

    test(
      'streaming button with nested brackets stays hidden until outer closes',
      () {
        for (final tail in [
          '[$_b:检查裸 [dependence',
          '[$_b:检查裸 [dependence]',
          '[$_b:检查裸 [dependence] 联动',
          '[$_b:处理 `]`',
          '[$_b:处理 `]` 符号',
        ]) {
          final raw = '好了\n${_btn('先这样')} $tail';
          expect(ReplySuggestions.strip(raw), '好了');
          expect(ReplySuggestions.of(raw), ['先这样']);
        }
      },
    );

    test('nested brackets in fenced code stay visible', () {
      final raw = '示例\n```text\n${_btn('检查 [dependence] 联动')}';
      expect(ReplySuggestions.strip(raw), raw);
      expect(ReplySuggestions.of(raw), isEmpty);
      final closed =
          '```text\n${_btn('检查 [dependence] 联动')}\n```\n'
          '${_btn('继续 [dependence] 联动')}';
      expect(
        ReplySuggestions.strip(closed),
        '```text\n${_btn('检查 [dependence] 联动')}\n```',
      );
      expect(ReplySuggestions.of(closed), ['继续 [dependence] 联动']);
    });

    test('earlier inline-code or prose mentions do not block tail buttons', () {
      final raw =
          '格式是 `${_btn('例子')}`，正文里也可以写 ${_btn('占位')} 接着说。\n\n'
          '${_btn('继续')} ${_btn('检查 [dependence] 联动')}';
      expect(
        ReplySuggestions.strip(raw),
        '格式是 `${_btn('例子')}`，正文里也可以写 ${_btn('占位')} 接着说。',
      );
      expect(ReplySuggestions.of(raw), ['继续', '检查 [dependence] 联动']);
    });

    test('bare empty [next-button] tokens do not break adjacent suggestions '
        '(#1580)', () {
      // Exact #1580 layout: bare token between valid tail suggestions.
      final raw =
          '……正文……\n\n'
          '${_btn('选项甲')} [$_b] ${_btn('选项乙')} ${_btn('选项丙')}';
      expect(ReplySuggestions.strip(raw), '……正文……');
      expect(ReplySuggestions.of(raw), ['选项甲', '选项乙', '选项丙']);

      // At start, middle, end, and mixed with empty [next-button:].
      final mixed =
          'ok\n[$_b] ${_btn('a')} ${_btn('')} [$_b] ${_btn('b')} [$_b]';
      expect(ReplySuggestions.strip(mixed), 'ok');
      expect(ReplySuggestions.of(mixed), ['a', 'b']);

      // Standalone mid-text line with prose after.
      final mid = '前文\n\n${_btn('选项甲')} [$_b] ${_btn('选项乙')}\n\n后文';
      expect(ReplySuggestions.strip(mid), '前文\n\n后文');
      expect(ReplySuggestions.of(mid), isEmpty);

      // Alone on the last line or after an earlier mid-text block.
      expect(ReplySuggestions.strip('正文\n\n[$_b]'), '正文');
      expect(ReplySuggestions.of('正文\n\n[$_b]'), isEmpty);
      expect(
        ReplySuggestions.strip('前文\n\n${_btn('旧建议')}\n\n后文\n\n[$_b]'),
        '前文\n\n后文',
      );
      expect(
        ReplySuggestions.of('前文\n\n${_btn('旧建议')}\n\n后文\n\n[$_b]'),
        isEmpty,
      );

      // Bare token in prose, inline code, fenced code, or lookalike names stay.
      for (final intact in [
        '正文中写 [$_b] 接着说。',
        '格式是 `[$_b]`',
        '```\n[$_b]\n```',
        'ok\n[${_b}s:a]',
        'ok\n[$_b-x]',
      ]) {
        expect(ReplySuggestions.strip(intact), intact);
        expect(ReplySuggestions.of(intact), isEmpty);
      }
    });
  });

  group('in the text (legacy XML tag compatibility)', () {
    test('those at the end are taken out of what it said', () {
      final raw = '改好了，测试都过了。\n\n${_said('提交吧')}\n${_said('再跑一遍')}\n';
      expect(ReplySuggestions.strip(raw), '改好了，测试都过了。');
      expect(ReplySuggestions.of(raw), ['提交吧', '再跑一遍']);
      final item = AssistantTextItem(raw);
      expect(item.raw, raw);
      expect(item.text, '改好了，测试都过了。');
      expect(item.suggestions, ['提交吧', '再跑一遍']);
    });

    test('one still being written is hidden, its tag too', () {
      for (final tail in [
        '<',
        '<reply_sugg',
        '<$_t>',
        '<$_t>提交',
        '<$_t>提交</',
        '<$_t>提交</reply_su',
      ]) {
        expect(ReplySuggestions.strip('好了\n${_said('a')}\n$tail'), '好了');
        expect(ReplySuggestions.strip('好了\n$tail'), '好了');
      }
      expect(ReplySuggestions.of('好了\n${_said('a')}\n<$_t>提交'), ['a']);
    });

    test('one spoken of, not at the end or in code, stays', () {
      final middle = '写 ${_said('x')} 就行，然后接着说。';
      expect(ReplySuggestions.strip(middle), middle);
      expect(ReplySuggestions.of(middle), isEmpty);
      const code = '标签是 `<$_t>`';
      expect(ReplySuggestions.strip(code), code);
      const other = 'a <b';
      expect(ReplySuggestions.strip(other), other);
      expect(ReplySuggestions.strip('no tags'), 'no tags');
    });

    test('code and punctuation in one, a list marker before it (#1276)', () {
      final raw = [
        '改好了。',
        '',
        '- ${_said('跑一下 `npm test`，再提交')}',
        '2. ${_said('Why? It "worked" before!')}',
        '* ${_said('先别动（等我看看）…')}',
      ].join('\n');
      expect(ReplySuggestions.strip(raw), '改好了。');
      expect(ReplySuggestions.of(raw), [
        '跑一下 `npm test`，再提交',
        'Why? It "worked" before!',
        '先别动（等我看看）…',
      ]);
    });

    test('other markup stays visible beside a standalone legacy tag', () {
      final raw = [
        '好了',
        _said('帮我启动开发服务器'),
        '<｜DSML｜parameter name="description" string="true">确认启动方式'
            '</｜DSML｜parameter>',
        '</｜DSML｜invoke>',
      ].join('\n');
      expect(
        ReplySuggestions.strip(raw),
        raw.replaceFirst('${_said('帮我启动开发服务器')}\n', ''),
      );
      expect(ReplySuggestions.of(raw), isEmpty);
    });

    test('at most four, none too long', () {
      final raw = [
        'ok',
        _said('a'),
        _said('x' * (ReplySuggestions.maxLength + 1)),
        _said('b'),
        _said('c'),
        _said('d'),
        _said('e'),
      ].join('\n');
      expect(ReplySuggestions.of(raw), ['a', 'b', 'c', 'd']);
    });

    test('all in one tag, a line each: each its own', () {
      final raw = '好了。\n${_said('帮我删掉这条\n\n  我自己点删除\r\n先留着，别动它')}';
      expect(ReplySuggestions.strip(raw), '好了。');
      expect(ReplySuggestions.of(raw), ['帮我删掉这条', '我自己点删除', '先留着，别动它']);
    });

    test('a phone is sent the text without them, and they apart', () {
      final raw = 'ok\n${_said('a')}\n${_said('b')}';
      final json = ChatCodec.encode(AssistantTextItem(raw));
      expect(json['text'], 'ok');
      expect(json['suggest'], ['a', 'b']);
      final back = ChatCodec.decode(json) as AssistantTextItem;
      expect(back.text, 'ok');
      expect(back.suggestions, ['a', 'b']);
    });
  });

  test('the agent is told when they turn on, a word while on, and once '
      'when off', () {
    expect(ReplySuggestions.notes(wanted: true, told: null, suggested: false), [
      ReplySuggestions.on,
    ]);
    expect(ReplySuggestions.notes(wanted: true, told: true, suggested: true), [
      ReplySuggestions.stillOn,
    ]);
    expect(
      ReplySuggestions.notes(wanted: true, told: false, suggested: false),
      [ReplySuggestions.on],
    );
    expect(ReplySuggestions.notes(wanted: false, told: true, suggested: true), [
      ReplySuggestions.off,
    ]);
    expect(
      ReplySuggestions.notes(wanted: false, told: false, suggested: false),
      isEmpty,
    );
    // Off before any this run: only if the conversation has some.
    expect(
      ReplySuggestions.notes(wanted: false, told: null, suggested: false),
      isEmpty,
    );
    expect(ReplySuggestions.notes(wanted: false, told: null, suggested: true), [
      ReplySuggestions.off,
    ]);
  });

  group('a conversation', () {
    var suggests = true;
    setUp(() {
      suggests = true;
      PromptSuggestions.current = () => suggests;
    });
    tearDown(() => PromptSuggestions.current = () => true);

    ({ChatSession session, List<ClaudeLaunch> launches}) start(FakeCli cli) {
      final launches = <ClaudeLaunch>[];
      late final KernelDescriptor descriptor;
      descriptor = KernelDescriptor(
        id: 'claude-code',
        label: 'Claude Code',
        icon: Icons.auto_awesome_rounded,
        description: '',
        create: (context) => ClaudeCodeKernel(
          descriptor,
          context,
          start: (launch) async {
            launches.add(launch);
            return cli;
          },
        ),
      );
      final session = ChatSession(
        kernel: descriptor,
        kernels: [descriptor],
        historyCount: 0,
      );
      addTearDown(session.dispose);
      return (session: session, launches: launches);
    }

    /// What was written of the user's message [n] (from 0): its text and
    /// the notes with it.
    List<String> notesOf(FakeCli cli, int n) {
      final content = (cli.users[n]['message'] as Map)['content'];
      return [
        if (content is List)
          for (final block in content)
            if ((block as Map)['text'] case final String text) text,
      ];
    }

    void assistant(FakeCli cli, String text) => cli.push({
      'type': 'assistant',
      'parent_tool_use_id': null,
      'message': {
        'id': 'msg-${text.hashCode}',
        'role': 'assistant',
        'content': [
          {'type': 'text', 'text': text},
        ],
      },
    });

    void turn(FakeCli cli, String text) {
      assistant(cli, text);
      cli.push({'type': 'result', 'subtype': 'success', 'is_error': false});
    }

    test(
      'only the last assistant text can offer buttons after the turn',
      () async {
        final cli = FakeCli();
        final (:session, launches: _) = start(cli);
        session.send(const ComposerMessage(text: 'hi'));
        await pumpEventQueue();
        assistant(cli, 'First thought\n${_btn('Old button')}');
        await pumpEventQueue();
        expect(session.isStreaming, isTrue);
        expect(session.replySuggestions, isEmpty);
        turn(cli, 'Final note\n${_btn('Body marker')}\nDone.');
        await pumpEventQueue();
        expect(session.isStreaming, isFalse);
        expect(session.replySuggestions, isEmpty);
        final last = session.itemAt(session.itemCount - 1) as AssistantTextItem;
        expect(last.text, 'Final note\nDone.');
      },
    );

    test('Claude Code is never started to suggest prompts itself', () async {
      final cli = FakeCli();
      final (:session, :launches) = start(cli);
      session.send(const ComposerMessage(text: 'hi'), from: UserPlace.computer);
      await pumpEventQueue();
      expect(
        launches.single.arguments,
        isNot(contains('--prompt-suggestions')),
      );
      expect(cli.requests('initialize').single['promptSuggestions'], isFalse);
    });

    test('the user\'s messages tell the agent; what the app sends does '
        'not', () async {
      final cli = FakeCli();
      final (:session, launches: _) = start(cli);
      session.send(const ComposerMessage(text: 'hi'), from: UserPlace.computer);
      await pumpEventQueue();
      expect(notesOf(cli, 0), contains(ReplySuggestions.on));
      turn(cli, 'hello\n${_said('改一下')}\n${_said('先别动')}');
      await pumpEventQueue();
      expect(session.replySuggestions, ['改一下', '先别动']);
      expect(
        (session.itemAt(session.itemCount - 1) as AssistantTextItem).text,
        'hello',
      );

      // Turned off: none shown, and the agent told so once.
      suggests = false;
      expect(session.replySuggestions, isEmpty);
      session.send(const ComposerMessage(text: 'go'), from: UserPlace.computer);
      await pumpEventQueue();
      expect(notesOf(cli, 1), contains(ReplySuggestions.off));
      turn(cli, 'done');
      await pumpEventQueue();
      session.send(const ComposerMessage(text: 'more'), from: UserPlace.phone);
      await pumpEventQueue();
      expect(notesOf(cli, 2), isNot(contains(ReplySuggestions.off)));
      turn(cli, 'done');
      await pumpEventQueue();

      suggests = true;
      session.send(const ComposerMessage(text: 'note from the app'));
      await pumpEventQueue();
      expect(notesOf(cli, 3), ['note from the app']);
      turn(cli, 'ok');
      await pumpEventQueue();
      session.send(const ComposerMessage(text: 'on'), from: UserPlace.computer);
      await pumpEventQueue();
      expect(notesOf(cli, 4), contains(ReplySuggestions.on));
      // Once a message is sent, none of the turn before.
      expect(session.replySuggestions, isEmpty);
      turn(cli, 'yes\n${_said('a')}');
      await pumpEventQueue();
      session.send(const ComposerMessage(text: 'x'), from: UserPlace.computer);
      await pumpEventQueue();
      expect(notesOf(cli, 5), contains(ReplySuggestions.stillOn));
    });

    test('turning them on or off does not start Claude Code again', () async {
      final cli = FakeCli();
      final (:session, :launches) = start(cli);
      session.send(const ComposerMessage(text: 'hi'), from: UserPlace.computer);
      await pumpEventQueue();
      cli.push({'type': 'system', 'subtype': 'init', 'session_id': 's1'});
      turn(cli, 'ok');
      await pumpEventQueue();
      suggests = false;
      session.send(const ComposerMessage(text: 'go'), from: UserPlace.computer);
      await pumpEventQueue();
      expect(launches, hasLength(1));
      expect(cli.closed, isFalse);
    });
  });

  test('the setting reads on unless set to false', () {
    expect(PromptSuggestions.enabled(null), isTrue);
    expect(PromptSuggestions.enabled(true), isTrue);
    expect(PromptSuggestions.enabled('off'), isTrue);
    expect(PromptSuggestions.enabled(false), isFalse);
  });
}
