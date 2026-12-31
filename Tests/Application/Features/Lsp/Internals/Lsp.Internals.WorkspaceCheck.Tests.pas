unit Lsp.Internals.WorkspaceCheck.Tests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLspWorkspaceCheckTests = class
  public
    [Test]
    procedure RunHasBeginAndEnd;
    [Test]
    procedure NothingRunsBeforeWant;
    [Test]
    procedure UnchangedFilesKeepTheirIds;
    [Test]
    procedure ForcedStartChecksAll;
    [Test]
    procedure AffectedChecksFileAndDependents;
    [Test]
    procedure ChangedStampIsCheckedAgain;
    [Test]
    procedure PauseHoldsRun;
    [Test]
    procedure PauseLimitIsSafetyNet;
    [Test]
    procedure IndexBuildHoldsRun;
    [Test]
    procedure TypingInterruptsAndRequeues;
    [Test]
    procedure ForegroundDefersNextFile;
    /// <summary>Hintergrundanfragen (atlas/coveredBy) warten, bis die Vordergrundprüfung endet; höchstens bis zur
    /// Frist oder bis zum Abbruch.</summary>
    [Test]
    procedure BackgroundWaitsForForeground;
    [Test]
    procedure SlowFileFinishesAtEnd;
    [Test]
    procedure FailingFileIsSkipped;
    /// <summary>Wirft das Lesen einer gesperrten Datei, prüft der Thread die übrigen trotzdem (#4578).</summary>
    [Test]
    procedure UnreadableFileDoesNotStopTheRun;
    [Test]
    procedure OpenFilesAreLeftToEditor;
    [Test]
    procedure RemovedFilesDropReports;
    [Test]
    procedure RunAsJson;
    [Test]
    procedure DependentsOfFindsUsesAndIncludes;
    /// <summary>Befund-Cache (#3957): Beginn vor der ersten Datei, Ende mit der Nummer desselben Laufs.</summary>
    [Test]
    procedure RunEventsFrameTheFiles;
    /// <summary>Einzelne Dateien (Affected) sind kein ganzer Lauf: kein Beginn.</summary>
    [Test]
    procedure AffectedFilesStartNoRun;
    /// <summary>#1356: Zeitprofil des Laufs; eine Unit mit zwei Versuchen zählt mit beiden.</summary>
    [Test]
    procedure ProfileListsSlowestUnits;
    /// <summary>#1356: wartende Dateien und älteste Wartezeit für das Fenster „Atlas-Server“.</summary>
    [Test]
    procedure QueueCountsWaitingFiles;
    /// <summary>#2952: Ein Thread ist der Standard; nie zwei Dateien zugleich.</summary>
    [Test]
    procedure OneThreadByDefault;
    /// <summary>#2952: Mit mehreren Threads laufen mehrere Dateien zugleich.</summary>
    [Test]
    procedure ThreadsCheckFilesAtTheSameTime;
    /// <summary>#2952: Die Einstellung 0 heißt automatisch, große Werte werden gekappt.</summary>
    [Test]
    procedure ThreadsSettingIsResolved;
    /// <summary>#2952: Der Lauf endet erst mit der letzten Datei aller Threads, und nur einmal.</summary>
    [Test]
    procedure RunEndsWithTheLastThread;
    /// <summary>#2952: Tippen unterbricht die Dateien aller Threads.</summary>
    [Test]
    procedure TypingInterruptsAllRunningFiles;
    /// <summary>#2952: Eine Datei, die neu eingestellt wird, während sie läuft, wartet auf das Ende der laufenden
    /// Prüfung; sonst überschriebe die ältere Prüfung die neuere.</summary>
    [Test]
    procedure SameFileIsNotCheckedTwiceAtOnce;
    /// <summary>#2952: Die Zahl der Threads lässt sich zur Laufzeit senken und wieder erhöhen.</summary>
    [Test]
    procedure ThreadsFollowTheSetting;
    /// <summary>#2952: Eine Datei, die den Abbruch erst spät fragt, sieht ihn auch dann, wenn ein anderer Thread
    /// inzwischen eine neue Datei begonnen hat.</summary>
    [Test]
    procedure LateFileStillSeesTheInterrupt;
    /// <summary>Stop wartet auf die laufende Datei; danach beginnt keine mehr.</summary>
    [Test]
    procedure StopWaitsAndStartsNothing;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.SyncObjs,
  System.Diagnostics,
  System.Generics.Collections,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Index.Contract,
  Atlas.Common.Checks.OrderedRun,
  Atlas.Tests.Wait,
  Lsp.Internals.WorkspaceCheck,
  Lsp.Contract.Diagnostics,
  Atlas.Common.Diagnostics.CheckProfile;

const
  cFileA = 'C:\P\A.pas';
  cFileB = 'C:\P\B.pas';
  cFileC = 'C:\P\C.pas';
  cIdleMs = 5000;

type
  /// <summary>Projektprüfung mit drei Dateien; Diagnose meldet je Datei einen Befund mit ihrer Uri.</summary>
  TFixture = class
  public
    Check: TLspWorkspaceCheck;
    Files: TArray<string>;
    Stamp: Int64;
    // Datei -> Verhalten: '' normal, 'slow' bis Abbruch bzw. 300 ms, 'fail' Ausnahme.
    Behavior: TDictionary<string, string>;
    Open: string;
    /// <summary>Datei, deren Lesen scheitert.</summary>
    Locked: string;
    Order: TStringList;
    Lines: TStringList;
    Lock: TObject;
    // #2952: Zähler der Prüfungen, die gerade laufen (unter Lock).
    Active: TDictionary<string, Integer>;
    Concurrent: Integer;
    MaxConcurrent: Integer;
    Starts: Integer;
    Overlap: Boolean;
    constructor Create;
    destructor Destroy; override;
    function Diagnose(const ADocument: ITextDocument; const ACancellation: IJsonRpcCancellationToken): TJSONArray;
    /// <summary>Verhalten der Datei: 'slow' bis Abbruch bzw. 300 ms, 'meet' bis drei Prüfungen zugleich laufen,
    /// 'work' 60 ms, 'stubborn' 400 ms ohne Abbruch zu fragen (dann einmal).</summary>
    procedure Behave(const AKind: string; const ACancellation: IJsonRpcCancellationToken);
    /// <summary>Meldet den Beginn einer Prüfung von AFileName.</summary>
    procedure Enter(const AFileName: string);
    procedure Leave(const AFileName: string);
    /// <summary>Wartet, bis AWanted Prüfungen zugleich laufen, höchstens zwei Sekunden (unter der Frist je Datei).
    /// </summary>
    procedure Meet(AWanted: Integer; const ACancellation: IJsonRpcCancellationToken);
    /// <summary>Alle Dateien verhalten sich wie AKind.</summary>
    procedure SetAll(const AKind: string);
    function Started: Integer;
    function Peak: Integer;
    /// <summary>True, wenn AFileName gerade geprüft wird.</summary>
    function IsActive(const AFileName: string): Boolean;
    function Count(const AText: string): Integer;
    function Collect: TJSONArray;
    function Ids: TDictionary<string, string>;
    function Logged: string;
    /// <summary>Hängt AText an die Meldungen (unter Lock).</summary>
    procedure Note(const AText: string);
    /// <summary>Schreibt Beginn und Ende der Läufe und jede Datei in die Meldungen.</summary>
    procedure NoteRuns;
  end;

