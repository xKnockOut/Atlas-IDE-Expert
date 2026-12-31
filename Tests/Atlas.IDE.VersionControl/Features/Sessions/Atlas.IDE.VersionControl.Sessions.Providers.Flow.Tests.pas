unit Atlas.IDE.VersionControl.Sessions.Providers.Flow.Tests;

// Ablauf der Arbeitssitzung je Branch (#513): bestätigten Stand beim Wechsel speichern, Sitzung des neuen Branchs
// anbieten oder herstellen, losgelöster HEAD, andere Projektgruppe und die beiden Befehle. Editor und Ablage sind
// Attrappen im Speicher.

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.IDE.VersionControl.Sessions.Contract,
  Atlas.IDE.VersionControl.Sessions.Contract.Flow,
  Atlas.IDE.VersionControl.Sessions.Providers.Flow;

type
  /// <summary>Ablage im Speicher; FailSave lässt das Speichern scheitern.</summary>
  TMemorySessionStore = class(TInterfacedObject, IAtlasBranchSessionStore)
  private
    FItems: TDictionary<string, TAtlasBranchSession>;
    FBranches: TDictionary<string, string>;
    FFailSave: Boolean;
  public
    constructor Create;
    destructor Destroy; override;
    function Load(const AProjectGroup, ABranch: string; out ASession: TAtlasBranchSession): Boolean;
    function Save(const ASession: TAtlasBranchSession): Boolean;
    function LastBranch(const AProjectGroup: string): string;
    procedure Remember(const AProjectGroup, ABranch: string);
    /// <summary>Dateien der Sitzung, durch Komma getrennt; '-' ohne Sitzung.</summary>
    function FilesOf(const AProjectGroup, ABranch: string): string;
    property FailSave: Boolean read FFailSave write FFailSave;
  end;

  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasBranchSessionFlowTests = class
  private
    FStore: TMemorySessionStore;
    FStoreRef: IAtlasBranchSessionStore;
    FFlow: IAtlasBranchSessionFlow;
    FMode: TAtlasBranchSessionMode;
    FOpen: string;
    FGone: string;
    FAfter: string;
    FFails: string;
    FAsked: Integer;
    /// <summary>Cursorzeile jeder offenen Datei.</summary>
    FLine: Integer;
    FRestored: string;
    FNews: TArray<TAtlasBranchSessionNews>;
    /// <summary>Ein Takt: Stand aufnehmen, dann der Branch ABranch als Antwort.</summary>
    procedure Tick(const ABranch: string);
    /// <summary>Legt die Sitzung ABranch der Projektgruppe App mit AFiles (durch Komma getrennt) ab.</summary>
    procedure Store(const ABranch, AFiles: string);
    /// <summary>Wechsel von main mit A.pas auf feature/x, für den X.pas und Y.pas gespeichert sind.</summary>
    procedure SwitchToStored;
    /// <summary>Stand des Editors: die Dateien aus FOpen, jede mit der Schreibmarke in FLine.</summary>
    function Editor: TAtlasBranchSession;
    /// <summary>main mit A.pas und dann gespeichert mit drei Dateien, ohne einen Takt dazwischen.</summary>
    procedure SaveThreeFiles;
    /// <summary>Letzte Nachricht; bricht ab, wenn es keine gibt.</summary>
    function LastNews: TAtlasBranchSessionNews;
    /// <summary>Öffnet die Dateien von ASession außer denen in FFails; liefert ihre Zahl.</summary>
    function Opened(ASession: TAtlasBranchSession): Integer;
    /// <summary>Zugänge des Ablaufs auf die Felder des Tests.</summary>
    function Services: TAtlasBranchSessionServices;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Gespeichert wird der bestätigte Stand, nicht der vom Augenblick des Wechsels.</summary>
    [Test]
    procedure SwitchSavesTheConfirmedState;
    /// <summary>Jeder Takt auf demselben Branch bestätigt den neuen Stand.</summary>
    [Test]
    procedure EachTickConfirmsAgain;
    /// <summary>ask: Angebot mit Branch und Zahl der Dateien, hergestellt wird nichts.</summary>
    [Test]
    procedure AskOffersTheStoredSession;
    /// <summary>auto: ohne Frage hergestellt, danach eine Nachricht.</summary>
    [Test]
    procedure AutoRestoresWithoutAsking;
    /// <summary>off: nichts gespeichert, nichts angeboten.</summary>
    [Test]
    procedure OffDoesNothing;
    /// <summary>Ohne Sitzung des neuen Branchs bleibt alles still.</summary>
    [Test]
    procedure NothingStoredNothingOffered;
    /// <summary>Gibt es keine Datei der Sitzung mehr, wird sie nicht angeboten.</summary>
    [Test]
    procedure NoOfferWhenAllFilesAreGone;
    /// <summary>Losgelöster HEAD speichert; die Rückkehr auf denselben Branch fragt nicht.</summary>
    [Test]
    procedure DetachedHeadComesBackSilently;
    /// <summary>Vom losgelösten HEAD auf einen anderen Branch: ein Wechsel wie jeder andere.</summary>
    [Test]
    procedure DetachedHeadToAnotherBranchOffers;
    /// <summary>Ohne offene Dateien bleibt die gespeicherte Sitzung, wie sie ist.</summary>
    [Test]
    procedure EmptyStateKeepsTheStoredSession;
    /// <summary>Zwei schnelle Wechsel: Unter dem Branch dazwischen wird nichts gespeichert.</summary>
    [Test]
    procedure QuickSecondSwitchSavesNothingForTheFirst;
    /// <summary>Antworten zu einer anderen Projektgruppe zählen nicht.</summary>
    [Test]
    procedure AnswerForAnotherGroupIsIgnored;
    /// <summary>Andere Projektgruppe: Die Sitzung der bisherigen ist gespeichert.</summary>
    [Test]
    procedure AnotherGroupSavesTheFirst;
    /// <summary>Anhalten speichert einmal und vergisst den Branch.</summary>
    [Test]
    procedure LeaveSavesAndForgets;
    /// <summary>Ohne Arbeitskopie ist die Funktion aus.</summary>
    [Test]
    procedure WithoutRepositoryNothingHappens;
    /// <summary>Befehl speichern: jetziger Stand, Nachricht mit Zahl der Dateien.</summary>
    [Test]
    procedure SaveNowStoresTheCurrentState;
    /// <summary>Befehl speichern: kein Branch, keine Datei, Ablage gesperrt.</summary>
    [Test]
    procedure SaveNowNamesTheReason;
    /// <summary>Bei losgelöstem HEAD gehört der Stand zu keinem Branch: Beide Befehle sagen das.</summary>
    [Test]
    procedure CommandsNeedABranch;
    /// <summary>Kurzer Abstecher ohne Antwort auf das Angebot: Die Sitzung des Branchs bleibt, wie sie war.</summary>
    [Test]
    procedure ShortVisitKeepsTheOfferedSession;
    /// <summary>Wer im Branch andere Dateien öffnet, ersetzt damit dessen Sitzung.</summary>
    [Test]
    procedure WorkReplacesTheOfferedSession;
    /// <summary>Welche Dateien der Wechsel übrig ließ, steht erst danach fest: Dieser Stand zählt als der beim
    /// Angebot.</summary>
    [Test]
    procedure OfferComparesWithTheStateAfterTheSwitch;
    /// <summary>Nach dem Wiederherstellen zählt wieder jeder Stand.</summary>
    [Test]
    procedure RestoredSessionIsSavedAgain;
    /// <summary>Bis die IDE Ruhe hat, wartet das Wiederherstellen: nichts melden, nichts überschreiben.</summary>
    [Test]
    procedure WaitingRestoreKeepsTheSession;
    /// <summary>Ein weiterer Wechsel verwirft, was noch wartet.</summary>
    [Test]
    procedure AnotherSwitchDropsTheWaitingRestore;
    /// <summary>Ließ sich nicht alles öffnen, bleibt die gespeicherte Sitzung.</summary>
    [Test]
    procedure IncompleteRestoreKeepsTheSession;
    /// <summary>Ließ sich nichts öffnen, sagt die Nachricht das.</summary>
    [Test]
    procedure FailedRestoreIsNoSuccess;
    /// <summary>Beim Öffnen der Projektgruppe steht ein anderer Branch da als zuletzt: Das ist ein Wechsel.</summary>
    [Test]
    procedure StartOnAnotherBranchOffers;
    /// <summary>Öffnen auf demselben Branch: keine Frage, und die gespeicherte Sitzung bleibt, bis der Benutzer
    /// Dateien öffnet oder schließt.</summary>
    [Test]
    procedure StartOnTheSameBranchKeepsTheSession;
    /// <summary>Wer nach dem Öffnen arbeitet, ersetzt die gespeicherte Sitzung.</summary>
    [Test]
    procedure WorkAfterTheStartReplacesTheSession;
    /// <summary>Der zuletzt gesehene Branch ist gemerkt, ein losgelöster HEAD nicht.</summary>
    [Test]
    procedure LastBranchIsRemembered;
    /// <summary>Wer die Funktion abschaltet, wird später nicht nach einem alten Wechsel gefragt.</summary>
    [Test]
    procedure OffForgetsTheLastBranch;
    /// <summary>Befehl wiederherstellen: fehlende Dateien zählen, die übrigen öffnen.</summary>
    [Test]
    procedure RestoreNowSkipsMissingFiles;
    /// <summary>Befehl wiederherstellen: kein Branch, keine Sitzung.</summary>
    [Test]
    procedure RestoreNowNamesTheReason;
    /// <summary>Fehlen beim Wechsel noch alle Dateien (svn switch überträgt sie erst), bleibt die gespeicherte Sitzung.
    /// </summary>
    [Test]
    procedure MissingFilesKeepTheSession;
    /// <summary>auto öffnet, was schon da ist; die vollständige Sitzung bleibt gespeichert.</summary>
    [Test]
    procedure PartialRestoreKeepsTheSession;
    /// <summary>Ein Wechsel gleich nach dem Befehl speichert nicht den älteren Stand darüber.</summary>
    [Test]
    procedure SaveNowSurvivesTheNextSwitch;
    /// <summary>Auch das Schließen des Projekts nicht.</summary>
    [Test]
    procedure SaveNowSurvivesLeave;
    /// <summary>Und auch nicht die Antwort auf eine Frage, die beim Befehl schon lief.</summary>
    [Test]
    procedure SaveNowSurvivesTheOpenQuestion;
    /// <summary>Zurück vom Abstecher mit genau demselben Stand: kein Angebot.</summary>
    [Test]
    procedure NoOfferWithoutADifference;
    /// <summary>Steht nur die Schreibmarke woanders, gibt es etwas herzustellen.</summary>
    [Test]
    procedure OfferWhenOnlyTheCursorMoved;
  end;

