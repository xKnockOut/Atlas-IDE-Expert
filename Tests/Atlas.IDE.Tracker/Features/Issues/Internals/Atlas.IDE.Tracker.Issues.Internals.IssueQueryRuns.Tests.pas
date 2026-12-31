unit Atlas.IDE.Tracker.Issues.Internals.IssueQueryRuns.Tests;

// Warteschlange der Abfragen für eigene Kacheln (#3807) ohne IDE und Netz: eine Anfrage zur Zeit, Rückruf erst nach
// der Rückkehr, keiner nach Cancel oder Stop.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Internals.IssueQueryRuns;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueQueryRunsTests = class
  private
    FRuns: TAtlasIssueQueryRuns;
    /// <summary>Was geschah, je mit Leerzeichen getrennt: "start:a", "abort:a", "done:a".</summary>
    FLog: string;
    /// <summary>Gestartete, noch nicht beendete Arbeit und ihr Ende im Hauptthread.</summary>
    FWork: TProc;
    FDone: TProc;
    /// <summary>Der Hintergrund nimmt nichts mehr an.</summary>
    FRefuses: Boolean;
    /// <summary>AText ans Protokoll hängen.</summary>
    procedure Note(const AText: string);
    /// <summary>Hintergrund ohne Thread: merkt sich Arbeit und Ende bis Finish.</summary>
    function Runner: TAtlasIssueQueryRunner;
    /// <summary>Anfrage AName ohne eigene Handlung im Rückruf.</summary>
    function Add(const AName: string): Integer; overload;
    /// <summary>Anfrage AName; AOnDone läuft im Rückruf.</summary>
    function Add(const AName: string; const AOnDone: TProc): Integer; overload;
    /// <summary>Die laufende Arbeit ausführen und ihr Ende zustellen.</summary>
    procedure Finish;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Während Add kommt nie ein Rückruf, auch nicht für Anfragen ohne Netz.</summary>
    [Test]
    procedure DeliversOnlyAfterTheReturn;
    [Test]
    procedure NumbersArePositiveAndRise;
    [Test]
    procedure RunsOneAtATimeInOrder;
    [Test]
    procedure CancelledWaitingRunNeverStarts;
    /// <summary>Verworfen, während sie läuft: abgebrochen, ohne Rückruf; die nächste beginnt erst nach ihrem Ende.
    /// </summary>
    [Test]
    procedure CancelledRunningRunIsNotDelivered;
    [Test]
    procedure UnknownAndFinishedNumbersAreIgnored;
    /// <summary>Tracker abgemeldet: Auch das schon eingereihte Ende einer Arbeit stellt nichts mehr zu.</summary>
    [Test]
    procedure StopDropsEverything;
    [Test]
    procedure NothingStartsAfterStop;
    /// <summary>Eine Ausnahme im Rückruf hält die nächste Anfrage nicht auf.</summary>
    [Test]
    procedure FailingCallbackDoesNotBlock;
    [Test]
    procedure CallbackMayAddAndStop;
    /// <summary>Hintergrund schon beendet: nichts bleibt hängen, nichts kommt an.</summary>
    [Test]
    procedure RefusedWorkIsDropped;
  end;

implementation

type
  /// <summary>Anfrage, die nur notiert, was mit ihr geschieht.</summary>
  TNotedStep = class(TInterfacedObject, IAtlasIssueQueryStep)
  private
    FName: string;
    FNote: TProc<string>;
    FOnDone: TProc;
  public
    constructor Create(const AName: string; const ANote: TProc<string>; const AOnDone: TProc);
    { IAtlasIssueQueryStep }
    procedure Execute;
    procedure Abort;
    procedure Deliver;
  end;

{ TNotedStep }

constructor TNotedStep.Create(const AName: string; const ANote: TProc<string>; const AOnDone: TProc);
begin
  inherited Create;
  FName := AName;
  FNote := ANote;
  FOnDone := AOnDone;
end;

procedure TNotedStep.Execute;
begin
  FNote('run:' + FName);
end;

procedure TNotedStep.Abort;
begin
  FNote('abort:' + FName);
end;

procedure TNotedStep.Deliver;
begin
  FNote('done:' + FName);
  if Assigned(FOnDone) then
  begin
    FOnDone();
  end;
end;

{ TAtlasIssueQueryRunsTests }

procedure TAtlasIssueQueryRunsTests.Setup;
begin
  FLog := '';
  FWork := nil;
  FDone := nil;
  FRefuses := False;
  FRuns := TAtlasIssueQueryRuns.Create(Runner());
end;

procedure TAtlasIssueQueryRunsTests.TearDown;
begin
  FreeAndNil(FRuns);
  FWork := nil;
  FDone := nil;
  FLog := '';
end;

procedure TAtlasIssueQueryRunsTests.Note(const AText: string);
begin
  FLog := Trim(FLog + ' ' + AText);
end;

function TAtlasIssueQueryRunsTests.Runner: TAtlasIssueQueryRunner;
begin
  Result :=
    function(const AWork, ADone: TProc): Boolean
    begin
      Result := not FRefuses;
      if Result then
      begin
        Assert.IsFalse(Assigned(FWork), 'Zwei Anfragen zugleich');
        FWork := AWork;
        FDone := ADone;
      end;
    end;
