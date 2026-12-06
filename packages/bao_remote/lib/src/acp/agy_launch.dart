/// Inputs to the ACP-to-stream-json adapter shared by desktop and SSH.
class AgyLaunch {
  const AgyLaunch({
    required this.cwd,
    this.resume,
    this.model,
    this.permissionMode,
    this.effort,
    this.autocompact,
    this.persist = true,
    this.directories = const [],
    this.folderInstructions = true,
    this.instructions,
    this.sdkServers = const [],
    this.flagSettings = const {},
    this.appendedSystemPrompt = '',
    this.signInHint =
        'Sign in to Antigravity in Settings → Models → Antigravity.',
  });

  final String cwd;
  final String? resume;
  final String? model;
  final String? permissionMode;
  final String? effort;
  final int? autocompact;
  final bool persist;
  final List<String> directories;
  final bool folderInstructions;
  final String? instructions;
  final List<String> sdkServers;
  final Map<String, Object?> flagSettings;
  final String appendedSystemPrompt;
  final String signInHint;
}