{ TFixture }

constructor TFixture.Create;
var
  mSelf: TFixture;
begin
  inherited Create;
  mSelf := Self;
  Files := TArray<string>.Create(cFileA, cFileB, cFileC);
  Stamp := 42;
  Behavior := TDictionary<string, string>.Create;
  Order := TStringList.Create;
  Lines := TStringList.Create;
  Lock := TObject.Create;
  Active := TDictionary<string, Integer>.Create;
  Check := TLspWorkspaceCheck.Create(
    function: TArray<string>
    begin
      Result := mSelf.Files;
    end,
    function(const AFileName: string; out AStamp: Int64): Boolean
    begin
      AStamp := mSelf.Stamp;
      Result := True;
    end,
    function(const AFileName: string; out AText: string): Boolean
    begin
      if SameText(AFileName, mSelf.Locked) then
      begin
        raise EFOpenError.CreateFmt('gesperrt', []);
      end;
      AText := 'unit X; interface implementation end.';
      Result := True;
    end,
    function(const AUri: string): Boolean
    begin
      Result := (mSelf.Open <> '') and (AUri = TDocumentUris.FromPath(mSelf.Open));
    end,
    function(const ADocument: ITextDocument; const ACancellation: IJsonRpcCancellationToken): TJSONArray
    begin
      Result := mSelf.Diagnose(ADocument, ACancellation);
    end);
  Check.OnLog :=
    procedure(const AMessage: string)
    begin
      TMonitor.Enter(mSelf.Lock);
      try
        mSelf.Lines.Add(AMessage);
      finally
        TMonitor.Exit(mSelf.Lock);
      end;
    end;
  Check.FileLabel :=
    function(const AFileName: string): string
    begin
      Result := 'unit#' + ChangeFileExt(ExtractFileName(AFileName), '');
    end;
end;

destructor TFixture.Destroy;
begin
  Check.Free;
  Active.Free;
  Lock.Free;
  Lines.Free;
  Order.Free;
  Behavior.Free;
  Files := nil;
  inherited;
end;

function TFixture.Diagnose(const ADocument: ITextDocument;
  const ACancellation: IJsonRpcCancellationToken): TJSONArray;
var
  mFileName, mKind: string;
  mPair: TPair<string, string>;
begin
  // Laufwerksbuchstaben kommen aus der Uri klein zurück.
  mFileName := TDocumentUris.ToPath(ADocument.Uri);
  mKind := '';
  for mPair in Behavior do
  begin
    if SameText(mPair.Key, mFileName) then
    begin
      mKind := mPair.Value;
    end;
  end;
  Enter(mFileName);
  try
    if mKind = 'fail' then
    begin
      raise EArgumentException.Create('Unit kaputt');
    end;
    Behave(mKind, ACancellation);
    TMonitor.Enter(Lock);
    try
      Order.Add(ExtractFileName(mFileName));
    finally
      TMonitor.Exit(Lock);
    end;
  finally
    Leave(mFileName);
  end;
  Result := TJSONArray.Create;
  Result.AddElement(TJSONObject.Create.AddPair('message', ADocument.Uri));
end;

procedure TFixture.Behave(const AKind: string; const ACancellation: IJsonRpcCancellationToken);
var
  mClock: TStopwatch;
begin
  if AKind = 'slow' then
  begin
    mClock := TStopwatch.StartNew;
    while mClock.ElapsedMilliseconds < 300 do
    begin
      ACancellation.ThrowIfCancellationRequested;
      Sleep(5);
    end;
  end
  else if AKind = 'meet' then
  begin
    Meet(3, ACancellation);
  end
  else if AKind = 'work' then
  begin
    // lsp-ignore: dunitx-fixed-sleep -- die Arbeit einer Datei dauert
    Sleep(60);
  end
  else if AKind = 'stubborn' then
  begin
    // Rechnet, ohne die Unterbrechung zu fragen; erst am Ende zeigt sich, ob sie anlag.
    // lsp-ignore: dunitx-fixed-sleep -- die Arbeit einer Datei dauert
    Sleep(400);
    ACancellation.ThrowIfCancellationRequested;
  end;
end;

procedure TFixture.Enter(const AFileName: string);
var
  mKey: string;
  mOthers: Integer;
begin
  mKey := LowerCase(AFileName);
  TMonitor.Enter(Lock);
  try
    Inc(Starts);
    Inc(Concurrent);
    if Concurrent > MaxConcurrent then
    begin
      MaxConcurrent := Concurrent;
    end;
    // Dieselbe Datei zweimal zugleich: die ältere Prüfung könnte die neuere überschreiben.
    if Active.TryGetValue(mKey, mOthers) and (mOthers > 0) then
    begin
      Overlap := True;
    end;
    Active.AddOrSetValue(mKey, 1);
  finally
    TMonitor.Exit(Lock);
  end;
end;

procedure TFixture.Leave(const AFileName: string);
begin
  TMonitor.Enter(Lock);
  try
    Dec(Concurrent);
    Active.AddOrSetValue(LowerCase(AFileName), 0);
  finally
    TMonitor.Exit(Lock);
  end;
end;

procedure TFixture.Meet(AWanted: Integer; const ACancellation: IJsonRpcCancellationToken);
var
  mClock: TStopwatch;
begin
  mClock := TStopwatch.StartNew;
  while (Peak < AWanted) and (mClock.ElapsedMilliseconds < 2000) do
  begin
    ACancellation.ThrowIfCancellationRequested;
    Sleep(2);
  end;
