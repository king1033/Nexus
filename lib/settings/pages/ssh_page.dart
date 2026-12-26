import 'dart:async';
import 'dart:io';

import 'package:bao_remote/acp.dart'
    show AgyAuthorization, AgyModel, AgyProbeAnswer, AgyQuota, AgyUnavailable;
import 'package:bao_remote/client.dart';
import 'package:bao_remote/claude.dart' show ClaudeNotInstalled;
import 'package:flutter/material.dart' show MaterialLocalizations, TimeOfDay;
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;

import '../../ide/ide_button.dart';
import '../../ide/ide_dialog.dart';
import '../../ide/ide_menu.dart';
import '../../l10n/l10n.dart';
import '../../remote/agy_browser_callback.dart';
import '../../remote/remote_files.dart' show defaultRemoteConfigHosts;
import '../../remote/remote_host_settings.dart';
import '../../remote/remote_location.dart';
import '../../remote/remote_skills.dart';
import '../../remote/remote_status.dart' show sshErrorText;
import '../../remote/ssh_host.dart';
import '../../remote/ssh_passwords.dart';
import '../../workspace/editor_launcher.dart' show openExternal;
import '../../workspace/ssh_server_edit.dart';
import '../../workspace/window_controls.dart';
import '../../workspace/workspace.dart';
import '../user_settings.dart';
import 'model_dialogs.dart' show ModelDialogFrame;
import 'models_page.dart' show modelTestPrompt;
import 'settings_dropdown.dart';
import 'settings_widgets.dart';

/// Settings → SSH Servers: the servers remote projects connect to, added,
/// edited (the window's form: see [editSshServer]), connected to or
/// disconnected from, and removed; those of `~/.ssh/config` listed as they
/// are there; and whether each one's agents may act on this machine
/// ([RemoteHostSettings.localAccess]).
class SshSettingsPage extends StatefulWidget {
  const SshSettingsPage({
    super.key,
    this.workspace,
    this.settings,
    this.configHosts,
    this.openAgyAuthorization,
  });

  /// The window's; none under test.
  final Workspace? workspace;

  /// `settings.json`, for remote-wide options (sharing local user skills);
  /// none under test where not given.
  final UserSettings? settings;

  /// The hosts of `~/.ssh/config`; [defaultRemoteConfigHosts] when not
  /// given.
  final Future<List<String>> Function()? configHosts;

  final Future<bool> Function(Uri)? openAgyAuthorization;

  @override
  State<SshSettingsPage> createState() => _SshSettingsPageState();
}

enum _AgyProbe { models, quota, signIn, test, install }

class _AgySignInFailure implements Exception {
  const _AgySignInFailure(this.detail);

  final String detail;
}

class _SshSettingsPageState extends State<SshSettingsPage> {
  List<String> _config = const [];
  final Set<SshHost> _refreshing = {};
  final _agyProbes = <SshHost, (_AgyProbe, Completer<void>)>{};

  @override
  void dispose() {
    for (final (_, cancel) in _agyProbes.values) {
      if (!cancel.isCompleted) cancel.complete();
    }
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    unawaited(_loadConfig());
  }

  Future<void> _loadConfig() async {
    final hosts = await (widget.configHosts ?? defaultRemoteConfigHosts)()
        .catchError((Object _) => const <String>[]);
    if (mounted) setState(() => _config = hosts);
  }

  static String? get _configFile {
    final home =
        Platform.environment['HOME'] ?? Platform.environment['USERPROFILE'];
    return home == null ? null : p.join(home, '.ssh', 'config');
  }

  Future<void> _edit(Workspace workspace, {String? host}) async {
    final result = await editSshServer(
      context,
      workspace,
      host: host,
      configHosts: _config,
    );
    if (result == null || !result.connect) return;
    final ssh = SshHosts.instance[result.host];
    if (ssh.state != SshHostState.connected) ssh.reconnect().ignore();
  }