implementation

uses
  System.SysUtils;

const
  cGroup = 'C:\App\App.groupproj';
  cOther = 'C:\Other\Other.groupproj';

/// <summary>Sitzung mit den Dateien AFiles (durch Komma getrennt); die erste ist aktiv.</summary>
function SessionOf(const AFiles: string): TAtlasBranchSession;
var
  mName: string;
  mFile: TAtlasBranchSessionFile;
begin
  Result := Default(TAtlasBranchSession);
  for mName in AFiles.Split([','], TStringSplitOptions.ExcludeEmpty) do
  begin
    mFile := Default(TAtlasBranchSessionFile);
    mFile.FileName := mName;
    Result.Files := Result.Files + [mFile];
  end;
  if Result.Files <> nil then
  begin
    Result.ActiveFile := Result.Files[0].FileName;
  end;
end;

/// <summary>Dateien von ASession, durch Komma getrennt.</summary>
function FilesText(const ASession: TAtlasBranchSession): string;
var
  mNames: TArray<string>;
  mIndex: Integer;
begin
  mNames := nil;
  SetLength(mNames, Length(ASession.Files));
  for mIndex := 0 to High(ASession.Files) do
  begin
    mNames[mIndex] := ASession.Files[mIndex].FileName;
  end;
  Result := string.Join(',', mNames);
