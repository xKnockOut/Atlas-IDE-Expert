unit Core.CoverageMeasure.Tests;

// Tests der Teilmessung der Testabdeckung (#4052, measure_test_coverage und --measure-coverage) mit einem
// nachgestellten Measure-Coverage.sh: Aufruf im Hintergrund mit Bereich, Testliste und Zeitgrenze, kein zweiter Start
// während eines Laufs, Stand eines laufenden und eines beendeten Laufs (mit der Abdeckung des Bereichs), belegte
// Sperre, Aufruffehler und der Lauf im Vordergrund der Kommandozeile.

interface

uses
  DUnitX.TestFramework,
  System.SysUtils,
  System.JSON,
  Atlas.Common.Compiler.Contract,
  Core.CoverageMeasure;

type
  [TestFixture]
  TCoverageMeasureTests = class
  private
    FRoot: string;
    FCalls: TArray<TCompilerRequest>;
    FExitCode: Integer;
    FOutput: TArray<string>;
    FRunning: Boolean;
    /// <summary>Wie Measure-Coverage.sh --background: Prozess 4711, Anfrage in measure.info.</summary>
    FWriteState: Boolean;
    function Folder: string;
    procedure Put(const AName, AText: string);
    function Host: TCoverageMeasureHost;
    function Request: TCoverageMeasureRequest;
    /// <summary>Antwort als JSON; Assert, dass sie ohne Fehler kam.</summary>
    function RunJson(const ARequest: TCoverageMeasureRequest): TJSONObject;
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
    /// <summary>status ohne Lauf: none; der Prozess ist weg, ohne measure.exit: aborted.</summary>
    [Test]
    procedure ReportsNoneAndAborted;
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
  Atlas.Tests.TempFolder,
  Platform.Server;

type
  TRecordingProcess = class(TInterfacedObject, ICompilerProcess)
  private
    FCalls: Integer;
  public
    function Run(const ARequest: TCompilerRequest; const AOnLine: TCompilerLineEvent): Integer;
    procedure Cancel;
  end;

function TRecordingProcess.Run(const ARequest: TCompilerRequest; const AOnLine: TCompilerLineEvent): Integer;
begin
  Inc(FCalls);
  AOnLine(ARequest.Executable);
  Result := 7;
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
  FWriteState := True;
end;

procedure TCoverageMeasureTests.TearDown;
begin
  TTestTempFolder.Remove(FRoot);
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
    function(const ARequest: TCompilerRequest; const AOnLine: TCompilerLineEvent): Integer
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
  mKeep: ICompilerProcess;
  mHost: TCoverageMeasureHost;
  mRequest: TCompilerRequest;
  mLine: string;
begin
  mProcess := TRecordingProcess.Create;
  mKeep := mProcess;
  mHost := TCoverageMeasure.ProcessHost(mKeep);
  Assert.IsTrue(mHost.Running(TServerPlatform.CurrentProcessId));
  mRequest := Default(TCompilerRequest);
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
