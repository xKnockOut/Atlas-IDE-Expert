unit Adapters.Checks.ProjectFindings.Tests;

// Tests des Befund-Caches der Projektprüfung (#3957) mit einem Stand aus festen Texten: Ein neuer Prozess
// übernimmt die Befunde des letzten Laufs, geänderte Dateien rechnen neu, und was zu keinem Stand gehört (Index nicht
// fertig, Projekt während der Prüfung geändert, Datei neuer als der Index), kommt nicht in den Cache.

interface

uses
  System.SysUtils,
  System.Classes,
  DUnitX.TestFramework,
  Adapters.Checks.ProjectFindings,
  Core.ProjectFindings;

type
  /// <summary>Server zum Test: Stand, Einstellungen und Cache-Datei stellt der Test ein.</summary>
  TFakeServer = class
  public
    Generation: Integer;
    Units: string;
    /// <summary>Laufschlüssel des Stands.</summary>
    RunKey: string;
    FileName: string;
    Writes: Boolean;
    /// <summary>Text, den der Index zu jeder Datei kennt; '' = jeder.</summary>
    Indexed: string;
    /// <summary>Zahl der gebildeten Stände.</summary>
    Builds: Integer;
    /// <summary>Text der Ausnahme beim Bilden; '' = keine.</summary>
    Error: string;
    /// <summary>Wird beim Bilden eines Stands gerufen, wenn gesetzt.</summary>
    Building: TProc;
    Lines: TStringList;
    constructor Create;
    destructor Destroy; override;
    function Hooks: TProjectFindingsHooks;
  end;

  [TestFixture]
  TProjectFindingsTests = class
  private
    FFolder: string;
    FServer: TFakeServer;
    /// <summary>Zahl der ganzen Prüfungen.</summary>
    FRuns: Integer;
    /// <summary>Wird während der Prüfung gerufen, wenn gesetzt.</summary>
    FDuring: TProc;
    function NewStore: IProjectFindingsCache;
    /// <summary>Prüft die Datei AFileName mit dem Inhalt AText über AStore; Ergebnis: ihr Befundtext.</summary>
    function Check(const AStore: IProjectFindingsCache; const AFileName, AText: string): string;
    /// <summary>Prüft zwei Dateien und ruft AAction während des ersten Aufbaus, der danach mit AError scheitert ('' =
    /// gelingt); Ergebnis: Zahl der Aufbauten.</summary>
    function BuildsWithInterruption(const AStore: IProjectFindingsCache; const AAction: TProc;
      const AError: string): Integer;
    /// <summary>Ganzer Lauf über eine Datei mit dem Inhalt AText in einem neuen Prozess; Ergebnis: Zahl der ganzen
    /// Prüfungen.</summary>
    function RunOnce(const AText: string): Integer;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure NextProcessTakesFindings;
    [Test]
    procedure ChangedFileIsCheckedAgain;
    [Test]
    procedure OtherRunKeyIsCheckedAgain;
    [Test]
    procedure WithoutLockNothingIsWritten;
    /// <summary>Ein Prozess ohne die Sperre übernimmt die Befunde seines vorigen Laufs aus dem Speicher; Close gibt sie
    /// frei.</summary>
    [Test]
    procedure WithoutLockTheProcessKeepsFindings;
    /// <summary>Wer schreiben darf, liest den nächsten Lauf aus der Datei: Fehlt sie, prüft er alles.</summary>
    [Test]
    procedure WithLockTheNextRunReadsTheFile;
    [Test]
    procedure WithoutIndexNothingIsKept;
    [Test]
    procedure WithoutCacheFileEverythingIsChecked;
    [Test]
    procedure ProjectChangeDuringCheckIsNotKept;
    [Test]
    procedure FileNewerThanIndexIsNotKept;
    [Test]
    procedure LoadedLibraryKeepsState;
    [Test]
    procedure ForgetChecksEverythingOnce;
    [Test]
    procedure FailedBuildChecksWithoutCache;
    [Test]
    procedure InvalidateDropsState;
    [Test]
    procedure OlderRunDoesNotEndNewerOne;
    [Test]
    procedure CloseWritesInterruptedRun;
    /// <summary>Am Ende des Laufs verlassen Dateien, die es nicht mehr gibt, den Cache.</summary>
    [Test]
    procedure DeletedFileLeavesTheCache;
    [Test]
    procedure BuildsOncePerRun;
    [Test]
    procedure AfterRunFilesAreCheckedWithoutCache;
    /// <summary>Beim Beenden endet ein Aufbau, der gerade läuft, ohne Meldung und ohne Datei.</summary>
    [Test]
    procedure CancelStopsBuild;
    /// <summary>Nach dem Beenden beginnt kein Aufbau mehr.</summary>
    [Test]
    procedure CancelPreventsBuild;
    /// <summary>Beim Beenden kann eine laufende Prüfung schon ohne Defines und Includes rechnen: Was nach Cancel fertig
    /// wird, kommt nicht in den Cache, frühere Befunde schon.</summary>
    [Test]
    procedure CancelDuringCheckIsNotKept;
    /// <summary>Beginnt ein neuer Lauf, während der alte den Stand bildet, bildet der neue ihn vor seiner ersten Datei
    /// selbst; die Pause nach dem alten Aufbau gilt für ihn nicht.</summary>
    [Test]
    procedure RestartDuringBuildBuildsAgain;
    /// <summary>Dasselbe, wenn der alte Aufbau scheitert.</summary>
    [Test]
    procedure RestartDuringFailedBuildBuildsAgain;
    /// <summary>Invalidate während des Aufbaus ist kein neuer Lauf: Die Pause gilt.</summary>
    [Test]
    procedure InvalidateDuringBuildKeepsThePause;
    /// <summary>Melden sich zwei Starts in falscher Reihenfolge, beendet das Ende des jüngeren den Lauf.</summary>
    [Test]
    procedure LateStartOfOlderRunKeepsNewerOne;
  end;

