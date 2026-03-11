#define AppName "Fenn"
#define AppPublisher "DJBird"
; Synced from pubspec.yaml via tool/build_windows_installer.ps1
#define AppVersion "0.1.0"
#define AppExeName "Fenn.exe"
#define MyAppId "E54E4F02-4DB7-4D06-9C60-9F5D7C3B8F2F"

[Setup]
AppId={#MyAppId}
AppName={#AppName}
AppVersion={#AppVersion}
AppPublisher={#AppPublisher}
DefaultDirName={autopf}\{#AppName}
DefaultGroupName={#AppName}
OutputDir=..\..\build\installer
OutputBaseFilename={#AppName}-Setup-{#AppVersion}
SetupIconFile=fenn.ico
UninstallDisplayIcon={app}\{#AppExeName}
Compression=lzma
SolidCompression=yes
ArchitecturesAllowed=x64
ArchitecturesInstallIn64BitMode=x64

[Tasks]
Name: "desktopicon"; Description: "Create a &desktop icon"; GroupDescription: "Additional icons:"; Flags: unchecked
Name: "fileassoc"; Description: "Associate supported text files"; GroupDescription: "Additional tasks:"; Flags: checkedonce

[Files]
Source: "..\\..\\build\\windows\\x64\\runner\\Release\\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\\{#AppName}"; Filename: "{app}\\{#AppExeName}"
Name: "{userdesktop}\\{#AppName}"; Filename: "{app}\\{#AppExeName}"; Tasks: desktopicon

[Registry]
Root: HKA; Subkey: "Software\\Classes\\Fenn.Files"; ValueType: string; ValueData: "Fenn Files Document"; Flags: uninsdeletekey; Tasks: fileassoc
Root: HKA; Subkey: "Software\\Classes\\Fenn.Files\\DefaultIcon"; ValueType: string; ValueData: "{app}\\{#AppExeName},0"; Tasks: fileassoc
Root: HKA; Subkey: "Software\\Classes\\Fenn.Files\\shell\\open\\command"; ValueType: string; ValueData: "\"{app}\\{#AppExeName}\" \"%1\""; Tasks: fileassoc
Root: HKA; Subkey: "Software\\Classes\\.txt"; ValueType: string; ValueData: "Fenn.Files"; Flags: uninsdeletevalue; Tasks: fileassoc
Root: HKA; Subkey: "Software\\Classes\\.md"; ValueType: string; ValueData: "Fenn.Files"; Flags: uninsdeletevalue; Tasks: fileassoc
Root: HKA; Subkey: "Software\\Classes\\.markdown"; ValueType: string; ValueData: "Fenn.Files"; Flags: uninsdeletevalue; Tasks: fileassoc
Root: HKA; Subkey: "Software\\Classes\\.json"; ValueType: string; ValueData: "Fenn.Files"; Flags: uninsdeletevalue; Tasks: fileassoc
Root: HKA; Subkey: "Software\\Classes\\.csv"; ValueType: string; ValueData: "Fenn.Files"; Flags: uninsdeletevalue; Tasks: fileassoc
Root: HKA; Subkey: "Software\\Classes\\.tsv"; ValueType: string; ValueData: "Fenn.Files"; Flags: uninsdeletevalue; Tasks: fileassoc
Root: HKA; Subkey: "Software\\Classes\\.yaml"; ValueType: string; ValueData: "Fenn.Files"; Flags: uninsdeletevalue; Tasks: fileassoc
Root: HKA; Subkey: "Software\\Classes\\.yml"; ValueType: string; ValueData: "Fenn.Files"; Flags: uninsdeletevalue; Tasks: fileassoc
Root: HKA; Subkey: "Software\\Classes\\.log"; ValueType: string; ValueData: "Fenn.Files"; Flags: uninsdeletevalue; Tasks: fileassoc

[Run]
Filename: "{app}\\{#AppExeName}"; Description: "Launch {#AppName}"; Flags: nowait postinstall skipifsilent
