[Setup]
AppName=Ava
AppVersion=1.3
SetupIconFile=ava.ico
DefaultDirName={localappdata}\Programs\Ava
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputBaseFilename=Ava-Windows-x64
Compression=lzma2
SolidCompression=yes
UninstallDisplayIcon={app}\Ava.exe
[Files]
Source: "publish\*"; DestDir: "{app}"; Flags: recursesubdirs ignoreversion
[Icons]
Name: "{userprograms}\Ava"; Filename: "{app}\Ava.exe"
[Run]
Filename: "{app}\Ava.exe"; Flags: nowait postinstall skipifsilent