implementation

uses
  System.IOUtils,
  System.StrUtils,
  Atlas.Common.Checks.Contract,
  Atlas.Common.Checks.FindingsCache,
  Atlas.Common.Findings.Contract,
  Core.FindingsCache;

const
  cUnit = '/projekt/U.pas';
  cText = 'unit U;';

type
  /// <summary>Stand aus festem Laufschlüssel; Schlüssel einer Datei ist ihr Text.</summary>
  TFakeState = class(TInterfacedObject, ICoreFindingsState)
  private
    FRunKey: string;
    FUnits: string;
    FIndexed: string;
  public
    constructor Create(AServer: TFakeServer);
    function RunKey: string;
    function StateOf(const AFileName, AText: string): TFindingsCacheState;
    function Covers(const AFileName, AText: string): Boolean;
  end;

constructor TFakeState.Create(AServer: TFakeServer);
begin
  inherited Create;
  FRunKey := AServer.RunKey;
  FUnits := AServer.Units;
  FIndexed := AServer.Indexed;
end;

function TFakeState.RunKey: string;
begin
  Result := FRunKey;
end;

function TFakeState.StateOf(const AFileName, AText: string): TFindingsCacheState;
begin
  Result := Default(TFindingsCacheState);
  Result.Key := AText + '.hull';
  Result.Project := FUnits;
  Result.Declarations := FUnits;
end;

function TFakeState.Covers(const AFileName, AText: string): Boolean;
begin
  Result := (FIndexed = '') or (FIndexed = AText);
end;

{ TFakeServer }

constructor TFakeServer.Create;
begin
  inherited Create;
  Lines := TStringList.Create;
  Units := 'a';
  RunKey := 'r';
  Generation := 1;
  Writes := True;
end;

destructor TFakeServer.Destroy;
begin
  Lines.Free;
  inherited Destroy;
end;

