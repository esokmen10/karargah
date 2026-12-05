; Karargâh Windows kurulumu (Inno Setup 6). CI'da derlenir:
;   iscc /DAppVersion=1.0.0 installer\karargah.iss
; Yönetici izni istemez; kullanıcının kendi klasörüne kurar.

#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif

[Setup]
AppId={{6F1E2B7C-4A2D-4C1B-9E55-8B3A1D7C2F10}
AppName=Karargâh
AppVersion={#AppVersion}
AppVerName=Karargâh {#AppVersion}
AppPublisher=Efe SÖKMEN
DefaultDirName={localappdata}\Programs\Karargah
DefaultGroupName=Karargâh
DisableProgramGroupPage=yes
DisableDirPage=yes
PrivilegesRequired=lowest
OutputDir=..\dist
OutputBaseFilename=karargah-windows-setup
SetupIconFile=..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\karargah.exe
UninstallDisplayName=Karargâh
InfoBeforeFile=bilgi.txt
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
CloseApplications=force
RestartApplications=no

[Languages]
Name: "tr"; MessagesFile: "compiler:Languages\Turkish.isl"

[Tasks]
Name: "desktopicon"; Description: "Masaüstüne kısayol koy"; GroupDescription: "Kısayollar:"

[Files]
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\Karargâh"; Filename: "{app}\karargah.exe"
Name: "{autodesktop}\Karargâh"; Filename: "{app}\karargah.exe"; Tasks: desktopicon

[Run]
; Sessiz güncellemede de uygulamayı yeniden açar.
Filename: "{app}\karargah.exe"; Description: "Karargâh'ı aç"; Flags: nowait postinstall