end;

{ TMemorySessionStore }

constructor TMemorySessionStore.Create;
begin
  inherited Create;
  FItems := TDictionary<string, TAtlasBranchSession>.Create;
  FBranches := TDictionary<string, string>.Create;
end;

destructor TMemorySessionStore.Destroy;
begin
  FBranches.Free;
  FItems.Free;
  inherited Destroy;
end;

function TMemorySessionStore.Load(const AProjectGroup, ABranch: string;
  out ASession: TAtlasBranchSession): Boolean;
begin
  Result := FItems.TryGetValue(AProjectGroup + '|' + ABranch, ASession);
end;

function TMemorySessionStore.Save(const ASession: TAtlasBranchSession): Boolean;
begin
  Result := not FFailSave;
  if Result then
  begin
    FItems.AddOrSetValue(ASession.ProjectGroup + '|' + ASession.Branch, ASession);
  end;
end;

function TMemorySessionStore.LastBranch(const AProjectGroup: string): string;
var
  mBranch: string;
begin
  Result := '';
  if FBranches.TryGetValue(AProjectGroup, mBranch) then
  begin
    Result := mBranch;
  end;
end;

procedure TMemorySessionStore.Remember(const AProjectGroup, ABranch: string);
begin
  FBranches.AddOrSetValue(AProjectGroup, ABranch);
end;

function TMemorySessionStore.FilesOf(const AProjectGroup, ABranch: string): string;
var
  mSession: TAtlasBranchSession;
begin
  Result := '-';
  if Load(AProjectGroup, ABranch, mSession) then
  begin
    Result := FilesText(mSession);
  end;
