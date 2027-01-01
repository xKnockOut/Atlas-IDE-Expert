unit Atlas.Tests.SbomDiskProject;

// Gedachtes Projekt auf der Platte für die Tests von --sbom und get_sbom (#3613): Programm Kasse (Release und
// Win32) mit Unit MainForm, einer Bibliothek Spring mit Lizenzdatei neben dem Projekt und dem Package Core in
// derselben Projektgruppe. Ohne Delphi-Installation: Die Units der RTL bleiben ohne Datei.

interface

uses
  Atlas.Common.Configuration.Contract,
  Core.Sbom;

type
  TSbomDiskProject = class
  private
    FFolder: string;
    procedure WriteFile(const ARelative, AText: string);
  public
    constructor Create;
    destructor Destroy; override;
    /// <summary>Wurzel der Dateien (ein neuer Ordner unter dem Temp-Pfad).</summary>
    property Folder: string read FFolder;
    /// <summary>Kasse\Kasse.dproj.</summary>
    function ProjectFile: string;
    /// <summary>Kasse\Kasse.dpr.</summary>
    function SourceFile: string;
    /// <summary>Gruppe.groupproj mit Kasse und Core.</summary>
    function GroupFile: string;
    /// <summary>Kasse\Bin\Win32\Release: wohin die Stückliste ohne --output kommt.</summary>
    function ExeFolder: string;
    /// <summary>Datei oder Ordner ARelative unter der Wurzel.</summary>
    function Path(const ARelative: string): string;
    /// <summary>Schreibt Text (UTF-8) unter ARelative.</summary>
    procedure Add(const ARelative, AText: string);
    /// <summary>Aktiviert im Projekt Kasse neben Win32 auch Win64 und Linux64.</summary>
    procedure EnableMorePlatforms;
    /// <summary>MainForm lädt sqlite3.dll.</summary>
    procedure LoadSqlite;
    /// <summary>Legt sqlite3.dll der Fassung 3.45.AFix neben die exe der Plattform APlatform.</summary>
    procedure AddSqlite(const APlatform: string; AFix: Word);
    /// <summary>Einstellungen mit einem Eintrag sbom.components für Lib\Spring (Version und Lizenz).</summary>
    function SpringSettings(const AVersion, ALicense: string): TServerSettings;
    /// <summary>Host mit den Dateien auf der Platte. Eigene Routine: Fängt eine zweite anonyme Methode derselben
    /// Routine die Variable mit der ersten ein, hält sich ihr gemeinsamer Rahmen selbst fest (Leck).</summary>
    class function DiskHost: TCoreSbomHost; static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Sbom.Contract,
  Adapters.Sbom.Files,
  Atlas.Tests.PeFile,
  Atlas.Tests.TempFolder,
  Atlas.Common.Sbom.Settings,
  Atlas.Common.Documents.FileEncoding;

const
  cProgram =
    'program Kasse;'#13#10 +
    'uses'#13#10 +
    '  Vcl.Forms,'#13#10 +
    '  MainForm in ''MainForm.pas'','#13#10 +
    '  Common.Util,'#13#10 +
    '  Spring.Collections;'#13#10 +
    'begin end.'#13#10;

  cMainForm = 'unit MainForm; interface uses System.SysUtils; implementation end.'#13#10;

  cCommon = 'unit Common.Util; interface uses System.Classes; implementation end.'#13#10;

  cSpring = 'unit Spring.Collections; interface uses System.Classes; implementation end.'#13#10;

  cPackage = 'package Core; requires rtl; contains Common.Util in ''Common.Util.pas''; end.'#13#10;

  cKasse =
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10 +
    '  <PropertyGroup>'#13#10 +
    '    <MainSource>Kasse.dpr</MainSource>'#13#10 +
    '    <ProjectVersion>20.3</ProjectVersion>'#13#10 +
    '    <AppType>Application</AppType>'#13#10 +
    '    <Config Condition="''$(Config)''==''''">Release</Config>'#13#10 +
    '    <Platform Condition="''$(Platform)''==''''">Win32</Platform>'#13#10 +
    '    <DCC_ExeOutput>.\Bin\$(Platform)\$(Config)</DCC_ExeOutput>'#13#10 +
    '    <DCC_UnitSearchPath>..\Lib\Spring;..\Core;$(DCC_UnitSearchPath)</DCC_UnitSearchPath>'#13#10 +
    '  </PropertyGroup>'#13#10 +
    '  <ItemGroup>'#13#10 +
    '    <DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile>'#13#10 +
    '    <DCCReference Include="MainForm.pas"/>'#13#10 +
    '    <BuildConfiguration Include="Release"><Key>Cfg_1</Key></BuildConfiguration>'#13#10 +
    '    <BuildConfiguration Include="Debug"><Key>Cfg_2</Key></BuildConfiguration>'#13#10 +
    '  </ItemGroup>'#13#10 +
    '  <ProjectExtensions>'#13#10 +
    '    <BorlandProject><Platforms><Platform value="Win32">True</Platform></Platforms></BorlandProject>'#13#10 +
    '  </ProjectExtensions>'#13#10 +
    '</Project>'#13#10;

  cCore =
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10 +
    '  <PropertyGroup>'#13#10 +
    '    <MainSource>Core.dpk</MainSource>'#13#10 +
    '    <ProjectVersion>20.3</ProjectVersion>'#13#10 +
    '    <AppType>Package</AppType>'#13#10 +
    '    <Config Condition="''$(Config)''==''''">Release</Config>'#13#10 +
    '    <Platform Condition="''$(Platform)''==''''">Win32</Platform>'#13#10 +
    '    <DCC_BplOutput>.\Bin\$(Platform)\$(Config)</DCC_BplOutput>'#13#10 +
    '  </PropertyGroup>'#13#10 +
    '  <ItemGroup>'#13#10 +
    '    <DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile>'#13#10 +
    '    <DCCReference Include="Common.Util.pas"/>'#13#10 +
    '    <BuildConfiguration Include="Release"><Key>Cfg_1</Key></BuildConfiguration>'#13#10 +
    '  </ItemGroup>'#13#10 +
    '  <ProjectExtensions>'#13#10 +
    '    <BorlandProject><Platforms><Platform value="Win32">True</Platform></Platforms></BorlandProject>'#13#10 +
    '  </ProjectExtensions>'#13#10 +
    '</Project>'#13#10;

  cGroup =
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10 +
    '  <ItemGroup>'#13#10 +
    '    <Projects Include="Kasse\Kasse.dproj"/>'#13#10 +
    '    <Projects Include="Core\Core.dproj"/>'#13#10 +
    '  </ItemGroup>'#13#10 +
    '</Project>'#13#10;

