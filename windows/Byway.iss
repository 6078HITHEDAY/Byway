#define Client "Software\Clients\StartMenuInternet\Byway"
#define Capabilities Client + "\Capabilities"
#define ProgID "Software\Classes\Byway.URL"

[Setup]
AppId={{1a1ee292-b9c6-43dd-b900-e741d10cdf12}
AppName=Byway
AppVersion={#GetFileVersion("publish\win32\Byway.exe")}
AppPublisher=6078HITHEDAY
AppPublisherURL=https://github.com/6078HITHEDAY/Byway
AppSupportURL=https://github.com/6078HITHEDAY/Byway/issues
AppUpdatesURL=https://github.com/6078HITHEDAY/Byway/releases
DefaultDirName={localappdata}\Programs\Byway
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.19045
ChangesAssociations=yes
WizardStyle=modern
SetupIconFile=resources\Byway.ico
UninstallDisplayIcon={app}\Byway.exe
OutputBaseFilename=Byway-Setup-x64
Compression=lzma2
SolidCompression=yes

[Files]
Source: "publish\win32\Byway.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\COPYING"; DestDir: "{app}"

[Icons]
Name: "{userprograms}\Byway"; Filename: "{app}\Byway.exe"; AppUserModelID: "6078HITHEDAY.Byway"

[Registry]
Root: HKCU; Subkey: "Software\Byway"; Flags: uninsdeletekeyifempty
Root: HKCU; Subkey: "Software\Byway"; ValueType: none; ValueName: "Theme"; Flags: uninsdeletevalue
Root: HKCU; Subkey: "Software\Byway"; ValueType: none; ValueName: "Names"; Flags: uninsdeletevalue
Root: HKCU; Subkey: "{#ProgID}"; ValueType: string; ValueData: "Byway URL"; Flags: uninsdeletekey
Root: HKCU; Subkey: "{#ProgID}"; ValueType: string; ValueName: "URL Protocol"; ValueData: ""
Root: HKCU; Subkey: "{#ProgID}\DefaultIcon"; ValueType: string; ValueData: """{app}\Byway.exe"",0"
Root: HKCU; Subkey: "{#ProgID}\shell\open\command"; ValueType: string; ValueData: """{app}\Byway.exe"" ""%1"""
Root: HKCU; Subkey: "{#Client}"; ValueType: string; ValueData: "Byway"; Flags: uninsdeletekey
Root: HKCU; Subkey: "{#Client}\DefaultIcon"; ValueType: string; ValueData: """{app}\Byway.exe"",0"
Root: HKCU; Subkey: "{#Client}\shell\open\command"; ValueType: string; ValueData: """{app}\Byway.exe"""
Root: HKCU; Subkey: "{#Capabilities}"; ValueType: string; ValueName: "ApplicationName"; ValueData: "Byway"
Root: HKCU; Subkey: "{#Capabilities}"; ValueType: string; ValueName: "ApplicationDescription"; ValueData: "Choose a browser for each link."
Root: HKCU; Subkey: "{#Capabilities}"; ValueType: string; ValueName: "ApplicationIcon"; ValueData: """{app}\Byway.exe"",0"
Root: HKCU; Subkey: "{#Capabilities}\URLAssociations"; ValueType: string; ValueName: "http"; ValueData: "Byway.URL"
Root: HKCU; Subkey: "{#Capabilities}\URLAssociations"; ValueType: string; ValueName: "https"; ValueData: "Byway.URL"
Root: HKCU; Subkey: "Software\RegisteredApplications"; ValueType: string; ValueName: "Byway"; ValueData: "{#Capabilities}"; Flags: uninsdeletevalue

[Run]
Filename: "{app}\Byway.exe"; Description: "Open Byway to configure default apps"; Flags: nowait postinstall skipifsilent

[Code]
procedure CurUninstallStepChanged(Step: TUninstallStep);
begin
  if (Step = usPostUninstall) and not UninstallSilent then
    MsgBox('Choose your preferred browser in Windows Settings > Apps > Default apps for HTTP and HTTPS.', mbInformation, MB_OK);
end;
