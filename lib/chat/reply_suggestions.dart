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
    final tail = _tailOf(text);
    final parsed = (
      body: _strip(text, tail?.at),
      suggestions: tail?.suggestions ?? const <String>[],
    );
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
        ..write(_stripStandalone(body.substring(start, from)))
        ..write(body.substring(from, to));
      start = to;
    }
    display.write(_stripStandalone(body.substring(start)));
    return display.toString();
  }

  /// Removes standalone suggestion lines (and legacy tags spanning lines),
  /// collapsing redundant blank lines left at the seam.
  static String _stripStandalone(String segment) {
    if (segment.isEmpty) return segment;
    final lines = <({String content, String eol})>[];
    final standalone = <bool>[];
    var pos = 0;
    while (pos < segment.length) {
      final standaloneEnd = _standaloneEndAt(segment, pos);
      if (standaloneEnd != null) {
        final eol =
            standaloneEnd > pos && segment.codeUnitAt(standaloneEnd - 1) == 0x0A
            ? (standaloneEnd >= pos + 2 &&
                      segment.codeUnitAt(standaloneEnd - 2) == 0x0D
                  ? '\r\n'
                  : '\n')
            : '';
        lines.add((
          content: segment.substring(pos, standaloneEnd - eol.length),
          eol: eol,
        ));
        standalone.add(true);
        pos = standaloneEnd;
        continue;
      }
      final start = pos;
      final nl = segment.indexOf('\n', pos);
      final int lineEnd;
      final String eol;
      if (nl < 0) {
        lineEnd = segment.length;
        eol = '';
        pos = segment.length;
      } else if (nl > start && segment.codeUnitAt(nl - 1) == 0x0D) {
        lineEnd = nl - 1;
        eol = '\r\n';
        pos = nl + 1;
      } else {
        lineEnd = nl;
        eol = '\n';
        pos = nl + 1;
      }
      lines.add((content: segment.substring(start, lineEnd), eol: eol));
      standalone.add(false);
    }
    if (!standalone.contains(true)) return segment;
    final blank = [
      for (var i = 0; i < lines.length; i++)
        !standalone[i] && lines[i].content.trim().isEmpty,
    ];
    final n = lines.length;
    final dropped = List<bool>.filled(n, false);
    var i = 0;
    while (i < n) {
      if (!standalone[i]) {
        i++;
        continue;
      }
      final runStart = i;
      var runEnd = i;
      var scan = i + 1;
      while (scan < n && (standalone[scan] || blank[scan])) {
        if (standalone[scan]) runEnd = scan;
        scan++;
      }
      for (var k = runStart; k <= runEnd; k++) {
        dropped[k] = true;
      }
      var bStart = runStart;
      while (bStart > 0 && !dropped[bStart - 1] && blank[bStart - 1]) {
        bStart--;
      }
      var aEnd = runEnd;
      while (aEnd + 1 < n && !dropped[aEnd + 1] && blank[aEnd + 1]) {
        aEnd++;
      }
      final hasProseBefore = bStart > 0 && !dropped[bStart - 1];
      final hasProseAfter = aEnd + 1 < n;
      if (!hasProseBefore || !hasProseAfter) {
        for (var k = bStart; k < runStart; k++) {
          dropped[k] = true;
        }
        for (var k = runEnd + 1; k <= aEnd; k++) {
          dropped[k] = true;
        }
      } else if (bStart < runStart && aEnd > runEnd) {
        for (var k = runEnd + 1; k <= aEnd; k++) {
          dropped[k] = true;
        }
      }
      i = runEnd + 1;
    }
    var lastKept = -1;
    for (var k = n - 1; k >= 0; k--) {
      if (!dropped[k]) {
        lastKept = k;
        break;
      }
    }
    if (lastKept < 0) return '';
    final dropTrailingEol = lastKept < n - 1;
    final out = StringBuffer();
    for (var k = 0; k <= lastKept; k++) {
      if (dropped[k]) continue;
      out.write(lines[k].content);
      if (k < lastKept || !dropTrailingEol) out.write(lines[k].eol);
    }
    return out.toString();
  }

  /// Where a standalone line (or lines, for a legacy tag spanning them)
  /// starting at [start] ends, including its line ending; null when it is
  /// not only suggestion markup.
  static int? _standaloneEndAt(String text, int start) {
    final len = text.length;
    var pos = start;
    var indent = 0;
    while (indent < 3 && pos < len && text.codeUnitAt(pos) == 0x20) {
      pos++;
      indent++;
    }
    if (pos < len &&
        (text.codeUnitAt(pos) == 0x20 || text.codeUnitAt(pos) == 0x09)) {
      return null;
    }
    var count = 0;
    while (pos < len) {
      final afterMarker = _skipMarker(text, pos);
      final button = _scanButton(text, afterMarker);
      final token = button ?? _scanLegacyXml(text, afterMarker);
      if (token == null || !token.closed) return null;
      count++;
      pos = token.end;
      while (pos < len && _isInlineSpace(text.codeUnitAt(pos))) {
        pos++;
      }
      if (pos >= len) return len;
      final cu = text.codeUnitAt(pos);
      if (cu == 0x0A) return pos + 1;
      if (cu == 0x0D && pos + 1 < len && text.codeUnitAt(pos + 1) == 0x0A) {
        return pos + 2;
      }
      if (cu == 0x0D && pos + 1 == len) return len;
    }
    return count == 0 ? null : len;
  }

  /// The suggestions at the end of [text], each whole; at most [max], none
  /// too long. Accepts both `[next-button:…]` and legacy
  /// `<reply_suggestion>…</reply_suggestion>` (where each line of a tag is
  /// one, as some models put them all in one).
  static List<String> of(String text) => _parse(text).suggestions;

  /// [text] with [suggestions] at its end, as the agent writes them.
  static String write(String text, List<String> suggestions) =>
      suggestions.isEmpty
      ? text
      : '$text\n${suggestions.map((said) => '[$buttonTag:$said]').join(' ')}';

  static const _open = '<$tag>';
  static const _close = '</$tag>';
  static const _buttonPrefix = '[$buttonTag';
  static const _buttonOpen = '[$buttonTag:';

  /// The tail suggestions of [text] and where they start; null when the
  /// text has no suggestion tail at its end.
  static ({int at, List<String> suggestions})? _tailOf(String text) {
    var proseStart = 0;
    for (final (_, end) in _fencedCode(text)) {
      proseStart = end;
    }
    final len = text.length;
    for (var lineStart = proseStart; lineStart < len;) {
      if (lineStart == 0 || text.codeUnitAt(lineStart - 1) == 0x0A) {
        final match = _matchTailFrom(text, lineStart);
        if (match != null && text.substring(match.at).trim().isNotEmpty) {
          return match;
        }
      }
      final nl = text.indexOf('\n', lineStart);
      if (nl < 0) break;
      lineStart = nl + 1;
    }
    return null;
  }

  /// Parses a suggestion tail that starts at [start] and runs to the end
  /// of [text] (including a token still being streamed).
  static ({int at, List<String> suggestions})? _matchTailFrom(
    String text,
    int start,
  ) {
    final len = text.length;
    var pos = start;
    var indent = 0;
    while (indent < 3 && pos < len && text.codeUnitAt(pos) == 0x20) {
      pos++;
      indent++;
    }
    if (pos < len &&
        (text.codeUnitAt(pos) == 0x20 || text.codeUnitAt(pos) == 0x09)) {
      return null;
    }
    final suggestions = <String>[];
    var count = 0;
    var first = true;
    while (true) {
      var tokenPos = pos;
      if (!first) {
        if (_isTrailingSpace(text, pos)) break;
        final between = _skipBetween(text, pos);
        if (between == null) return null;
        tokenPos = between;
      }
      first = false;

      final afterMarker = _skipMarker(text, tokenPos);
      final button = _scanButton(text, afterMarker);
      if (button != null) {
        if (!button.closed) {
          if (!_isTrailingSpace(text, button.end)) return null;
          return (at: start, suggestions: _unmodifiable(suggestions));
        }
        count++;
        _appendValid(
          suggestions,
          text.substring(button.contentStart, button.contentEnd),
        );
        pos = button.end;
        continue;
      }
      final xml = _scanLegacyXml(text, afterMarker);
      if (xml != null) {
        if (!xml.closed) {
          if (!_isTrailingSpace(text, xml.end)) return null;
          return (at: start, suggestions: _unmodifiable(suggestions));
        }
        count++;
        _appendValid(
          suggestions,
          text.substring(xml.contentStart, xml.contentEnd),
          splitLines: true,
        );
        pos = xml.end;
        continue;
      }

      // An opener still being streamed at the end of the text.
      if (_isButtonOpenPrefixSuffix(text, afterMarker) &&
          _precededBySpaceOrStart(text, tokenPos)) {
        return (at: start, suggestions: _unmodifiable(suggestions));
      }
      if (_isXmlOpenPrefixSuffix(text, tokenPos)) {
        return (at: start, suggestions: _unmodifiable(suggestions));
      }
      return null;
    }
    if (count == 0) return null;
    return (at: start, suggestions: _unmodifiable(suggestions));
  }

  static List<String> _unmodifiable(List<String> suggestions) =>
      suggestions.isEmpty ? const [] : List<String>.unmodifiable(suggestions);

  static void _appendValid(
    List<String> out,
    String raw, {
    bool splitLines = false,
  }) {
    if (out.length >= max) return;
    if (!splitLines) {
      final said = raw.trim();
      if (said.isNotEmpty && said.length <= maxLength) out.add(said);
      return;
    }
    for (final line in raw.split('\n')) {
      final said = line.trim();
      if (said.isNotEmpty && said.length <= maxLength) {
        out.add(said);
        if (out.length == max) return;
      }
    }
  }

  /// Scans a `[next-button:…]` (or full-width `：`) or bare empty
  /// `[next-button]` token starting at [start], matching balanced nested
  /// `[…]` and ignoring brackets inside same-line inline code spans
  /// (`` `…` ``). Returns null when [start] is preceded by a backtick or
  /// does not begin a button token.
  static ({int contentStart, int contentEnd, int end, bool closed})?
  _scanButton(String text, int start) {
    if (start > 0 && text.codeUnitAt(start - 1) == 0x60 /* ` */ ) return null;
    if (!text.startsWith(_buttonPrefix, start)) return null;
    final colonAt = start + _buttonPrefix.length;
    if (colonAt >= text.length) return null;
    final colon = text.codeUnitAt(colonAt);
    if (colon == 0x5D /* ] */ ) {
      return (
        contentStart: colonAt,
        contentEnd: colonAt,
        end: colonAt + 1,
        closed: true,
      );
    }
    if (colon != 0x3A /* : */ && colon != 0xFF1A /* ： */ ) return null;

    final contentStart = colonAt + 1;
    var i = contentStart;
    var depth = 1;
    final len = text.length;
    while (i < len) {
      final cu = text.codeUnitAt(i);
      if (cu == 0x0A /* \n */ || cu == 0x0D /* \r */ ) {
        return (
          contentStart: contentStart,
          contentEnd: i,
          end: i,
          closed: false,
        );
      }
      if (cu == 0x60 /* ` */ ) {
        final afterCode = _skipInlineCodeSpan(text, i);
        if (afterCode != null) {
          i = afterCode;
          continue;
        }
        // Unclosed backtick run: treat literally and advance past the run.
        while (i < len && text.codeUnitAt(i) == 0x60) {
          i++;
        }
        continue;
      }
      if (cu == 0x5B /* [ */ ) {
        depth++;
      } else if (cu == 0x5D /* ] */ ) {
        depth--;
        if (depth == 0) {
          return (
            contentStart: contentStart,
            contentEnd: i,
            end: i + 1,
            closed: true,
          );
        }
      }
      i++;
    }
    return (
      contentStart: contentStart,
      contentEnd: len,
      end: len,
      closed: false,
    );
  }

  /// If [start] opens an inline code span (one or more backticks) that closes
  /// on the same line, returns the index immediately after its closing
  /// backticks; otherwise null.
  static int? _skipInlineCodeSpan(String text, int start) {
    final len = text.length;
    var ticks = 0;
    while (start + ticks < len && text.codeUnitAt(start + ticks) == 0x60) {
      ticks++;
    }
    var i = start + ticks;
    while (i < len) {
      final cu = text.codeUnitAt(i);
      if (cu == 0x0A /* \n */ || cu == 0x0D /* \r */ ) return null;
      if (cu == 0x60 /* ` */ ) {
        var run = 0;
        while (i + run < len && text.codeUnitAt(i + run) == 0x60) {
          run++;
        }
        if (run == ticks) return i + run;
        i += run;
        continue;
      }
      i++;
    }
    return null;
  }

  /// Scans a legacy `<reply_suggestion>…</reply_suggestion>` tag (complete, or
  /// still streaming) starting at [start].
  static ({int contentStart, int contentEnd, int end, bool closed})?
  _scanLegacyXml(String text, int start) {
    if (start > 0 && text.codeUnitAt(start - 1) == 0x60 /* ` */ ) return null;
    if (!text.startsWith(_open, start)) return null;
    final contentStart = start + _open.length;
    final nextLt = text.indexOf('<', contentStart);
    if (nextLt >= 0) {
      if (text.startsWith(_close, nextLt)) {
        return (
          contentStart: contentStart,
          contentEnd: nextLt,
          end: nextLt + _close.length,
          closed: true,
        );
      }
      if (nextLt > contentStart && text.codeUnitAt(contentStart) == 0x60) {
        return null;
      }
      if (_isClosingTagPrefix(text, nextLt)) {
        return (
          contentStart: contentStart,
          contentEnd: nextLt,
          end: text.length,
          closed: false,
        );
      }
      return null;
    }
    if (contentStart < text.length && text.codeUnitAt(contentStart) == 0x60) {
      return null;
    }
    return (
      contentStart: contentStart,
      contentEnd: text.length,
      end: text.length,
      closed: false,
    );
  }

  /// Matches `</?[a-z_]*$` at [start].
  static bool _isClosingTagPrefix(String text, int start) {
    final len = text.length;
    if (start >= len || text.codeUnitAt(start) != 0x3C /* < */ ) return false;
    var i = start + 1;
    if (i < len && text.codeUnitAt(i) == 0x2F /* / */ ) i++;
    while (i < len) {
      final cu = text.codeUnitAt(i);
      if (!_isLowerAlpha(cu) && cu != 0x5F /* _ */ ) return false;
      i++;
    }
    return true;
  }

  /// Whether [text] from [start] to its end is an unfinished `[next-button:`
  /// opener (`[`, `[next-`).
  static bool _isButtonOpenPrefixSuffix(String text, int start) {
    final len = text.length;
    if (start < 0 || start >= len) return false;
    if (len - start > _buttonOpen.length) return false;
    if (text.codeUnitAt(start) != 0x5B /* [ */ ) return false;
    for (var i = start + 1; i < len; i++) {
      final cu = text.codeUnitAt(i);
      if (!_isLowerAlpha(cu) && cu != 0x2D /* - */ ) return false;
    }
    return _buttonOpen.startsWith(text.substring(start));
  }

  /// Whether [text] from [start] to its end is an unfinished
  /// `<reply_suggestion>` opener (`<`, `<reply_sugg`).
  static bool _isXmlOpenPrefixSuffix(String text, int start) {
    final len = text.length;
    if (start < 0 || start >= len) return false;
    if (len - start > _open.length) return false;
    if (text.codeUnitAt(start) != 0x3C /* < */ ) return false;
    for (var i = start + 1; i < len; i++) {
      final cu = text.codeUnitAt(i);
      if (!_isLowerAlpha(cu) && cu != 0x5F /* _ */ ) return false;
    }
    return _open.startsWith(text.substring(start));
  }

  /// Skips an optional list marker (`- `, `* `, `• `, `1. `, `2) `) at
  /// [start].
  static int _skipMarker(String text, int start) {
    final len = text.length;
    if (start >= len) return start;
    var i = start;
    final first = text.codeUnitAt(i);
    if (first == 0x2D /* - */ ||
        first == 0x2A /* * */ ||
        first == 0x2022 /* • */ ) {
      i++;
    } else if (_isAsciiDigit(first)) {
      var j = i + 1;
      while (j < len && _isAsciiDigit(text.codeUnitAt(j))) {
        j++;
      }
      if (j < len &&
          (text.codeUnitAt(j) == 0x2E /* . */ ||
              text.codeUnitAt(j) == 0x29 /* ) */ )) {
        i = j + 1;
      } else {
        return start;
      }
    } else {
      return start;
    }
    while (i < len && _isInlineSpace(text.codeUnitAt(i))) {
      i++;
    }
    return i;
  }

  static bool _isNewline(String text, int index) {
    final cu = text.codeUnitAt(index);
    if (cu == 0x0A) return true;
    return cu == 0x0D &&
        index + 1 < text.length &&
        text.codeUnitAt(index + 1) == 0x0A;
  }

  static int _afterNewline(String text, int index) =>
      text.codeUnitAt(index) == 0x0D ? index + 2 : index + 1;

  /// Skips the whitespace between two tail tokens (or blank lines and up to
  /// three spaces of indentation); null when the next line starts indented
  /// further than that.
  static int? _skipBetween(String text, int pos) {
    final len = text.length;
    var i = pos;
    while (i < len && _isInlineSpace(text.codeUnitAt(i))) {
      i++;
    }
    if (i >= len || !_isNewline(text, i)) return i;
    i = _afterNewline(text, i);
    while (i < len) {
      var j = i;
      while (j < len && _isInlineSpace(text.codeUnitAt(j))) {
        j++;
      }
      if (j < len && _isNewline(text, j)) {
        i = _afterNewline(text, j);
        continue;
      }
      break;
    }
    var indent = 0;
    while (indent < 3 && i < len && text.codeUnitAt(i) == 0x20) {
      i++;
      indent++;
    }
    if (i < len && (text.codeUnitAt(i) == 0x20 || text.codeUnitAt(i) == 0x09)) {
      return null;
    }
    return i;
  }

  static bool _isTrailingSpace(String text, int pos) {
    for (var i = pos; i < text.length; i++) {
      final cu = text.codeUnitAt(i);
      if (cu != 0x20 && cu != 0x09 && cu != 0x0A && cu != 0x0D) return false;
    }
    return true;
  }

  static bool _precededBySpaceOrStart(String text, int index) =>
      index == 0 || _isWhitespace(text.codeUnitAt(index - 1));

  static bool _isInlineSpace(int cu) => cu == 0x20 || cu == 0x09;

  static bool _isAsciiDigit(int cu) => cu >= 0x30 && cu <= 0x39;

  static bool _isLowerAlpha(int cu) => cu >= 0x61 && cu <= 0x7A;

  static bool _isWhitespace(int cu) =>
      cu == 0x20 ||
      cu == 0x09 ||
      cu == 0x0A ||
      cu == 0x0D ||
      cu == 0xA0 ||
      cu == 0xFEFF ||
      cu == 0x3000;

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
}
