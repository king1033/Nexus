/// The server of a remote project (see bin/baocode_server.dart).
library;

export 'protocol.dart';
export 'src/acp/server_agy_runtime.dart' show ServerAgyRuntime;
export 'src/claude/claude_settings_file.dart';
export 'src/server/remote_lsp_registry.dart';
export 'src/server/remote_server.dart';
export 'src/server/server_builds.dart' show ServerBuilds;
export 'src/server/server_claude.dart' show ServerClaude;
export 'src/server/server_cli.dart' show ServerCli, runCodeCommand;
export 'src/server/server_session.dart';
export 'src/server/server_skills.dart' show ServerSkills;
export 'src/server/server_streams.dart'
    show
        FlagStreamCoalescer,
        GitWatchCoalescer,
        ServerStreams,
        StreamCoalescer,
        TreeWatchCoalescer;
