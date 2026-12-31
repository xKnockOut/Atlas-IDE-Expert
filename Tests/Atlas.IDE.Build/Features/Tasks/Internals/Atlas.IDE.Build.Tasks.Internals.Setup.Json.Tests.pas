unit Atlas.IDE.Build.Tasks.Internals.Setup.Json.Tests;

// Tests für das Einfügen von Aufgaben in die atlas.json (#2298): Der Rest der Datei bleibt Zeichen für Zeichen
// erhalten (Einrückung, Kommentare, Zeilenenden), neue Zeilen folgen der Datei, die Datei bleibt lesbar.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Build.Tasks.Contract.Setup;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTaskSetupJsonTests = class
  private
    function Task(const AName: string; AGroup: Integer): TAtlasTaskCandidate;
    /// <summary>Fügt ein und prüft, dass vor und hinter der Einfügestelle alles unverändert ist; liefert den Text.
    /// </summary>
    function InsertKeeping(const AText: string; const ATasks: TAtlasTaskCandidates): string;
  public
    [Test]
    procedure IntoExistingTasksKeepsEverythingElseByteForByte;
    [Test]
    procedure KeepsLineFeedsTabsAndComments;
    [Test]
    procedure AddsTheSectionWhenMissing;
    [Test]
    procedure FillsAnEmptyTasksArray;
    [Test]
    procedure RespectsATrailingComma;
    [Test]
    procedure EmptyFileGetsANewFile;
    [Test]
    procedure ResultIsReadByTheTaskParser;
    [Test]
    procedure RendersEscapesAndOptionalMembers;
    [Test]
    procedure FindsTheNamesInTheFile;
    [Test]
    procedure ErrorsLeaveTheTextUnchanged;
    [Test]
    procedure DetectsBreakAndIndent;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Jsonc,
  Atlas.IDE.Build.Tasks.Contract,
  Atlas.IDE.Build.Tasks.Internals.Definitions,
  Atlas.IDE.Build.Tasks.Internals.Setup.Json;

const
  cCrLf = #13#10;

function TAtlasTaskSetupJsonTests.Task(const AName: string; AGroup: Integer): TAtlasTaskCandidate;
begin
  Result := Default(TAtlasTaskCandidate);
  Result.Name := AName;
  Result.Command := 'pwsh';
  Result.Args := TArray<string>.Create('Tools/' + AName + '.ps1');
  Result.Group := TAtlasTaskGroup(AGroup);
  Result.Matcher := TAtlasTaskMatcherKind.Pwsh;
end;

function TAtlasTaskSetupJsonTests.InsertKeeping(const AText: string; const ATasks: TAtlasTaskCandidates): string;
var
  mError: TAtlasTaskJsonError;
  mPosition: Integer;
  mHead: Integer;
  mTail: Integer;
begin
  Assert.IsTrue(TAtlasTaskSetupJson.Insert(AText, ATasks, False, Result, mError, mPosition), 'Einfügen');
  Assert.IsTrue(Length(Result) > Length(AText), 'länger');
  // Gemeinsamer Anfang und gemeinsames Ende müssen zusammen die ganze alte Datei ergeben: nur eine Einfügung.
  mHead := 0;
  while (mHead < Length(AText)) and (AText[mHead + 1] = Result[mHead + 1]) do
  begin
    Inc(mHead);
  end;
  mTail := 0;
  while (mTail < Length(AText) - mHead) and (AText[Length(AText) - mTail] = Result[Length(Result) - mTail]) do
  begin
    Inc(mTail);
  end;
  Assert.AreEqual(Integer(Length(AText)), mHead + mTail, 'nur eine zusammenhängende Einfügung');
  Assert.AreEqual(0, TJsoncScanner.SyntaxError(Result), 'Ergebnis ist JSON');
end;

procedure TAtlasTaskSetupJsonTests.IntoExistingTasksKeepsEverythingElseByteForByte;
var
  mText, mResult: string;
