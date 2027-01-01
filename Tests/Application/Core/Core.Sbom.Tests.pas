unit Core.Sbom.Tests;

// Tests der Stückliste im Host (#3613): Ziele (.dproj, .dpr, Ordner, .groupproj), Konfiguration und Plattform,
// Zieldatei (Vorgabe neben der exe, Datei, Ordner, Trockenlauf), CycloneDX und SPDX, Fehler (Ziel fehlt, Konfiguration
// unbekannt, Datei nicht schreibbar) und Wiederholbarkeit.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Configuration.Contract,
  Atlas.Tests.SbomDiskProject,
  Core.Sbom;

type
  [TestFixture]
  TCoreSbomTests = class
  private
    FProject: TSbomDiskProject;
    function Host: TCoreSbomHost;
    function Request(const ATarget: string): TCoreSbomRequest;
    function Run(const ARequest: TCoreSbomRequest; out AEntries: TArray<TCoreSbomEntry>; out AError: string): Boolean;
    function RunWith(const ASettings: TServerSettings; const AHost: TCoreSbomHost; out AEntry: TCoreSbomEntry): Boolean;
    function ComponentNames(const AEntry: TCoreSbomEntry): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>.dproj, .dpr (zur .dproj gleichen Namens), Ordner mit einer Projektdatei und .groupproj.</summary>
    [Test]
    procedure FindsProjectsOfEveryKindOfTarget;
    /// <summary>Ziel fehlt, Ordner ohne Projekt, Ordner mit mehreren Projekten, leere Gruppe: Grund statt Ausnahme.
    /// </summary>
    [Test]
    procedure ExplainsTargetsWithoutProject;
    /// <summary>Ein Projekt: Datei neben der exe (Release, Win32), mit Programm, Bibliothek und Package.</summary>
    [Test]
    procedure WritesCycloneDxNextToTheExe;
    /// <summary>Ohne Konfiguration und Plattform gilt Release und Win32; genannte gelten.</summary>
    [Test]
    procedure ChoosesConfigurationAndPlatform;
    /// <summary>Konfiguration, die das Projekt nicht hat: Fehler mit den vorhandenen, nichts geschrieben.</summary>
    [Test]
    procedure RejectsUnknownConfiguration;
    /// <summary>SPDX: eigene Endung und Inhalt.</summary>
    [Test]
    procedure WritesSpdx;
    /// <summary>--output: Datei, Ordner (auch mit Trennzeichen am Ende) und Ordner, den es noch nicht gibt.</summary>
    [Test]
    procedure WritesToFileOrFolder;
    /// <summary>Trockenlauf bildet und meldet die Zieldatei, schreibt aber nichts.</summary>
    [Test]
    procedure DryRunWritesNothing;
    /// <summary>Zwei Läufe ergeben dieselben Bytes (nur der Zeitstempel kommt von der Uhr).</summary>
    [Test]
    procedure RepeatedRunsGiveTheSameContent;
    /// <summary>Gruppe: eine Datei je Projekt, im Ordner der exe bzw. in --output.</summary>
    [Test]
    procedure WritesOneFilePerProjectOfAGroup;
    /// <summary>Gruppe mit Map-Datei oder mit einer Datei als Ziel: Fehler vor dem Bilden.</summary>
    [Test]
    procedure RejectsMapAndFileForGroups;
    /// <summary>Zieldatei liegt unter einer Datei: Fehler mit Namen, kein Eintrag.</summary>
    [Test]
    procedure ReportsUnwritableTarget;
    /// <summary>Kein lesbares Projekt: Fehler statt Ausnahme.</summary>
    [Test]
    procedure ReportsUnreadableProject;
    /// <summary>Map-Datei der Anfrage geht in die Stückliste (Zustand des Abgleichs).</summary>
    [Test]
    procedure ReconcilesGivenMapFile;
    /// <summary>#3614: Einträge aus sbom.components gehen der Erkennung vor und stehen in der Stückliste.</summary>
    [Test]
    procedure TakesDetailsFromSettings;
    /// <summary>#3614: Makros in der Maske werden aufgelöst, Unbekanntes bleibt stehen, die Reihenfolge auch.</summary>
    [Test]
    procedure ExpandsMacrosInMasks;
    /// <summary>#3614: Die Version kommt aus Git, mit vcs.git.path und vcs.timeoutSeconds der Einstellungen.</summary>
    [Test]
    procedure AsksTheRepositoryForTheVersion;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Sbom.Contract,
  Atlas.Tests.Files,
  Atlas.Tests.SbomProject,
  Adapters.Sbom.Files,
  Atlas.Common.Sbom.Settings;