end;

{ TAtlasBranchSessionFlowTests }

procedure TAtlasBranchSessionFlowTests.Setup;
begin
  FMode := TAtlasBranchSessionMode.Ask;
  FOpen := '';
  FGone := '';
  FAfter := '';
  FFails := '';
  FAsked := 0;
  FLine := 0;
  FRestored := '';
  FNews := nil;
  FStore := TMemorySessionStore.Create;
  FStoreRef := FStore;
  FFlow := TAtlasBranchSessionFlow.Create(Services);
end;

procedure TAtlasBranchSessionFlowTests.TearDown;
begin
  FFlow := nil;
  FStoreRef := nil;
  FNews := nil;
  FOpen := '';
  FGone := '';
  FAfter := '';
  FFails := '';
  FRestored := '';
end;

function TAtlasBranchSessionFlowTests.Services: TAtlasBranchSessionServices;
begin
  Result.Store := FStoreRef;
  Result.Mode :=
    function: TAtlasBranchSessionMode
    begin
      Result := FMode;
    end;
  Result.Capture :=
    function: TAtlasBranchSession
    begin
      Result := Editor;
    end;
  Result.Arrived :=
    function: TAtlasBranchSession
    begin
      if FAfter <> '' then
      begin
        FOpen := FAfter;
      end;
      Result := Editor;
    end;
  Result.AwaitQuiet :=
    procedure
    begin
      Inc(FAsked);
    end;
  Result.Restore := Opened;
  Result.Exists :=
    function(const AFileName: string): Boolean
    begin
      Result := not FGone.Contains(AFileName);
    end;
  Result.Tell :=
    procedure(ANews: TAtlasBranchSessionNews)
    begin
      FNews := FNews + [ANews];
    end;
end;

function TAtlasBranchSessionFlowTests.Editor: TAtlasBranchSession;
var
  mIndex: Integer;
begin
  Result := SessionOf(FOpen);
  for mIndex := 0 to High(Result.Files) do
  begin
    Result.Files[mIndex].Line := FLine;
  end;
end;

procedure TAtlasBranchSessionFlowTests.SaveThreeFiles;
begin
  FOpen := 'A.pas';
  Tick('main');
  FOpen := 'A.pas,B.pas,C.pas';
  FFlow.SaveNow;
end;

function TAtlasBranchSessionFlowTests.Opened(ASession: TAtlasBranchSession): Integer;
var
  mFile: TAtlasBranchSessionFile;
  mNames: TArray<string>;
begin
  mNames := nil;
  for mFile in ASession.Files do
  begin
    if not FFails.Contains(mFile.FileName) then
    begin
      mNames := mNames + [mFile.FileName];
    end;
  end;
  FRestored := string.Join(',', mNames);
  FOpen := FRestored;
  Result := Length(mNames);
end;

procedure TAtlasBranchSessionFlowTests.Tick(const ABranch: string);
begin
  FFlow.Look(cGroup);
  FFlow.Found(cGroup, True, ABranch);
end;

procedure TAtlasBranchSessionFlowTests.Store(const ABranch, AFiles: string);
var
  mSession: TAtlasBranchSession;
begin
  mSession := SessionOf(AFiles);
  mSession.ProjectGroup := cGroup;
  mSession.Branch := ABranch;
  FStoreRef.Save(mSession);
end;

procedure TAtlasBranchSessionFlowTests.SwitchToStored;
begin
  Store('feature/x', 'X.pas,Y.pas');
  FOpen := 'A.pas';
  Tick('main');
  Tick('feature/x');
end;

function TAtlasBranchSessionFlowTests.LastNews: TAtlasBranchSessionNews;
begin
  Assert.IsTrue(FNews <> nil, 'Keine Nachricht');
  Result := FNews[High(FNews)];
end;

procedure TAtlasBranchSessionFlowTests.SwitchSavesTheConfirmedState;
begin
  FOpen := 'A.pas,B.pas';
  Tick('main');
  // Der Stand von jetzt kann schon zum neuen Branch gehören.
  FOpen := 'A.pas';
  Tick('feature/x');
  Assert.AreEqual('A.pas,B.pas', FStore.FilesOf(cGroup, 'main'));
  Assert.AreEqual('-', FStore.FilesOf(cGroup, 'feature/x'));
  Assert.AreEqual('feature/x', FFlow.Branch);
end;

