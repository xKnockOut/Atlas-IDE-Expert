/// <summary>Tests zum Lauf eines Befehls über mehrere Issues (#3804) gegen einen Anbieter mit festen Antworten.
/// </summary>
unit Atlas.IDE.Tracker.Issues.Internals.BulkRun.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Ergebnisse, Abbruch, Obergrenze und Ende nach Fehlern.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasBulkRunTests = class
  public
    /// <summary>Eine Ablehnung hält die übrigen nicht auf; jedes Issue bekommt sein Ergebnis.</summary>
    [Test]
    procedure MixedResults;
    /// <summary>Befehl und Kennungen kommen unverändert beim Anbieter an.</summary>
    [Test]
    procedure PassesCommandAndKeys;
    /// <summary>Ohne Antwort ist der Zustand unklar, und der Rest bleibt offen.</summary>
    [Test]
    procedure NoAnswerEndsRun;
    /// <summary>Ein ungültiges Token (401) trifft alle: Der Lauf hört auf.</summary>
    [Test]
    procedure UnauthorizedEndsRun;
    /// <summary>Überschrittenes Abfragelimit (429, bei GitHub auch 403 mit „rate limit“) beendet den Lauf.
    /// </summary>
    [Test]
    procedure RateLimitEndsRun;
    /// <summary>Fehler des Servers (ab 500) nach dem Senden: unklar. Nur wenn der Tracker nicht erreichbar ist (502 bis
    /// 504), hört der Lauf auf.</summary>
    [Test]
    procedure ServerErrorIsUnclear;
    /// <summary>War noch nichts gesendet, ist das Issue nicht geändert, auch ohne Antwort; der Lauf hört trotzdem auf.
    /// </summary>
    [Test]
    procedure NothingSentIsNeverUnclear;
    /// <summary>Ohne gültige Prüfung geht nichts an den Anbieter.</summary>
    [Test]
    procedure UncheckedCommandDoesNothing;
    /// <summary>Nach dem Abbruch wird nichts mehr begonnen.</summary>
    [Test]
    procedure CancelLeavesRestOpen;
    /// <summary>Über der Obergrenze bleibt der Rest offen, statt zu fehlen.</summary>
    [Test]
    procedure OnlyFiftyPerRun;
    /// <summary>Jedes fertige Issue wird mit seiner Stelle gemeldet.</summary>
    [Test]
    procedure StepReportsEachItem;
    /// <summary>Eine Ausnahme im Anbieter zählt wie eine fehlende Antwort.</summary>
    [Test]
    procedure ExceptionIsUnclear;
    /// <summary>Ohne Issues geschieht nichts.</summary>
    [Test]
    procedure EmptyListDoesNothing;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.BulkCommands,
  Atlas.IDE.Tracker.Issues.Internals.BulkRun,
  Atlas.IDE.Tracker.Issues.TestSupport;

const
  /// <summary>Befehl der Tests.</summary>
  cCommand = 'Sprint 42';
  /// <summary>Zeit je Issue.</summary>
  cTimeoutMs = 1000;

type
  /// <summary>Anbieter mit festen Antworten der Reihe nach; danach Ok.</summary>
  TFakeBulkCommands = class(TInterfacedObject, IAtlasTrackerBulkCommands)
  private
    /// <summary>Ergebnisse der Schreibzugriffe in der Reihenfolge der Aufrufe.</summary>
    FAnswers: TArray<TAtlasTrackerWriteResult>;
    /// <summary>Aufrufe als „Kennung: Befehl“.</summary>
    FCalls: TArray<string>;
    /// <summary>Wirft beim Schreiben eine Ausnahme.</summary>
    FRaises: Boolean;
    /// <summary>Scheitert schon vor dem Schreiben.</summary>
    FOnlyReads: Boolean;
  public
    /// <summary>Antwortet der Reihe nach mit AAnswers.</summary>
    constructor Create(const AAnswers: TArray<TAtlasTrackerWriteResult>);
    /// <inheritdoc/>
    function CheckCommand(const ACall: TAtlasTrackerCall; const AKeys: TArray<string>; const ACommand: string;
      ACaret: Integer; out ACheck: TAtlasCommandCheck; out AError: TAtlasCiFetchError): Boolean;
    /// <inheritdoc/>
    function RunCommand(const ACall: TAtlasTrackerCall; const AKey, ACommand: string): TAtlasBulkItem;
    /// <summary>Aufrufe als „Kennung: Befehl“.</summary>
    property Calls: TArray<string> read FCalls;
    /// <summary>Wirft beim Schreiben eine Ausnahme.</summary>
    property Raises: Boolean read FRaises write FRaises;
    /// <summary>Scheitert schon vor dem Schreiben.</summary>
    property OnlyReads: Boolean read FOnlyReads write FOnlyReads;
  end;

