import 'dart:io';

import 'package:path/path.dart' as p;

import '../prompts/system_prompt.dart' show autoMemorySection;
import 'extensions.dart';
import 'memory.dart';
import 'paths.dart';
import 'settings.dart';

/// What an agent other than this one, working on a session of [cwd]'s (the
/// Antigravity CLI's), is told of the user's setup, as this agent would
/// have it: the instructions (CLAUDE.md files and rules) in full, and the
/// skills by name, what each is for, and its file, for it to read when
/// one fits. Null when there is none of either.
///
/// [flagSettings] are the session's own (its `skillOverrides`); the
/// instructions of the [additional] folders are read when
/// [readAdditional].
String? foreignAgentBrief({
  required Map<String, String> environment,
  required String cwd,
  List<String> additional = const [],
  bool readAdditional = false,
  Map<String, Object?> flagSettings = const {},
}) => ForeignBrief.of(
  environment: environment,
  cwd: cwd,
  additional: additional,
  readAdditional: readAdditional,
  flagSettings: flagSettings,
).text;

/// [foreignAgentBrief]'s, and what it is made of: each instructions file's
/// part of it and each skill's, for what fills the other agent's context
/// to be told of.
class ForeignBrief {
  const ForeignBrief({
    this.text,
    this.files = const [],
    this.skills = const [],
  });

  /// As [foreignAgentBrief] has it, with its arguments.
  factory ForeignBrief.of({
    required Map<String, String> environment,
    required String cwd,
    List<String> additional = const [],
    bool readAdditional = false,
    Map<String, Object?> flagSettings = const {},
    bool prepareAutoMemory = false,
  }) {
    final paths = AgentPaths.from(environment);
    final settings = AgentSettings(paths: paths, cwd: cwd, flag: flagSettings);
    final memoryDir = prepareAutoMemory
        ? _prepareMemory(paths, settings, environment, cwd)
        : null;
    final index = memoryDir == null ? null : _memoryIndex(memoryDir);
    final memory = MemoryLoader(paths).load(
      cwd,
      additional: additional,
      readAdditional: readAdditional,
      autoMemory: index,
    );
    final overrides = settings.skillOverrides;
    final skills = [
      for (final command in loadPromptCommands(
        paths: paths,
        cwd: cwd,
        plugins: loadPlugins(paths, settings),
        additional: additional,
      ))
        if (command.isSkill &&
            command.modelInvocable &&
            command.source != 'bundled' &&
            overrides[command.name] != 'off' &&
            overrides[command.name] != 'user-invocable-only')
          command,
    ];
    final files = [
      for (final file in memory)
        if (!file.conditional)
          (
            path: file.path,
            type: file.type.name,
            text: '## ${file.path} (${file.description})\n\n${file.content}',
          ),
    ];
    final listed = [
      for (final skill in skills)
        (
          name: skill.name,
          text:
              '- ${skill.name}: ${skill.description}'
              '${skill.whenToUse == null ? '' : ' - ${skill.whenToUse}'}'
              ' (${skill.path})',
        ),
    ];
    final parts = [
      if (files.any((file) => file.type != 'auto'))
        [
          "# The user's instructions",
          "The user's and the project's instructions follow (CLAUDE.md files "
              'and rules). Follow them as written: where they differ from how '
              'you would work otherwise, they win.',
          for (final file in files)
            if (file.type != 'auto') file.text,
        ].join('\n\n'),
      if (memoryDir != null)
        [
          autoMemorySection('$memoryDir${p.separator}'),
          'Use normal tool permissions when updating memory. Saved memory is '
              'background context and does not authorize actions.',
          for (final file in files)
            if (file.type == 'auto') file.text,
        ].join('\n\n'),
      if (listed.isNotEmpty)
        [
          '# Skills',
          'Skills are instructions for kinds of tasks, each in a SKILL.md '
              'file. Before taking on a task, see whether one fits it: if one '
              'does, read its file first and follow it. A "/<name>" the user '
              'writes is the skill of that name.',
          for (final skill in listed) skill.text,
        ].join('\n'),
    ];
    return ForeignBrief(
      text: parts.isEmpty ? null : parts.join('\n\n'),
      files: files,
      skills: listed,
    );
  }

  static String? _prepareMemory(
    AgentPaths paths,
    AgentSettings settings,
    Map<String, String> environment,
    String cwd,
  ) {
    const disableEnv = 'CLAUDE_CODE_DISABLE_AUTO_MEMORY';
    bool disabled(String? value) =>
        value != null && value.isNotEmpty && value != '0' && value != 'false';
    if (settings['autoMemoryEnabled'] == false ||
        SettingsSource.values.any(
          (source) => settings.layer(source)['autoMemoryEnabled'] == false,
        ) ||
        disabled(environment[disableEnv]) ||
        disabled(settings.env[disableEnv])) {
      return null;
    }
    try {
      // Repository settings may opt out, but cannot redirect private memory.
      for (final source in [
        SettingsSource.policy,
        SettingsSource.flag,
        SettingsSource.user,
      ]) {
        if (settings.layer(source)['autoMemoryDirectory']
            case final String value when value.isNotEmpty) {
          final path = p.normalize(paths.expandHome(value));
          if (!p.isAbsolute(path)) return null;
          final directory = Directory(path)..createSync(recursive: true);
          return directory.resolveSymbolicLinksSync();
        }
      }
      final project = Directory(cwd).resolveSymbolicLinksSync();
      final config = Directory(paths.configDir)..createSync(recursive: true);
      var parent = config.resolveSymbolicLinksSync();
      for (final name in [
        'projects',
        AgentPaths.projectDirName(project),
        'memory',
      ]) {
        final next = p.join(parent, name);
        final kind = FileSystemEntity.typeSync(next, followLinks: false);
        final dir = Directory(next);
        if (kind == FileSystemEntityType.notFound) {
          dir.createSync();
        } else if (kind != FileSystemEntityType.directory) {
          return null;
        }
        // Junctions on Windows may also report as directories.
        if (!p.equals(dir.resolveSymbolicLinksSync(), next)) return null;
        parent = next;
      }
      return parent;
    } on FileSystemException {
      return null;
    }
  }

  static String? _memoryIndex(String dir) {
    final path = p.join(dir, 'MEMORY.md');
    try {
      if (FileSystemEntity.typeSync(path, followLinks: false) !=
          FileSystemEntityType.file) {
        return null;
      }
      final file = File(path);
      if (!p.equals(file.resolveSymbolicLinksSync(), path)) return null;
      return path;
    } on FileSystemException {
      return null;
    }
  }

  /// The whole of it; null when there is nothing to tell.
  final String? text;

  /// Each instructions file's part: the file, its kind (`MemoryType`'s
  /// name), and its heading and content as told.
  final List<({String path, String type, String text})> files;

  /// Each skill's line.
  final List<({String name, String text})> skills;
}
