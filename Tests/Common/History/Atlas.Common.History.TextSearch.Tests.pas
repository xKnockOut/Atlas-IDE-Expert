unit Atlas.Common.History.TextSearch.Tests;

// Tests der Suche im Verlauf (#2289): Aufbau der git-Argumente (Suchtext als ein Argument, nie als Option lesbar),
// Zählen der Vorkommen je Modus und Auswerten des Unterschieds je Commit zu +n / −m je Datei.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TTextHistoryTests = class
  public
    /// <summary>Zu prüfende Commits: ohne Merges ab HEAD bzw. erste Elternlinie ab dem genannten Commit.</summary>
    [Test]
    procedure RevisionsWithoutMergesOrFirstParent;
    /// <summary>Beginn der Suche: nur eine Commit-Kennung, nie eine Option oder ein Bereich.</summary>
    [Test]
    procedure StartIsOnlyACommitId;
    [Test]
    procedure TextSearchUsesPickaxe;
    /// <summary>Mit erster Elternlinie zählt bei einem Merge der Unterschied zur ersten Elternlinie.</summary>
    [Test]
    procedure FirstParentDiffsMerges;
    [Test]
    procedure SearchTextAndPathNeverReadAsOption;
    [Test]
    procedure WordRegexAndCaseOptions;
    /// <summary>Ganzes Wort als eigene Argumente (get_merge_risks, #3637): Wortgrenzen und maskierte Zeichen.
    /// </summary>
    [Test]
    procedure WordArgumentsEscapeTheName;
    /// <summary>Geänderte Zeilen mit dem ganzen Wort (get_merge_risks, #3637): -G mit Wortgrenzen.</summary>
    [Test]
    procedure ChangedLineArgumentsEscapeTheName;
    [Test]
    procedure WholeRepositoryHasNoPath;
    [Test]
    procedure InvalidQueryHasNoArguments;
    [Test]
    procedure CountsOccurrencesPerMode;
    [Test]
    procedure CountsAddedAndRemovedPerFile;
    [Test]
    procedure RemovedLineLookingLikeHeaderCounts;
    [Test]
    procedure DeletedFileKeepsItsPath;
    [Test]
    procedure MovedBetweenFiles;
    [Test]
    procedure LastRemovedIsNewestWithMoreRemoved;
    [Test]
    procedure RepositoryPathFromBaseOrAbsolute;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.Common.History.Contract,
  Atlas.Common.History.TextSearch;

function Query(const AText: string; AMode: TTextHistoryMode; const APath: string): TTextHistoryQuery;
begin
  Result := Default(TTextHistoryQuery);
  Result.Text := AText;
  Result.Mode := AMode;
  Result.Path := APath;
  Result.Limit := 20;
end;

function Joined(const AArguments: TArray<string>): string;
begin
  Result := string.Join('|', AArguments);
end;