const
  cStamp = 46000.5;

type
  /// <summary>Eine Arbeitskopie, in der jeder Ordner den Tag ATag hat.</summary>
  TFixedRepository = class(TInterfacedObject, ISbomRepository)
  private
    FTag: string;
  public
    constructor Create(const ATag: string);
    function StateOf(const AFolder: string; out AState: TSbomRepositoryState): Boolean;
  end;

constructor TFixedRepository.Create(const ATag: string);
begin
  inherited Create;
  FTag := ATag;
end;

function TFixedRepository.StateOf(const AFolder: string; out AState: TSbomRepositoryState): Boolean;
begin
  AState := Default(TSbomRepositoryState);
  AState.Tag := FTag;
  Result := AFolder <> '';
end;

function DiskFiles: ISbomFiles;
begin
  Result := TSbomDiskFiles.New(nil);
end;

function FixedClock: TDateTime;
begin
  Result := cStamp;
end;

procedure TCoreSbomTests.Setup;
begin
  FProject := TSbomDiskProject.Create;
end;

procedure TCoreSbomTests.TearDown;
begin
  FreeAndNil(FProject);
end;

function TCoreSbomTests.Host: TCoreSbomHost;
begin
  Result := Default(TCoreSbomHost);
  Result.Files := DiskFiles;
  Result.Clock := FixedClock;
end;

function TCoreSbomTests.Request(const ATarget: string): TCoreSbomRequest;
begin
  Result := Default(TCoreSbomRequest);
  Result.Target := ATarget;
end;

function TCoreSbomTests.Run(const ARequest: TCoreSbomRequest; out AEntries: TArray<TCoreSbomEntry>;
  out AError: string): Boolean;
begin
  Result := TCoreSbom.Run(ARequest, TServerSettings.Default, Host, AEntries, AError);
end;

function TCoreSbomTests.ComponentNames(const AEntry: TCoreSbomEntry): string;
var
  mComponent: TSbomComponent;
begin
  Result := '';
  for mComponent in AEntry.Document.Components do
  begin
    Result := Result + '|' + mComponent.Name;
  end;
end;

function TCoreSbomTests.RunWith(const ASettings: TServerSettings; const AHost: TCoreSbomHost;
  out AEntry: TCoreSbomEntry): Boolean;
var
  mEntries: TArray<TCoreSbomEntry>;
  mError: string;
begin
  Result := TCoreSbom.Run(Request(FProject.ProjectFile), ASettings, AHost, mEntries, mError);
  Assert.IsTrue(Result, mError);
  Assert.AreEqual(1, Integer(Length(mEntries)));
  AEntry := mEntries[0];
end;

function ComponentOf(const AEntry: TCoreSbomEntry; const AName: string): TSbomComponent;
var
  mComponent: TSbomComponent;
begin
  for mComponent in AEntry.Document.Components do
  begin
    if mComponent.Name = AName then
    begin
      Exit(mComponent);
    end;
  end;
  Result := Default(TSbomComponent);
end;

procedure TCoreSbomTests.FindsProjectsOfEveryKindOfTarget;
var
  mProjects: TArray<string>;
  mIsGroup: Boolean;
  mError: string;
