unit Atlas.Common.History.TextReport.Tests;

// Tests der Antwort der Suche im Verlauf (#2289) mit einer Versionsverwaltung im Speicher: Zeile je Commit mit
// +n / −m, Dateien bei der Suche über das Repository, „Zuletzt entfernt“, erreichte Grenze (Zahl, Zeit, Abbruch) mit
// den geprüften Commits, flacher Klon, JSON, keine Treffer und gescheitertes git.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TTextHistoryReportTests = class
  public
    [Test]
    procedure MarkdownHasOneLinePerCommit;
    [Test]
    procedure RepositorySearchListsFiles;
    [Test]
    procedure MarkdownNamesLimit;
    /// <summary>Zeitgrenze und Abbruch: das bisherige Ergebnis mit der Zahl der geprüften Commits.</summary>
    [Test]
    procedure MarkdownNamesTimeLimitAndCancel;
    /// <summary>Flacher Klon: Hinweis auf fehlende ältere Commits, auch ohne Treffer.</summary>
    [Test]
    procedure MarkdownNamesShallowClone;
    /// <summary>Erste Elternlinie steht in der Kopfzeile.</summary>
    [Test]
    procedure HeaderNamesFirstParent;
    [Test]
    procedure NoCommitsGivesHint;
    [Test]
    procedure FailedGitGivesHint;
    [Test]
    procedure JsonHasCommitsAndLastRemoved;
    /// <summary>JSON eines Teilergebnisses: Beginn, geprüfte Commits, Grund des Endes, Dauer.</summary>
    [Test]
    procedure JsonNamesPartialResult;
    /// <summary>Umlaut im Suchtext: Die Antwort nennt, dass ANSI-Units fehlen.</summary>
    [Test]
    procedure UmlautGivesEncodingHint;
    /// <summary>Nicht gezählte Vorkommen sind genannt, statt als 0 dazustehen.</summary>
    [Test]
    procedure UncountedCommitIsNamed;
    /// <summary>git scheitert unterwegs: Treffer, geprüfte Commits und Meldung von git.</summary>
    [Test]
    procedure FailureAfterProgressKeepsHits;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.SysUtils,
  System.JSON,
  System.DateUtils,
  Atlas.Common.History.Contract,
  Atlas.Common.History.TextReport;

type
  /// <summary>Versionsverwaltung im Speicher: liefert das gesetzte Ergebnis und merkt sich die Anfrage.</summary>
  TTextHistoryFakeVcs = class(TInterfacedObject, ITextHistoryVcs)
  private
    FResult: TTextHistoryResult;
    FFails: Boolean;
    FQuery: TTextHistoryQuery;
  public
    function TextLog(const AQuery: TTextHistoryQuery; out AResult: TTextHistoryResult): Boolean;
    property Found: TTextHistoryResult read FResult write FResult;
    property Fails: Boolean read FFails write FFails;
    property LastQuery: TTextHistoryQuery read FQuery;
  end;

/// <summary>Commit mit einer Datei; ARemoved Vorkommen weg, AAdded dazu.</summary>
function TextCommit(const ARevision, APath: string; AAdded, ARemoved: Integer): TTextHistoryCommit;
begin
  Result := Default(TTextHistoryCommit);
  Result.Revision := ARevision;
  Result.Author := 'anna';
  Result.Date := EncodeDateTime(2026, 11, 4, 10, 0, 0, 0);
  Result.Summary := 'Nachricht ' + Copy(ARevision, 1, 2);
  Result.Added := AAdded;
  Result.Removed := ARemoved;
  SetLength(Result.Files, 1);
  Result.Files[0].Path := APath;
  Result.Files[0].Added := AAdded;
  Result.Files[0].Removed := ARemoved;
end;

{ TTextHistoryFakeVcs }

function TTextHistoryFakeVcs.TextLog(const AQuery: TTextHistoryQuery; out AResult: TTextHistoryResult): Boolean;
begin
  FQuery := AQuery;
  AResult := Default(TTextHistoryResult);
  Result := not FFails;
  AResult.Error := FResult.Error;
  if Result then
  begin
    AResult := FResult;
  end;
end;

function Query(const APath: string): TTextHistoryQuery;
begin
  Result := Default(TTextHistoryQuery);
  Result.Text := 'ProcessMessages';
  Result.Mode := TTextHistoryMode.Word;
  Result.Path := APath;
  Result.Limit := 20;
end;

