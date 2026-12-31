unit Atlas.Common.Findings.Output.Ci.Tests;

// Tests für die CI-Formate des Kommandozeilen-Linters: GitHub-Workflow-Befehle mit Zusammenfassung (#1432),
// GitLab Code Quality, Checkstyle und JUnit (#1433).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TFindingsOutputCiTests = class
  public
    [Test]
    procedure ParsesCiFormats;
    /// <summary>Abnahme #1432: Zeile 12, Spalte 3 ergibt ::warning file=Src/A.pas,line=12,col=3,…</summary>
    [Test]
    procedure GithubWarningLine;
    [Test]
    procedure GithubMapsSeverities;
    [Test]
    procedure GithubEncodesDataAndProperties;
    [Test]
    procedure GithubPathRelativeToSourceRoot;
    [Test]
    procedure GithubSummaryCountsAndLinks;
    [Test]
    procedure GithubSummaryLimitsTable;
    [Test]
    procedure GithubSummaryEscapesTableCells;
    /// <summary>Links kodieren den Pfad (Leerzeichen, Klammern); Dateien außerhalb der Wurzel ohne Link.</summary>
    [Test]
    procedure GithubSummaryLinkEncodesPath;
    /// <summary>Nur mit GITHUB_STEP_SUMMARY entsteht eine Zusammenfassung; Links nur mit Server, Repository und
    /// Commit.</summary>
    [Test]
    procedure GithubStepSummaryOnlyWithVariable;
    /// <summary>Abnahme #1433: Felder von GitLab Code Quality, gleicher Befund gleicher Fingerabdruck.</summary>
    [Test]
    procedure GitlabCodeQualityFields;
    [Test]
    procedure GitlabFingerprintStable;
    [Test]
    procedure GitlabSkipsBaselineEntries;
    [Test]
    procedure GitlabMapsSeverities;
    [Test]
    procedure CheckstyleXml;
    [Test]
    procedure CheckstyleEscapesXml;
    [Test]
    procedure JunitSuitePerRuleAndCleanFiles;
    [Test]
    procedure JunitHonoursFailOn;
    [Test]
    procedure JunitEscapesXml;
    /// <summary>Eine nicht lesbare Datei gilt weder in JUnit noch in Checkstyle als geprüft.</summary>
    [Test]
    procedure UnreadableFileIsAnError;
    [Test]
    procedure RenderDispatchesCiFormats;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Findings.Contract.Baseline,
  Atlas.Common.Findings.Output,
  Atlas.Common.Findings.Output.Ci,
  Atlas.Common.Severity.Contract;

const
  cRoot = '/repo';

/// <summary>Treffer mit 0-basierter Zeile und Spalte wie im LSP.</summary>
function MakeFinding(const ARuleId: string; ASeverity: TRuleSeverity; ALine, AColumn: Integer;
  const AMessage: string): TRuleFinding;
begin
  Result := Default(TRuleFinding);
  Result.RuleId := ARuleId;
  Result.Severity := ASeverity;
  Result.Confidence := TRuleConfidence.High;
  Result.Message := AMessage;
  Result.Range := TTextRange.Create(ALine, AColumn, ALine, AColumn + 4);
end;

function MakeFile(const APath: string; const AFindings: TArray<TRuleFinding>): TCheckedFile;
begin
  Result := Default(TCheckedFile);
  Result.Path := APath;
  Result.FullPath := cRoot + '/' + APath;
  Result.Findings := AFindings;
end;

function MakeMark(const AFinding: TRuleFinding; AState: TBaselineState): TBaselineMark;
begin
  Result := Default(TBaselineMark);
  Result.Finding := AFinding;
  Result.Routine := 'TA.Run';
  Result.Fingerprint := '0badf00d';
  Result.Context := 'c0ffee00';
  Result.State := AState;
end;

function Contains(const AText, APart: string): Boolean;
begin
  Result := Pos(APart, AText) > 0;
end;

function CountOf(const AText, APart: string): Integer;
var
  mStart, mFound: Integer;
begin
  Result := 0;
  mStart := 1;
  repeat
    mFound := Pos(APart, Copy(AText, mStart, MaxInt));
    if mFound > 0 then
    begin
      Inc(Result);
      mStart := mStart + mFound + Length(APart) - 1;
    end;
  until mFound = 0;
