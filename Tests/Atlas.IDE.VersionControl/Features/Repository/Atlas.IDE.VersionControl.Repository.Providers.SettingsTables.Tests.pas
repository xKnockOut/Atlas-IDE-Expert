/// <summary>Tests der Regeln für die Tabellen „Projekte“ und „Server“ der Seite Versionsverwaltung.</summary>
unit Atlas.IDE.VersionControl.Repository.Providers.SettingsTables.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.VersionControl.Repository.Contract.SettingsTables;

type
  /// <summary>Speichern, Prüfen, Vorbelegen und Sammeln der Zeilen.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasVcsSettingsTablesTests = class
  private
    FTables: IAtlasVcsSettingsTables;
    FAsked: string;
    /// <summary>„Name=Ordner“ je Zeile mit * bei laufender Prüfung; Ordner ohne Wurzel, mit „/“.</summary>
    function Shown(const ARows: TArray<TAtlasVcsServerRow>): string;
    /// <summary>Quellen mit aktuellem Projekt AProject in der Gruppe AGroup, beide unter der Wurzel; '' ohne.</summary>
    function Sources(const AProject, AGroup: string): TAtlasVcsServerSources;
    /// <summary>Zustand „erreichbar“ für jeden Ordner; merkt sich die Frage.</summary>
    function Reachable(AFolder: string): TAtlasVcsServerCheck;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Zeilen ohne Pfad und die zweite für denselben Pfad werden nicht gespeichert.</summary>
    [Test]
    procedure JsonKeepsFirstRowPerPath;
    /// <summary>Leerzeichen und Tabulator machen einen Branchnamen ungültig, leer heißt raten.</summary>
    [Test]
    procedure BranchWithoutWhitespace;
    /// <summary>Die erkannte Art gilt nur für das Projekt, zu dem sie ermittelt wurde.</summary>
    [Test]
    procedure ProviderOnlyForDetectedProject;
    /// <summary>Aktuelles Projekt vor den Zeilen der Tabelle, danach der weitere Ordner; Dateien gelten für ihren
    /// Ordner, je Ordner bleibt die erste Zeile.</summary>
    [Test]
    procedure ServerRowsInOrderOncePerFolder;
    /// <summary>Ohne geöffnete Gruppe heißt die erste Zeile nach dem Projekt; ohne Projekt und Zeilen bleibt die
    /// Tabelle leer.</summary>
    [Test]
    procedure ServerRowsWithoutGroupOrProject;
    /// <summary>Der Zustand wird je gezeigter Zeile einmal gefragt; ohne Quelle ist er „nie geprüft“.</summary>
    [Test]
    procedure ServerStateAskedOncePerRow;
    /// <summary>Eine laufende Prüfung läuft nach dem Neuaufbau weiter, eine beendete nicht.</summary>
    [Test]
    procedure RunningChecksStay;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.VersionControl.Framework.Projects.Mappings,
  Atlas.IDE.VersionControl.Repository.Providers.SettingsTables;

const
{$IFDEF MSWINDOWS}
  cRoot = 'C:\Arbeit\';
{$ELSE}
  cRoot = '/arbeit/';
{$ENDIF}

/// <summary>APath unter der Wurzel mit den Trennern des Systems.</summary>
function Under(const APath: string): string;
begin
  Result := cRoot + APath.Replace('/', PathDelim);
end;

{ TAtlasVcsSettingsTablesTests }

procedure TAtlasVcsSettingsTablesTests.Setup;
begin
  FTables := TAtlasVcsSettingsTables.Create;
  FAsked := '';
end;

procedure TAtlasVcsSettingsTablesTests.TearDown;
begin
  FTables := nil;
  FAsked := '';
end;

function TAtlasVcsSettingsTablesTests.Shown(const ARows: TArray<TAtlasVcsServerRow>): string;
var
  mRow: TAtlasVcsServerRow;
begin
  Result := '';
  for mRow in ARows do
  begin
    if Result <> '' then
    begin
      Result := Result + '|';
    end;
    Result := Result + mRow.Name + '=' + mRow.Folder.Substring(Length(cRoot)).Replace(PathDelim, '/');
    if mRow.Checking then
    begin
      Result := Result + '*';
    end;
  end;
end;

function TAtlasVcsSettingsTablesTests.Sources(const AProject, AGroup: string): TAtlasVcsServerSources;
begin
  Result := Default(TAtlasVcsServerSources);
  if AProject <> '' then
  begin
    Result.ProjectFile := Under(AProject);
  end;
  if AGroup <> '' then
  begin
    Result.GroupFile := Under(AGroup);
  end;
end;

function TAtlasVcsSettingsTablesTests.Reachable(AFolder: string): TAtlasVcsServerCheck;
begin
  FAsked := FAsked + ExtractFileName(AFolder) + ';';
  Result := TAtlasVcsServerCheck.Empty;
  Result.State := TAtlasVcsServerState.Reachable;
end;

procedure TAtlasVcsSettingsTablesTests.JsonKeepsFirstRowPerPath;
var
  mJson: string;
