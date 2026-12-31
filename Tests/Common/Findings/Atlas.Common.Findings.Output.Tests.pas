unit Atlas.Common.Findings.Output.Tests;

// Tests für die Ausgabe des Kommandozeilen-Linters: Text, JSON und SARIF, Quellwurzel für SARIF und
// Exit-Code nach --fail-on (#95).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TFindingsOutputTests = class
  public
    [Test]
    procedure RendersTextLikeCompiler;
    [Test]
    procedure RendersJsonWithSummary;
    /// <summary>Mit Symbolindex steht dahinter, wie viele Units er kennt.</summary>
    [Test]
    procedure RendersJsonWithIndexUnits;
    [Test]
    procedure RendersSarifResult;
    [Test]
    procedure EscapesJsonStrings;
    [Test]
    procedure SarifPathsRelativeToSourceRoot;
    [Test]
    procedure SarifMessageEnglishWithoutConfidence;
    [Test]
    procedure JsonConfidenceInProperties;
    [Test]
    procedure FileUriEncodesSpecialCharacters;
    [Test]
    procedure FindGitRootWalksUp;
    [Test]
    procedure ExitCodeFailOnError;
    [Test]
    procedure ExitCodeFailOnWarning;
    [Test]
    procedure ExitCodeFailOnNever;
    [Test]
    procedure ParsesFormat;
    [Test]
    procedure ParsesFailOn;
    /// <summary>Abnahme #97: SARIF enthält partialFingerprints und baselineState.</summary>
    [Test]
    procedure SarifCarriesFingerprintsAndBaselineState;
    [Test]
    procedure SarifNumbersIdenticalFingerprints;
    [Test]
    procedure SarifWithoutBaselineHasNoState;
    /// <summary>Weitere Stellen eines Treffers (#2569): JSON "related", SARIF relatedLocations.</summary>
    [Test]
    procedure JsonCarriesRelatedPlaces;
    [Test]
    procedure SarifCarriesRelatedLocations;
    [Test]
    procedure SarifRelatedAlsoWithBaselineMarks;
    /// <summary>Weg zum Befund (#2574): JSON "path", SARIF codeFlows mit threadFlows.</summary>
    [Test]
    procedure JsonCarriesPathSteps;
    [Test]
    procedure SarifCarriesCodeFlows;
    [Test]
    procedure SarifCodeFlowsAlsoWithBaselineMarks;
    /// <summary>Der Weg ändert den Fingerabdruck nicht (Baseline, Unterdrückungen).</summary>
    [Test]
    procedure PathDoesNotChangeTheFingerprint;
    /// <summary>In englischen Berichten steht auch die Konfidenz auf Englisch.</summary>
    [Test]
    procedure ConfidenceTextFollowsLanguage;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Findings.Contract.Baseline,
  Atlas.Common.Findings.Baseline,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Output,
  Atlas.Common.Severity.Contract;

function MakeFinding(const ARuleId: string; ASeverity: TRuleSeverity; ALine: Integer): TRuleFinding; overload;
begin
  Result := Default(TRuleFinding);
  Result.RuleId := ARuleId;
  Result.Severity := ASeverity;
  Result.Confidence := TRuleConfidence.High;
  Result.Message := 'Meldung';
  Result.Range := TTextRange.Create(ALine, 2, ALine, 5);
end;

function MakeFinding(const ARuleId: string; ASeverity: TRuleSeverity): TRuleFinding; overload;
begin
  Result := MakeFinding(ARuleId, ASeverity, 0);
end;

function MakeFile(const APath: string; const AFindings: TArray<TRuleFinding>;
  const AFullPath: string): TCheckedFile; overload;
begin
  Result := Default(TCheckedFile);
  Result.Path := APath;
  Result.FullPath := AFullPath;
  Result.Findings := AFindings;
end;

function MakeFile(const APath: string; const AFindings: TArray<TRuleFinding>): TCheckedFile; overload;
begin
  Result := MakeFile(APath, AFindings, '');
end;

function MakeMark(const AFinding: TRuleFinding; AState: TBaselineState; const ARoutine: string): TBaselineMark;
begin
  Result := Default(TBaselineMark);
  Result.Finding := AFinding;
  Result.Routine := ARoutine;
  Result.Fingerprint := '0badf00d';
  Result.Context := 'c0ffee00';
  Result.State := AState;
end;

