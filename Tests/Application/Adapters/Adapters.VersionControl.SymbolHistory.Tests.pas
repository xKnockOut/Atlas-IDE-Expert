unit Adapters.VersionControl.SymbolHistory.Tests;

// Symbolgeschichte mit echtem git (#2641): Ein temporäres Repository mit vier Commits (Routine eingeführt, geändert,
// in eine neue Unit verschoben und dabei umbenannt, wieder geändert; Dateien mit BOM). Geprüft werden Zeilen,
// Text je Stand, geänderte Dateien eines Commits und die ganze Geschichte über die Verschiebung. Fehlt git, endet
// der Test ohne Prüfung. Dazu die Suche im Verlauf (#2289) über dasselbe Repository.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TCoreSymbolHistoryTests = class
  public
    [Test]
    procedure DetectWithoutWorkingCopyGivesReason;
    [Test]
    procedure GitHistoryFollowsMoveAndRename;
    [Test]
    procedure GitTextLogCountsOccurrences;
    /// <summary>Erste Elternlinie: Der Merge zählt mit seinem Unterschied, nicht der Commit des Branchs.</summary>
    [Test]
    procedure GitTextLogFirstParentShowsMerge;
    /// <summary>Flacher Klon wird genannt; ältere Commits fehlen ohne Fehler.</summary>
    [Test]
    procedure GitTextLogNamesShallowClone;
    /// <summary>Unit in ANSI mit Umlaut: Der Unterschied ist kein gültiges UTF-8 und zählt trotzdem.</summary>
    [Test]
    procedure GitTextLogReadsAnsiUnits;
    /// <summary>Umlaute im Suchtext in Units mit UTF-8 und ANSI nebeneinander: Text, ganzes Wort, Groß- und
    /// Kleinschreibung der Umlaute, regulärer Ausdruck, eine Datei, Binärdatei.</summary>
    [Test]
    procedure GitTextLogFindsUmlautsInEveryEncoding;
    /// <summary>Einstellungen des Benutzers in git ändern das Ergebnis nicht.</summary>
    [Test]
    procedure GitTextLogIgnoresUserSettings;
    /// <summary>Die Suche in einer Datei folgt ihrer Umbenennung: Der Umbenennungs-Commit ist kein Treffer, die Zeit
    /// davor zählt, eine spätere fremde Unit mit dem alten Namen nicht.</summary>
    [Test]
    procedure GitTextLogFollowsRename;
    /// <summary>Pfad in anderer Groß-/Kleinschreibung, wie ihn Windows erlaubt.</summary>
    [Test]
    procedure GitTextLogAcceptsOtherCase;
    /// <summary>Regulärer Ausdruck mit \d, „$“ und Klammern über eine Unit mit CRLF; ein für git unbekannter nennt den
    /// Grund.</summary>
    [Test]
    procedure GitTextLogTranslatesRegex;
    /// <summary>Repository ohne Commit: kein Treffer, kein Fehler.</summary>
    [Test]
    procedure GitTextLogOfEmptyRepository;
    /// <summary>Unbekannter Commit zum Fortsetzen: Die Meldung von git kommt an.</summary>
    [Test]
    procedure GitTextLogTellsGitError;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Tests.VcsTools,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Hotspots.Contract,
  Atlas.Common.History.Commits,
  Atlas.Common.History.Contract,
  Atlas.Common.History.Service,
  Shell.Composition.Platform,
  Core.VersionControl.TestSupport,
  Adapters.VersionControl.SymbolHistory;

function NewFolder: string;
begin
  Result := TPath.Combine(TPath.GetTempPath, 'AtlasSymbolHistory-' + TGUID.NewGuid.ToString.Substring(1, 8));
  TDirectory.CreateDirectory(Result);
end;

/// <summary>Routine AName mit einer Schleife; ATag ändert die erste Zeile des Rumpfs.</summary>
function Routine(const AName, ATag: string): string;
begin
  Result := 'procedure ' + AName + '(AWert: Integer);'#10'var'#10'  mSumme: Integer;'#10'begin'#10 +
    '  mSumme := ' + ATag + ';'#10'  while AWert > 0 do'#10'  begin'#10'    mSumme := mSumme + AWert;'#10 +
    '    Dec(AWert);'#10'  end;'#10'  Ausgabe(mSumme);'#10'end;'#10;
end;

/// <summary>Unit AName mit den Routinen ARoutines (Text), gespeichert mit BOM.</summary>
procedure PutUnit(const AFolder, AName, ARoutines: string);
var
  mFileName: string;
