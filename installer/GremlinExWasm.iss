#ifndef PackageDir
  #error Run Build-Installer.ps1 to prepare the package.
#endif

[Setup]
AppId=GremlinExWasmMSFS2024
AppName=GremlinEx WASM for MSFS 2024
AppVersion={#PackageVersion}
VersionInfoVersion={#PackageVersion}
VersionInfoProductTextVersion={#PackageVersion}
VersionInfoDescription=GremlinEx WASM for MSFS 2024
AppPublisher=GremlinEx
DefaultDirName={code:DefaultCommunityFolder}
AppendDefaultDirName=no
UsePreviousAppDir=no
DisableDirPage=no
DisableProgramGroupPage=yes
DirExistsWarning=no
PrivilegesRequired=lowest
UninstallFilesDir={localappdata}\GremlinEx\WasmMSFS2024
OutputBaseFilename=GremlinEx-WASM-MSFS2024-Setup
SetupIconFile=..\..\JoystickGremlin-develop\icons\gex.ico
TimeStampsInUTC=yes
TimeStampRounding=0
CloseApplications=no
WizardStyle=modern

[Files]
Source: "..\..\JoystickGremlin-develop\installer\msfs-wasm.ps1"; Flags: dontcopy
Source: "{#PackageDir}\modules\GremlinExModule.wasm"; DestName: "msfs-release.wasm"; Flags: dontcopy
Source: "{#PackageDir}\*"; DestDir: "{app}\gremlinex-module"; Flags: ignoreversion recursesubdirs createallsubdirs

[Messages]
SelectDirLabel3=Close Microsoft Flight Simulator 2024 before continuing. Select its Community or Community2024 folder.

[Code]
function CommunityFolderFor(const ConfigDir: String): String;
var
  Lines: TArrayOfString;
  I: Integer;
  Line, PackagesDir, Community, Community2024: String;
begin
  Result := '';
  PackagesDir := AddBackslash(ConfigDir) + 'Packages';
  if LoadStringsFromFile(AddBackslash(ConfigDir) + 'UserCfg.opt', Lines) then
    for I := GetArrayLength(Lines) - 1 downto 0 do
    begin
      Line := Trim(Lines[I]);
      if (Pos('InstalledPackagesPath "', Line) = 1) and
         (Length(Line) > Length('InstalledPackagesPath "')) and
         (Copy(Line, Length(Line), 1) = '"') then
      begin
        Line := Copy(Line, Length('InstalledPackagesPath "') + 1,
          Length(Line) - Length('InstalledPackagesPath "') - 1);
        if Line <> '' then
          PackagesDir := Line;
        Break;
      end;
    end;

  Community := AddBackslash(PackagesDir) + 'Community';
  Community2024 := AddBackslash(PackagesDir) + 'Community2024';
  if DirExists(Community + '\gremlinex-module') then
    Result := Community
  else if DirExists(Community2024 + '\gremlinex-module') then
    Result := Community2024
  else if DirExists(Community) then
    Result := Community
  else if DirExists(Community2024) then
    Result := Community2024;
end;

function DefaultCommunityFolder(Param: String): String;
var
  StoreConfigDir: String;
begin
  StoreConfigDir := ExpandConstant('{localappdata}\Packages\Microsoft.Limitless_8wekyb3d8bbwe\LocalCache');
  Result := CommunityFolderFor(StoreConfigDir);
  if Result = '' then
    Result := CommunityFolderFor(ExpandConstant('{userappdata}\Microsoft Flight Simulator 2024'));
  if Result = '' then
    Result := StoreConfigDir + '\Packages\Community';
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  Community, FolderName: String;
  ExitCode: Integer;
begin
  Result := '';
  Community := RemoveBackslashUnlessRoot(WizardDirValue);
  FolderName := ExtractFileName(Community);
  if (not DirExists(Community)) or
     ((CompareText(FolderName, 'Community') <> 0) and
      (CompareText(FolderName, 'Community2024') <> 0)) then
  begin
    Result := 'Select an existing MSFS 2024 Community or Community2024 folder. You can find its location in Marketplace > My Library > Settings.';
    exit;
  end;

  ExtractTemporaryFile('msfs-wasm.ps1');
  ExtractTemporaryFile('msfs-release.wasm');
  if not Exec(ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe'),
      '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' +
      ExpandConstant('{tmp}\msfs-wasm.ps1') + '" -Community "' + Community +
      '" -WasmPath "' + ExpandConstant('{tmp}\msfs-release.wasm') + '"',
      '', SW_HIDE, ewWaitUntilTerminated, ExitCode) then
    Result := 'Could not check the installed GremlinEx WASM module.'
  else if ExitCode = 4 then
    Result := 'The installed GremlinEx WASM file has the same or a newer modification time.'
  else if ExitCode = 5 then
    Result := 'The installed GremlinEx WASM has a higher module version.'
  else if ExitCode <> 0 then
    Result := 'Could not check the installed GremlinEx WASM module.';
end;