/// <summary>Commit mit dem Unterschied APatch (Zeilen mit #10 getrennt).</summary>
function LineCommit(const ARevision, AMessage, APatch: string): TSymbolLineCommit;
begin
  Result := Default(TSymbolLineCommit);
  Result.Revision := ARevision;
  Result.Author := 'Atlas Test';
  Result.Date := EncodeDateTime(2026, 11, 4, 10, 0, 0, 0);
  Result.Message := AMessage;
  Result.Patch := APatch.Split([#10]);
end;

function FileHeader(const APath: string): string;
begin
  Result := 'diff --git a/' + APath + ' b/' + APath + #10'index 1..2 100644'#10'--- a/' + APath + #10'+++ b/' + APath +
    #10;
end;

/// <summary>Argumente von git log für AQuery und die Commits c1 und c2.</summary>
function LogArguments(const AQuery: TTextHistoryQuery): TArray<string>;
begin
  Result := TTextHistory.LogArguments(AQuery, ['c1', 'c2']);
end;

procedure TTextHistoryTests.RevisionsWithoutMergesOrFirstParent;
var
  mQuery: TTextHistoryQuery;
begin
  mQuery := Query('Foo', TTextHistoryMode.Text, '');
  Assert.AreEqual('rev-list|--no-merges|HEAD', Joined(TTextHistory.RevisionArguments(mQuery)));
  mQuery.Path := '-a.pas';
  mQuery.FirstParent := True;
  mQuery.Start := '5d03e7bbb';
  Assert.AreEqual('rev-list|--first-parent|5d03e7bbb|--|-a.pas', Joined(TTextHistory.RevisionArguments(mQuery)));
end;

procedure TTextHistoryTests.StartIsOnlyACommitId;
var
  mQuery: TTextHistoryQuery;
begin
  mQuery := Query('Foo', TTextHistoryMode.Text, '');
  mQuery.Start := '--all';
  Assert.IsFalse(TTextHistory.Valid(mQuery), 'Option');
  mQuery.Start := 'main..dev';
  Assert.IsFalse(TTextHistory.Valid(mQuery), 'Bereich');
  mQuery.Start := '5D03e7';
  Assert.IsTrue(TTextHistory.Valid(mQuery), 'Kennung');
  mQuery.Skip := -1;
  Assert.IsFalse(TTextHistory.Valid(mQuery), 'negativ');
end;

procedure TTextHistoryTests.TextSearchUsesPickaxe;
var
  mArguments: TArray<string>;
begin
  mArguments := LogArguments(Query('ProcessMessages', TTextHistoryMode.Text, 'Src/A.pas'));
  Assert.Contains(Joined(mArguments), '|log|');
  Assert.Contains(Joined(mArguments), '|-SProcessMessages|');
  Assert.Contains(Joined(mArguments), '|-p|--unified=0|');
  Assert.Contains(Joined(mArguments), '|--no-walk=unsorted|');
  Assert.Contains(Joined(mArguments), '|c1|c2|--|Src/A.pas');
  Assert.DoesNotContain(Joined(mArguments), '--first-parent');
  Assert.DoesNotContain(Joined(mArguments), '--pickaxe-regex');
  Assert.DoesNotContain(Joined(mArguments), '--regexp-ignore-case');
  Assert.AreEqual('--', mArguments[High(mArguments) - 1]);
  Assert.AreEqual('Src/A.pas', mArguments[High(mArguments)]);
end;

procedure TTextHistoryTests.FirstParentDiffsMerges;
var
  mQuery: TTextHistoryQuery;
begin
  mQuery := Query('Foo', TTextHistoryMode.Text, '');
  mQuery.FirstParent := True;
  Assert.Contains(Joined(LogArguments(mQuery)), '|--first-parent|-m|');
end;

procedure TTextHistoryTests.SearchTextAndPathNeverReadAsOption;
var
  mArguments: TArray<string>;
  mArgument: string;
begin
  mArguments := LogArguments(Query('--output=x y', TTextHistoryMode.Text, '-a.pas'));
  Assert.Contains(Joined(mArguments), '|-S--output=x y|');
  for mArgument in mArguments do
  begin
    Assert.AreNotEqual('--output=x y', mArgument);
  end;
  Assert.AreEqual('--', mArguments[High(mArguments) - 1]);
  Assert.AreEqual('-a.pas', mArguments[High(mArguments)]);
end;

procedure TTextHistoryTests.WordRegexAndCaseOptions;
var
  mQuery: TTextHistoryQuery;
begin
  mQuery := Query('a.b(c', TTextHistoryMode.Word, '');
  Assert.Contains(Joined(LogArguments(mQuery)), '|--pickaxe-regex|-S\ba\.b\(c\b');
  mQuery := Query('Queue\(nil', TTextHistoryMode.Regex, '');
  mQuery.IgnoreCase := True;
  Assert.Contains(Joined(LogArguments(mQuery)), '|-GQueue\(nil');
  Assert.Contains(Joined(LogArguments(mQuery)), '|--regexp-ignore-case');
  Assert.DoesNotContain(Joined(LogArguments(mQuery)), '-S');
end;

procedure TTextHistoryTests.WordArgumentsEscapeTheName;
begin
  Assert.AreEqual('--pickaxe-regex|-S\bTBox\.Wert\b', Joined(TTextHistory.WordArguments('TBox.Wert')));
end;

procedure TTextHistoryTests.ChangedLineArgumentsEscapeTheName;
begin
  Assert.AreEqual('-G\bTBox\.Wert\b', Joined(TTextHistory.ChangedLineArguments('TBox.Wert')));
end;

procedure TTextHistoryTests.WholeRepositoryHasNoPath;
var
  mArguments: TArray<string>;
begin
  mArguments := LogArguments(Query('Foo', TTextHistoryMode.Text, ''));
  Assert.AreEqual('c2', mArguments[High(mArguments)]);
end;

procedure TTextHistoryTests.InvalidQueryHasNoArguments;
var
  mQuery: TTextHistoryQuery;
begin
  Assert.AreEqual(0, Integer(Length(LogArguments(Query('', TTextHistoryMode.Text, '')))));
  Assert.AreEqual(0, Integer(Length(LogArguments(Query('a'#10'b', TTextHistoryMode.Text, '')))));
  mQuery := Query('Foo', TTextHistoryMode.Text, '');
  mQuery.Limit := 0;
  Assert.AreEqual(0, Integer(Length(LogArguments(mQuery))));
  Assert.AreEqual(0, Integer(Length(TTextHistory.RevisionArguments(mQuery))));
  mQuery.Limit := TTextHistory.cMaxLimit + 1;
  Assert.AreEqual(0, Integer(Length(LogArguments(mQuery))));
end;

procedure TTextHistoryTests.CountsOccurrencesPerMode;
var
  mQuery: TTextHistoryQuery;
begin
  mQuery := Query('Foo', TTextHistoryMode.Text, '');
  Assert.AreEqual(2, TTextHistory.Count('Foo; foo; FooBar', mQuery));
  mQuery.IgnoreCase := True;
  Assert.AreEqual(3, TTextHistory.Count('Foo; foo; FooBar', mQuery));
  mQuery.Mode := TTextHistoryMode.Word;
  Assert.AreEqual(2, TTextHistory.Count('Foo; foo; FooBar; X_Foo', mQuery));
  mQuery := Query('Queue\(nil', TTextHistoryMode.Regex, '');
  Assert.AreEqual(1, TTextHistory.Count('TThread.Queue(nil, P); Queue(Self)', mQuery));
  mQuery := Query('a.b', TTextHistoryMode.Text, '');
  Assert.AreEqual(1, TTextHistory.Count('a.b axb', mQuery), 'Text ohne Muster');
end;

procedure TTextHistoryTests.CountsAddedAndRemovedPerFile;
var
  mCommits: TArray<TTextHistoryCommit>;
begin
  mCommits := TTextHistory.Evaluate([LineCommit('c1', 'Weg damit (#5)'#10#10'Text', FileHeader('Src/A.pas') +
    '@@ -10,2 +10,0 @@'#10'-  Application.ProcessMessages;'#10'-  ProcessMessages; ProcessMessages;'#10 +
    FileHeader('Src/B.pas') + '@@ -3,0 +4,1 @@'#10'+  ProcessMessages;')],
    Query('ProcessMessages', TTextHistoryMode.Text, ''));
  Assert.AreEqual(1, Integer(Length(mCommits)));
  Assert.AreEqual('c1', mCommits[0].Revision);
  Assert.AreEqual('Weg damit (#5)', mCommits[0].Summary);
  Assert.AreEqual('Atlas Test', mCommits[0].Author);
  Assert.AreEqual(1, mCommits[0].Added);
  Assert.AreEqual(3, mCommits[0].Removed);
  Assert.AreEqual(2, Integer(Length(mCommits[0].Files)));
  Assert.AreEqual('Src/A.pas', mCommits[0].Files[0].Path);
  Assert.AreEqual(0, mCommits[0].Files[0].Added);
  Assert.AreEqual(3, mCommits[0].Files[0].Removed);
  Assert.AreEqual('Src/B.pas', mCommits[0].Files[1].Path);
  Assert.AreEqual(1, mCommits[0].Files[1].Added);
  Assert.IsFalse(mCommits[0].Moved);
end;

procedure TTextHistoryTests.RemovedLineLookingLikeHeaderCounts;
var
  mCommits: TArray<TTextHistoryCommit>;
begin
  // Entfernte Zeile "-- Foo" erscheint als "--- Foo", eingefügte "++ Foo" als "+++ Foo".
  mCommits := TTextHistory.Evaluate([LineCommit('c1', 'x', FileHeader('a.sql') + '@@ -1 +1 @@'#10'--- Foo'#10 +
    '+++ Foo Foo'#10'\ No newline at end of file')], Query('Foo', TTextHistoryMode.Text, ''));
  Assert.AreEqual(2, mCommits[0].Added);
  Assert.AreEqual(1, mCommits[0].Removed);
  Assert.AreEqual(1, Integer(Length(mCommits[0].Files)));
  Assert.AreEqual('a.sql', mCommits[0].Files[0].Path);
end;

procedure TTextHistoryTests.DeletedFileKeepsItsPath;
var
  mCommits: TArray<TTextHistoryCommit>;
begin
  mCommits := TTextHistory.Evaluate([LineCommit('c1', 'x', 'diff --git a/Alt.pas b/Alt.pas'#10 +
    'deleted file mode 100644'#10'--- a/Alt.pas'#10'+++ /dev/null'#10'@@ -1,1 +0,0 @@'#10'-Foo')],
    Query('Foo', TTextHistoryMode.Text, ''));
  Assert.AreEqual('Alt.pas', mCommits[0].Files[0].Path);
  Assert.AreEqual(1, mCommits[0].Files[0].Removed);
end;

procedure TTextHistoryTests.MovedBetweenFiles;
var
  mCommits: TArray<TTextHistoryCommit>;
begin
  mCommits := TTextHistory.Evaluate([LineCommit('c1', 'x', FileHeader('A.pas') + '@@ -1 +0,0 @@'#10'-Foo'#10 +
    FileHeader('B.pas') + '@@ -0,0 +1 @@'#10'+Foo'), LineCommit('c2', 'y', FileHeader('A.pas') + '@@ -1 +1 @@'#10 +
    '-Foo(1)'#10'+Foo(2)')], Query('Foo', TTextHistoryMode.Text, ''));
  Assert.IsTrue(mCommits[0].Moved, 'zwischen Dateien');
  Assert.IsFalse(mCommits[1].Moved, 'Zeile in derselben Datei geändert');
end;

procedure TTextHistoryTests.LastRemovedIsNewestWithMoreRemoved;
var
  mCommits: TArray<TTextHistoryCommit>;
begin
  mCommits := TTextHistory.Evaluate([LineCommit('c1', 'neu', FileHeader('A.pas') + '@@ -0,0 +1 @@'#10'+Foo'),
    LineCommit('c2', 'weg', FileHeader('A.pas') + '@@ -1,2 +0,0 @@'#10'-Foo'#10'-Foo'),
    LineCommit('c3', 'weg', FileHeader('A.pas') + '@@ -1 +0,0 @@'#10'-Foo')], Query('Foo', TTextHistoryMode.Text, ''));
  Assert.AreEqual(1, TTextHistory.LastRemoved(mCommits));
  Assert.AreEqual(-1, TTextHistory.LastRemoved([mCommits[0]]));
end;

procedure TTextHistoryTests.RepositoryPathFromBaseOrAbsolute;
var
  mRoot, mBase, mPath: string;
begin
  mRoot := PathDelim + 'repo';
  mBase := mRoot + PathDelim + 'sub';
  Assert.IsTrue(TTextHistory.RepositoryPath(mRoot, mBase, '', mPath));
  Assert.AreEqual('', mPath, 'ganzes Repository');
  Assert.IsTrue(TTextHistory.RepositoryPath(mRoot, mBase, 'Src' + PathDelim + 'A.pas', mPath));
  Assert.AreEqual('sub/Src/A.pas', mPath);
  Assert.IsTrue(TTextHistory.RepositoryPath(mRoot, mBase, mRoot + PathDelim + 'B.pas', mPath));
  Assert.AreEqual('B.pas', mPath);
  Assert.IsFalse(TTextHistory.RepositoryPath(mRoot, mBase, PathDelim + 'fremd' + PathDelim + 'C.pas', mPath));
  Assert.IsFalse(TTextHistory.RepositoryPath(mRoot, mBase, '..' + PathDelim + '..' + PathDelim + 'C.pas', mPath));
end;

initialization
  TDUnitX.RegisterTestFixture(TTextHistoryTests);

end.