procedure TAtlasBranchSessionFlowTests.EachTickConfirmsAgain;
begin
  FOpen := 'A.pas';
  Tick('main');
  Assert.AreEqual('-', FStore.FilesOf(cGroup, 'main'), 'ohne Wechsel nichts schreiben');
  FOpen := 'A.pas,C.pas';
  Tick('main');
  Tick('feature/x');
  Assert.AreEqual('A.pas,C.pas', FStore.FilesOf(cGroup, 'main'));
end;

procedure TAtlasBranchSessionFlowTests.AskOffersTheStoredSession;
begin
  SwitchToStored;
  Assert.AreEqual(1, Integer(Length(FNews)));
  Assert.IsTrue(LastNews.Kind = TAtlasBranchSessionNewsKind.Offer);
  Assert.AreEqual('feature/x', LastNews.Branch);
  Assert.AreEqual(2, LastNews.Files);
  Assert.AreEqual(0, FAsked);
  FFlow.RestoreNow;
  FFlow.OpenWaiting;
  Assert.AreEqual('X.pas,Y.pas', FRestored);
end;

procedure TAtlasBranchSessionFlowTests.AutoRestoresWithoutAsking;
begin
  FMode := TAtlasBranchSessionMode.Auto;
  SwitchToStored;
  Assert.IsTrue(FNews = nil);
  Assert.AreEqual(1, FAsked);
  FFlow.OpenWaiting;
  Assert.AreEqual('X.pas,Y.pas', FRestored);
  Assert.IsTrue(LastNews.Kind = TAtlasBranchSessionNewsKind.Restored);
  Assert.AreEqual('A.pas', FStore.FilesOf(cGroup, 'main'));
end;

procedure TAtlasBranchSessionFlowTests.OffDoesNothing;
begin
  FMode := TAtlasBranchSessionMode.Off;
  Store('feature/x', 'X.pas');
  FOpen := 'A.pas';
  Tick('main');
  Tick('feature/x');
  Assert.AreEqual('-', FStore.FilesOf(cGroup, 'main'));
  Assert.IsTrue(FNews = nil);
  Assert.AreEqual('', FRestored);
end;

procedure TAtlasBranchSessionFlowTests.NothingStoredNothingOffered;
begin
  FOpen := 'A.pas';
  Tick('main');
  Tick('feature/x');
  Assert.IsTrue(FNews = nil);
end;

procedure TAtlasBranchSessionFlowTests.NoOfferWhenAllFilesAreGone;
begin
  Store('feature/x', 'X.pas,Y.pas');
  FGone := 'X.pas,Y.pas';
  FOpen := 'A.pas';
  Tick('main');
  Tick('feature/x');
  Assert.IsTrue(FNews = nil);
  Assert.AreEqual('', FRestored);
end;

procedure TAtlasBranchSessionFlowTests.DetachedHeadComesBackSilently;
begin
  FOpen := 'A.pas,B.pas';
  Tick('main');
  FOpen := 'A.pas';
  Tick('');
  Assert.AreEqual('A.pas,B.pas', FStore.FilesOf(cGroup, 'main'));
  Tick('main');
  Assert.IsTrue(FNews = nil, 'Rückkehr nach einem Rebase ist kein Wechsel');
  Tick('feature/x');
  Assert.AreEqual('A.pas', FStore.FilesOf(cGroup, 'main'));
end;

procedure TAtlasBranchSessionFlowTests.DetachedHeadToAnotherBranchOffers;
begin
  Store('feature/x', 'X.pas');
  FOpen := 'A.pas';
  Tick('main');
  Tick('');
  Tick('feature/x');
  Assert.IsTrue(LastNews.Kind = TAtlasBranchSessionNewsKind.Offer);
  Assert.AreEqual('A.pas', FStore.FilesOf(cGroup, 'main'));
end;

procedure TAtlasBranchSessionFlowTests.EmptyStateKeepsTheStoredSession;
begin
  Store('main', 'A.pas,B.pas');
  FOpen := '';
  Tick('main');
  Tick('feature/x');
  Assert.AreEqual('A.pas,B.pas', FStore.FilesOf(cGroup, 'main'));
end;

procedure TAtlasBranchSessionFlowTests.QuickSecondSwitchSavesNothingForTheFirst;
begin
  FOpen := 'A.pas';
  Tick('main');
  Tick('feature/x');
  Tick('feature/y');
  Assert.AreEqual('A.pas', FStore.FilesOf(cGroup, 'main'));
  Assert.AreEqual('-', FStore.FilesOf(cGroup, 'feature/x'));
end;

procedure TAtlasBranchSessionFlowTests.AnswerForAnotherGroupIsIgnored;
begin
  FOpen := 'A.pas';
  Tick('main');
  FFlow.Look(cGroup);
  FFlow.Found(cOther, True, 'feature/x');
  Assert.AreEqual('main', FFlow.Branch);
  Assert.AreEqual('-', FStore.FilesOf(cGroup, 'main'));
