unit Core.ChangedLines.Tests;

// Tests für die geänderten Zeilen eines Arbeitsbereichs (#2405): welche Basis wie an TVcsChanges.Load geht (Abzweig,
// nicht Übertragenes, letzte N Tage; SVN kennt keinen Abzweig), welcher Hauptzweig gilt, welche Arbeitskopie die
// Anfrage meint, welche Dateien in die Antwort kommen und wie die Tage begrenzt werden. Ein nachgestelltes TVcsChanges
// ersetzt git und svn; die Aufrufe von git bzw. svn prüft Core.VersionControlChanges.Tests.
// Texte des Editors: Die Bereiche passen zum ungespeicherten Text jeder offenen Datei, auch umbenannt, neu, ignoriert,
// mit anderen Zeilenenden und nach dem Speichern; der geladene Stand gilt für Anfragen, seit denen sich nur Text
// geändert hat (mit echtem git; fehlt es, endet der Test ohne Prüfung).

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Checks.Contract.Changes,
  Atlas.Common.History.ChangedFiles,
  Core.ChangedLines.Report,
  Atlas.Tests.VcsChangesFake,
  Core.ChangedLines;

type
  [TestFixture]
  TCoreChangedLinesTests = class
  public
    [Test]
    procedure UncommittedComparesWithHead;
    [Test]
    procedure BranchUsesMergeBaseWithMainAndUncommitted;
    /// <summary>Ein eigener Zweig ersetzt main (#2053).</summary>
    [Test]
    procedure BranchUsesTheRequestedRef;
    /// <summary>Ist der Abzweig der letzte übertragene Stand, sagt die Antwort es; bei anderen Basen nie (#2053).
    /// </summary>
    [Test]
    procedure BranchWithoutOwnCommitsIsNamed;
    /// <summary>Ohne main gilt master; der von origin geht vor.</summary>
    [Test]
    procedure BranchFindsTheMainBranch;
    /// <summary>Der Hauptzweig aus vcs.projects geht vor; fehlt er in dieser Arbeitskopie, gelten die üblichen.
    /// </summary>
    [Test]
    procedure BranchPrefersTheConfiguredMainBranch;
    /// <summary>Ein Submodul unter dem Projektordner ist eine eigene Arbeitskopie.</summary>
    [Test]
    procedure FileOfASubmoduleUsesItsOwnWorkingCopy;
    /// <summary>Die Zeile von vcs.projects zum Ordner der Datei, sonst die zum Arbeitsordner.</summary>
    [Test]
    procedure MainBranchFollowsTheFolderOfTheFile;
    /// <summary>vcs.mainBranch der Teamdatei .atlas geht vcs.projects vor, wie im Plugin.</summary>
    [Test]
    procedure MainBranchOfTheTeamFileWins;
    /// <summary>Vor dem ersten Commit hat HEAD kein Ziel: Verglichen wird mit dem leeren Baum, alles ist neu.</summary>
    [Test]
    procedure WithoutCommitEverythingIsNew;
    [Test]
    procedure BranchWithoutUncommitted;
    [Test]
    procedure DaysUseTheCommitBeforeTheDay;
    [Test]
    procedure SvnUncommittedComparesWithBase;
    [Test]
    procedure SvnHasNoBranchSoUncommittedApplies;
    [Test]
    procedure SvnDaysUseTheDateRevision;
    [Test]
    procedure OnlySourcesAreReported;
    [Test]
    procedure DaysAreLimited;
    [Test]
    procedure AnswerNamesRepositoryAndSystem;
  end;

  /// <summary>Geänderte Zeilen im Text des Editors.</summary>
  [TestFixture]
  TCoreChangedEditorTests = class
  private
    FFolder: string;
    FChanges: TVcsChangesFake;
    FState: TCoreChangedState;
    /// <summary>Voller Pfad der Datei AName des Testordners.</summary>
    function Path(const AName: string): string;
    /// <summary>Schreibt AText in die Datei AName.</summary>
    procedure Save(const AName, AText: string);
    /// <summary>Text AText der Datei AName im Editor.</summary>
    function Open(const AName, AText: string): TChangesCheckText;
    /// <summary>Lädt den Stand einmal und beantwortet eine Anfrage mit den offenen Texten AOpen.</summary>
    function Answer(const AOpen: TArray<TChangesCheckText>): TChangedLinesAnswer;
    /// <summary>Bereiche von AName in AAnswer wie "3-4 7-7"; "-" ohne Eintrag.</summary>
    function Spans(const AAnswer: TChangedLinesAnswer; const AName: string): string;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    /// <summary>Zeilen 10 bis 12 sind übertragen; 20 ungespeicherte Zeilen darüber verschieben sie.</summary>
    [Test]
    procedure UnsavedLinesMoveTheSpans;
    /// <summary>Jede offene Datei zählt, auch eine, die es ohne den ungespeicherten Text nicht in die Antwort schafft.
    /// </summary>
    [Test]
    procedure EveryOpenFileCounts;
    [Test]
    procedure SavedTextKeepsTheAnswerOfGit;
    /// <summary>Zeilenenden und BOM sind keine Änderung.</summary>
    [Test]
    procedure LineEndingsAreNoChange;
    /// <summary>Neue Dateien sind ganz neu, ignorierte und Dateien einer anderen Arbeitskopie zählen nicht.</summary>
    [Test]
    procedure FilesWithoutBaseText;
    [Test]
    procedure RenamedFileComparesWithTheOldName;
    /// <summary>Zwischen zwei Anfragen gespeichert: Der geladene Stand kennt die neuen Zeilen nicht.</summary>
    [Test]
    procedure SavedMeanwhileStaysNew;
    [Test]
    procedure WithoutUncommittedTheEditorDoesNotCount;
    /// <summary>Hat sich nur Text geändert, startet git nicht noch einmal für die ganze Arbeitskopie.</summary>
    [Test]
    procedure OnlyTextsReuseTheLoadedState;
    /// <summary>Wird eine überholte Anfrage später fertig, bleibt der Stand der neueren.</summary>
    [Test]
    procedure OlderRequestDoesNotReplaceTheState;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Math,
  Atlas.Common.Configuration.Contract,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Tests.VcsTools,
  Atlas.Tests.TempFolder,
  Core.ChangesCheck.Buffers,
  Core.VersionControl.TestSupport,
  Core.VersionControlChanges,
  Shell.Composition.Platform;