/// <summary>Regel "syntax" mit den englischen Texten des Katalogs, wie sie der Aufrufer für SARIF übergibt.</summary>
function SyntaxRule: TFindingRuleInfo;
begin
  Result := Default(TFindingRuleInfo);
  Result.Id := 'syntax';
  Result.Name := 'Syntax error';
  Result.Description := 'The source code does not parse. Atlas reports where the parser stopped.';
  Result.Category := 'bug';
  Result.DefaultSeverity := TRuleSeverity.Error;
  Result.HelpUri := 'https://github.com/xKnockOut/Atlas-IDE-Expert/blob/main/docs/Regeln.md#syntax';
end;

/// <summary>Treffer in Zeile 3 mit zwei weiteren Stellen: einer in derselben Datei, einer in einer anderen.</summary>
function FindingWithPlaces: TRuleFinding;
var
  mPlace: TRuleRelated;
begin
  Result := MakeFinding('use-after-free', TRuleSeverity.Error, 3);
  mPlace := Default(TRuleRelated);
  mPlace.Range := TTextRange.Create(1, 4, 1, 9);
  mPlace.Message := 'freigegeben in P';
  Result.Related := [mPlace];
  mPlace := Default(TRuleRelated);
  mPlace.FileName := 'C:\Quellen\Fremd.pas';
  mPlace.Range := TTextRange.Create(7, 0, 7, 3);
  mPlace.Message := 'erste Deklaration';
  Result.Related := Result.Related + [mPlace];
end;

/// <summary>Treffer in Zeile 3 mit einem Weg aus Freigabe (Zeile 1), Schleife (Zeile 2) und Zugriff (Zeile 3).
/// </summary>
function FindingWithPath: TRuleFinding;
var
  mStep: TRuleStep;
begin
  Result := MakeFinding('use-after-free', TRuleSeverity.Error, 3);
  mStep := Default(TRuleStep);
  mStep.Kind := TRuleStepKind.Freeing;
  mStep.Range := TTextRange.Create(1, 2, 1, 10);
  mStep.Message := 'L freigegeben';
  Result.Path := [mStep];
  mStep := Default(TRuleStep);
  mStep.Kind := TRuleStepKind.Loop;
  mStep.Range := TTextRange.Create(2, 2, 2, 12);
  mStep.Message := 'Schleife 0× durchlaufen';
  Result.Path := Result.Path + [mStep];
  mStep := Default(TRuleStep);
  mStep.FileName := 'C:\Quellen\Fremd.pas';
  mStep.Kind := TRuleStepKind.Access;
  mStep.Range := TTextRange.Create(3, 2, 3, 9);
  mStep.Message := 'Zugriff auf L nach Free';
  Result.Path := Result.Path + [mStep];
end;

{ TFindingsOutputTests }

procedure TFindingsOutputTests.JsonCarriesRelatedPlaces;
var
  mOutput: string;
begin
  mOutput := TFindingsOutput.Render([MakeFile('Src\U.pas', [FindingWithPlaces])], TFindingsFormat.Json, nil);
  Assert.IsTrue(Pos('"related":[{"path":"Src/U.pas","message":"freigegeben in P","range":{"start":' +
    '{"line":1,"character":4},"end":{"line":1,"character":9}}},{"path":"C:/Quellen/Fremd.pas",' +
    '"message":"erste Deklaration","range":{"start":{"line":7,"character":0},"end":{"line":7,"character":3}}}],' +
    '"properties"', mOutput) > 0, mOutput);
  // Ohne weitere Stellen bleibt die Ausgabe wie bisher.
  mOutput := TFindingsOutput.Render([MakeFile('Src\U.pas', [MakeFinding('a', TRuleSeverity.Warning, 1)])],
    TFindingsFormat.Json, nil);
  Assert.AreEqual(0, Pos('related', mOutput), mOutput);
end;

procedure TFindingsOutputTests.SarifCarriesRelatedLocations;
var
  mOutput: string;