function TFakeServer.Hooks: TProjectFindingsHooks;
begin
  Result := Default(TProjectFindingsHooks);
  Result.Stamp :=
    function: string
    begin
      Result := '';
      if Generation > 0 then
      begin
        Result := Units + '|' + IntToStr(Generation);
      end;
    end;
  Result.Fingerprint :=
    function: string
    begin
      Result := Units;
    end;
  Result.Build :=
    function(const ACancelled: TFunc<Boolean>): ICoreFindingsState
    begin
      Inc(Builds);
      if Error <> '' then
      begin
        raise EInvalidOpException.Create(Error);
      end;
      if Assigned(Building) then
      begin
        Building();
      end;
      if ACancelled() then
      begin
        raise EAbort.Create('beendet');
      end;
      Result := TFakeState.Create(Self);
    end;
  Result.CacheFile :=
    function(out AWrites: Boolean): string
    begin
      AWrites := Writes;
      Result := FileName;
    end;
  Result.Log :=
    procedure(const AMessage: string)
    begin
      Lines.Add(AMessage);
    end;
end;

{ TProjectFindingsTests }

procedure TProjectFindingsTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-ProjectFindings-' + Copy(TGUID.NewGuid.ToString, 2, 8));
  ForceDirectories(FFolder);
  FServer := TFakeServer.Create;
  FServer.FileName := TPath.Combine(FFolder, 'cache.atlasidx');
  FRuns := 0;
end;

procedure TProjectFindingsTests.TearDown;
begin
  FDuring := nil;
  FServer.Free;
  TDirectory.Delete(FFolder, True);
  FFolder := '';
end;

function TProjectFindingsTests.NewStore: IProjectFindingsCache;
begin
  Result := TProjectFindingsCache.Create(FServer.Hooks);
end;

function TProjectFindingsTests.Check(const AStore: IProjectFindingsCache; const AFileName, AText: string): string;
var
  mFindings: TArray<TRuleFinding>;
  mRun: TFindingsRun;
begin
  mRun :=
    function(AHit: TFindingsCacheHit): TArray<TRuleFinding>
    begin
      SetLength(Result, 1);
      Result[0] := Default(TRuleFinding);
      Result[0].RuleId := 'regel';
      Result[0].Message := AText;
      if AHit = TFindingsCacheHit.None then
      begin
        Inc(FRuns);
      end;
      if Assigned(FDuring) then
      begin
        FDuring();
      end;
    end;
  AStore.Prepare;
  mFindings := AStore.Obtain(AFileName, AText, mRun);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Result := mFindings[0].Message;
end;

function TProjectFindingsTests.RunOnce(const AText: string): Integer;
var
  mStore: IProjectFindingsCache;
begin
  FRuns := 0;
  mStore := NewStore;
  mStore.BeginRun(1);
  Assert.AreEqual(AText, Check(mStore, cUnit, AText));
  mStore.EndRun(1);
  Result := FRuns;
end;

function TProjectFindingsTests.BuildsWithInterruption(const AStore: IProjectFindingsCache; const AAction: TProc;
  const AError: string): Integer;
begin
  FServer.Building :=
    procedure
    begin
      if FServer.Builds = 1 then
      begin
        // Die Pause nach dem Aufbau ist ein Vielfaches seiner Dauer; sie muss die Prüfungen danach überdauern.
        TThread.Sleep(200);
        AAction();
        if AError <> '' then
        begin
          raise EInvalidOpException.Create(AError);
        end;
      end;
    end;
  try
    AStore.BeginRun(1);
    Check(AStore, cUnit, cText);
    Check(AStore, '/projekt/V.pas', cText);
  finally
    // Die Methode hält den Speicher fest.
    FServer.Building := nil;
  end;
  Result := FServer.Builds;
end;

procedure TProjectFindingsTests.NextProcessTakesFindings;
begin
  Assert.AreEqual(1, RunOnce(cText));
  Assert.IsTrue(TFile.Exists(FServer.FileName));
  Assert.AreEqual(0, RunOnce(cText));
end;

procedure TProjectFindingsTests.ChangedFileIsCheckedAgain;
begin
  RunOnce(cText);
  Assert.AreEqual(1, RunOnce('unit U; // neu'));
end;

procedure TProjectFindingsTests.OtherRunKeyIsCheckedAgain;
begin
  RunOnce(cText);
  FServer.RunKey := 'andere Einstellungen';
  Assert.AreEqual(1, RunOnce(cText));
end;