begin
  mJson := FTables.ProjectsJson([TAtlasVcsProjects.Mapping('C:\A\Kasse.dproj', 'git', 'main'),
    TAtlasVcsProjects.Mapping('', 'svn', ''), TAtlasVcsProjects.Mapping('c:/a/kasse.dproj', 'svn', 'trunk'),
    TAtlasVcsProjects.Mapping('C:\B', 'off', '')]);
  Assert.AreEqual(2, Integer(Length(TAtlasVcsProjects.Read(mJson))));
  Assert.AreEqual('C:\A\Kasse.dproj', TAtlasVcsProjects.Read(mJson)[0].Match);
  Assert.AreEqual('git', TAtlasVcsProjects.Read(mJson)[0].Provider);
  Assert.AreEqual('C:\B', TAtlasVcsProjects.Read(mJson)[1].Match);
  Assert.DoesNotContain(mJson, 'trunk');
end;

procedure TAtlasVcsSettingsTablesTests.BranchWithoutWhitespace;
begin
  Assert.IsTrue(FTables.BranchValid(''), 'raten');
  Assert.IsTrue(FTables.BranchValid('release/2.6'), 'üblicher Name');
  Assert.IsFalse(FTables.BranchValid('mein branch'), 'Leerzeichen');
  Assert.IsFalse(FTables.BranchValid('main'#9), 'Tabulator am Ende');
end;

procedure TAtlasVcsSettingsTablesTests.ProviderOnlyForDetectedProject;
var
  mKasse: string;
begin
  mKasse := Under('Kasse/Kasse.dproj');
  Assert.AreEqual('git', FTables.ProviderFor(mKasse, mKasse, TAtlasVcsKind.Git));
  Assert.AreEqual('svn', FTables.ProviderFor(mKasse, mKasse, TAtlasVcsKind.Svn));
  Assert.AreEqual('auto', FTables.ProviderFor(mKasse, mKasse, TAtlasVcsKind.None));
  Assert.AreEqual('auto', FTables.ProviderFor(mKasse, Under('Lager/Lager.dproj'), TAtlasVcsKind.Git));
end;

procedure TAtlasVcsSettingsTablesTests.ServerRowsInOrderOncePerFolder;
var
  mSources: TAtlasVcsServerSources;
begin
  mSources := Sources('Kasse/Kasse.dproj', 'Alles.groupproj');
  mSources.Projects := [TAtlasVcsProjects.Mapping(Under('Lager/Lager.dproj'), 'git', ''),
    TAtlasVcsProjects.Mapping(Under('Kasse') + PathDelim, 'svn', ''),
    TAtlasVcsProjects.Mapping(Under('Pakete') + PathDelim, 'auto', '')];
  mSources.Extra := Under('Neu');
  Assert.AreEqual('Alles.groupproj=Kasse|Lager.dproj=Lager|Pakete=Pakete|Neu=Neu',
    Shown(FTables.ServerRows(mSources, nil, nil)));
  mSources.Extra := Under('Lager');
  Assert.AreEqual('Alles.groupproj=Kasse|Lager.dproj=Lager|Pakete=Pakete',
    Shown(FTables.ServerRows(mSources, nil, nil)), 'weiterer Ordner steht schon da');
end;

procedure TAtlasVcsSettingsTablesTests.ServerRowsWithoutGroupOrProject;
begin
  Assert.AreEqual('Kasse.dproj=Kasse', Shown(FTables.ServerRows(Sources('Kasse/Kasse.dproj', ''), nil, nil)));
  Assert.AreEqual('', Shown(FTables.ServerRows(Sources('', ''), nil, nil)));
end;

procedure TAtlasVcsSettingsTablesTests.ServerStateAskedOncePerRow;
var
  mSources: TAtlasVcsServerSources;
  mRows: TArray<TAtlasVcsServerRow>;
begin
  mSources := Sources('Kasse/Kasse.dproj', '');
  mSources.Projects := [TAtlasVcsProjects.Mapping(Under('Kasse'), 'git', ''),
    TAtlasVcsProjects.Mapping(Under('Lager'), 'git', '')];
  mRows := FTables.ServerRows(mSources, nil, Reachable);
  Assert.AreEqual('Kasse;Lager;', FAsked);
  Assert.IsTrue(mRows[1].Check.State = TAtlasVcsServerState.Reachable, 'Zustand aus der Sitzung');
  mRows := FTables.ServerRows(mSources, nil, nil);
  Assert.IsTrue(mRows[1].Check.State = TAtlasVcsServerCheck.Empty.State, 'nie geprüft');
end;

procedure TAtlasVcsSettingsTablesTests.RunningChecksStay;
var
  mSources: TAtlasVcsServerSources;
  mOld: TArray<TAtlasVcsServerRow>;
begin
  mSources := Sources('Kasse/Kasse.dproj', '');
  mSources.Projects := [TAtlasVcsProjects.Mapping(Under('Lager'), 'git', '')];
  mOld := FTables.ServerRows(mSources, nil, nil);
  mOld[1].Checking := True;
  Assert.AreEqual('Kasse.dproj=Kasse|Lager=Lager*', Shown(FTables.ServerRows(mSources, mOld, nil)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasVcsSettingsTablesTests);

end.
