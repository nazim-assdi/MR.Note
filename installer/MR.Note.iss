#define MyAppName "MR. Note"
#define MyAppVersion "1.0.0"
#define MyAppPublisher "N Tech"
#define MyAppExeName "mr_note.exe"

[Setup]
AppId={{D5D6A641-1BFA-4B1A-8ECF-6DA63A3ACB3E}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher={#MyAppPublisher}
DefaultDirName={localappdata}\Programs\MR. Note
DefaultGroupName={#MyAppName}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64
ArchitecturesInstallIn64BitMode=x64
OutputDir=..\dist
OutputBaseFilename=MR.Note-Setup-x64
SetupIconFile=..\assets\mr_note.ico
UninstallDisplayIcon={app}\{#MyAppExeName}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
CloseApplications=yes
RestartApplications=no
Uninstallable=yes

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Files]
Source: "..\dist\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; IconFilename: "{app}\{#MyAppExeName}"

[Registry]
Root: HKCU; Subkey: "Software\\Classes\\mrnote"; ValueType: string; ValueName: ""; ValueData: "URL:MR. Note"; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\\Classes\\mrnote"; ValueType: string; ValueName: "URL Protocol"; ValueData: ""
Root: HKCU; Subkey: "Software\\Classes\\mrnote\\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\\mr_note.exe,0"
Root: HKCU; Subkey: "Software\\Classes\\mrnote\\shell\\open\\command"; ValueType: string; ValueName: ""; ValueData: """{app}\\mr_note.exe"" ""%1"""

[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "Launch {#MyAppName}"; Flags: postinstall nowait skipifsilent
