unit Core.CoverageMeasure.Tests;

// Tests der Teilmessung der Testabdeckung (#4052, measure_test_coverage und --measure-coverage) mit einem
// nachgestellten Measure-Coverage.sh: Aufruf im Hintergrund mit Bereich, Testliste und Zeitgrenze, kein zweiter Start
// während eines Laufs, Stand eines laufenden und eines beendeten Laufs (mit der Abdeckung des Bereichs), abgebrochener
// Lauf mit dem Bericht eines früheren, Testliste ohne Vergleich mit den Untergrenzen, belegte Sperre, Aufruffehler,
// Verfügbarkeit nur mit dem Skript im Arbeitsordner und der Lauf im Vordergrund der Kommandozeile.

interface

uses
  DUnitX.TestFramework,
  System.SysUtils,
  System.JSON,
  Atlas.Common.Process.Contract,
  Core.CoverageMeasure;

type
  [TestFixture]
  TCoverageMeasureTests = class
  private
    FRoot: string;
    FCalls: TArray<TProcessRequest>;
    FExitCode: Integer;
    FOutput: TArray<string>;
    FRunning: Boolean;
    /// <summary>Hält eine Messung die Sperrdatei?</summary>
    FLocked: Boolean;
    /// <summary>Wie Measure-Coverage.sh --background: Prozess 4711, Anfrage in measure.info.</summary>
    FWriteState: Boolean;
    function Folder: string;
    procedure Put(const AName, AText: string);
    function Host: TCoverageMeasureHost;
    function Request: TCoverageMeasureRequest;
    /// <summary>Antwort als JSON; Assert, dass sie ohne Fehler kam.</summary>
    function RunJson(const ARequest: TCoverageMeasureRequest): TJSONObject;
    /// <summary>Beendeter Lauf mit Exit-Code AExit und Anfrage AInfo; im Ordner liegt ein Bericht.</summary>
    procedure PutFinished(AExit: Integer; const AInfo: string);
    /// <summary>Stand des letzten Laufs als Markdown.</summary>
    function StatusText: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Bereich und Zeitgrenze: bash Measure-Coverage.sh --background --timeout 30m --area … Ordner im
    /// Repository; Antwort started mit Prozess und Zahl der Testunits.</summary>
    [Test]
    procedure StartsAreaInBackground;
    /// <summary>Testunits: Liste im Ordner der Teilmessung, Aufruf mit --list.</summary>
    [Test]
    procedure StartsTestListInBackground;
    /// <summary>Läuft eine Messung (Prozess lebt, kein measure.exit), startet keine zweite; Antwort running mit den
    /// letzten Zeilen des Protokolls.</summary>
    [Test]
    procedure DoesNotStartWhileRunning;
    /// <summary>Beendeter Lauf mit status: Exit-Code und die Abdeckung des Bereichs wie get_test_coverage.</summary>
    [Test]
    procedure ReportsFinishedRunWithCoverage;
    /// <summary>Endet ein Lauf ohne eigenen Bericht (Zeitgrenze, Übersetzungsfehler, Absturz), nennt die Antwort keine
    /// Abdeckung: Der Bericht im Ordner stammt von einem früheren Lauf. Unter der Untergrenze (4) steht sie da.
    /// </summary>
    [Test]
    [TestCase('Zeitgrenze', '6,False')]
    [TestCase('Übersetzen gescheitert', '3,False')]
    [TestCase('Absturz', '217,False')]
    [TestCase('unter der Untergrenze', '4,True')]
    procedure CoverageOnlyFromCompletedRun(AExit: Integer; AExpected: Boolean);
    /// <summary>Lauf über eine Testliste: Abdeckung ohne Untergrenze und Abstand, denn kein Bereich ist vollständig
    /// gemessen; der Hinweis sagt das. Ein Lauf über einen Bereich nennt beide.</summary>
    [Test]
    procedure TestListIsNotComparedWithFloors;
    /// <summary>Verfügbar nur mit Measure-Coverage.sh im Arbeitsordner und valgrind im Suchpfad, nie unter Windows.
    /// </summary>
    [Test]
    procedure SupportedNeedsScriptAndValgrind;
    /// <summary>status ohne Lauf: none; der Prozess ist weg, ohne measure.exit: aborted.</summary>
    [Test]
    procedure ReportsNoneAndAborted;
    /// <summary>Nach einem harten Abbruch trägt ein fremder Prozess die Nummer aus measure.pid (#4322): Ohne gehaltene
    /// Sperrdatei gilt die Messung als abgebrochen, und die nächste startet.</summary>
    [Test]
    procedure ReusedProcessIdDoesNotBlock;
    /// <summary>Der Host der Plattform fragt die Sperrdatei mit flock und legt sie dabei nicht an.</summary>
    [Test]
    procedure ProcessHostAsksTheLockFile;
    /// <summary>Exit-Code 5 des Skripts (Sperre einer anderen Messung): busy, kein Fehler.</summary>
    [Test]
    procedure ReportsBusyLock;
    /// <summary>Exit-Code 2 (unbekannter Bereich): Fehler mit der Ausgabe des Skripts; ohne area und tests Fehler
    /// ohne Aufruf.</summary>
    [Test]
    procedure FailsOnScriptErrorOrMissingTarget;
    /// <summary>Markdown nennt Prozess, Bereich, Ordner und den Weg zum Ergebnis.</summary>
    [Test]
    procedure WritesMarkdown;
    /// <summary>Kommandozeile: Lauf im Vordergrund ohne --background, Zeilen weitergereicht, Exit-Code des Skripts.
    /// </summary>
    [Test]
    procedure RunsInForeground;
    /// <summary>ProcessHost: der eigene Prozess läuft, Aufrufe gehen an den Prozessläufer.</summary>
    [Test]
    procedure ProcessHostUsesPlatform;
  end;