end;

procedure TFixture.SetAll(const AKind: string);
var
  mFileName: string;
begin
  for mFileName in Files do
  begin
    Behavior.AddOrSetValue(mFileName, AKind);
  end;
end;

function TFixture.Started: Integer;
begin
  TMonitor.Enter(Lock);
  try
    Result := Starts;
  finally
    TMonitor.Exit(Lock);
  end;
end;

function TFixture.Peak: Integer;
begin
  TMonitor.Enter(Lock);
  try
    Result := MaxConcurrent;
  finally
    TMonitor.Exit(Lock);
  end;
end;

function TFixture.IsActive(const AFileName: string): Boolean;
var
  mCount: Integer;
begin
  TMonitor.Enter(Lock);
  try
    Result := Active.TryGetValue(LowerCase(AFileName), mCount) and (mCount > 0);
  finally
    TMonitor.Exit(Lock);
  end;
end;

function TFixture.Count(const AText: string): Integer;
var
  mLine: string;
begin
  Result := 0;
  TMonitor.Enter(Lock);
  try
    for mLine in Lines do
    begin
      if mLine.Contains(AText) then
      begin
        Inc(Result);
      end;
    end;
  finally
    TMonitor.Exit(Lock);
  end;
end;

function TFixture.Collect: TJSONArray;
var
  mNone: TDictionary<string, string>;
begin
  mNone := TDictionary<string, string>.Create;
  try
    Result := Check.Collect(mNone, 100);
  finally
    mNone.Free;
  end;
end;

function TFixture.Ids: TDictionary<string, string>;
var
  mReports: TJSONArray;
  mReport: TJSONValue;
begin
  Result := TDictionary<string, string>.Create;
  mReports := Collect;
  try
    for mReport in mReports do
    begin
      Result.AddOrSetValue(mReport.GetValue<string>('uri'), mReport.GetValue<string>('resultId'));
    end;
  finally
    mReports.Free;
  end;
end;

function TFixture.Logged: string;
begin
  TMonitor.Enter(Lock);
  try
    Result := Lines.Text;
  finally
    TMonitor.Exit(Lock);
  end;
end;

procedure TFixture.Note(const AText: string);
begin
  TMonitor.Enter(Lock);
  try
    Lines.Add(AText);
  finally
    TMonitor.Exit(Lock);
  end;
end;

procedure TFixture.NoteRuns;
begin
  Check.OnLog := nil;
  Check.RunStarted :=
    procedure(ARun: Integer)
    begin
      Note('+' + IntToStr(ARun));
    end;
  Check.BeforeFile :=
    procedure
    begin
      Note('Datei');
    end;
  Check.RunFinished :=
    procedure(ARun: Integer)
    begin
      Note('-' + IntToStr(ARun));
    end;
end;

function UriOf(AReport: TJSONValue): string;
begin
  Result := AReport.GetValue<string>('uri');
end;

{ TLspWorkspaceCheckTests }

procedure TLspWorkspaceCheckTests.RunHasBeginAndEnd;
var
  mFixture: TFixture;
  mRun: TWorkspaceCheckRun;
  mReports: TJSONArray;
begin
  mFixture := TFixture.Create;
  try
    mFixture.Check.Want;
    Assert.IsTrue(mFixture.Check.WaitIdle(cIdleMs), 'Lauf endet');
    mRun := mFixture.Check.Run;
    Assert.IsFalse(mRun.Active);
    Assert.AreEqual(1, mRun.Serial);
    Assert.AreEqual(3, mRun.Done);
    Assert.AreEqual(3, mRun.Total);
    Assert.AreEqual(3, mFixture.Check.Computed);
    mReports := mFixture.Collect;
    try
      Assert.AreEqual(3, Integer(mReports.Count));
      Assert.AreEqual('full', mReports.Items[0].GetValue<string>('kind'));
      Assert.AreEqual(1, Integer(mReports.Items[0].GetValue<TJSONArray>('items').Count));
    finally
      mReports.Free;
    end;
    // Der Thread meldet das Ende nach dem Freigeben der Sperre: darauf warten, nicht darauf hoffen.
    Assert.IsTrue(TTestWait.Reached(
      function: Boolean
      begin
        Result := mFixture.Count('Projektprüfung fertig: 3 Units') = 1;
      end, 2000), 'Lauf meldet sein Ende');
    // Danach ruht die Prüfung.
    // lsp-ignore: dunitx-fixed-sleep -- Ruhephase: prüft, dass danach nichts mehr rechnet
    Sleep(200);
    Assert.AreEqual(3, mFixture.Check.Computed);
  finally
    mFixture.Free;
  end;
end;

procedure TLspWorkspaceCheckTests.NothingRunsBeforeWant;
var
  mFixture: TFixture;
begin
  // Ohne Projektprüfung im Client (keine Anfrage workspace/diagnostic) kostet sie nichts.
  mFixture := TFixture.Create;
  try
    mFixture.Check.Start(True);
    mFixture.Check.Affected(TArray<string>.Create(cFileA), True);
    // lsp-ignore: dunitx-fixed-sleep -- prüft, dass in dieser Zeit nichts geschieht
    Sleep(200);
    Assert.AreEqual(0, mFixture.Check.Computed);
    Assert.AreEqual(0, mFixture.Check.Run.Serial);
  finally
    mFixture.Free;
  end;
end;

procedure TLspWorkspaceCheckTests.UnchangedFilesKeepTheirIds;
var
  mFixture: TFixture;
  mIds: TDictionary<string, string>;
  mReports: TJSONArray;
begin
  mFixture := TFixture.Create;
  try
    mFixture.Check.Want;
    Assert.IsTrue(mFixture.Check.WaitIdle(cIdleMs));
    mIds := mFixture.Ids;
    try
      mFixture.Check.Start(False);
      Assert.IsTrue(mFixture.Check.WaitIdle(cIdleMs));
      Assert.AreEqual(3, mFixture.Check.Computed, 'unverändert: nicht neu geprüft');
      Assert.AreEqual(3, mFixture.Check.Run.Done, 'zählen trotzdem als erledigt');
      mReports := mFixture.Check.Collect(mIds, 100);
      try
        Assert.AreEqual(0, Integer(mReports.Count), 'nichts Neues');
      finally
        mReports.Free;
      end;
    finally
      mIds.Free;
    end;
  finally
    mFixture.Free;
  end;
end;

