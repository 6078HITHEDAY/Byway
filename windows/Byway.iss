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
Name: "{userprograms}\Byway"; Filename: "{app}\Byway.exe"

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
// Only match existing file names against the old .NET dependency manifest.
const
  Suffix = '.resources.dll';
function CleanRuntime(const Dir, Manifest: String; Localized: Boolean): Boolean;
var
  Item: TFindRec;
  Assembly: String;
begin
  Result := True;
  if FindFirst(Dir + '*.dll', Item) then
  try
    repeat
      Assembly := Item.Name;
      if Localized then begin
        if Copy(Assembly, Length(Assembly) - Length(Suffix) + 1, Length(Suffix)) <> Suffix then Continue;
        Assembly := Copy(Assembly, 1, Length(Assembly) - Length(Suffix)) + '.dll';
      end;
      if Pos('"' + Assembly + '"', Manifest) > 0 then
        if not DeleteFile(Dir + Item.Name) then Result := False;
    until not FindNext(Item);
  finally
    FindClose(Item);
  end;
end;

procedure CurStepChanged(Step: TSetupStep);
var
  Dir, Subdir, Manifest: String;
  Data: AnsiString;
  Folder: TFindRec;
  Languages: TArrayOfString;
  I: Integer;
  Cleaned: Boolean;
begin
  if Step <> ssPostInstall then Exit;
  Dir := ExpandConstant('{app}\');
  if not FileExists(Dir + 'Junction.runtimeconfig.json') then Exit;
  if not LoadStringFromFile(Dir + 'Junction.deps.json', Data) then Exit;
  Manifest := String(Data);
  if Pos('"Junction.dll"', Manifest) = 0 then Exit;
  Cleaned := CleanRuntime(Dir, Manifest, False);
  if (Pos('"createdump.exe"', Manifest) > 0) and FileExists(Dir + 'createdump.exe') then
    if not DeleteFile(Dir + 'createdump.exe') then Cleaned := False;
  Languages := StringSplit('cs,de,es,fr,it,ja,ko,pl,pt-BR,ru,tr,zh-Hans,zh-Hant', [','], stExcludeEmpty);
  for I := 0 to GetArrayLength(Languages) - 1 do begin
    Subdir := Dir + Languages[I];
    if not FindFirst(Subdir, Folder) then Continue;
    FindClose(Folder);
    if (Folder.Attributes and $400) <> 0 then Continue;
    if not CleanRuntime(Subdir + '\', Manifest, True) then Cleaned := False;
    RemoveDir(Subdir);
  end;
  if not Cleaned then Exit;
  DeleteFile(Dir + 'Junction.deps.json');
  DeleteFile(Dir + 'Junction.runtimeconfig.json');
end;

procedure CurUninstallStepChanged(Step: TUninstallStep);
begin
  if (Step = usPostUninstall) and not UninstallSilent then
    MsgBox('Choose your preferred browser in Windows Settings > Apps > Default apps for HTTP and HTTPS.', mbInformation, MB_OK);
end;