  Future<void> _refreshClaude(SshHost ssh, String label) async {
    final client = ssh.client;
    if (ssh.state != SshHostState.connected ||
        client == null ||
        _refreshing.contains(ssh)) {
      return;
    }
    setState(() => _refreshing.add(ssh));
    var interrupted = false;
    void trackConnection() {
      if (ssh.state != SshHostState.connected ||
          !identical(ssh.client, client)) {
        interrupted = true;
      }
    }

    ssh.addListener(trackConnection);
    final l10n = context.l10n;
    String detail;
    try {
      final path = await client.refreshClaude();
      detail = l10n.sshSettingsClaudeFound(path);
    } on ClaudeNotInstalled {
      detail = l10n.sshSettingsClaudeNotFound;
    } on RemoteException catch (error) {
      detail = error.code == RpcError.methodNotFound
          ? l10n.sshSettingsClaudeRefreshUnsupported
          : l10n.sshSettingsClaudeRefreshFailed;
    } on Object {
      detail = l10n.sshSettingsClaudeRefreshFailed;
    } finally {
      ssh.removeListener(trackConnection);
      _refreshing.remove(ssh);
      if (mounted) setState(() {});
    }
    if (!mounted || interrupted || !identical(ssh.client, client)) return;
    await showIdeDialog(
      context,
      message: '$label · ${l10n.sshSettingsRefreshClaude}',
      detail: detail,
      type: IdeDialogType.info,
      buttons: [l10n.commonOk],
      cancel: null,
    );
  }

  void _cancelAgy(SshHost ssh) {
    final cancel = _agyProbes[ssh]?.$2;
    if (cancel != null && !cancel.isCompleted) cancel.complete();
  }

  Future<void> _signInAgy(
    RemoteClient client,
    String title,
    Completer<void> cancel,
  ) async {
    final finished = Completer<void>();
    final failed = Completer<void>();
    final dismiss = Future.any([finished.future, cancel.future]);
    bool active() => mounted && !cancel.isCompleted && !finished.isCompleted;
    final l10n = context.l10n;
    Future<void>? interaction;
    _AgySignInFailure? failure;
    try {
      await client.signInAgy(
        cancel: Future.any([cancel.future, failed.future]),
        onAuthorization: (challenge, submit) {
          if (!active()) return;
          interaction =
              _authorizeAgy(challenge, submit, title, dismiss, active, () {
                if (active()) cancel.complete();
              }).onError((Object error, _) {
                if (!active()) return;
                failure = error is _AgySignInFailure
                    ? error
                    : _AgySignInFailure(l10n.sshSettingsAgySignInFailed);
                failed.complete();
              });
        },
      );
    } on RpcCancelled {
      if (failure == null) rethrow;
    } finally {
      finished.complete();
      await interaction;
    }
    if (failure case final error?) throw error;
  }

  Future<void> _authorizeAgy(
    AgyAuthorization challenge,
    Future<void> Function(String, String?) submit,
    String title,
    Future<void> dismiss,
    bool Function() active,
    VoidCallback cancel,
  ) async {
    final l10n = context.l10n;
    final answer = await showIdeInputDialog(
      context,
      message: title,
      detail: l10n.sshSettingsAgyAuthorizeDetail,
      buttons: [l10n.sshSettingsAgyOpenBrowser],
      type: IdeDialogType.info,
      dismiss: dismiss,
    );
    if (!active() || !mounted) return;
    if (answer == null) {
      cancel();
      return;
    }

    AgyBrowserCallback? listener;
    try {
      if (!challenge.manual) {
        try {
          listener = await AgyBrowserCallback.bind(challenge);
        } on SocketException {
          throw _AgySignInFailure(l10n.sshSettingsAgyCallbackUnavailable);
        }
      }
      if (!active() || !mounted) return;
      final opened =
          await (widget.openAgyAuthorization?.call(challenge.url) ??
                  (Platform.isWindows
                      ? WindowControls.openExternal(
                          challenge.url.toString(),
                          logTarget: false,
                        )
                      : openExternal(challenge.url.toString())))
              .timeout(const Duration(seconds: 10), onTimeout: () => false);
      if (!active() || !mounted) return;
      if (!opened) throw _AgySignInFailure(l10n.sshSettingsAgyBrowserFailed);

      if (listener == null) {
        final entered = await showIdeInputDialog(
          context,
          message: title,
          detail: l10n.sshSettingsAgyCodeDetail,
          inputs: [
            IdeDialogInput(placeholder: l10n.sshSettingsAgyCode, obscure: true),
          ],
          buttons: [l10n.sshSettingsAgySubmitCode],
          type: IdeDialogType.info,
          dismiss: dismiss,
        );
        if (!active()) return;
        if (entered == null) {
          cancel();
          return;
        }
        await submit(entered.values.single.trim(), null);
      } else {
        final result = listener.code;
        var received = false;
        final waiting =
            showIdeInputDialog(
              context,
              message: title,
              detail: l10n.sshSettingsAgyWaitingBrowser,
              buttons: const [],
              type: IdeDialogType.info,
              dismiss: Future.any([
                dismiss,
                result.then<void>((_) => received = true),
              ]),
            ).then((_) {
              if (!received && active()) cancel();
            });
        final code = await Future.any([
          result,
          dismiss.then<String?>((_) => null),
        ]);
        if (!active()) return;
        if (code == null) {
          throw _AgySignInFailure(l10n.sshSettingsAgySignInFailed);
        }
        await waiting;
        if (active()) await submit(code, challenge.state);
      }
    } finally {
      await listener?.close();
    }
  }

