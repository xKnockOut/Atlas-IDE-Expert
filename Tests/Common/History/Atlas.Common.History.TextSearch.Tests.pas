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
    /// <summary>Zu einer Datei folgt die Liste der Commits ihren Umbenennungen und nennt je Commit ihren Namen.
    /// </summary>
    [Test]
    procedure RevisionsOfFileFollowRenames;
    /// <summary>Nach einer Umbenennung sucht git unter beiden Namen, sonst sähe die Datei neu aus.</summary>
    [Test]
    procedure RenamedFileIsSearchedUnderAllNames;
    /// <summary>Einstellungen des Benutzers in git ändern die Ausgabe nicht.</summary>
    [Test]
    procedure UserSettingsAreOverridden;
    /// <summary>Beginnt oder endet das Wort mit einem Satzzeichen, gilt dort die umgekehrte Wortgrenze.</summary>
    [Test]
    procedure WordAtPunctuationUsesNonBoundary;
    /// <summary>Regulärer Ausdruck der Suchleiste in der Schreibweise von git.</summary>
    [Test]
    procedure RegexIsTranslatedForGit;
    [Test]
    procedure RegexUnknownToGitIsRejected;
    /// <summary>Umlaute im Suchtext: ein zweiter Aufruf, dessen Muster jede Kodierung trifft.</summary>
    [Test]
    procedure UmlautsSearchBytes;
    /// <summary>Zum losen Muster passt auch „Grüße“: Es zählen nur Dateien, in denen sich die Zahl der Vorkommen
    /// ändert.</summary>
    [Test]
    procedure BytesKeepOnlyRealHits;
    /// <summary>Beide Aufrufe zusammen: jeder Commit einmal in der Reihenfolge der Liste, jede Datei einmal.</summary>
    [Test]
    procedure MissingCommitsAndFilesAreAdded;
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
    /// <summary>Ganzes Wort wie in der Suchleiste: Es zählen nur die Nachbarzeichen, auch neben Satzzeichen und
    /// Umlauten.</summary>
    [Test]
    [TestCase('Satzzeichen am Ende', 'TThread.Queue(nil#;  TThread.Queue(nil# P);1', ';')]
    [TestCase('Satzzeichen vorn', '$F0F0F0;Color := $F0F0F0#;1', ';')]
    [TestCase('Wort geht weiter', 'Queue(;Queue(nil);0', ';')]
    [TestCase('Umlaut am Rand', 'Änderung;  // Änderung am Saldo;1', ';')]
    [TestCase('Umlaut im Wort', 'änderung;Voränderung;0', ';')]
    [TestCase('mehrere', 'Foo;Foo FooBar xFoo (Foo);2', ';')]
    procedure CountsWholeWordByNeighbours(const AText, ALine, AExpected: string);
    [Test]
    procedure CountsAddedAndRemovedPerFile;
    /// <summary>Das erste Wort einer Unit mit BOM ist ein ganzes Wort.</summary>
    [Test]
    procedure CountsWordBehindByteOrderMark;
    /// <summary>Binärdatei: Der Unterschied nennt nur ihren Namen.</summary>
    [Test]
    [TestCase('neu', '/dev/null and b/Lib/A.dcu')]
    [TestCase('geändert', 'a/Lib/A.dcu and b/Lib/A.dcu')]
    [TestCase('umbenannt', 'a/Lib/Alt.dcu and b/Lib/A.dcu')]
    [TestCase('gelöscht', 'a/Lib/A.dcu and /dev/null')]
    procedure BinaryFileIsNamed(const ANames: string);
    /// <summary>Ein Muster mit zu starkem Zurückverfolgen kostet nur seine Zahl, nicht die Suche.</summary>
    [Test]
    procedure ExpensivePatternKeepsTheCommit;
    /// <summary>git wählt mit dem übersetzten Muster großzügiger aus; ohne gezähltes Vorkommen fehlt der Commit.
    /// </summary>
    [Test]
    procedure RegexWithoutOccurrenceIsLeftOut;
    /// <summary>Vergleicht git Bytes, endet für es ein Wort vor einem Umlaut: „pr“ in „prüft“ ist kein
    /// Treffer.</summary>
    [Test]
    procedure WordBesideUmlautIsLeftOut;
    [Test]
    procedure NamesOnlyAreUncounted;
    /// <summary>Den alten Namen trägt später eine andere Unit: Ihre Vorkommen gehören nicht zur Suche.</summary>
    [Test]
    procedure OnlyTheSearchedFileCounts;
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
    /// <summary>Schreibweise des Pfads aus der Liste der Dateien im Repository.</summary>
    [Test]
    [TestCase('andere Schreibweise', 'src/neu.pas;Src/Neu.pas;Src/Neu.pas', ';')]
    [TestCase('zwei Schreibweisen', 'src/neu.pas;Src/Neu.pas|SRC/neu.pas;src/neu.pas', ';')]
    [TestCase('gibt es genau so', 'src/neu.pas;Src/Neu.pas|src/neu.pas;src/neu.pas', ';')]
    [TestCase('nicht im Repository', 'src/neu.pas;;src/neu.pas', ';')]
    [TestCase('Ordner', 'src;Src/A.pas|Src/B.pas;Src', ';')]
    [TestCase('anderer Ordner', 'src;SrcAlt/A.pas;src', ';')]
    procedure PathTakesSpellingOfRepository(const APath, AListing, AExpected: string);
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.Common.History.Contract,
  Atlas.Common.History.Internals.GitRegex,
  Atlas.Common.History.TextSearch,
  Atlas.Tests.Files;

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

