/// <summary>Tests der Suche nach Arbeitskopien: Reihenfolge, Gründe und „Prüfen“, auf Ordnern im Temp-Verzeichnis.
/// </summary>
unit Atlas.IDE.Tracker.Issues.Internals.PathSearch.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Paths,
  Atlas.IDE.Tracker.Issues.Contract.Projects;

type
  /// <summary>Arbeitskopie mit fester Wurzel, Art und Stand.</summary>
  TFixedVcs = class(TInterfacedObject, IAtlasVersionControl)
  private
    FRoot: string;
    FKind: TAtlasVcsKind;
    FHead: TAtlasVcsHead;
  public
    /// <summary>Arbeitskopie ARoot der Art AKind mit dem Stand AHead.</summary>
    constructor Create(const ARoot: string; AKind: TAtlasVcsKind; const AHead: TAtlasVcsHead);
    { IAtlasVersionControl }
    /// <inheritdoc/>
    function Kind: TAtlasVcsKind;
    /// <inheritdoc/>
    function WorkingCopy: TAtlasVcsWorkingCopy;
    /// <inheritdoc/>
    function Head(out AHead: TAtlasVcsHead): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function Changes(out AChanges: TArray<TAtlasVcsChange>): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function FileAt(const AFileName, ARevision: string; out AContent: TBytes): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function Blame(const AFileName: string; out ALines: TArray<TAtlasVcsBlameLine>): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function ChangeMarker: string;
  end;

  /// <summary>Suche über einen Ordnerbaum mit „app“ und „lib“.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TTrackerPathSearchTests = class
  private
    /// <summary>Temp-Ordner des Tests.</summary>
    FFolder: string;
    /// <summary>Stand, den jede Arbeitskopie meldet.</summary>
    FHead: TAtlasVcsHead;
    /// <summary>Jeder Ordner ist seine eigene Git-Arbeitskopie; „leer“ ist keine.</summary>
    function Lookup: TAtlasTrackerVcsLookup;
    /// <summary>Suche zu AMapping mit den zuletzt geöffneten Projekten ARecent.</summary>
    function Run(const AMapping: TAtlasTrackerProjectMapping;
      const ARecent: TArray<string>): TArray<TAtlasTrackerPathSuggestion>;
    /// <summary>„Prüfen“ für den Unterordner AName.</summary>
    function Check(const AName: string): TAtlasTrackerPathState;
    /// <summary>Unterordner AName mit Datei .git/config, deren origin auf AUrl zeigt.</summary>
    procedure Origin(const AName, AUrl: string);
  public
    /// <summary>Ordnerbaum anlegen.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Ordnerbaum löschen.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>„Prüfen“: Branch, ohne Branch die kurze Revision, ohne Arbeitskopie None.</summary>
    [Test]
    procedure CheckNamesBranchOrRevision;
    /// <summary>Erst die Arbeitskopie aus „Gilt für“, dann die Projekte der Gruppe; jeder Ordner einmal.</summary>
    [Test]
    procedure MatchThenGroupProjects;
    /// <summary>Schon hinterlegte Ordner kommen nicht noch einmal.</summary>
    [Test]
    procedure KnownFoldersAreSkipped;
    /// <summary>Zuletzt geöffnete Projekte nur bei "owner/repo" und nur mit passendem origin, die Adresse als Beleg.
    /// </summary>
    [Test]
    procedure RecentProjectsNeedMatchingOrigin;
  end;

implementation

uses
  System.IOUtils,
  Atlas.IDE.Tracker.Issues.Internals.PathSearch;

{ TFixedVcs }

constructor TFixedVcs.Create(const ARoot: string; AKind: TAtlasVcsKind; const AHead: TAtlasVcsHead);
begin
  inherited Create;
  FRoot := ARoot;
  FKind := AKind;
  FHead := AHead;
end;

function TFixedVcs.Kind: TAtlasVcsKind;
begin
  Result := FKind;
end;

function TFixedVcs.WorkingCopy: TAtlasVcsWorkingCopy;
begin
  Result := TAtlasVcsWorkingCopy.Empty;
  Result.Kind := FKind;
  Result.Root := FRoot;
end;

function TFixedVcs.Head(out AHead: TAtlasVcsHead): TAtlasVcsOutcome;
begin
  AHead := FHead;
  Result := TAtlasVcsOutcome.Ok;
end;

function TFixedVcs.Changes(out AChanges: TArray<TAtlasVcsChange>): TAtlasVcsOutcome;
begin
  AChanges := nil;
  Result := TAtlasVcsOutcome.Failed;
end;

function TFixedVcs.FileAt(const AFileName, ARevision: string; out AContent: TBytes): TAtlasVcsOutcome;
begin
  AContent := nil;
  Result := TAtlasVcsOutcome.Failed;
end;

function TFixedVcs.Blame(const AFileName: string; out ALines: TArray<TAtlasVcsBlameLine>): TAtlasVcsOutcome;
begin
  ALines := nil;
  Result := TAtlasVcsOutcome.Failed;
end;

function TFixedVcs.ChangeMarker: string;
begin
  Result := '';
end;

{ TTrackerPathSearchTests }

procedure TTrackerPathSearchTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasPathSearch-' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(TPath.Combine(FFolder, 'app'));
  TDirectory.CreateDirectory(TPath.Combine(FFolder, 'lib'));
  TDirectory.CreateDirectory(TPath.Combine(FFolder, 'leer'));
  FHead := TAtlasVcsHead.Empty;
  FHead.Branch := 'main';
end;

procedure TTrackerPathSearchTests.TearDown;
begin
  TDirectory.Delete(FFolder, True);
  FFolder := '';
  FHead := TAtlasVcsHead.Empty;