begin
  mOutput := TFindingsOutput.Render([MakeFile('Src\U.pas', [FindingWithPlaces])], TFindingsFormat.Sarif, nil);
  Assert.IsTrue(Pos('"relatedLocations":[{"id":1,"physicalLocation":{"artifactLocation":{"uri":"Src/U.pas"},' +
    '"region":{"startLine":2,"startColumn":5,"endLine":2,"endColumn":10}},"message":{"text":"freigegeben in P"}},' +
    '{"id":2,"physicalLocation":{"artifactLocation":{"uri":"C:/Quellen/Fremd.pas"},' +
    '"region":{"startLine":8,"startColumn":1,"endLine":8,"endColumn":4}},"message":{"text":"erste Deklaration"}}]',
    mOutput) > 0, mOutput);
  mOutput := TFindingsOutput.Render([MakeFile('Src\U.pas', [MakeFinding('syntax', TRuleSeverity.Hint, 0)])],
    TFindingsFormat.Sarif, nil);
  Assert.AreEqual(0, Pos('relatedLocations', mOutput), mOutput);
end;

procedure TFindingsOutputTests.SarifRelatedAlsoWithBaselineMarks;
var
  mFile: TCheckedFile;
  mOutput: string;
begin
  mFile := MakeFile('Src\U.pas', [FindingWithPlaces]);
  mFile.Marks := [MakeMark(FindingWithPlaces, TBaselineState.New, '')];
  mOutput := TFindingsOutput.Render([mFile], TFindingsFormat.Sarif, nil);
  Assert.IsTrue(Pos('"relatedLocations":[{"id":1,', mOutput) > 0, mOutput);
end;

procedure TFindingsOutputTests.JsonCarriesPathSteps;
var
  mOutput: string;
begin
  mOutput := TFindingsOutput.Render([MakeFile('Src\U.pas', [FindingWithPath])], TFindingsFormat.Json, nil);
  Assert.IsTrue(Pos('"path":[{"step":1,"kind":"freeing","path":"Src/U.pas","message":"L freigegeben","range":' +
    '{"start":{"line":1,"character":2},"end":{"line":1,"character":10}}},{"step":2,"kind":"loop","path":"Src/U.pas",' +
    '"message":"Schleife 0× durchlaufen"', mOutput) > 0, mOutput);
  Assert.IsTrue(Pos('{"step":3,"kind":"access","path":"C:/Quellen/Fremd.pas"', mOutput) > 0, mOutput);
  // Ohne Weg bleibt die Ausgabe wie bisher.
  mOutput := TFindingsOutput.Render([MakeFile('Src\U.pas', [MakeFinding('a', TRuleSeverity.Warning, 1)])],
    TFindingsFormat.Json, nil);
  Assert.AreEqual(0, Pos('"step"', mOutput), mOutput);
end;

procedure TFindingsOutputTests.SarifCarriesCodeFlows;
var
  mOutput: string;
begin
  mOutput := TFindingsOutput.Render([MakeFile('Src\U.pas', [FindingWithPath])], TFindingsFormat.Sarif, nil);
  Assert.IsTrue(Pos('"codeFlows":[{"threadFlows":[{"locations":[{"executionOrder":1,"location":' +
    '{"physicalLocation":{"artifactLocation":{"uri":"Src/U.pas"},"region":{"startLine":2,"startColumn":3,' +
    '"endLine":2,"endColumn":11}},"message":{"text":"L freigegeben"}},"properties":{"kind":"freeing"}},' +
    '{"executionOrder":2,', mOutput) > 0, mOutput);
  Assert.IsTrue(Pos('{"executionOrder":3,"location":{"physicalLocation":{"artifactLocation":' +
    '{"uri":"C:/Quellen/Fremd.pas"}', mOutput) > 0, mOutput);
  Assert.IsTrue(Pos('"properties":{"kind":"access"}}]}]}]', mOutput) > 0, mOutput);
  mOutput := TFindingsOutput.Render([MakeFile('Src\U.pas', [MakeFinding('a', TRuleSeverity.Hint, 1)])],
    TFindingsFormat.Sarif, nil);
  Assert.AreEqual(0, Pos('codeFlows', mOutput), mOutput);
end;

procedure TFindingsOutputTests.SarifCodeFlowsAlsoWithBaselineMarks;
var
  mFile: TCheckedFile;
  mOutput: string;
begin
  mFile := MakeFile('Src\U.pas', [FindingWithPath]);
  mFile.Marks := [MakeMark(FindingWithPath, TBaselineState.New, '')];
  mOutput := TFindingsOutput.Render([mFile], TFindingsFormat.Sarif, nil);
  Assert.IsTrue(Pos('"codeFlows":[{"threadFlows"', mOutput) > 0, mOutput);
end;

procedure TFindingsOutputTests.PathDoesNotChangeTheFingerprint;
var
  mWith, mWithout: TCheckedFile;
  mOutputWith, mOutputWithout: string;
  mStart: Integer;
