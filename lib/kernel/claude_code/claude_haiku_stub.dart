import 'package:bao_remote/acp.dart' show AgyProbeAnswer;

import '../../chat/chat_models.dart' show ImageAttachment;
import 'claude_haiku.dart';

/// The web runs no Claude Code.
Future<String> askClaudeHaiku(
  String system,
  String prompt, {
  Future<void>? cancel,
  String? model,
  Map<String, String>? env,
  List<({String name, ImageAttachment image})> images = const [],
  ClaudeHaikuTools? tools,
  String? session,
}) async => throw const ClaudeHaikuException(
  'This needs Claude Code, which the web cannot run.',
);

Future<AgyProbeAnswer> timeAgyAnswer(
  String system,
  String prompt, {
  required String model,
  Future<void>? cancel,
}) async =>
    throw const ClaudeHaikuException('Antigravity runs on the desktop only.');

Future<ClaudeTimedAnswer> timeClaudeAnswer(
  String system,
  String prompt, {
  Future<void>? cancel,
  String? model,
  Map<String, String>? env,
}) async => throw const ClaudeHaikuException(
  'This needs Claude Code, which the web cannot run.',
);