constructor TFakeBulkCommands.Create(const AAnswers: TArray<TAtlasTrackerWriteResult>);
begin
  inherited Create;
  FAnswers := AAnswers;
end;

function TFakeBulkCommands.CheckCommand(const ACall: TAtlasTrackerCall; const AKeys: TArray<string>;
  const ACommand: string; ACaret: Integer; out ACheck: TAtlasCommandCheck; out AError: TAtlasCiFetchError): Boolean;
begin
  ACheck := TAtlasCommandCheck.None(ACommand, ACaret);
  AError := TAtlasCiFetchError.None;
  Result := True;
end;

function TFakeBulkCommands.RunCommand(const ACall: TAtlasTrackerCall; const AKey, ACommand: string): TAtlasBulkItem;
var
  mAnswer: TAtlasTrackerWriteResult;
begin
  FCalls := FCalls + [AKey + ': ' + ACommand];
  if FRaises then
  begin
    raise EInvalidOpException.Create('Probe');
  end;
  mAnswer := TAtlasTrackerWriteResult.Ok;
  if Length(FCalls) <= Length(FAnswers) then
  begin
    mAnswer := FAnswers[High(FCalls)];
  end;
  if FOnlyReads then
  begin
    Result := TAtlasBulkItem.Unsent(AKey, mAnswer);
  end
  else
  begin
    Result := TAtlasBulkItem.Sent(AKey, mAnswer);
  end;
end;

/// <summary>Gültiger Befehl der Tests.</summary>
function Checked: TAtlasCommandCheck;
begin
  Result := TAtlasCommandCheck.None(cCommand, 0);
  Result.Valid := True;
end;

/// <summary>Kennungen ATL-1 bis ATL-ACount.</summary>
function KeysTo(ACount: Integer): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, ACount);
  for mIndex := 0 to ACount - 1 do
  begin
    Result[mIndex] := 'ATL-' + IntToStr(mIndex + 1);
  end;
end;

/// <summary>Fehler AError mit HTTP-Status AStatus und Text AMessage.</summary>
function Failed(AError: TAtlasCiFetchError; AStatus: Integer; const AMessage: string = ''): TAtlasTrackerWriteResult;
begin
  Result := TAtlasTrackerWriteResult.Failed(AError, AStatus, AMessage);
end;

/// <summary>Lauf über ACount Issues ohne Abbruch und Meldung.</summary>
function RunOver(const ACommands: IAtlasTrackerBulkCommands; ACount: Integer): TArray<TAtlasBulkItem>;
begin
  Result := TAtlasBulkRun.Run(ACommands, TAtlasTrackerCall.Create(YouTrackTarget, nil, cTimeoutMs), KeysTo(ACount),
    Checked, nil, nil);
end;

/// <summary>Ergebnisse als Buchstaben: o offen, g geändert, a abgelehnt, u unklar, s schon so.</summary>
function Shown(const AItems: TArray<TAtlasBulkItem>): string;
const
  cLetters: array[TAtlasBulkOutcome] of string = ('o', 'g', 'a', 'u', 's');
var
  mItem: TAtlasBulkItem;
begin
  Result := '';
  for mItem in AItems do
  begin
    Result := Result + cLetters[mItem.Outcome];
  end;
end;

/// <summary>AAnswer an zweiter Stelle von vier Issues ergibt AExpected nach ACalls Aufrufen; AOnlyReads: Dort war noch
/// nichts gesendet.</summary>
procedure AssertSecond(const AAnswer: TAtlasTrackerWriteResult; const AExpected: string; ACalls: Integer;
  AOnlyReads: Boolean = False);
