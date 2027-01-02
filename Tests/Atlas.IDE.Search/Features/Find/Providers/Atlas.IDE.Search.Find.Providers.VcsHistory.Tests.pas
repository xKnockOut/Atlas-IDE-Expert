unit Atlas.IDE.Search.Find.Providers.VcsHistory.Tests;

// Tests der Suche im Verlauf der Versionsverwaltung in der Suchleiste (#2289) ohne Server: Argumente aus Suchtext,
// Optionen und Bereich, Fortsetzen in Zeitscheiben, Ende der Suche, Zeilen der Liste, Unterschied an der Stelle.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Search.Find.Contract,
  Atlas.IDE.Search.Find.Contract.VcsHistory;

type
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TAtlasVcsHistoryTests = class
  private
    FHistory: IAtlasFindVcsHistory;
    FQuery: TAtlasSearchQuery;
    /// <summary>Wert AName aus den Argumenten der ersten Zeitscheibe für FQuery als JSON; '' ohne.</summary>
    function Argument(const AName: string): string;
    /// <summary>Stand nach den Antworten AAnswers.</summary>
    function After(const AAnswers: TArray<string>): TAtlasVcsHistoryState;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ArgumentsCarryTextScopeAndSlice;
    /// <summary>Nur die beiden Verlaufsbereiche suchen in der Versionsverwaltung.</summary>
    [Test]
    procedure OnlyHistoryScopesSearchCommits;
    [Test]
    procedure RepositoryScopeSearchesEverything;
    [Test]
    [TestCase('Text', 'False,False,False,False,text,true')]
    [TestCase('Groß/klein', 'True,False,False,False,text,')]
    [TestCase('Ganzes Wort', 'True,True,False,False,word,')]
    [TestCase('Bezeichner', 'True,False,True,False,word,true')]
    [TestCase('Regex', 'True,False,False,True,regex,')]
    procedure OptionsChooseTheMode(ACase, AWhole, AIdentifier, ARegex: Boolean; const AMode, AIgnoreCase: string);
    [Test]
    [TestCase('Mit Wortgrenzen', '(a|b)c;\b((a|b)c)\b', ';')]
    [TestCase('Rückverweis bleibt', '(a)\1;(a)\1', ';')]
    procedure WholeWordKeepsRegex(const APattern, AExpected: string);
    [Test]
    procedure ValueSearchesItsText;
    [Test]
    procedure SliceContinuesWhereTheLastStopped;
    [Test]
    procedure AnswersGrowTheList;
    [Test]
    procedure CompleteAnswerFinishes;
    [Test]
    procedure WithoutGitTellsWhy;
    [Test]
    [TestCase('Keine Antwort', '')]
    [TestCase('git gescheitert', '{"vcs":true,"failed":true}', '|')]
    procedure FailureKeepsTheCommits(const AJson: string);
    [Test]
    procedure SliceWithoutProgressFails;
    /// <summary>git kam nicht durch das Stück: Mit dem kleineren, das der Server nennt, geht es weiter.</summary>
    [Test]
    procedure SliceWithoutProgressAsksForLess;
    /// <summary>Schon die Liste der Commits überschritt das Zeitlimit: Der Stand bleibt, die Suche endet.</summary>
    [Test]
    procedure EmptyListEndsTheSearch;
    /// <summary>Grund des Fehlers und Hinweis des Servers stehen im Stand.</summary>
    [Test]
    procedure ReadsMessageAndHint;
    /// <summary>Mit einem Treffer entfällt der Hinweis einer leeren Zeitscheibe; der einer unvollständigen Suche
    /// bleibt.</summary>
    [Test]
    procedure HintOfEmptySliceEndsWithHits;
    /// <summary>Nur eine fertige Suche und eine ohne Versionsverwaltung sind vorbei (#4306).</summary>
    [Test]
    procedure OverIsFinishedOrWithoutVcs;
    [Test]
    procedure LastRemovedIsTheNewestRemoval;
    [Test]
    procedure MainFileChangedTheMost;
    [Test]
    procedure CommitLineShowsCountsHashAndMessage;
    [Test]
    procedure CommitLineNamesSingleFileAndMove;
    [Test]
    procedure ChangeArgumentsPointAtTheFile;
    [Test]
    procedure ReadsChange;
    [Test]
    procedure ChangeWithoutAnswerIsNotFound;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Text.Json,
  Atlas.IDE.Search.Find.Providers.VcsHistory;