const
  cNow = 46000.5;

function Span(AFirst, ALast: Integer): TLineSpan;
begin
  Result.First := AFirst;
  Result.Last := ALast;
end;

/// <summary>Nachgestellte Änderungen von Git bzw. SVN (ASvn): zwei Quelltexte und eine Dokumentation.</summary>
function StubChanges(ASvn: Boolean): TVcsChangesFake;
var
  mLines: TArray<TChangedLines>;
  mFile: TChangedLines;
begin
  mLines := nil;
  mFile := Default(TChangedLines);
  mFile.Path := 'Src/A.pas';
  mFile.Spans := TArray<TLineSpan>.Create(Span(3, 4));
  mLines := mLines + [mFile];
  mFile.Path := 'Doku/Lies.md';
  mLines := mLines + [mFile];
  mFile.Path := 'Neu.pas';
  mLines := mLines + [mFile];
  Result := TVcsChangesFake.Create(ASvn);
  Result.SetChanges('C:\Repo', nil, mLines);
end;

function Query(ABase: TChangedBase; ADays: Integer; AUncommitted: Boolean): TCoreChangedQuery;
begin
  Result := Default(TCoreChangedQuery);
  Result.Base := ABase;
  Result.Days := ADays;
  Result.IncludeUncommitted := AUncommitted;
end;

{ TCoreChangedLinesTests }

procedure TCoreChangedLinesTests.UncommittedComparesWithHead;
var
  mChanges: TVcsChangesFake;
  mAnswer: TChangedLinesAnswer;
begin
  mChanges := StubChanges(False);
  try
    mAnswer := TCoreChangedLines.Determine(mChanges, Query(TChangedBase.Uncommitted, 0, False), cNow);
    // Nicht Übertragenes gehört bei dieser Basis immer dazu, auch wenn die Anfrage es nicht verlangt.
    Assert.AreEqual('HEAD', mChanges.LoadedRef);
    Assert.IsFalse(mChanges.LoadedMergeBase);
    Assert.IsTrue(mChanges.LoadedUncommitted);
    Assert.IsTrue(mChanges.LoadedLines);
    Assert.IsTrue(TChangedBase.Uncommitted = mAnswer.Base);
    Assert.IsFalse(mAnswer.Substituted);
    Assert.AreEqual('HEAD', mAnswer.Ref);
  finally
    mChanges.Free;
  end;
end;