end;

/// <summary>Umgebung aus "Name=Wert"-Paaren; fehlende Namen liefern ''.</summary>
function EnvironmentOf(const APairs: TArray<string>): TEnvironmentLookup;
var
  mPairs: TArray<string>;
begin
  mPairs := APairs;
  Result :=
    function(const AName: string): string
    var
      mPair: string;
    begin
      Result := '';
      for mPair in mPairs do
      begin
        if Copy(mPair, 1, Length(AName) + 1) = AName + '=' then
        begin
          Result := Copy(mPair, Length(AName) + 2, MaxInt);
        end;
      end;
    end;
end;

{ TFindingsOutputCiTests }

procedure TFindingsOutputCiTests.ParsesCiFormats;
var
  mFormat: TFindingsFormat;
begin
  Assert.IsTrue(TFindingsOutput.TryParseFormat('github', mFormat));
  Assert.AreEqual(Ord(TFindingsFormat.Github), Ord(mFormat));
  Assert.IsTrue(TFindingsOutput.TryParseFormat('GitLab', mFormat));
  Assert.AreEqual(Ord(TFindingsFormat.Gitlab), Ord(mFormat));
  Assert.IsTrue(TFindingsOutput.TryParseFormat(' checkstyle ', mFormat));
  Assert.AreEqual(Ord(TFindingsFormat.Checkstyle), Ord(mFormat));
  Assert.IsTrue(TFindingsOutput.TryParseFormat('junit', mFormat));
  Assert.AreEqual(Ord(TFindingsFormat.Junit), Ord(mFormat));
  Assert.IsFalse(TFindingsOutput.TryParseFormat('teamcity', mFormat));
end;

procedure TFindingsOutputCiTests.GithubWarningLine;
var
  mOutput: string;
begin
  // Zeile 12, Spalte 3 (1-basiert) = 11, 2 im LSP.
  mOutput := TCiOutput.RenderGithub([MakeFile('Src/A.pas',
    [MakeFinding('regel-id', TRuleSeverity.Warning, 11, 2, 'Meldung')])], cRoot);
  Assert.IsTrue(Contains(mOutput,
    '::warning file=Src/A.pas,line=12,col=3,endLine=12,endColumn=7,title=regel-id::Meldung' + sLineBreak), mOutput);
end;

procedure TFindingsOutputCiTests.GithubMapsSeverities;
var
  mOutput: string;
begin
  mOutput := TCiOutput.RenderGithub([MakeFile('A.pas', [
    MakeFinding('e', TRuleSeverity.Error, 0, 0, 'x'),
    MakeFinding('w', TRuleSeverity.Warning, 0, 0, 'x'),
    MakeFinding('i', TRuleSeverity.Information, 0, 0, 'x'),
    MakeFinding('h', TRuleSeverity.Hint, 0, 0, 'x')])], cRoot);
  Assert.IsTrue(Contains(mOutput, '::error file=A.pas,'), mOutput);
  Assert.IsTrue(Contains(mOutput, '::warning file=A.pas,'), mOutput);
  Assert.AreEqual(2, CountOf(mOutput, '::notice file=A.pas,'), mOutput);
end;

procedure TFindingsOutputCiTests.GithubEncodesDataAndProperties;
var
  mOutput: string;