end;

procedure TAtlasBranchSessionFlowTests.AnotherGroupSavesTheFirst;
begin
  FOpen := 'A.pas';
  Tick('main');
  FOpen := 'O.pas';
  FFlow.Look(cOther);
  Assert.AreEqual('A.pas', FStore.FilesOf(cGroup, 'main'));
  Assert.AreEqual('', FFlow.Branch);
  FFlow.Found(cOther, True, 'main');
  Assert.IsTrue(FNews = nil);
  FFlow.Leave;
  Assert.AreEqual('O.pas', FStore.FilesOf(cOther, 'main'));
  Assert.AreEqual('A.pas', FStore.FilesOf(cGroup, 'main'));
end;

procedure TAtlasBranchSessionFlowTests.LeaveSavesAndForgets;
begin
  FOpen := 'A.pas';
  Tick('main');
  FFlow.Leave;
  Assert.AreEqual('A.pas', FStore.FilesOf(cGroup, 'main'));
  Assert.AreEqual('', FFlow.Branch);
  Store('main', 'B.pas');
  FFlow.Leave;
  Assert.AreEqual('B.pas', FStore.FilesOf(cGroup, 'main'), 'nur einmal speichern');
end;

procedure TAtlasBranchSessionFlowTests.WithoutRepositoryNothingHappens;
begin
  FOpen := 'A.pas';
  FFlow.Look(cGroup);
  FFlow.Found(cGroup, False, '');
  FFlow.Leave;
  Assert.AreEqual('-', FStore.FilesOf(cGroup, ''));
  Assert.IsTrue(FNews = nil);
end;

procedure TAtlasBranchSessionFlowTests.SaveNowStoresTheCurrentState;
begin
  FOpen := 'A.pas';
  Tick('main');
  FOpen := 'A.pas,B.pas,C.pas';
  FFlow.SaveNow;
  Assert.AreEqual('A.pas,B.pas,C.pas', FStore.FilesOf(cGroup, 'main'));
  Assert.IsTrue(LastNews.Kind = TAtlasBranchSessionNewsKind.Saved);
  Assert.AreEqual(3, LastNews.Files);
  Assert.AreEqual('main', LastNews.Branch);
end;

procedure TAtlasBranchSessionFlowTests.SaveNowNamesTheReason;
begin
  FOpen := 'A.pas';
  FFlow.SaveNow;
  Assert.IsTrue(LastNews.Kind = TAtlasBranchSessionNewsKind.NoBranch);
  Tick('main');
  FOpen := '';
  FFlow.SaveNow;
  Assert.IsTrue(LastNews.Kind = TAtlasBranchSessionNewsKind.NothingOpen);
  FOpen := 'A.pas';
  FStore.FailSave := True;
  FFlow.SaveNow;
  Assert.IsTrue(LastNews.Kind = TAtlasBranchSessionNewsKind.NotSaved);
end;

procedure TAtlasBranchSessionFlowTests.CommandsNeedABranch;
begin
  FOpen := 'A.pas';
  Tick('main');
  Tick('');
  FOpen := 'B.pas';
  FFlow.SaveNow;
  Assert.IsTrue(LastNews.Kind = TAtlasBranchSessionNewsKind.NoBranch);
  FFlow.RestoreNow;
  Assert.IsTrue(LastNews.Kind = TAtlasBranchSessionNewsKind.NoBranch);
  Assert.AreEqual('A.pas', FStore.FilesOf(cGroup, 'main'));
  Assert.AreEqual('', FRestored);
end;

procedure TAtlasBranchSessionFlowTests.ShortVisitKeepsTheOfferedSession;
begin
  SwitchToStored;
  Tick('feature/x');
  Tick('feature/x');
  Tick('main');
  Assert.AreEqual('X.pas,Y.pas', FStore.FilesOf(cGroup, 'feature/x'));
end;

procedure TAtlasBranchSessionFlowTests.WorkReplacesTheOfferedSession;
begin
  SwitchToStored;
  Tick('feature/x');
  FOpen := 'A.pas,N.pas';
  Tick('feature/x');
  Tick('main');
  Assert.AreEqual('A.pas,N.pas', FStore.FilesOf(cGroup, 'feature/x'));
end;