procedure TCoreChangedLinesTests.BranchUsesMergeBaseWithMainAndUncommitted;
var
  mChanges: TVcsChangesFake;
  mAnswer: TChangedLinesAnswer;
begin
  mChanges := StubChanges(False);
  try
    mAnswer := TCoreChangedLines.Determine(mChanges, Query(TChangedBase.Branch, 0, True), cNow);
    Assert.AreEqual('main', mChanges.LoadedRef);
    Assert.IsTrue(mChanges.LoadedMergeBase);
    Assert.IsFalse(mChanges.LoadedDefaultBase);
    Assert.IsTrue(mChanges.LoadedUncommitted);
    Assert.IsTrue(TChangedBase.Branch = mAnswer.Base);
    Assert.AreEqual('main', mAnswer.Ref);
  finally
    mChanges.Free;
  end;
end;

procedure TCoreChangedLinesTests.BranchUsesTheRequestedRef;
var
  mChanges: TVcsChangesFake;
  mQuery: TCoreChangedQuery;
  mAnswer: TChangedLinesAnswer;
begin
  mQuery := Query(TChangedBase.Branch, 0, True);
  mQuery.Ref := 'develop';
  mChanges := TVcsChangesFake.Create(False);
  try
    mAnswer := TCoreChangedLines.Determine(mChanges, mQuery, cNow);
    Assert.AreEqual('develop', mChanges.LoadedRef);
    Assert.IsTrue(mChanges.LoadedMergeBase);
    Assert.AreEqual('develop', mAnswer.Ref);
  finally
    mChanges.Free;
  end;
end;

/// <summary>Zweig, mit dem verglichen wird, wenn es ABranches gibt und AMain eingestellt ist; Load und Antwort nennen
/// denselben.</summary>
function ComparedBranch(const ABranches: TArray<string>; const AMain: string): string;
var
  mChanges: TVcsChangesFake;
  mQuery: TCoreChangedQuery;
begin
  mQuery := Query(TChangedBase.Branch, 0, True);
  mQuery.MainBranch := AMain;
  mChanges := StubChanges(False);
  try
    mChanges.Branches := ABranches;
    Result := TCoreChangedLines.Determine(mChanges, mQuery, cNow).Ref;
    Assert.AreEqual(Result, mChanges.LoadedRef);
  finally
    mChanges.Free;
  end;
end;

procedure TCoreChangedLinesTests.BranchFindsTheMainBranch;
begin
  Assert.AreEqual('master', ComparedBranch(['master'], ''));
  Assert.AreEqual('origin/main', ComparedBranch(['origin/main', 'main'], ''));
  Assert.AreEqual('main', ComparedBranch(['origin/master', 'main'], ''));
  Assert.AreEqual('main', ComparedBranch(nil, ''), 'ohne Hauptzweig nennt git den Grund');
end;

procedure TCoreChangedLinesTests.BranchPrefersTheConfiguredMainBranch;
begin
  Assert.AreEqual('origin/develop', ComparedBranch(['origin/develop', 'main'], 'develop'));
  Assert.AreEqual('main', ComparedBranch(['main'], 'develop'));
  Assert.AreEqual('develop', ComparedBranch(nil, 'develop'));
end;

procedure TCoreChangedLinesTests.FileOfASubmoduleUsesItsOwnWorkingCopy;
var
  mProject, mLib, mLoose: string;
begin
  mProject := TPath.Combine(TPath.GetTempPath, 'Atlas-ChangedLines-' + IntToStr(Random(MaxInt)));
  mLib := TPath.Combine(mProject, 'Lib');
  mLoose := TPath.Combine(TPath.GetTempPath, 'Ohne.pas');
  try
    ForceDirectories(TPath.Combine(mProject, '.git'));
    ForceDirectories(TPath.Combine(mLib, 'Source'));
    TFile.WriteAllText(TPath.Combine(mLib, '.git'), 'gitdir: ../.git/modules/Lib');
    Assert.AreEqual(mLib, TCoreChangedLines.WorkingDirOf(TPath.Combine(TPath.Combine(mLib, 'Source'), 'A.pas'),
      mProject, 'auto'));
    Assert.AreEqual(mProject, TCoreChangedLines.WorkingDirOf(TPath.Combine(mProject, 'B.pas'), 'anderer', 'auto'));
    Assert.AreEqual('anderer', TCoreChangedLines.WorkingDirOf(mLoose, 'anderer', 'auto'), 'ohne Arbeitskopie');
    Assert.AreEqual('anderer', TCoreChangedLines.WorkingDirOf('', 'anderer', 'auto'), 'ohne Datei');
  finally
    TDirectory.Delete(mProject, True);
  end;
