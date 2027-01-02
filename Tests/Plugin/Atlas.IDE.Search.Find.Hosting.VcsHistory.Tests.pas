/// <summary>Suche im Verlauf ohne IDE: Zeitscheiben, Zähler und Antworten nach Abbau der Suche.</summary>
/// <remarks>Das Testprogramm läuft außerhalb der IDE, der Reiter „Atlas-Suche“ fehlt.</remarks>
unit Atlas.IDE.Search.Find.Hosting.VcsHistory.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.IDE.Search.Find.Hosting.Session,
  Atlas.IDE.Search.Find.Hosting.MessageList,
  Atlas.IDE.Search.Find.Hosting.Counter,
  Atlas.IDE.Search.Find.Hosting.VcsHistory;

type
  /// <summary>Suche im Verlauf mit einem Server, der seine Antworten zurückhält.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TAtlasSearchVcsHistoryHostTests = class
  private
    FSession: TAtlasIdeSearchSession;
    FMessages: TAtlasIdeSearchMessages;
    FCounter: TAtlasIdeSearchCounter;
    FHistory: TAtlasIdeSearchVcsHistory;
    // Rückruf der letzten Anfrage und ihre Anzahl.
    FPending: TProc<string>;
    FAsked: Integer;
    // Uhr der Suche in Millisekunden.
    FNow: UInt64;
    // Nimmt der Server Anfragen an?
    FReachable: Boolean;
    // Argumente der letzten Anfrage.
    FArguments: string;
    /// <summary>Beantwortet die letzte Anfrage mit AJson.</summary>
    procedure Answer(const AJson: string);
    /// <summary>Gibt die Teile rückwärts frei, wie TAtlasIdeSearch.</summary>
    procedure FreeParts;
  public
    /// <summary>Legt die Teile mit einer Suche in der Unit an.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt Teile, Rückruf und Dienste frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Eine offene Antwort fragt die nächste Scheibe an, eine vollständige nicht.</summary>
    [Test]
    procedure OpenAnswerAsksNextSlice;
    /// <summary>Nach 200 Commits hält die Suche an; „Weitersuchen“ (noch einmal List) setzt sie dort fort, und bis zu
    /// den nächsten 200 fragt sie wieder von selbst weiter (#4310).</summary>
    [Test]
    procedure StopsAfterTwoHundredCommits;
    /// <summary>Nach einer Minute ohne Ende hält die Suche an; fortgesetzt zählt die Minute neu (#4310).</summary>
    [Test]
    procedure StopsAfterOneMinute;
    /// <summary>Abbrechen wirkt mit der laufenden Antwort; ihre Treffer bleiben, und die Suche lässt sich fortsetzen
    /// (#4310).</summary>
    [Test]
    procedure CancelStopsAfterTheRunningSlice;
    /// <summary>Ein anderer Suchtext während einer offenen Antwort: Sie verfällt, die neue Suche beginnt vorn (#4310).
    /// </summary>
    [Test]
    procedure OtherTextDropsTheOpenAnswer;
    /// <summary>Nach einem Fehlschlag setzt der nächste Aufruf die Suche fort, auch wenn der Server erst gar nicht
    /// erreichbar war (#4310).</summary>
    [Test]
    procedure FailedSearchStartsAgain;
    /// <summary>Eine fertige Suche beginnt nur auf Wunsch neu, und zwar von vorn (#4306).</summary>
    [Test]
    procedure FinishedSearchIsRenewedOnRequest;
    /// <summary>Auf Wunsch neu heißt nicht: eine laufende oder angehaltene Suche verwerfen (#4306).</summary>
    [Test]
    procedure OpenSearchIsNotRenewed;
    /// <summary>Nach dem Schließen der Leiste verfällt die Antwort.</summary>
    [Test]
    procedure AnswerAfterDropIsDropped;
    /// <summary>Nach der Freigabe fragt und schreibt die Antwort nichts mehr.</summary>
    [Test]
    procedure AnswerAfterFreeIsDropped;
  end;

implementation

uses
  Atlas.IDE.Search.Find.Contract,
  Atlas.IDE.Search.Find.Hosting.Services,
  Atlas.IDE.Search.Find.Providers.Logic,
  Atlas.IDE.Search.Find.Providers.VcsHistory;

const
  cOpen = '{"vcs":true,"root":"C:/p","complete":false,"stop":"timeLimit","start":"f00d","checked":2,"total":6,' +
    '"commits":[]}';
  cComplete = '{"vcs":true,"root":"C:/p","complete":true,"start":"f00d","checked":6,"total":6,"commits":[]}';

