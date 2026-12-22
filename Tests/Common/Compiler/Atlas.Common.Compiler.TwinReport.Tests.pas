unit Atlas.Common.Compiler.TwinReport.Tests;

// Tests des Berichts über einen Bau im Hintergrund (#2303): Fortschritt je Zeile, Ergebnis als JSON und als Text,
// übernommene Zeilen von Tools/Build-Ide.ps1.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Compiler.Contract,
  Atlas.Common.Compiler.TwinReport;

type
  [TestFixture]
  TTwinReportTests = class
  private
    FEmitted: string;
    FReport: TTwinReport;
    function NewReport(AFormat: TTwinReportFormat): TTwinReport;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure EmitsProgressLineByLine;
    [Test]
    procedure ProgressIsAsciiOnly;
    [Test]
    procedure BuiltStepCarriesMessagesOneBased;
    [Test]
    procedure FailedStepWithoutMessageNamesReason;
    [Test]
    procedure SkippedStepNamesMissingProject;
    [Test]
    procedure ResultSumsAllSteps;
    [Test]
    procedure PassesLinesOfTheScript;
    [Test]
    procedure OtherLinesOfTheScriptAreNoProgress;
    [Test]
    procedure ErrorOfTheScriptBecomesTheReason;
    [Test]
    procedure WithoutStepsNothingIsOk;
    [Test]
    procedure TextNamesEveryProject;
    [Test]
    procedure TextFormatEmitsReadableProgress;
    /// <summary>Ein zweiter Weg beginnt von vorn; was der erste fertig hatte, zählt nicht.</summary>
    [Test]
    procedure NewWayStartsOver;
    /// <summary>Vollständig ist der Bericht erst mit jedem angekündigten Projekt.</summary>
    [Test]
    procedure CompleteCountsAnnouncedProjects;
    /// <summary>Schritte aus einem Ergebnis, das erst am Ende und zwischen anderem Text kommt.</summary>
    [Test]
    procedure TakesTheResultOfOlderScripts;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Common.Compiler.TwinPlan;

/// <summary>Meldung in C:\P\Unit1.pas, Zeile 12 (1-basiert).</summary>
function Item(ASeverity: TCompilerSeverity; const ACode, AText: string): TCompilerMessage;
begin
  Result := Default(TCompilerMessage);
  Result.FileName := 'C:\P\Unit1.pas';
  Result.Line := 11;
  Result.Column := -1;
  Result.Severity := ASeverity;
  Result.Code := ACode;
  Result.Text := AText;
end;

/// <summary>Gebautes Projekt AProject mit den Meldungen AMessages.</summary>
function Built(const AProject: string; const AMessages: TArray<TCompilerMessage>): TTwinStepResult;
begin
  Result := Default(TTwinStepResult);
  Result.Project := AProject;
  Result.Ok := True;
  Result.Seconds := 3;
  Result.Messages := AMessages;
end;

{ TTwinReportTests }

procedure TTwinReportTests.Setup;
begin
  FEmitted := '';
  FReport := NewReport(TTwinReportFormat.Json);
end;

procedure TTwinReportTests.TearDown;
begin
  FreeAndNil(FReport);
  FEmitted := '';
end;

function TTwinReportTests.NewReport(AFormat: TTwinReportFormat): TTwinReport;
begin
  Result := TTwinReport.Create(AFormat,
    procedure(const ALine: string)
    begin
      FEmitted := FEmitted + ALine + '|';
    end);
end;

procedure TTwinReportTests.NewWayStartsOver;
begin
  FReport.Way(TTwinWay.Dcc);
  FReport.Projects(['A.dproj', 'B.dproj']);
  FReport.Fail('ging nicht');
  FReport.Take('{"step":{"project":"A.dproj","ok":false,"seconds":1,"summary":{"errors":3}}}');
  FReport.Way(TTwinWay.SecondIde);
  Assert.AreEqual(0, FReport.Count);
  Assert.AreEqual('', FReport.Error);
  Assert.IsTrue(FReport.Complete);
  FReport.Done(Built('A.dproj', nil));
  Assert.IsTrue(FReport.Ok);
  Assert.Contains(FReport.Json, '"errors":0');
end;

procedure TTwinReportTests.CompleteCountsAnnouncedProjects;
begin
  FReport.Take('{"projects":["A.dproj","B.dproj"]}');
  Assert.IsFalse(FReport.Complete);
  FReport.Done(Built('A.dproj', nil));
  Assert.IsFalse(FReport.Complete);
  FReport.Done(Built('B.dproj', nil));
  Assert.IsTrue(FReport.Complete);
end;