var
  mObject: TFakeBulkCommands;
  mCommands: IAtlasTrackerBulkCommands;
  mAnswers: TArray<TAtlasTrackerWriteResult>;
begin
  SetLength(mAnswers, 2);
  mAnswers[0] := TAtlasTrackerWriteResult.Ok;
  mAnswers[1] := AAnswer;
  mObject := TFakeBulkCommands.Create(mAnswers);
  mObject.OnlyReads := AOnlyReads;
  mCommands := mObject;
  Assert.AreEqual(AExpected, Shown(RunOver(mCommands, 4)));
  Assert.AreEqual(ACalls, Integer(Length(mObject.Calls)), 'Aufrufe');
end;

{ TAtlasBulkRunTests }

procedure TAtlasBulkRunTests.MixedResults;
var
  mCommands: IAtlasTrackerBulkCommands;
  mAnswers: TArray<TAtlasTrackerWriteResult>;
  mItems: TArray<TAtlasBulkItem>;
begin
  SetLength(mAnswers, 3);
  mAnswers[0] := TAtlasTrackerWriteResult.Ok;
  mAnswers[1] := Failed(TAtlasCiFetchError.Unauthorized, 403, 'Kein Recht');
  mAnswers[2] := Failed(TAtlasCiFetchError.Invalid, 400, 'Unbekannter Wert');
  mCommands := TFakeBulkCommands.Create(mAnswers);
  mItems := RunOver(mCommands, 4);
  Assert.AreEqual('gaag', Shown(mItems));
  Assert.AreEqual('ATL-2', mItems[1].Key);
  Assert.AreEqual('Kein Recht', mItems[1].Result.Message);
  Assert.AreEqual(400, mItems[2].Result.Status);
end;

procedure TAtlasBulkRunTests.PassesCommandAndKeys;
var
  mObject: TFakeBulkCommands;
  mCommands: IAtlasTrackerBulkCommands;
begin
  mObject := TFakeBulkCommands.Create(nil);
  mCommands := mObject;
  RunOver(mCommands, 2);
  Assert.AreEqual('ATL-1: Sprint 42|ATL-2: Sprint 42', string.Join('|', mObject.Calls));
end;

procedure TAtlasBulkRunTests.NoAnswerEndsRun;
begin
  AssertSecond(Failed(TAtlasCiFetchError.Timeout, 0), 'guoo', 2);
  AssertSecond(Failed(TAtlasCiFetchError.Network, 0), 'guoo', 2);
  AssertSecond(Failed(TAtlasCiFetchError.Cancelled, 0), 'guoo', 2);
end;

procedure TAtlasBulkRunTests.UnauthorizedEndsRun;
begin
  AssertSecond(Failed(TAtlasCiFetchError.Unauthorized, 401), 'gaoo', 2);
end;

procedure TAtlasBulkRunTests.RateLimitEndsRun;
begin
  AssertSecond(Failed(TAtlasCiFetchError.Server, 429), 'gaoo', 2);
  AssertSecond(Failed(TAtlasCiFetchError.Unauthorized, 403, 'You have exceeded a secondary rate limit.'), 'gaoo', 2);
  AssertSecond(Failed(TAtlasCiFetchError.Unauthorized, 403, 'Must have admin rights'), 'gagg', 4);
end;

procedure TAtlasBulkRunTests.ServerErrorIsUnclear;
begin
  AssertSecond(Failed(TAtlasCiFetchError.Server, 502), 'guoo', 2);
  AssertSecond(Failed(TAtlasCiFetchError.Server, 503), 'guoo', 2);
  AssertSecond(Failed(TAtlasCiFetchError.Server, 504), 'guoo', 2);
  AssertSecond(Failed(TAtlasCiFetchError.Server, 500), 'gugg', 4);
end;

procedure TAtlasBulkRunTests.NothingSentIsNeverUnclear;
begin
  AssertSecond(Failed(TAtlasCiFetchError.Timeout, 0), 'saoo', 2, True);
  AssertSecond(Failed(TAtlasCiFetchError.Server, 503), 'saoo', 2, True);
  AssertSecond(Failed(TAtlasCiFetchError.Server, 500), 'sass', 4, True);
  AssertSecond(TAtlasTrackerWriteResult.Ok, 'ssss', 4, True);