/// <summary>Commit AId der Liste mit den Namen der Datei danach und davor.</summary>
function Revision(const AId, APath, AOldPath: string): TTextHistoryRevision;
begin
  Result.Id := AId;
  Result.Path := APath;
  Result.OldPath := AOldPath;
end;

/// <summary>Argumente von git log für AQuery und die Commits c1 und c2.</summary>
function LogArguments(const AQuery: TTextHistoryQuery): TArray<string>;
begin
  Result := TTextHistory.LogArguments(AQuery, [Revision('c1', AQuery.Path, ''), Revision('c2', AQuery.Path, '')],
    False);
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
  Assert.AreEqual('-c|log.showroot=true|log|--follow|-M|--name-status|--format=%x1e%H|--first-parent|-m|5d03e7bbb|' +
    '--|-a.pas', Joined(TTextHistory.RevisionArguments(mQuery)));
end;

procedure TTextHistoryTests.RevisionsOfFileFollowRenames;
var
  mRevisions: TArray<TTextHistoryRevision>;
begin
  mRevisions := TTextHistory.ParseRevisions(Query('Foo', TTextHistoryMode.Text, 'Src/Neu.pas'),
    #$1E'c4'#10#10'M'#9'Src/Neu.pas'#10#$1E'c3'#10#10'R087'#9'Src/Alt.pas'#9'Src/Neu.pas'#10 +
    #$1E'c1'#10#10'A'#9'Src/Alt.pas'#10);
  Assert.AreEqual(3, Integer(Length(mRevisions)));
  Assert.AreEqual('c4', mRevisions[0].Id);
  Assert.AreEqual('Src/Neu.pas', mRevisions[0].Path);
  Assert.AreEqual('', mRevisions[0].OldPath);
  Assert.AreEqual('Src/Neu.pas', mRevisions[1].Path);
  Assert.AreEqual('Src/Alt.pas', mRevisions[1].OldPath);
  Assert.AreEqual('c1', mRevisions[2].Id);
  Assert.AreEqual('Src/Alt.pas', mRevisions[2].Path);
  mRevisions := TTextHistory.ParseRevisions(Query('Foo', TTextHistoryMode.Text, ''), 'c2'#10'c1'#10);
  Assert.AreEqual(2, Integer(Length(mRevisions)));
  Assert.AreEqual('c1', mRevisions[1].Id);
  Assert.AreEqual('', mRevisions[1].Path);
end;

procedure TTextHistoryTests.RenamedFileIsSearchedUnderAllNames;
var
  mArguments: string;
begin
  mArguments := Joined(TTextHistory.LogArguments(Query('Foo', TTextHistoryMode.Text, 'Neu.pas'),
    [Revision('c3', 'Neu.pas', 'Alt.pas'), Revision('c1', 'Alt.pas', '')], False));
  Assert.IsTrue(mArguments.EndsWith('|c3|c1|--|Neu.pas|Alt.pas'), mArguments);
  Assert.Contains(mArguments, '|-M|');
end;

procedure TTextHistoryTests.UserSettingsAreOverridden;
var
  mArguments: string;
begin
  mArguments := Joined(LogArguments(Query('Foo', TTextHistoryMode.Text, 'A.pas')));
  Assert.Contains(mArguments, '-c|log.follow=false|');
  Assert.Contains(mArguments, '-c|log.showroot=true|');
  Assert.Contains(mArguments, '|-M|', 'geht diff.renames vor');
  Assert.Contains(mArguments, '|--src-prefix=a/|--dst-prefix=b/|', 'geht diff.noprefix vor');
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
  Assert.IsFalse(Joined(LogArguments(mQuery)).Contains('|-S'), 'nur eine Auswahl');
end;

procedure TTextHistoryTests.WordAtPunctuationUsesNonBoundary;
begin
  Assert.AreEqual('--pickaxe-regex|-S\B\$F0\b', Joined(TTextHistory.WordArguments('$F0')));
  Assert.AreEqual('-G\bTThread\.Queue\(nil,\B', Joined(TTextHistory.ChangedLineArguments('TThread.Queue(nil,')));
end;

procedure TTextHistoryTests.RegexIsTranslatedForGit;
begin
  Assert.Contains(Joined(LogArguments(Query('\d+;', TTextHistoryMode.Regex, ''))), '|-G[0-9]+;|');
  Assert.Contains(Joined(LogArguments(Query('(?:Queue)', TTextHistoryMode.Regex, ''))), '|-G(Queue)|');
end;

procedure TTextHistoryTests.RegexUnknownToGitIsRejected;
var
  mQuery: TTextHistoryQuery;
begin
  mQuery := Query('Queue(?=x)', TTextHistoryMode.Regex, '');
  Assert.Contains(TTextHistory.Rejection(mQuery), '(?=');
  Assert.AreEqual(0, Integer(Length(LogArguments(mQuery))));
  mQuery.Text := 'Queue**';
  Assert.AreNotEqual('', TTextHistory.Rejection(mQuery), 'ungültig');
  mQuery.Text := '\d+$';
  Assert.AreEqual('', TTextHistory.Rejection(mQuery));
  mQuery.Text := '(?=';
  mQuery.Mode := TTextHistoryMode.Text;
  Assert.AreEqual('', TTextHistory.Rejection(mQuery), 'nur reguläre Ausdrücke');
end;

/// <summary>Argumente des zweiten Aufrufs für AQuery und die Commits c1 und c2; für cAnyBytes steht „~“.</summary>
function BytesArguments(const AQuery: TTextHistoryQuery): string;
begin
  Result := Joined(TTextHistory.BytesArguments(AQuery, [Revision('c1', AQuery.Path, ''),
    Revision('c2', AQuery.Path, '')])).Replace(TGitRegex.cAnyBytes, '~');
end;

procedure TTextHistoryTests.UmlautsSearchBytes;
var
  mQuery: TTextHistoryQuery;
begin
  mQuery := Query('Größe(', TTextHistoryMode.Text, 'A.pas');
  Assert.IsTrue(TTextHistory.DependsOnEncoding(mQuery));
  Assert.Contains(BytesArguments(mQuery), '|-p|--unified=0|');
  Assert.IsTrue(BytesArguments(mQuery).EndsWith('|-GGr~~e\(|c1|c2|--|A.pas'), BytesArguments(mQuery));
  mQuery.Mode := TTextHistoryMode.Word;
  mQuery.IgnoreCase := True;
  Assert.Contains(BytesArguments(mQuery), '|-GGr~~e\(|--regexp-ignore-case|', 'ohne Wortgrenzen');
  mQuery := Query('Gr[öü]ße;$', TTextHistoryMode.Regex, '');
  Assert.Contains(BytesArguments(mQuery), '|-GGr(~)(~)e;'#13'?$|');
  mQuery.Text := 'ä(?=x)';
  Assert.AreEqual('', BytesArguments(mQuery), 'lehnt schon Rejection ab');
  mQuery.Text := 'Queue';
  Assert.AreEqual('', BytesArguments(mQuery), 'nur ASCII');
  Assert.IsFalse(TTextHistory.DependsOnEncoding(mQuery));
  Assert.IsFalse(TTextHistory.NeedsBytes(mQuery));
  mQuery.Text := 'Gr.n';
  Assert.Contains(BytesArguments(mQuery), '|-GGr(.|~)n|', 'der Punkt trifft auch „Grün“');
  Assert.IsFalse(TTextHistory.DependsOnEncoding(mQuery));
  Assert.IsTrue(TTextHistory.NeedsBytes(mQuery));
  mQuery.Text := 'Gr.*n';
  Assert.Contains(BytesArguments(mQuery), '|-GGr.*n|', 'andere Bytes, gleiches Muster');
  mQuery.Mode := TTextHistoryMode.Text;
  Assert.AreEqual('', BytesArguments(mQuery), 'als Text ist der Punkt ein Punkt');
end;

procedure TTextHistoryTests.BytesKeepOnlyRealHits;
var
  mCommits: TArray<TSymbolLineCommit>;
  mFound: TArray<TTextHistoryCommit>;
begin
  mCommits := [LineCommit('c3', 'x', FileHeader('A.pas') + '@@ -1 +1 @@'#10'-Größe := 1;'#10'+Grüße := 1;'#10 +
    FileHeader('B.pas') + '@@ -1 +1 @@'#10'-Größe := 1;'#10'+Größe := 2;'),
    LineCommit('c2', 'y', FileHeader('A.pas') + '@@ -1 +1 @@'#10'-Grüße := 1;'#10'+Grüße := 2;'),
    LineCommit('c1', 'z', FileHeader('B.pas') + '@@ -1 +1 @@'#10'-Größe := 0;'#10'+Größe := 1;')];
  mFound := TTextHistory.EvaluateBytes(mCommits, Query('Größe', TTextHistoryMode.Text, ''));
  Assert.AreEqual(1, Integer(Length(mFound)), 'wie -S: gleiche Zahl ist kein Treffer');
  Assert.AreEqual(1, Integer(Length(mFound[0].Files)));
  Assert.AreEqual('A.pas', mFound[0].Files[0].Path);
  Assert.AreEqual(1, mFound[0].Removed, 'die Summe nur aus A.pas');
  Assert.AreEqual(0, mFound[0].Added);
  mFound := TTextHistory.EvaluateBytes(mCommits, Query('Größe', TTextHistoryMode.Regex, ''));
  Assert.AreEqual(2, Integer(Length(mFound)), 'wie -G: jede geänderte Zeile mit Treffer');
  Assert.AreEqual(2, Integer(Length(mFound[0].Files)));
  Assert.AreEqual('c1', mFound[1].Revision);
end;

/// <summary>Commit ARevision mit einem neuen Vorkommen von „Foo“ in jeder Datei aus APaths.</summary>
function Hit(const ARevision: string; const APaths: array of string): TTextHistoryCommit;
var
  mPath, mPatch: string;
begin
  mPatch := '';
  for mPath in APaths do
  begin
    mPatch := mPatch + FileHeader(mPath) + '@@ -0,0 +1 @@'#10'+Foo'#10;
  end;
  Result := TTextHistory.Evaluate([LineCommit(ARevision, 'x', mPatch)], Query('Foo', TTextHistoryMode.Text, ''))[0];
end;

/// <summary>Kennungen aus ACommits mit der Zahl ihrer Dateien und neuen Vorkommen.</summary>
function Overview(const ACommits: TArray<TTextHistoryCommit>): string;
var
  mCommit: TTextHistoryCommit;
begin
  Result := '';
  for mCommit in ACommits do
  begin
    Result := Result + Format('%s:%d:%d ', [mCommit.Revision, Length(mCommit.Files), mCommit.Added]);
  end;
end;

procedure TTextHistoryTests.MissingCommitsAndFilesAreAdded;
var
  mOwn: TArray<TTextHistoryCommit>;
  mRevisions: TArray<TTextHistoryRevision>;
begin
  mRevisions := [Revision('c4', '', ''), Revision('c3', '', ''), Revision('c2', '', ''), Revision('c1', '', '')];
  mOwn := [Hit('c3', ['A.pas']), Hit('c1', ['A.pas'])];
  Assert.AreEqual('c4:1:1 c3:2:2 c2:1:1 c1:1:1 ', Overview(TTextHistory.AddMissing(mOwn,
    [Hit('c4', ['A.pas']), Hit('c3', ['A.pas', 'B.pas']), Hit('c2', ['B.pas'])], mRevisions)));
  Assert.AreEqual('c3:1:1 c1:1:1 ', Overview(mOwn), 'die Liste des Aufrufers bleibt');
  Assert.AreEqual('c3:1:1 c1:1:1 ', Overview(TTextHistory.AddMissing(mOwn, nil, mRevisions)));
  Assert.AreEqual('c2:1:1 c3:1:1 c1:1:1 ', Overview(TTextHistory.AddMissing(mOwn, [Hit('c2', ['B.pas'])],
    [Revision('c2', '', '')])), 'was der erste Aufruf fand, bleibt immer');
end;

procedure TTextHistoryTests.WordArgumentsEscapeTheName;
begin
  Assert.AreEqual('--pickaxe-regex|-S\bTBox\.Wert\b', Joined(TTextHistory.WordArguments('TBox.Wert')));
  // Vergleicht git Bytes, ist neben einem Umlaut nie eine Wortgrenze.
  Assert.AreEqual('--pickaxe-regex|-SÄnderung\b', Joined(TTextHistory.WordArguments('Änderung')));
  Assert.AreEqual('--pickaxe-regex|-S\bMaß', Joined(TTextHistory.WordArguments('Maß')));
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

procedure TTextHistoryTests.CountsWholeWordByNeighbours(const AText, ALine, AExpected: string);
begin
  // „#“ steht für „,“ bzw. „;“, die in Testfällen trennen.
  Assert.AreEqual(StrToInt(AExpected), TTextHistory.Count(ALine.Replace('#', ','),
    Query(AText.Replace('#', ','), TTextHistoryMode.Word, '')));
end;

procedure TTextHistoryTests.CountsWordBehindByteOrderMark;
var
  mCommits: TArray<TTextHistoryCommit>;
begin
  mCommits := TTextHistory.Evaluate([LineCommit('c1', 'x', FileHeader('A.pas') + '@@ -1 +1 @@'#10'-'#$FEFF'unit A;'#10 +
    '+'#$FEFF'unit B;')], Query('unit', TTextHistoryMode.Word, ''));
  Assert.AreEqual(1, mCommits[0].Added);
  Assert.AreEqual(1, mCommits[0].Removed);
end;

procedure TTextHistoryTests.BinaryFileIsNamed(const ANames: string);
var
  mCommits: TArray<TTextHistoryCommit>;
begin
  mCommits := TTextHistory.Evaluate([LineCommit('c1', 'x', 'diff --git a/Lib/A.dcu b/Lib/A.dcu'#10 +
    'new file mode 100644'#10'index 0000000..1234567'#10'Binary files ' + ANames + ' differ'#10 +
    FileHeader('Src/B.pas') + '@@ -3,0 +4,1 @@'#10'+  Foo;')], Query('Foo', TTextHistoryMode.Text, ''));
  Assert.AreEqual(2, Integer(Length(mCommits[0].Files)));
  Assert.AreEqual('Lib/A.dcu', mCommits[0].Files[0].Path);
  Assert.AreEqual(0, mCommits[0].Files[0].Added);
  Assert.AreEqual(1, mCommits[0].Added, 'aus der Unit daneben');
  Assert.IsTrue(mCommits[0].Uncounted);
end;

procedure TTextHistoryTests.ExpensivePatternKeepsTheCommit;
var
  mCommits: TArray<TTextHistoryCommit>;
begin
  mCommits := TTextHistory.Evaluate([LineCommit('c1', 'x', FileHeader('A.pas') + '@@ -0,0 +1,2 @@'#10'+aaa'#10'+' +
    StringOfChar('a', 40) + '!')], Query('(a+)+$', TTextHistoryMode.Regex, ''));
  Assert.AreEqual(1, Integer(Length(mCommits)));
  Assert.AreEqual('A.pas', mCommits[0].Files[0].Path);
  Assert.AreEqual(1, mCommits[0].Added);
end;

procedure TTextHistoryTests.RegexWithoutOccurrenceIsLeftOut;
var
  mCommits: TArray<TTextHistoryCommit>;
begin
  mCommits := TTextHistory.Evaluate([LineCommit('c1', 'x', FileHeader('A.pas') + '@@ -0,0 +1 @@'#10'+Foo;'),
    LineCommit('c2', 'y', FileHeader('A.pas') + '@@ -0,0 +1 @@'#10'+Foo')], Query('[^;]$', TTextHistoryMode.Regex, ''));
  Assert.AreEqual(1, Integer(Length(mCommits)));
  Assert.AreEqual('c2', mCommits[0].Revision);
end;

procedure TTextHistoryTests.WordBesideUmlautIsLeftOut;
var
  mCommits: TArray<TTextHistoryCommit>;
begin
  mCommits := TTextHistory.Evaluate([LineCommit('c1', 'x', FileHeader('A.pas') + '@@ -0,0 +1 @@'#10'+// prüft'),
    LineCommit('c2', 'y', FileHeader('A.pas') + '@@ -0,0 +1 @@'#10'+// pr')], Query('pr', TTextHistoryMode.Word, ''));
  Assert.AreEqual(1, Integer(Length(mCommits)));
  Assert.AreEqual('c2', mCommits[0].Revision);
end;

procedure TTextHistoryTests.NamesOnlyAreUncounted;
var
  mArguments: string;
  mCommits: TArray<TTextHistoryCommit>;
begin
  mArguments := Joined(TTextHistory.LogArguments(Query('Foo', TTextHistoryMode.Text, ''), [Revision('c1', '', '')],
    True));
  Assert.Contains(mArguments, '|--name-status|');
  Assert.DoesNotContain(mArguments, '|-p|');
  mCommits := TTextHistory.EvaluateNames([LineCommit('c1', 'Daten', 'A'#9'big.sql'#10'R090'#9'Alt.pas'#9'Neu.pas')]);
  Assert.AreEqual(1, Integer(Length(mCommits)));
  Assert.AreEqual('Daten', mCommits[0].Summary);
  Assert.IsTrue(mCommits[0].Uncounted);
  Assert.AreEqual(2, Integer(Length(mCommits[0].Files)));
  Assert.AreEqual('big.sql', mCommits[0].Files[0].Path);
  Assert.AreEqual('Neu.pas', mCommits[0].Files[1].Path);
end;

procedure TTextHistoryTests.OnlyTheSearchedFileCounts;
var
  mCommits: TArray<TTextHistoryCommit>;
begin
  mCommits := TTextHistory.Evaluate([LineCommit('c3', 'beide', FileHeader('Neu.pas') + '@@ -0,0 +1 @@'#10'+Foo'#10 +
    FileHeader('Alt.pas') + '@@ -0,0 +1 @@'#10'+Foo Foo'), LineCommit('c2', 'fremd', FileHeader('Alt.pas') +
    '@@ -0,0 +1 @@'#10'+Foo'), LineCommit('c1', 'davor', FileHeader('Alt.pas') + '@@ -0,0 +1 @@'#10'+Foo')],
    Query('Foo', TTextHistoryMode.Text, 'Neu.pas'));
  mCommits := TTextHistory.OfFile(mCommits, [Revision('c3', 'Neu.pas', ''), Revision('c2', 'Neu.pas', ''),
    Revision('c1', 'Alt.pas', '')]);
  Assert.AreEqual(2, Integer(Length(mCommits)));
  Assert.AreEqual('c3', mCommits[0].Revision);
  Assert.AreEqual(1, mCommits[0].Added);
  Assert.AreEqual(1, Integer(Length(mCommits[0].Files)));
  Assert.AreEqual('c1', mCommits[1].Revision);
  mCommits := TTextHistory.OfFile(mCommits, [Revision('c3', '', '')]);
  Assert.AreEqual(2, Integer(Length(mCommits)), 'ganzes Repository');
end;

procedure TTextHistoryTests.PathTakesSpellingOfRepository(const APath, AListing, AExpected: string);
begin
  Assert.AreEqual(AExpected, TTextHistory.PathInRepository(APath, AListing.Replace('|', #10)));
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
  mRoot := TTestData.Native('C:\repo');
  mBase := mRoot + PathDelim + 'sub';
  Assert.IsTrue(TTextHistory.RepositoryPath(mRoot, mBase, '', mPath));
  Assert.AreEqual('', mPath, 'ganzes Repository');
  Assert.IsTrue(TTextHistory.RepositoryPath(mRoot, mBase, 'Src' + PathDelim + 'A.pas', mPath));
  Assert.AreEqual('sub/Src/A.pas', mPath);
  Assert.IsTrue(TTextHistory.RepositoryPath(mRoot, mBase, mRoot + PathDelim + 'B.pas', mPath));
  Assert.AreEqual('B.pas', mPath);
  Assert.IsFalse(TTextHistory.RepositoryPath(mRoot, mBase, TTestData.Native('C:\fremd\C.pas'), mPath));
  Assert.IsFalse(TTextHistory.RepositoryPath(mRoot, mBase, '..' + PathDelim + '..' + PathDelim + 'C.pas', mPath));
end;

initialization
  TDUnitX.RegisterTestFixture(TTextHistoryTests);

end.