begin
  Assert.IsTrue(TCoreSbom.ProjectsOf(FProject.ProjectFile, nil, mProjects, mIsGroup, mError), mError);
  Assert.IsFalse(mIsGroup);
  Assert.AreEqual(1, Integer(Length(mProjects)));
  Assert.AreEqual(FProject.ProjectFile, mProjects[0]);
  Assert.IsTrue(TCoreSbom.ProjectsOf(FProject.SourceFile, nil, mProjects, mIsGroup, mError), mError);
  Assert.AreEqual(FProject.ProjectFile, mProjects[0], '.dpr nimmt die .dproj gleichen Namens');
  Assert.IsTrue(TCoreSbom.ProjectsOf(FProject.Path('Kasse'), nil, mProjects, mIsGroup, mError), mError);
  Assert.AreEqual(FProject.ProjectFile, mProjects[0], 'Ordner mit genau einer Projektdatei');
  Assert.IsTrue(TCoreSbom.ProjectsOf(FProject.GroupFile, nil, mProjects, mIsGroup, mError), mError);
  Assert.IsTrue(mIsGroup);
  Assert.AreEqual(2, Integer(Length(mProjects)));
  mProjects := nil;
end;

procedure TCoreSbomTests.ExplainsTargetsWithoutProject;
var
  mProjects: TArray<string>;
  mIsGroup: Boolean;
  mError: string;
begin
  Assert.IsFalse(TCoreSbom.ProjectsOf(FProject.Path('Gibt' + PathDelim + 'Es.dproj'), nil, mProjects, mIsGroup,
    mError));
  Assert.AreNotEqual('', mError);
  mError := '';
  FProject.Add('Leer' + PathDelim + 'readme.txt', 'x');
  Assert.IsFalse(TCoreSbom.ProjectsOf(FProject.Path('Leer'), nil, mProjects, mIsGroup, mError));
  Assert.Contains(mError, 'Leer');
  mError := '';
  FProject.Add('Zwei' + PathDelim + 'A.dproj', '<Project/>');
  FProject.Add('Zwei' + PathDelim + 'B.dproj', '<Project/>');
  Assert.IsFalse(TCoreSbom.ProjectsOf(FProject.Path('Zwei'), nil, mProjects, mIsGroup, mError));
  Assert.Contains(mError, 'Zwei');
  mError := '';
  FProject.Add('Leer.groupproj', '<Project><ItemGroup/></Project>');
  Assert.IsFalse(TCoreSbom.ProjectsOf(FProject.Path('Leer.groupproj'), nil, mProjects, mIsGroup, mError));
  Assert.AreNotEqual('', mError);
  mProjects := nil;
  mError := '';
end;

procedure TCoreSbomTests.WritesCycloneDxNextToTheExe;
var
  mEntries: TArray<TCoreSbomEntry>;
  mError, mFile, mText: string;
begin
  Assert.IsTrue(Run(Request(FProject.ProjectFile), mEntries, mError), mError);
  Assert.AreEqual(1, Integer(Length(mEntries)));
  Assert.IsTrue(mEntries[0].Written);
  mFile := TPath.Combine(FProject.ExeFolder, 'Kasse.cdx.json');
  Assert.AreEqual(mFile, mEntries[0].FileName);
  Assert.IsTrue(TFile.Exists(mFile));
  mText := TTestData.TextOrEmpty(mFile);
  Assert.AreEqual(mEntries[0].Content, mText);
  Assert.Contains(mText, '"bomFormat": "CycloneDX"');
  Assert.Contains(mText, '"specVersion": "1.6"');
  Assert.AreEqual('Kasse', mEntries[0].Document.Root.Name);
  Assert.Contains(ComponentNames(mEntries[0]), '|Spring');
  Assert.Contains(ComponentNames(mEntries[0]), '|Delphi RTL');
  Assert.AreEqual('Release', mEntries[0].Document.Config);
  Assert.AreEqual('Win32', mEntries[0].Document.Platform);
  mEntries := nil;
end;

procedure TCoreSbomTests.ChoosesConfigurationAndPlatform;
var
  mEntries: TArray<TCoreSbomEntry>;
  mRequest: TCoreSbomRequest;
  mError: string;
