; Paperless Desk · Windows-Setup (Inno Setup 6)
; Gebaut von .github/workflows/bauen.yml:
;   iscc /DAppVersion=1.0.0 windows\installer\setup.iss
; Installation pro Benutzer (keine Administratorrechte), Kontextmenü
; „Zu Paperless hochladen“ für alle Dateien.

#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif
#define AppExe "PaperlessDesk.exe"
#define AppUserModelID "Walfrosch92.PaperlessDesk"
#define BuildDir "..\..\build\windows\x64\runner\Release"

[Setup]
AppId={{23052ADF-837A-487C-BFBD-806B1279A8A9}
AppName=Paperless Desk
AppVersion={#AppVersion}
AppVerName=Paperless Desk {#AppVersion}
AppPublisher=Walfrosch92
AppPublisherURL=https://github.com/Walfrosch92/Paperless-Desk
AppUpdatesURL=https://github.com/Walfrosch92/Paperless-Desk/releases
VersionInfoVersion={#AppVersion}
DefaultDirName={autopf}\Paperless Desk
DefaultGroupName=Paperless Desk
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
OutputDir=output
OutputBaseFilename=PaperlessDesk-Setup
SetupIconFile=..\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#AppExe}
UninstallDisplayName=Paperless Desk
Compression=lzma2
SolidCompression=yes
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
WizardStyle=modern
CloseApplications=force
RestartApplications=no
ShowLanguageDialog=auto
UsePreviousLanguage=yes
ChangesAssociations=yes

[Languages]
Name: "german";  MessagesFile: "compiler:Languages\German.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"

[CustomMessages]
german.MenuText=Zu Paperless hochladen
english.MenuText=Upload to Paperless

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "{#BuildDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\Paperless Desk"; Filename: "{app}\{#AppExe}"; AppUserModelID: "{#AppUserModelID}"
Name: "{autodesktop}\Paperless Desk";  Filename: "{app}\{#AppExe}"; AppUserModelID: "{#AppUserModelID}"; Tasks: desktopicon

[Registry]
; Rechtsklick auf Dateien → „Zu Paperless hochladen“. Der Explorer startet
; für jede Datei einen Prozess; die App reicht weitere Dateien an das
; bereits offene Fenster weiter (windows/runner/main.cpp).
Root: HKCU; Subkey: "Software\Classes\*\shell\PaperlessDesk"; ValueType: string; ValueName: ""; \
  ValueData: "{cm:MenuText}"; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\Classes\*\shell\PaperlessDesk"; ValueType: string; ValueName: "Icon"; \
  ValueData: """{app}\{#AppExe}"",0"
Root: HKCU; Subkey: "Software\Classes\*\shell\PaperlessDesk"; ValueType: string; ValueName: "MultiSelectModel"; \
  ValueData: "Player"
Root: HKCU; Subkey: "Software\Classes\*\shell\PaperlessDesk\command"; ValueType: string; ValueName: ""; \
  ValueData: """{app}\{#AppExe}"" ""%1"""

[Run]
Filename: "{app}\{#AppExe}"; Description: "{cm:LaunchProgram,Paperless Desk}"; Flags: nowait postinstall skipifsilent
; Update aus der App: stilles Setup mit /restart=1 startet die App neu.
Filename: "{app}\{#AppExe}"; Flags: nowait; Check: RestartRequested

[UninstallDelete]
; Einstellungen (shared_preferences) und Token (flutter_secure_storage)
Type: filesandordirs; Name: "{userappdata}\Walfrosch92\Paperless Desk"
Type: filesandordirs; Name: "{userappdata}\com.walfrosch92\paperless_desk"

[Code]
function RestartRequested: Boolean;
begin
  Result := ExpandConstant('{param:restart|0}') = '1';
end;