procedure TLspWorkspaceCheckTests.ForcedStartChecksAll;
var
  mFixture: TFixture;
  mIds: TDictionary<string, string>;
  mReports: TJSONArray;
begin
  mFixture := TFixture.Create;
  try
    mFixture.Check.Want;
    Assert.IsTrue(mFixture.Check.WaitIdle(cIdleMs));
    mIds := mFixture.Ids;
    try
      mFixture.Check.Start(True);
      Assert.IsTrue(mFixture.Check.WaitIdle(cIdleMs));
      Assert.AreEqual(6, mFixture.Check.Computed);
      Assert.AreEqual(2, mFixture.Check.Run.Serial, 'neuer Lauf');
      mReports := mFixture.Check.Collect(mIds, 100);
      try
        Assert.AreEqual(3, Integer(mReports.Count), 'neue Ids');
      finally
        mReports.Free;
      end;
    finally
      mIds.Free;
    end;
  finally
    mFixture.Free;
  end;
end;

procedure TLspWorkspaceCheckTests.AffectedChecksFileAndDependents;
var
  mFixture: TFixture;
  mIds: TDictionary<string, string>;
  mReports: TJSONArray;
  mUris: TStringList;
  mReport: TJSONValue;
begin
  mFixture := TFixture.Create;
  mUris := TStringList.Create;
  try
    mFixture.Check.Dependents :=
      function(const AFileName: string): TArray<string>
      begin
        Result := nil;
        // B hat A in uses; D gehört nicht zum Projekt.
        if SameText(AFileName, cFileA) then
        begin
          Result := TArray<string>.Create(cFileB, 'C:\Anderswo\D.pas');
        end;
      end;
    mFixture.Check.Want;
    Assert.IsTrue(mFixture.Check.WaitIdle(cIdleMs));
    mIds := mFixture.Ids;
    try
      mFixture.Check.Affected(TArray<string>.Create(cFileA), True);
      Assert.IsTrue(mFixture.Check.WaitIdle(cIdleMs));
      Assert.AreEqual(5, mFixture.Check.Computed, 'nur A und B');
      Assert.AreEqual(2, mFixture.Check.Run.Total);
      mReports := mFixture.Check.Collect(mIds, 100);
      try
        for mReport in mReports do
        begin
          mUris.Add(UriOf(mReport));
        end;
        mUris.Sort;
        Assert.AreEqual(2, Integer(mUris.Count));
        Assert.AreEqual(TDocumentUris.FromPath(cFileA), mUris[0]);
        Assert.AreEqual(TDocumentUris.FromPath(cFileB), mUris[1]);
      finally
        mReports.Free;
      end;
    finally
      mIds.Free;
    end;
    // Ohne Abhängige nur die Datei selbst (neue Compilermeldungen).
    mFixture.Check.Affected(TArray<string>.Create(cFileC), False);
    Assert.IsTrue(mFixture.Check.WaitIdle(cIdleMs));
    Assert.AreEqual(6, mFixture.Check.Computed);
  finally
    mUris.Free;
    mFixture.Free;
  end;
end;

procedure TLspWorkspaceCheckTests.ChangedStampIsCheckedAgain;
var
  mFixture: TFixture;
begin
  mFixture := TFixture.Create;
  try
    mFixture.Check.Want;
    Assert.IsTrue(mFixture.Check.WaitIdle(cIdleMs));
    mFixture.Stamp := 43;
    mFixture.Check.Start(False);
    Assert.IsTrue(mFixture.Check.WaitIdle(cIdleMs));
    Assert.AreEqual(6, mFixture.Check.Computed);
  finally
    mFixture.Free;
  end;
end;

procedure TLspWorkspaceCheckTests.PauseHoldsRun;
var
  mFixture: TFixture;
  mRun: TWorkspaceCheckRun;
begin
  mFixture := TFixture.Create;
  try
    mFixture.Check.Pause(TLspWorkspaceCheck.cPauseCompile, True);
    mFixture.Check.Want;
    // lsp-ignore: dunitx-fixed-sleep -- prüft, dass in dieser Zeit nichts geschieht
    Sleep(300);
    mRun := mFixture.Check.Run;
    Assert.AreEqual(0, mFixture.Check.Computed, 'nichts während des Kompilierens');
    Assert.IsTrue(mRun.Active);
    Assert.AreEqual(TLspWorkspaceCheck.cPauseCompile, mRun.Paused);
    mFixture.Check.Pause(TLspWorkspaceCheck.cPauseCompile, False);
    Assert.IsTrue(mFixture.Check.WaitIdle(cIdleMs));
    Assert.AreEqual(3, mFixture.Check.Computed);
    Assert.AreEqual('', mFixture.Check.Run.Paused);
  finally
    mFixture.Free;
  end;
end;

procedure TLspWorkspaceCheckTests.PauseLimitIsSafetyNet;
var
  mFixture: TFixture;
begin
  // Kommt das Ende des Kompilierens nie an, endet die Pause nach ihrer Frist.
  mFixture := TFixture.Create;
  try
    mFixture.Check.Pause(TLspWorkspaceCheck.cPauseCompile, True, 200);
    mFixture.Check.Want;
    Assert.IsTrue(mFixture.Check.WaitIdle(cIdleMs));
    Assert.AreEqual(3, mFixture.Check.Computed);
    Assert.Contains(mFixture.Logged, 'Sicherheitsnetz');
  finally
    mFixture.Free;
  end;
end;

procedure TLspWorkspaceCheckTests.IndexBuildHoldsRun;
var
  mFixture: TFixture;
  mBusy: Boolean;
begin
  // Während des Indexaufbaus wären die Befunde voller nicht gefundener Units (#647).
  mFixture := TFixture.Create;
  try
    mBusy := True;
    mFixture.Check.Busy :=
      function: Boolean
      begin
        Result := mBusy;
      end;
    mFixture.Check.Want;
    // lsp-ignore: dunitx-fixed-sleep -- prüft, dass in dieser Zeit nichts geschieht
    Sleep(300);
    Assert.AreEqual(0, mFixture.Check.Computed);
    Assert.AreEqual(TLspWorkspaceCheck.cPauseIndex, mFixture.Check.Run.Paused);
    mBusy := False;
    Assert.IsTrue(mFixture.Check.WaitIdle(cIdleMs));
    Assert.AreEqual(3, mFixture.Check.Computed);
  finally
    mFixture.Free;
  end;
end;