const
  cUri = 'file:///C:/p/uMain.pas';
  cStart = 'f00df00df00df00df00df00df00df00df00df00d';
  /// <summary>Zwei von sechs Commits geprüft; der Text kam in einem Commit einmal dazu.</summary>
  cFirst = '{"vcs":true,"root":"C:/p","complete":false,"stop":"timeLimit","start":"' + cStart + '",' +
    '"checked":2,"total":6,"commits":[{"revision":"a91c2f0a91c2f0a91c2f0a91c2f0a91c2f0a91c2",' +
    '"date":"2026-10-03T08:15:00Z","author":"M. Muster","summary":"Warteschleife zurück","added":1,"removed":0,' +
    '"moved":false,"files":[{"path":"Src/uMain.pas","added":1,"removed":0}]}]}';
  /// <summary>Alle geprüft; der Text verschwand in zwei Dateien.</summary>
  cLast = '{"vcs":true,"root":"C:/p","complete":true,"start":"' + cStart + '","checked":6,"total":6,"shallow":true,' +
    '"commits":[{"revision":"0815aaaa0815aaaa0815aaaa0815aaaa0815aaaa","date":"2025-01-02T03:04:05Z",' +
    '"author":"B. Beispiel","summary":"Weg damit","added":0,"removed":3,"moved":false,' +
    '"files":[{"path":"Src/uMain.pas","added":0,"removed":1},{"path":"Src/uAlt.pas","added":0,"removed":2}]}]}';

{ TAtlasVcsHistoryTests }

procedure TAtlasVcsHistoryTests.Setup;
begin
  FHistory := TAtlasFindVcsHistory.Create;
  FQuery := Default(TAtlasSearchQuery);
  FQuery.Text := 'ProcessMessages';
  FQuery.Scope := TAtlasSearchScope.HistoryUnit;
end;

procedure TAtlasVcsHistoryTests.TearDown;
begin
  FHistory := nil;
  FQuery := Default(TAtlasSearchQuery);
end;

function TAtlasVcsHistoryTests.Argument(const AName: string): string;
var
  mArguments: TJSONArray;
begin
  mArguments := TJsonRead.ParseArray(FHistory.Arguments(FQuery, cUri, Default(TAtlasVcsHistoryState), 1500));
  try
    Result := TJsonRead.Json(TJsonRead.AsObject(mArguments.Items[0]), AName).Replace('"', '');
  finally
    mArguments.Free;
  end;
end;

function TAtlasVcsHistoryTests.After(const AAnswers: TArray<string>): TAtlasVcsHistoryState;
var
  mAnswer: string;
begin
  Result := Default(TAtlasVcsHistoryState);
  for mAnswer in AAnswers do
  begin
    Result := FHistory.Take(Result, mAnswer);
  end;
end;

procedure TAtlasVcsHistoryTests.ArgumentsCarryTextScopeAndSlice;
begin
  Assert.AreEqual('ProcessMessages', Argument('text'));
  Assert.AreEqual(cUri, Argument('uri').Replace('\/', '/'));
  Assert.AreEqual('unit', Argument('scope'));
  Assert.AreEqual('1500', Argument('timeLimitMs'));
  Assert.AreEqual('200', Argument('limit'));
  Assert.AreEqual('', Argument('start'), 'die erste Zeitscheibe beginnt beim heutigen Stand');
  Assert.AreEqual('', Argument('skip'));
end;

procedure TAtlasVcsHistoryTests.OnlyHistoryScopesSearchCommits;
begin
  Assert.IsTrue(FHistory.IsHistory(TAtlasSearchScope.HistoryUnit));
  Assert.IsTrue(FHistory.IsHistory(TAtlasSearchScope.HistoryProject));
  Assert.IsFalse(FHistory.IsHistory(TAtlasSearchScope.UnitFile));
end;

procedure TAtlasVcsHistoryTests.RepositoryScopeSearchesEverything;
begin
  FQuery.Scope := TAtlasSearchScope.HistoryProject;
  Assert.AreEqual('project', Argument('scope'));
end;

procedure TAtlasVcsHistoryTests.OptionsChooseTheMode(ACase, AWhole, AIdentifier, ARegex: Boolean;
  const AMode, AIgnoreCase: string);