procedure TAtlasBranchSessionFlowTests.OfferComparesWithTheStateAfterTheSwitch;
begin
  Store('feature/x', 'X.pas,Y.pas');
  FOpen := 'A.pas,B.pas';
  Tick('main');
  // B.pas gibt es in feature/x nicht.
  FAfter := 'A.pas';
  Tick('feature/x');
  FOpen := 'A.pas';
  Tick('feature/x');
  Tick('main');
  Assert.AreEqual('X.pas,Y.pas', FStore.FilesOf(cGroup, 'feature/x'));
  Assert.AreEqual('A.pas,B.pas', FStore.FilesOf(cGroup, 'main'));
end;

procedure TAtlasBranchSessionFlowTests.RestoredSessionIsSavedAgain;
begin
  SwitchToStored;
  Tick('feature/x');
  FFlow.RestoreNow;
  FFlow.OpenWaiting;
  FOpen := 'X.pas';
  Tick('feature/x');
  Tick('main');
  Assert.AreEqual('X.pas', FStore.FilesOf(cGroup, 'feature/x'), 'nach Ja gilt der Stand des Editors');
end;

procedure TAtlasBranchSessionFlowTests.WaitingRestoreKeepsTheSession;
begin
  SwitchToStored;
  FNews := nil;
  FFlow.RestoreNow;
  Assert.AreEqual(1, FAsked, 'bittet um Ruhe');
  Assert.AreEqual('', FRestored);
  Assert.IsTrue(FNews = nil, 'noch nichts geschehen');
  Tick('feature/x');
  Tick('main');
  Assert.AreEqual('X.pas,Y.pas', FStore.FilesOf(cGroup, 'feature/x'));
end;

procedure TAtlasBranchSessionFlowTests.AnotherSwitchDropsTheWaitingRestore;
begin
  SwitchToStored;
  FFlow.RestoreNow;
  Tick('feature/y');
  FFlow.OpenWaiting;
  Assert.AreEqual('', FRestored);
end;

procedure TAtlasBranchSessionFlowTests.IncompleteRestoreKeepsTheSession;
begin
  SwitchToStored;
  FFails := 'Y.pas';
  FFlow.RestoreNow;
  FFlow.OpenWaiting;
  Assert.IsTrue(LastNews.Kind = TAtlasBranchSessionNewsKind.Restored);
  Assert.AreEqual(1, LastNews.Files);
  Assert.AreEqual(1, LastNews.Missing);
  Tick('feature/x');
  Tick('main');
  Assert.AreEqual('X.pas,Y.pas', FStore.FilesOf(cGroup, 'feature/x'));
end;

procedure TAtlasBranchSessionFlowTests.FailedRestoreIsNoSuccess;
begin
  SwitchToStored;
  FFails := 'X.pas,Y.pas';
  FFlow.RestoreNow;
  FFlow.OpenWaiting;
  Assert.IsTrue(LastNews.Kind = TAtlasBranchSessionNewsKind.NoSession);
  Assert.AreEqual(2, LastNews.Missing);
  FNews := nil;
  FFlow.OpenWaiting;
  Assert.IsTrue(FNews = nil, 'nur ein Versuch');
end;

procedure TAtlasBranchSessionFlowTests.StartOnAnotherBranchOffers;
begin
  FStoreRef.Remember(cGroup, 'main');
  Store('main', 'A.pas,B.pas');
  Store('feature/x', 'X.pas');
  FOpen := 'A.pas';
  Tick('feature/x');
  Assert.IsTrue(LastNews.Kind = TAtlasBranchSessionNewsKind.Offer);
  Assert.AreEqual('feature/x', LastNews.Branch);
  Assert.AreEqual('A.pas,B.pas', FStore.FilesOf(cGroup, 'main'), 'zu main ist nichts Neues bekannt');
  Tick('feature/x');
  Tick('main');
  Assert.AreEqual('X.pas', FStore.FilesOf(cGroup, 'feature/x'));
end;

procedure TAtlasBranchSessionFlowTests.StartOnTheSameBranchKeepsTheSession;
begin
  FStoreRef.Remember(cGroup, 'main');
  Store('main', 'A.pas,B.pas');
  FOpen := 'A.pas';
  Tick('main');
  Tick('main');
  Assert.IsTrue(FNews = nil);
  Tick('feature/x');
  Assert.AreEqual('A.pas,B.pas', FStore.FilesOf(cGroup, 'main'));
end;

procedure TAtlasBranchSessionFlowTests.WorkAfterTheStartReplacesTheSession;
begin
  Store('main', 'A.pas,B.pas');
  FOpen := 'A.pas';
  Tick('main');
  FOpen := 'A.pas,N.pas';
  Tick('main');
  Tick('feature/x');
  Assert.AreEqual('A.pas,N.pas', FStore.FilesOf(cGroup, 'main'));
end;