end;

function TTrackerPathSearchTests.Lookup: TAtlasTrackerVcsLookup;
var
  mHead: TAtlasVcsHead;
begin
  mHead := FHead;
  Result :=
    function(const AFolder: string): IAtlasVersionControl
    begin
      Result := nil;
      if not AFolder.EndsWith('leer') then
      begin
        Result := TFixedVcs.Create(AFolder, TAtlasVcsKind.Git, mHead);
      end;
    end;
end;

function TTrackerPathSearchTests.Run(const AMapping: TAtlasTrackerProjectMapping;
  const ARecent: TArray<string>): TArray<TAtlasTrackerPathSuggestion>;
var
  mSearch: TAtlasTrackerPathSearch;
begin
  Result := nil;
  mSearch := TAtlasTrackerPathSearch.Create(Lookup(), AMapping.Paths);
  try
    mSearch.Run(AMapping, ARecent, Result);
  finally
    mSearch.Free;
  end;
end;

function TTrackerPathSearchTests.Check(const AName: string): TAtlasTrackerPathState;
var
  mSearch: TAtlasTrackerPathSearch;
begin
  mSearch := TAtlasTrackerPathSearch.Create(Lookup(), nil);
  try
    Result := mSearch.Check(TPath.Combine(FFolder, AName));
  finally
    mSearch.Free;
  end;
end;

procedure TTrackerPathSearchTests.Origin(const AName, AUrl: string);
var
  mGit: string;
begin
  mGit := TPath.Combine(TPath.Combine(FFolder, AName), '.git');
  TDirectory.CreateDirectory(mGit);
  TFile.WriteAllText(TPath.Combine(mGit, 'config'), '[remote "origin"]' + #10 + #9 + 'url = ' + AUrl + #10);
end;

procedure TTrackerPathSearchTests.CheckNamesBranchOrRevision;
var
  mState: TAtlasTrackerPathState;
begin
  mState := Check('app');
  Assert.IsTrue(mState.Kind = TAtlasVcsKind.Git);
  Assert.AreEqual('main', mState.Branch);
  FHead.Detached := True;
  FHead.Revision := '0123456789abcdef0123456789abcdef01234567';
  mState := Check('app');
  Assert.AreEqual(FHead.ShortRevision(TAtlasVcsKind.Git), mState.Branch);
  mState := Check('leer');
  Assert.IsTrue(mState.Kind = TAtlasVcsKind.None);
  Assert.AreEqual(TPath.Combine(FFolder, 'leer'), mState.Folder);
  mState := Check('fehlt');
  Assert.IsTrue(mState.Kind = TAtlasVcsKind.None, 'Ordner fehlt');
end;

procedure TTrackerPathSearchTests.MatchThenGroupProjects;
var
  mMapping: TAtlasTrackerProjectMapping;
  mFound: TArray<TAtlasTrackerPathSuggestion>;
begin
  mMapping := Default(TAtlasTrackerProjectMapping);
  mMapping.Match := TPath.Combine(TPath.Combine(FFolder, 'app'), 'Alle.groupproj');
  TFile.WriteAllText(mMapping.Match, '<Projects Include="App.dproj"><Projects Include="..\lib\Lib.dproj">');
  mFound := Run(mMapping, nil);
  Assert.IsTrue(mFound[0].Reason = TAtlasTrackerPathReason.Project);
  Assert.IsTrue(mFound[0].Folder.EndsWith('app'), mFound[0].Folder);
  // Pfade der Gruppe sind Windows-Pfade; unter Linux gibt es ihre Ordner nicht.
{$IFDEF MSWINDOWS}
  Assert.AreEqual(2, Integer(Length(mFound)));
  Assert.IsTrue(mFound[1].Reason = TAtlasTrackerPathReason.Group);
  Assert.AreEqual('Alle.groupproj', mFound[1].Detail);
{$ELSE}
  Assert.AreEqual(1, Integer(Length(mFound)));
{$ENDIF}
end;

procedure TTrackerPathSearchTests.KnownFoldersAreSkipped;
var
  mMapping: TAtlasTrackerProjectMapping;
begin
  mMapping := Default(TAtlasTrackerProjectMapping);
  mMapping.Match := TPath.Combine(TPath.Combine(FFolder, 'app'), 'App.dproj');
  mMapping.Paths := [TPath.Combine(FFolder, 'app')];
  Assert.AreEqual(0, Integer(Length(Run(mMapping, nil))));
end;

procedure TTrackerPathSearchTests.RecentProjectsNeedMatchingOrigin;
const
  cUrl = 'https://github.com/firma/kasse.git';
var
  mMapping: TAtlasTrackerProjectMapping;
  mRecent: TArray<string>;
  mFound: TArray<TAtlasTrackerPathSuggestion>;
begin
  Origin('app', cUrl);
  Origin('lib', 'https://github.com/firma/lager.git');
  mRecent := [TPath.Combine(TPath.Combine(FFolder, 'lib'), 'Lib.dproj'),
    TPath.Combine(TPath.Combine(FFolder, 'app'), 'App.dproj')];
  mMapping := Default(TAtlasTrackerProjectMapping);
  mMapping.Project := 'Firma/Kasse';
  mFound := Run(mMapping, mRecent);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(cUrl, mFound[0].Detail);
  Assert.IsTrue(mFound[0].Reason = TAtlasTrackerPathReason.Remote);
  mMapping.Project := 'KASSE';
  Assert.AreEqual(0, Integer(Length(Run(mMapping, mRecent))), 'kein owner/repo');
end;

initialization
  TDUnitX.RegisterTestFixture(TTrackerPathSearchTests);

end.