procedure TProjectFindingsTests.WithoutLockNothingIsWritten;
begin
  FServer.Writes := False;
  RunOnce(cText);
  Assert.IsFalse(TFile.Exists(FServer.FileName));
end;

procedure TProjectFindingsTests.WithoutLockTheProcessKeepsFindings;
var
  mStore: IProjectFindingsCache;
begin
  FServer.Writes := False;
  mStore := NewStore;
  mStore.BeginRun(1);
  Check(mStore, cUnit, cText);
  mStore.EndRun(1);
  mStore.BeginRun(2);
  Check(mStore, cUnit, cText);
  Assert.AreEqual(1, FRuns, 'zweiter Lauf im selben Prozess');
  Check(mStore, cUnit, 'unit U; // neu');
  Assert.AreEqual(2, FRuns, 'geänderte Datei');
  mStore.EndRun(2);
  mStore.Close;
  Assert.IsFalse(TFile.Exists(FServer.FileName));
end;

procedure TProjectFindingsTests.WithLockTheNextRunReadsTheFile;
var
  mStore: IProjectFindingsCache;
begin
  mStore := NewStore;
  mStore.BeginRun(1);
  Check(mStore, cUnit, cText);
  mStore.EndRun(1);
  mStore.BeginRun(2);
  Check(mStore, cUnit, cText);
  mStore.EndRun(2);
  Assert.AreEqual(1, FRuns, 'aus der Datei');
  TFile.Delete(FServer.FileName);
  mStore.BeginRun(3);
  Check(mStore, cUnit, cText);
  mStore.EndRun(3);
  Assert.AreEqual(2, FRuns, 'ohne Datei');
end;

procedure TProjectFindingsTests.WithoutIndexNothingIsKept;
begin
  FServer.Generation := 0;
  Assert.AreEqual(1, RunOnce(cText));
  Assert.AreEqual(0, FServer.Builds);
  Assert.IsFalse(TFile.Exists(FServer.FileName));
end;

procedure TProjectFindingsTests.WithoutCacheFileEverythingIsChecked;
begin
  FServer.FileName := '';
  Assert.AreEqual(1, RunOnce(cText));
  Assert.AreEqual(1, RunOnce(cText));
  Assert.AreEqual(0, FServer.Builds, 'Ohne Datei lohnt der Stand nicht');
end;

procedure TProjectFindingsTests.ProjectChangeDuringCheckIsNotKept;
begin
  FDuring :=
    procedure
    begin
      FServer.Units := 'b';
    end;
  RunOnce(cText);
  FDuring := nil;
  FServer.Units := 'a';
  Assert.AreEqual(1, RunOnce(cText));
end;

procedure TProjectFindingsTests.FileNewerThanIndexIsNotKept;
begin
  FServer.Indexed := 'alter Stand';
  RunOnce(cText);
  FServer.Indexed := '';
  Assert.AreEqual(1, RunOnce(cText));
end;

procedure TProjectFindingsTests.LoadedLibraryKeepsState;
var
  mStore: IProjectFindingsCache;
begin
  mStore := NewStore;
  mStore.BeginRun(1);
  Check(mStore, cUnit, cText);
  // Der Index hat eine Bibliotheks-Unit nachgeladen: neuer Stand des Index, dieselben Projekt-Units.
  Inc(FServer.Generation);
  Check(mStore, cUnit, cText);
  mStore.EndRun(1);
  Assert.AreEqual(1, FRuns);
  Assert.AreEqual(1, FServer.Builds);
end;

procedure TProjectFindingsTests.ForgetChecksEverythingOnce;
var
  mStore: IProjectFindingsCache;
begin
  RunOnce(cText);
  FRuns := 0;
  mStore := NewStore;
  mStore.Forget;
  mStore.BeginRun(1);
  Check(mStore, cUnit, cText);
  mStore.EndRun(1);
  Assert.AreEqual(1, FRuns, 'neu prüfen');
  mStore.BeginRun(2);
  Check(mStore, cUnit, cText);
  mStore.EndRun(2);
  Assert.AreEqual(1, FRuns, 'der Lauf danach nimmt den Cache wieder');
end;

procedure TProjectFindingsTests.FailedBuildChecksWithoutCache;
var
  mStore: IProjectFindingsCache;