procedure TLspWorkspaceCheckTests.TypingInterruptsAndRequeues;
var
  mFixture: TFixture;
  mClock: TStopwatch;
begin
  mFixture := TFixture.Create;
  try
    mFixture.Behavior.Add(cFileA, 'slow');
    mFixture.Check.TypingQuietMs := 300;
    mFixture.Check.Want;
    // lsp-ignore: dunitx-fixed-sleep -- Zeitverlauf ist Teil der Prüfung: Abbruch mitten in der langsamen Datei
    Sleep(100);
    // Mitten in A: A bricht ab und kommt wieder vorn hin; erst nach der Ruhezeit geht es weiter.
    mClock := TStopwatch.StartNew;
    mFixture.Check.Typed;
    Assert.IsTrue(mFixture.Check.WaitIdle(cIdleMs));
    Assert.IsTrue(mClock.ElapsedMilliseconds >= 250, IntToStr(mClock.ElapsedMilliseconds));
    Assert.AreEqual(3, mFixture.Check.Computed, 'A nur einmal gezählt');
    Assert.AreEqual('A.pas', mFixture.Order[0], 'A bleibt vorn');
  finally
    mFixture.Free;
  end;
end;

procedure TLspWorkspaceCheckTests.ForegroundDefersNextFile;
var
  mFixture: TFixture;
begin
  mFixture := TFixture.Create;
  try
    mFixture.Check.EnterForeground;
    mFixture.Check.Want;
    // lsp-ignore: dunitx-fixed-sleep -- prüft, dass in dieser Zeit nichts geschieht
    Sleep(300);
    Assert.AreEqual(0, mFixture.Check.Computed, 'textDocument/diagnostic geht vor');
    Assert.AreEqual('', mFixture.Check.Run.Paused, 'keine Pause in der Statusleiste');
    mFixture.Check.LeaveForeground;
    Assert.IsTrue(mFixture.Check.WaitIdle(cIdleMs));
    Assert.AreEqual(3, mFixture.Check.Computed);
  finally
    mFixture.Free;
  end;
end;

procedure TLspWorkspaceCheckTests.BackgroundWaitsForForeground;
var
  mFixture: TFixture;
  mClock: TStopwatch;
  mCancelled: Boolean;
  mLeaver: TThread;
begin
  mFixture := TFixture.Create;
  try
    Assert.IsTrue(mFixture.Check.AwaitBackground(1000, nil), 'ohne Vordergrund sofort frei');
    mFixture.Check.EnterForeground;
    mClock := TStopwatch.StartNew;
    Assert.IsFalse(mFixture.Check.AwaitBackground(200, nil), 'Frist');
    Assert.IsTrue(mClock.ElapsedMilliseconds >= 200, IntToStr(mClock.ElapsedMilliseconds));
    mCancelled := True;
    Assert.IsFalse(mFixture.Check.AwaitBackground(5000,
      function: Boolean
      begin
        Result := mCancelled;
      end), 'Abbruch');
    mLeaver := TThread.CreateAnonymousThread(
      procedure
      begin
        Sleep(100);
        mFixture.Check.LeaveForeground;
      end);
    mLeaver.FreeOnTerminate := False;
    mLeaver.Start;
    try
      Assert.IsTrue(mFixture.Check.AwaitBackground(5000, nil), 'Ende der Vordergrundprüfung weckt');
    finally
      mLeaver.WaitFor;
      mLeaver.Free;
    end;
  finally
    mFixture.Free;
  end;
end;

procedure TLspWorkspaceCheckTests.SlowFileFinishesAtEnd;
var
  mFixture: TFixture;
  mReports: TJSONArray;
begin
  // Über der Frist (#1220): ans Ende der Schlange, dann ohne Frist zu Ende.
  mFixture := TFixture.Create;
  try
    mFixture.Behavior.Add(cFileA, 'slow');
    mFixture.Check.FileLimitMs := 50;
    mFixture.Check.Want;
    Assert.IsTrue(mFixture.Check.WaitIdle(cIdleMs));
    Assert.AreEqual(3, mFixture.Check.Computed);
    Assert.AreEqual(3, Integer(mFixture.Order.Count));
    Assert.AreEqual('A.pas', mFixture.Order[2], 'A zuletzt');
    Assert.AreEqual(3, mFixture.Check.Run.Done);
    mReports := mFixture.Collect;
    try
      Assert.AreEqual(3, Integer(mReports.Count));
    finally
      mReports.Free;
    end;
  finally
    mFixture.Free;
  end;
end;

procedure TLspWorkspaceCheckTests.FailingFileIsSkipped;
var
  mFixture: TFixture;
  mReports: TJSONArray;
  mReport: TJSONValue;
  mEmpty: Integer;
begin
  // Eine kaputte Unit darf nicht jede Anfrage scheitern lassen, bis der Server stirbt (#1094).
  mFixture := TFixture.Create;
  try
    mFixture.Behavior.Add(cFileA, 'fail');
    mFixture.Check.Want;
    Assert.IsTrue(mFixture.Check.WaitIdle(cIdleMs));
    Assert.AreEqual(1, mFixture.Check.Skipped);
    Assert.AreEqual(1, mFixture.Check.Run.Skipped);
    mReports := mFixture.Collect;
    try
      Assert.AreEqual(3, Integer(mReports.Count));
      mEmpty := 0;
      for mReport in mReports do
      begin
        if mReport.GetValue<TJSONArray>('items').Count = 0 then
        begin
          Inc(mEmpty);
          Assert.AreEqual(TDocumentUris.FromPath(cFileA), UriOf(mReport));
        end;
      end;
      Assert.AreEqual(1, mEmpty);
    finally
      mReports.Free;
    end;
    Assert.Contains(mFixture.Logged, 'unit#A übersprungen (EArgumentException)');
    Assert.DoesNotContain(mFixture.Logged, 'A.pas');
  finally
    mFixture.Free;
  end;
end;

procedure TLspWorkspaceCheckTests.OpenFilesAreLeftToEditor;
var
  mFixture: TFixture;
  mReports: TJSONArray;
  mReport: TJSONValue;
begin
  mFixture := TFixture.Create;
  try
    mFixture.Open := cFileB;
    mFixture.Check.Want;
    Assert.IsTrue(mFixture.Check.WaitIdle(cIdleMs));
    Assert.AreEqual(2, mFixture.Check.Computed);
    Assert.AreEqual(3, mFixture.Check.Run.Done, 'zählt als erledigt');
    mReports := mFixture.Collect;
    try
      Assert.AreEqual(2, Integer(mReports.Count));
      for mReport in mReports do
      begin
        Assert.AreNotEqual(TDocumentUris.FromPath(cFileB), UriOf(mReport));
      end;
    finally
      mReports.Free;
    end;
  finally
    mFixture.Free;
  end;