begin
  mRequest := Request(FProject.ProjectFile);
  mRequest.Config := 'Debug';
  mRequest.Platform := 'Win32';
  mRequest.DryRun := True;
  Assert.IsTrue(Run(mRequest, mEntries, mError), mError);
  Assert.AreEqual('Debug', mEntries[0].Document.Config);
  Assert.AreEqual(TPath.Combine(FProject.Path('Kasse' + PathDelim + 'Bin' + PathDelim + 'Win32' + PathDelim + 'Debug'),
    'Kasse.cdx.json'), mEntries[0].FileName);
  mEntries := nil;
end;

procedure TCoreSbomTests.RejectsUnknownConfiguration;
var
  mEntries: TArray<TCoreSbomEntry>;
  mRequest: TCoreSbomRequest;
  mError: string;
begin
  mRequest := Request(FProject.ProjectFile);
  mRequest.Config := 'Gibts';
  Assert.IsFalse(Run(mRequest, mEntries, mError));
  Assert.Contains(mError, 'Gibts');
  Assert.Contains(mError, 'Release');
  Assert.IsFalse(TDirectory.Exists(FProject.ExeFolder), 'nichts geschrieben');
  mEntries := nil;
end;

procedure TCoreSbomTests.WritesSpdx;
var
  mEntries: TArray<TCoreSbomEntry>;
  mRequest: TCoreSbomRequest;
  mError: string;
begin
  mRequest := Request(FProject.ProjectFile);
  mRequest.Format := TSbomFormat.Spdx;
  Assert.IsTrue(Run(mRequest, mEntries, mError), mError);
  Assert.AreEqual('Kasse.spdx.json', ExtractFileName(mEntries[0].FileName));
  Assert.IsTrue(TFile.Exists(mEntries[0].FileName));
  Assert.Contains(TTestData.TextOrEmpty(mEntries[0].FileName), 'spdx.org');
  mEntries := nil;
end;

procedure TCoreSbomTests.WritesToFileOrFolder;
var
  mEntries: TArray<TCoreSbomEntry>;
  mRequest: TCoreSbomRequest;
  mError: string;
begin
  mRequest := Request(FProject.ProjectFile);
  mRequest.OutputFile := FProject.Path('Aus' + PathDelim + 'stueckliste.json');
  Assert.IsTrue(Run(mRequest, mEntries, mError), mError);
  Assert.AreEqual(mRequest.OutputFile, mEntries[0].FileName);
  Assert.IsTrue(TFile.Exists(mRequest.OutputFile), 'Ordner der Datei wird angelegt');
  mRequest.OutputFile := FProject.Path('Ordner') + PathDelim;
  Assert.IsTrue(Run(mRequest, mEntries, mError), mError);
  Assert.AreEqual('Kasse.cdx.json', ExtractFileName(mEntries[0].FileName));
  Assert.IsTrue(TFile.Exists(FProject.Path('Ordner' + PathDelim + 'Kasse.cdx.json')), 'Trennzeichen am Ende = Ordner');
  mRequest.OutputFile := FProject.Path('Kasse');
  Assert.IsTrue(Run(mRequest, mEntries, mError), mError);
  Assert.IsTrue(TFile.Exists(FProject.Path('Kasse' + PathDelim + 'Kasse.cdx.json')), 'vorhandener Ordner');
  mEntries := nil;
end;

procedure TCoreSbomTests.DryRunWritesNothing;
var
  mEntries: TArray<TCoreSbomEntry>;
  mRequest: TCoreSbomRequest;
  mError: string;
begin
  mRequest := Request(FProject.ProjectFile);
  mRequest.DryRun := True;
  Assert.IsTrue(Run(mRequest, mEntries, mError), mError);
  Assert.IsFalse(mEntries[0].Written);
  Assert.AreNotEqual('', mEntries[0].Content);
  Assert.AreEqual('Kasse.cdx.json', ExtractFileName(mEntries[0].FileName));
  Assert.IsFalse(TFile.Exists(mEntries[0].FileName));
  Assert.IsFalse(TDirectory.Exists(FProject.ExeFolder));
  mEntries := nil;
end;

procedure TCoreSbomTests.RepeatedRunsGiveTheSameContent;
var
  mFirst, mSecond: TArray<TCoreSbomEntry>;
  mError: string;
