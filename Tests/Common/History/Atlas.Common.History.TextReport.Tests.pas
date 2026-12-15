unit Atlas.Common.History.TextReport.Tests;

// Tests der Antwort der Suche im Verlauf (#2289) mit einer Versionsverwaltung im Speicher: Zeile je Commit mit
// +n / −m, Dateien bei der Suche über das Repository, „Zuletzt entfernt“, erreichte Grenze, JSON, keine Treffer und
// gescheitertes git.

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
    [Test]
    procedure NoCommitsGivesHint;
    [Test]
    procedure FailedGitGivesHint;
    [Test]
    procedure JsonHasCommitsAndLastRemoved;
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
  /// <summary>Versionsverwaltung im Speicher: liefert die gesetzten Commits und merkt sich die Anfrage.</summary>
  TTextHistoryFakeVcs = class(TInterfacedObject, ITextHistoryVcs)
  private
    FCommits: TArray<TTextHistoryCommit>;
    FFails: Boolean;
    FQuery: TTextHistoryQuery;
  public
    function TextLog(const AQuery: TTextHistoryQuery; out ACommits: TArray<TTextHistoryCommit>): Boolean;
    property Commits: TArray<TTextHistoryCommit> read FCommits write FCommits;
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

function TTextHistoryFakeVcs.TextLog(const AQuery: TTextHistoryQuery;
  out ACommits: TArray<TTextHistoryCommit>): Boolean;
begin
  FQuery := AQuery;
  ACommits := nil;
  Result := not FFails;
  if Result then
  begin
    ACommits := Copy(FCommits);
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

function Answer(const ACommits: TArray<TTextHistoryCommit>; const AQuery: TTextHistoryQuery; AJson: Boolean): string;
var
  mVcs: TTextHistoryFakeVcs;
  mVcsRef: ITextHistoryVcs;
begin
  mVcs := TTextHistoryFakeVcs.Create;
  mVcsRef := mVcs;
  mVcs.Commits := ACommits;
  Result := TTextHistoryReport.Answer(mVcsRef, AQuery, AJson);
  Assert.AreEqual(AQuery.Text, mVcs.LastQuery.Text, 'Anfrage weitergereicht');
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
  Assert.Contains(Answer([TextCommit('a1', 'A.pas', 1, 0)], mQuery, False), 'höchstens 1 Commits (limit)');
  Assert.DoesNotContain(Answer([TextCommit('a1', 'A.pas', 1, 0)], Query(''), False), '(limit)');
end;

procedure TTextHistoryReportTests.NoCommitsGivesHint;
begin
  Assert.Contains(Answer(nil, Query('Src/A.pas'), False), 'Kein Commit');
end;

procedure TTextHistoryReportTests.FailedGitGivesHint;
var
  mVcs: TTextHistoryFakeVcs;
  mVcsRef: ITextHistoryVcs;
begin
  mVcs := TTextHistoryFakeVcs.Create;
  mVcsRef := mVcs;
  mVcs.Fails := True;
  Assert.Contains(TTextHistoryReport.Answer(mVcsRef, Query(''), False), 'vcs.timeoutSeconds');
  Assert.Contains(TTextHistoryReport.Answer(mVcsRef, Query(''), True), '"failed":true');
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

initialization
  TDUnitX.RegisterTestFixture(TTextHistoryReportTests);

end.