end;

/// <summary>APath mit dem Trenner des Systems, wie ihn eine URI ergibt.</summary>
function NativePath(const APath: string): string;
begin
  Result := StringReplace(APath, '/', PathDelim, [rfReplaceAll]);
end;

procedure TCoreChangedLinesTests.MainBranchFollowsTheFolderOfTheFile;
const
  cRows = '[{"match": "C:\\Projekte\\Kasse", "mainBranch": "develop"}]';
begin
  Assert.AreEqual('develop', TCoreChangedLines.MainBranchOf(cRows, NativePath('C:/Projekte/Kasse/Src/A.pas'), ''));
  Assert.AreEqual('develop', TCoreChangedLines.MainBranchOf(cRows, NativePath('C:/Projekte/Allgemein/A.pas'),
    'C:\Projekte'));
  Assert.AreEqual('', TCoreChangedLines.MainBranchOf(cRows, NativePath('C:/Lager/A.pas'), 'C:\Lager'));
end;

procedure TCoreChangedLinesTests.MainBranchOfTheTeamFileWins;
var
  mRoot, mSource: string;
begin
  mRoot := TPath.Combine(TPath.GetTempPath, 'Atlas-ChangedLines-' + IntToStr(Random(MaxInt)));
  mSource := TPath.Combine(mRoot, 'Src');
  try
    ForceDirectories(TPath.Combine(mRoot, '.git'));
    ForceDirectories(mSource);
    TFile.WriteAllText(TPath.Combine(mRoot, '.atlas'), '{"vcs": {"mainBranch": "develop"}}');
    Assert.AreEqual('develop', TCoreChangedLines.MainBranchOf('[]', TPath.Combine(mSource, 'A.pas'), mRoot));
    Assert.AreEqual('develop', TCoreChangedLines.MainBranchOf('[]', '', mRoot), 'ohne Datei');
  finally
    TDirectory.Delete(mRoot, True);
  end;
end;

procedure TCoreChangedLinesTests.WithoutCommitEverythingIsNew;
var
  mChanges: TVcsChangesFake;
begin
  mChanges := StubChanges(False);
  try
    mChanges.Unborn := True;
    Assert.AreEqual('HEAD', TCoreChangedLines.Determine(mChanges, Query(TChangedBase.Uncommitted, 0, True),
      cNow).Ref);
    Assert.AreEqual(TGitChanges.cEmptyTree, mChanges.LoadedRef);
  finally
    mChanges.Free;
  end;
end;

procedure TCoreChangedLinesTests.BranchWithoutOwnCommitsIsNamed;
var
  mChanges: TVcsChangesFake;
begin
  mChanges := TVcsChangesFake.Create(False);
  try
    Assert.IsFalse(TCoreChangedLines.Determine(mChanges, Query(TChangedBase.Branch, 0, True), cNow).AtHead);
    mChanges.AtHead := True;
    Assert.IsTrue(TCoreChangedLines.Determine(mChanges, Query(TChangedBase.Branch, 0, True), cNow).AtHead);
    Assert.IsFalse(TCoreChangedLines.Determine(mChanges, Query(TChangedBase.Uncommitted, 0, True), cNow).AtHead);
  finally
    mChanges.Free;
  end;
end;

procedure TCoreChangedLinesTests.BranchWithoutUncommitted;
var
  mChanges: TVcsChangesFake;
begin
  mChanges := StubChanges(False);
  try
    TCoreChangedLines.Determine(mChanges, Query(TChangedBase.Branch, 0, False), cNow);
    Assert.IsFalse(mChanges.LoadedUncommitted);
  finally
    mChanges.Free;
  end;
end;

procedure TCoreChangedLinesTests.DaysUseTheCommitBeforeTheDay;
var
  mChanges: TVcsChangesFake;
  mAnswer: TChangedLinesAnswer;
