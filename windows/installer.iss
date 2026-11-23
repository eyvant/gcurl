; Inno Setup 6 script for the Windows installer. tool/build.py compiles it and
; passes AppVersion, SourceDir, OutputDir and OutputName with /D.

#ifndef AppVersion
  #error AppVersion is not defined: build with tool/build.py
#endif

[Setup]
; Identifies the app to Windows across versions, so never change it: a new
; value would install side by side instead of upgrading.
AppId={{CF933A66-2A89-4ADF-80C8-8F2C05DEA245}
AppName=gcurl
AppVersion={#AppVersion}
AppPublisher=Eyvant
DefaultDirName={autopf}\gcurl
DefaultGroupName=gcurl
DisableProgramGroupPage=yes
UninstallDisplayIcon={app}\gcurl.exe
SetupIconFile=runner\resources\app_icon.ico
; Installs for the current user without an admin prompt; the first dialog
; offers "all users" instead.
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
OutputDir={#OutputDir}
OutputBaseFilename={#OutputName}

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\gcurl"; Filename: "{app}\gcurl.exe"
Name: "{autodesktop}\gcurl"; Filename: "{app}\gcurl.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\gcurl.exe"; Description: "{cm:LaunchProgram,gcurl}"; Flags: nowait postinstall skipifsilent