/// <summary>Offene Antwort mit ACommits Commits, geprüft bis AChecked von 1000.</summary>
function OpenWith(ACommits, AChecked: Integer): string;
var
  mCommits: TArray<string>;
  mIndex: Integer;
begin
  mCommits := nil;
  SetLength(mCommits, ACommits);
  for mIndex := 0 to High(mCommits) do
  begin
    mCommits[mIndex] := '{"revision":"c1","date":"2026-10-03","added":1,"removed":0}';
  end;
  Result := '{"vcs":true,"complete":false,"stop":"limit","start":"f00d","checked":' + IntToStr(AChecked) +
    ',"total":1000,"commits":[' + string.Join(',', mCommits) + ']}';
end;

{ TAtlasSearchVcsHistoryHostTests }

procedure TAtlasSearchVcsHistoryHostTests.Setup;
var
  mServices: TAtlasFindServices;
  mQuery: TAtlasSearchQuery;
begin
  FPending := nil;
  FAsked := 0;
  FArguments := '';
  FReachable := True;
  FNow := 1000;
  mServices := Default(TAtlasFindServices);
  mServices.Logic := TAtlasFindLogic.Create(nil, nil);
  mServices.VcsHistory := TAtlasFindVcsHistory.Create;
  mServices.ServerCommand :=
    function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean
    begin
      Inc(FAsked);
      FArguments := AArgumentsJson;
      FPending := nil;
      if FReachable then
      begin
        FPending := ADone;
      end;
      Result := FReachable;
    end;
  UseFindServices(mServices);
  FSession := TAtlasIdeSearchSession.Create(nil);
  mQuery := FSession.Last;
  mQuery.Text := 'ProcessMessages';
  mQuery.FileName := 'C:\p\uMain.pas';
  mQuery.Scope := TAtlasSearchScope.HistoryUnit;
  FSession.Last := mQuery;
  FMessages := TAtlasIdeSearchMessages.Create(FSession);
  FCounter := TAtlasIdeSearchCounter.Create(FSession);
  FHistory := TAtlasIdeSearchVcsHistory.Create(FSession, FMessages, FCounter);
  FHistory.Clock :=
    function: UInt64
    begin
      Result := FNow;
    end;
end;

procedure TAtlasSearchVcsHistoryHostTests.FreeParts;
begin
  FreeAndNil(FHistory);
  FreeAndNil(FCounter);
  FreeAndNil(FMessages);
  FreeAndNil(FSession);
end;

procedure TAtlasSearchVcsHistoryHostTests.TearDown;
begin
  FreeParts;
  FPending := nil;
  FArguments := '';
  UseFindServices(Default(TAtlasFindServices));
end;

procedure TAtlasSearchVcsHistoryHostTests.Answer(const AJson: string);
var
  mDone: TProc<string>;
begin
  // Die Antwort kann FPending mit der nächsten Anfrage überschreiben.
  mDone := FPending;
  FPending := nil;
  mDone(AJson);
end;

procedure TAtlasSearchVcsHistoryHostTests.OpenAnswerAsksNextSlice;
begin
  Assert.IsTrue(FHistory.List(False));
  Assert.AreEqual(1, FAsked);
  Assert.IsFalse(FHistory.List(False), 'läuft schon');
  Answer(cOpen);
  Assert.AreEqual(2, FAsked);
  Assert.AreNotEqual('', FSession.HistoryCounter);
  Answer(cComplete);
  Assert.AreEqual(2, FAsked);
end;

procedure TAtlasSearchVcsHistoryHostTests.StopsAfterTwoHundredCommits;
begin
  FHistory.List(False);
  Answer(OpenWith(199, 300));
  Assert.AreEqual(2, FAsked, 'noch keine 200');
  Answer(OpenWith(1, 310));
  Assert.AreEqual(2, FAsked, 'hält an');
  Assert.IsTrue(FHistory.List(False), 'Weitersuchen');
  Assert.AreEqual(3, FAsked);
  Assert.Contains(FArguments, '"skip":310');
  Answer(OpenWith(10, 400));
  Assert.AreEqual(4, FAsked, 'die nächsten 200 zählen neu');
end;