begin
  mChanges := StubChanges(False);
  try
    mAnswer := TCoreChangedLines.Determine(mChanges, Query(TChangedBase.Days, 14, True), cNow);
    Assert.AreEqual(14, mChanges.BeforeDays);
    Assert.IsTrue(SameValue(cNow, mChanges.BeforeNow));
    Assert.AreEqual('vor14', mChanges.LoadedRef);
    // Kein Abzweig: Der Stand vor 14 Tagen ist selbst die Basis.
    Assert.IsFalse(mChanges.LoadedMergeBase);
    Assert.IsTrue(mChanges.LoadedUncommitted);
    Assert.AreEqual(14, mAnswer.Days);
    Assert.AreEqual('vor14', mAnswer.Ref);
  finally
    mChanges.Free;
  end;
end;

procedure TCoreChangedLinesTests.SvnUncommittedComparesWithBase;
var
  mChanges: TVcsChangesFake;
  mAnswer: TChangedLinesAnswer;
begin
  mChanges := StubChanges(True);
  try
    mAnswer := TCoreChangedLines.Determine(mChanges, Query(TChangedBase.Uncommitted, 0, True), cNow);
    Assert.AreEqual('BASE', mChanges.LoadedRef);
    // SVN liest die geänderten Dateien aus svn status (Vorgabebasis).
    Assert.IsTrue(mChanges.LoadedDefaultBase);
    Assert.AreEqual('SVN', mAnswer.Vcs);
    Assert.IsFalse(mAnswer.Substituted);
  finally
    mChanges.Free;
  end;
end;

procedure TCoreChangedLinesTests.SvnHasNoBranchSoUncommittedApplies;
var
  mChanges: TVcsChangesFake;
  mAnswer: TChangedLinesAnswer;
begin
  mChanges := StubChanges(True);
  try
    mAnswer := TCoreChangedLines.Determine(mChanges, Query(TChangedBase.Branch, 0, True), cNow);
    Assert.AreEqual('BASE', mChanges.LoadedRef);
    Assert.IsFalse(mChanges.LoadedMergeBase);
    Assert.IsTrue(mAnswer.Substituted);
    Assert.IsTrue(TChangedBase.Uncommitted = mAnswer.Base);
  finally
    mChanges.Free;
  end;
end;

procedure TCoreChangedLinesTests.SvnDaysUseTheDateRevision;
var
  mChanges: TVcsChangesFake;
  mAnswer: TChangedLinesAnswer;
begin
  mChanges := StubChanges(True);
  try
    mAnswer := TCoreChangedLines.Determine(mChanges, Query(TChangedBase.Days, 30, True), cNow);
    Assert.AreEqual('vor30', mChanges.LoadedRef);
    Assert.IsFalse(mChanges.LoadedDefaultBase);
    Assert.IsFalse(mAnswer.Substituted);
  finally
    mChanges.Free;
  end;
end;

procedure TCoreChangedLinesTests.OnlySourcesAreReported;
var
  mChanges: TVcsChangesFake;
  mAnswer: TChangedLinesAnswer;
begin
  mChanges := StubChanges(False);
  try
    mAnswer := TCoreChangedLines.Determine(mChanges, Query(TChangedBase.Branch, 0, True), cNow);
    Assert.AreEqual(2, Integer(Length(mAnswer.Files)));
    Assert.AreEqual('Src/A.pas', mAnswer.Files[0].Path);
    Assert.AreEqual('Neu.pas', mAnswer.Files[1].Path);
    Assert.AreEqual(3, mAnswer.Files[0].Spans[0].First);
  finally
    mChanges.Free;
  end;
end;

procedure TCoreChangedLinesTests.DaysAreLimited;
var
  mChanges: TVcsChangesFake;
begin
  mChanges := StubChanges(False);
  try
    TCoreChangedLines.Determine(mChanges, Query(TChangedBase.Days, 0, True), cNow);
    Assert.AreEqual(1, mChanges.BeforeDays);
    TCoreChangedLines.Determine(mChanges, Query(TChangedBase.Days, 9999, True), cNow);
    Assert.AreEqual(365, mChanges.BeforeDays);
  finally
    mChanges.Free;
  end;
end;

procedure TCoreChangedLinesTests.AnswerNamesRepositoryAndSystem;
var
  mChanges: TVcsChangesFake;
  mAnswer: TChangedLinesAnswer;
begin
  mChanges := StubChanges(False);
  try
    mAnswer := TCoreChangedLines.Determine(mChanges, Query(TChangedBase.Uncommitted, 0, True), cNow);
    Assert.AreEqual('Git', mAnswer.Vcs);
    Assert.AreEqual('C:\Repo', mAnswer.RepoRoot);
  finally
    mChanges.Free;
  end;
end;

{ TCoreChangedEditorTests }