end;

function TAtlasIssueQueryRunsTests.Add(const AName: string): Integer;
begin
  Result := Add(AName, nil);
end;

function TAtlasIssueQueryRunsTests.Add(const AName: string; const AOnDone: TProc): Integer;
var
  mStep: IAtlasIssueQueryStep;
  mNote: TProc<string>;
begin
  mNote :=
    procedure(AText: string)
    begin
      Note(AText);
    end;
  mStep := TNotedStep.Create(AName, mNote, AOnDone);
  Result := FRuns.Add(mStep);
end;

procedure TAtlasIssueQueryRunsTests.Finish;
var
  mWork, mDone: TProc;
begin
  Assert.IsTrue(Assigned(FWork), 'Es läuft keine Anfrage');
  mWork := FWork;
  mDone := FDone;
  FWork := nil;
  FDone := nil;
  mWork();
  mDone();
end;

procedure TAtlasIssueQueryRunsTests.DeliversOnlyAfterTheReturn;
begin
  Add('a');
  Assert.AreEqual('', FLog);
  Finish;
  Assert.AreEqual('run:a done:a', FLog);
end;

procedure TAtlasIssueQueryRunsTests.NumbersArePositiveAndRise;
var
  mFirst: Integer;
begin
  mFirst := Add('a');
  Assert.IsTrue(mFirst > 0);
  Assert.IsTrue(Add('b') > mFirst);
end;

procedure TAtlasIssueQueryRunsTests.RunsOneAtATimeInOrder;
begin
  Add('a');
  Add('b');
  Add('c');
  Finish;
  Finish;
  Finish;
  Assert.AreEqual('run:a done:a run:b done:b run:c done:c', FLog);
  Assert.IsFalse(Assigned(FWork));
end;

procedure TAtlasIssueQueryRunsTests.CancelledWaitingRunNeverStarts;
var
  mSecond: Integer;
begin
  Add('a');
  mSecond := Add('b');
  Add('c');
  FRuns.Cancel(mSecond);
  Finish;
  Finish;
  Assert.AreEqual('run:a done:a run:c done:c', FLog);
end;

procedure TAtlasIssueQueryRunsTests.CancelledRunningRunIsNotDelivered;
var
  mFirst: Integer;
begin
  mFirst := Add('a');
  Add('b');
  FRuns.Cancel(mFirst);
  // Ein zweites Mal bricht nicht noch einmal ab.
  FRuns.Cancel(mFirst);
  Assert.AreEqual('abort:a', FLog);
  Finish;
  Finish;
  Assert.AreEqual('abort:a run:a run:b done:b', FLog);
end;

procedure TAtlasIssueQueryRunsTests.UnknownAndFinishedNumbersAreIgnored;
var
  mFirst: Integer;
begin
  mFirst := Add('a');
  FRuns.Cancel(0);
  FRuns.Cancel(-1);
  FRuns.Cancel(mFirst + 100);
  Finish;
  Add('b');
  FRuns.Cancel(mFirst);
  Finish;
  Assert.AreEqual('run:a done:a run:b done:b', FLog);
end;

procedure TAtlasIssueQueryRunsTests.StopDropsEverything;
begin
  Add('a');
  Add('b');
  FRuns.Stop;
  Assert.AreEqual('abort:a', FLog);
  Finish;
  Assert.AreEqual('abort:a run:a', FLog);
  Assert.IsFalse(Assigned(FWork));
end;

procedure TAtlasIssueQueryRunsTests.NothingStartsAfterStop;
begin
  FRuns.Stop;
  Assert.IsTrue(Add('a') > 0);
  Assert.IsFalse(Assigned(FWork));
  Assert.AreEqual('', FLog);
end;

procedure TAtlasIssueQueryRunsTests.FailingCallbackDoesNotBlock;
begin
  Add('a',
    procedure
    begin
      raise EArgumentException.Create('Rückruf gescheitert');
    end);
  Add('b');
  Assert.WillRaise(
    procedure
    begin
      Finish;
    end, EArgumentException);
  Finish;
  Assert.AreEqual('run:a done:a run:b done:b', FLog);
end;

procedure TAtlasIssueQueryRunsTests.CallbackMayAddAndStop;
begin
  Add('a',
    procedure
    begin
      Add('b',
        procedure
        begin
          FRuns.Stop;
        end);
      Add('c');
    end);
  Finish;
  Finish;
  Assert.AreEqual('run:a done:a run:b done:b abort:c', FLog);
  Finish;
  Assert.AreEqual('run:a done:a run:b done:b abort:c run:c', FLog);
end;

procedure TAtlasIssueQueryRunsTests.RefusedWorkIsDropped;
begin
  FRefuses := True;
  Assert.IsTrue(Add('a') > 0);
  Add('b');
  FRefuses := False;
  Add('c');
  Finish;
  Assert.AreEqual('run:c done:c', FLog);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssueQueryRunsTests);

end.