procedure TAtlasSearchVcsHistoryHostTests.StopsAfterOneMinute;
begin
  FHistory.List(False);
  Inc(FNow, 59999);
  Answer(OpenWith(0, 100));
  Assert.AreEqual(2, FAsked, 'knapp darunter');
  Inc(FNow, 1);
  Answer(OpenWith(0, 200));
  Assert.AreEqual(2, FAsked, 'hält an');
  Assert.IsTrue(FHistory.List(False));
  Inc(FNow, 1500);
  Answer(OpenWith(0, 300));
  Assert.AreEqual(4, FAsked, 'die Minute zählt neu');
end;

procedure TAtlasSearchVcsHistoryHostTests.CancelStopsAfterTheRunningSlice;
begin
  FHistory.List(False);
  FHistory.Cancel;
  Assert.IsFalse(FHistory.List(False), 'die Antwort steht noch aus');
  Answer(OpenWith(2, 50));
  Assert.AreEqual(1, FAsked);
  Assert.StartsWith('2 ', FSession.HistoryCounter);
  Assert.IsTrue(FHistory.List(False));
  Assert.AreEqual(2, FAsked);
  Assert.Contains(FArguments, '"skip":50');
  Answer(OpenWith(1, 60));
  Assert.AreEqual(3, FAsked, 'der Abbruch galt nur für die vorige Etappe');
end;

procedure TAtlasSearchVcsHistoryHostTests.OtherTextDropsTheOpenAnswer;
var
  mQuery: TAtlasSearchQuery;
  mOld: TProc<string>;
begin
  FHistory.List(False);
  mOld := FPending;
  mQuery := FSession.Last;
  mQuery.Text := 'HandleMessage';
  FSession.Last := mQuery;
  Assert.IsTrue(FHistory.List(False));
  Assert.AreEqual(2, FAsked);
  Assert.Contains(FArguments, 'HandleMessage');
  Assert.DoesNotContain(FArguments, '"skip"');
  mOld(OpenWith(3, 50));
  Assert.AreEqual(2, FAsked, 'die alte Suche fragt nicht weiter');
  Answer(OpenWith(1, 20));
  Assert.Contains(FArguments, '"skip":20', 'nur der Stand der neuen');
end;

procedure TAtlasSearchVcsHistoryHostTests.FailedSearchStartsAgain;
begin
  FReachable := False;
  FHistory.List(False);
  Assert.AreEqual(1, FAsked);
  FReachable := True;
  Assert.IsTrue(FHistory.List(False), 'Server war nicht erreichbar');
  Answer(OpenWith(1, 20));
  Answer('');
  Assert.AreEqual(3, FAsked, 'ohne Antwort hält sie an');
  Assert.IsTrue(FHistory.List(False));
  Assert.Contains(FArguments, '"skip":20', 'ab der letzten gelungenen Scheibe');
end;

procedure TAtlasSearchVcsHistoryHostTests.FinishedSearchIsRenewedOnRequest;
begin
  FHistory.List(False);
  Answer(cComplete);
  Assert.IsFalse(FHistory.List(False), 'Enter: steht fertig da');
  Assert.AreEqual(1, FAsked);
  Assert.IsTrue(FHistory.List(True), 'In Meldungen');
  Assert.AreEqual(2, FAsked);
  Assert.DoesNotContain(FArguments, '"start"', 'ab dem neuesten Commit');
  Answer('{"vcs":false,"message":"keine"}');
  Assert.IsFalse(FHistory.List(False));
  Assert.IsTrue(FHistory.List(True), 'inzwischen eine Arbeitskopie');
  Assert.AreEqual(3, FAsked);
end;

procedure TAtlasSearchVcsHistoryHostTests.OpenSearchIsNotRenewed;
begin
  FHistory.List(False);
  Assert.IsFalse(FHistory.List(True), 'läuft');
  Assert.AreEqual(1, FAsked);
  FHistory.Cancel;
  Answer(OpenWith(1, 20));
  Assert.IsTrue(FHistory.List(True));
  Assert.Contains(FArguments, '"skip":20', 'fortgesetzt');
end;

procedure TAtlasSearchVcsHistoryHostTests.AnswerAfterDropIsDropped;
begin
  FHistory.List(False);
  FHistory.Drop;
  Answer(cOpen);
  Assert.AreEqual(1, FAsked);
  Assert.AreEqual('', FSession.HistoryCounter);
end;

procedure TAtlasSearchVcsHistoryHostTests.AnswerAfterFreeIsDropped;
begin
  FHistory.List(False);
  FreeParts;
  // Auch die Dienste sind dann weg: Ein Zugriff fiele auf.
  UseFindServices(Default(TAtlasFindServices));
  Answer(cOpen);
  Assert.AreEqual(1, FAsked);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSearchVcsHistoryHostTests);

end.
