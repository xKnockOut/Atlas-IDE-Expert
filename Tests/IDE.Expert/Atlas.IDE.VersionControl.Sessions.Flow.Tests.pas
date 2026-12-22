unit Atlas.IDE.VersionControl.Sessions.Flow.Tests;

// Ablauf der Arbeitssitzung je Branch (#513): bestätigten Stand beim Wechsel speichern, Sitzung des neuen Branchs
// anbieten oder herstellen, losgelöster HEAD, andere Projektgruppe und die beiden Befehle. Editor und Ablage sind
// Attrappen im Speicher.

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.IDE.VersionControl.Sessions.Contract,
  Atlas.IDE.VersionControl.Sessions.Plan,
  Atlas.IDE.VersionControl.Sessions.Flow;

type
  /// <summary>Ablage im Speicher; FailSave lässt das Speichern scheitern.</summary>
  TMemorySessionStore = class(TInterfacedObject, IAtlasBranchSessionStore)
  private
    FItems: TDictionary<string, TAtlasBranchSession>;
    FFailSave: Boolean;
  public
    constructor Create;
    destructor Destroy; override;
    function Load(const AProjectGroup, ABranch: string; out ASession: TAtlasBranchSession): Boolean;
    function Save(const ASession: TAtlasBranchSession): Boolean;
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
    FFlow: TAtlasBranchSessionFlow;
    FMode: TAtlasBranchSessionMode;
    FOpen: string;
    FGone: string;
    FRestored: string;
    FNews: TArray<TAtlasBranchSessionNews>;
    /// <summary>Ein Takt: Stand aufnehmen, dann der Branch ABranch als Antwort.</summary>
    procedure Tick(const ABranch: string);
    /// <summary>Legt die Sitzung ABranch der Projektgruppe App mit AFiles (durch Komma getrennt) ab.</summary>
    procedure Store(const ABranch, AFiles: string);
    /// <summary>Letzte Nachricht; bricht ab, wenn es keine gibt.</summary>
    function LastNews: TAtlasBranchSessionNews;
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
    procedure AutoRestoresAtOnce;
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
    /// <summary>Nach dem Wiederherstellen zählt wieder jeder Stand.</summary>
    [Test]
    procedure RestoredSessionIsSavedAgain;
    /// <summary>Befehl wiederherstellen: fehlende Dateien zählen, die übrigen öffnen.</summary>
    [Test]
    procedure RestoreNowSkipsMissingFiles;
    /// <summary>Befehl wiederherstellen: kein Branch, keine Sitzung.</summary>
    [Test]
    procedure RestoreNowNamesTheReason;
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
end;

destructor TMemorySessionStore.Destroy;
begin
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
  FRestored := '';
  FNews := nil;
  FStore := TMemorySessionStore.Create;
  FStoreRef := FStore;
  FFlow := TAtlasBranchSessionFlow.Create(Services);
end;

procedure TAtlasBranchSessionFlowTests.TearDown;
begin
  FFlow.Free;
  FStoreRef := nil;
  FNews := nil;
  FOpen := '';
  FGone := '';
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
      Result := SessionOf(FOpen);
    end;
  Result.Restore :=
    procedure(ASession: TAtlasBranchSession)
    begin
      FRestored := FilesText(ASession);
    end;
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
  Store('feature/x', 'X.pas,Y.pas');
  FOpen := 'A.pas';
  Tick('main');
  Assert.IsTrue(FNews = nil);
  Tick('feature/x');
  Assert.AreEqual(1, Integer(Length(FNews)));
  Assert.IsTrue(LastNews.Kind = TAtlasBranchSessionNewsKind.Offer);
  Assert.AreEqual('feature/x', LastNews.Branch);
  Assert.AreEqual(2, LastNews.Files);
  Assert.AreEqual('', FRestored);
  FFlow.RestoreNow;
  Assert.AreEqual('X.pas,Y.pas', FRestored);
end;

procedure TAtlasBranchSessionFlowTests.AutoRestoresAtOnce;
begin
  FMode := TAtlasBranchSessionMode.Auto;
  Store('feature/x', 'X.pas,Y.pas');
  FOpen := 'A.pas';
  Tick('main');
  Tick('feature/x');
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
  Store('feature/x', 'X.pas,Y.pas');
  FOpen := 'A.pas';
  Tick('main');
  Tick('feature/x');
  Tick('feature/x');
  Tick('feature/x');
  Tick('main');
  Assert.AreEqual('X.pas,Y.pas', FStore.FilesOf(cGroup, 'feature/x'));
end;

procedure TAtlasBranchSessionFlowTests.WorkReplacesTheOfferedSession;
begin
  Store('feature/x', 'X.pas,Y.pas');
  FOpen := 'A.pas';
  Tick('main');
  Tick('feature/x');
  Tick('feature/x');
  FOpen := 'A.pas,N.pas';
  Tick('feature/x');
  Tick('main');
  Assert.AreEqual('A.pas,N.pas', FStore.FilesOf(cGroup, 'feature/x'));
end;

procedure TAtlasBranchSessionFlowTests.RestoredSessionIsSavedAgain;
begin
  Store('feature/x', 'X.pas,Y.pas');
  FOpen := 'A.pas';
  Tick('main');
  Tick('feature/x');
  Tick('feature/x');
  FFlow.RestoreNow;
  Tick('feature/x');
  Tick('main');
  Assert.AreEqual('A.pas', FStore.FilesOf(cGroup, 'feature/x'), 'nach Ja gilt der Stand des Editors');
end;

procedure TAtlasBranchSessionFlowTests.RestoreNowSkipsMissingFiles;
begin
  Store('main', 'A.pas,B.pas,C.pas');
  FGone := 'B.pas';
  Tick('main');
  FFlow.RestoreNow;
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

initialization
  TDUnitX.RegisterTestFixture(TAtlasBranchSessionFlowTests);

end.