/// <summary>Zeilen AFirst bis ALast eines Quelltexts, jede mit ihrer Nummer, mit LF getrennt.</summary>
function Numbered(AFirst, ALast: Integer; const APrefix: string = 'z'): string;
var
  mLine: Integer;
begin
  Result := '';
  for mLine := AFirst to ALast do
  begin
    Result := Result + APrefix + IntToStr(mLine) + #10;
  end;
end;

procedure TCoreChangedEditorTests.SetUp;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-changed-editor-' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(FFolder);
  FChanges := TVcsChangesFake.Create(False);
end;

procedure TCoreChangedEditorTests.TearDown;
begin
  if FState = nil then
  begin
    FChanges.Free;
  end;
  FChanges := nil;
  FreeAndNil(FState);
  RemoveFolder(FFolder);
  FFolder := '';
end;

function TCoreChangedEditorTests.Path(const AName: string): string;
begin
  Result := FFolder + PathDelim + StringReplace(AName, '/', PathDelim, [rfReplaceAll]);
end;

procedure TCoreChangedEditorTests.Save(const AName, AText: string);
begin
  ForceDirectories(ExtractFileDir(Path(AName)));
  TFile.WriteAllText(Path(AName), AText, TEncoding.UTF8);
end;

function TCoreChangedEditorTests.Open(const AName, AText: string): TChangesCheckText;
begin
  Result := Default(TChangesCheckText);
  Result.FileName := Path(AName);
  Result.Text := AText;
end;

function TCoreChangedEditorTests.Answer(const AOpen: TArray<TChangesCheckText>): TChangedLinesAnswer;
var
  mBuffers: TChangesBuffers;
  mQuery: TCoreChangedQuery;
begin
  if FState = nil then
  begin
    mQuery := Query(TChangedBase.Branch, 0, True);
    mQuery.WorkingDir := FFolder;
    mQuery.Provider := 'auto';
    FState := TCoreChangedState.Create(FChanges, mQuery, cNow);
  end;
  mBuffers := TChangesBuffers.Create(nil, AOpen, nil);
  try
    Result := FState.Answer(mBuffers);
  finally
    mBuffers.Free;
  end;
end;

function TCoreChangedEditorTests.Spans(const AAnswer: TChangedLinesAnswer; const AName: string): string;
var
  mFile: TChangedLines;
  mSpan: TLineSpan;
begin
  Result := '-';
  for mFile in AAnswer.Files do
  begin
    if mFile.Path = AName then
    begin
      Result := '';
      for mSpan in mFile.Spans do
      begin
        Result := Trim(Result + Format(' %d-%d', [mSpan.First, mSpan.Last]));
      end;
    end;
  end;
end;

/// <summary>Eintrag für die Datei APath mit den geänderten Zeilen AFirst bis ALast.</summary>
function Changed(const APath: string; AFirst, ALast: Integer): TChangedLines;
begin
  Result := Default(TChangedLines);
  Result.Path := APath;
  Result.Spans := TArray<TLineSpan>.Create(Span(AFirst, ALast));
end;

procedure TCoreChangedEditorTests.UnsavedLinesMoveTheSpans;
var
  mSaved: string;
begin
  mSaved := Numbered(1, 10) + Numbered(11, 13, 'neu') + Numbered(14, 30);
  Save('A.pas', mSaved);
  FChanges.SetChanges(FFolder, nil, [Changed('A.pas', 10, 12)]);
  FChanges.AddBase(Path('A.pas'), Numbered(1, 30));
  Assert.AreEqual('10-12', Spans(Answer([Open('A.pas', mSaved)]), 'A.pas'), 'gespeichert');
  Assert.AreEqual('0-19 30-32', Spans(Answer([Open('A.pas', Numbered(1, 20, 'oben') + mSaved)]), 'A.pas'));
end;

procedure TCoreChangedEditorTests.EveryOpenFileCounts;
var
  mAnswer: TChangedLinesAnswer;