begin
  FServer.Error := 'kein Zugriff';
  mStore := NewStore;
  mStore.BeginRun(1);
  Assert.AreEqual(cText, Check(mStore, cUnit, cText));
  Assert.AreEqual(cText, Check(mStore, cUnit, cText));
  mStore.EndRun(1);
  Assert.AreEqual(2, FRuns);
  Assert.AreEqual(1, FServer.Builds, 'Im selben Lauf nicht noch einmal');
  Assert.AreEqual(1, FServer.Lines.Count);
  Assert.Contains(FServer.Lines[0], 'kein Zugriff');
end;

procedure TProjectFindingsTests.InvalidateDropsState;
var
  mStore: IProjectFindingsCache;
  mRun: TFindingsRun;
begin
  mStore := NewStore;
  mStore.BeginRun(1);
  Check(mStore, cUnit, cText);
  mStore.Invalidate;
  mRun :=
    function(AHit: TFindingsCacheHit): TArray<TRuleFinding>
    begin
      Result := nil;
      Inc(FRuns);
    end;
  mStore.Obtain(cUnit, cText, mRun);
  Assert.AreEqual(2, FRuns);
end;

procedure TProjectFindingsTests.OlderRunDoesNotEndNewerOne;
var
  mStore: IProjectFindingsCache;
begin
  mStore := NewStore;
  mStore.BeginRun(1);
  mStore.BeginRun(2);
  Check(mStore, cUnit, cText);
  mStore.EndRun(1);
  Assert.IsFalse(TFile.Exists(FServer.FileName));
  Check(mStore, cUnit, cText);
  Assert.AreEqual(1, FRuns, 'Der neuere Lauf behält seine Einträge');
  mStore.EndRun(2);
  Assert.IsTrue(TFile.Exists(FServer.FileName));
end;

procedure TProjectFindingsTests.DeletedFileLeavesTheCache;
var
  mStore: IProjectFindingsCache;
  mOld, mKept: string;
begin
  mOld := TPath.Combine(FFolder, 'Alt.pas');
  mKept := TPath.Combine(FFolder, 'Bleibt.pas');
  TFile.WriteAllText(mOld, cText);
  TFile.WriteAllText(mKept, cText);
  mStore := NewStore;
  mStore.BeginRun(1);
  Check(mStore, mOld, cText);
  Check(mStore, mKept, cText);
  mStore.EndRun(1);
  TFile.Delete(mOld);
  mStore := NewStore;
  mStore.BeginRun(1);
  Check(mStore, mKept, cText);
  mStore.EndRun(1);
  Assert.IsFalse(ContainsText(TFile.ReadAllText(FServer.FileName, TEncoding.UTF8), 'alt.pas'));
  Assert.IsTrue(ContainsText(TFile.ReadAllText(FServer.FileName, TEncoding.UTF8), 'bleibt.pas'));
end;

procedure TProjectFindingsTests.CloseWritesInterruptedRun;
var
  mStore: IProjectFindingsCache;
begin
  mStore := NewStore;
  mStore.BeginRun(1);
  Check(mStore, cUnit, cText);
  mStore.Close;
  Assert.AreEqual(0, RunOnce(cText));
end;

procedure TProjectFindingsTests.BuildsOncePerRun;
var
  mStore: IProjectFindingsCache;
begin
  mStore := NewStore;
  mStore.BeginRun(1);
  Check(mStore, cUnit, cText);
  Check(mStore, '/projekt/V.pas', cText);
  Assert.AreEqual(1, FServer.Builds);
  mStore.BeginRun(2);
  Check(mStore, cUnit, cText);
  Assert.AreEqual(2, FServer.Builds);
  Assert.AreEqual(2, FRuns, 'Ein neuer Lauf behält, was der unterbrochene geprüft hat');
end;

procedure TProjectFindingsTests.AfterRunFilesAreCheckedWithoutCache;
var
  mStore: IProjectFindingsCache;
begin
  mStore := NewStore;
  mStore.BeginRun(1);
  Check(mStore, cUnit, cText);
  mStore.EndRun(1);
  Check(mStore, cUnit, cText);
  Assert.AreEqual(2, FRuns);
  Assert.AreEqual(1, FServer.Builds);