procedure TTwinReportTests.TakesTheResultOfOlderScripts;
begin
  Assert.IsFalse(FReport.TakeResult('kein Ergebnis'));
  Assert.IsFalse(FReport.TakeResult('{"error":"x"}'));
  Assert.AreEqual(0, FReport.Count);
  Assert.IsTrue(FReport.TakeResult('Starte IDE'#10'{'#10 +
    '  "steps": [{"project":"A.dproj","ok":true,"seconds":4}]'#10'}'#10'fertig'));
  Assert.AreEqual(1, FReport.Count);
  Assert.IsTrue(FReport.Ok);
end;

procedure TTwinReportTests.EmitsProgressLineByLine;
begin
  FReport.Way(TTwinWay.Dcc);
  FReport.Projects(['C:\P\A.dproj', 'C:\P\B.dproj']);
  FReport.Building('C:\P\A.dproj');
  FReport.Done(Built('C:\P\A.dproj', nil));
  Assert.AreEqual('{"way":"compiler"}|{"projects":["C:\\P\\A.dproj","C:\\P\\B.dproj"]}|' +
    '{"building":"C:\\P\\A.dproj"}|{"step":{"project":"C:\\P\\A.dproj","ok":true,"seconds":3,' +
    '"summary":{"fatals":0,"errors":0,"warnings":0,"hints":0},"messages":[]}}|', FEmitted);
end;

procedure TTwinReportTests.ProgressIsAsciiOnly;
var
  mChar: Char;
begin
  FReport.Building('C:\Gr' + #$00FC + 'n\A.dproj');
  for mChar in FEmitted do
  begin
    Assert.IsTrue(Ord(mChar) < 128, FEmitted);
  end;
  Assert.Contains(LowerCase(FEmitted), 'gr\u00fcn');
end;

procedure TTwinReportTests.BuiltStepCarriesMessagesOneBased;
var
  mRoot: TJSONObject;
  mMessage: TJSONObject;
begin
  FReport.Done(Built('C:\P\A.dproj', [Item(TCompilerSeverity.Warning, 'W1000', 'Symbol "X"')]));
  mRoot := TJsonRead.ParseObjectOrEmpty(FReport.Json);
  try
    mMessage := TJsonRead.Objects(TJsonRead.Objects(mRoot, 'steps')[0], 'messages')[0];
    Assert.AreEqual('warning', TJsonRead.Text(mMessage, 'severity'));
    Assert.AreEqual('C:\P\Unit1.pas', TJsonRead.Text(mMessage, 'file'));
    Assert.AreEqual(12, TJsonRead.Int(mMessage, 'line'));
    Assert.IsFalse(TJsonRead.Value(mMessage, 'column') <> nil, 'ohne Spalte kein Eintrag');
    Assert.AreEqual('W1000', TJsonRead.Text(mMessage, 'code'));
    Assert.AreEqual('Symbol "X"', TJsonRead.Text(mMessage, 'text'));
  finally
    mRoot.Free;
  end;
end;

procedure TTwinReportTests.FailedStepWithoutMessageNamesReason;
var
  mResult: TTwinStepResult;
begin
  mResult := Default(TTwinStepResult);
  mResult.Project := 'C:\P\A.dproj';
  mResult.Reason := 'msbuild fehlt';
  FReport.Done(mResult);
  Assert.AreEqual('{"step":{"project":"C:\\P\\A.dproj","ok":false,"seconds":0,"reason":"msbuild fehlt"}}|',
    FEmitted);
  Assert.IsFalse(FReport.Ok);
end;

procedure TTwinReportTests.SkippedStepNamesMissingProject;
var
  mResult: TTwinStepResult;
begin
  mResult := Default(TTwinStepResult);
  mResult.Project := 'C:\P\B.dproj';
  mResult.Skipped := 'C:\P\A.dproj';
  FReport.Done(mResult);
  Assert.AreEqual('{"step":{"project":"C:\\P\\B.dproj","ok":false,"seconds":0,"skipped":"C:\\P\\A.dproj"}}|',
    FEmitted);
end;

procedure TTwinReportTests.ResultSumsAllSteps;
var
  mRoot, mSummary: TJSONObject;
begin
  FReport.Way(TTwinWay.Dcc);
  FReport.Done(Built('C:\P\A.dproj', [Item(TCompilerSeverity.Warning, 'W1000', 'a'),
    Item(TCompilerSeverity.Hint, 'H2164', 'b')]));
  FReport.Done(Built('C:\P\B.dproj', [Item(TCompilerSeverity.Warning, 'W1000', 'c')]));
  Assert.IsTrue(FReport.Ok, 'Warnungen sind kein Fehlschlag');
  mRoot := TJsonRead.ParseObjectOrEmpty(FReport.Json);
  try
    Assert.IsTrue(TJsonRead.Flag(mRoot, 'ok'));
    Assert.AreEqual('compiler', TJsonRead.Text(mRoot, 'way'));
    mSummary := TJsonRead.Obj(mRoot, 'summary');
    Assert.AreEqual(2, TJsonRead.Int(mSummary, 'warnings'));
    Assert.AreEqual(1, TJsonRead.Int(mSummary, 'hints'));
    Assert.AreEqual(2, Integer(Length(TJsonRead.Objects(mRoot, 'steps'))));
  finally
    mRoot.Free;
  end;
end;

procedure TTwinReportTests.PassesLinesOfTheScript;
const
  cStep = '{"step":{"project":"C:\\P\\A.dproj","ok":false,"seconds":7,"output":"","summary":{"fatals":1,"errors":2,' +
    '"warnings":0,"hints":0},"messages":[{"severity":"error","file":"C:\\P\\U.pas","line":3,"code":"E2003",' +
    '"text":"Gr\u00fcn"}]}}';
var
  mRoot, mStep: TJSONObject;
begin
  FReport.Way(TTwinWay.SecondIde);
  Assert.IsTrue(FReport.Take('{"projects":["C:\\P\\A.dproj"]}'));
  Assert.IsTrue(FReport.Take('{"building":"C:\\P\\A.dproj"}'));
  Assert.IsTrue(FReport.Take(cStep));
  Assert.AreEqual('{"way":"ide"}|{"projects":["C:\\P\\A.dproj"]}|{"building":"C:\\P\\A.dproj"}|' + cStep + '|',
    FEmitted, 'unverändert weitergereicht');
  Assert.IsFalse(FReport.Ok);
  mRoot := TJsonRead.ParseObjectOrEmpty(FReport.Json);
  try
    mStep := TJsonRead.Objects(mRoot, 'steps')[0];
    Assert.AreEqual(7, TJsonRead.Int(mStep, 'seconds'));
    Assert.AreEqual('Gr' + #$00FC + 'n', TJsonRead.Text(TJsonRead.Objects(mStep, 'messages')[0], 'text'));
    Assert.AreEqual(2, TJsonRead.Int(TJsonRead.Obj(mRoot, 'summary'), 'errors'));
    Assert.AreEqual(1, TJsonRead.Int(TJsonRead.Obj(mRoot, 'summary'), 'fatals'));
  finally
    mRoot.Free;
  end;
end;

procedure TTwinReportTests.OtherLinesOfTheScriptAreNoProgress;
begin
  // Das Ergebnis des Skripts steht mehrzeilig zwischen dem Fortschritt; der Bericht bildet es selbst.
  Assert.IsTrue(FReport.Take('{"step":{"project":"C:\\P\\A.dproj","ok":true,"seconds":1}}'));
  FEmitted := '';
  Assert.IsFalse(FReport.Take('{'));
  Assert.IsFalse(FReport.Take('    "ok":  true,'));
  Assert.IsFalse(FReport.Take('{"ok":true,"steps":[]}'));
  Assert.IsFalse(FReport.Take('Write-Error: x'));
  Assert.IsFalse(FReport.Take(''));
  Assert.AreEqual('', FEmitted);
  Assert.IsTrue(FReport.Ok);
end;

procedure TTwinReportTests.ErrorOfTheScriptBecomesTheReason;
begin
  FReport.Take('{"step":{"project":"C:\\P\\A.dproj","ok":true,"seconds":1}}');
  Assert.IsTrue(FReport.Take('{"error":"Profil fehlt"}'));
  Assert.AreEqual('Profil fehlt', FReport.Error);
  Assert.IsFalse(FReport.Ok);
  Assert.Contains(FEmitted, '{"error":"Profil fehlt"}');
end;

procedure TTwinReportTests.WithoutStepsNothingIsOk;
begin
  Assert.IsFalse(FReport.Ok);
  FReport.Fail('kein Weg');
  Assert.AreEqual('kein Weg', FReport.Error);
  Assert.AreEqual('{"error":"kein Weg"}|', FEmitted);
end;

procedure TTwinReportTests.TextNamesEveryProject;
var
  mResult: TTwinStepResult;
  mText: string;
begin
  FReport.Way(TTwinWay.Dcc);
  mResult := Built('C:\P\Common.dproj', [Item(TCompilerSeverity.Error, 'E2003', 'Unbekannt')]);
  mResult.Ok := False;
  FReport.Done(mResult);
  mResult := Default(TTwinStepResult);
  mResult.Project := 'C:\P\App.dproj';
  mResult.Skipped := 'C:\P\Common.dproj';
  FReport.Done(mResult);
  mResult := Default(TTwinStepResult);
  mResult.Project := 'C:\P\Tools.dproj';
  mResult.Reason := 'Plattform fehlt';
  FReport.Done(mResult);
  mText := FReport.Text;
  Assert.Contains(mText, 'MSBuild');
  Assert.Contains(mText, 'Common (3 s)');
  Assert.Contains(mText, 'C:\P\Unit1.pas(12): E2003 Unbekannt');
  Assert.Contains(mText, 'App');
  Assert.Contains(mText, 'Plattform fehlt');
end;

procedure TTwinReportTests.TextFormatEmitsReadableProgress;
var
  mReport: TTwinReport;
begin
  mReport := NewReport(TTwinReportFormat.Text);
  try
    mReport.Projects(['C:\P\A.dproj']);
    mReport.Building('C:\P\A.dproj');
    Assert.DoesNotContain(FEmitted, '{');
    Assert.Contains(FEmitted, 'A');
    mReport.Take('{"building":"C:\\P\\Beta.dproj"}');
    Assert.DoesNotContain(FEmitted, '{');
    Assert.Contains(FEmitted, 'Beta');
  finally
    mReport.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TTwinReportTests);

end.
