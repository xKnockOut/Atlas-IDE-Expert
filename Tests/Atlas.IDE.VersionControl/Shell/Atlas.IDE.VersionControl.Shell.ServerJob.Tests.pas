/// <summary>Tests der Befehle, die im Server als Auftrag mit Fortschritt laufen (#2587, #2589).</summary>
unit Atlas.IDE.VersionControl.Shell.ServerJob.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.IDE.VersionControl.Shell.ServerJob;

type
  /// <summary>Antwort ohne Umweg, Nachfragen, Abbruch und Ausfall des Servers.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasVcsServerJobTests = class
  private const
    /// <summary>Stand eines Auftrags.</summary>
    cPending = '{"pending":true,"run":"r1","stage":"reading","done":5,"total":9}';
  private
    /// <summary>Der Server läuft.</summary>
    FServer: Boolean;
    /// <summary>Der Aufrufer will die Antwort noch.</summary>
    FWanted: Boolean;
    /// <summary>Argumente aller Anfragen, mit „|“ dahinter.</summary>
    FAsked: string;
    /// <summary>Gehörte Schritte und Antworten.</summary>
    FHeard: string;
    /// <summary>Rückruf der letzten Anfrage, die keinen Auftrag abbricht.</summary>
    FReply: TProc<string>;
    /// <summary>Beginnt den Befehl mit den Argumenten „[{}]“.</summary>
    function Run: Boolean;
    /// <summary>Beantwortet die offene Anfrage mit AAnswer.</summary>
    procedure Reply(const AAnswer: string);
  public
    /// <summary>Server läuft, Antwort erwünscht.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt Rückruf und Texte frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Eine fertige Antwort kommt unverändert an.</summary>
    [Test]
    procedure AnswerArrivesAsItIs;
    /// <summary>Zu einem Stand meldet er den Fortschritt und fragt mit der Kennung weiter bis zur Antwort.</summary>
    [Test]
    procedure PendingAsksOn;
    /// <summary>Will der Aufrufer nicht mehr, wird der Auftrag abgebrochen, und die Antwort ist leer.</summary>
    [Test]
    procedure UnwantedIsCancelled;
    /// <summary>Läuft der Server nicht, kommt nichts; fällt er unterwegs aus, ist die Antwort leer.</summary>
    [Test]
    procedure MissingServer;
    /// <summary>Eine lange Antwort gilt nie als Stand, auch wenn sie so aussieht.</summary>
    [Test]
    procedure LongAnswerIsNoProgress;
  end;

implementation

{ TAtlasVcsServerJobTests }

procedure TAtlasVcsServerJobTests.Setup;
begin
  FServer := True;
  FWanted := True;
  FAsked := '';
  FHeard := '';
end;

procedure TAtlasVcsServerJobTests.TearDown;
begin
  FReply := nil;
  FAsked := '';
  FHeard := '';
end;

function TAtlasVcsServerJobTests.Run: Boolean;
begin
  Result := TAtlasVcsServerJob.Run(
    function(const AArguments: string; const ADone: TProc<string>): Boolean
    begin
      Result := FServer;
      if FServer then
      begin
        FAsked := FAsked + AArguments + '|';
        if not AArguments.Contains('cancel') then
        begin
          FReply := ADone;
        end;
      end;
    end, '[{}]',
    function(AStage: string; ADone, ATotal: Integer): Boolean
    begin
      FHeard := FHeard + Format('%s %d/%d|', [AStage, ADone, ATotal]);
      Result := FWanted;
    end,
    procedure(AAnswer: string)
    begin
      FHeard := FHeard + 'fertig:' + AAnswer + '|';
    end);
end;

procedure TAtlasVcsServerJobTests.Reply(const AAnswer: string);
var
  mReply: TProc<string>;
begin
  mReply := FReply;
  FReply := nil;
  mReply(AAnswer);
end;

procedure TAtlasVcsServerJobTests.AnswerArrivesAsItIs;
begin
  Assert.IsTrue(Run);
  Reply('{"vcs":true}');
  Assert.AreEqual('fertig:{"vcs":true}|', FHeard);
  Assert.AreEqual('[{}]|', FAsked);
  Run;
  Reply('');
  Assert.AreEqual('fertig:{"vcs":true}|fertig:|', FHeard);
end;

procedure TAtlasVcsServerJobTests.PendingAsksOn;
begin
  Run;
  Reply(cPending);
  Reply(cPending.Replace('5', '7'));
  Reply('{"vcs":true}');
  Assert.AreEqual('reading 5/9|reading 7/9|fertig:{"vcs":true}|', FHeard);
  Assert.AreEqual('[{}]|[{"run":"r1"}]|[{"run":"r1"}]|', FAsked);
end;

procedure TAtlasVcsServerJobTests.UnwantedIsCancelled;
begin
  Run;
  FWanted := False;
  Reply(cPending);
  Assert.AreEqual('reading 5/9|fertig:|', FHeard);
  Assert.AreEqual('[{}]|[{"run":"r1","cancel":true}]|', FAsked);
  Assert.IsFalse(Assigned(FReply), 'nicht weitergefragt');
end;

procedure TAtlasVcsServerJobTests.MissingServer;
begin
  FServer := False;
  Assert.IsFalse(Run);
  Assert.AreEqual('', FHeard);
  FServer := True;
  Assert.IsTrue(Run);
  FServer := False;
  Reply(cPending);
  Assert.AreEqual('reading 5/9|fertig:|', FHeard);
end;

procedure TAtlasVcsServerJobTests.LongAnswerIsNoProgress;
var
  mAnswer: string;
begin
  mAnswer := '{"pending":true,"text":"' + StringOfChar('x', 2000) + '"}';
  Run;
  Reply(mAnswer);
  Assert.AreEqual('fertig:' + mAnswer + '|', FHeard);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasVcsServerJobTests);

end.