begin
  mFileName := TPath.Combine(TPath.Combine(AFolder, 'Src'), AName + '.pas');
  TDirectory.CreateDirectory(ExtractFileDir(mFileName));
  TFile.WriteAllText(mFileName, 'unit ' + AName + ';'#10#10'interface'#10#10'implementation'#10#10 + ARoutines +
    #10'end.'#10, TEncoding.UTF8);
end;

procedure Commit(const ARunner: IAtlasVcsRunner; const AGit, AFolder, AMessage: string);
begin
  Exec(ARunner, AGit, ['add', '-A'], AFolder);
  Exec(ARunner, AGit, ['commit', '-q', '-m', AMessage], AFolder);
end;

/// <summary>Vier Commits: Rechne eingeführt (#1), geändert (#2), als Summiere nach Neu.pas verschoben (ABC-3),
/// geändert (#4). Alt.pas behält eine andere Routine.</summary>
procedure CommitSteps(const ARunner: IAtlasVcsRunner; const AGit, AFolder: string);
const
  cOther = 'procedure Bleibt;'#10'begin'#10'end;'#10;
begin
  Exec(ARunner, AGit, ['init', '-q'], AFolder);
  Exec(ARunner, AGit, ['config', 'user.name', 'Atlas Test'], AFolder);
  Exec(ARunner, AGit, ['config', 'user.email', 'test@example.org'], AFolder);
  Exec(ARunner, AGit, ['config', 'core.autocrlf', 'false'], AFolder);
  Exec(ARunner, AGit, ['config', 'commit.gpgsign', 'false'], AFolder);
  PutUnit(AFolder, 'Alt', cOther + #10 + Routine('TFoo.Rechne', '0'));
  Commit(ARunner, AGit, AFolder, 'Rechne eingeführt (#1)');
  PutUnit(AFolder, 'Alt', cOther + #10 + Routine('TFoo.Rechne', '1'));
  Commit(ARunner, AGit, AFolder, 'Start bei 1 (#2)');
  PutUnit(AFolder, 'Alt', cOther);
  PutUnit(AFolder, 'Neu', Routine('TFoo.Summiere', '1'));
  Commit(ARunner, AGit, AFolder, 'ABC-3 Summe in eigene Unit');
  PutUnit(AFolder, 'Neu', Routine('TFoo.Summiere', '2'));
  Commit(ARunner, AGit, AFolder, 'Start bei 2 (#4)');
end;

{ TCoreSymbolHistoryTests }

procedure TCoreSymbolHistoryTests.DetectWithoutWorkingCopyGivesReason;
var
  mFolder, mError: string;
  mVcs: ISymbolHistoryVcs;
begin
  mFolder := NewFolder;
  try
    Assert.IsFalse(TSymbolHistoryVcsTool.DetectHistory(TShellPlatformAdapters.VcsAccess(nil),
      mFolder, TServerSettings.Default, 
      mVcs, mError));
    Assert.IsNull(mVcs);
    Assert.AreNotEqual('', mError);
  finally
    RemoveFolder(mFolder);
  end;
end;

/// <summary>Bausteine der Versionsverwaltung: Text mit BOM, Dateien eines Commits, Zeilen eines Bereichs.</summary>
procedure AssertParts(const AVcs: ISymbolHistoryVcs; const AFirst, ALast: Integer);
var
  mText: string;
  mFiles: TArray<THotspotFileChange>;
  mCommits: TArray<TSymbolLineCommit>;
begin
  Assert.AreEqual<THotspotTextState>(THotspotTextState.Found, AVcs.TextAt('Src/Neu.pas', '', False, mText));
  Assert.IsTrue(mText.StartsWith('unit Neu;'), 'BOM entfernt');
  Assert.AreEqual<THotspotTextState>(THotspotTextState.Missing, AVcs.TextAt('Src/Neu.pas', 'HEAD~1', True, mText));
  Assert.IsTrue(AVcs.CommitFiles('HEAD~1', mFiles));
  Assert.AreEqual(2, Integer(Length(mFiles)));
  Assert.IsTrue(AVcs.LineLog('Src/Neu.pas', '', AFirst, ALast, 20, mCommits));
  Assert.AreEqual(2, Integer(Length(mCommits)), 'git log -L endet an der neuen Datei');
  Assert.IsTrue(mCommits[0].Message.StartsWith('Start bei 2'));
end;

procedure TCoreSymbolHistoryTests.GitHistoryFollowsMoveAndRename;
var
  mGit, mFolder, mError, mText: string;
  mRunner: IAtlasVcsRunner;
  mVcs: ISymbolHistoryVcs;
  mService: ISymbolHistoryService;
  mRequest: TSymbolHistoryRequest;
  mResult: TSymbolHistoryResult;
begin
  mGit := TNeededVcsTools.Git('Adapters.VersionControl.SymbolHistory.Tests');
  // Ohne git keine Prüfung. Exit statt Assert.Pass: Der Leckmonitor zählte die Meldung als Leck.
  if mGit = '' then
  begin
    Exit;
  end;
  mRunner := TShellPlatformAdapters.CreateVcsRunner(True, nil);
  mFolder := NewFolder;
  try
    CommitSteps(mRunner, mGit, mFolder);
    Assert.IsTrue(TSymbolHistoryVcsTool.DetectHistory(TShellPlatformAdapters.VcsAccess(nil),
      mFolder, TServerSettings.Default, 
      mVcs, mError), mError);
    mRequest := Default(TSymbolHistoryRequest);
    mRequest.Symbol := 'TFoo.Summiere';
    mRequest.Path := 'Src/Neu.pas';
    mRequest.IsRoutine := True;
    mRequest.Limit := 20;
    mRequest.FollowMoves := True;
    Assert.AreEqual<THotspotTextState>(THotspotTextState.Found, mVcs.TextAt(mRequest.Path, '', False, mText));
    Assert.IsTrue(TSymbolHistoryService.FindRoutine(mText, mRequest.Symbol, mRequest.FirstLine, mRequest.LastLine));
    AssertParts(mVcs, mRequest.FirstLine, mRequest.LastLine);
    mService := TSymbolHistoryService.Create;
    mResult := mService.Run(mVcs, mRequest);
    Assert.AreEqual(4, Integer(Length(mResult.Events)));
    Assert.AreEqual<TSymbolEventKind>(TSymbolEventKind.Moved, mResult.Events[1].Kind, 'verschoben');
    Assert.AreEqual('Src/Alt.pas', mResult.Events[1].FromPath);
    Assert.AreEqual('TFoo.Rechne', mResult.Events[1].FromSymbol);
    Assert.AreEqual('ABC-3', string.Join(',', mResult.Events[1].Issues));
    Assert.AreEqual<TSymbolEventKind>(TSymbolEventKind.Introduced, mResult.Events[3].Kind, 'eingeführt');
    Assert.AreEqual('', string.Join(',', mResult.Events[3].Issues), '(#1) am Ende ist der Pull Request (#2588)');
    Assert.AreEqual(1, mResult.Events[3].PullRequest);
    Assert.AreEqual<TSymbolHistoryStop>(TSymbolHistoryStop.None, mResult.Stop);
  finally
    mVcs := nil;
    RemoveFolder(mFolder);
  end;
end;

/// <summary>Suche nach "Ausgabe(" über das ganze Repository.</summary>
function TextQuery: TTextHistoryQuery;
begin
  Result := Default(TTextHistoryQuery);
  Result.Text := 'Ausgabe(';
  Result.Limit := 20;
end;

/// <summary>Suche nach "Ausgabe(": eingeführt in Alt.pas (#1), nach Neu.pas verschoben (ABC-3).</summary>
procedure AssertTextLog(const AVcs: ISymbolHistoryVcs);
var
  mTexts: ITextHistoryVcs;
  mQuery: TTextHistoryQuery;
  mResult: TTextHistoryResult;
begin
  Assert.IsTrue(Supports(AVcs, ITextHistoryVcs, mTexts), 'Git bietet die Suche im Verlauf');
  mQuery := TextQuery;
  Assert.IsTrue(mTexts.TextLog(mQuery, mResult));
  Assert.AreEqual(2, Integer(Length(mResult.Commits)));
  Assert.IsTrue(mResult.Commits[0].Summary.StartsWith('ABC-3'));
  Assert.IsTrue(mResult.Commits[0].Moved, 'von Alt.pas nach Neu.pas');
  Assert.AreEqual(2, Integer(Length(mResult.Commits[0].Files)));
  Assert.AreEqual(1, mResult.Commits[1].Added);
  Assert.AreEqual(0, mResult.Commits[1].Removed);
  Assert.AreEqual(4, mResult.Checked);
  Assert.AreEqual<TTextHistoryStop>(TTextHistoryStop.None, mResult.Stop);
  Assert.IsFalse(mResult.Shallow);
  mQuery.Path := 'Src/Alt.pas';
  mQuery.Text := 'ausgabe';
  mQuery.Mode := TTextHistoryMode.Word;
  mQuery.IgnoreCase := True;
  Assert.IsTrue(mTexts.TextLog(mQuery, mResult));
  Assert.AreEqual(2, Integer(Length(mResult.Commits)));
  Assert.AreEqual(1, mResult.Commits[0].Removed, 'aus Alt.pas entfernt');
  Assert.AreEqual(0, mResult.Commits[0].Added);
  Assert.AreEqual(3, mResult.Total, 'nur Commits der Datei');
  mQuery.Limit := 0;
  Assert.IsFalse(mTexts.TextLog(mQuery, mResult), 'ungültige Anfrage');
end;

procedure TCoreSymbolHistoryTests.GitTextLogCountsOccurrences;
var
  mGit, mFolder, mError: string;
  mVcs: ISymbolHistoryVcs;
begin
  mGit := TNeededVcsTools.Git('Adapters.VersionControl.SymbolHistory.Tests');
  // Ohne git keine Prüfung (wie oben).
  if mGit = '' then
  begin
    Exit;
  end;
  mFolder := NewFolder;
  try
    CommitSteps(TShellPlatformAdapters.CreateVcsRunner(True, nil), mGit, mFolder);
    Assert.IsTrue(TSymbolHistoryVcsTool.DetectHistory(TShellPlatformAdapters.VcsAccess(nil), mFolder,
      TServerSettings.Default, mVcs, mError), mError);
    AssertTextLog(mVcs);
  finally
    mVcs := nil;
    RemoveFolder(mFolder);
  end;
end;

/// <summary>Ergebnis der Suche AQuery in der Arbeitskopie AFolder.</summary>
function TextLogOf(const AFolder: string; const AQuery: TTextHistoryQuery): TTextHistoryResult;
var
  mVcs: ISymbolHistoryVcs;
  mTexts: ITextHistoryVcs;
  mError: string;
begin
  Assert.IsTrue(TSymbolHistoryVcsTool.DetectHistory(TShellPlatformAdapters.VcsAccess(nil), AFolder,
    TServerSettings.Default, mVcs, mError), mError);
  Assert.IsTrue(Supports(mVcs, ITextHistoryVcs, mTexts));
  Assert.IsTrue(mTexts.TextLog(AQuery, Result));
end;

procedure TCoreSymbolHistoryTests.GitTextLogFirstParentShowsMerge;
var
  mGit, mFolder: string;
  mRunner: IAtlasVcsRunner;
  mQuery: TTextHistoryQuery;
  mResult: TTextHistoryResult;
begin
  mGit := TNeededVcsTools.Git('Adapters.VersionControl.SymbolHistory.Tests');
  // Ohne git keine Prüfung (wie oben).
  if mGit = '' then
  begin
    Exit;
  end;
  mRunner := TShellPlatformAdapters.CreateVcsRunner(True, nil);
  mFolder := NewFolder;
  try
    CommitSteps(mRunner, mGit, mFolder);
    Exec(mRunner, mGit, ['checkout', '-q', '-b', 'feat'], mFolder);
    PutUnit(mFolder, 'Dritte', Routine('TFoo.Drei', '3'));
    Commit(mRunner, mGit, mFolder, 'Dritte Unit');
    Exec(mRunner, mGit, ['checkout', '-q', '-'], mFolder);
    Exec(mRunner, mGit, ['merge', '-q', '--no-ff', '-m', 'Merge pull request #7', 'feat'], mFolder);
    mQuery := TextQuery;
    mResult := TextLogOf(mFolder, mQuery);
    Assert.AreEqual('Dritte Unit', mResult.Commits[0].Summary, 'ohne Merges');
    Assert.AreEqual(3, Integer(Length(mResult.Commits)));
    mQuery.FirstParent := True;
    mResult := TextLogOf(mFolder, mQuery);
    Assert.AreEqual('Merge pull request #7', mResult.Commits[0].Summary);
    Assert.AreEqual(1, mResult.Commits[0].Added);
    Assert.AreEqual(3, Integer(Length(mResult.Commits)), 'Commit des Branchs fehlt');
    Assert.AreEqual(5, mResult.Total);
  finally
    RemoveFolder(mFolder);
  end;
end;

procedure TCoreSymbolHistoryTests.GitTextLogNamesShallowClone;
var
  mGit, mFolder, mClone: string;
  mRunner: IAtlasVcsRunner;
  mResult: TTextHistoryResult;
begin
  mGit := TNeededVcsTools.Git('Adapters.VersionControl.SymbolHistory.Tests');
  // Ohne git keine Prüfung (wie oben).
  if mGit = '' then
  begin
    Exit;
  end;
  mRunner := TShellPlatformAdapters.CreateVcsRunner(True, nil);
  mFolder := NewFolder;
  mClone := mFolder + '-flach';
  try
    CommitSteps(mRunner, mGit, mFolder);
    // Mit file:// statt eines Pfads: Einen Klon über den Pfad legt git trotz --depth vollständig an.
    Exec(mRunner, mGit, ['clone', '-q', '--depth', '2',
      'file:///' + mFolder.Replace(PathDelim, '/').TrimLeft(['/']), mClone], mFolder);
    mResult := TextLogOf(mClone, TextQuery);
    Assert.IsTrue(mResult.Shallow);
    Assert.AreEqual(2, mResult.Total);
  finally
    RemoveFolder(mClone);
    RemoveFolder(mFolder);
  end;
end;

procedure TCoreSymbolHistoryTests.GitTextLogReadsAnsiUnits;
var
  mGit, mFolder: string;
  mRunner: IAtlasVcsRunner;
  mResult: TTextHistoryResult;
begin
  mGit := TNeededVcsTools.Git('Adapters.VersionControl.SymbolHistory.Tests');
  // Ohne git keine Prüfung (wie oben).
  if mGit = '' then
  begin
    Exit;
  end;
  mRunner := TShellPlatformAdapters.CreateVcsRunner(True, nil);
  mFolder := NewFolder;
  try
    InitGit(mRunner, mGit, mFolder, 'Atlas Test');
    TFile.WriteAllBytes(TPath.Combine(mFolder, 'Ansi.pas'),
      TBytes.Create($2F, $2F, $20, $E4, $F6, $0A) + TEncoding.UTF8.GetBytes('Ausgabe(1);'#10));
    Commit(mRunner, mGit, mFolder, 'ANSI');
    mResult := TextLogOf(mFolder, TextQuery);
    Assert.AreEqual(1, Integer(Length(mResult.Commits)));
    Assert.AreEqual(1, mResult.Commits[0].Added);
  finally
    RemoveFolder(mFolder);
  end;
end;

/// <summary>Zeilenhistorie von Summiere mit lesbarem Unterschied: ohne Farbcodes, Pfad aus dem Kopf, und der älteste
/// Commit hat die Routine angelegt.</summary>
procedure AssertLineLog(const AVcs: ISymbolHistoryVcs);
var
  mCommits: TArray<TSymbolLineCommit>;
begin
  Assert.IsTrue(AVcs.LineLog('Src/Neu.pas', '', 7, 18, 20, mCommits));
  Assert.AreEqual(2, Integer(Length(mCommits)));
  Assert.AreEqual('Src/Neu.pas', TSymbolCommits.PatchPath(mCommits[0].Patch));
  Assert.IsTrue(TSymbolCommits.IsIntroduction(mCommits[1].Patch));
end;

/// <summary>Neues Repository in AFolder; '' ohne git.</summary>
function NewRepository(const ARunner: IAtlasVcsRunner; out AFolder: string): string;
begin
  AFolder := '';
  Result := TNeededVcsTools.Git('Adapters.VersionControl.SymbolHistory.Tests');
  if Result <> '' then
  begin
    AFolder := NewFolder;
    InitGit(ARunner, Result, AFolder, 'Atlas Test');
  end;
end;

procedure TCoreSymbolHistoryTests.GitTextLogIgnoresUserSettings;
var
  mGit, mFolder, mError: string;
  mRunner: IAtlasVcsRunner;
  mVcs: ISymbolHistoryVcs;
begin
  mRunner := TShellPlatformAdapters.CreateVcsRunner(True, nil);
  mGit := NewRepository(mRunner, mFolder);
  // Ohne git keine Prüfung (wie oben).
  if mGit = '' then
  begin
    Exit;
  end;
  try
    CommitSteps(mRunner, mGit, mFolder);
    Exec(mRunner, mGit, ['config', 'log.follow', 'true'], mFolder);
    Exec(mRunner, mGit, ['config', 'log.showRoot', 'false'], mFolder);
    Exec(mRunner, mGit, ['config', 'diff.noprefix', 'true'], mFolder);
    Exec(mRunner, mGit, ['config', 'diff.renames', 'false'], mFolder);
    Exec(mRunner, mGit, ['config', 'color.ui', 'always'], mFolder);
    Assert.IsTrue(TSymbolHistoryVcsTool.DetectHistory(TShellPlatformAdapters.VcsAccess(nil), mFolder,
      TServerSettings.Default, mVcs, mError), mError);
    AssertTextLog(mVcs);
    AssertLineLog(mVcs);
    Exec(mRunner, mGit, ['config', 'diff.noprefix', 'false'], mFolder);
    Exec(mRunner, mGit, ['config', 'diff.mnemonicPrefix', 'true'], mFolder);
    AssertTextLog(mVcs);
    AssertLineLog(mVcs);
  finally
    mVcs := nil;
    RemoveFolder(mFolder);
  end;
end;

/// <summary>Titel der Treffer in AResult, neueste zuerst, durch „|“ getrennt.</summary>
function Summaries(const AResult: TTextHistoryResult): string;
var
  mTexts: TArray<string>;
  mCommit: TTextHistoryCommit;
begin
  mTexts := nil;
  for mCommit in AResult.Commits do
  begin
    mTexts := mTexts + [mCommit.Summary];
  end;
  Result := string.Join('|', mTexts);
end;

procedure TCoreSymbolHistoryTests.GitTextLogFollowsRename;
var
  mGit, mFolder: string;
  mRunner: IAtlasVcsRunner;
  mQuery: TTextHistoryQuery;
begin
  mRunner := TShellPlatformAdapters.CreateVcsRunner(True, nil);
  mGit := NewRepository(mRunner, mFolder);
  // Ohne git keine Prüfung (wie oben).
  if mGit = '' then
  begin
    Exit;
  end;
  try
    PutUnit(mFolder, 'Alt', Routine('TFoo.Rechne', '0'));
    Commit(mRunner, mGit, mFolder, 'Eingeführt');
    Exec(mRunner, mGit, ['mv', 'Src/Alt.pas', 'Src/Neu.pas'], mFolder);
    Commit(mRunner, mGit, mFolder, 'Umbenannt');
    PutUnit(mFolder, 'Alt', 'Ausgabe(1);'#10);
    Commit(mRunner, mGit, mFolder, 'Fremde Unit');
    PutUnit(mFolder, 'Neu', Routine('TFoo.Rechne', '0') + Routine('TFoo.Zwei', '0'));
    Commit(mRunner, mGit, mFolder, 'Zweite Routine');
    mQuery := TextQuery;
    mQuery.Path := 'Src/Neu.pas';
    Assert.AreEqual('Zweite Routine|Eingeführt', Summaries(TextLogOf(mFolder, mQuery)));
    mQuery.FirstParent := True;
    Assert.AreEqual('Zweite Routine|Eingeführt', Summaries(TextLogOf(mFolder, mQuery)), 'erste Elternlinie');
    mQuery.Path := 'Src/Alt.pas';
    Assert.AreEqual('Fremde Unit', Copy(Summaries(TextLogOf(mFolder, mQuery)), 1, 11));
  finally
    RemoveFolder(mFolder);
  end;
end;

procedure TCoreSymbolHistoryTests.GitTextLogAcceptsOtherCase;
var
  mGit, mFolder: string;
  mRunner: IAtlasVcsRunner;
  mQuery: TTextHistoryQuery;
begin
  mRunner := TShellPlatformAdapters.CreateVcsRunner(True, nil);
  mGit := NewRepository(mRunner, mFolder);
  // Ohne git keine Prüfung (wie oben).
  if mGit = '' then
  begin
    Exit;
  end;
  try
    PutUnit(mFolder, 'Alt', Routine('TFoo.Rechne', '0'));
    Commit(mRunner, mGit, mFolder, 'Eingeführt');
    mQuery := TextQuery;
    mQuery.Path := 'src/ALT.pas';
    Assert.AreEqual('Eingeführt', Summaries(TextLogOf(mFolder, mQuery)));
  finally
    RemoveFolder(mFolder);
  end;
end;

/// <summary>AText mit einem Byte je Zeichen, wie Windows-1252 bei Umlauten.</summary>
function AnsiBytes(const AText: string): TBytes;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AText));
  for mIndex := 1 to Length(AText) do
  begin
    Result[mIndex - 1] := Byte(Ord(AText[mIndex]));
  end;
end;

/// <summary>Hängt die Zeile ALine an Ansi.pas an und speichert sie in ANSI mit CRLF.</summary>
procedure AppendAnsi(const AFolder, ALine: string);
var
  mFileName: string;
  mBytes: TBytes;
begin
  mFileName := TPath.Combine(AFolder, 'Ansi.pas');
  mBytes := nil;
  if TFile.Exists(mFileName) then
  begin
    mBytes := TFile.ReadAllBytes(mFileName);
  end;
  TFile.WriteAllBytes(mFileName, mBytes + AnsiBytes(ALine + #13#10));
end;

/// <summary>Commits über „Änderung“ in Utf8.pas und Ansi.pas; der Titel nennt, was dazukommt.</summary>
procedure CommitUmlauts(const ARunner: IAtlasVcsRunner; const AGit, AFolder: string);
begin
  TFile.WriteAllText(TPath.Combine(AFolder, 'Utf8.pas'), 'Änderung(1);'#10, TEncoding.UTF8);
  Commit(ARunner, AGit, AFolder, 'utf8');
  AppendAnsi(AFolder, 'Änderung(1);');
  Commit(ARunner, AGit, AFolder, 'ansi');
  AppendAnsi(AFolder, 'änderung(2);');
  Commit(ARunner, AGit, AFolder, 'klein');
  AppendAnsi(AFolder, 'Voränderung(3);');
  Commit(ARunner, AGit, AFolder, 'im Wort');
  AppendAnsi(AFolder, 'Änderung(4);');
  TFile.WriteAllText(TPath.Combine(AFolder, 'Utf8.pas'), 'Änderung(1);'#10'Änderung(4);'#10, TEncoding.UTF8);
  Commit(ARunner, AGit, AFolder, 'beide');
  TFile.WriteAllBytes(TPath.Combine(AFolder, 'Ansi.pas'),
    AnsiBytes('Änderung(1);'#13#10'änderung(2);'#13#10'Voränderung(3);'#13#10'Ünderung(4);'#13#10));
  Commit(ARunner, AGit, AFolder, 'ersetzt');
  AppendAnsi(AFolder, 'Ünderung(5);');
  Commit(ARunner, AGit, AFolder, 'fremd');
end;

/// <summary>Titel der Treffer von AText in AFolder; AIgnoreCase: ohne Groß-/Kleinschreibung.</summary>
function UmlautHits(const AFolder, AText: string; AMode: TTextHistoryMode; AIgnoreCase: Boolean): string;
var
  mQuery: TTextHistoryQuery;
begin
  mQuery := TextQuery;
  mQuery.Text := AText;
  mQuery.Mode := AMode;
  mQuery.IgnoreCase := AIgnoreCase;
  Result := Summaries(TextLogOf(AFolder, mQuery));
end;

procedure AssertUmlautHits(const AFolder: string);
var
  mQuery: TTextHistoryQuery;
  mResult: TTextHistoryResult;
begin
  Assert.AreEqual('ersetzt|beide|im Wort|klein|ansi|utf8',
    UmlautHits(AFolder, 'änderung', TTextHistoryMode.Text, True), 'ohne Groß-/Kleinschreibung');
  Assert.AreEqual('klein', UmlautHits(AFolder, 'änderung', TTextHistoryMode.Word, False), 'ganzes Wort');
  Assert.AreEqual('ersetzt|beide|klein|ansi|utf8',
    UmlautHits(AFolder, 'änderung', TTextHistoryMode.Word, True), 'ganzes Wort ohne Groß-/Kleinschreibung');
  Assert.AreEqual('ersetzt|beide', UmlautHits(AFolder, '^[ÄÖ]nder\w+\(4\);$', TTextHistoryMode.Regex, False));
  Assert.AreEqual('im Wort', UmlautHits(AFolder, 'Vor.nd|ö', TTextHistoryMode.Regex, False), 'Punkt für den Umlaut');
  mQuery := TextQuery;
  mQuery.Text := 'Änderung';
  mResult := TextLogOf(AFolder, mQuery);
  Assert.AreEqual('ersetzt|beide|ansi|utf8', Summaries(mResult));
  Assert.IsFalse(mResult.AnsiMissed);
  Assert.AreEqual(1, mResult.Commits[0].Removed);
  Assert.AreEqual(0, mResult.Commits[0].Added);
  Assert.AreEqual(2, Integer(Length(mResult.Commits[1].Files)), 'beide Kodierungen in einem Commit');
  Assert.AreEqual(2, mResult.Commits[1].Added);
  mQuery.Path := 'Ansi.pas';
  Assert.AreEqual('ersetzt|beide|ansi', Summaries(TextLogOf(AFolder, mQuery)), 'nur eine Datei');
end;

procedure TCoreSymbolHistoryTests.GitTextLogFindsUmlautsInEveryEncoding;
var
  mGit, mFolder: string;
  mRunner: IAtlasVcsRunner;
begin
  mRunner := TShellPlatformAdapters.CreateVcsRunner(True, nil);
  mGit := NewRepository(mRunner, mFolder);
  // Ohne git keine Prüfung (wie oben).
  if mGit = '' then
  begin
    Exit;
  end;
  try
    Exec(mRunner, mGit, ['config', 'core.autocrlf', 'false'], mFolder);
    CommitUmlauts(mRunner, mGit, mFolder);
    AssertUmlautHits(mFolder);
    TFile.WriteAllBytes(TPath.Combine(mFolder, 'Lib.dcu'),
      TBytes.Create(0, 1, 2) + TEncoding.UTF8.GetBytes('Änderung') + TBytes.Create(0));
    Commit(mRunner, mGit, mFolder, 'binär');
    Assert.AreEqual('binär|ersetzt|beide|ansi|utf8',
      UmlautHits(mFolder, 'Änderung', TTextHistoryMode.Text, False), 'der erste Aufruf bleibt');
  finally
    RemoveFolder(mFolder);
  end;
end;

/// <summary>Titel der Treffer des regulären Ausdrucks APattern in AFolder.</summary>
function RegexHits(const AFolder, APattern: string): string;
var
  mQuery: TTextHistoryQuery;
begin
  mQuery := TextQuery;
  mQuery.Mode := TTextHistoryMode.Regex;
  mQuery.Text := APattern;
  Result := Summaries(TextLogOf(AFolder, mQuery));
end;

procedure TCoreSymbolHistoryTests.GitTextLogTranslatesRegex;
var
  mGit, mFolder: string;
  mRunner: IAtlasVcsRunner;
begin
  mRunner := TShellPlatformAdapters.CreateVcsRunner(True, nil);
  mGit := NewRepository(mRunner, mFolder);
  // Ohne git keine Prüfung (wie oben).
  if mGit = '' then
  begin
    Exit;
  end;
  try
    TFile.WriteAllText(TPath.Combine(mFolder, 'A.pas'), 'unit A;'#13#10'{$IFDEF X}'#13#10'Queue(42);'#13#10);
    Commit(mRunner, mGit, mFolder, 'CRLF');
    Assert.AreEqual('CRLF', RegexHits(mFolder, 'Queue\(\d+\);$'), 'Ziffern und Zeilenende');
    Assert.AreEqual('CRLF', RegexHits(mFolder, '{\$IFDEF'), 'geschweifte Klammer als Zeichen');
    Assert.AreEqual('CRLF', RegexHits(mFolder, '^(?:Queue|Synchronize)\b.*?;'), 'Gruppe und genügsam');
    Assert.AreEqual('', RegexHits(mFolder, 'Queue\(\d\);'), 'zwei Ziffern sind nicht eine');
  finally
    RemoveFolder(mFolder);
  end;
end;

procedure TCoreSymbolHistoryTests.GitTextLogOfEmptyRepository;
var
  mFolder: string;
  mResult: TTextHistoryResult;
begin
  // Ohne git keine Prüfung (wie oben).
  if NewRepository(TShellPlatformAdapters.CreateVcsRunner(True, nil), mFolder) = '' then
  begin
    Exit;
  end;
  try
    mResult := TextLogOf(mFolder, TextQuery);
    Assert.AreEqual(0, mResult.Total);
    Assert.AreEqual<TTextHistoryStop>(TTextHistoryStop.None, mResult.Stop);
  finally
    RemoveFolder(mFolder);
  end;
end;

procedure TCoreSymbolHistoryTests.GitTextLogTellsGitError;
var
  mGit, mFolder, mError: string;
  mRunner: IAtlasVcsRunner;
  mVcs: ISymbolHistoryVcs;
  mTexts: ITextHistoryVcs;
  mQuery: TTextHistoryQuery;
  mResult: TTextHistoryResult;
begin
  mRunner := TShellPlatformAdapters.CreateVcsRunner(True, nil);
  mGit := NewRepository(mRunner, mFolder);
  // Ohne git keine Prüfung (wie oben).
  if mGit = '' then
  begin
    Exit;
  end;
  try
    PutUnit(mFolder, 'Alt', 'Ausgabe(1);'#10);
    Commit(mRunner, mGit, mFolder, 'Eingeführt');
    Assert.IsTrue(TSymbolHistoryVcsTool.DetectHistory(TShellPlatformAdapters.VcsAccess(nil), mFolder,
      TServerSettings.Default, mVcs, mError), mError);
    Assert.IsTrue(Supports(mVcs, ITextHistoryVcs, mTexts));
    mQuery := TextQuery;
    mQuery.Start := 'f00df00df00df00df00df00df00df00df00df00d';
    Assert.IsFalse(mTexts.TextLog(mQuery, mResult));
    Assert.IsTrue(mResult.Error.StartsWith('fatal: '), mResult.Error);
  finally
    mTexts := nil;
    mVcs := nil;
    RemoveFolder(mFolder);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TCoreSymbolHistoryTests);

end.