end;

procedure TLspWorkspaceCheckTests.RemovedFilesDropReports;
var
  mFixture: TFixture;
  mReports: TJSONArray;
begin
  mFixture := TFixture.Create;
  try
    mFixture.Check.Want;
    Assert.IsTrue(mFixture.Check.WaitIdle(cIdleMs));
    mFixture.Files := TArray<string>.Create(cFileA);
    mFixture.Check.Start(False);
    Assert.IsTrue(mFixture.Check.WaitIdle(cIdleMs));
    mReports := mFixture.Collect;
    try
      Assert.AreEqual(1, Integer(mReports.Count));
      Assert.AreEqual(TDocumentUris.FromPath(cFileA), UriOf(mReports.Items[0]));
    finally
      mReports.Free;
    end;
    // Nicht mehr im Projekt: Affected stellt sie nicht ein.
    mFixture.Check.Affected(TArray<string>.Create(cFileB), False);
    Assert.IsTrue(mFixture.Check.WaitIdle(cIdleMs));
    Assert.AreEqual(3, mFixture.Check.Computed);
  finally
    mFixture.Free;
  end;
end;

procedure TLspWorkspaceCheckTests.RunAsJson;
var
  mRun, mOther: TWorkspaceCheckRun;
  mJson: TJSONObject;
begin
  mRun := Default(TWorkspaceCheckRun);
  mRun.Serial := 2;
  mRun.Active := True;
  mRun.Done := 4;
  mRun.Total := 9;
  mRun.Paused := 'compile';
  mJson := mRun.ToJson;
  try
    Assert.AreEqual(2, mJson.GetValue<Integer>('serial'));
    Assert.IsTrue(mJson.GetValue<Boolean>('active'));
    Assert.AreEqual(4, mJson.GetValue<Integer>('done'));
    Assert.AreEqual(9, mJson.GetValue<Integer>('total'));
    Assert.AreEqual('compile', mJson.GetValue<string>('paused'));
  finally
    mJson.Free;
  end;
  mOther := mRun;
  mOther.Done := 5;
  Assert.IsFalse(mRun.StateDiffers(mOther), 'bloßer Fortschritt');
  mOther.Paused := '';
  Assert.IsTrue(mRun.StateDiffers(mOther));
end;

procedure TLspWorkspaceCheckTests.DependentsOfFindsUsesAndIncludes;
var
  mUnits: TArray<TUnitIndex>;
  mFound: TArray<string>;
begin
  SetLength(mUnits, 4);
  mUnits[0].UnitName := 'A';
  mUnits[0].FileName := cFileA;
  mUnits[1].UnitName := 'B';
  mUnits[1].FileName := cFileB;
  mUnits[1].ImplementationUses := TArray<string>.Create('SysUtils', 'a');
  mUnits[1].Includes := TArray<string>.Create('C:\P\Defs.inc');
  mUnits[2].UnitName := 'C';
  mUnits[2].FileName := cFileC;
  mUnits[2].InterfaceUses := TArray<string>.Create('B');
  // Bibliotheks-Units gehören nicht zum Projekt.
  mUnits[3].UnitName := 'Lib';
  mUnits[3].FileName := 'C:\Lib\Lib.pas';
  mUnits[3].InterfaceUses := TArray<string>.Create('A');
  mUnits[3].Library_ := True;
  mFound := TLspWorkspaceCheck.DependentsOf(mUnits, cFileA);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(cFileB, mFound[0]);
  mFound := TLspWorkspaceCheck.DependentsOf(mUnits, 'C:\P\Defs.inc');
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(cFileB, mFound[0]);
  mFound := TLspWorkspaceCheck.DependentsOf(mUnits, cFileC);
  Assert.AreEqual(0, Integer(Length(mFound)));
end;


procedure TLspWorkspaceCheckTests.RunEventsFrameTheFiles;
var
  mFixture: TFixture;