end;

procedure TProjectFindingsTests.CancelStopsBuild;
var
  mStore: IProjectFindingsCache;
begin
  mStore := NewStore;
  FServer.Building :=
    procedure
    begin
      mStore.Cancel;
    end;
  try
    mStore.BeginRun(1);
    Check(mStore, cUnit, cText);
    Check(mStore, cUnit, cText);
    mStore.EndRun(1);
  finally
    // Die Methode hält den Speicher fest.
    FServer.Building := nil;
  end;
  Assert.AreEqual(1, FServer.Builds);
  Assert.AreEqual(2, FRuns);
  Assert.AreEqual(0, FServer.Lines.Count, 'keine Meldung');
  Assert.IsFalse(TFile.Exists(FServer.FileName));
end;

procedure TProjectFindingsTests.LateStartOfOlderRunKeepsNewerOne;
var
  mStore: IProjectFindingsCache;
begin
  mStore := NewStore;
  mStore.BeginRun(2);
  mStore.BeginRun(1);
  Check(mStore, cUnit, cText);
  mStore.EndRun(1);
  Assert.IsFalse(TFile.Exists(FServer.FileName), 'der jüngere läuft noch');
  mStore.EndRun(2);
  Assert.IsTrue(TFile.Exists(FServer.FileName));
end;

procedure TProjectFindingsTests.CancelPreventsBuild;
var
  mStore: IProjectFindingsCache;
begin
  mStore := NewStore;
  mStore.BeginRun(1);
  mStore.Cancel;
  Check(mStore, cUnit, cText);
  Assert.AreEqual(0, FServer.Builds);
  Assert.AreEqual(1, FRuns);
  Assert.AreEqual(0, FServer.Lines.Count);
end;

procedure TProjectFindingsTests.CancelDuringCheckIsNotKept;
const
  cEarlier = '/projekt/V.pas';
var
  mStore: IProjectFindingsCache;
begin
  mStore := NewStore;
  mStore.BeginRun(1);
  Check(mStore, cEarlier, cText);
  FDuring :=
    procedure
    begin
      mStore.Cancel;
    end;
  try
    Check(mStore, cUnit, cText);
  finally
    // Die Methode hält den Speicher fest.
    FDuring := nil;
  end;
  mStore.Close;
  FRuns := 0;
  mStore := NewStore;
  mStore.BeginRun(1);
  Check(mStore, cEarlier, cText);
  Assert.AreEqual(0, FRuns, 'vor dem Beenden geprüft');
  Check(mStore, cUnit, cText);
  Assert.AreEqual(1, FRuns, 'nach Cancel fertig geworden');
end;

procedure TProjectFindingsTests.RestartDuringBuildBuildsAgain;
var
  mStore: IProjectFindingsCache;
begin
  mStore := NewStore;
  Assert.AreEqual(2, BuildsWithInterruption(mStore,
    procedure
    begin
      mStore.BeginRun(2);
    end, ''));
  mStore.EndRun(2);
  Assert.IsTrue(TFile.Exists(FServer.FileName), 'Datei des neuen Laufs');
end;

procedure TProjectFindingsTests.RestartDuringFailedBuildBuildsAgain;
var
  mStore: IProjectFindingsCache;
begin
  mStore := NewStore;
  Assert.AreEqual(2, BuildsWithInterruption(mStore,
    procedure
    begin
      mStore.BeginRun(2);
    end, 'kein Zugriff'));
  mStore.EndRun(2);
  Assert.IsTrue(TFile.Exists(FServer.FileName), 'Datei des neuen Laufs');
end;

procedure TProjectFindingsTests.InvalidateDuringBuildKeepsThePause;
var
  mStore: IProjectFindingsCache;
begin
  mStore := NewStore;
  Assert.AreEqual(1, BuildsWithInterruption(mStore,
    procedure
    begin
      mStore.Invalidate;
    end, ''));
  mStore.Close;
end;

initialization
  TDUnitX.RegisterTestFixture(TProjectFindingsTests);

end.
