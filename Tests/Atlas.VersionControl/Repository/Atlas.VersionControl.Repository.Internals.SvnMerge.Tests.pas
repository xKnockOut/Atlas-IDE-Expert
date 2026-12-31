unit Atlas.VersionControl.Repository.Internals.SvnMerge.Tests;

// Tests: übernommene Revisionen eines Merges unter SVN und die Zeile darin (#2588), mit der Ausgabe von svn 1.14. Der
// Merge r8 übernimmt r3 bis r7 aus /branches/b nach /trunk; dazwischen hat r7 dieselbe Datei auf trunk geändert.

interface

uses
  DUnitX.TestFramework,
  Atlas.VersionControl.Repository.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasSvnMergeTraceTests = class
  public
    /// <summary>Ziel des Merges, übernommene Revisionen mit Autor, Nachricht und Dateien; Ordner zählen
    /// nicht.</summary>
    [Test]
    procedure ReadsMergedRevisions;
    /// <summary>Gewöhnlicher Commit und zurückgenommene Revisionen: nichts übernommen.</summary>
    [Test]
    procedure PlainCommitAndRevertHaveNoMerged;
    /// <summary>Ein Merge im Branch bringt seine Revisionen eine Ebene tiefer mit.</summary>
    [Test]
    procedure ReadsNestedMerge;
    [Test]
    procedure MissingRevisionIsRejected;
    /// <summary>Dieselbe Datei im Branch mit der letzten Revision, die sie geändert hat; gleichnamige in anderen
    /// Ordnern und die auf trunk zählen nicht.</summary>
    [Test]
    procedure FindsFileInBranch;
    [Test]
    procedure FileOutsideTargetHasNoSource;
    /// <summary>Der Text entscheidet, nicht die Zeilennummer; nur übernommene Revisionen zählen.</summary>
    [Test]
    procedure FindsRevisionByText;
    /// <summary>Derselbe Text zweimal in einer Revision ist eindeutig, in zweien nicht.</summary>
    [Test]
    procedure RepeatedTextIsAmbiguous;
  end;

/// <summary>Ausgabe von svn log -g -v --xml -c 8 ^/@8.</summary>
function SvnMergeLog: string;
/// <summary>Zeilenherkunft mit je einer Zeile für die Revisionen ARevisions.</summary>
function BlameOf(const ARevisions: TArray<string>): TArray<TAtlasVcsBlameLine>;

implementation

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Internals.SvnMerge,
  Atlas.VersionControl.Repository.Internals.SvnParser,
  Atlas.VersionControl.Repository.Internals.Text;

/// <summary>Pfad APath in einem Eintrag; AFile = False ist ein Ordner mit geänderten Eigenschaften.</summary>
function PathXml(const APath: string; AFile: Boolean): string;
begin
  if AFile then
  begin
    Exit('<path'#10'   prop-mods="false"'#10'   text-mods="true"'#10'   kind="file"'#10'   action="M">' + APath +
      '</path>'#10);
  end;
  Result := '<path'#10'   text-mods="false"'#10'   kind="dir"'#10'   action="M"'#10'   prop-mods="true">' + APath +
    '</path>'#10;
end;

/// <summary>Eintrag ARevision mit den Pfaden APaths, der Nachricht AMessage und den Einträgen ANested darin.</summary>
function EntryXml(const ARevision, AAttributes, APaths, AMessage, ANested: string): string;
begin
  Result := '<logentry'#10'   ' + AAttributes + 'revision="' + ARevision + '">'#10'<author>bernd</author>'#10 +
    '<date>2026-12-22T13:22:16.812348Z</date>'#10'<paths>'#10 + APaths + '</paths>'#10'<msg>' + AMessage +
    '</msg>'#10 + ANested + '</logentry>'#10;
end;

/// <summary>Ausgabe von svn log --xml mit den Einträgen AEntries.</summary>
function LogXml(const AEntries: string): string;
begin
  Result := '<?xml version="1.0" encoding="UTF-8"?>'#10'<log>'#10 + AEntries + '</log>'#10;
end;

function SvnMergeLog: string;
const
  cMerged = 'reverse-merge="false"'#10'   ';
begin
  Result := LogXml(EntryXml('8', '', PathXml('/trunk', False) + PathXml('/trunk/B.pas', True) +
    PathXml('/trunk/src/A.pas', True), 'Merge b',
    EntryXml('6', cMerged, PathXml('/branches/b/B.pas', True) + PathXml('/branches/b/alt/A.pas', True), 'nur B', '') +
    EntryXml('5', cMerged, PathXml('/branches/b/src/A.pas', True), 'ATL-8 sieben', '') +
    EntryXml('4', cMerged, PathXml('/branches/b/src/A.pas', True), 'ATL-7 drei'#10#10'Zweite Zeile'#10, '') +
    EntryXml('3', cMerged, PathXml('/branches/b', False), 'Branch b', '')));
end;

function BlameOf(const ARevisions: TArray<string>): TArray<TAtlasVcsBlameLine>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ARevisions));
  for mIndex := 0 to High(ARevisions) do
  begin
    Result[mIndex].Line := mIndex + 1;
    Result[mIndex].Revision := ARevisions[mIndex];
  end;
