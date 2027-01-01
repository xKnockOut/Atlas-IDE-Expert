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

{ TAtlasSearchVcsHistoryHostTests }

procedure TAtlasSearchVcsHistoryHostTests.Setup;
var
  mServices: TAtlasFindServices;
  mQuery: TAtlasSearchQuery;
begin
  FPending := nil;
  FAsked := 0;
  mServices := Default(TAtlasFindServices);
  mServices.Logic := TAtlasFindLogic.Create(nil, nil);
  mServices.VcsHistory := TAtlasFindVcsHistory.Create;
  mServices.ServerCommand :=
    function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean
    begin
      Inc(FAsked);
      FPending := ADone;
      Result := True;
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
  Assert.IsTrue(FHistory.List);
  Assert.AreEqual(1, FAsked);
  Assert.IsFalse(FHistory.List, 'läuft schon');
  Answer(cOpen);
  Assert.AreEqual(2, FAsked);
  Assert.AreNotEqual('', FSession.HistoryCounter);
  Answer(cComplete);
  Assert.AreEqual(2, FAsked);
end;

procedure TAtlasSearchVcsHistoryHostTests.AnswerAfterDropIsDropped;
begin
  FHistory.List;
  FHistory.Drop;
  Answer(cOpen);
  Assert.AreEqual(1, FAsked);
  Assert.AreEqual('', FSession.HistoryCounter);
end;

procedure TAtlasSearchVcsHistoryHostTests.AnswerAfterFreeIsDropped;
begin
  FHistory.List;
  FreeParts;
  // Auch die Dienste sind dann weg: Ein Zugriff fiele auf.
  UseFindServices(Default(TAtlasFindServices));
  Answer(cOpen);
  Assert.AreEqual(1, FAsked);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSearchVcsHistoryHostTests);

end.