{ TSbomDiskProject }

constructor TSbomDiskProject.Create;
begin
  inherited Create;
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasSbomProject' + IntToStr(Random(1000000)));
  TDirectory.CreateDirectory(FFolder);
  WriteFile('Kasse' + PathDelim + 'Kasse.dproj', cKasse);
  WriteFile('Kasse' + PathDelim + 'Kasse.dpr', cProgram);
  WriteFile('Kasse' + PathDelim + 'MainForm.pas', cMainForm);
  WriteFile('Core' + PathDelim + 'Core.dproj', cCore);
  WriteFile('Core' + PathDelim + 'Core.dpk', cPackage);
  WriteFile('Core' + PathDelim + 'Common.Util.pas', cCommon);
  WriteFile('Lib' + PathDelim + 'Spring' + PathDelim + 'LICENSE.txt', 'Apache License');
  WriteFile('Lib' + PathDelim + 'Spring' + PathDelim + 'Spring.Collections.pas', cSpring);
  WriteFile('Gruppe.groupproj', cGroup);
end;

destructor TSbomDiskProject.Destroy;
begin
  TTestTempFolder.Remove(FFolder);
  inherited Destroy;
end;

procedure TSbomDiskProject.WriteFile(const ARelative, AText: string);
begin
  TDirectory.CreateDirectory(ExtractFilePath(Path(ARelative)));
  TFile.WriteAllText(Path(ARelative), AText, TEncoding.UTF8);
end;

procedure TSbomDiskProject.Add(const ARelative, AText: string);
begin
  WriteFile(ARelative, AText);
end;

procedure TSbomDiskProject.EnableMorePlatforms;
const
  cWin32 = '<Platform value="Win32">True</Platform>';
begin
  Add('Kasse' + PathDelim + 'Kasse.dproj', cKasse.Replace(cWin32, cWin32 +
    '<Platform value="Win64">True</Platform><Platform value="Linux64">True</Platform>'));
end;

procedure TSbomDiskProject.LoadSqlite;
begin
  Add('Kasse' + PathDelim + 'MainForm.pas', 'unit MainForm; interface uses System.SysUtils; implementation'#13#10 +
    'procedure sqlite3_open; external ''sqlite3.dll'';'#13#10'end.'#13#10);
end;

procedure TSbomDiskProject.AddSqlite(const APlatform: string; AFix: Word);
var
  mFolder: string;
begin
  mFolder := Path('Kasse' + PathDelim + 'Bin' + PathDelim + APlatform + PathDelim + 'Release');
  TDirectory.CreateDirectory(mFolder);
  TFile.WriteAllBytes(TPath.Combine(mFolder, 'sqlite3.dll'), TTestPeFile.WithVersion(3, 45, AFix, 0, 'SQLite',
    'SQLite', ''));
end;

function TSbomDiskProject.Path(const ARelative: string): string;
begin
  Result := TPath.Combine(FFolder, ARelative);
end;

function TSbomDiskProject.ProjectFile: string;
begin
  Result := Path('Kasse' + PathDelim + 'Kasse.dproj');
end;

function TSbomDiskProject.SourceFile: string;
begin
  Result := Path('Kasse' + PathDelim + 'Kasse.dpr');
end;

function TSbomDiskProject.GroupFile: string;
begin
  Result := Path('Gruppe.groupproj');
end;

function TSbomDiskProject.ExeFolder: string;
begin
  Result := Path('Kasse' + PathDelim + 'Bin' + PathDelim + 'Win32' + PathDelim + 'Release');
end;

function TSbomDiskProject.SpringSettings(const AVersion, ALicense: string): TServerSettings;
var
  mSbom: TSbomSettings;
  mEntry: TSbomComponentSetting;
begin
  mEntry := Default(TSbomComponentSetting);
  mEntry.Match := Path('Lib') + PathDelim + 'Spring' + PathDelim + '**';
  mEntry.Version := AVersion;
  mEntry.License := ALicense;
  Result := TServerSettings.Default;
  mSbom := TSbomSettings.From(Result);
  mSbom.Components := [mEntry];
  mSbom.StoreIn(Result);
end;

class function TSbomDiskProject.DiskHost: TCoreSbomHost;
begin
  Result := Default(TCoreSbomHost);
  Result.Factories.Encodings := TFileEncodingDefaults.Create;
  Result.Files :=
    function: ISbomFiles
    begin
      Result := TSbomDiskFiles.New(nil);
    end;
end;

end.