implementation

uses
  System.IOUtils,
  System.Generics.Collections,
  Atlas.Tests.TempFolder,
  Framework.Server;

type
  TRecordingProcess = class(TInterfacedObject, IProcessRunner)
  private
    FCalls: Integer;
    /// <summary>Exit-Code jedes Aufrufs; 7 = Vorgabe.</summary>
    FExitCode: Integer;
    /// <summary>Letzter Aufruf mit Argumenten.</summary>
    FCommand: string;
  public
    /// <summary>Läufer mit Exit-Code 7.</summary>
    constructor Create;
    function Run(const ARequest: TProcessRequest; const AOnLine: TProcessLineEvent): Integer;
    procedure Cancel;
  end;

constructor TRecordingProcess.Create;
begin
  inherited Create;
  FExitCode := 7;
end;

function TRecordingProcess.Run(const ARequest: TProcessRequest; const AOnLine: TProcessLineEvent): Integer;
begin
  Inc(FCalls);
  FCommand := string.Join(' ', [ARequest.Executable] + ARequest.Arguments);
  if Assigned(AOnLine) then
  begin
    AOnLine(ARequest.Executable);
  end;
  Result := FExitCode;
end;

procedure TRecordingProcess.Cancel;
begin
  // Der Läufer startet nichts, was zu beenden wäre.
end;

const
  cLines =
    '{"format":1,"units":[{"unit":"Kunden","area":"Atlas.Foo","file":"Src/Kunden.pas",' +
    '"lines":[5,6,9],"executed":[5]}]}';

procedure TCoverageMeasureTests.Setup;
begin
  FRoot := TPath.Combine(TPath.GetTempPath, 'AtlasCoverageMeasure' + IntToStr(Random(1000000)));
  TDirectory.CreateDirectory(FRoot);
  FCalls := nil;
  FExitCode := 0;
  FOutput := ['[Measure-Coverage] 3 Testunits: Atlas.Foo', '4711'];
  FRunning := True;
  FLocked := True;
  FWriteState := True;
end;

procedure TCoverageMeasureTests.TearDown;
begin
  TTestTempFolder.Remove(FRoot);
  // DUnitX behält die Instanz bis zum Programmende: Der Leckmonitor zählte die Felder sonst zum Test.
  FCalls := nil;
  FOutput := nil;
end;

