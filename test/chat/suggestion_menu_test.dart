import 'package:baocode/chat/composer/composer_mock_data.dart';
import 'package:baocode/chat/composer/suggestion_menu.dart';
import 'package:baocode/ide/ide_hover.dart';
import 'package:baocode/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('file popup expands and preserves the path at narrow widths', (
    tester,
  ) async {
    const label = 'notes.txt';
    const path = '/long-workspace/another/末级目录';
    const suggestion = Suggestion(
      kind: SuggestionKind.file,
      label: label,
      detail: path,
      path: '$path/$label',
    );
    int? picked;
    Future<void> show(double width, double scale) => tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(scale)),
          child: Align(
            alignment: Alignment.topRight,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: width),
              child: SuggestionMenu(
                title: 'Files',
                matches: const [SuggestionMatch(suggestion, [])],
                highlighted: 0,
                onHighlight: (_) {},
                onSelect: (index) => picked = index,
              ),
            ),
          ),
        ),
      ),
    );

    final menu = find.byType(SuggestionMenu);
    await show(800, 1);
    expect(tester.getSize(menu).width, inInclusiveRange(361, 600));
    List<String?> visibleText() => tester
        .widgetList<Text>(
          find.descendant(of: menu, matching: find.byType(Text)),
        )
        .map((text) => text.data ?? text.textSpan?.toPlainText())
        .toList();
    expect(visibleText(), contains(path), reason: 'wide menu');

    await show(320, 1.35);
    expect(tester.getSize(menu).width, 320);
    expect(
      visibleText().whereType<String>(),
      contains(allOf(startsWith('…'), endsWith('末级目录'))),
      reason: 'a shortened path keeps the last directory',
    );
    expect(
      tester.widget<IdeHover>(find.byType(IdeHover)).message,
      suggestion.value,
    );
    await tester.tap(find.text(label, findRichText: true));
    expect(picked, 0);
    expect(tester.takeException(), isNull);
  });
}