begin
  Assert.IsTrue(Run(Request(FProject.ProjectFile), mFirst, mError), mError);
  Assert.IsTrue(Run(Request(FProject.ProjectFile), mSecond, mError), mError);
  Assert.AreEqual(mFirst[0].Content, mSecond[0].Content);
  Assert.Contains(mFirst[0].Content, '"timestamp"');
  mFirst := nil;
  mSecond := nil;
end;

procedure TCoreSbomTests.WritesOneFilePerProjectOfAGroup;
var
  mEntries: TArray<TCoreSbomEntry>;
  mRequest: TCoreSbomRequest;
  mError: string;
begin
  Assert.IsTrue(Run(Request(FProject.GroupFile), mEntries, mError), mError);
  Assert.AreEqual(2, Integer(Length(mEntries)));
  Assert.Contains(ComponentNames(mEntries[0]), '|Core', 'das Package der Gruppe ist eine eigene Komponente');
  Assert.IsTrue(TFile.Exists(TPath.Combine(FProject.ExeFolder, 'Kasse.cdx.json')));
  Assert.IsTrue(TFile.Exists(FProject.Path('Core' + PathDelim + 'Bin' + PathDelim + 'Win32' + PathDelim + 'Release' +
    PathDelim + 'Core.cdx.json')));
  mRequest := Request(FProject.GroupFile);
  mRequest.OutputFile := FProject.Path('Alle');
  Assert.IsTrue(Run(mRequest, mEntries, mError), mError);
  Assert.IsTrue(TFile.Exists(FProject.Path('Alle' + PathDelim + 'Kasse.cdx.json')));
  Assert.IsTrue(TFile.Exists(FProject.Path('Alle' + PathDelim + 'Core.cdx.json')));
  mEntries := nil;
end;

procedure TCoreSbomTests.RejectsMapAndFileForGroups;
var
  mEntries: TArray<TCoreSbomEntry>;
  mRequest: TCoreSbomRequest;
  mError: string;
begin
  mRequest := Request(FProject.GroupFile);
  mRequest.MapFile := FProject.Path('Kasse.map');
  Assert.IsFalse(Run(mRequest, mEntries, mError));
  Assert.Contains(mError, 'Map-Datei');
  mRequest.MapFile := '';
  FProject.Add('datei.json', '{}');
  mRequest.OutputFile := FProject.Path('datei.json');
  Assert.IsFalse(Run(mRequest, mEntries, mError));
  Assert.Contains(mError, 'datei.json');
  Assert.AreEqual(0, Integer(Length(mEntries)));
  mEntries := nil;
end;

procedure TCoreSbomTests.ReportsUnwritableTarget;
var
  mEntries: TArray<TCoreSbomEntry>;
  mRequest: TCoreSbomRequest;
  mError: string;
begin
  FProject.Add('Blockiert', 'ich bin eine Datei');
  mRequest := Request(FProject.ProjectFile);
  mRequest.OutputFile := FProject.Path('Blockiert' + PathDelim + 'unten.json');
  Assert.IsFalse(Run(mRequest, mEntries, mError));
  Assert.Contains(mError, 'unten.json');
  Assert.AreEqual(0, Integer(Length(mEntries)), 'nur was geschrieben wurde, kommt zurück');
  mEntries := nil;
end;

procedure TCoreSbomTests.ReportsUnreadableProject;
var
  mEntries: TArray<TCoreSbomEntry>;
  mError: string;
begin
  FProject.Add('Kaputt' + PathDelim + 'Kaputt.dproj', '<Project><PropertyGroup>');
  Assert.IsFalse(Run(Request(FProject.Path('Kaputt' + PathDelim + 'Kaputt.dproj')), mEntries, mError));
  Assert.AreNotEqual('', mError);
  mEntries := nil;
end;

procedure TCoreSbomTests.ReconcilesGivenMapFile;
var
  mEntries: TArray<TCoreSbomEntry>;
  mRequest: TCoreSbomRequest;
  mError: string;
