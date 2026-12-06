/// What the agent suggests the user send next, written by itself at the
/// end of its reply, each as `[$buttonTag:…]` (or legacy `<$tag>…</$tag>`):
/// no request of its own. Shown over the composer, apart from what it said
/// (see [AssistantTextItem.text]), while the user has them on
/// (`chat.promptSuggestions`, [PromptSuggestions]).
abstract final class ReplySuggestions {
  /// Legacy XML tag, still parsed for earlier conversations and models.
  static const tag = 'reply_suggestion';

  /// Current button marker name: `[next-button:…]`.
  static const buttonTag = 'next-button';

  /// The most shown.
  static const max = 4;

  /// The longest shown, in characters: a line to send, not a message.
  static const maxLength = 80;

  /// What the agent is told, with the user's message, when they turn them
  /// on (or with the first message, on).
  ///
  /// Uses plain `[next-button:…]` tokens on a clean final line rather than
  /// XML tags, which many models turned into tool calls or varied markup
  /// (#1276).
  static const on =
      '<system-reminder>Reply suggestions are on: the user turned them on '
      'in BaoCode. When you finish your turn and hand back to them, end your '
      'last message with two to four things they might send you next: in '
      'their voice and their language, short (about 20 Chinese characters, '
      'or 10 words, at most), different ways on (go ahead, change course, '
      'ask); some may go well together. They pick what to send, edit it and '
      'send it. The app shows them apart from your message: do not speak of '
      'them. None while you are still working.\n'
      '\n'
      'Write them as plain text on the very last line, not as a tool call: '
      'space-separated as [$buttonTag:…], with nothing else at the start or '
      'end of the line and nothing after the last one.\n'
      '\n'
      'Right (no other characters at the start or end of the line):\n'
      '[$buttonTag:Run the tests first] '
      '[$buttonTag:Why did the filter not apply?]\n'
      '\n'
      'Wrong:\n'
      '- [$buttonTag:Run the tests first] [$buttonTag:Commit it] '
      '(no list marker, number, or text before the first one)\n'
      'Next: [$buttonTag:Run the tests first] '
      '(nothing else on the line)\n'
      '- a code block or tool call around them\n'
      '- [$buttonTag:Want me to run the tests?] '
      '(your voice: write what the user would say)\n'
      '- more text after them</system-reminder>';

  /// With each message after, a word.
  static const stillOn =
      '<system-reminder>Reply suggestions still on: end your turn with two '
      'to four short ones as plain text on the very last line (nothing else '
      'on the line): [$buttonTag:…] [$buttonTag:…].</system-reminder>';

  /// Once, when they turn them off.
  static const off =
      '<system-reminder>Reply suggestions are off: the user turned them off '
      'in BaoCode. Write no more [$buttonTag:…].</system-reminder>';

  /// What to tell the agent with a message, suggestions [wanted] or not:
  /// [told], what it was last told this run (none yet); [suggested],
  /// whether its last reply has suggestions (told before this run).
  static List<String> notes({
    required bool wanted,
    required bool? told,
    required bool suggested,
  }) => switch ((wanted, told)) {
    (true, true) => const [stillOn],
    (true, _) => const [on],
    (false, true) => const [off],
    (false, null) when suggested => const [off],
    _ => const [],
  };

  /// Removes standalone suggestion markup from prose, including a marker
  /// still being written at the end. Inline examples and code stay visible.
  static String strip(String text) => _parse(text).body;

  static const _cacheLimit = 256;
  static final _cache =
      Map<String, ({String body, List<String> suggestions})>.identity();

  static ({String body, List<String> suggestions}) _parse(String text) {
    final cached = _cache.remove(text);
    if (cached != null) {
      _cache[text] = cached;
      return cached;
    }
    if (!_mightHaveTail(text)) return (body: text, suggestions: const []);
    final at = _tailAt(text);
    final parsed = (body: _strip(text, at), suggestions: _extract(text, at));
    if (_cache.length == _cacheLimit) _cache.remove(_cache.keys.first);
    _cache[text] = parsed;
    return parsed;
  }

  static String _strip(String text, int? at) {
    final body = at == null ? text : text.substring(0, at).trimRight();
    final display = StringBuffer();
    var start = 0;
    for (final (from, to) in _fencedCode(body)) {
      display
        ..write(body.substring(start, from).replaceAll(_standalone, ''))
        ..write(body.substring(from, to));
      start = to;
    }
    display.write(body.substring(start).replaceAll(_standalone, ''));
    return display.toString();
  }

  /// The suggestions at the end of [text], each whole; at most [max], none
  /// too long. Accepts both `[next-button:…]` and legacy
  /// `<reply_suggestion>…</reply_suggestion>` (where each line of a tag is
  /// one, as some models put them all in one).
  static List<String> of(String text) => _parse(text).suggestions;

