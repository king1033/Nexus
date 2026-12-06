import 'package:flutter/foundation.dart' show Listenable;

/// Whether the agent's file changes are accepted automatically instead of held
/// for review: the `chat.autoKeepChanges` setting, off unless set to true.
///
/// Per-turn rewind snapshots are still recorded so editing and resending an
/// earlier message can revert files per `chat.rewindFiles`.
abstract final class AutoKeepChangesSetting {
  static const settingKey = 'chat.autoKeepChanges';

  /// Off unless set to true.
  static bool enabled(Object? setting) => setting == true;

  /// The current setting and the notifier that reports changes;
  /// main() points them at settings.json.
  static bool Function() current = () => false;
  static Listenable? changes;
}
