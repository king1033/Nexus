; The Windows installer for Nexus, compiled by tool/build_windows.dart.
;
; It is compiled with three /D defines, all required:
;   BundleDir  the Release bundle to pack (the folder holding nexus.exe)
;   AppVersion the version pubspec.yaml carries, as it writes it (1.0.0+1)
;   OutDir     where to write the installer (build/installers)
;
; Output: Nexus-<version>-setup.exe (-setup-arm64.exe for Arm)

#ifndef BundleDir
  #error BundleDir is not defined: pass /DBundleDir=<release bundle folder>
#endif
#ifndef AppVersion
  #error AppVersion is not defined: pass /DAppVersion=<version from pubspec.yaml>
#endif
#ifndef OutDir
  #error OutDir is not defined: pass /DOutDir=<folder for the installer>
#endif

; The channel build's (tool/build_windows.dart --channel): "-channel", after
; the installer's name. The same app either way, installed over the other.
#ifndef Edition
  #define Edition ""
#endif

; The processor the bundle was built for (tool/build_windows.dart passes
; it): x64, or arm64, whose installer's name says so ("-arm64", before the
; edition's). The same app either way: one installs over the other.
#ifndef Arch
  #define Arch "x64"
#endif
#if Arch == "arm64"
  #define ArchSuffix "-arm64"
#else
  #define ArchSuffix ""
#endif

#ifdef VddArchive
  ; Include the original publication bytes and license. Device provisioning is separate.
  #if Arch == "arm64"
    #define VddSha256 "dcd487161469c726bab60f174a7e7f70ee02afd437cad0d5c0e6755953de5a25"
  #elif Arch == "x64"
    #define VddSha256 "e24210692b442b39af763536330ce78b423f19342b7a7792c26de3944e418b3a"
  #else
    #error Unsupported architecture for the virtual display driver archive.
  #endif
  #if LowerCase(GetSHA256OfFile(VddArchive)) != VddSha256
    #error Virtual display driver archive does not match VirtualDrivers 25.7.23 for this architecture.
  #endif
  #define VddSuffix "-vdd"
#else
  #define VddSuffix ""
#endif

; The part of the version Windows records, without the build number pubspec
; adds after "+".
#define VersionNumber Copy(AppVersion, 1, Pos("+", AppVersion) - 1)
#if Pos("+", AppVersion) == 0
  #undef VersionNumber
  #define VersionNumber AppVersion
#endif

; Base of the identity Windows uses for the installed app. It must not change
; between versions, or an upgrade installs beside the old one instead of over
; it.
#define NexusAppId "75006c9e-79a1-404b-8581-36c0c78bc1bf"

; Explorer can keep the old taskbar icon when Setup replaces nexus.exe in
; place. Give shortcuts a new icon path only when the icon bytes change.
; Older icon files stay installed until uninstall for existing taskbar pins.
#define NexusIconSource "..\windows\runner\resources\app_icon.ico"
#define NexusShortcutIcon "nexus-icon-" + Copy(GetSHA256OfFile(SourcePath + NexusIconSource), 1, 16) + ".ico"