  static List<String> _extract(String text, int? at) {
    if (at == null) return const [];
    return List.unmodifiable(
      [
        for (final match in _whole.allMatches(text, at))
          for (final line in (match[1] ?? match[2]!).split('\n'))
            if (line.trim() case final said
                when said.isNotEmpty && said.length <= maxLength)
              said,
      ].take(max),
    );
  }

  /// [text] with [suggestions] at its end, as the agent writes them.
  static String write(String text, List<String> suggestions) =>
      suggestions.isEmpty
      ? text
      : '$text\n${suggestions.map((said) => '[$buttonTag:$said]').join(' ')}';

  static const _open = '<$tag>';
  static const _buttonPrefix = '[$buttonTag';
  static const _buttonOpen = '[$buttonTag:';

  /// What one says: a `[next-button:…]` token (also tolerating a full-width
  /// colon), or a legacy `<reply_suggestion>…</reply_suggestion>` tag.
  static final _whole = RegExp(
    '\\[$buttonTag[:：]([^\\]\\r\\n]*)\\]|<$tag>([^<]*)</$tag>',
  );

  /// Before each, a list's marker some models put there.
  static const _marker = r'(?:(?:[-*•]|\d+[.)])[ \t]*)?';

  static const _completeButton = '(?<!`)\\[$buttonTag[:：][^\\]\\r\\n]*\\]';
  static const _completeXml = '<$tag>[^<]*</$tag>';
  static const _complete = '(?:$_completeButton|$_completeXml)';

  /// Whole ones (button or legacy XML); then perhaps one under way, its end
  /// not yet whole (not one in code, e.g. `` `[next-button:…]` `` or
  /// `` `<tag>` ``); or the start of its marker/tag.
  static const _between =
      r'(?:[ \t]*\r?\n(?:[ \t]*\r?\n)* {0,3}(?![ \t])|[ \t]*)';
  static final _tail = RegExp(
    '(?<=^|\\n) {0,3}(?![ \\t])'
    '(?:$_marker$_complete(?:$_between$_marker$_complete)*)?'
    '(?:'
    '$_between$_marker\\[$buttonTag[:：][^\\]\\r\\n]*'
    '|$_between(?<=^|\\s)$_marker(\\[[a-z-]*)'
    '|$_between$_marker<$tag>(?:[^<`][^<]*)?(?:</?[a-z_]*)?'
    '|$_between(<[a-z_]*)'
    ')?[ \\t\\r\\n]*\$',
  );

  static final _standalone = RegExp(
    '^ {0,3}$_marker$_complete(?:[ \\t]*$_marker$_complete)*[ \\t]*\\r?(?:\\n|\$)',
    multiLine: true,
  );

  static final _fenceLine = RegExp(
    r'^ {0,3}(`{3,}|~{3,})([^\r\n]*)\r?(?:\n|$)',
    multiLine: true,
  );

  /// Fence ranges, including unclosed ones while the reply is streaming.
  static Iterable<(int, int)> _fencedCode(String text) sync* {
    RegExpMatch? opening;
    for (final line in _fenceLine.allMatches(text)) {
      final marker = line[1]!;
      final rest = line[2]!;
      if (opening == null) {
        if (marker[0] == '~' || !rest.contains('`')) opening = line;
      } else if (marker[0] == opening[1]![0] &&
          marker.length >= opening[1]!.length &&
          rest.trim().isEmpty) {
        yield (opening.start, line.end);
        opening = null;
      }
    }
    if (opening != null) yield (opening.start, text.length);
  }

  static bool _mightHaveTail(String text) {
    final lb = text.lastIndexOf('[');
    if (lb >= 0 &&
        (text.contains(_buttonPrefix) ||
            _buttonOpen.startsWith(text.substring(lb)))) {
      return true;
    }
    final lt = text.lastIndexOf('<');
    if (lt >= 0 &&
        (text.contains(_open) || _open.startsWith(text.substring(lt)))) {
      return true;
    }
    return false;
  }

  /// Where the suggestions at the end of [text] start (the space before
  /// them too); null when there are none.
  static int? _tailAt(String text) {
    var proseStart = 0;
    for (final (_, end) in _fencedCode(text)) {
      proseStart = end;
    }
    final match = _tail.allMatches(text, proseStart).firstOrNull;
    if (match == null || match.start == match.end) return null;
    // A bracket/tag start that is not theirs, or has been left behind.
    if (match[1] case final start?
        when !_buttonOpen.startsWith(start) || !text.endsWith(start)) {
      return null;
    }
    if (match[2] case final start?
        when !_open.startsWith(start) || !text.endsWith(start)) {
      return null;
    }
    final at = match.start;
    // Only space before: nothing said.
    if (text.substring(at).trim().isEmpty) return null;
    return at;
  }
}
