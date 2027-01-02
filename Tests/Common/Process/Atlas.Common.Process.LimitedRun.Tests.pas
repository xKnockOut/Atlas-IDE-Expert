/// <summary>Tests von Atlas.Common.Process.LimitedRun: Prozesslauf mit Zeitlimit und Abbruch (#3932).</summary>
/// <remarks>
/// Normales Ende mit Exit-Code und den letzten Zeilen der Ausgabe, Ende durch das Zeitlimit, Abbruch von außen, ein
/// Prozess, der trotz Abbruchwunsch von selbst endet.</remarks>
unit Atlas.Common.Process.LimitedRun.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests der Klasse TLimitedRuns.</summary>
  [TestFixture]
  TLimitedRunTests = class
  public
    /// <summary>Endet der Prozess von selbst, zählen Exit-Code und Ausgabe; ohne Grenzen läuft nichts nebenher.
    /// </summary>
    [Test]
    procedure FinishedRunKeepsExitCodeAndLastLines;
    /// <summary>KeepLines = 0 behält die ganze Ausgabe.</summary>
    [Test]
    procedure KeepsAllLinesOnRequest;
    /// <summary>Nach dem Zeitlimit wird der Prozess beendet.</summary>
    [Test]
    procedure TimeoutStopsProcess;
    /// <summary>Der Abbruchwunsch beendet den Prozess.</summary>
    [Test]
    procedure CancelStopsProcess;
    /// <summary>Endet der Prozess trotz Abbruchwunsch von selbst, gilt sein Ergebnis.</summary>
    [Test]
    procedure FinishWinsOverLateCancel;
    /// <summary>Scheitert die Frage nach dem Abbruch, endet der Prozess, statt ohne Grenze weiterzulaufen.</summary>
    [Test]
    procedure FailingCancelRequestStopsProcess;
    /// <summary>#4600: Bricht jemand den Prozess direkt ab und nicht der Wächter, gilt der Lauf als abgebrochen.</summary>
    [Test]
    procedure CancelFromOutsideIsNotAFinish;
  end;

implementation

uses
  System.SysUtils,
  System.SyncObjs,
  Atlas.Common.Process.Contract,
  Atlas.Common.Process.LimitedRun,
  Atlas.Tests.Wait;

type
  /// <summary>Prozess, der ALines ausgibt und mit AExitCode endet, auf Wunsch erst nach Cancel.</summary>
  TScriptedProcess = class(TInterfacedObject, IProcessRunner)
  private
    /// <summary>Gesetzt durch Cancel.</summary>
    FCancelled: TEvent;
    /// <summary>Zeilen, die der Prozess ausgibt.</summary>
    FLines: Integer;
    /// <summary>Endet der Prozess nicht von selbst?</summary>
    FHangs: Boolean;
    /// <summary>Endet der Prozess trotz Cancel regulär?</summary>
    FIgnoresCancel: Boolean;
  public
    /// <summary>Prozess mit ALines Zeilen Ausgabe; AHangs: endet nicht von selbst.</summary>
    constructor Create(ALines: Integer; AHangs, AIgnoresCancel: Boolean);
    /// <summary>Gibt das Ereignis frei.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    function Run(const ARequest: TProcessRequest; const AOnLine: TProcessLineEvent): Integer;
    /// <inheritdoc/>
    procedure Cancel;
  end;

constructor TScriptedProcess.Create(ALines: Integer; AHangs, AIgnoresCancel: Boolean);
begin
  inherited Create;
  FCancelled := TEvent.Create(nil, True, False, '');
  FLines := ALines;
  FHangs := AHangs;
  FIgnoresCancel := AIgnoresCancel;
end;

destructor TScriptedProcess.Destroy;
begin
  FCancelled.Free;
  inherited Destroy;
end;

function TScriptedProcess.Run(const ARequest: TProcessRequest; const AOnLine: TProcessLineEvent): Integer;
const
  /// <summary>So lange wartet der Prozess höchstens auf Cancel.</summary>
  cGiveUpMs = 20000;
var
  mIndex: Integer;
begin
  Assert.IsTrue(ARequest.WholeTree, 'Cancel muss auch beenden, was der Prozess gestartet hat.');
  for mIndex := 1 to FLines do
  begin
    AOnLine(ARequest.Executable + ' ' + IntToStr(mIndex));
  end;
  if FHangs then
  begin
    Assert.IsTrue(FCancelled.WaitFor(cGiveUpMs) = wrSignaled, 'Der Prozess wurde nicht beendet.');
    if not FIgnoresCancel then
    begin
      raise EProcessCancelled.Create('beendet');
    end;
  end;
  Result := 7;