begin
  Assert.AreEqual('100%25 a:b,c%0D%0Ad', TCiOutput.GithubData('100% a:b,c' + #13#10 + 'd'));
  Assert.AreEqual('a%3Ab%2Cc%25%0A', TCiOutput.GithubProperty('a:b,c%' + #10));
  mOutput := TCiOutput.RenderGithub([MakeFile('Src/Ein,Teil:x.pas',
    [MakeFinding('r:1', TRuleSeverity.Error, 0, 0, 'Zeile 1' + #10 + 'a, b: c')])], cRoot);
  Assert.IsTrue(Contains(mOutput, 'file=Src/Ein%2CTeil%3Ax.pas,'), mOutput);
  Assert.IsTrue(Contains(mOutput, 'title=r%3A1::Zeile 1%0Aa, b: c'), mOutput);
end;

procedure TFindingsOutputCiTests.GithubPathRelativeToSourceRoot;
var
  mFile: TCheckedFile;
begin
  mFile := MakeFile('A.pas', nil);
  mFile.FullPath := 'C:\Repo\Src\A.pas';
  Assert.AreEqual('Src/A.pas', TCiOutput.RelativePath(mFile, 'C:\Repo'));
  Assert.AreEqual('Src/A.pas', TCiOutput.RelativePath(mFile, 'c:\repo\'));
  // Außerhalb der Wurzel und ohne Wurzel gilt der Pfad des Laufs mit "/".
  mFile.Path := 'Teil\A.pas';
  Assert.AreEqual('Teil/A.pas', TCiOutput.RelativePath(mFile, 'D:\Anders'));
  Assert.AreEqual('Teil/A.pas', TCiOutput.RelativePath(mFile, ''));
  mFile.FullPath := 'C:\Repo Alt\A.pas';
  Assert.AreEqual('Teil/A.pas', TCiOutput.RelativePath(mFile, 'C:\Repo'), 'Nachbarordner mit Leerzeichen');
end;

procedure TFindingsOutputCiTests.GithubSummaryCountsAndLinks;
var
  mOutput: string;
begin
  mOutput := TCiOutput.GithubSummary([MakeFile('Src/A.pas', [
    MakeFinding('regel-a', TRuleSeverity.Error, 11, 2, 'Erste'),
    MakeFinding('regel-a', TRuleSeverity.Warning, 13, 0, 'Zweite'),
    MakeFinding('regel-b', TRuleSeverity.Hint, 0, 0, 'Dritte')])], cRoot,
    'https://github.com/o/r/blob/abc/');
  Assert.IsTrue(Contains(mOutput, '| `regel-a` | 1 | 1 | 0 | 0 | 2 |'), mOutput);
  Assert.IsTrue(Contains(mOutput, '| `regel-b` | 0 | 0 | 0 | 1 | 1 |'), mOutput);
  Assert.IsTrue(Contains(mOutput, '[Src/A.pas:12](https://github.com/o/r/blob/abc/Src/A.pas#L12)'), mOutput);
  Assert.IsTrue(Contains(mOutput, 'Erste'), mOutput);
  // Ohne Linkbasis steht die Stelle ohne Link.
  mOutput := TCiOutput.GithubSummary([MakeFile('Src/A.pas', [
    MakeFinding('regel-a', TRuleSeverity.Error, 11, 2, 'Erste')])], cRoot, '');
  Assert.IsTrue(Contains(mOutput, '| Src/A.pas:12 |'), mOutput);
  Assert.IsFalse(Contains(mOutput, 'https://'), mOutput);
end;

procedure TFindingsOutputCiTests.GithubSummaryLimitsTable;
var
  mFindings: TArray<TRuleFinding>;
  mIndex: Integer;
  mOutput: string;
begin
  SetLength(mFindings, 150);
  for mIndex := 0 to High(mFindings) do
  begin
    mFindings[mIndex] := MakeFinding('r', TRuleSeverity.Warning, mIndex, 0, 'M');
  end;
  mOutput := TCiOutput.GithubSummary([MakeFile('A.pas', mFindings)], cRoot, '');
  Assert.AreEqual(TCiOutput.cSummaryRows, CountOf(mOutput, '| A.pas:'), mOutput);
  Assert.IsTrue(Contains(mOutput, '| `r` | 0 | 150 | 0 | 0 | 150 |'), mOutput);
  Assert.IsFalse(Contains(mOutput, 'A.pas:101 '), mOutput);
end;

procedure TFindingsOutputCiTests.GithubSummaryEscapesTableCells;
var
  mOutput: string;
begin
  mOutput := TCiOutput.GithubSummary([MakeFile('A.pas', [
    MakeFinding('r', TRuleSeverity.Error, 0, 0, 'a|b' + #13#10 + 'c')])], cRoot, '');
  Assert.IsTrue(Contains(mOutput, 'a\|b c'), mOutput);
  // GitHub liest spitze Klammern als HTML und ließe sie samt Inhalt weg.
  mOutput := TCiOutput.GithubSummary([MakeFile('A.pas', [
    MakeFinding('r', TRuleSeverity.Error, 0, 0, 'THashSet<T> & <br>, &lt;')])], cRoot, '');
  Assert.IsTrue(Contains(mOutput, 'THashSet&lt;T> &amp; &lt;br>, &amp;lt;'), mOutput);
end;

procedure TFindingsOutputCiTests.GithubSummaryLinkEncodesPath;
var
  mOutside: TCheckedFile;
  mOutput: string;
begin
  mOutside := MakeFile('B.pas', [MakeFinding('r', TRuleSeverity.Error, 0, 0, 'M')]);
  mOutside.FullPath := '/anders/B.pas';
  mOutput := TCiOutput.GithubSummary([MakeFile('Src/Mein Teil (1).pas',
    [MakeFinding('r', TRuleSeverity.Error, 4, 0, 'M')]), mOutside], cRoot, 'https://github.com/o/r/blob/abc/');
  Assert.IsTrue(Contains(mOutput,
    '[Src/Mein Teil (1).pas:5](https://github.com/o/r/blob/abc/Src/Mein%20Teil%20%281%29.pas#L5)'), mOutput);
  Assert.IsTrue(Contains(mOutput, '| B.pas:1 |'), mOutput);
end;

procedure TFindingsOutputCiTests.GithubStepSummaryOnlyWithVariable;
var
  mFiles: TArray<TCheckedFile>;
  mFileName, mSummary: string;
begin
  mFiles := [MakeFile('Src/A.pas', [MakeFinding('regel-a', TRuleSeverity.Error, 11, 2, 'Erste')])];
  Assert.IsFalse(TCiOutput.TryStepSummary(mFiles, cRoot, EnvironmentOf(['GITHUB_SHA=abc']), mFileName, mSummary));
  Assert.AreEqual('', mFileName);
  Assert.AreEqual('', mSummary);
  Assert.IsTrue(TCiOutput.TryStepSummary(mFiles, cRoot, EnvironmentOf(['GITHUB_STEP_SUMMARY=/tmp/schritt.md',
    'GITHUB_SERVER_URL=https://github.com', 'GITHUB_REPOSITORY=o/r', 'GITHUB_SHA=abc']), mFileName, mSummary));
  Assert.AreEqual('/tmp/schritt.md', mFileName);
  Assert.IsTrue(Contains(mSummary, '[Src/A.pas:12](https://github.com/o/r/blob/abc/Src/A.pas#L12)'), mSummary);
  // Ohne Commit kein Link, die Zusammenfassung entsteht trotzdem.
  Assert.IsTrue(TCiOutput.TryStepSummary(mFiles, cRoot, EnvironmentOf(['GITHUB_STEP_SUMMARY=/tmp/schritt.md',
    'GITHUB_SERVER_URL=https://github.com', 'GITHUB_REPOSITORY=o/r']), mFileName, mSummary));
  Assert.IsTrue(Contains(mSummary, '| Src/A.pas:12 |'), mSummary);
  Assert.IsFalse(Contains(mSummary, 'https://'), mSummary);
end;

procedure TFindingsOutputCiTests.GitlabCodeQualityFields;
var
  mOutput: string;
begin
  mOutput := TCiOutput.RenderGitlab([MakeFile('Src/A.pas',
    [MakeFinding('regel-id', TRuleSeverity.Warning, 11, 2, 'Meldung "x"')])], cRoot);
  Assert.AreEqual('[', Copy(mOutput, 1, 1), mOutput);
  Assert.IsTrue(Contains(mOutput, '"description":"Meldung \"x\""'), mOutput);
  Assert.IsTrue(Contains(mOutput, '"check_name":"regel-id"'), mOutput);
  Assert.IsTrue(Contains(mOutput, '"fingerprint":"'), mOutput);
  Assert.IsTrue(Contains(mOutput, '"severity":"major"'), mOutput);
  Assert.IsTrue(Contains(mOutput, '"location":{"path":"Src/A.pas","lines":{"begin":12}}'), mOutput);
  Assert.AreEqual('[]', TCiOutput.RenderGitlab(nil, cRoot));
end;

function FingerprintOf(const AOutput: string): string;
var
  mStart: Integer;
begin
  mStart := Pos('"fingerprint":"', AOutput) + Length('"fingerprint":"');
  Result := Copy(AOutput, mStart, Pos('"', Copy(AOutput, mStart, MaxInt)) - 1);
end;

procedure TFindingsOutputCiTests.GitlabFingerprintStable;
var
  mFile: TCheckedFile;
  mFirst, mSecond, mOther: string;
begin
  mFile := MakeFile('Src/A.pas', [MakeFinding('r', TRuleSeverity.Error, 3, 0, 'M')]);
  mFile.Marks := [MakeMark(mFile.Findings[0], TBaselineState.None)];
  mFirst := FingerprintOf(TCiOutput.RenderGitlab([mFile], cRoot));
  mSecond := FingerprintOf(TCiOutput.RenderGitlab([mFile], cRoot));
  Assert.IsTrue(mFirst <> '');
  Assert.AreEqual(mFirst, mSecond);
  // Verschoben (andere Zeile, gleicher Zeilen-Fingerabdruck): derselbe Abdruck wie SARIF atlasBaseline/v1.
  mFile.Findings[0].Range := TTextRange.Create(9, 0, 9, 4);
  mFile.Marks := [MakeMark(mFile.Findings[0], TBaselineState.None)];
  Assert.AreEqual(mFirst, FingerprintOf(TCiOutput.RenderGitlab([mFile], cRoot)));
  // Andere Datei: anderer Abdruck.
  mFile.Path := 'Src/B.pas';
  mFile.FullPath := cRoot + '/Src/B.pas';
  mOther := FingerprintOf(TCiOutput.RenderGitlab([mFile], cRoot));
  Assert.AreNotEqual(mFirst, mOther);
  // Zwei gleiche Treffer derselben Datei: verschiedene Abdrücke.
  mFile.Findings := [mFile.Findings[0], mFile.Findings[0]];
  mFile.Marks := [mFile.Marks[0], mFile.Marks[0]];
  mFirst := TCiOutput.RenderGitlab([mFile], cRoot);
  Assert.IsTrue(Contains(mFirst, ':1"'), mFirst);
  Assert.IsTrue(Contains(mFirst, ':2"'), mFirst);
end;

procedure TFindingsOutputCiTests.GitlabSkipsBaselineEntries;
var
  mFile: TCheckedFile;
  mOutput: string;
begin
  mFile := MakeFile('A.pas', [MakeFinding('neu', TRuleSeverity.Error, 3, 0, 'M')]);
  mFile.Marks := [MakeMark(mFile.Findings[0], TBaselineState.New),
    MakeMark(MakeFinding('alt', TRuleSeverity.Error, 4, 0, 'M'), TBaselineState.Unchanged),
    MakeMark(MakeFinding('weg', TRuleSeverity.Error, 5, 0, 'M'), TBaselineState.Absent)];
  mOutput := TCiOutput.RenderGitlab([mFile], cRoot);
  Assert.IsTrue(Contains(mOutput, '"check_name":"neu"'), mOutput);
  Assert.IsFalse(Contains(mOutput, '"alt"'), mOutput);
  Assert.IsFalse(Contains(mOutput, '"weg"'), mOutput);
end;

procedure TFindingsOutputCiTests.GitlabMapsSeverities;
var
  mOutput: string;
begin
  mOutput := TCiOutput.RenderGitlab([MakeFile('A.pas', [
    MakeFinding('e', TRuleSeverity.Error, 0, 0, 'x'),
    MakeFinding('i', TRuleSeverity.Information, 1, 0, 'x'),
    MakeFinding('h', TRuleSeverity.Hint, 2, 0, 'x')])], cRoot);
  Assert.IsTrue(Contains(mOutput, '"check_name":"e","fingerprint"'), mOutput);
  Assert.IsTrue(Contains(mOutput, '"severity":"critical"'), mOutput);
  Assert.IsTrue(Contains(mOutput, '"severity":"minor"'), mOutput);
  Assert.IsTrue(Contains(mOutput, '"severity":"info"'), mOutput);
end;

procedure TFindingsOutputCiTests.CheckstyleXml;
var
  mOutput: string;
begin
  mOutput := TCiOutput.RenderCheckstyle([MakeFile('Src/A.pas', [
    MakeFinding('regel-id', TRuleSeverity.Warning, 11, 2, 'Meldung'),
    MakeFinding('h', TRuleSeverity.Hint, 0, 0, 'x')]), MakeFile('Src/B.pas', nil)], cRoot);
  Assert.IsTrue(Contains(mOutput, '<?xml version="1.0" encoding="UTF-8"?>'), mOutput);
  Assert.IsTrue(Contains(mOutput, '<checkstyle version="'), mOutput);
  Assert.IsTrue(Contains(mOutput, '<file name="Src/A.pas">'), mOutput);
  Assert.IsTrue(Contains(mOutput,
    '<error line="12" column="3" severity="warning" message="Meldung" source="atlas.regel-id"/>'), mOutput);
  Assert.IsTrue(Contains(mOutput, 'severity="info"'), mOutput);
  // Dateien ohne Treffer stehen leer da: Der Leser weiß so, dass sie geprüft wurden.
  Assert.IsTrue(Contains(mOutput, '<file name="Src/B.pas"/>'), mOutput);
  Assert.IsTrue(Contains(mOutput, '</checkstyle>'), mOutput);
end;

procedure TFindingsOutputCiTests.CheckstyleEscapesXml;
var
  mOutput: string;
begin
  Assert.AreEqual('a&amp;b&lt;c&gt;d&quot;e&apos;f&#10;g', TCiOutput.XmlText('a&b<c>d"e''f' + #10 + 'g'));
  // Steuerzeichen sind in XML 1.0 nicht erlaubt und entfallen.
  Assert.AreEqual('ab', TCiOutput.XmlText('a' + #1 + 'b'));
  mOutput := TCiOutput.RenderCheckstyle([MakeFile('A&B.pas',
    [MakeFinding('r', TRuleSeverity.Error, 0, 0, '<T> & "x"')])], cRoot);
  Assert.IsTrue(Contains(mOutput, '<file name="A&amp;B.pas">'), mOutput);
  Assert.IsTrue(Contains(mOutput, 'message="&lt;T&gt; &amp; &quot;x&quot;"'), mOutput);
end;

procedure TFindingsOutputCiTests.JunitSuitePerRuleAndCleanFiles;
var
  mOutput: string;
begin
  mOutput := TCiOutput.RenderJunit([MakeFile('Src/A.pas', [
    MakeFinding('regel-a', TRuleSeverity.Error, 11, 2, 'Erste'),
    MakeFinding('regel-a', TRuleSeverity.Error, 13, 0, 'Zweite'),
    MakeFinding('regel-b', TRuleSeverity.Error, 0, 0, 'Dritte')]), MakeFile('Src/B.pas', nil)],
    TFailOn.Error, cRoot);
  Assert.IsTrue(Contains(mOutput, '<testsuites name="Atlas" tests="4" failures="3">'), mOutput);
  Assert.IsTrue(Contains(mOutput, '<testsuite name="regel-a" tests="2" failures="2">'), mOutput);
  Assert.IsTrue(Contains(mOutput, '<testsuite name="regel-b" tests="1" failures="1">'), mOutput);
  Assert.IsTrue(Contains(mOutput,
    '<testcase name="Src/A.pas:12:3" classname="regel-a" file="Src/A.pas" line="12">' +
    '<failure type="error" message="Erste">Src/A.pas(12,3): error regel-a: Erste</failure></testcase>'), mOutput);
  // Datei ohne Fehlschlag: ein bestandener Testfall.
  Assert.IsTrue(Contains(mOutput, '<testsuite name="files" tests="1" failures="0">'), mOutput);
  Assert.IsTrue(Contains(mOutput, '<testcase name="Src/B.pas" classname="files" file="Src/B.pas"/>'), mOutput);
end;

procedure TFindingsOutputCiTests.JunitHonoursFailOn;
var
  mFiles: TArray<TCheckedFile>;
  mOutput: string;
begin
  mFiles := [MakeFile('A.pas', [MakeFinding('w', TRuleSeverity.Warning, 0, 0, 'x'),
    MakeFinding('h', TRuleSeverity.Hint, 1, 0, 'x')])];
  // Warnung unter --fail-on error: kein Fehlschlag, die Datei gilt als bestanden.
  mOutput := TCiOutput.RenderJunit(mFiles, TFailOn.Error, cRoot);
  Assert.IsTrue(Contains(mOutput, 'tests="1" failures="0"'), mOutput);
  Assert.IsFalse(Contains(mOutput, '<failure'), mOutput);
  mOutput := TCiOutput.RenderJunit(mFiles, TFailOn.Warning, cRoot);
  Assert.IsTrue(Contains(mOutput, '<testsuite name="w" tests="1" failures="1">'), mOutput);
  Assert.IsFalse(Contains(mOutput, 'name="h"'), mOutput);
  Assert.IsFalse(Contains(mOutput, '<testsuite name="files"'), mOutput);
  mOutput := TCiOutput.RenderJunit(mFiles, TFailOn.Never, cRoot);
  Assert.IsFalse(Contains(mOutput, '<failure'), mOutput);
end;

procedure TFindingsOutputCiTests.JunitEscapesXml;
var
  mOutput: string;
begin
  mOutput := TCiOutput.RenderJunit([MakeFile('A.pas',
    [MakeFinding('r', TRuleSeverity.Error, 0, 0, 'a < b & "c"' + #10 + 'd')])], TFailOn.Error, cRoot);
  Assert.IsTrue(Contains(mOutput, 'message="a &lt; b &amp; &quot;c&quot;&#10;d"'), mOutput);
  Assert.IsFalse(Contains(mOutput, '"c"'), mOutput);
end;

procedure TFindingsOutputCiTests.UnreadableFileIsAnError;
var
  mFile: TCheckedFile;
  mOutput: string;
begin
  mFile := MakeFile('Src/A.pas', nil);
  mFile.Error := 'gesperrt & weg';
  mOutput := TCiOutput.RenderJunit([mFile, MakeFile('Src/B.pas', nil)], TFailOn.Never, cRoot);
  Assert.IsTrue(Contains(mOutput, '<testsuites name="Atlas" tests="2" failures="0" errors="1">'), mOutput);
  Assert.IsTrue(Contains(mOutput, '<testsuite name="files" tests="2" failures="0" errors="1">'), mOutput);
  Assert.IsTrue(Contains(mOutput, '<testcase name="Src/A.pas" classname="files" file="Src/A.pas">' +
    '<error type="read" message="gesperrt &amp; weg"/></testcase>'), mOutput);
  Assert.IsTrue(Contains(mOutput, '<testcase name="Src/B.pas" classname="files" file="Src/B.pas"/>'), mOutput);
  mOutput := TCiOutput.RenderCheckstyle([mFile], cRoot);
  Assert.IsTrue(Contains(mOutput, '<file name="Src/A.pas">'), mOutput);
  Assert.IsTrue(Contains(mOutput, '<error line="1" column="1" severity="error" message="gesperrt &amp; weg" ' +
    'source="atlas.read-error"/>'), mOutput);
end;

procedure TFindingsOutputCiTests.RenderDispatchesCiFormats;
var
  mFiles: TArray<TCheckedFile>;
begin
  mFiles := [MakeFile('A.pas', [MakeFinding('r', TRuleSeverity.Warning, 0, 0, 'x')])];
  Assert.IsTrue(Contains(TCiOutput.Render(mFiles, TFindingsFormat.Github, nil, cRoot, TFailOn.Error), '::warning '));
  Assert.IsTrue(Contains(TCiOutput.Render(mFiles, TFindingsFormat.Gitlab, nil, cRoot, TFailOn.Error), '"check_name"'));
  Assert.IsTrue(Contains(TCiOutput.Render(mFiles, TFindingsFormat.Checkstyle, nil, cRoot, TFailOn.Error), '<checkstyle'));
  Assert.IsFalse(Contains(TCiOutput.Render(mFiles, TFindingsFormat.Junit, nil, cRoot, TFailOn.Error), '<failure'));
  Assert.IsTrue(Contains(TCiOutput.Render(mFiles, TFindingsFormat.Junit, nil, cRoot, TFailOn.Warning),
    '<failure'));
end;

initialization
  TDUnitX.RegisterTestFixture(TFindingsOutputCiTests);

end.