begin
  Save('Src/A.pas', Numbered(1, 5));
  Save('Src/B.pas', Numbered(1, 5));
  FChanges.SetChanges(FFolder, nil, nil);
  FChanges.AddBase(Path('Src/A.pas'), Numbered(1, 5));
  FChanges.AddBase(Path('Src/B.pas'), Numbered(1, 5));
  mAnswer := Answer([Open('Src/A.pas', Numbered(1, 5) + 'a'), Open('Src/B.pas', 'b'#10 + Numbered(1, 5)),
    Open('Src/Lies.md', 'c')]);
  Assert.AreEqual('5-5', Spans(mAnswer, 'Src/A.pas'));
  Assert.AreEqual('0-0', Spans(mAnswer, 'Src/B.pas'));
  Assert.AreEqual(2, Integer(Length(mAnswer.Files)));
  // Zurück auf den gespeicherten Text: keine Änderung mehr.
  Assert.AreEqual('-', Spans(Answer([Open('Src/A.pas', Numbered(1, 5))]), 'Src/A.pas'));
end;

procedure TCoreChangedEditorTests.SavedTextKeepsTheAnswerOfGit;
var
  mAnswer: TChangedLinesAnswer;
begin
  Save('A.pas', Numbered(1, 5));
  FChanges.SetChanges(FFolder, nil, [Changed('A.pas', 2, 2), Changed('B.pas', 7, 9)]);
  mAnswer := Answer([Open('A.pas', Numbered(1, 5))]);
  Assert.AreEqual('2-2', Spans(mAnswer, 'A.pas'));
  Assert.AreEqual('7-9', Spans(mAnswer, 'B.pas'), 'nicht offen');
end;

procedure TCoreChangedEditorTests.LineEndingsAreNoChange;
var
  mEditor: string;
begin
  // Auf der Platte und im Editor CRLF, in der Ablage LF.
  mEditor := StringReplace(Numbered(1, 5, 'Größe'), #10, #13#10, [rfReplaceAll]);
  Save('A.pas', mEditor);
  FChanges.SetChanges(FFolder, nil, nil);
  FChanges.AddBase(Path('A.pas'), Numbered(1, 5, 'Größe'));
  Assert.AreEqual('5-5', Spans(Answer([Open('A.pas', mEditor + 'neu'#13#10)]), 'A.pas'));
end;

procedure TCoreChangedEditorTests.FilesWithoutBaseText;
var
  mAnswer: TChangedLinesAnswer;
begin
  Save('Neu.pas', Numbered(1, 3));
  Save('Ignoriert.pas', Numbered(1, 3));
  Save('Lib/C.pas', Numbered(1, 3));
  TFile.WriteAllText(Path('Lib/.git'), 'gitdir: ../.git/modules/Lib');
  FChanges.SetChanges(FFolder, nil, [Changed('Neu.pas', 0, 2)]);
  FChanges.AddFile(TChangedFileKind.Added, Path('Neu.pas'));
  FChanges.AddBase(Path('Lib/C.pas'), Numbered(1, 3));
  mAnswer := Answer([Open('Neu.pas', Numbered(1, 9)), Open('Ignoriert.pas', Numbered(1, 9)),
    Open('Lib/C.pas', Numbered(1, 9))]);
  Assert.AreEqual('0-' + IntToStr(MaxInt), Spans(mAnswer, 'Neu.pas'));
  Assert.AreEqual('-', Spans(mAnswer, 'Ignoriert.pas'));
  Assert.AreEqual('-', Spans(mAnswer, 'Lib/C.pas'), 'eigene Arbeitskopie darunter');
end;

procedure TCoreChangedEditorTests.RenamedFileComparesWithTheOldName;
begin
  Save('Neu.pas', Numbered(1, 5));
  FChanges.SetChanges(FFolder, nil, nil);
  FChanges.AddFile(TChangedFileKind.Moved, Path('Neu.pas'), Path('Alt.pas'));
  FChanges.AddBase(Path('Alt.pas'), Numbered(1, 5));
  Assert.AreEqual('5-5', Spans(Answer([Open('Neu.pas', Numbered(1, 6))]), 'Neu.pas'));
end;

procedure TCoreChangedEditorTests.SavedMeanwhileStaysNew;
var
  mText: string;
begin
  mText := Numbered(1, 5) + 'neu'#10;
  Save('A.pas', Numbered(1, 5));
  FChanges.SetChanges(FFolder, nil, nil);
  FChanges.AddBase(Path('A.pas'), Numbered(1, 5));
  Assert.AreEqual('5-5', Spans(Answer([Open('A.pas', mText)]), 'A.pas'));
  Save('A.pas', mText);
  Assert.AreEqual('5-5', Spans(Answer([Open('A.pas', mText)]), 'A.pas'), 'offen');
  Assert.AreEqual('5-5', Spans(Answer(nil), 'A.pas'), 'geschlossen');
end;

procedure TCoreChangedEditorTests.WithoutUncommittedTheEditorDoesNotCount;
var
  mBuffers: TChangesBuffers;
begin
  Save('A.pas', Numbered(1, 5));
  FChanges.SetChanges(FFolder, nil, [Changed('A.pas', 2, 2)]);
  FChanges.AddBase(Path('A.pas'), Numbered(1, 5));
  FState := TCoreChangedState.Create(FChanges, Query(TChangedBase.Branch, 0, False), cNow);
  mBuffers := TChangesBuffers.Create(nil, [Open('A.pas', Numbered(1, 9))], nil);
  try
    Assert.AreEqual('2-2', Spans(FState.Answer(mBuffers), 'A.pas'));
  finally
    mBuffers.Free;
  end;
end;

procedure TCoreChangedEditorTests.OnlyTextsReuseTheLoadedState;
var
  mGit: string;
  mRunner: IAtlasVcsRunner;
  mMemory: ICoreChangedMemory;
  mAccess: TCoreVcsAccess;
  mQuery: TCoreChangedQuery;
  mStarts, mLoaded: Integer;

  function Asked(AOnlyTexts: Boolean; const AText: string): string;
  begin
    mQuery.OnlyTexts := AOnlyTexts;
    Result := Spans(TCoreChangedLines.RunWithEditor(mAccess, TServerSettings.Default, mQuery, [Open('A.pas', AText)],
      mMemory, cNow), 'A.pas');
  end;

begin
  mGit := TNeededVcsTools.Git('Core.ChangedLines.Tests');
  if mGit = '' then
  begin
    Exit;
  end;
  Save('A.pas', Numbered(1, 9));
  mRunner := TShellPlatformAdapters.CreateVcsRunner(True, nil);
  InitGit(mRunner, mGit, FFolder, 'Atlas Test');
  Exec(mRunner, mGit, ['add', '-A'], FFolder);
  Exec(mRunner, mGit, ['commit', '-q', '-m', 'Start'], FFolder);
  mStarts := 0;
  mAccess := TShellPlatformAdapters.VcsAccess(nil);
  // Vor jedem Aufruf von git über die Kommandozeile gefragt.
  mAccess.Cancelled :=
    function: Boolean
    begin
      Inc(mStarts);
      Result := False;
    end;
  mMemory := TCoreChangedMemory.Create;
  mQuery := Query(TChangedBase.Uncommitted, 0, True);
  mQuery.FileName := Path('A.pas');
  Assert.AreEqual('9-9', Asked(True, Numbered(1, 10)), 'noch nichts geladen');
  mLoaded := mStarts;
  Assert.IsTrue(mLoaded > 0);
  Assert.AreEqual('0-0', Asked(True, 'oben'#10 + Numbered(1, 9)));
  Assert.AreEqual(mLoaded, mStarts, 'nur Text geändert');
  mQuery.Base := TChangedBase.Days;
  mQuery.Days := 1;
  Asked(True, Numbered(1, 10));
  Assert.IsTrue(mStarts > mLoaded, 'andere Basis');
  mLoaded := mStarts;
  Asked(False, Numbered(1, 10));
  Assert.IsTrue(mStarts > mLoaded, 'neu geladen');
end;

procedure TCoreChangedEditorTests.OlderRequestDoesNotReplaceTheState;
var
  mMemory: ICoreChangedMemory;
  mOlder, mNewer: Integer;
  mKept: TCoreChangedState;
begin
  mMemory := TCoreChangedMemory.Create;
  mOlder := mMemory.Start;
  mNewer := mMemory.Start;
  Assert.IsNull(mMemory.Take('a'));
  mKept := TCoreChangedState.Create(StubChanges(False), Query(TChangedBase.Uncommitted, 0, True), cNow);
  mMemory.Keep(mNewer, 'a', mKept);
  mMemory.Keep(mOlder, 'a', TCoreChangedState.Create(StubChanges(False), Query(TChangedBase.Uncommitted, 0, True),
    cNow));
  Assert.IsNull(mMemory.Take('b'), 'anderer Schlüssel');
  FState := mMemory.Take('a');
  Assert.IsTrue(FState = mKept);
  FChanges.Free;
  Assert.IsNull(mMemory.Take('a'), 'herausgenommen');
end;

initialization
  TDUnitX.RegisterTestFixture(TCoreChangedLinesTests);
  TDUnitX.RegisterTestFixture(TCoreChangedEditorTests);

end.
