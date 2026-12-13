; DiffCraft installer for Windows (Inno Setup 6).
;
; Built by packaging\windows\build.ps1, which passes:
;   /DAppVersion=0.1.0   the version from Cargo.toml
;   /DSourceDir=...      the folder holding diffcraft.exe and diffcraft-cli.exe
;   /DAppArch=x64        x64 or arm64
;
; The installer runs without admin rights and installs for the current user. The first page lets
; the user install for all users instead, which asks for elevation. It adds a Start menu entry and
; a desktop shortcut (on by default), and can add diffcraft-cli to PATH. The uninstaller is listed
; in "Installed apps", removes all of that and offers to delete the user's settings.

#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif
#ifndef SourceDir
  #define SourceDir "..\..\target\release"
#endif
#ifndef AppArch
  #define AppArch "x64"
#endif

#define AppName "DiffCraft"
#define AppExe "diffcraft.exe"
#define AppUrl "https://github.com/theoddprince/diffcraft"

[Setup]
; Never change AppId: upgrades and the uninstaller find the existing install through it.
AppId={{8D2A3228-A0DA-473D-91BD-37F0D67CEF34}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion}
AppPublisher=The DiffCraft contributors
AppPublisherURL={#AppUrl}
AppSupportURL={#AppUrl}/issues
AppUpdatesURL={#AppUrl}/releases
VersionInfoVersion={#AppVersion}
VersionInfoProductName={#AppName}
VersionInfoDescription={#AppName} installer
DefaultDirName={autopf}\{#AppName}
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
#if AppArch == "arm64"
ArchitecturesAllowed=arm64
ArchitecturesInstallIn64BitMode=arm64
#else
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
#endif
MinVersion=10.0
SetupIconFile=..\..\assets\brand\diffcraft.ico
UninstallDisplayIcon={app}\{#AppExe}
UninstallDisplayName={#AppName}
WizardStyle=modern
Compression=lzma2/max
SolidCompression=yes
ChangesEnvironment=yes
CloseApplications=yes
OutputDir=..\..\dist
OutputBaseFilename=DiffCraft-{#AppVersion}-windows-{#AppArch}-setup

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"
Name: "addtopath"; Description: "Add diffcraft-cli to PATH (for terminals and git difftool)"; GroupDescription: "Command line:"; Flags: unchecked

[Files]
Source: "{#SourceDir}\diffcraft.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#SourceDir}\diffcraft-cli.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\..\README.md"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\..\LICENSE-MIT"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\..\LICENSE-APACHE"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\{#AppExe}"; Comment: "Compare and merge files, folders, binaries and pictures"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExe}"; Comment: "Compare and merge files, folders, binaries and pictures"; Tasks: desktopicon

[Run]
Filename: "{app}\{#AppExe}"; Description: "{cm:LaunchProgram,{#AppName}}"; Flags: nowait postinstall skipifsilent

[Code]
const
  UserEnvKey = 'Environment';
  SystemEnvKey = 'SYSTEM\CurrentControlSet\Control\Session Manager\Environment';

function EnvRoot: Integer;
begin
  if IsAdminInstallMode then
    Result := HKEY_LOCAL_MACHINE
  else
    Result := HKEY_CURRENT_USER;
end;

function EnvKey: String;
begin
  if IsAdminInstallMode then
    Result := SystemEnvKey
  else
    Result := UserEnvKey;
end;

{ Position of Dir as a whole entry in the ';'-separated Paths (1-based), or 0. }
function PathEntryPos(Dir, Paths: String): Integer;
begin
  Result := Pos(';' + Uppercase(Dir) + ';', ';' + Uppercase(Paths) + ';');
end;

procedure AddToPath(Dir: String);
var
  Paths: String;
begin
  if not RegQueryStringValue(EnvRoot, EnvKey, 'Path', Paths) then
    Paths := '';
  if PathEntryPos(Dir, Paths) > 0 then
    Exit;
  if (Paths <> '') and (Paths[Length(Paths)] <> ';') then
    Paths := Paths + ';';
  RegWriteExpandStringValue(EnvRoot, EnvKey, 'Path', Paths + Dir);
end;

procedure RemoveFromPath(Dir: String);
var
  Paths: String;
  P: Integer;
begin
  if not RegQueryStringValue(EnvRoot, EnvKey, 'Path', Paths) then
    Exit;
  P := PathEntryPos(Dir, Paths);
  if P = 0 then
    Exit;
  { The entry is Paths[P .. P+Length(Dir)-1]; drop it with one neighbouring separator. }
  if P > 1 then
    Delete(Paths, P - 1, Length(Dir) + 1)
  else
    Delete(Paths, P, Length(Dir) + 1);
  RegWriteExpandStringValue(EnvRoot, EnvKey, 'Path', Paths);
end;

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if (CurStep = ssPostInstall) and WizardIsTaskSelected('addtopath') then
    AddToPath(ExpandConstant('{app}'));
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  if CurUninstallStep = usUninstall then
    RemoveFromPath(ExpandConstant('{app}'));
  if (CurUninstallStep = usPostUninstall) and not UninstallSilent then
  begin
    if MsgBox('Also delete your DiffCraft settings and saved sessions?', mbConfirmation, MB_YESNO or MB_DEFBUTTON2) = IDYES then
    begin
      DelTree(ExpandConstant('{userappdata}\theoddprince\DiffCraft'), True, True, True);
      RemoveDir(ExpandConstant('{userappdata}\theoddprince'));
      { Window size and position saved by eframe. }
      DelTree(ExpandConstant('{userappdata}\DiffCraft'), True, True, True);
    end;
  end;
end;