end;

{ TAtlasSvnMergeTraceTests }

procedure TAtlasSvnMergeTraceTests.ReadsMergedRevisions;
var
  mLog: TAtlasSvnMergeLog;
begin
  mLog := TAtlasSvnParser.ParseMergeLog(SvnMergeLog);
  Assert.AreEqual('/trunk', string.Join('|', mLog.Targets));
  Assert.AreEqual(4, Integer(Length(mLog.Merged)));
  Assert.AreEqual('6', mLog.Merged[0].Commit.Revision);
  Assert.AreEqual('/branches/b/B.pas|/branches/b/alt/A.pas', string.Join('|', mLog.Merged[0].Files));
  Assert.AreEqual('4', mLog.Merged[2].Commit.Revision);
  Assert.AreEqual('bernd', mLog.Merged[2].Commit.Author);
  Assert.AreEqual('ATL-7 drei'#10#10'Zweite Zeile', mLog.Merged[2].Commit.Message);
  Assert.AreEqual('2026-12-22 13:22', FormatDateTime('yyyy-mm-dd hh:nn', mLog.Merged[2].Commit.Date));
  Assert.AreEqual(0, Integer(Length(mLog.Merged[3].Files)), 'Ordner');
end;

procedure TAtlasSvnMergeTraceTests.PlainCommitAndRevertHaveNoMerged;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasSvnParser.ParseMergeLog(LogXml(EntryXml('9', '',
    PathXml('/trunk/src/A.pas', True), 'acht', ''))).Merged)));
  Assert.AreEqual(0, Integer(Length(TAtlasSvnParser.ParseMergeLog(LogXml(EntryXml('9', '', PathXml('/trunk', False),
    'zurück', EntryXml('4', 'reverse-merge="true"'#10'   ', PathXml('/branches/b/src/A.pas', True), 'drei', '')))
    ).Merged)));
end;

procedure TAtlasSvnMergeTraceTests.ReadsNestedMerge;
var
  mLog: TAtlasSvnMergeLog;
begin
  mLog := TAtlasSvnParser.ParseMergeLog(LogXml(EntryXml('9', '', PathXml('/trunk', False), 'Merge b',
    EntryXml('7', '', PathXml('/branches/b', False) + PathXml('/branches/b/A.pas', True), 'Merge c',
    EntryXml('6', '', PathXml('/branches/c/A.pas', True), 'c', '')) +
    EntryXml('5', '', PathXml('/branches/b/A.pas', True), 'b', ''))));
  Assert.AreEqual('/trunk', string.Join('|', mLog.Targets));
  Assert.AreEqual(3, Integer(Length(mLog.Merged)));
  Assert.AreEqual('Merge c', mLog.Merged[0].Commit.Message);
  Assert.AreEqual('/branches/b/A.pas', string.Join('|', mLog.Merged[0].Files));
  Assert.AreEqual('c', mLog.Merged[1].Commit.Message);
  Assert.AreEqual('b', mLog.Merged[2].Commit.Message);
  Assert.AreEqual(2, Integer(Length(TAtlasSvnMergeTrace.Sources(mLog, '/trunk/A.pas'))));
end;

procedure TAtlasSvnMergeTraceTests.MissingRevisionIsRejected;
begin
  Assert.WillRaise(
    procedure
    begin
      TAtlasSvnParser.ParseMergeLog(LogXml(EntryXml('8', '', '', 'm', EntryXml('', '', '', 'x', ''))));
    end, EAtlasVcsParse);
end;

procedure TAtlasSvnMergeTraceTests.FindsFileInBranch;
var
  mSources: TArray<TAtlasSvnMergeSource>;
begin
  mSources := TAtlasSvnMergeTrace.Sources(TAtlasSvnParser.ParseMergeLog(SvnMergeLog), '/trunk/src/A.pas');
  Assert.AreEqual(1, Integer(Length(mSources)));
  Assert.AreEqual('/branches/b/src/A.pas', mSources[0].Path);
  Assert.AreEqual(5, mSources[0].Revision);
end;

procedure TAtlasSvnMergeTraceTests.FileOutsideTargetHasNoSource;
var
  mLog: TAtlasSvnMergeLog;
begin
  mLog := TAtlasSvnParser.ParseMergeLog(SvnMergeLog);
  Assert.AreEqual(0, Integer(Length(TAtlasSvnMergeTrace.Sources(mLog, '/trunk2/src/A.pas'))));
  Assert.AreEqual(0, Integer(Length(TAtlasSvnMergeTrace.Sources(mLog, '/trunk/src/C.pas'))));
end;

procedure TAtlasSvnMergeTraceTests.FindsRevisionByText;
var
  mLog: TAtlasSvnMergeLog;
  mLines: TArray<string>;
  mBlame: TArray<TAtlasVcsBlameLine>;
begin
  mLog := TAtlasSvnParser.ParseMergeLog(SvnMergeLog);
  mLines := TArray<string>.Create('eins', 'zwei', 'DREI', 'SIEBEN', '');
  mBlame := BlameOf(['2', '2', '4', '5']);
  Assert.AreEqual(2, TAtlasSvnMergeTrace.LineRevision(mLog, 'DREI', mLines, mBlame));
  Assert.AreEqual(1, TAtlasSvnMergeTrace.LineRevision(mLog, 'SIEBEN', mLines, mBlame));
  Assert.AreEqual(-1, TAtlasSvnMergeTrace.LineRevision(mLog, 'zwei', mLines, mBlame), 'schon vor dem Branch');
  Assert.AreEqual(-1, TAtlasSvnMergeTrace.LineRevision(mLog, 'drei', mLines, mBlame), 'im Merge angepasst');
  Assert.AreEqual(-1, TAtlasSvnMergeTrace.LineRevision(mLog, 'DREI', nil, mBlame), 'Datei nicht gelesen');
end;

procedure TAtlasSvnMergeTraceTests.RepeatedTextIsAmbiguous;
var
  mLog: TAtlasSvnMergeLog;
begin
  mLog := TAtlasSvnParser.ParseMergeLog(SvnMergeLog);
  Assert.AreEqual(2, TAtlasSvnMergeTrace.LineRevision(mLog, 'end;', ['end;', 'end;', 'end;'],
    BlameOf(['2', '4', '4'])));
  Assert.AreEqual(-1, TAtlasSvnMergeTrace.LineRevision(mLog, 'end;', ['end;', 'end;'], BlameOf(['4', '5'])));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSvnMergeTraceTests);

end.