end;

procedure TScriptedProcess.Cancel;
begin
  FCancelled.SetEvent;
end;

/// <summary>Führt den nachgestellten Prozess mit den Grenzen ALimits aus.</summary>
function RunScript(ALines: Integer; AHangs, AIgnoresCancel: Boolean; const ALimits: TRunLimits): TLimitedRun;
var
  mProcess: IProcessRunner;
  mRequest: TProcessRequest;
begin
  mProcess := TScriptedProcess.Create(ALines, AHangs, AIgnoresCancel);
  mRequest := Default(TProcessRequest);
  mRequest.Executable := 'dcc';
  Result := TLimitedRuns.Run(mProcess, mRequest, ALimits);
end;

procedure TLimitedRunTests.FinishedRunKeepsExitCodeAndLastLines;
var
  mRun: TLimitedRun;
begin
  mRun := RunScript(TRunLimits.cKeptLines + 2, False, False, TRunLimits.Make(0, nil));
  Assert.AreEqual(Ord(TLimitedRunEnd.Finished), Ord(mRun.EndKind));
  Assert.AreEqual(7, mRun.ExitCode);
  Assert.AreEqual(TRunLimits.cKeptLines, Integer(Length(mRun.Output)));
  Assert.AreEqual('dcc 3', mRun.Output[0]);
  Assert.AreEqual('dcc 42', mRun.Output[High(mRun.Output)]);
end;

procedure TLimitedRunTests.KeepsAllLinesOnRequest;
var
  mLimits: TRunLimits;
  mRun: TLimitedRun;
begin
  mLimits := TRunLimits.Make(60000, nil);
  mLimits.KeepLines := 0;
  mRun := RunScript(100, False, False, mLimits);
  Assert.AreEqual(100, Integer(Length(mRun.Output)));
end;

procedure TLimitedRunTests.TimeoutStopsProcess;
var
  mRun: TLimitedRun;
begin
  mRun := RunScript(1, True, False, TRunLimits.Make(50, nil));
  Assert.AreEqual(Ord(TLimitedRunEnd.TimedOut), Ord(mRun.EndKind));
  Assert.AreEqual(TLimitedRun.cNoExitCode, mRun.ExitCode);
  Assert.AreEqual('dcc 1', mRun.Output[0], 'was bis dahin kam');
end;

procedure TLimitedRunTests.CancelStopsProcess;
begin
  Assert.AreEqual(Ord(TLimitedRunEnd.Cancelled),
    Ord(RunScript(0, True, False, TRunLimits.Make(60000, TTestCondition.Always())).EndKind));
end;

procedure TLimitedRunTests.FinishWinsOverLateCancel;
var
  mRun: TLimitedRun;
begin
  mRun := RunScript(0, True, True, TRunLimits.Make(0, TTestCondition.Always()));
  Assert.AreEqual(Ord(TLimitedRunEnd.Finished), Ord(mRun.EndKind));
  Assert.AreEqual(7, mRun.ExitCode);
end;

procedure TLimitedRunTests.FailingCancelRequestStopsProcess;
var
  mFails: TFunc<Boolean>;
  mRun: TLimitedRun;
begin
  mFails :=
    function: Boolean
    begin
      raise EInvalidOpException.Create('keine Antwort');
    end;
  mRun := RunScript(1, True, False, TRunLimits.Make(60000, mFails));
  Assert.AreEqual(Ord(TLimitedRunEnd.Cancelled), Ord(mRun.EndKind));
  Assert.AreEqual('dcc 1|keine Antwort', string.Join('|', mRun.Output));
end;

procedure TLimitedRunTests.CancelFromOutsideIsNotAFinish;
var
  mScript: TScriptedProcess;
  mProcess: IProcessRunner;
  mRequest: TProcessRequest;
  mRun: TLimitedRun;
begin
  mScript := TScriptedProcess.Create(1, True, False);
  mProcess := mScript;
  mScript.Cancel;
  mRequest := Default(TProcessRequest);
  mRequest.Executable := 'dcc';
  mRun := TLimitedRuns.Run(mProcess, mRequest, TRunLimits.Make(0, nil));
  Assert.AreEqual(Ord(TLimitedRunEnd.Cancelled), Ord(mRun.EndKind));
  Assert.AreEqual(TLimitedRun.cNoExitCode, mRun.ExitCode);
end;

initialization
  TDUnitX.RegisterTestFixture(TLimitedRunTests);

end.