begin
  mWith := MakeFile('Src\U.pas', [FindingWithPath]);
  mWith.Marks := [MakeMark(FindingWithPath, TBaselineState.New, '')];
  mWithout := MakeFile('Src\U.pas', [MakeFinding('use-after-free', TRuleSeverity.Error, 3)]);
  mWithout.Marks := [MakeMark(MakeFinding('use-after-free', TRuleSeverity.Error, 3), TBaselineState.New, '')];
  mOutputWith := TFindingsOutput.Render([mWith], TFindingsFormat.Sarif, nil);
  mOutputWithout := TFindingsOutput.Render([mWithout], TFindingsFormat.Sarif, nil);
  mStart := Pos('"partialFingerprints"', mOutputWith);
  Assert.IsTrue(mStart > 0, mOutputWith);
  Assert.AreEqual(Copy(mOutputWithout, Pos('"partialFingerprints"', mOutputWithout), 120),
    Copy(mOutputWith, mStart, 120));
end;

procedure TFindingsOutputTests.RendersTextLikeCompiler;
var
  mOutput: string;
begin
  mOutput := TFindingsOutput.Render([MakeFile('Src\U.pas', [MakeFinding('syntax', TRuleSeverity.Error, 4)]),
    MakeFile('Src\V.pas', nil)], TFindingsFormat.Text, nil);
  Assert.AreEqual(1, Pos('Src\U.pas(5,3): error syntax [Konfidenz hoch]: Meldung', mOutput), mOutput);
  Assert.IsTrue(Pos('1 Treffer in 1 von 2 Dateien', mOutput) > 0, mOutput);
end;

procedure TFindingsOutputTests.RendersJsonWithSummary;
var
  mOutput: string;
begin
  mOutput := TFindingsOutput.Render([MakeFile('Src\U.pas', [MakeFinding('a', TRuleSeverity.Warning, 1)])],
    TFindingsFormat.Json, nil);
  Assert.AreEqual('{"files":[{"path":"Src/U.pas","findings":[{"rule":"a","severity":"warning",' +
    '"confidence":"high","message":"Meldung","range":{"start":{"line":1,"character":2},' +
    '"end":{"line":1,"character":5}},"properties":{"confidence":"high"}}]}],"summary":{"files":1,"errors":0,"warnings":1,' +
    '"information":0,"hints":0}}', mOutput);
end;

procedure TFindingsOutputTests.RendersJsonWithIndexUnits;
begin
  Assert.AreEqual('{"files":[],"summary":{"files":0,"errors":0,"warnings":0,"information":0,"hints":0},"indexUnits":7}',
    TFindingsOutput.JsonWithIndex(nil, 7));
end;

procedure TFindingsOutputTests.RendersSarifResult;
var
  mOutput: string;
begin
  mOutput := TFindingsOutput.Render([MakeFile('Src\U.pas', [MakeFinding('syntax', TRuleSeverity.Hint, 0)])],
    TFindingsFormat.Sarif, [SyntaxRule]);
  Assert.IsTrue(Pos('"version":"2.1.0"', mOutput) > 0, mOutput);
  Assert.IsTrue(Pos('"rules":[{"id":"syntax","name":"Syntax error"', mOutput) > 0, mOutput);
  Assert.IsTrue(Pos('"fullDescription":{"text":"The source code does not parse. ', mOutput) > 0, mOutput);
  Assert.IsTrue(Pos('"helpUri":"https://github.com/xKnockOut/Atlas-IDE-Expert/blob/main/docs/Regeln.md#syntax"',
    mOutput) > 0, mOutput);
  Assert.IsTrue(Pos('"ruleId":"syntax","level":"note"', mOutput) > 0, mOutput);
  Assert.IsTrue(Pos('"artifactLocation":{"uri":"Src/U.pas"}', mOutput) > 0, mOutput);
  Assert.IsTrue(Pos('"region":{"startLine":1,"startColumn":3,"endLine":1,"endColumn":6}', mOutput) > 0, mOutput);
end;