/// <summary>Ergebnis mit ACommits, das nach AChecked von 40 Commits wegen AStop endete.</summary>
function Stopped(const ACommits: TArray<TTextHistoryCommit>; AStop: TTextHistoryStop;
  AChecked: Integer): TTextHistoryResult;
begin
  Result := Default(TTextHistoryResult);
  Result.Commits := ACommits;
  Result.Start := 'f00d';
  Result.Checked := AChecked;
  Result.Total := 40;
  Result.PartSize := 25;
  Result.ElapsedMs := 12400;
  Result.Stop := AStop;
end;

function AnswerOf(const AResult: TTextHistoryResult; const AQuery: TTextHistoryQuery; AJson: Boolean): string;
var
  mVcs: TTextHistoryFakeVcs;
  mVcsRef: ITextHistoryVcs;
begin
  mVcs := TTextHistoryFakeVcs.Create;
  mVcsRef := mVcs;
  mVcs.Found := AResult;
  Result := TTextHistoryReport.Answer(mVcsRef, AQuery, AJson);
  Assert.AreEqual(AQuery.Text, mVcs.LastQuery.Text, 'Anfrage weitergereicht');
end;

/// <summary>Antwort auf ein vollständiges Ergebnis mit ACommits.</summary>
function Answer(const ACommits: TArray<TTextHistoryCommit>; const AQuery: TTextHistoryQuery; AJson: Boolean): string;
begin
  Result := AnswerOf(Stopped(ACommits, TTextHistoryStop.None, 40), AQuery, AJson);
end;

procedure TTextHistoryReportTests.MarkdownHasOneLinePerCommit;
var
  mText: string;