begin
  mFixture := TFixture.Create;
  try
    mFixture.NoteRuns;
    mFixture.Check.Want;
    Assert.IsTrue(mFixture.Check.WaitIdle(cIdleMs), 'erster Lauf');
    // Das Ende kommt nach dem Freigeben der Sperre.
    Assert.IsTrue(TTestWait.Reached(
      function: Boolean
      begin
        Result := mFixture.Logged.Contains('-1');
      end, 2000), 'Ende gemeldet');
    mFixture.Check.Start(True);
    Assert.IsTrue(mFixture.Check.WaitIdle(cIdleMs), 'zweiter Lauf');
    Assert.IsTrue(TTestWait.Reached(
      function: Boolean
      begin
        Result := mFixture.Logged.Contains('-2');
      end, 2000), 'zweites Ende gemeldet');
    Assert.AreEqual('+1 Datei Datei Datei -1 +2 Datei Datei Datei -2',
      string.Join(' ', mFixture.Logged.Split([#13, #10], TStringSplitOptions.ExcludeEmpty)));
  finally
    mFixture.Free;
  end;
end;

procedure TLspWorkspaceCheckTests.AffectedFilesStartNoRun;
var
  mFixture: TFixture;
begin
  mFixture := TFixture.Create;
  try
    mFixture.Check.Want;
    Assert.IsTrue(mFixture.Check.WaitIdle(cIdleMs), 'erster Lauf');
    mFixture.NoteRuns;
    mFixture.Check.Affected(TArray<string>.Create(cFileA), False);
    Assert.IsTrue(mFixture.Check.WaitIdle(cIdleMs), 'geänderte Datei');
    Assert.AreEqual(4, mFixture.Check.Computed);
    Assert.DoesNotContain(mFixture.Logged, '+');
  finally
    mFixture.Free;
  end;
end;

procedure TLspWorkspaceCheckTests.ProfileListsSlowestUnits;
var
  mFixture: TFixture;
  mProfile: TCheckRunProfile;
begin
  mFixture := TFixture.Create;
  try
    mFixture.Behavior.Add(cFileA, 'slow');
    mFixture.Check.FileLimitMs := 50;
    mFixture.Check.Want;
    Assert.IsTrue(mFixture.Check.WaitIdle(cIdleMs));
    mProfile := mFixture.Check.Profile(TCheckRunProfile.cTop);
    Assert.AreEqual(1, mProfile.Serial);
    Assert.IsFalse(mProfile.Active);
    Assert.AreEqual(3, mProfile.Units);
    Assert.AreEqual('A', mProfile.SlowUnits[0].Name);
    // Erster Versuch bis zur Frist (50 ms) plus zweiter ohne Frist (300 ms).
    Assert.IsTrue(mProfile.SlowUnits[0].Ms >= 340, FloatToStr(mProfile.SlowUnits[0].Ms));
    // Die Units füllen den Lauf: ihre Summe liegt nicht über seiner Dauer.
    Assert.IsTrue(mProfile.UnitMs <= mProfile.DurationMs + 1, Format('%f > %d',
      [mProfile.UnitMs, mProfile.DurationMs]));
  finally
    mFixture.Free;
  end;
end;

procedure TLspWorkspaceCheckTests.QueueCountsWaitingFiles;
var
  mFixture: TFixture;
  mQueue: TWorkspaceCheckQueue;
begin
  mFixture := TFixture.Create;
  try
    mFixture.Check.Pause(TLspWorkspaceCheck.cPauseDebug, True);
    mFixture.Check.Want;
    // lsp-ignore: dunitx-fixed-sleep -- Wartezeit der Warteschlange wird gemessen (OldestWaitMs)
    Sleep(150);
    mQueue := mFixture.Check.Queue;
    Assert.AreEqual(3, mQueue.Waiting);
    Assert.AreEqual(0, mQueue.Running);
    Assert.IsTrue(mQueue.OldestWaitMs >= 100, IntToStr(mQueue.OldestWaitMs));
    Assert.IsTrue(mFixture.Check.Profile(TCheckRunProfile.cTop).Active, 'Lauf hat begonnen');
    mFixture.Check.Pause(TLspWorkspaceCheck.cPauseDebug, False);
    Assert.IsTrue(mFixture.Check.WaitIdle(cIdleMs));
    mQueue := mFixture.Check.Queue;
    Assert.AreEqual(0, mQueue.Waiting);
    Assert.AreEqual<Int64>(0, mQueue.OldestWaitMs);
  finally
    mFixture.Free;
  end;
end;
procedure TLspWorkspaceCheckTests.OneThreadByDefault;
var
  mFixture: TFixture;
begin
  mFixture := TFixture.Create;
  try
    mFixture.SetAll('work');
    Assert.AreEqual(1, mFixture.Check.Threads);
    mFixture.Check.Want;
    Assert.IsTrue(mFixture.Check.WaitIdle(cIdleMs), 'Lauf endet');
    Assert.AreEqual(3, mFixture.Check.Computed);
    Assert.AreEqual(1, mFixture.Peak, 'nie zwei Dateien zugleich');
  finally
    mFixture.Free;
  end;
end;

procedure TLspWorkspaceCheckTests.ThreadsCheckFilesAtTheSameTime;
var
  mFixture: TFixture;
begin
  mFixture := TFixture.Create;
  try
    // Jede Datei wartet, bis drei zugleich laufen: mit weniger Threads endet der Lauf nicht.
    mFixture.SetAll('meet');
    mFixture.Check.Threads := 3;
    mFixture.Check.Want;
    Assert.IsTrue(mFixture.Check.WaitIdle(cIdleMs), 'Lauf endet');
    Assert.AreEqual(3, mFixture.Peak, 'drei Dateien zugleich');
    Assert.AreEqual(3, mFixture.Check.Computed);
    Assert.AreEqual(3, mFixture.Check.Run.Done);
    Assert.AreEqual(3, mFixture.Check.Run.Total);
  finally
    mFixture.Free;
  end;
end;

procedure TLspWorkspaceCheckTests.ThreadsSettingIsResolved;
var
  mFixture: TFixture;
begin
  mFixture := TFixture.Create;
  try
    mFixture.Check.Threads := 4;
    Assert.AreEqual(4, mFixture.Check.Threads);
    mFixture.Check.Threads := 500;
    Assert.AreEqual(TOrderedRun.cMaxThreads, mFixture.Check.Threads, 'gekappt');
    mFixture.Check.Threads := 0;
    Assert.AreEqual(TOrderedRun.ThreadsFor(0, TOrderedRun.cMaxThreads), mFixture.Check.Threads, 'automatisch');
    Assert.IsTrue(mFixture.Check.Threads >= 1);
    mFixture.Check.Threads := -3;
    Assert.AreEqual(TOrderedRun.ThreadsFor(0, TOrderedRun.cMaxThreads), mFixture.Check.Threads, 'negativ: automatisch');
  finally
    mFixture.Free;
  end;
end;

procedure TLspWorkspaceCheckTests.RunEndsWithTheLastThread;
var
  mFixture: TFixture;
  mCheck: TLspWorkspaceCheck;
begin
  mFixture := TFixture.Create;
  try
    mCheck := mFixture.Check;
    mFixture.Behavior.Add(cFileA, 'slow');
    mCheck.Threads := 2;
    mCheck.Want;
    Assert.IsTrue(TTestWait.Reached(
      function: Boolean
      begin
        Result := mCheck.Computed >= 2;
      end, 2000), 'B und C sind fertig');
    // Die Schlange ist leer, aber A läuft noch: Der Lauf geht weiter.
    Assert.IsTrue(mCheck.Run.Active, 'Lauf aktiv');
    Assert.AreEqual(1, mCheck.Queue.Running);
    Assert.AreEqual(0, mCheck.Queue.Waiting);
    Assert.AreEqual(0, mFixture.Count('Projektprüfung fertig'), 'noch nicht beendet');
    Assert.IsTrue(mCheck.WaitIdle(cIdleMs), 'Lauf endet');
    Assert.AreEqual(1, mCheck.Run.Serial, 'ein Lauf');
    Assert.AreEqual(3, mCheck.Run.Done);
    Assert.IsTrue(TTestWait.Reached(
      function: Boolean
      begin
        Result := mFixture.Count('Projektprüfung fertig: 3 Units') > 0;
      end, 2000), 'Lauf meldet sein Ende');
    Assert.AreEqual(1, mFixture.Count('Projektprüfung fertig: 3 Units'), 'einmal beendet');
  finally
    mFixture.Free;
  end;
end;

procedure TLspWorkspaceCheckTests.TypingInterruptsAllRunningFiles;
var
  mFixture: TFixture;
  mCheck: TLspWorkspaceCheck;
begin
  mFixture := TFixture.Create;
  try
    mCheck := mFixture.Check;
    mFixture.SetAll('slow');
    mCheck.Threads := 3;
    mCheck.TypingQuietMs := 300;
    mCheck.Want;
    Assert.IsTrue(TTestWait.Reached(
      function: Boolean
      begin
        Result := mFixture.Started >= 3;
      end, 2000), 'alle drei Dateien laufen');
    mCheck.Typed;
    Assert.IsTrue(mCheck.WaitIdle(cIdleMs), 'Lauf endet');
    Assert.AreEqual(3, mCheck.Computed, 'jede Datei einmal gezählt');
    Assert.AreEqual(6, mFixture.Started, 'jede Datei abgebrochen und neu begonnen');
  finally
    mFixture.Free;
  end;
end;

procedure TLspWorkspaceCheckTests.SameFileIsNotCheckedTwiceAtOnce;
var
  mFixture: TFixture;
  mCheck: TLspWorkspaceCheck;
begin
  mFixture := TFixture.Create;
  try
    mCheck := mFixture.Check;
    mFixture.Behavior.Add(cFileA, 'slow');
    mCheck.Threads := 2;
    mCheck.Want;
    Assert.IsTrue(TTestWait.Reached(
      function: Boolean
      begin
        Result := mFixture.IsActive(cFileA);
      end, 2000), 'A läuft');
    // A steht wieder in der Schlange, während sie läuft; ein freier Thread darf sie nicht anfassen.
    mCheck.Affected(TArray<string>.Create(cFileA), False);
    Assert.IsTrue(mCheck.WaitIdle(cIdleMs), 'Lauf endet');
    Assert.IsFalse(mFixture.Overlap, 'A nie zweimal zugleich');
    Assert.AreEqual(4, mFixture.Started, 'A zweimal, B und C einmal');
  finally
    mFixture.Free;
  end;
end;

procedure TLspWorkspaceCheckTests.ThreadsFollowTheSetting;
var
  mFixture: TFixture;
  mCheck: TLspWorkspaceCheck;
begin
  mFixture := TFixture.Create;
  try
    mCheck := mFixture.Check;
    mFixture.SetAll('meet');
    mCheck.Threads := 3;
    mCheck.Want;
    Assert.IsTrue(mCheck.WaitIdle(cIdleMs), 'erster Lauf endet');
    Assert.AreEqual(3, mFixture.Peak, 'drei Threads');
    // Senken: Die überzähligen Threads nehmen keine Datei mehr.
    mCheck.Threads := 1;
    mFixture.SetAll('work');
    mFixture.MaxConcurrent := 0;
    mCheck.Start(True);
    Assert.IsTrue(mCheck.WaitIdle(cIdleMs), 'zweiter Lauf endet');
    Assert.AreEqual(1, mFixture.Peak, 'nur noch ein Thread');
    // Wieder erhöhen: Es starten neue Threads.
    mCheck.Threads := 3;
    mFixture.SetAll('meet');
    mFixture.MaxConcurrent := 0;
    mCheck.Start(True);
    Assert.IsTrue(mCheck.WaitIdle(cIdleMs), 'dritter Lauf endet');
    Assert.AreEqual(3, mFixture.Peak, 'wieder drei Threads');
  finally
    mFixture.Free;
  end;
end;
procedure TLspWorkspaceCheckTests.LateFileStillSeesTheInterrupt;
var
  mFixture: TFixture;
  mCheck: TLspWorkspaceCheck;
begin
  mFixture := TFixture.Create;
  try
    mCheck := mFixture.Check;
    mFixture.Behavior.Add(cFileA, 'stubborn');
    mCheck.Threads := 2;
    mCheck.TypingQuietMs := 50;
    mCheck.Want;
    Assert.IsTrue(TTestWait.Reached(
      function: Boolean
      begin
        Result := mFixture.IsActive(cFileA);
      end, 2000), 'A läuft');
    // Tippen: A ist gemeint. Nach der Ruhezeit beginnt der andere Thread B neu, noch während A rechnet.
    mCheck.Typed;
    mCheck.Affected(TArray<string>.Create(cFileB), False);
    Assert.IsTrue(mCheck.WaitIdle(cIdleMs), 'Lauf endet');
    Assert.AreEqual(5, mFixture.Started, 'A zweimal (unterbrochen), B zweimal, C einmal');
  finally
    mFixture.Free;
  end;
end;

procedure TLspWorkspaceCheckTests.StopWaitsAndStartsNothing;
var
  mFixture: TFixture;
  mStarted: Integer;
begin
  mFixture := TFixture.Create;
  try
    mFixture.Behavior.Add(cFileA, 'stubborn');
    mFixture.Check.Want;
    Assert.IsTrue(TTestWait.Reached(
      function: Boolean
      begin
        Result := mFixture.IsActive(cFileA);
      end, 2000), 'A läuft');
    mFixture.Check.Stop;
    Assert.IsFalse(mFixture.IsActive(cFileA), 'Stop wartet auf A');
    mStarted := mFixture.Started;
    mFixture.Check.Start(True);
    mFixture.Check.Affected(TArray<string>.Create(cFileB), False);
    Assert.IsFalse(TTestWait.Reached(
      function: Boolean
      begin
        Result := mFixture.Started > mStarted;
      end, 100), 'keine neue Datei nach Stop');
  finally
    mFixture.Free;
  end;
end;

procedure TLspWorkspaceCheckTests.UnreadableFileDoesNotStopTheRun;
var
  mFixture: TFixture;
begin
  mFixture := TFixture.Create;
  try
    mFixture.Locked := cFileA;
    mFixture.Check.Want;
    Assert.IsTrue(mFixture.Check.WaitIdle(cIdleMs), 'Lauf endet');
    Assert.AreEqual(1, mFixture.Check.Skipped);
    Assert.AreEqual('B.pas,C.pas', mFixture.Order.CommaText);
    // Wieder lesbar mit demselben Stempel: Der nächste Lauf holt nur diese Datei nach.
    mFixture.Locked := '';
    mFixture.Check.Start(False);
    Assert.IsTrue(mFixture.Check.WaitIdle(cIdleMs), 'zweiter Lauf endet');
    Assert.AreEqual('B.pas,C.pas,A.pas', mFixture.Order.CommaText);
  finally
    mFixture.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TLspWorkspaceCheckTests);

end.