begin
  mText := '{' + cCrLf + '    "other": { "a": [1, 2] },' + cCrLf + '    "tasks": [' + cCrLf + '        {' + cCrLf +
    '            "name": "Alt", "command": "x"' + cCrLf + '        }' + cCrLf + '    ],' + cCrLf + '    "z": 1' + cCrLf + '}' +
    cCrLf;
  mResult := InsertKeeping(mText, TArray<TAtlasTaskCandidate>.Create(Task('Check-A', 0), Task('Update-B', 3)));
  // Zeilenenden und Einrückung der Datei (vier Leerzeichen, CRLF) gelten für die neuen Zeilen.
  Assert.IsTrue(Pos('        }' + ',' + cCrLf + '        {' + cCrLf + '            "name": "Check-A"', mResult) > 0);
  Assert.IsTrue(Pos('"group": "check"', mResult) > 0);
  Assert.IsTrue(Pos('"group": "other"', mResult) > 0);
  Assert.IsFalse(Pos(#10 + '  ', StringReplace(mResult, cCrLf, #1, [rfReplaceAll])) > 0, 'kein LF allein');
end;

procedure TAtlasTaskSetupJsonTests.KeepsLineFeedsTabsAndComments;
var
  mText, mResult: string;
begin
  mText := '// Einstellungen des Projekts' + #10 + '{' + #10 + #9 + '/* Aufgaben */' + #10 + #9 + '"tasks": [' + #10 + #9 + #9 +
    '{ "name": "Alt", "command": "x" } // bleibt' + #10 + #9 + ']' + #10 + '}' + #10;
  mResult := InsertKeeping(mText, TArray<TAtlasTaskCandidate>.Create(Task('Check-A', 0)));
  Assert.IsTrue(Pos('// bleibt', mResult) > 0);
  Assert.IsTrue(Pos(#9 + #9 + '{' + #10 + #9 + #9 + #9 + '"name": "Check-A"', mResult) > 0, 'Tabs wie in der Datei');
  Assert.IsTrue(Pos(#13, mResult) = 0, 'LF bleibt LF');
end;

procedure TAtlasTaskSetupJsonTests.AddsTheSectionWhenMissing;
var
  mText, mResult: string;
begin
  mText := '{' + cCrLf + '  "format": { "indent": 2 },' + cCrLf + '  "x": true' + cCrLf + '}' + cCrLf;
  mResult := InsertKeeping(mText, TArray<TAtlasTaskCandidate>.Create(Task('Check-A', 0)));
  Assert.IsTrue(Pos('"x": true,' + cCrLf + '  "tasks": [' + cCrLf + '    {', mResult) > 0);
  Assert.IsTrue(Pos(cCrLf + '  ]' + cCrLf + '}' + cCrLf, mResult) > 0);
  // In einem leeren Objekt in einer Zeile.
  mResult := InsertKeeping('{}', TArray<TAtlasTaskCandidate>.Create(Task('Check-A', 0)));
  Assert.IsTrue(Pos('"tasks": [', mResult) > 0);
  Assert.AreEqual('}', Copy(mResult, Length(mResult), 1));
end;

procedure TAtlasTaskSetupJsonTests.FillsAnEmptyTasksArray;
var
  mResult: string;
begin
  mResult := InsertKeeping('{ "tasks": [] }', TArray<TAtlasTaskCandidate>.Create(Task('Check-A', 0)));
  Assert.IsTrue(Pos('"name": "Check-A"', mResult) > 0);
  mResult := InsertKeeping('{' + cCrLf + '  "tasks": [' + cCrLf + '  ]' + cCrLf + '}', TArray<TAtlasTaskCandidate>.Create(
    Task('Check-A', 0)));
  Assert.IsTrue(Pos('"name": "Check-A"', mResult) > 0);
end;

procedure TAtlasTaskSetupJsonTests.RespectsATrailingComma;
var
  mResult: string;
begin
  mResult := InsertKeeping('{ "tasks": [ { "name": "Alt", "command": "x" }, ] }', TArray<TAtlasTaskCandidate>.Create(
    Task('Check-A', 0)));
  Assert.IsFalse(Pos(',,', mResult) > 0, 'kein doppeltes Komma');
end;

procedure TAtlasTaskSetupJsonTests.EmptyFileGetsANewFile;
var
  mResult: string;
  mError: TAtlasTaskJsonError;
  mPosition: Integer;
begin
  Assert.IsTrue(TAtlasTaskSetupJson.Insert('', TArray<TAtlasTaskCandidate>.Create(Task('Check-A', 0)), False, mResult,
    mError, mPosition));
  Assert.AreEqual('{' + cCrLf + '  "tasks": [' + cCrLf + '    {' + cCrLf + '      "name": "Check-A",' + cCrLf +
    '      "command": "pwsh",' + cCrLf + '      "args": ["Tools/Check-A.ps1"],' + cCrLf + '      "group": "check",' +
    cCrLf + '      "matcher": "pwsh"' + cCrLf + '    }' + cCrLf + '  ]' + cCrLf + '}' + cCrLf, mResult);
  Assert.AreEqual(0, TJsoncScanner.SyntaxError(mResult));
end;

procedure TAtlasTaskSetupJsonTests.ResultIsReadByTheTaskParser;
var
  mResult: string;
  mError: TAtlasTaskJsonError;
  mPosition: Integer;
  mIssues: TAtlasTaskIssues;
  mTasks: TAtlasTaskDefinitions;
  mFirst: TAtlasTaskCandidate;
begin
  mFirst := Task('Check-A', 0);
  mFirst.Cwd := '${groupDir}';
  Assert.IsTrue(TAtlasTaskSetupJson.Insert('{ "tasks": [ { "name": "Alt", "command": "x" } ] }',
    TArray<TAtlasTaskCandidate>.Create(mFirst, Task('Test-B', 2)), True, mResult, mError, mPosition));
  mIssues := nil;
  mTasks := TAtlasTasks.Parse(mResult, TAtlasTaskOrigin.Project, mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual(3, Integer(Length(mTasks)));
  Assert.AreEqual('Check-A', mTasks[1].Name);
  Assert.AreEqual('${groupDir}', mTasks[1].Cwd);
  Assert.AreEqual('Tools/Check-A.ps1', mTasks[1].Args[0]);
  Assert.IsTrue(mTasks[1].Group = TAtlasTaskGroup.Check);
  Assert.IsTrue(mTasks[1].Matcher.Kind = TAtlasTaskMatcherKind.Pwsh);
  Assert.IsTrue(mTasks[1].HasBeforeBuild and (mTasks[1].BeforeBuild = TAtlasTaskBeforeBuild.Warn));
  Assert.IsFalse(mTasks[2].HasBeforeBuild, 'beforeBuild nur für die Gruppe check');
  Assert.IsTrue(mTasks[2].Group = TAtlasTaskGroup.Test);
end;

procedure TAtlasTaskSetupJsonTests.RendersEscapesAndOptionalMembers;
var
  mTask: TAtlasTaskCandidate;
  mText: string;
begin
  mTask := Task('Say "hi"', 3);
  mTask.Command := 'C:\Tools\x.exe';
  mTask.Args := nil;
  mTask.Matcher := TAtlasTaskMatcherKind.None;
  mText := TAtlasTaskSetupJson.Render(TArray<TAtlasTaskCandidate>.Create(mTask), True, '  ', #10, 1);
  Assert.AreEqual('  {' + #10 + '    "name": "Say \"hi\"",' + #10 + '    "command": "C:\\Tools\\x.exe",' + #10 +
    '    "group": "other",' + #10 + '    "matcher": "none"' + #10 + '  }', mText);
end;

procedure TAtlasTaskSetupJsonTests.FindsTheNamesInTheFile;
var
  mNames: TArray<string>;
begin
  mNames := TAtlasTaskSetupJson.TaskNames('// c' + #10 + '{ "x": { "tasks": [ {"name":"nein","command":"a"} ] },' +
    #10 + ' "tasks": [ { "command": "a" }, { "name": "Eins", "command": "a" }, {"name": "Zw\"ei", "command": "b"}, 5 ] }');
  Assert.AreEqual(2, Integer(Length(mNames)));
  Assert.AreEqual('Eins', mNames[0]);
  Assert.AreEqual('Zw"ei', mNames[1]);
  Assert.AreEqual(0, Integer(Length(TAtlasTaskSetupJson.TaskNames('kein JSON'))));
  Assert.AreEqual(0, Integer(Length(TAtlasTaskSetupJson.TaskNames('{ "tasks": 5 }'))));
end;

procedure TAtlasTaskSetupJsonTests.ErrorsLeaveTheTextUnchanged;
var
  mResult: string;
  mError: TAtlasTaskJsonError;
  mPosition: Integer;
  mTasks: TAtlasTaskCandidates;
begin
  mTasks := TArray<TAtlasTaskCandidate>.Create(Task('Check-A', 0));
  Assert.IsFalse(TAtlasTaskSetupJson.Insert('{ "tasks": [ ', mTasks, False, mResult, mError, mPosition));
  Assert.IsTrue(mError = TAtlasTaskJsonError.Syntax);
  Assert.AreEqual('{ "tasks": [ ', mResult);
  Assert.IsFalse(TAtlasTaskSetupJson.Insert('[1, 2]', mTasks, False, mResult, mError, mPosition));
  Assert.IsTrue(mError = TAtlasTaskJsonError.NotAnObject);
  Assert.IsFalse(TAtlasTaskSetupJson.Insert('{ "tasks": { "a": 1 } }', mTasks, False, mResult, mError, mPosition));
  Assert.IsTrue(mError = TAtlasTaskJsonError.TasksNotAnArray);
  Assert.AreEqual('{ "tasks": { "a": 1 } }', mResult);
  // Nichts einzufügen: nichts ändern, auch bei kaputtem Text.
  Assert.IsTrue(TAtlasTaskSetupJson.Insert('kaputt', nil, False, mResult, mError, mPosition));
  Assert.AreEqual('kaputt', mResult);
end;

procedure TAtlasTaskSetupJsonTests.DetectsBreakAndIndent;
begin
  Assert.AreEqual(#13#10, TAtlasTaskSetupJson.BreakOf('a' + #13#10 + 'b' + #10));
  Assert.AreEqual(#10, TAtlasTaskSetupJson.BreakOf('a' + #10 + 'b' + #13#10));
  Assert.AreEqual(#13#10, TAtlasTaskSetupJson.BreakOf('{}'), 'Vorgabe CRLF');
  Assert.AreEqual('    ', TAtlasTaskSetupJson.KeyIndentOf('{' + #10 + '    "a": 1' + #10 + '}'));
  Assert.AreEqual(#9, TAtlasTaskSetupJson.KeyIndentOf('{' + #10 + #9 + '"a": 1' + #10 + '}'));
  Assert.AreEqual('  ', TAtlasTaskSetupJson.KeyIndentOf('{}'), 'Vorgabe zwei Leerzeichen');
end;

end.