begin
  mText := Answer([TextCommit('a91c2f0aa', 'Src/A.pas', 0, 1), TextCommit('5d03e7bbb', 'Src/A.pas', 2, 0)],
    Query('Src/A.pas'), False);
  Assert.Contains(mText, '"ProcessMessages" (ganzes Wort) in Src/A.pas – 2 Commits');
  Assert.Contains(mText, #10'−1  a91c2f0a  2026-11-04  anna  Nachricht a9');
  Assert.Contains(mText, #10'+2  5d03e7bb  2026-11-04  anna  Nachricht 5d');
  Assert.Contains(mText, 'Zuletzt entfernt: a91c2f0a (2026-11-04) Nachricht a9');
  Assert.DoesNotContain(mText, '    Src/A.pas', 'Dateien nur bei der Suche über das Repository');
end;

procedure TTextHistoryReportTests.RepositorySearchListsFiles;
var
  mCommit: TTextHistoryCommit;
  mText: string;
begin
  mCommit := TextCommit('c4410aa00', 'Src/A.pas', 0, 1);
  SetLength(mCommit.Files, 2);
  mCommit.Files[1].Path := 'Src/B.pas';
  mCommit.Files[1].Added := 1;
  mCommit.Added := 1;
  mText := Answer([mCommit], Query(''), False);
  Assert.Contains(mText, 'im ganzen Repository – 1 Commit');
  Assert.Contains(mText, #10'+1 / −1  c4410aa0  2026-11-04  anna  Nachricht c4  (verschoben)');
  Assert.Contains(mText, #10'    Src/A.pas −1, Src/B.pas +1');
  Assert.DoesNotContain(mText, 'Zuletzt entfernt');
end;

procedure TTextHistoryReportTests.MarkdownNamesLimit;
var
  mQuery: TTextHistoryQuery;
begin
  mQuery := Query('');
  mQuery.Limit := 1;
  Assert.Contains(AnswerOf(Stopped([TextCommit('a1', 'A.pas', 1, 0)], TTextHistoryStop.Limit, 7), mQuery, False),
    'Grenze erreicht: höchstens 1 Commits (limit); 7 von 40 Commits geprüft, ältere fehlen.');
  Assert.DoesNotContain(Answer([TextCommit('a1', 'A.pas', 1, 0)], mQuery, False), '(limit)',
    'genau so viele Treffer wie erlaubt, alle geprüft');
end;

procedure TTextHistoryReportTests.MarkdownNamesTimeLimitAndCancel;
var
  mText: string;
begin
  mText := AnswerOf(Stopped([TextCommit('a1', 'A.pas', 1, 0)], TTextHistoryStop.TimeLimit, 7), Query(''), False);
  Assert.Contains(mText, '1 Commit'#10, 'bisherige Treffer bleiben');
  Assert.Contains(mText,
    'Abgebrochen nach 12 s (Zeitlimit, vcs.timeoutSeconds): 7 von 40 Commits geprüft, ältere fehlen.');
  mText := AnswerOf(Stopped(nil, TTextHistoryStop.Cancelled, 0), Query(''), False);
  Assert.Contains(mText, 'Abgebrochen nach 12 s: 0 von 40 Commits geprüft');
  Assert.Contains(mText, 'Kein Commit');
end;

procedure TTextHistoryReportTests.MarkdownNamesShallowClone;
var
  mResult: TTextHistoryResult;
begin
  mResult := Stopped([TextCommit('a1', 'A.pas', 1, 0)], TTextHistoryStop.None, 40);
  Assert.DoesNotContain(AnswerOf(mResult, Query(''), False), 'Flacher Klon');
  mResult.Shallow := True;
  Assert.Contains(AnswerOf(mResult, Query(''), False), 'Flacher Klon');
  Assert.Contains(AnswerOf(mResult, Query(''), True), '"shallow":true');
  mResult.Commits := nil;
  Assert.Contains(AnswerOf(mResult, Query(''), False), 'git fetch --unshallow');
end;

procedure TTextHistoryReportTests.HeaderNamesFirstParent;
var
  mQuery: TTextHistoryQuery;
begin
  mQuery := Query('');
  mQuery.FirstParent := True;
  Assert.Contains(Answer([TextCommit('a1', 'A.pas', 1, 0)], mQuery, False),
    '"ProcessMessages" (ganzes Wort, erste Elternlinie)');
  Assert.Contains(Answer(nil, mQuery, True), '"firstParent":true');
end;

procedure TTextHistoryReportTests.NoCommitsGivesHint;
begin
  Assert.Contains(Answer(nil, Query('Src/A.pas'), False), 'Kein Commit');
end;

procedure TTextHistoryReportTests.FailedGitGivesHint;
var
  mVcs: TTextHistoryFakeVcs;
  mVcsRef: ITextHistoryVcs;
  mFound: TTextHistoryResult;
begin
  mVcs := TTextHistoryFakeVcs.Create;
  mVcsRef := mVcs;
  mVcs.Fails := True;
  Assert.Contains(TTextHistoryReport.Answer(mVcsRef, Query(''), False), 'git fehlt oder ist gescheitert');
  Assert.Contains(TTextHistoryReport.Answer(mVcsRef, Query(''), True), '"failed":true');
  mFound := Default(TTextHistoryResult);
  mFound.Error := 'fatal: bad object f00d';
  mVcs.Found := mFound;
  Assert.Contains(TTextHistoryReport.Answer(mVcsRef, Query(''), False), 'gescheitert: fatal: bad object f00d');
  Assert.Contains(TTextHistoryReport.Answer(mVcsRef, Query(''), True), 'fatal: bad object f00d"');
end;

procedure TTextHistoryReportTests.JsonHasCommitsAndLastRemoved;
var
  mRoot: TJSONObject;
  mCommit: TJSONObject;
begin
  mRoot := TJSONObject.ParseJSONValue(Answer([TextCommit('5d03e7bbb', 'Src/A.pas', 2, 0),
    TextCommit('a91c2f0aa', 'Src/A.pas', 0, 1)], Query('Src/A.pas'), True)) as TJSONObject;
  try
    Assert.IsNotNull(mRoot);
    Assert.AreEqual('word', mRoot.GetValue<string>('mode'));
    Assert.AreEqual('Src/A.pas', mRoot.GetValue<string>('path'));
    Assert.AreEqual(2, mRoot.GetValue<Integer>('count'));
    Assert.IsTrue(mRoot.GetValue<Boolean>('complete'));
    Assert.AreEqual('a91c2f0aa', mRoot.GetValue<string>('lastRemoved'));
    mCommit := mRoot.GetValue<TJSONArray>('commits').Items[0] as TJSONObject;
    Assert.AreEqual('5d03e7bbb', mCommit.GetValue<string>('revision'));
    Assert.AreEqual(2, mCommit.GetValue<Integer>('added'));
    Assert.AreEqual(0, mCommit.GetValue<Integer>('removed'));
    Assert.IsFalse(mCommit.GetValue<Boolean>('moved'));
    Assert.AreEqual('2026-11-04T10:00:00Z', mCommit.GetValue<string>('date'));
    Assert.AreEqual(1, Integer(mCommit.GetValue<TJSONArray>('files').Count));
  finally
    mRoot.Free;
  end;
end;

procedure TTextHistoryReportTests.JsonNamesPartialResult;
var
  mRoot: TJSONObject;
begin
  mRoot := TJSONObject.ParseJSONValue(AnswerOf(Stopped([TextCommit('5d03e7bbb', 'Src/A.pas', 2, 0)],
    TTextHistoryStop.TimeLimit, 7), Query('Src/A.pas'), True)) as TJSONObject;
  try
    Assert.IsNotNull(mRoot);
    Assert.AreEqual(25, mRoot.GetValue<Integer>('part'));
    Assert.IsNull(mRoot.GetValue('error'));
    Assert.IsNull(mRoot.GetValue('hint'), 'reines ASCII');
    Assert.IsFalse(mRoot.GetValue<Boolean>('complete'));
    Assert.AreEqual('timeLimit', mRoot.GetValue<string>('stop'));
    Assert.AreEqual('f00d', mRoot.GetValue<string>('start'));
    Assert.AreEqual(7, mRoot.GetValue<Integer>('checked'));
    Assert.AreEqual(40, mRoot.GetValue<Integer>('total'));
    Assert.AreEqual(12400, mRoot.GetValue<Integer>('elapsedMs'));
    Assert.AreEqual(1, mRoot.GetValue<Integer>('count'));
    Assert.IsNull(mRoot.GetValue('failed'));
  finally
    mRoot.Free;
  end;
end;

procedure TTextHistoryReportTests.UmlautGivesEncodingHint;
var
  mQuery: TTextHistoryQuery;
  mResult: TTextHistoryResult;
begin
  mQuery := Query('');
  Assert.DoesNotContain(Answer(nil, mQuery, False), 'ANSI');
  mQuery.Text := 'Größe';
  Assert.Contains(Answer(nil, mQuery, False), 'Umlaute findet git in ANSI-Units nicht immer.');
  Assert.Contains(Answer(nil, mQuery, True), '"hint":"Umlaute');
  Assert.DoesNotContain(Answer([TextCommit('a1', 'A.pas', 1, 0)], mQuery, False), 'ANSI', 'mit Treffern');
  mResult := Stopped([TextCommit('a1', 'A.pas', 1, 0)], TTextHistoryStop.None, 40);
  mResult.AnsiMissed := True;
  Assert.Contains(AnswerOf(mResult, mQuery, False), 'Umlaute findet git in ANSI-Units nicht immer.');
  Assert.Contains(AnswerOf(mResult, mQuery, True), '"hint":"Umlaute');
  Assert.Contains(AnswerOf(mResult, mQuery, True), '"ansiMissed":true');
  Assert.DoesNotContain(Answer(nil, mQuery, True), 'ansiMissed', 'nur ohne Treffer');
  mQuery.Text := 'Gr.ße';
  mQuery.Mode := TTextHistoryMode.Regex;
  Assert.Contains(AnswerOf(mResult, mQuery, True), '"hint":"Umlaute', 'der Punkt trifft Umlaute');
  mQuery.Text := 'Gr.n';
  Assert.Contains(AnswerOf(mResult, mQuery, True), '"hint":"Umlaute');
  Assert.DoesNotContain(Answer(nil, mQuery, True), 'hint', 'ohne Treffer, aber vollständig durchsucht');
end;

procedure TTextHistoryReportTests.UncountedCommitIsNamed;
var
  mCommit: TTextHistoryCommit;
begin
  mCommit := TextCommit('a91c2f0aa', 'Src/A.pas', 0, 0);
  Assert.DoesNotContain(Answer([mCommit], Query(''), True), 'uncounted');
  mCommit.Uncounted := True;
  Assert.Contains(Answer([mCommit], Query(''), False), '(nicht alle Vorkommen gezählt)'#10'    Src/A.pas');
  Assert.Contains(Answer([mCommit], Query(''), True), '"uncounted":true');
end;

procedure TTextHistoryReportTests.FailureAfterProgressKeepsHits;
var
  mResult: TTextHistoryResult;
  mText: string;
begin
  mResult := Stopped([TextCommit('a1', 'A.pas', 1, 0)], TTextHistoryStop.Failed, 7);
  mResult.Error := 'fatal: Absicht';
  mText := AnswerOf(mResult, Query(''), False);
  Assert.Contains(mText, 'Nachricht a1');
  Assert.Contains(mText, 'gescheitert: fatal: Absicht 7 von 40 Commits geprüft, ältere fehlen.');
  mText := AnswerOf(mResult, Query(''), True);
  Assert.Contains(mText, '"stop":"failed"');
  Assert.Contains(mText, 'fatal: Absicht"');
  Assert.DoesNotContain(mText, '"failed":true', 'die Treffer gelten');
end;

initialization
  TDUnitX.RegisterTestFixture(TTextHistoryReportTests);

end.