procedure TAtlasBranchSessionFlowTests.LastBranchIsRemembered;
begin
  Tick('main');
  Assert.AreEqual('main', FStoreRef.LastBranch(cGroup));
  Tick('');
  Assert.AreEqual('main', FStoreRef.LastBranch(cGroup));
  Tick('feature/x');
  Assert.AreEqual('feature/x', FStoreRef.LastBranch(cGroup));
  FFlow.Leave;
  Assert.AreEqual('feature/x', FStoreRef.LastBranch(cGroup));
end;

procedure TAtlasBranchSessionFlowTests.OffForgetsTheLastBranch;
begin
  Tick('main');
  FMode := TAtlasBranchSessionMode.Off;
  FFlow.Leave;
  Assert.AreEqual('', FStoreRef.LastBranch(cGroup));
end;

procedure TAtlasBranchSessionFlowTests.RestoreNowSkipsMissingFiles;
begin
  Store('main', 'A.pas,B.pas,C.pas');
  FGone := 'B.pas';
  Tick('main');
  FFlow.RestoreNow;
  FFlow.OpenWaiting;
  Assert.AreEqual('A.pas,C.pas', FRestored);
  Assert.IsTrue(LastNews.Kind = TAtlasBranchSessionNewsKind.Restored);
  Assert.AreEqual(2, LastNews.Files);
  Assert.AreEqual(1, LastNews.Missing);
end;

procedure TAtlasBranchSessionFlowTests.RestoreNowNamesTheReason;
begin
  FFlow.RestoreNow;
  Assert.IsTrue(LastNews.Kind = TAtlasBranchSessionNewsKind.NoBranch);
  Tick('main');
  FFlow.RestoreNow;
  Assert.IsTrue(LastNews.Kind = TAtlasBranchSessionNewsKind.NoSession);
  Assert.AreEqual('main', LastNews.Branch);
  Assert.AreEqual('', FRestored);
end;

procedure TAtlasBranchSessionFlowTests.MissingFilesKeepTheSession;
begin
  FGone := 'X.pas,Y.pas';
  SwitchToStored;
  FGone := '';
  Tick('feature/x');
  Tick('main');
  Assert.AreEqual('X.pas,Y.pas', FStore.FilesOf(cGroup, 'feature/x'));
end;

procedure TAtlasBranchSessionFlowTests.PartialRestoreKeepsTheSession;
begin
  FMode := TAtlasBranchSessionMode.Auto;
  FGone := 'Y.pas';
  SwitchToStored;
  FFlow.OpenWaiting;
  Assert.AreEqual('X.pas', FRestored);
  FGone := '';
  Tick('feature/x');
  Tick('main');
  Assert.AreEqual('X.pas,Y.pas', FStore.FilesOf(cGroup, 'feature/x'));
end;

procedure TAtlasBranchSessionFlowTests.SaveNowSurvivesTheNextSwitch;
begin
  SaveThreeFiles;
  Tick('feature/x');
  Assert.AreEqual('A.pas,B.pas,C.pas', FStore.FilesOf(cGroup, 'main'));
end;

procedure TAtlasBranchSessionFlowTests.SaveNowSurvivesLeave;
begin
  SaveThreeFiles;
  FFlow.Leave;
  Assert.AreEqual('A.pas,B.pas,C.pas', FStore.FilesOf(cGroup, 'main'));
end;

procedure TAtlasBranchSessionFlowTests.SaveNowSurvivesTheOpenQuestion;
begin
  FOpen := 'A.pas';
  Tick('main');
  FFlow.Look(cGroup);
  FOpen := 'A.pas,B.pas,C.pas';
  FFlow.SaveNow;
  FFlow.Found(cGroup, True, 'main');
  Tick('feature/x');
  Assert.AreEqual('A.pas,B.pas,C.pas', FStore.FilesOf(cGroup, 'main'));
end;

procedure TAtlasBranchSessionFlowTests.NoOfferWithoutADifference;
begin
  FOpen := 'A.pas';
  FLine := 500;
  Tick('main');
  Tick('feature/x');
  Tick('feature/x');
  Tick('main');
  Assert.IsTrue(FNews = nil);
end;

procedure TAtlasBranchSessionFlowTests.OfferWhenOnlyTheCursorMoved;
begin
  FOpen := 'A.pas';
  FLine := 500;
  Tick('main');
  Tick('feature/x');
  FLine := 3;
  Tick('feature/x');
  Tick('main');
  Assert.IsTrue(LastNews.Kind = TAtlasBranchSessionNewsKind.Offer);
  Assert.AreEqual('main', LastNews.Branch);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBranchSessionFlowTests);

end.