function TCoverageMeasureTests.Folder: string;
begin
  Result := TCoverageMeasure.FolderOf(FRoot);
end;

procedure TCoverageMeasureTests.Put(const AName, AText: string);
begin
  TDirectory.CreateDirectory(Folder);
  TFile.WriteAllText(TPath.Combine(Folder, AName), AText);
end;

function TCoverageMeasureTests.Host: TCoverageMeasureHost;
begin
  Result := Default(TCoverageMeasureHost);
  Result.Run :=
    function(const ARequest: TProcessRequest; const AOnLine: TProcessLineEvent): Integer
    var
      mLine: string;
    begin
      FCalls := FCalls + [ARequest];
      if FWriteState and (FExitCode = 0) then
      begin
        Put('measure.pid', '4711'#10);
        Put('measure.info', 'area=Atlas.Foo'#10'tests=3'#10'timeout=30m'#10'started=2026-12-17T10:00:00Z'#10);
      end;
      for mLine in FOutput do
      begin
        AOnLine(mLine);
      end;
      Result := FExitCode;
    end;
  Result.Running :=
    function(APid: Cardinal): Boolean
    begin
      Result := FRunning and (APid = 4711);
    end;
  Result.Locked :=
    function(ALock: string): Boolean
    begin
      Result := FLocked and (ALock = TPath.Combine(FRoot, TCoverageMeasure.cLock));
    end;
end;

function TCoverageMeasureTests.Request: TCoverageMeasureRequest;
begin
  Result := Default(TCoverageMeasureRequest);
  Result.Root := FRoot;
  Result.Area := 'Atlas.Foo';
  Result.TimeoutMinutes := 30;
  Result.Json := True;
end;

function TCoverageMeasureTests.RunJson(const ARequest: TCoverageMeasureRequest): TJSONObject;
var
  mFailed: Boolean;
  mText: string;
begin
  mText := TCoverageMeasure.Run(ARequest, Host, mFailed);
  Assert.IsFalse(mFailed, mText);
  Result := TJSONObject.ParseJSONValue(mText) as TJSONObject;
  Assert.IsNotNull(Result, mText);
end;

procedure TCoverageMeasureTests.StartsAreaInBackground;
var
  mJson: TJSONObject;
begin
  mJson := RunJson(Request);
  try
    Assert.AreEqual(1, Integer(Length(FCalls)));
    Assert.AreEqual('bash', FCalls[0].Executable);
    Assert.AreEqual(FRoot, FCalls[0].WorkingDir);
    Assert.AreEqual(string.Join('|', [TPath.Combine(FRoot, 'Tools' + PathDelim + 'Linux' + PathDelim +
      'Measure-Coverage.sh'), '--background', '--timeout', '30m', '--area', 'Atlas.Foo', Folder]),
      string.Join('|', FCalls[0].Arguments));
    Assert.AreEqual('started', mJson.GetValue<string>('state'));
    Assert.AreEqual(4711, mJson.GetValue<Integer>('pid'));
    Assert.AreEqual(3, mJson.GetValue<Integer>('tests'));
    Assert.AreEqual('Atlas.Foo', mJson.GetValue<string>('area'));
    Assert.AreEqual(Folder, mJson.GetValue<string>('folder'));
  finally
    mJson.Free;
  end;
end;

procedure TCoverageMeasureTests.StartsTestListInBackground;
var
  mRequest: TCoverageMeasureRequest;
  mArguments: TArray<string>;
begin
  mRequest := Request;
  mRequest.Area := '';
  mRequest.Tests := ['Atlas.Foo.Tests', 'Atlas.Bar.Tests'];
  RunJson(mRequest).Free;
  Assert.AreEqual(1, Integer(Length(FCalls)));
  mArguments := FCalls[0].Arguments;
  Assert.AreEqual('--list', mArguments[4]);
  Assert.AreEqual('Atlas.Foo.Tests'#10'Atlas.Bar.Tests'#10, TFile.ReadAllText(mArguments[5]));
  Assert.AreEqual(Folder, mArguments[6]);
end;

procedure TCoverageMeasureTests.DoesNotStartWhileRunning;
var
  mJson: TJSONObject;
begin
  Put('measure.pid', '4711'#10);
  Put('measure.info', 'area=Atlas.Bar'#10'tests=7'#10'timeout=60m'#10'started=2026-12-17T09:00:00Z'#10);
  Put('measure.log', 'eins'#10'zwei'#10'drei'#10);
  mJson := RunJson(Request);
  try
    Assert.AreEqual(0, Integer(Length(FCalls)));
    Assert.AreEqual('running', mJson.GetValue<string>('state'));
    Assert.AreEqual('Atlas.Bar', mJson.GetValue<string>('area'));
    Assert.AreEqual(7, mJson.GetValue<Integer>('tests'));
    Assert.AreEqual('2026-12-17T09:00:00Z', mJson.GetValue<string>('started'));
    Assert.AreEqual('drei', mJson.GetValue<TJSONArray>('log').Items[2].Value);
  finally
    mJson.Free;
  end;
end;

procedure TCoverageMeasureTests.ReportsFinishedRunWithCoverage;
var
  mRequest: TCoverageMeasureRequest;
  mJson: TJSONObject;
begin
  Put('measure.pid', '4711'#10);
  Put('measure.info', 'area=Atlas.Foo'#10'tests=3'#10);
  Put('measure.exit', '0'#10);
  Put('coverage-lines.json', cLines);
  FRunning := False;
  mRequest := Request;
  mRequest.StatusOnly := True;
  mJson := RunJson(mRequest);
  try
    Assert.AreEqual(0, Integer(Length(FCalls)));
    Assert.AreEqual('done', mJson.GetValue<string>('state'));
    Assert.AreEqual(0, mJson.GetValue<Integer>('exitCode'));
    Assert.IsTrue(mJson.GetValue<TJSONObject>('coverage').GetValue<Boolean>('report'));
    Assert.AreEqual('Atlas.Foo', mJson.GetValue<TJSONObject>('coverage').GetValue<string>('area'));
  finally
    mJson.Free;
  end;
end;

procedure TCoverageMeasureTests.PutFinished(AExit: Integer; const AInfo: string);
begin
  Put('measure.pid', '4711'#10);
  Put('measure.info', AInfo);
  Put('measure.exit', IntToStr(AExit) + #10);
  Put('coverage-lines.json', cLines);
  FRunning := False;
end;

function TCoverageMeasureTests.StatusText: string;
var
  mRequest: TCoverageMeasureRequest;
  mFailed: Boolean;
begin
  mRequest := Request;
  mRequest.StatusOnly := True;
  mRequest.Json := False;
  Result := TCoverageMeasure.Run(mRequest, Host, mFailed);
  Assert.IsFalse(mFailed, Result);
end;

procedure TCoverageMeasureTests.CoverageOnlyFromCompletedRun(AExit: Integer; AExpected: Boolean);
var
  mRequest: TCoverageMeasureRequest;
  mJson: TJSONObject;
begin
  PutFinished(AExit, 'area=Atlas.Foo'#10'tests=3'#10);
  mRequest := Request;
  mRequest.StatusOnly := True;
  mJson := RunJson(mRequest);
  try
    Assert.AreEqual(AExit, mJson.GetValue<Integer>('exitCode'));
    Assert.AreEqual(AExpected, mJson.FindValue('coverage') <> nil, mJson.ToJSON);
  finally
    mJson.Free;
  end;
  Assert.AreEqual(AExpected, Pos('33.3 %', StatusText) > 0, StatusText);
end;

procedure TCoverageMeasureTests.TestListIsNotComparedWithFloors;
const
  cHint = 'Nur die genannten Testunits';
var
  mRequest: TCoverageMeasureRequest;
  mJson: TJSONObject;
  mAreas: TJSONArray;
begin
  TDirectory.CreateDirectory(TPath.Combine(FRoot, 'Tools' + PathDelim + 'Linux'));
  TFile.WriteAllText(TPath.Combine(FRoot, 'Tools' + PathDelim + 'Linux' + PathDelim + 'CoverageBaseline.json'),
    '{"tolerance": 0.3, "total": 90.0, "areas": {"Atlas.Foo": 80.0}}');
  PutFinished(0, 'list=/repo/request.txt'#10'tests=2'#10);
  Assert.Contains(StatusText, '| Atlas.Foo | 33.3 % | – | – | 1 |');
  Assert.Contains(StatusText, cHint);
  mRequest := Request;
  mRequest.StatusOnly := True;
  mJson := RunJson(mRequest);
  try
    mAreas := mJson.GetValue<TJSONObject>('coverage').GetValue<TJSONArray>('areas');
    Assert.IsNull(TJSONObject(mAreas.Items[0]).FindValue('floor'), mJson.ToJSON);
    Assert.IsNull(TJSONObject(mAreas.Items[0]).FindValue('gap'), mJson.ToJSON);
  finally
    mJson.Free;
  end;
  PutFinished(4, 'area=Atlas.Foo'#10'tests=2'#10);
  Assert.Contains(StatusText, '80.0 %');
  Assert.DoesNotContain(StatusText, cHint);
end;

procedure TCoverageMeasureTests.SupportedNeedsScriptAndValgrind;
var
  mBin: string;
begin
  mBin := TPath.Combine(FRoot, 'bin');
  TDirectory.CreateDirectory(mBin);
  TFile.WriteAllText(TPath.Combine(mBin, 'valgrind'), '');
  Assert.IsFalse(TCoverageMeasure.Supported(FRoot, mBin), 'ohne das Skript im Arbeitsordner');
  TDirectory.CreateDirectory(TPath.Combine(FRoot, 'Tools' + PathDelim + 'Linux'));
  TFile.WriteAllText(TPath.Combine(FRoot, TCoverageMeasure.cScript), '');
  Assert.IsFalse(TCoverageMeasure.Supported(FRoot, TPath.Combine(FRoot, 'leer')), 'ohne valgrind');
{$IFDEF MSWINDOWS}
  Assert.IsFalse(TCoverageMeasure.Supported(FRoot, mBin), 'nie unter Windows');
{$ELSE}
  Assert.IsTrue(TCoverageMeasure.Supported(FRoot, mBin));
{$ENDIF}
end;

procedure TCoverageMeasureTests.ReportsNoneAndAborted;
var
  mRequest: TCoverageMeasureRequest;
  mJson: TJSONObject;
begin
  mRequest := Request;
  mRequest.StatusOnly := True;
  mJson := RunJson(mRequest);
  try
    Assert.AreEqual('none', mJson.GetValue<string>('state'));
  finally
    mJson.Free;
  end;
  Put('measure.pid', '4711'#10);
  FRunning := False;
  mJson := RunJson(mRequest);
  try
    Assert.AreEqual('aborted', mJson.GetValue<string>('state'));
  finally
    mJson.Free;
  end;
  Assert.AreEqual(0, Integer(Length(FCalls)));
end;

procedure TCoverageMeasureTests.ReusedProcessIdDoesNotBlock;
var
  mRequest: TCoverageMeasureRequest;
  mJson: TJSONObject;
begin
  Put('measure.pid', '4711'#10);
  FLocked := False;
  mRequest := Request;
  mRequest.StatusOnly := True;
  mJson := RunJson(mRequest);
  try
    Assert.AreEqual('aborted', mJson.GetValue<string>('state'));
  finally
    mJson.Free;
  end;
  mJson := RunJson(Request);
  try
    Assert.AreEqual('started', mJson.GetValue<string>('state'));
  finally
    mJson.Free;
  end;
  Assert.AreEqual(1, Integer(Length(FCalls)));
end;

procedure TCoverageMeasureTests.ProcessHostAsksTheLockFile;
var
  mProcess: TRecordingProcess;
  mKeep: IProcessRunner;
  mHost: TCoverageMeasureHost;
  mLock: string;
begin
  mProcess := TRecordingProcess.Create;
  mKeep := mProcess;
  mHost := TCoverageMeasure.ProcessHost(mKeep);
  mLock := TPath.Combine(FRoot, 'Measure-Coverage.lock');
  Assert.IsFalse(mHost.Locked(mLock), 'keine Sperrdatei');
  Assert.AreEqual(0, mProcess.FCalls, 'flock legte die Datei an');
  TFile.WriteAllText(mLock, '');
  Assert.IsFalse(mHost.Locked(mLock), 'frei');
  mProcess.FExitCode := TCoverageMeasure.cExitBusy;
  Assert.IsTrue(mHost.Locked(mLock), 'belegt');
  Assert.AreEqual('flock --shared --nonblock --conflict-exit-code 5 ' + mLock + ' true', mProcess.FCommand);
end;

procedure TCoverageMeasureTests.ReportsBusyLock;
var
  mJson: TJSONObject;
begin
  FExitCode := 5;
  FOutput := ['[Measure-Coverage] Eine Messung läuft bereits'];
  mJson := RunJson(Request);
  try
    Assert.AreEqual('busy', mJson.GetValue<string>('state'));
  finally
    mJson.Free;
  end;
end;

procedure TCoverageMeasureTests.FailsOnScriptErrorOrMissingTarget;
var
  mRequest: TCoverageMeasureRequest;
  mFailed: Boolean;
  mText: string;
begin
  FExitCode := 2;
  FOutput := ['Weder Unit noch Bereich noch Datei: Atlas.Foo'];
  mText := TCoverageMeasure.Run(Request, Host, mFailed);
  Assert.IsTrue(mFailed);
  Assert.Contains(mText, 'Weder Unit noch Bereich');
  mRequest := Request;
  mRequest.Area := '';
  mText := TCoverageMeasure.Run(mRequest, Host, mFailed);
  Assert.IsTrue(mFailed);
  Assert.Contains(mText, 'area');
  Assert.AreEqual(1, Integer(Length(FCalls)));
end;

procedure TCoverageMeasureTests.WritesMarkdown;
var
  mRequest: TCoverageMeasureRequest;
  mFailed: Boolean;
  mText: string;
begin
  mRequest := Request;
  mRequest.Json := False;
  mText := TCoverageMeasure.Run(mRequest, Host, mFailed);
  Assert.IsFalse(mFailed, mText);
  Assert.Contains(mText, '4711');
  Assert.Contains(mText, 'Atlas.Foo');
  Assert.Contains(mText, Folder);
  Assert.Contains(mText, 'get_test_coverage');
end;

procedure TCoverageMeasureTests.RunsInForeground;
var
  mRequest: TCoverageMeasureRequest;
  mLines: TArray<string>;
  mCode: Integer;
begin
  FWriteState := False;
  FExitCode := 4;
  FOutput := ['eins', 'zwei'];
  mRequest := Request;
  mRequest.TimeoutMinutes := 0;
  mCode := TCoverageMeasure.Foreground(mRequest, Host.Run,
    procedure(const ALine: string)
    begin
      mLines := mLines + [ALine];
    end);
  Assert.AreEqual(4, mCode);
  Assert.AreEqual('eins|zwei', string.Join('|', mLines));
  Assert.AreEqual(string.Join('|', [TPath.Combine(FRoot, 'Tools' + PathDelim + 'Linux' + PathDelim +
    'Measure-Coverage.sh'), '--area', 'Atlas.Foo', Folder]), string.Join('|', FCalls[0].Arguments));
end;

procedure TCoverageMeasureTests.ProcessHostUsesPlatform;
var
  mProcess: TRecordingProcess;
  mKeep: IProcessRunner;
  mHost: TCoverageMeasureHost;
  mRequest: TProcessRequest;
  mLine: string;
begin
  mProcess := TRecordingProcess.Create;
  mKeep := mProcess;
  mHost := TCoverageMeasure.ProcessHost(mKeep);
  Assert.IsTrue(mHost.Running(TServerPlatform.CurrentProcessId));
  mRequest := Default(TProcessRequest);
  mRequest.Executable := 'bash';
  Assert.AreEqual(7, mHost.Run(mRequest,
    procedure(const ALine: string)
    begin
      mLine := ALine;
    end));
  Assert.AreEqual(1, mProcess.FCalls);
  Assert.AreEqual('bash', mLine);
end;

initialization
  TDUnitX.RegisterTestFixture(TCoverageMeasureTests);

end.