  Future<void> _probeAgy(SshHost ssh, String label, _AgyProbe kind) async {
    final client = ssh.client;
    if (ssh.state != SshHostState.connected ||
        client == null ||
        _agyProbes.containsKey(ssh)) {
      return;
    }
    final cancel = Completer<void>();
    setState(() => _agyProbes[ssh] = (kind, cancel));
    void trackConnection() {
      if (!cancel.isCompleted &&
          (ssh.state != SshHostState.connected ||
              !identical(ssh.client, client))) {
        cancel.complete();
      }
    }

    ssh.addListener(trackConnection);
    final l10n = context.l10n;
    final quota = kind == _AgyProbe.quota;
    final signIn = kind == _AgyProbe.signIn;
    final install = kind == _AgyProbe.install;
    final title =
        '$label · ${switch (kind) {
          _AgyProbe.models => l10n.sshSettingsAgyTitle,
          _AgyProbe.test => l10n.modelsTest,
          _AgyProbe.quota => l10n.sshSettingsAgyQuotaTitle,
          _AgyProbe.signIn => l10n.sshSettingsAgySignIn,
          _AgyProbe.install => l10n.sshSettingsAgyInstall,
        }}';
    final failed = switch (kind) {
      _AgyProbe.models || _AgyProbe.test => l10n.sshSettingsAgyCheckFailed,
      _AgyProbe.quota => l10n.sshSettingsAgyQuotaFailed,
      _AgyProbe.signIn => l10n.sshSettingsAgySignInFailed,
      _AgyProbe.install => l10n.sshSettingsAgyInstallFailed,
    };
    AgyQuota? result;
    List<AgyModel> catalog = const [];
    String? detail;
    try {
      if (install) {
        final choice = await showIdeInputDialog(
          context,
          message: title,
          detail: l10n.sshSettingsAgyInstallConfirm,
          buttons: [l10n.agyInstall],
          dismiss: cancel.future,
        );
        if (choice?.button != 0 || !mounted || cancel.isCompleted) return;
        final version = await client.installAgy(cancel: cancel.future);
        detail = l10n.sshSettingsAgyInstallDone(version);
      } else if (quota) {
        result = await client.getAgyQuota(cancel: cancel.future);
      } else {
        if (signIn) {
          await _signInAgy(client, title, cancel);
          if (cancel.isCompleted || !mounted) return;
        }
        final models = await client.listAgyModels(cancel: cancel.future);
        if (!cancel.isCompleted) {
          ssh.publishAgyModels(client, models);
          catalog = models;
        }
        detail = [
          l10n.sshSettingsAgyModelsFound(models.length),
          for (final model in models.take(8))
            model.label.isEmpty || model.label == model.id
                ? model.id
                : '${model.label} (${model.id})',
          if (models.length > 8)
            l10n.sshSettingsAgyMoreModels(models.length - 8),
        ].join('\n');
      }
    } on _AgySignInFailure catch (error) {
      detail = error.detail;
    } on AgyUnavailable catch (error) {
      if (!quota &&
          !cancel.isCompleted &&
          (error.notInstalled || error.signIn)) {
        ssh.publishAgyModels(client, const []);
      }
      detail = error.notInstalled
          ? l10n.sshSettingsAgyNotFound
          : error.signIn
          ? l10n.sshSettingsAgySignInRequired
          : failed;
    } on RemoteException catch (error) {
      detail = error.code == RpcError.methodNotFound
          ? switch (kind) {
              _AgyProbe.models ||
              _AgyProbe.test => l10n.sshSettingsAgyCheckUnsupported,
              _AgyProbe.quota => l10n.sshSettingsAgyQuotaUnsupported,
              _AgyProbe.signIn => l10n.sshSettingsAgySignInUnsupported,
              _AgyProbe.install => l10n.sshSettingsAgyInstallUnsupported,
            }
          : failed;
    } on Object {
      detail = failed;
    } finally {
      ssh.removeListener(trackConnection);
      _agyProbes.remove(ssh);
      if (mounted) setState(() {});
    }
    if (!mounted || cancel.isCompleted || !identical(ssh.client, client)) {
      return;
    }
    final choice = await showIdeDialog(
      context,
      message: title,
      detail: result == null ? detail : _agyQuotaDetail(context, result),
      scrollDetail: quota,
      type: IdeDialogType.info,
      buttons: [l10n.commonOk, if (catalog.isNotEmpty) l10n.modelsTest],
      cancel: null,
    );
    if (choice == 1 && mounted && identical(ssh.client, client)) {
      await _testAgy(ssh, client, label, catalog);
    }
  }

  Future<void> _testAgy(
    SshHost ssh,
    RemoteClient client,
    String label,
    List<AgyModel> catalog,
  ) async {
    final l10n = context.l10n;
    var selected = catalog.first;
    String name(AgyModel model) =>
        model.label.isEmpty || model.label == model.id
        ? model.id
        : '${model.label} (${model.id})';
    final title = '$label · ${l10n.modelsTest}';
    final model = await showGeneralDialog<AgyModel>(
      context: context,
      barrierDismissible: true,
      barrierLabel: l10n.commonDismiss,
      pageBuilder: (dialog, _, _) => StatefulBuilder(
        builder: (context, setState) => ModelDialogFrame(
          title: title,
          actions: [
            IdeButton(
              label: l10n.modelsTestModel,
              onPressed: () => Navigator.pop(dialog, selected),
            ),
            IdeButton(
              label: l10n.commonCancel,
              secondary: true,
              onPressed: () => Navigator.pop(dialog),
            ),
          ],
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            heightFactor: 1,
            child: SettingsDropdown(
              current: name(selected),
              semanticLabel: '${l10n.modelsModelId}: ${name(selected)}',
              entries: () => [
                for (final option in catalog)
                  IdeMenuAction(
                    name(option),
                    checked: option.id == selected.id,
                    onSelected: () => setState(() => selected = option),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    bool connected() =>
        ssh.state == SshHostState.connected && identical(ssh.client, client);
    if (!mounted ||
        model == null ||
        !connected() ||
        !ssh.agyModels.any((item) => item.id == model.id) ||
        _agyProbes.containsKey(ssh)) {
      return;
    }

    final cancel = Completer<void>();
    final done = Completer<void>();
    setState(() => _agyProbes[ssh] = (_AgyProbe.test, cancel));
    void stop() {
      if (!cancel.isCompleted) cancel.complete();
    }

    void trackConnection() {
      if (!connected()) stop();
    }

    ssh.addListener(trackConnection);
    final waiting = showIdeInputDialog(
      context,
      message: '$title · ${name(model)}',
      detail: l10n.modelsTesting,
      type: IdeDialogType.info,
      buttons: const [],
      dismiss: Future.any([done.future, cancel.future]),
    );
    unawaited(
      waiting.then((_) {
        if (!done.isCompleted) stop();
      }),
    );
    AgyProbeAnswer? answer;
    String? failure;
    try {
      answer = await client.testAgyModel(
        model: model.id,
        system: 'Do exactly as asked.',
        prompt: modelTestPrompt,
        cancel: cancel.future,
      );
    } on AgyUnavailable catch (error) {
      failure = error.signIn
          ? l10n.sshSettingsAgySignInRequired
          : error.notInstalled
          ? l10n.sshSettingsAgyNotFound
          : error.message;
    } on Object catch (error) {
      failure = '$error';
    } finally {
      ssh.removeListener(trackConnection);
      _agyProbes.remove(ssh);
      if (mounted) setState(() {});
      done.complete();
    }
    await waiting;
    if (!mounted || cancel.isCompleted || !connected()) return;
    String seconds(Duration duration) =>
        (duration.inMilliseconds / 1000).toStringAsFixed(2);
    await showIdeDialog(
      context,
      message: '$title · ${name(model)}',
      detail: answer == null
          ? l10n.modelsTestFailed(failure ?? l10n.modelsTestModelFailed)
          : [
              l10n.modelsTestFirstText(seconds(answer.firstText)),
              l10n.modelsTestTotal(seconds(answer.lastText)),
              answer.text,
            ].join('\n'),
      scrollDetail: true,
      type: IdeDialogType.info,
      buttons: [l10n.commonOk],
      cancel: null,
    );
  }

  static String _agyQuotaDetail(BuildContext context, AgyQuota quota) {
    final l10n = context.l10n;
    if (quota.groups.isEmpty) return l10n.sshSettingsAgyQuotaEmpty;
    final percent = NumberFormat.percentPattern(
      Localizations.localeOf(context).toLanguageTag(),
    )..maximumFractionDigits = 1;
    final dates = MaterialLocalizations.of(context);
    final use24Hour = MediaQuery.alwaysUse24HourFormatOf(context);
    return [
      for (final group in quota.groups)
        [
          group.name,
          for (final bucket in group.buckets) ...[
            l10n.sshSettingsAgyQuotaRemaining(switch (bucket.window
                .toLowerCase()) {
              'daily' => l10n.sshSettingsAgyQuotaDaily,
              'weekly' => l10n.sshSettingsAgyQuotaWeekly,
              _ => bucket.window,
            }, percent.format(bucket.remainingFraction)),
            if (bucket.resetTime?.toLocal() case final time?)
              l10n.sshSettingsAgyQuotaReset(
                dates.formatShortDate(time),
                dates.formatTimeOfDay(
                  TimeOfDay.fromDateTime(time),
                  alwaysUse24HourFormat: use24Hour,
                ),
              ),
          ],
        ].join('\n'),
    ].join('\n\n');
  }

  Future<void> _disconnect(Workspace? workspace, String host) async {
    final l10n = context.l10n;
    final answer = await showIdeDialog(
      context,
      message: l10n.sshSettingsDisconnectTitle(
        workspace?.hostLabel(host) ?? host,
      ),
      detail: l10n.sshSettingsDisconnectDetail,
      buttons: [l10n.sshSettingsDisconnect],
    );
    if (answer == 0) await SshHosts.instance[host].close();
  }

  Future<void> _remove(Workspace workspace, String host) async {
    final l10n = context.l10n;
    final answer = await showIdeDialog(
      context,
      message: l10n.sidebarRemoveHostTitle(workspace.hostLabel(host)),
      detail: l10n.sidebarRemoveHostMessage,
      buttons: [l10n.sidebarRemove],
    );
    if (answer != 0) return;
    workspace.removeSshHost(host);
    // What the form kept of it goes with it.
    await SshHosts.instance.passwords
        .keep(SshPasswords.serverId(host), null)
        .catchError((Object _) {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final workspace = widget.workspace;
    if (workspace == null) {
      return SettingsPage(
        title: l10n.settingsSectionSsh,
        description: l10n.sshSettingsDescription,
        children: const [],
      );
    }
    return ListenableBuilder(
      listenable: Listenable.merge([
        workspace,
        SshHosts.instance,
        RemoteHostSettings.instance,
        ?widget.settings,
      ]),
      builder: (context, _) {
        // Those the app's form edits: not ~/.ssh/config's, nor WSL's.
        final servers = [
          for (final host in {
            ...workspace.sshServers.keys,
            ...workspace.sshHosts,
          })
            if (workspace.sshServers.containsKey(host) ||
                !_config.contains(host) && !RemoteLocation.isWsl(host))
              host,
        ];
        final configFile = _configFile;
        return SettingsPage(
          title: l10n.settingsSectionSsh,
          description: l10n.sshSettingsDescription,
          children: [
            SettingsGroup(
              title: l10n.sshSettingsServers,
              description: l10n.sshSettingsServersDescription,
              children: [
                for (final host in servers)
                  _HostRow(
                    host: host,
                    label: workspace.hostLabel(host),
                    details: _details(l10n, workspace, host),
                    saved: workspace.sshServers[host],
                    core: workspace.sshServers[host]?.core,
                    onCoreChanged: (core) {
                      final server = workspace.sshServers[host];
                      if (server == null || server.core == core) return;
                      workspace.saveSshServer(
                        host,
                        SshServer(
                          hostName: server.hostName,
                          user: server.user,
                          port: server.port,
                          auth: server.auth,
                          identityFile: server.identityFile,
                          jump: server.jump,
                          jumpEd25519Fingerprint: server.jumpEd25519Fingerprint,
                          core: core,
                        ),
                        name: workspace.hostLabel(host),
                      );
                    },
                    refreshing: _refreshing.contains(SshHosts.instance[host]),
                    onRefresh: () => _refreshClaude(
                      SshHosts.instance[host],
                      workspace.hostLabel(host),
                    ),
                    agyProbe: _agyProbes[SshHosts.instance[host]]?.$1,
                    onCancelAgy: () => _cancelAgy(SshHosts.instance[host]),
                    onAgyProbe: (kind) => _probeAgy(
                      SshHosts.instance[host],
                      workspace.hostLabel(host),
                      kind,
                    ),
                    onEdit: () => unawaited(_edit(workspace, host: host)),
                    onDisconnect: () => unawaited(_disconnect(workspace, host)),
                    onRemove: () => unawaited(_remove(workspace, host)),
                  ),
                SettingsRow(
                  label: servers.isEmpty
                      ? l10n.sshSettingsNone
                      : l10n.sshServerAddTitle,
                  description: l10n.sshServerAddSubtitle,
                  trailing: IdeButton(
                    label: l10n.sshSettingsAdd,
                    onPressed: () => unawaited(_edit(workspace)),
                  ),
                ),
              ],
            ),
            if (_config.isNotEmpty)
              SettingsGroup(
                title: l10n.sshSettingsConfigHosts,
                description: l10n.sshSettingsConfigHostsDescription,
                children: [
                  for (final host in _config)
                    _HostRow(
                      host: host,
                      label: host,
                      details: const [],
                      refreshing: _refreshing.contains(SshHosts.instance[host]),
                      onRefresh: () =>
                          _refreshClaude(SshHosts.instance[host], host),
                      agyProbe: _agyProbes[SshHosts.instance[host]]?.$1,
                      onCancelAgy: () => _cancelAgy(SshHosts.instance[host]),
                      onAgyProbe: (kind) =>
                          _probeAgy(SshHosts.instance[host], host, kind),
                      core: workspace.sshServers.containsKey(host)
                          ? null
                          : RemoteHostSettings.instance.core(host),
                      onCoreChanged: workspace.sshServers.containsKey(host)
                          ? null
                          : (core) =>
                                RemoteHostSettings.instance.setCore(host, core),
                      onDisconnect: () =>
                          unawaited(_disconnect(workspace, host)),
                    ),
                  if (configFile != null && File(configFile).existsSync())
                    SettingsRow(
                      label: '~/.ssh/config',
                      trailing: IdeButton(
                        label: l10n.sshSettingsOpenConfig,
                        secondary: true,
                        onPressed: () => unawaited(openExternal(configFile)),
                      ),
                    ),
                ],
              ),
            if (widget.settings case final settings?)
              SettingsGroup(
                title: l10n.remoteShareUserSkillsGroup,
                children: [
                  SettingsSwitchRow(
                    label: l10n.remoteShareUserSkills,
                    description: l10n.remoteShareUserSkillsDetail,
                    value: RemoteSkillsSetting.enabled(
                      settings[RemoteSkillsSetting.settingKey],
                    ),
                    onChanged: (on) => unawaited(
                      settings
                          .update(
                            RemoteSkillsSetting.settingKey,
                            on ? null : RemoteSkillsSetting.off,
                          )
                          .catchError((Object error) {
                            debugPrint(
                              '${RemoteSkillsSetting.settingKey} not kept: '
                              '$error',
                            );
                          }),
                    ),
                  ),
                ],
              ),
            if ([
                  ...{...servers, ..._config},
                ]
                case final hosts when hosts.isNotEmpty)
              _localAccess(l10n, workspace, hosts),
          ],
        );
      },
    );
  }

  /// Whether each of [hosts]' agents may act on this machine (on unless
  /// turned off), and, where a command card was told to always allow it,
  /// asking again.
  static Widget _localAccess(
    AppLocalizations l10n,
    Workspace workspace,
    List<String> hosts,
  ) {
    final settings = RemoteHostSettings.instance;
    return SettingsGroup(
      title: l10n.remoteLocalAccess,
      description: l10n.remoteLocalAccessDetail,
      children: [
        for (final host in hosts)
          if (settings.runsWithoutAsking(host))
            SettingsRow(
              label: workspace.hostLabel(host),
              description: l10n.remoteLocalAccessNoAsking,
              trailing: SettingsButtons(
                children: [
                  IdeButton(
                    label: l10n.remoteLocalAccessAskAgain,
                    secondary: true,
                    onPressed: () => settings.setRunsWithoutAsking(host, false),
                  ),
                  SettingsSwitch(
                    value: true,
                    semanticLabel: workspace.hostLabel(host),
                    onChanged: (on) => settings.setLocalAccess(host, on),
                  ),
                ],
              ),
            )
          else
            SettingsSwitchRow(
              label: workspace.hostLabel(host),
              value: settings.localAccess(host),
              onChanged: (on) => settings.setLocalAccess(host, on),
            ),
      ],
    );
  }

  /// What [host] is, as saved: its address (where it is called otherwise),
  /// how it signs in, the jump it goes through and its core.
  static List<String> _details(
    AppLocalizations l10n,
    Workspace workspace,
    String host,
  ) {
    final server = workspace.sshServers[host];
    // Its address, unless it is called by it already.
    final label = workspace.hostLabel(host);
    if (server == null) {
      return [if (label != host) host, l10n.sshSettingsTyped];
    }
    return [
      if (label != server.address) server.address,
      switch (server.auth) {
        SshAuth.password => l10n.sshServerAuthPassword,
        SshAuth.key => l10n.sshServerAuthKey,
        SshAuth.auto => l10n.sshServerAuthAuto,
      },
      if (server.jump case final jump?)
        l10n.sshSettingsVia(workspace.hostLabel(jump)),
    ];
  }
}

String _coreLabel(AppLocalizations l10n, SshCore core) => switch (core) {
  SshCore.auto => l10n.sshServerCoreAuto,
  SshCore.builtin => l10n.generalSettingsClaudeCoreBuiltin,
  SshCore.cli => l10n.generalSettingsClaudeCoreCli,
};

/// A host: its name, what it is and how its connection is; edited
/// ([onEdit], none for ~/.ssh/config's), its core picked ([core], for
/// ~/.ssh/config's), connected to or disconnected from, and removed
/// ([onRemove]).
class _HostRow extends StatelessWidget {
  const _HostRow({
    required this.host,
    required this.label,
    required this.details,
    required this.onDisconnect,
    required this.refreshing,
    required this.onRefresh,
    required this.agyProbe,
    required this.onAgyProbe,
    required this.onCancelAgy,
    this.saved,
    this.core,
    this.onCoreChanged,
    this.onEdit,
    this.onRemove,
  });

  final String host;
  final String label;
  final List<String> details;
  final VoidCallback onDisconnect;
  final bool refreshing;
  final Future<void> Function() onRefresh;
  final _AgyProbe? agyProbe;
  final Future<void> Function(_AgyProbe) onAgyProbe;
  final VoidCallback onCancelAgy;
  final SshServer? saved;
  final SshCore? core;
  final ValueChanged<SshCore>? onCoreChanged;
  final VoidCallback? onEdit;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ssh = SshHosts.instance[host];
    return ListenableBuilder(
      listenable: ssh,
      builder: (context, _) {
        final state = ssh.state;
        final status = switch (state) {
          SshHostState.connected => l10n.sidebarHostConnected,
          SshHostState.reconnecting when ssh.down => l10n.sidebarHostDown,
          SshHostState.connecting ||
          SshHostState.reconnecting => l10n.sidebarHostConnecting,
          SshHostState.failed =>
            sshErrorText(ssh.error, l10n).$1 ?? l10n.sidebarHostDisconnected,
          SshHostState.idle => l10n.sidebarHostIdle,
        };
        final connecting =
            state == SshHostState.connecting ||
            state == SshHostState.reconnecting;
        final saved = this.saved;
        final connected = state == SshHostState.connected;
        final selected = connected ? saved?.core ?? core : core;
        Widget row(String? info, List<IdeMenuEntry> updates) => SettingsRow(
          label: label,
          description: [
            status,
            ?info,
            ...details,
            if (!connected && saved != null)
              l10n.sshSettingsCore(_coreLabel(l10n, saved.core)),
          ].join(' · '),
          below: [
            if (state == SshHostState.connected &&
                ssh.client?.hello?.agyInstall == true)
              IdeButton(
                label: agyProbe == _AgyProbe.install
                    ? l10n.sshSettingsAgyCancelInstall
                    : l10n.sshSettingsAgyInstall,
                secondary: true,
                onPressed: switch (agyProbe) {
                  null => () => unawaited(onAgyProbe(_AgyProbe.install)),
                  _AgyProbe.install => onCancelAgy,
                  _ => null,
                },
              ),
          ],
          trailing: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Wrap(
              alignment: WrapAlignment.end,
              spacing: 6,
              runSpacing: 6,
              children: [
                if (updates.isNotEmpty)
                  SettingsDropdown(
                    key: const ValueKey('cli-channel'),
                    current: l10n.sshCliUpdates,
                    semanticLabel: '$label, ${l10n.sshCliUpdates}',
                    entries: () => updates,
                  ),
                if ((selected, onCoreChanged) case (
                  final selected?,
                  final onCoreChanged?,
                ))
                  SettingsDropdown(
                    current: l10n.sshSettingsCore(_coreLabel(l10n, selected)),
                    semanticLabel:
                        '$label, ${l10n.sshSettingsCore(_coreLabel(l10n, selected))}',
                    entries: () => [
                      for (final choice in SshCore.values)
                        IdeMenuAction(
                          _coreLabel(l10n, choice),
                          checked: choice == selected,
                          onSelected: () => onCoreChanged(choice),
                        ),
                    ],
                  ),
                if (onEdit case final onEdit?)
                  IdeButton(
                    label: l10n.sshSettingsEdit,
                    secondary: true,
                    onPressed: onEdit,
                  ),
                if (state == SshHostState.connected)
                  IdeButton(
                    label: l10n.sshSettingsRefreshClaude,
                    secondary: true,
                    onPressed: refreshing ? null : () => unawaited(onRefresh()),
                  ),
                if (state == SshHostState.connected)
                  IdeButton(
                    label: l10n.sshSettingsAgyCheck,
                    secondary: true,
                    onPressed: agyProbe != null
                        ? null
                        : () => unawaited(onAgyProbe(_AgyProbe.models)),
                  ),
                if (state == SshHostState.connected)
                  IdeButton(
                    label: agyProbe == _AgyProbe.quota
                        ? l10n.sshSettingsAgyQuotaLoading
                        : l10n.sshSettingsAgyQuota,
                    secondary: true,
                    onPressed: agyProbe != null
                        ? null
                        : () => unawaited(onAgyProbe(_AgyProbe.quota)),
                  ),
                if (state == SshHostState.connected)
                  IdeButton(
                    label: agyProbe == _AgyProbe.signIn
                        ? l10n.sshSettingsAgyCancelSignIn
                        : l10n.sshSettingsAgySignIn,
                    secondary: true,
                    onPressed: switch (agyProbe) {
                      null => () => unawaited(onAgyProbe(_AgyProbe.signIn)),
                      _AgyProbe.signIn => onCancelAgy,
                      _ => null,
                    },
                  ),
                if (state == SshHostState.connected)
                  IdeButton(
                    label: l10n.sshSettingsDisconnect,
                    secondary: true,
                    onPressed: onDisconnect,
                  )
                else
                  IdeButton(
                    label: l10n.sshSettingsConnect,
                    secondary: true,
                    onPressed: connecting
                        ? null
                        : () => ssh.reconnect().ignore(),
                  ),
                if (onRemove case final onRemove?)
                  IdeButton(
                    label: l10n.sidebarRemove,
                    secondary: true,
                    onPressed: onRemove,
                  ),
              ],
            ),
          ),
        );
        final client = ssh.client;
        if (connected && selected == SshCore.cli && client != null) {
          return _CliUpdates(key: ObjectKey(client), client: client, row: row);
        }
        return row(null, const []);
      },
    );
  }
}

/// Bound to one live connection. A disconnect closes the menu and discards
/// responses from the previous client.
class _CliUpdates extends StatefulWidget {
  const _CliUpdates({super.key, required this.client, required this.row});
  final RemoteClient client;
  final Widget Function(String?, List<IdeMenuEntry>) row;
  @override
  State<_CliUpdates> createState() => _CliUpdatesState();
}

class _CliUpdatesState extends State<_CliUpdates> {
  ({bool latest, String version})? _status;
  bool _busy = false;
  bool _checked = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load({bool check = false, bool? latest}) async {
    if (!mounted || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _checked = false;
    });
    try {
      _status = await widget.client.claudeUpdate(check: check, latest: latest);
      _checked = check;
    } on Object catch (e) {
      _error = e.toString();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final status = _status;
    if (!_busy && status == null && _error == null) {
      return widget.row(null, const []);
    }
    final info = [
      if (status != null) status.version,
      if (_busy)
        t.updateChecking
      else if (_error != null)
        t.updateCheckFailed(_error!)
      else if (_checked)
        t.sshCliCurrent,
    ].join(' · ');
    return widget.row(info, [
      if (status != null) ...[
        IdeMenuAction(t.sshCliAutoChannel, enabled: false, leadingWidth: 6),
        for (final latest in [false, true])
          IdeMenuAction(
            latest ? t.sshCliAlwaysLatest : t.sshCliOnlyStable,
            enabled: !_busy,
            checked: latest == status.latest,
            onSelected: () => unawaited(_load(check: true, latest: latest)),
          ),
        const IdeMenuSeparator(),
      ],
      if (status != null || _error != null)
        IdeMenuAction(
          t.updateCheckNow,
          leadingWidth: 6,
          enabled: !_busy,
          onSelected: () => unawaited(_load(check: true)),
        ),
    ]);
  }
}
