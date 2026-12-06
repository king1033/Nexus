/// Plain-text plugin content for the input dock. The manifest's actions and
/// state-file references are outside the display contract.
class PluginPromptLabel {
  const PluginPromptLabel(this.plugin, this.text);

  final String plugin;
  final String text;

  static const limit = 12;
  static final _lineBreak = RegExp(r'\s+');
  static final _unsafeText = RegExp(
    r'[\x00-\x1f\x7f-\x9f\u061c\u200e\u200f\u202a-\u202e\u2066-\u2069]',
  );

  static String? _text(Object? value) {
    if (value is! String || value.length > 160) return null;
    final text = value.replaceAll(_lineBreak, ' ').trim();
    return text.isEmpty || _unsafeText.hasMatch(text) ? null : text;
  }

  static Iterable<PluginPromptLabel> parse(
    String plugin,
    Map<String, Object?> manifest,
  ) sync* {
    final name = _text(plugin);
    final ui = manifest['ui'];
    if (name == null || ui is! Map<String, Object?>) return;
    final slots = ui['slots'];
    if (slots is! List<Object?>) return;
    for (final slot in slots.whereType<Map<String, Object?>>()) {
      if (slot['slot'] != 'abovePrompt') continue;
      final label = slot['label'];
      final text = switch (slot['type']) {
        'button' => _text(label),
        'toggle' when label is Map<String, Object?> => _text(label['off']),
        'toggle' => _text(label),
        _ => null,
      };
      if (text != null) yield PluginPromptLabel(name, text);
    }
  }
}