begin
  FQuery.Options := TAtlasSearchOptions.Create(ACase, AWhole, AIdentifier, ARegex);
  Assert.AreEqual(AMode, Argument('mode'));
  Assert.AreEqual(AIgnoreCase, Argument('ignoreCase'));
end;

procedure TAtlasVcsHistoryTests.WholeWordKeepsRegex(const APattern, AExpected: string);
begin
  FQuery.Text := APattern;
  FQuery.Options := TAtlasSearchOptions.Create(True, True, False, True);
  Assert.AreEqual('regex', Argument('mode'));
  Assert.AreEqual(AExpected, Argument('text').Replace('\\', '\'));
end;

procedure TAtlasVcsHistoryTests.ValueSearchesItsText;
begin
  FQuery.Text := '$F0F0F0';
  FQuery.Options.Value := True;
  Assert.AreEqual('text', Argument('mode'));
  Assert.AreEqual('$F0F0F0', Argument('text'));
end;

procedure TAtlasVcsHistoryTests.SliceContinuesWhereTheLastStopped;
var
  mArguments: string;
begin
  mArguments := FHistory.Arguments(FQuery, cUri, After([cFirst]), 1500);
  Assert.IsTrue(mArguments.Contains('"start":"' + cStart + '"'), mArguments);
  Assert.IsTrue(mArguments.Contains('"skip":2'), mArguments);
end;

procedure TAtlasVcsHistoryTests.AnswersGrowTheList;
var
  mState: TAtlasVcsHistoryState;
begin
  mState := After([cFirst]);
  Assert.IsTrue(mState.Status = TAtlasVcsHistoryStatus.Open);
  Assert.AreEqual(2, mState.Checked);
  Assert.AreEqual(6, mState.Total);
  mState := FHistory.Take(mState, cLast);
  Assert.AreEqual(2, Integer(Length(mState.Commits)));
  Assert.AreEqual('M. Muster', mState.Commits[0].Author);
  Assert.AreEqual('2026-10-03', mState.Commits[0].Date);
  Assert.AreEqual('Weg damit', mState.Commits[1].Summary);
  Assert.AreEqual('Src/uAlt.pas', mState.Commits[1].Files[1].Path);
  Assert.AreEqual(2, mState.Commits[1].Files[1].Removed);
end;

procedure TAtlasVcsHistoryTests.CompleteAnswerFinishes;
var
  mState: TAtlasVcsHistoryState;
begin
  mState := After([cFirst, cLast]);
  Assert.IsTrue(mState.Status = TAtlasVcsHistoryStatus.Finished);
  Assert.AreEqual(6, mState.Checked);
  Assert.IsTrue(mState.Shallow, 'flacher Klon gemeldet');
end;

procedure TAtlasVcsHistoryTests.WithoutGitTellsWhy;
var
  mState: TAtlasVcsHistoryState;
begin
  mState := After(['{"vcs":false,"message":"Keine Arbeitskopie"}']);
  Assert.IsTrue(mState.Status = TAtlasVcsHistoryStatus.NoVcs);
  Assert.AreEqual('Keine Arbeitskopie', mState.Message);
end;

procedure TAtlasVcsHistoryTests.FailureKeepsTheCommits(const AJson: string);
var
  mState: TAtlasVcsHistoryState;
begin
  mState := After([cFirst, AJson]);
  Assert.IsTrue(mState.Status = TAtlasVcsHistoryStatus.Failed);
  Assert.AreEqual(1, Integer(Length(mState.Commits)), 'was da ist, bleibt');
  Assert.AreEqual(2, mState.Checked, 'von hier aus geht es weiter');
end;

procedure TAtlasVcsHistoryTests.SliceWithoutProgressFails;
var
  mState: TAtlasVcsHistoryState;
begin
  mState := After([cFirst, '{"vcs":true,"complete":false,"stop":"timeLimit","start":"' + cStart +
    '","checked":2,"total":6,"commits":[]}']);
  Assert.IsTrue(mState.Status = TAtlasVcsHistoryStatus.Failed, 'sonst liefe die Suche ewig');
end;

/// <summary>Antwort einer Zeitscheibe, die bei zwei geprüften Commits blieb und APart als nächstes Stück nennt.
/// </summary>
function Stuck(APart: Integer): string;
begin
  Result := Format('{"vcs":true,"complete":false,"stop":"timeLimit","start":"%s","checked":2,"total":6,"part":%d,' +
    '"commits":[]}', [cStart, APart]);
end;

procedure TAtlasVcsHistoryTests.SliceWithoutProgressAsksForLess;
var
  mState: TAtlasVcsHistoryState;
  mArguments: string;
begin
  mState := After([cFirst, Stuck(25)]);
  Assert.IsTrue(mState.Status = TAtlasVcsHistoryStatus.Open);
  mArguments := FHistory.Arguments(FQuery, cUri, mState, 1500);
  Assert.IsTrue(mArguments.Contains('"part":25'), mArguments);
  mState := FHistory.Take(mState, Stuck(1));
  Assert.IsTrue(mState.Status = TAtlasVcsHistoryStatus.Open, 'ein einzelner Commit ist noch einen Versuch wert');
  mState := FHistory.Take(mState, Stuck(1));
  Assert.IsTrue(mState.Status = TAtlasVcsHistoryStatus.Failed, 'kleiner geht es nicht');
  Assert.AreEqual(1, Integer(Length(mState.Commits)), 'was da ist, bleibt');
end;

procedure TAtlasVcsHistoryTests.EmptyListEndsTheSearch;
var
  mState: TAtlasVcsHistoryState;
begin
  mState := After([cFirst, '{"vcs":true,"complete":false,"stop":"timeLimit","checked":0,"total":0,"commits":[]}']);
  Assert.IsTrue(mState.Status = TAtlasVcsHistoryStatus.Failed);
  Assert.AreEqual(2, mState.Checked);
  Assert.AreEqual(cStart, mState.Start);
  mState := After(['{"vcs":true,"complete":true,"checked":0,"total":0,"commits":[]}']);
  Assert.IsTrue(mState.Status = TAtlasVcsHistoryStatus.Finished, 'keine Commits sind kein Fehler');
end;

procedure TAtlasVcsHistoryTests.ReadsMessageAndHint;
var
  mState: TAtlasVcsHistoryState;
begin
  mState := After([cFirst.Replace('"vcs":true', '"vcs":true,"ansiMissed":true,"hint":"nur UTF-8"')]);
  Assert.AreEqual('nur UTF-8', mState.Hint);
  mState := FHistory.Take(mState, '{"vcs":true,"failed":true,"error":"fatal: Absicht"}');
  Assert.AreEqual('fatal: Absicht', mState.Message);
  mState := FHistory.Take(mState, cLast);
  Assert.AreEqual('', mState.Message, 'nach dem Fortsetzen erledigt');
end;

procedure TAtlasVcsHistoryTests.HintOfEmptySliceEndsWithHits;
const
  cHint = '"vcs":true,"ansiMissed":true,"hint":"ANSI"';
  cEmpty = '{"vcs":true,"complete":false,"start":"' + cStart + '","checked":%d,"total":6,"commits":[],"hint":"leer"}';
var
  mState: TAtlasVcsHistoryState;
begin
  mState := After([Format(cEmpty, [1])]);
  Assert.AreEqual('leer', mState.Hint);
  mState := FHistory.Take(mState, cFirst);
  Assert.AreEqual('', mState.Hint, 'mit Treffer');
  mState := FHistory.Take(mState, Format(cEmpty, [4]));
  Assert.AreEqual('', mState.Hint, 'weitere leere Zeitscheibe');
  mState := After([cFirst.Replace('"vcs":true', cHint), cLast]);
  Assert.AreEqual('ANSI', mState.Hint);
  mState := After([Format(cEmpty, [1]).Replace('"vcs":true', '"vcs":true,"ansiMissed":true'), cFirst]);
  Assert.AreEqual('leer', mState.Hint, 'auch die Zeitscheibe ohne Treffer war unvollständig');
end;

procedure TAtlasVcsHistoryTests.OverIsFinishedOrWithoutVcs;
begin
  Assert.IsFalse(FHistory.IsOver(Default(TAtlasVcsHistoryState)), 'nicht begonnen');
  Assert.IsFalse(FHistory.IsOver(After([cFirst])), 'angehalten');
  Assert.IsFalse(FHistory.IsOver(After([''])), 'gescheitert');
  Assert.IsTrue(FHistory.IsOver(After([cFirst, cLast])), 'fertig');
  Assert.IsTrue(FHistory.IsOver(After(['{"vcs":false}'])), 'ohne Versionsverwaltung');
end;

procedure TAtlasVcsHistoryTests.LastRemovedIsTheNewestRemoval;
begin
  Assert.AreEqual(-1, After([cFirst]).LastRemoved);
  Assert.AreEqual(1, After([cFirst, cLast]).LastRemoved);
  Assert.AreEqual(0, After([cLast]).LastRemoved);
end;

procedure TAtlasVcsHistoryTests.MainFileChangedTheMost;
var
  mCommit: TAtlasVcsHistoryCommit;
begin
  mCommit := After([cLast]).Commits[0];
  Assert.AreEqual(1, mCommit.MainFile, 'zwei von drei Vorkommen verschwanden in uAlt');
  mCommit.Files[0].Removed := 2;
  Assert.AreEqual(0, mCommit.MainFile, 'bei Gleichstand die erste');
  mCommit.Files := nil;
  Assert.AreEqual(-1, mCommit.MainFile);
end;

procedure TAtlasVcsHistoryTests.CommitLineShowsCountsHashAndMessage;
var
  mState: TAtlasVcsHistoryState;
begin
  mState := After([cFirst, cLast]);
  Assert.AreEqual('+1 / −0   a91c2f0a   2026-10-03   M. Muster   Warteschleife zurück',
    FHistory.CommitLine(mState.Commits[0], 'verschoben', False));
  Assert.AreEqual('+0 / −3   0815aaaa   2025-01-02   B. Beispiel   Weg damit',
    FHistory.CommitLine(mState.Commits[1], 'verschoben', True), 'zwei Dateien stehen darunter');
  Assert.AreEqual('+0 / −2   Src/uAlt.pas', FHistory.FileLine(mState.Commits[1].Files[1]));
end;

procedure TAtlasVcsHistoryTests.CommitLineNamesSingleFileAndMove;
var
  mCommit: TAtlasVcsHistoryCommit;
begin
  mCommit := After([cFirst]).Commits[0];
  mCommit.Removed := 1;
  mCommit.Moved := True;
  Assert.AreEqual('+1 / −1 (verschoben)   a91c2f0a   2026-10-03   M. Muster   Warteschleife zurück   Src/uMain.pas',
    FHistory.CommitLine(mCommit, 'verschoben', True));
  mCommit := FHistory.Take(Default(TAtlasVcsHistoryState), cFirst.Replace('"moved":false',
    '"moved":false,"uncounted":true')).Commits[0];
  Assert.IsTrue(FHistory.CommitLine(mCommit, 'verschoben', False).StartsWith('+1? / −0?   a91c2f0a'),
    'nicht alle Vorkommen gezählt');
end;

procedure TAtlasVcsHistoryTests.ChangeArgumentsPointAtTheFile;
var
  mArguments: string;
begin
  mArguments := FHistory.ChangeArguments(FQuery, cUri, 'a91c2f0a', 'Src/uAlt.pas').Replace('\/', '/');
  Assert.IsTrue(mArguments.Contains('"revision":"a91c2f0a"'), mArguments);
  Assert.IsTrue(mArguments.Contains('"path":"Src/uAlt.pas"'), mArguments);
  Assert.IsTrue(mArguments.Contains('"text":"ProcessMessages"'), mArguments);
  Assert.IsTrue(mArguments.Contains('"ignoreCase":true'), mArguments);
end;

procedure TAtlasVcsHistoryTests.ReadsChange;
var
  mChange: TAtlasVcsHistoryChange;
begin
  mChange := FHistory.ReadChange('{"vcs":true,"found":true,"path":"Src/uMain.pas","lines":["--- Src/uMain.pas",' +
    '"+++ Src/uMain.pas","@@ -5,1 +5,1 @@","-  ProcessMessages;","+  Sleep(1);"],"line":3}');
  Assert.IsTrue(mChange.Found);
  Assert.AreEqual(5, Integer(Length(mChange.Lines)));
  Assert.AreEqual('-  ProcessMessages;', mChange.Lines[mChange.Line]);
end;

procedure TAtlasVcsHistoryTests.ChangeWithoutAnswerIsNotFound;
begin
  Assert.IsFalse(FHistory.ReadChange('').Found);
  Assert.IsFalse(FHistory.ReadChange('{"vcs":false,"message":"nein"}').Found);
end;

end.