end;

procedure TAtlasBulkRunTests.UncheckedCommandDoesNothing;
var
  mObject: TFakeBulkCommands;
  mCommands: IAtlasTrackerBulkCommands;
begin
  mObject := TFakeBulkCommands.Create(nil);
  mCommands := mObject;
  Assert.AreEqual('oo', Shown(TAtlasBulkRun.Run(mCommands, TAtlasTrackerCall.Create(YouTrackTarget, nil, cTimeoutMs),
    KeysTo(2), TAtlasCommandCheck.None(cCommand, 0), nil, nil)));
  Assert.AreEqual(0, Integer(Length(mObject.Calls)));
end;

procedure TAtlasBulkRunTests.CancelLeavesRestOpen;
var
  mObject: TFakeBulkCommands;
  mCommands: IAtlasTrackerBulkCommands;
  mItems: TArray<TAtlasBulkItem>;
begin
  mObject := TFakeBulkCommands.Create(nil);
  mCommands := mObject;
  mItems := TAtlasBulkRun.Run(mCommands, TAtlasTrackerCall.Create(YouTrackTarget, nil, cTimeoutMs), KeysTo(3),
    Checked, nil,
    function: Boolean
    begin
      Result := Length(mObject.Calls) = 1;
    end);
  Assert.AreEqual('goo', Shown(mItems));
  Assert.AreEqual('ATL-3', mItems[2].Key);
end;

procedure TAtlasBulkRunTests.OnlyFiftyPerRun;
var
  mObject: TFakeBulkCommands;
  mCommands: IAtlasTrackerBulkCommands;
  mItems: TArray<TAtlasBulkItem>;
begin
  mObject := TFakeBulkCommands.Create(nil);
  mCommands := mObject;
  mItems := RunOver(mCommands, TAtlasBulkRun.cMaxIssues + 1);
  Assert.AreEqual(50, Integer(Length(mObject.Calls)), 'Aufrufe');
  Assert.AreEqual(51, Integer(Length(mItems)), 'Ergebnisse');
  Assert.IsTrue(mItems[49].Outcome = TAtlasBulkOutcome.Changed, 'das 50.');
  Assert.IsTrue(mItems[50].Outcome = TAtlasBulkOutcome.Open, 'das 51.');
end;

procedure TAtlasBulkRunTests.StepReportsEachItem;
var
  mCommands: IAtlasTrackerBulkCommands;
  mAnswers: TArray<TAtlasTrackerWriteResult>;
  mSteps: string;
begin
  SetLength(mAnswers, 1);
  mAnswers[0] := Failed(TAtlasCiFetchError.NotFound, 404);
  mCommands := TFakeBulkCommands.Create(mAnswers);
  mSteps := '';
  TAtlasBulkRun.Run(mCommands, TAtlasTrackerCall.Create(YouTrackTarget, nil, cTimeoutMs), KeysTo(2), Checked,
    procedure(AIndex: Integer; AItem: TAtlasBulkItem)
    begin
      mSteps := mSteps + Format('%d %s %d;', [AIndex, AItem.Key, Ord(AItem.Outcome)]);
    end, nil);
  Assert.AreEqual('0 ATL-1 2;1 ATL-2 1;', mSteps);
end;

procedure TAtlasBulkRunTests.ExceptionIsUnclear;
var
  mObject: TFakeBulkCommands;
  mCommands: IAtlasTrackerBulkCommands;
  mItems: TArray<TAtlasBulkItem>;
begin
  mObject := TFakeBulkCommands.Create(nil);
  mObject.Raises := True;
  mCommands := mObject;
  mItems := RunOver(mCommands, 2);
  Assert.AreEqual('uo', Shown(mItems));
  Assert.IsTrue(mItems[0].Result.Error = TAtlasCiFetchError.Network);
end;

procedure TAtlasBulkRunTests.EmptyListDoesNothing;
var
  mCommands: IAtlasTrackerBulkCommands;
begin
  mCommands := TFakeBulkCommands.Create(nil);
  Assert.AreEqual(0, Integer(Length(RunOver(mCommands, 0))));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBulkRunTests);

end.