begin
  FProject.Add('Kasse' + PathDelim + 'Kasse.map',
    ' Start         Length     Name                   Class'#13#10 +
    ' 0001:00001000 000000A4H  MainForm              CODE'#13#10 +
    ' 0001:00002000 000000A4H  Spring.Collections    CODE'#13#10);
  mRequest := Request(FProject.ProjectFile);
  mRequest.MapFile := FProject.Path('Kasse' + PathDelim + 'Kasse.map');
  mRequest.DryRun := True;
  Assert.IsTrue(Run(mRequest, mEntries, mError), mError);
  Assert.AreNotEqual(Ord(TSbomMapState.NotUsed), Ord(mEntries[0].Document.MapState), 'Map-Datei wurde benutzt');
  Assert.AreEqual(mRequest.MapFile, mEntries[0].Document.MapFile);
  mEntries := nil;
end;

procedure TCoreSbomTests.TakesDetailsFromSettings;
var
  mSettings: TServerSettings;
  mSbom: TSbomSettings;
  mEntry: TCoreSbomEntry;
  mComponent: TSbomComponent;
begin
  mSettings := TServerSettings.Default;
  mSbom := TSbomSettings.From(mSettings);
  mSbom.Components := [ComponentEntry(FProject.Path('Lib') + PathDelim + 'Spring' + PathDelim + '**', 'Spring4D',
    '2.0.1', 'Apache-2.0')];
  mSbom.StoreIn(mSettings);
  Assert.IsTrue(RunWith(mSettings, Host, mEntry));
  mComponent := ComponentOf(mEntry, 'Spring4D');
  Assert.AreEqual('2.0.1', mComponent.Version);
  Assert.AreEqual('Apache-2.0', mComponent.LicenseId);
  Assert.AreEqual('details from sbom.components', string.Join('|', mComponent.Notes));
  Assert.Contains(mEntry.Content, '"version": "2.0.1"');
end;

procedure TCoreSbomTests.ExpandsMacrosInMasks;
var
  mEntries: TArray<TSbomComponentSetting>;
begin
  mEntries := TCoreSbom.ExpandedSettings([ComponentEntry('$(Libs)\Spring\**', '', '1', ''), ComponentEntry('$(Gibts)\x', '', '2', '')],
    [TPair<string, string>.Create('LIBS', 'C:\Komponenten')]);
  Assert.AreEqual(2, Integer(Length(mEntries)));
  Assert.AreEqual('C:\Komponenten\Spring\**', mEntries[0].Match, 'ohne Beachtung der Schreibweise');
  Assert.AreEqual('$(Gibts)\x', mEntries[1].Match, 'Unbekanntes bleibt stehen');
  Assert.AreEqual('1', mEntries[0].Version, 'die übrigen Angaben bleiben');
  Assert.AreEqual(0, Integer(Length(TCoreSbom.ExpandedSettings(nil, nil))));
end;

procedure TCoreSbomTests.AsksTheRepositoryForTheVersion;
var
  mSettings: TServerSettings;
  mHost: TCoreSbomHost;
  mEntry: TCoreSbomEntry;
  mAskedGit: string;
  mAskedSeconds: Integer;
begin
  mSettings := TServerSettings.Default;
  mSettings.VcsGitPath := 'C:\Tools\git.exe';
  mSettings.VcsTimeoutSeconds := 9;
  mHost := Host;
  mHost.Repository :=
    function(AGitPath: string; ATimeoutSeconds: Integer): ISbomRepository
    begin
      mAskedGit := AGitPath;
      mAskedSeconds := ATimeoutSeconds;
      Result := TFixedRepository.Create('v2.0.1');
    end;
  Assert.IsTrue(RunWith(mSettings, mHost, mEntry));
  Assert.AreEqual('C:\Tools\git.exe', mAskedGit);
  Assert.AreEqual(9, mAskedSeconds);
  Assert.AreEqual('v2.0.1', ComponentOf(mEntry, 'Spring').Version);
end;

initialization
  TDUnitX.RegisterTestFixture(TCoreSbomTests);

end.