[Setup]
AppId={{{#NexusAppId}}
AppName=Nexus
AppVersion={#VersionNumber}
AppPublisher=Nexus
AppVerName=Nexus {#VersionNumber}
DefaultDirName={autopf}\Nexus
DefaultGroupName=Nexus
UninstallDisplayName=Nexus
UninstallDisplayIcon={app}\nexus.exe
SetupIconFile={#NexusIconSource}
OutputBaseFilename=Nexus-{#VersionNumber}-setup{#ArchSuffix}{#Edition}{#VddSuffix}
OutputDir={#OutDir}
; What Explorer shows for the installer itself. Windows wants four numbers,
; where pubspec's version has three.
VersionInfoVersion={#VersionNumber}.0
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
; The app is 64-bit only: x64 (which Windows on Arm runs too, emulated),
; or arm64.
#if Arch == "arm64"
ArchitecturesAllowed=arm64
ArchitecturesInstallIn64BitMode=arm64
#else
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
#endif
; Per user by default ({autopf} is then %LOCALAPPDATA%\Programs): neither
; the install nor the app's updates ask for elevation, which a machine may
; not grant (no admin; UAC set to elevate signed programs only, and Setup is
; not signed) or show behind other windows. For all users (Program Files,
; elevated) is the dialog's other choice; an update keeps the install mode
; there is (UsePreviousPrivileges, and lib/update/installer_io.dart passes
; it).
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
; Off: the app Setup opens ([Run], an update's /RELAUNCH too) would inherit
; it, runasoriginaluser or not where Setup was not elevated, and so would
; every terminal and agent the app starts. They then cannot go through a
; junction (pnpm's node_modules, Scoop's shims): ERROR_UNTRUSTED_MOUNT_POINT,
; until the app is opened again some other way (#1169).
RedirectionGuard=no
DisableProgramGroupPage=yes
; A running Nexus is asked to close (it quits on WM_ENDSESSION, see
; windows/runner/flutter_window.cpp), and ended if it does not: a version
; from before that, or one stuck, would otherwise hold Setup at "Closing
; applications..." for good.
CloseApplications=force
; Always a log (%TEMP%\Setup Log <date> #<n>.txt, or where /LOG= says, as
; an update the app runs does): a silent install that fails says why only
; there.
SetupLogging=yes

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[CustomMessages]
UninstallNexusRunning=Nexus is still running. Choose Quit Nexus from the notification area, then click OK to try again.

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; \
  GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked
Name: "contextmenu"; \
  Description: "Add ""Open with Nexus"" and ""Open with Fast Ide"" to Explorer's context menu"; \
  GroupDescription: "Other:"

[Files]
; List the top-level entry points explicitly so an incremental build cannot
; ship old executables or native messaging registrations left beside them.
Source: "{#BundleDir}\nexus.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#BundleDir}\nexus-ssh-pipe.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#BundleDir}\nexus-screen-preview.exe"; DestDir: "{app}"; Flags: ignoreversion
#ifdef VddArchive
Source: "{#VddArchive}"; DestDir: "{app}\virtual-display"; DestName: "driver-25.7.23-{#Arch}.zip"; Flags: ignoreversion
Source: "virtual-display-driver-license.txt"; DestDir: "{app}\virtual-display"; DestName: "LICENSE.txt"; Flags: ignoreversion
#endif
Source: "{#NexusIconSource}"; DestDir: "{app}"; DestName: "{#NexusShortcutIcon}"; Flags: ignoreversion
Source: "{#BundleDir}\dev.nexus.browser.json"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#BundleDir}\*.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#BundleDir}\data\*"; DestDir: "{app}\data"; \
  Excludes: "\flutter_assets\assets\branding\logo.svg,\flutter_assets\assets\branding\app_icon.png"; \
  Flags: ignoreversion recursesubdirs createallsubdirs
Source: "{#BundleDir}\browser_extension\*"; DestDir: "{app}\browser_extension"; \
  Excludes: "\icons\icon-16.png,\icons\icon-32.png,\icons\icon-48.png,\icons\icon-128.png"; \
  Flags: ignoreversion recursesubdirs createallsubdirs
; Use the current icon files even when packaging an existing Release bundle.
Source: "..\browser_extension\icons\icon-*.png"; DestDir: "{app}\browser_extension\icons"; Flags: ignoreversion
Source: "{#BundleDir}\remote\*"; DestDir: "{app}\remote"; \
  Flags: ignoreversion recursesubdirs createallsubdirs
Source: "{#BundleDir}\openssh\*"; DestDir: "{app}\openssh"; \
  Flags: ignoreversion recursesubdirs createallsubdirs
; The browser extension's host, which a browser may have started again since
; PrepareToInstall: see ReplaceBrowserHost.
Source: "{#BundleDir}\nexus-browser-host.exe"; DestDir: "{app}"; \
  Flags: ignoreversion; BeforeInstall: ReplaceBrowserHost

[InstallDelete]
; A host ReplaceBrowserHost moved out of the way, at an install before.
Type: files; Name: "{app}\nexus-browser-host.exe.*.old"
; These two retired Flutter assets were bundled by older installers.
Type: files; Name: "{app}\data\flutter_assets\assets\branding\logo.svg"
Type: files; Name: "{app}\data\flutter_assets\assets\branding\app_icon.png"

[UninstallDelete]
Type: files; Name: "{app}\nexus-browser-host.exe.*.old"

[Icons]
Name: "{group}\Nexus"; Filename: "{app}\nexus.exe"; \
  IconFilename: "{app}\{#NexusShortcutIcon}"; \
  Check: CanWriteShortcut('{group}\Nexus.lnk', '{app}\nexus.exe')
Name: "{group}\{cm:UninstallProgram,Nexus}"; Filename: "{uninstallexe}"; \
  Check: CanWriteShortcut('{group}\{cm:UninstallProgram,Nexus}.lnk', '{uninstallexe}')
Name: "{autodesktop}\Nexus"; Filename: "{app}\nexus.exe"; Tasks: desktopicon; \
  IconFilename: "{app}\{#NexusShortcutIcon}"; \
  Check: NeedsDesktopIcon and CanWriteShortcut('{autodesktop}\Nexus.lnk', '{app}\nexus.exe')

[Registry]
; baocode_wer.dll listed for Windows Error Reporting (windows/wer), as the
; app lists it for the user who runs it (hang_watchdog.cpp's
; RegisterFastFailModule): written here so that uninstalling removes it.
; The user's own, so a per-user install's only.
Root: HKCU; Subkey: "Software\Microsoft\Windows\Windows Error Reporting\RuntimeExceptionHelperModules"; \
  ValueType: dword; ValueName: "{app}\baocode_wer.dll"; ValueData: 0; \
  Flags: uninsdeletevalue; Check: not IsAdminInstallMode

; Explorer's context menu, on a file, a folder and a folder's background,
; each in a new window: Open with Nexus, a new agent in a narrow window of
; its own (a file in its composer; see AppWindows.openAgent), and Open with
; Fast Ide, as `code -n` opens it (the path its own working folder: it is
; absolute). HKA is the install mode's hive (HKLM per machine, HKCU per
; user). Windows 11 lists them under "Show more options". Unticked on a
; reinstall, they go. Settings → General writes the same keys under HKCU
; (lib/platform/context_menu_io.dart), for the user alone.
Root: HKA; Subkey: "Software\Classes\*\shell\Nexus"; ValueType: string; \
  ValueName: ""; ValueData: "{code:MenuLabel|Nexus}"; Tasks: contextmenu; \
  Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\*\shell\Nexus"; ValueType: string; \
  ValueName: "Icon"; ValueData: """{app}\nexus.exe"""; Tasks: contextmenu
Root: HKA; Subkey: "Software\Classes\*\shell\Nexus\command"; \
  ValueType: string; ValueName: ""; \
  ValueData: """{app}\nexus.exe"" --nexus-agent ""%1"""; Tasks: contextmenu
Root: HKA; Subkey: "Software\Classes\Directory\shell\Nexus"; \
  ValueType: string; ValueName: ""; ValueData: "{code:MenuLabel|Nexus}"; \
  Tasks: contextmenu; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\Directory\shell\Nexus"; \
  ValueType: string; ValueName: "Icon"; ValueData: """{app}\nexus.exe"""; \
  Tasks: contextmenu
Root: HKA; Subkey: "Software\Classes\Directory\shell\Nexus\command"; \
  ValueType: string; ValueName: ""; \
  ValueData: """{app}\nexus.exe"" --nexus-agent ""%V"""; Tasks: contextmenu
Root: HKA; Subkey: "Software\Classes\Directory\Background\shell\Nexus"; \
  ValueType: string; ValueName: ""; ValueData: "{code:MenuLabel|Nexus}"; \
  Tasks: contextmenu; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\Directory\Background\shell\Nexus"; \
  ValueType: string; ValueName: "Icon"; ValueData: """{app}\nexus.exe"""; \
  Tasks: contextmenu
Root: HKA; Subkey: "Software\Classes\Directory\Background\shell\Nexus\command"; \
  ValueType: string; ValueName: ""; \
  ValueData: """{app}\nexus.exe"" --nexus-agent ""%V"""; Tasks: contextmenu
Root: HKA; Subkey: "Software\Classes\*\shell\NexusFastIde"; \
  ValueType: string; ValueName: ""; ValueData: "{code:MenuLabel|Fast Ide}"; \
  Tasks: contextmenu; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\*\shell\NexusFastIde"; \
  ValueType: string; ValueName: "Icon"; ValueData: """{app}\nexus.exe"""; \
  Tasks: contextmenu
Root: HKA; Subkey: "Software\Classes\*\shell\NexusFastIde\command"; \
  ValueType: string; ValueName: ""; \
  ValueData: """{app}\nexus.exe"" --nexus-cli ""%1"" -n ""%1"""; \
  Tasks: contextmenu
Root: HKA; Subkey: "Software\Classes\Directory\shell\NexusFastIde"; \
  ValueType: string; ValueName: ""; ValueData: "{code:MenuLabel|Fast Ide}"; \
  Tasks: contextmenu; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\Directory\shell\NexusFastIde"; \
  ValueType: string; ValueName: "Icon"; ValueData: """{app}\nexus.exe"""; \
  Tasks: contextmenu
Root: HKA; Subkey: "Software\Classes\Directory\shell\NexusFastIde\command"; \
  ValueType: string; ValueName: ""; \
  ValueData: """{app}\nexus.exe"" --nexus-cli ""%V"" -n ""%V"""; \
  Tasks: contextmenu
Root: HKA; Subkey: "Software\Classes\Directory\Background\shell\NexusFastIde"; \
  ValueType: string; ValueName: ""; ValueData: "{code:MenuLabel|Fast Ide}"; \
  Tasks: contextmenu; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\Directory\Background\shell\NexusFastIde"; \
  ValueType: string; ValueName: "Icon"; ValueData: """{app}\nexus.exe"""; \
  Tasks: contextmenu
Root: HKA; Subkey: "Software\Classes\Directory\Background\shell\NexusFastIde\command"; \
  ValueType: string; ValueName: ""; \
  ValueData: """{app}\nexus.exe"" --nexus-cli ""%V"" -n ""%V"""; \
  Tasks: contextmenu
; The nexus: URL scheme, always: a provider import (see docs/upstream-import.md)
; or a file to open in the IDE at a line, as
; VS Code's vscode://file/… (nexus://file/C:/…:12:5, see FileLink in
; lib/window/code_args.dart). The link comes after --nexus-link, which the
; runner hands Flutter as a request (windows/runner/open_requests.cpp).
Root: HKA; Subkey: "Software\Classes\nexus"; ValueType: string; \
  ValueName: ""; ValueData: "URL:Nexus"; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\nexus"; ValueType: string; \
  ValueName: "URL Protocol"; ValueData: ""
Root: HKA; Subkey: "Software\Classes\nexus\DefaultIcon"; ValueType: string; \
  ValueName: ""; ValueData: """{app}\nexus.exe"",0"
Root: HKA; Subkey: "Software\Classes\nexus\shell\open\command"; \
  ValueType: string; ValueName: ""; \
  ValueData: """{app}\nexus.exe"" --nexus-link ""%1"""
; The browsers' native messaging host for Nexus's extension, always
; (windows/BrowserBridge): a browser finds dev.nexus.browser.json, beside
; nexus.exe, by its key, and the manifest names the host beside it.
; Chrome's key is also the one Brave, Vivaldi and other Chromium browsers
; read; Edge and Chromium read their own. The keys above go at uninstall
; too when nothing else is left in them (the browser is not installed).
Root: HKA; Subkey: "Software\Google"; ValueType: none; \
  Flags: uninsdeletekeyifempty
Root: HKA; Subkey: "Software\Google\Chrome"; ValueType: none; \
  Flags: uninsdeletekeyifempty
Root: HKA; Subkey: "Software\Google\Chrome\NativeMessagingHosts"; \
  ValueType: none; Flags: uninsdeletekeyifempty
Root: HKA; Subkey: "Software\Google\Chrome\NativeMessagingHosts\dev.nexus.browser"; \
  ValueType: string; ValueName: ""; \
  ValueData: "{app}\dev.nexus.browser.json"; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Microsoft\Edge"; ValueType: none; \
  Flags: uninsdeletekeyifempty
Root: HKA; Subkey: "Software\Microsoft\Edge\NativeMessagingHosts"; \
  ValueType: none; Flags: uninsdeletekeyifempty
Root: HKA; Subkey: "Software\Microsoft\Edge\NativeMessagingHosts\dev.nexus.browser"; \
  ValueType: string; ValueName: ""; \
  ValueData: "{app}\dev.nexus.browser.json"; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Chromium"; ValueType: none; \
  Flags: uninsdeletekeyifempty
Root: HKA; Subkey: "Software\Chromium\NativeMessagingHosts"; \
  ValueType: none; Flags: uninsdeletekeyifempty
Root: HKA; Subkey: "Software\Chromium\NativeMessagingHosts\dev.nexus.browser"; \
  ValueType: string; ValueName: ""; \
  ValueData: "{app}\dev.nexus.browser.json"; Flags: uninsdeletekey
; Unticked: what an earlier install added goes.
Root: HKA; Subkey: "Software\Classes\*\shell\Nexus"; ValueType: none; \
  Tasks: not contextmenu; Flags: deletekey
Root: HKA; Subkey: "Software\Classes\Directory\shell\Nexus"; ValueType: none; \
  Tasks: not contextmenu; Flags: deletekey
Root: HKA; Subkey: "Software\Classes\Directory\Background\shell\Nexus"; \
  ValueType: none; Tasks: not contextmenu; Flags: deletekey
Root: HKA; Subkey: "Software\Classes\*\shell\NexusFastIde"; ValueType: none; \
  Tasks: not contextmenu; Flags: deletekey
Root: HKA; Subkey: "Software\Classes\Directory\shell\NexusFastIde"; \
  ValueType: none; Tasks: not contextmenu; Flags: deletekey
Root: HKA; Subkey: "Software\Classes\Directory\Background\shell\NexusFastIde"; \
  ValueType: none; Tasks: not contextmenu; Flags: deletekey

[Run]
Filename: "{app}\nexus.exe"; Description: "{cm:LaunchProgram,Nexus}"; \
  Flags: nowait postinstall skipifsilent
; An update the app ran (lib/update/installer_io.dart) is silent, which
; skips the entry above: /RELAUNCH opens the app again once it is in place,
; as the user who ran it rather than the administrator Setup elevated to.
Filename: "{app}\nexus.exe"; Flags: nowait runasoriginaluser; \
  Check: RelaunchRequested

[Code]
const
  SYNCHRONIZE = $00100000;
  WaitPidTimeout = 120000;
  NexusUninstallKey = 'Software\Microsoft\Windows\CurrentVersion\Uninstall\{{#NexusAppId}}_is1';
  UserEnvironmentKey = 'Environment';
  RegistryString = 1;
  RegistryExpandString = 2;
  RegistryRawStrings = $10000006; // RRF_NOEXPAND | RRF_RT_REG_SZ | RRF_RT_REG_EXPAND_SZ
  FileNotFound = 2;
  FileAttributeDirectory = $10;
  FileAttributeReparsePoint = $400;
  InvalidFileAttributes = $FFFFFFFF;
  WM_SETTINGCHANGE = $001A;
  SMTO_ABORTIFHUNG = 2;

function OpenProcess(dwDesiredAccess: DWORD; bInheritHandle: BOOL;
  dwProcessId: DWORD): THandle;
  external 'OpenProcess@kernel32.dll stdcall';
function WaitForSingleObject(hHandle: THandle; dwMilliseconds: DWORD): DWORD;
  external 'WaitForSingleObject@kernel32.dll stdcall';
function CloseHandle(hObject: THandle): BOOL;
  external 'CloseHandle@kernel32.dll stdcall';
function GetFileAttributes(Name: String): DWORD;
  external 'GetFileAttributesW@kernel32.dll stdcall';
function ExpandEnvironmentStrings(Source, Dest: String; Size: DWORD): DWORD;
  external 'ExpandEnvironmentStringsW@kernel32.dll stdcall';
function RegGetValueType(Key: THandle; SubKey, Value: String; Flags: DWORD;
  var ValueType: DWORD; Data, Size: THandle): Integer;
  external 'RegGetValueW@advapi32.dll stdcall';
function SendEnvironmentChange(Wnd: HWND; Msg: Cardinal; WParam: THandle;
  Setting: String; Flags, Timeout: Cardinal; var MessageResult: THandle): THandle;
  external 'SendMessageTimeoutW@user32.dll stdcall';

// An update the app runs (lib/update/installer_io.dart) starts Setup as the
// app quits, with /WAITPID=<the app's process>, so the elevation it asks
// for comes up in front of the app: it waits here (two minutes at most) for
// the app to be gone before installing over it. One that does not go is
// closed by CloseApplications=force.
function InitializeSetup: Boolean;
var
  Pid: Integer;
  App: THandle;
begin
  Result := True;
  Pid := StrToIntDef(ExpandConstant('{param:WAITPID|0}'), 0);
  if Pid <= 0 then
    Exit;
  App := OpenProcess(SYNCHRONIZE, False, Pid);
  if App = 0 then
  begin
    Log(Format('Process %d is gone already', [Pid]));
    Exit;
  end;
  Log(Format('Waiting for process %d to quit', [Pid]));
  if WaitForSingleObject(App, WaitPidTimeout) <> 0 then
    Log(Format('Process %d is still running', [Pid]));
  CloseHandle(App);
end;

// Whether to create {autodesktop}\Nexus.lnk. Inno Setup deletes and recreates
// an [Icons] entry even when the shortcut already points to the same app, which
// makes Windows and desktop organizers (such as Tencent DeskGo or Fences) drop
// its position or group. Skip it on silent in-app updates (/RELAUNCH), and on
// in-place reinstalls when the shortcut already exists for the same folder.
function NeedsDesktopIcon: Boolean;
var
  RootKey: Integer;
  PrevDir: String;
begin
  if RelaunchRequested then
  begin
    Result := False;
    Exit;
  end;
  if not FileExists(ExpandConstant('{autodesktop}\Nexus.lnk')) then
  begin
    Result := True;
    Exit;
  end;
  if IsAdminInstallMode then
    RootKey := HKEY_LOCAL_MACHINE
  else
    RootKey := HKEY_CURRENT_USER;
  if not RegQueryStringValue(RootKey, NexusUninstallKey,
    'Inno Setup: App Path', PrevDir) then
  begin
    Result := True;
    Exit;
  end;
  Result := CompareText(RemoveBackslashUnlessRoot(PrevDir),
    RemoveBackslashUnlessRoot(ExpandConstant('{app}'))) <> 0;
end;

// Leave unrelated shortcuts with the same name alone.
function CanWriteShortcut(LinkName, TargetName: String): Boolean;
var
  Shell, Shortcut: Variant;
  LinkPath, Target: String;
begin
  LinkPath := ExpandConstant(LinkName);
  Result := not FileExists(LinkPath);
  if Result then
    Exit;
  try
    Shell := CreateOleObject('WScript.Shell');
    Shortcut := Shell.CreateShortcut(LinkPath);
    Target := Shortcut.TargetPath;
    Result := (CompareText(Target, ExpandConstant(TargetName)) = 0)
      and (String(Shortcut.Arguments) = '');
  except
    Log(Format('Could not inspect shortcut %s', [LinkPath]));
  end;
end;

// The browser extension's host (nexus-browser-host.exe), which Chrome or
// Edge keeps running while the extension is connected: it has no window,
// so CloseApplications does not close it, and replacing or removing it
// fails ("DeleteFile failed; code 5"). Ended first; the extension connects
// again on its own (each minute), to the host installed.
procedure EndBrowserHost;
var
  Code: Integer;
begin
  if Exec(ExpandConstant('{sys}\taskkill.exe'),
    '/F /IM nexus-browser-host.exe', '', SW_HIDE,
    ewWaitUntilTerminated, Code) then
    Log(Format('taskkill nexus-browser-host.exe: %d', [Code]));
end;

// Right before the host is replaced, ended again: the extension connects
// each minute, and the install takes long enough for it to have started the
// host anew since PrepareToInstall, whose file then could not be replaced.
// Started again in between, or not quite gone yet, it is moved out of the
// way, as Windows lets a running program's file be; [InstallDelete] removes
// it at the next install.
procedure ReplaceBrowserHost;
var
  Host: String;
  Old: String;
begin
  EndBrowserHost;
  Host := ExpandConstant('{app}\nexus-browser-host.exe');
  if (not FileExists(Host)) or DeleteFile(Host) then
    Exit;
  Old := Host + '.' + GetDateTimeString('yyyymmddhhnnsszzz', #0, #0) + '.old';
  if RenameFile(Host, Old) then
    Log(Format('%s is in use: moved to %s', [Host, Old]))
  else
    Log(Format('%s is in use, and could not be moved', [Host]));
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  EndBrowserHost;
  Result := '';
end;

function PlainPath(Name: String; Directory: Boolean): Boolean;
var
  Attributes: DWORD;
begin
  Attributes := GetFileAttributes(Name);
  Result := (Attributes <> InvalidFileAttributes) and
    ((Attributes and FileAttributeReparsePoint) = 0) and
    (((Attributes and FileAttributeDirectory) <> 0) = Directory);
end;

// Match without changing the spelling or expansion of any retained entry.
function SameCommandDirectory(Entry, Bin: String; Expand: Boolean): Boolean;
var
  Expanded: String;
  Size: DWORD;
begin
  Result := False;
  Entry := RemoveQuotes(Trim(Entry));
  if Expand and (Pos('%', Entry) <> 0) then
  begin
    Size := ExpandEnvironmentStrings(Entry, '', 0);
    if (Size = 0) or (Size > 32767) then
      Exit;
    SetLength(Expanded, Size);
    if ExpandEnvironmentStrings(Entry, Expanded, Size) <> Size then
      Exit;
    Entry := Copy(Expanded, 1, Size - 1);
  end;
  StringChangeEx(Entry, '/', '\', True);
  Result := CompareText(RemoveBackslashUnlessRoot(Entry), Bin) = 0;
end;

function RemoveCommandPath(Bin: String): Boolean;
var
  Original, Current, Kept, Entry: String;
  ValueType, CurrentType: DWORD;
  Status, I, Start: Integer;
  Quoted, Removed, HasEntry: Boolean;
  MessageResult: THandle;
begin
  Result := False;
  Status := RegGetValueType(HKCU, UserEnvironmentKey, 'Path', RegistryRawStrings,
    ValueType, 0, 0);
  if Status = FileNotFound then
  begin
    Result := True;
    Exit;
  end;
  if (Status <> 0) or
    ((ValueType <> RegistryString) and (ValueType <> RegistryExpandString)) or
    not RegQueryStringValue(HKCU, UserEnvironmentKey, 'Path', Original) then
    Exit;
  Start := 1;
  Kept := '';
  Quoted := False;
  Removed := False;
  HasEntry := False;
  // Keep delimiters inside quotes and preserve untouched entries verbatim.
  for I := 1 to Length(Original) + 1 do
  begin
    if I <= Length(Original) then
    begin
      if Original[I] = '"' then
        Quoted := not Quoted;
      if Quoted or (Original[I] <> ';') then
        Continue;
    end
    else if Quoted then
      Exit;
    Entry := Copy(Original, Start, I - Start);
    Start := I + 1;
    if SameCommandDirectory(Entry, Bin, ValueType = RegistryExpandString) then
      Removed := True
    else
    begin
      if HasEntry then
        Kept := Kept + ';';
      Kept := Kept + Entry;
      HasEntry := True;
    end;
  end;
  if not Removed then
  begin
    Result := True;
    Exit;
  end;
  // Leave edits made while uninstall was examining the value alone.
  if (RegGetValueType(HKCU, UserEnvironmentKey, 'Path', RegistryRawStrings,
    CurrentType, 0, 0) <> 0) or (CurrentType <> ValueType) or
    not RegQueryStringValue(HKCU, UserEnvironmentKey, 'Path', Current) or
    (Current <> Original) then
    Exit;
  // RegWriteStringValue preserves an existing REG_EXPAND_SZ value's type.
  Result := RegWriteStringValue(HKCU, UserEnvironmentKey, 'Path', Kept);
  if Result then
  begin
    Log('Nexus CLI: removed matching user PATH entries');
    SendEnvironmentChange(HWND_BROADCAST, WM_SETTINGCHANGE, 0, 'Environment',
      SMTO_ABORTIFHUNG, 1000, MessageResult);
  end;
end;

procedure RemoveCurrentUserCommand;
var
  Local, Bin, Script, Registered, LaunchLine: String;
  Lines: TArrayOfString;
  Size, I, LaunchLines: Integer;
begin
  if IsAdminInstallMode or not RegQueryStringValue(HKCU, NexusUninstallKey,
    'UninstallString', Registered) or
    (CompareText(RemoveQuotes(Registered), ExpandConstant('{uninstallexe}')) <> 0) then
  begin
    Log('Nexus CLI: skipped uninstall not registered to this user');
    Exit;
  end;
  Local := ExpandConstant('{localappdata}');
  Bin := Local + '\Nexus\bin';
  Script := Bin + '\nexus.cmd';
  if not PlainPath(Local, True) or not PlainPath(Local + '\Nexus', True) or
    not PlainPath(Bin, True) or not PlainPath(Script, False) or
    not FileSize(Script, Size) or (Size > 4096) or
    not LoadStringsFromFile(Script, Lines) or (GetArrayLength(Lines) < 4) then
  begin
    Log('Nexus CLI: skipped missing or unrecognized launcher');
    Exit;
  end;
  // This is the launch line produced by WindowsShellCommand.script.
  LaunchLine := ExpandConstant('{app}\nexus.exe');
  StringChangeEx(LaunchLine, '%', '%%', True);
  LaunchLine := 'start "" "' + LaunchLine + '" --nexus-cli "%CD%\." %*';
  LaunchLines := 0;
  for I := 0 to GetArrayLength(Lines) - 1 do
    if CompareText(Lines[I], LaunchLine) = 0 then
      LaunchLines := LaunchLines + 1;
  if (Lines[0] <> '@echo off') or (Lines[1] <> 'REM Nexus shell command') or
    (LaunchLines <> 1) then
  begin
    Log('Nexus CLI: skipped launcher not owned by this installation');
    Exit;
  end;
  if not RemoveCommandPath(Bin) then
    Log('Nexus CLI: could not safely update user PATH; kept launcher')
  else if DeleteFile(Script) then
    Log('Nexus CLI: removed launcher')
  else
    Log('Nexus CLI: could not remove launcher');
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  // Use the runner's per-session mutex after confirmation and before removing
  // any files or registry entries. Setup has its own Restart Manager path.
  if CurUninstallStep = usAppMutexCheck then
  begin
    while CheckForMutexes('Local\Nexus.SingleInstance') do
    begin
      Log('Nexus is running; quit it before uninstalling.');
      if UninstallSilent then
        Abort;
      if MsgBox(ExpandConstant('{cm:UninstallNexusRunning}'), mbError,
        MB_OKCANCEL or MB_DEFBUTTON2) <> IDOK then
        Abort;
    end;
  end;
  if CurUninstallStep = usUninstall then
  begin
    RemoveCurrentUserCommand;
    EndBrowserHost;
  end;
end;

// Whether the command line asks for the app to be opened after a silent
// install (/RELAUNCH, an update's; see [Run]). Not silent, the finish
// page's checkbox opens it.
function RelaunchRequested: Boolean;
var
  I: Integer;
begin
  Result := False;
  if not WizardSilent then
    Exit;
  for I := 1 to ParamCount do
    if CompareText(ParamStr(I), '/RELAUNCH') = 0 then
    begin
      Result := True;
      Exit;
    end;
end;

// The context menu's labels (see [Registry]): "Open with Nexus", in
// Chinese where Windows is. Written as code points, so the script's encoding
// does not matter.
function MenuLabel(Param: String): String;
begin
  if (GetUILanguage and $3FF) = $04 then
    Result := #$7528 + ' ' + Param + ' ' + #$6253#$5F00
  else
    Result := 'Open with ' + Param;
end;