procedure TFindingsOutputTests.EscapesJsonStrings;
begin
  Assert.AreEqual('"a\"b\\c\nd\u0001"', TFindingsOutput.JsonString('a"b\c'#10'd'#1));
end;

procedure TFindingsOutputTests.SarifPathsRelativeToSourceRoot;
var
  mOutput: string;
begin
  // .dproj in C:\Repo\App, eine Unit über den Suchpfad ..\Shared, eine außerhalb des Repositorys.
  mOutput := TFindingsOutput.Render([
    MakeFile('Main.dpr', [MakeFinding('syntax', TRuleSeverity.Error)], 'C:\Repo\App\Main.dpr'),
    MakeFile('..\Shared\X.pas', [MakeFinding('syntax', TRuleSeverity.Error)], 'C:\Repo\Shared\X.pas'),
    MakeFile('..\..\Fremd\Y.pas', [MakeFinding('syntax', TRuleSeverity.Error)], 'D:\Fremd\Y.pas')],
    TFindingsFormat.Sarif, [SyntaxRule], 'C:\Repo');
  Assert.IsTrue(Pos('"originalUriBaseIds":{"%SRCROOT%":{"uri":"file:///C:/Repo/"}}', mOutput) > 0, mOutput);
  Assert.IsTrue(Pos('"artifactLocation":{"uri":"App/Main.dpr","uriBaseId":"%SRCROOT%"}', mOutput) > 0, mOutput);
  Assert.IsTrue(Pos('"artifactLocation":{"uri":"Shared/X.pas","uriBaseId":"%SRCROOT%"}', mOutput) > 0, mOutput);
  Assert.IsTrue(Pos('"artifactLocation":{"uri":"file:///D:/Fremd/Y.pas"}', mOutput) > 0, mOutput);
  Assert.AreEqual(0, Pos('../', mOutput), mOutput);
end;

procedure TFindingsOutputTests.SarifMessageEnglishWithoutConfidence;
var
  mFinding: TRuleFinding;
  mOutput: string;
begin
  mFinding := MakeFinding('syntax', TRuleSeverity.Error);
  mFinding.Confidence := TRuleConfidence.Medium;
  mOutput := TFindingsOutput.Render([MakeFile('U.pas', [mFinding])], TFindingsFormat.Sarif,
    [SyntaxRule]);
  Assert.IsTrue(Pos('"message":{"text":"Syntax error"}', mOutput) > 0, mOutput);
  Assert.AreEqual(0, Pos('Konfidenz', mOutput), mOutput);
  Assert.IsTrue(Pos('"properties":{"confidence":"medium","detail":"Meldung"}', mOutput) > 0, mOutput);
end;

procedure TFindingsOutputTests.JsonConfidenceInProperties;
var
  mFinding: TRuleFinding;
  mOutput: string;
begin
  mFinding := MakeFinding('a', TRuleSeverity.Hint);
  mFinding.Confidence := TRuleConfidence.Low;
  mOutput := TFindingsOutput.Render([MakeFile('U.pas', [mFinding])], TFindingsFormat.Json, nil);
  Assert.IsTrue(Pos('"properties":{"confidence":"low"}', mOutput) > 0, mOutput);
  Assert.IsTrue(Pos('"message":"Meldung"', mOutput) > 0, mOutput);
  Assert.AreEqual(0, Pos('Konfidenz', mOutput), mOutput);
end;

procedure TFindingsOutputTests.FileUriEncodesSpecialCharacters;
var
  mRelative: Boolean;
begin
  Assert.AreEqual('file:///C:/Mein%20Ordner/%C3%84nderung.pas',
    TFindingsOutput.FileUri('C:\Mein Ordner\'#$00C4'nderung.pas'));
  Assert.AreEqual('file://server/freigabe/U.pas', TFindingsOutput.FileUri('\\server\freigabe\U.pas'));
  Assert.AreEqual('Src/A%23B.pas', TFindingsOutput.SarifUri('c:\repo\Src\A#B.pas', 'C:\Repo\', mRelative));
  Assert.IsTrue(mRelative);
  TFindingsOutput.SarifUri('C:\Repository\U.pas', 'C:\Repo', mRelative);
  Assert.IsFalse(mRelative, 'Präfix ohne Trennzeichen ist kein Unterordner');
  TFindingsOutput.SarifUri('C:\Repo Alt\U.pas', 'C:\Repo', mRelative);
  Assert.IsFalse(mRelative, 'Nachbarordner mit Leerzeichen');
end;

procedure TFindingsOutputTests.FindGitRootWalksUp;
var
  mRepo, mApp: string;
begin
  mRepo := 'R' + PathDelim + 'Repo';
  mApp := mRepo + PathDelim + 'App';
  Assert.AreEqual(mRepo, TFindingsOutput.FindGitRoot(mApp,
    function(const APath: string): Boolean
    begin
      Result := APath = mRepo + PathDelim + '.git';
    end));
  Assert.AreEqual('', TFindingsOutput.FindGitRoot(mApp,
    function(const APath: string): Boolean
    begin
      Result := False;
    end));
end;

procedure TFindingsOutputTests.ExitCodeFailOnError;
begin
  Assert.AreEqual(0, TFindingsOutput.ExitCode([MakeFile('a', [MakeFinding('x', TRuleSeverity.Warning)])]));
  Assert.AreEqual(0, TFindingsOutput.ExitCode([MakeFile('a', [MakeFinding('x', TRuleSeverity.Warning)])],
    TFailOn.Error));
  Assert.AreEqual(1, TFindingsOutput.ExitCode([MakeFile('a', [MakeFinding('x', TRuleSeverity.Warning)]),
    MakeFile('b', [MakeFinding('y', TRuleSeverity.Error)])]));
  Assert.AreEqual(0, TFindingsOutput.ExitCode(nil));
end;

procedure TFindingsOutputTests.ExitCodeFailOnWarning;
begin
  Assert.AreEqual(1, TFindingsOutput.ExitCode([MakeFile('a', [MakeFinding('x', TRuleSeverity.Warning)])],
    TFailOn.Warning));
  Assert.AreEqual(1, TFindingsOutput.ExitCode([MakeFile('a', [MakeFinding('x', TRuleSeverity.Error)])],
    TFailOn.Warning));
  Assert.AreEqual(0, TFindingsOutput.ExitCode([MakeFile('a', [MakeFinding('x', TRuleSeverity.Information),
    MakeFinding('y', TRuleSeverity.Hint)])], TFailOn.Warning));
end;

procedure TFindingsOutputTests.ExitCodeFailOnNever;
begin
  Assert.AreEqual(0, TFindingsOutput.ExitCode([MakeFile('a', [MakeFinding('x', TRuleSeverity.Error)])],
    TFailOn.Never));
end;

procedure TFindingsOutputTests.ParsesFormat;
var
  mFormat: TFindingsFormat;
begin
  Assert.IsTrue(TFindingsOutput.TryParseFormat('SARIF', mFormat));
  Assert.AreEqual(Ord(TFindingsFormat.Sarif), Ord(mFormat));
  Assert.IsFalse(TFindingsOutput.TryParseFormat('xml', mFormat));
end;

procedure TFindingsOutputTests.ParsesFailOn;
var
  mFailOn: TFailOn;
begin
  Assert.IsTrue(TFindingsOutput.TryParseFailOn('Warning', mFailOn));
  Assert.AreEqual(Ord(TFailOn.Warning), Ord(mFailOn));
  Assert.IsTrue(TFindingsOutput.TryParseFailOn('never', mFailOn));
  Assert.AreEqual(Ord(TFailOn.Never), Ord(mFailOn));
  Assert.IsFalse(TFindingsOutput.TryParseFailOn('hint', mFailOn));
  Assert.AreEqual(Ord(TFailOn.Error), Ord(mFailOn));
end;

procedure TFindingsOutputTests.SarifCarriesFingerprintsAndBaselineState;
var
  mCheckedFile: TCheckedFile;
  mAbsent: TBaselineMark;
  mOutput, mHash: string;
begin
  mCheckedFile := MakeFile('Src\U.pas', [MakeFinding('syntax', TRuleSeverity.Error, 3)]);
  mAbsent := MakeMark(Default(TRuleFinding), TBaselineState.Absent, 'TFoo.Alt');
  mAbsent.Finding.RuleId := 'syntax';
  mCheckedFile.Marks := [MakeMark(MakeFinding('syntax', TRuleSeverity.Error, 3), TBaselineState.New, 'TFoo.Bar'),
    MakeMark(MakeFinding('syntax', TRuleSeverity.Error, 7), TBaselineState.Unchanged, 'TFoo.Baz'), mAbsent];
  mOutput := TFindingsOutput.Render([mCheckedFile], TFindingsFormat.Sarif, [SyntaxRule]);
  mHash := TRuleBaseline.SarifFingerprint(mCheckedFile.Marks[0]);
  Assert.IsTrue(Pos('"partialFingerprints":{"atlasBaseline/v1":"' + mHash + ':1","atlasContext/v1":"c0ffee00:1"}',
    mOutput) > 0, mOutput);
  Assert.IsTrue(Pos('"baselineState":"new"', mOutput) > 0, mOutput);
  Assert.IsTrue(Pos('"baselineState":"unchanged","suppressions":[{"kind":"external","justification":' +
    '"atlas-baseline.json"}]', mOutput) > 0, mOutput);
  Assert.IsTrue(Pos('"baselineState":"absent"', mOutput) > 0, mOutput);
  Assert.IsTrue(Pos('"routine":"TFoo.Bar"', mOutput) > 0, mOutput);
  // Nicht mehr gefunden: ohne Region, Schweregrad der Regel.
  Assert.IsTrue(Pos('"artifactLocation":{"uri":"Src/U.pas"}}}],"partialFingerprints"', mOutput) > 0, mOutput);
  Assert.IsTrue(Pos('"startLine":4', mOutput) > 0, mOutput);
  Assert.IsTrue(Pos('"startLine":8', mOutput) > 0, mOutput);
  // Unverändert und nicht mehr gefunden zählen nicht für den Exit-Code: der zählt nur Findings.
  mCheckedFile.Findings := nil;
  Assert.AreEqual(TFindingsOutput.cExitClean, TFindingsOutput.ExitCode([mCheckedFile], TFailOn.Warning));
end;

procedure TFindingsOutputTests.SarifNumbersIdenticalFingerprints;
var
  mCheckedFile: TCheckedFile;
  mOutput, mHash: string;
begin
  mCheckedFile := MakeFile('U.pas', nil);
  mCheckedFile.Marks := [MakeMark(MakeFinding('a', TRuleSeverity.Hint, 3), TBaselineState.New, 'P'),
    MakeMark(MakeFinding('a', TRuleSeverity.Hint, 9), TBaselineState.New, 'P')];
  mOutput := TFindingsOutput.Render([mCheckedFile], TFindingsFormat.Sarif, nil);
  mHash := TRuleBaseline.SarifFingerprint(mCheckedFile.Marks[0]);
  Assert.IsTrue(Pos('"atlasBaseline/v1":"' + mHash + ':1"', mOutput) > 0, mOutput);
  Assert.IsTrue(Pos('"atlasBaseline/v1":"' + mHash + ':2"', mOutput) > 0, mOutput);
  Assert.IsTrue(Pos('"atlasContext/v1":"c0ffee00:2"', mOutput) > 0, mOutput);
end;

procedure TFindingsOutputTests.SarifWithoutBaselineHasNoState;
var
  mCheckedFile: TCheckedFile;
  mOutput: string;
begin
  mCheckedFile := MakeFile('U.pas', [MakeFinding('a', TRuleSeverity.Hint, 3)]);
  mCheckedFile.Marks := [MakeMark(mCheckedFile.Findings[0], TBaselineState.None, 'P')];
  mOutput := TFindingsOutput.Render([mCheckedFile], TFindingsFormat.Sarif, nil);
  Assert.IsTrue(Pos('"partialFingerprints"', mOutput) > 0, mOutput);
  Assert.AreEqual(0, Pos('baselineState', mOutput), mOutput);
  Assert.AreEqual(0, Pos('suppressions', mOutput), mOutput);
  // Text und JSON bleiben unverändert.
  Assert.AreEqual(0, Pos('partialFingerprints', TFindingsOutput.Render([mCheckedFile], TFindingsFormat.Json, nil)));
end;

procedure TFindingsOutputTests.ConfidenceTextFollowsLanguage;
var
  mSaved: TTextLanguage;
begin
  Assert.AreEqual('niedrig', TFindingsOutput.ConfidenceText(TRuleConfidence.Low));
  Assert.AreEqual('mittel', TFindingsOutput.ConfidenceText(TRuleConfidence.Medium));
  Assert.AreEqual('hoch', TFindingsOutput.ConfidenceText(TRuleConfidence.High));
  mSaved := TAtlasLocale.Language;
  TAtlasLocale.Use(TTextLanguage.English);
  try
    Assert.AreEqual('low', TFindingsOutput.ConfidenceText(TRuleConfidence.Low));
    Assert.AreEqual('medium', TFindingsOutput.ConfidenceText(TRuleConfidence.Medium));
    Assert.AreEqual('high', TFindingsOutput.ConfidenceText(TRuleConfidence.High));
  finally
    TAtlasLocale.Use(mSaved);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TFindingsOutputTests);

end.
