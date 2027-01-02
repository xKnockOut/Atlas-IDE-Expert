/// <summary>Inhalte vieler Dateien aus git (IAtlasVcsContents) mit echtem git und mit aufgezeichneten Antworten.
/// </summary>
/// <remarks>Fehlt git, enden die Tests mit echtem git ohne Prüfung.</remarks>
unit Atlas.VersionControl.Repository.Providers.Git.Internals.Contents.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Contents;

type
  /// <summary>Repository mit einem Commit und Änderungen im Index.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasGitContentsTests = class
  private
    FFolder: string;
    FGit: string;
    FRunner: IAtlasVcsRunner;
    /// <summary>git AArguments im Testordner.</summary>
    procedure Git(const AArguments: TArray<string>);
    /// <summary>Schreibt AText als UTF-8 in die Datei AName.</summary>
    procedure Put(const AName, AText: string);
    /// <summary>Voller Pfad zu AName.</summary>
    function Full(const AName: string): string;
    /// <summary>Legt das Repository an; False ohne git.</summary>
    function Start: Boolean;
    /// <summary>Nimmt alles auf und legt einen Commit an.</summary>
    procedure CommitAll;
    /// <summary>Inhalte zu AAsks über den Prozessläufer ARunner; das Lesen muss gelingen.</summary>
    function Read(const ARunner: IAtlasVcsRunner; const AAsks: TArray<TAtlasVcsContentAsk>;
      AMaxBytes: Integer): TArray<TAtlasVcsContent>;
    /// <summary>Inhalt von AName in HEAD bzw. mit AStaged im Index als Text; „fehlt“ bzw. „zu groß“.</summary>
    function TextOf(const AName: string; AStaged: Boolean): string;
  public
    /// <summary>Leerer Testordner.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Entfernt ihn.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>HEAD und Index derselben Datei, dazu eine frühere Revision.</summary>
    [Test]
    procedure ReadsHeadIndexAndRevision;
    /// <summary>Umlaute, Leerzeichen und eckige Klammern im Namen.</summary>
    [Test]
    procedure NamesWithUmlautSpaceAndBrackets;
{$IFDEF LINUX}
    /// <summary>Zeilenumbruch im Namen: Die Datei wird einzeln gelesen, die anderen gebündelt.</summary>
    [Test]
    procedure NameWithLineBreak;
{$ENDIF}
    /// <summary>Gelöschte, neue und umbenannte Dateien fehlen dort, wo es sie nicht gibt.</summary>
    [Test]
    procedure MissingFilesAreNotFound;
    /// <summary>Ein Submodul hat keinen Inhalt.</summary>
    [Test]
    procedure SubmoduleIsNotFound;
    /// <summary>Eine leere Datei ist da, eine über der Grenze nur als zu groß bekannt.</summary>
    [Test]
    procedure EmptyAndTooLargeFiles;
    /// <summary>Inhalte, die wie Kopfzeilen von cat-file aussehen oder Nullbytes enthalten, kommen unverändert.
    /// </summary>
    [Test]
    procedure ContentMayLookLikeHeader;
    /// <summary>Vor dem ersten Commit gibt es nur den Index.</summary>
    [Test]
    procedure RepositoryWithoutCommit;
    /// <summary>Heraus kommt der Blob, nicht was ein Filter daraus auf der Platte macht.</summary>
    [Test]
    procedure FilteredFileGivesStoredContent;
    /// <summary>Ein Prozessläufer ohne Eingabe liest Datei für Datei dasselbe.</summary>
    [Test]
    procedure RunnerWithoutInputReadsEach;
    /// <summary>Mehr als cGroupBytes kommen in mehreren Aufrufen vollständig an.</summary>
    [Test]
    procedure LargeContentsNeedSeveralGroups;
    /// <summary>300 Dateien in zwei Ständen kommen mit zwei Aufrufen.</summary>
    [Test]
    procedure ManyFilesNeedTwoCalls;
  end;

  /// <summary>Ohne echtes git: gescheiterte und unvollständige Antworten.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasGitContentsFailureTests = class
  public
    /// <summary>Scheitert git, scheitert das Lesen, statt alle Dateien als neu zu melden.</summary>
    [Test]
    procedure FailedCallFails;
    /// <summary>Bricht die Ausgabe ab, ist nichts davon gültig.</summary>
    [Test]
    [TestCase('Kopf fehlt', '')]
    [TestCase('Inhalt gekürzt', 'aa blob 5~abc')]
    [TestCase('anderer Blob', 'bb blob 5~abcde~')]
    procedure CutOutputFails(const AContents: string);
    /// <summary>Ohne Anfrage läuft kein git.</summary>
    [Test]
    procedure NothingAskedCallsNothing;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Tests.VcsTools,
  Atlas.VersionControl.Repository.TestSupport,
  Atlas.VersionControl.Repository.Providers.Git,
  Atlas.VersionControl.Repository.Providers.Git.Internals.Contents,
  Core.VersionControl.TestSupport,
  Shell.Composition.Platform;

const
  cMissing = 'fehlt';
  cTooLarge = 'zu groß';
  cMaxBytes = 1000;

type
  /// <summary>Echtes git ohne Eingabe.</summary>
  TPlainRunner = class(TInterfacedObject, IAtlasVcsRunner)
  private
    FInner: IAtlasVcsRunner;
  public
    /// <summary>Reicht an AInner weiter.</summary>
    constructor Create(const AInner: IAtlasVcsRunner);
    /// <inheritdoc/>
    function Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
      ATimeoutMs: Cardinal): TAtlasVcsRunResult;
  end;

  /// <summary>Beantwortet --batch-check und --batch mit festen Ausgaben.</summary>
  TAnswerRunner = class(TInterfacedObject, IAtlasVcsRunner, IAtlasVcsInputRunner)
  private
    FOutcome: TAtlasVcsOutcome;
    FInfo: string;
    FContents: string;
    FCalls: Integer;
  public
    /// <summary>Jeder Aufruf endet mit AOutcome; AInfo beantwortet --batch-check, AContents --batch.</summary>
    constructor Create(AOutcome: TAtlasVcsOutcome; const AInfo, AContents: string);
    /// <inheritdoc/>
    function Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
      ATimeoutMs: Cardinal): TAtlasVcsRunResult;
    /// <inheritdoc/>
    function RunWithInput(const AExecutable: string; const AArguments: TArray<string>; const AInput: TBytes;
      const AWorkingDir: string; ATimeoutMs: Cardinal): TAtlasVcsRunResult;
    /// <summary>Aufrufe bisher.</summary>
    property Calls: Integer read FCalls;
  end;

{ TPlainRunner }

constructor TPlainRunner.Create(const AInner: IAtlasVcsRunner);
begin
  inherited Create;
  FInner := AInner;
end;

function TPlainRunner.Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
  ATimeoutMs: Cardinal): TAtlasVcsRunResult;
begin
  Result := FInner.Run(AExecutable, AArguments, AWorkingDir, ATimeoutMs);
end;

{ TAnswerRunner }

constructor TAnswerRunner.Create(AOutcome: TAtlasVcsOutcome; const AInfo, AContents: string);
begin
  inherited Create;
  FOutcome := AOutcome;
  FInfo := AInfo;
  FContents := AContents;
end;

function TAnswerRunner.Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
  ATimeoutMs: Cardinal): TAtlasVcsRunResult;
begin
  Inc(FCalls);
  Result := TAtlasVcsRunResult.Make(FOutcome, 1, nil);
end;

function TAnswerRunner.RunWithInput(const AExecutable: string; const AArguments: TArray<string>;
  const AInput: TBytes; const AWorkingDir: string; ATimeoutMs: Cardinal): TAtlasVcsRunResult;
var
  mText: string;
begin
  Inc(FCalls);
  mText := FContents;
  if string.Join(' ', AArguments).Contains('--batch-check') then
  begin
    mText := FInfo;
  end;
  Result := TAtlasVcsRunResult.Make(FOutcome, 0, TEncoding.UTF8.GetBytes(mText.Replace('~', #10)));
end;

{ TAtlasGitContentsTests }

procedure TAtlasGitContentsTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-Contents-' + TGUID.NewGuid.ToString.Substring(1, 8));
  ForceDirectories(FFolder);
  FGit := TNeededVcsTools.Git('Atlas.VersionControl.Repository.Providers.Git.Internals.Contents.Tests');
  FRunner := TShellPlatformAdapters.CreateVcsRunner(True, nil);
end;

procedure TAtlasGitContentsTests.TearDown;
begin
  RemoveFolder(FFolder);
  RemoveFolder(FFolder + '-teil');
  FFolder := '';
  FGit := '';
  FRunner := nil;
end;

procedure TAtlasGitContentsTests.Git(const AArguments: TArray<string>);
begin
  Exec(FRunner, FGit, AArguments, FFolder);
end;

procedure TAtlasGitContentsTests.Put(const AName, AText: string);
begin
  TFile.WriteAllBytes(Full(AName), TEncoding.UTF8.GetBytes(AText));
end;

function TAtlasGitContentsTests.Full(const AName: string): string;
begin
  Result := FFolder + PathDelim + AName;
end;

function TAtlasGitContentsTests.Start: Boolean;
begin
  Result := FGit <> '';
  if Result then
  begin
    InitGit(FRunner, FGit, FFolder, 'Atlas Test');
  end;
end;

procedure TAtlasGitContentsTests.CommitAll;
begin
  Git(['add', '-A']);
  Git(['commit', '-q', '-m', 'Stand']);
end;

function TAtlasGitContentsTests.Read(const ARunner: IAtlasVcsRunner; const AAsks: TArray<TAtlasVcsContentAsk>;
  AMaxBytes: Integer): TArray<TAtlasVcsContent>;
var
  mVcs: IAtlasVersionControl;
begin
  mVcs := TAtlasGitVersionControl.Create(FFolder, ARunner, FGit);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok,
    (mVcs as IAtlasVcsContents).Contents(AAsks, AMaxBytes, Result));
  Assert.AreEqual(Integer(Length(AAsks)), Integer(Length(Result)));
end;

/// <summary>Inhalt von AContent als Text; cMissing bzw. cTooLarge.</summary>
function Shown(const AContent: TAtlasVcsContent): string;
begin
  Result := TEncoding.UTF8.GetString(AContent.Bytes);
  if not AContent.Found then
  begin
    Result := cMissing;
  end
  else if AContent.TooLarge then
  begin
    Result := cTooLarge;
  end;
end;

function TAtlasGitContentsTests.TextOf(const AName: string; AStaged: Boolean): string;
var
  mAsk: TAtlasVcsContentAsk;
begin
  mAsk := TAtlasVcsContentAsk.InRevision(Full(AName), '');
  if AStaged then
  begin
    mAsk := TAtlasVcsContentAsk.InIndex(Full(AName));
  end;
  Result := Shown(Read(FRunner, [mAsk], cMaxBytes)[0]);
end;

procedure TAtlasGitContentsTests.ReadsHeadIndexAndRevision;
var
  mContents: TArray<TAtlasVcsContent>;
begin
  if not Start then
  begin
    Exit;
  end;
  Put('A.pas', 'eins'#10);
  CommitAll;
  Put('A.pas', 'zwei'#13#10);
  CommitAll;
  Put('A.pas', 'drei');
  Git(['add', '-A']);
  Put('A.pas', 'vier');
  mContents := Read(FRunner, [TAtlasVcsContentAsk.InIndex(Full('A.pas')),
    TAtlasVcsContentAsk.InRevision(Full('A.pas'), 'HEAD~1'), TAtlasVcsContentAsk.InRevision(Full('A.pas'), '')],
    cMaxBytes);
  Assert.AreEqual('drei', Shown(mContents[0]));
  Assert.AreEqual('eins'#10, Shown(mContents[1]));
  Assert.AreEqual('zwei'#13#10, Shown(mContents[2]));
end;

procedure TAtlasGitContentsTests.NamesWithUmlautSpaceAndBrackets;
begin
  if not Start then
  begin
    Exit;
  end;
  ForceDirectories(Full('Über uns'));
  Put('Über uns' + PathDelim + 'Größe [neu].pas', 'ä');
  CommitAll;
  Assert.AreEqual('ä', TextOf('Über uns' + PathDelim + 'Größe [neu].pas', False));
  Assert.AreEqual('ä', TextOf('Über uns' + PathDelim + 'Größe [neu].pas', True));
end;

{$IFDEF LINUX}
procedure TAtlasGitContentsTests.NameWithLineBreak;
var
  mContents: TArray<TAtlasVcsContent>;
begin
  if not Start then
  begin
    Exit;
  end;
  Put('A.pas', 'a');
  Put('B'#10'missing.pas', 'b');
  Put('C.pas', 'c');
  CommitAll;
  mContents := Read(FRunner, [TAtlasVcsContentAsk.InIndex(Full('A.pas')),
    TAtlasVcsContentAsk.InIndex(Full('B'#10'missing.pas')), TAtlasVcsContentAsk.InIndex(Full('C.pas'))], cMaxBytes);
  Assert.AreEqual('a', Shown(mContents[0]));
  Assert.AreEqual('b', Shown(mContents[1]));
  Assert.AreEqual('c', Shown(mContents[2]));
end;
{$ENDIF}

procedure TAtlasGitContentsTests.MissingFilesAreNotFound;
begin
  if not Start then
  begin
    Exit;
  end;
  Put('Alt.pas', 'alt');
  Put('Weg.pas', 'weg');
  CommitAll;
  Git(['mv', 'Alt.pas', 'Neu.pas']);
  Git(['rm', '-q', 'Weg.pas']);
  Assert.AreEqual('alt', TextOf('Alt.pas', False));
  Assert.AreEqual(cMissing, TextOf('Alt.pas', True));
  Assert.AreEqual(cMissing, TextOf('Neu.pas', False));
  Assert.AreEqual('alt', TextOf('Neu.pas', True));
  Assert.AreEqual('weg', TextOf('Weg.pas', False));
  Assert.AreEqual(cMissing, TextOf('Weg.pas', True));
end;

procedure TAtlasGitContentsTests.SubmoduleIsNotFound;
var
  mPart: string;
begin
  if not Start then
  begin
    Exit;
  end;
  mPart := FFolder + '-teil';
  ForceDirectories(mPart);
  InitGit(FRunner, FGit, mPart, 'Atlas Test');
  TFile.WriteAllText(mPart + PathDelim + 'Teil.pas', 'teil');
  Exec(FRunner, FGit, ['add', '-A'], mPart);
  Exec(FRunner, FGit, ['commit', '-q', '-m', 'Teil'], mPart);
  Git(['-c', 'protocol.file.allow=always', 'submodule', '--quiet', 'add', mPart, 'Teil']);
  Put('A.pas', 'a');
  CommitAll;
  Assert.AreEqual(cMissing, TextOf('Teil', False));
  Assert.AreEqual(cMissing, TextOf('Teil', True));
  Assert.AreEqual('a', TextOf('A.pas', False));
end;

procedure TAtlasGitContentsTests.EmptyAndTooLargeFiles;
var
  mContents: TArray<TAtlasVcsContent>;
begin
  if not Start then
  begin
    Exit;
  end;
  Put('Leer.pas', '');
  Put('Passt.pas', StringOfChar('x', cMaxBytes));
  Put('Gross.pas', StringOfChar('x', cMaxBytes + 1));
  CommitAll;
  Assert.AreEqual('', TextOf('Leer.pas', False));
  Assert.AreEqual(StringOfChar('x', cMaxBytes), TextOf('Passt.pas', False));
  Assert.AreEqual(cTooLarge, TextOf('Gross.pas', False));
  // Grenze 0 fragt nur, ob es die Datei gibt.
  mContents := Read(FRunner, [TAtlasVcsContentAsk.InIndex(Full('Passt.pas')),
    TAtlasVcsContentAsk.InIndex(Full('Fehlt.pas'))], 0);
  Assert.IsTrue(mContents[0].Found);
  Assert.AreEqual(0, Integer(Length(mContents[0].Bytes)));
  Assert.IsFalse(mContents[1].Found);
end;

procedure TAtlasGitContentsTests.ContentMayLookLikeHeader;
const
  cHeader = 'HEAD:B.pas missing'#10'e69de29bb2d1d6434b8b29ae775ad8c2e48c5391 blob 0'#10#10#0#10;
begin
  if not Start then
  begin
    Exit;
  end;
  Put('A.pas', cHeader);
  Put('B.pas', 'b');
  CommitAll;
  Assert.AreEqual(cHeader, TextOf('A.pas', False));
  Assert.AreEqual('b', TextOf('B.pas', False));
end;

procedure TAtlasGitContentsTests.RepositoryWithoutCommit;
begin
  if not Start then
  begin
    Exit;
  end;
  Put('A.pas', 'a');
  Git(['add', '-A']);
  Assert.AreEqual(cMissing, TextOf('A.pas', False));
  Assert.AreEqual('a', TextOf('A.pas', True));
end;

procedure TAtlasGitContentsTests.FilteredFileGivesStoredContent;
begin
  if not Start then
  begin
    Exit;
  end;
  // text eol=crlf: im Blob steht LF, auf der Platte CRLF.
  Put('.gitattributes', '*.pas text eol=crlf'#10);
  Put('A.pas', 'a'#13#10'b'#13#10);
  CommitAll;
  Assert.AreEqual('a'#10'b'#10, TextOf('A.pas', False));
  Assert.AreEqual('a'#10'b'#10, TextOf('A.pas', True));
end;

procedure TAtlasGitContentsTests.RunnerWithoutInputReadsEach;
var
  mRunner: IAtlasVcsRunner;
  mAsks: TArray<TAtlasVcsContentAsk>;
  mEach, mBundled: TArray<TAtlasVcsContent>;
  mIndex: Integer;
begin
  if not Start then
  begin
    Exit;
  end;
  Put('A.pas', 'a');
  Put('Leer.pas', '');
  Put('Gross.pas', StringOfChar('x', cMaxBytes + 1));
  CommitAll;
  mAsks := [TAtlasVcsContentAsk.InIndex(Full('A.pas')), TAtlasVcsContentAsk.InIndex(Full('Leer.pas')),
    TAtlasVcsContentAsk.InRevision(Full('Gross.pas'), ''), TAtlasVcsContentAsk.InRevision(Full('Fehlt.pas'), '')];
  mRunner := TPlainRunner.Create(FRunner);
  mEach := Read(mRunner, mAsks, cMaxBytes);
  mBundled := Read(FRunner, mAsks, cMaxBytes);
  for mIndex := 0 to High(mAsks) do
  begin
    Assert.AreEqual(Shown(mBundled[mIndex]), Shown(mEach[mIndex]));
  end;
  Assert.AreEqual(cTooLarge, Shown(mEach[2]));
end;

procedure TAtlasGitContentsTests.LargeContentsNeedSeveralGroups;
const
  /// <summary>Drei davon passen nicht in eine Gruppe.</summary>
  cSize = TAtlasGitContentsPart.cGroupBytes div 2 - 1;
var
  mRunner: TVcsCountingRunner;
  mKeep: IAtlasVcsRunner;
  mContents: TArray<TAtlasVcsContent>;
begin
  if not Start then
  begin
    Exit;
  end;
  Put('A.txt', StringOfChar('a', cSize));
  Put('B.txt', StringOfChar('b', cSize));
  Put('C.txt', StringOfChar('c', cSize));
  CommitAll;
  mRunner := TVcsCountingRunner.Create(FRunner);
  mKeep := mRunner;
  mContents := Read(mKeep, [TAtlasVcsContentAsk.InIndex(Full('A.txt')), TAtlasVcsContentAsk.InIndex(Full('B.txt')),
    TAtlasVcsContentAsk.InIndex(Full('C.txt'))], cSize);
  Assert.AreEqual(3, mRunner.Calls);
  Assert.AreEqual(cSize, Integer(Length(mContents[2].Bytes)));
  Assert.AreEqual(Ord('b'), Integer(mContents[1].Bytes[cSize - 1]));
  Assert.AreEqual(Ord('c'), Integer(mContents[2].Bytes[0]));
end;

procedure TAtlasGitContentsTests.ManyFilesNeedTwoCalls;
const
  cFiles = 300;
var
  mRunner: TVcsCountingRunner;
  mKeep: IAtlasVcsRunner;
  mAsks: TArray<TAtlasVcsContentAsk>;
  mContents: TArray<TAtlasVcsContent>;
  mFile: Integer;
begin
  if not Start then
  begin
    Exit;
  end;
  SetLength(mAsks, 2 * cFiles);
  for mFile := 0 to cFiles - 1 do
  begin
    Put(Format('U%d.pas', [mFile]), Format('alt %d', [mFile]));
  end;
  CommitAll;
  for mFile := 0 to cFiles - 1 do
  begin
    Put(Format('U%d.pas', [mFile]), Format('neu %d', [mFile]));
    mAsks[2 * mFile] := TAtlasVcsContentAsk.InRevision(Full(Format('U%d.pas', [mFile])), '');
    mAsks[2 * mFile + 1] := TAtlasVcsContentAsk.InIndex(Full(Format('U%d.pas', [mFile])));
  end;
  Git(['add', '-A']);
  mRunner := TVcsCountingRunner.Create(FRunner);
  mKeep := mRunner;
  mContents := Read(mKeep, mAsks, cMaxBytes);
  Assert.AreEqual(2, mRunner.Calls);
  for mFile := 0 to cFiles - 1 do
  begin
    Assert.AreEqual(Format('alt %d', [mFile]), Shown(mContents[2 * mFile]));
    Assert.AreEqual(Format('neu %d', [mFile]), Shown(mContents[2 * mFile + 1]));
  end;
end;

{ TAtlasGitContentsFailureTests }

/// <summary>Ergebnis, wenn ARunner die Frage nach einer Datei beantwortet.</summary>
function OutcomeWith(const ARunner: IAtlasVcsRunner): TAtlasVcsOutcome;
var
  mVcs: IAtlasVersionControl;
  mContents: TArray<TAtlasVcsContent>;
begin
  mVcs := TAtlasGitVersionControl.Create(Root, ARunner, 'git');
  Result := (mVcs as IAtlasVcsContents).Contents([TAtlasVcsContentAsk.InIndex(Under('A.pas'))], cMaxBytes,
    mContents);
end;

procedure TAtlasGitContentsFailureTests.FailedCallFails;
var
  mRunner: IAtlasVcsRunner;
begin
  mRunner := TAnswerRunner.Create(TAtlasVcsOutcome.Failed, '', '');
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed, OutcomeWith(mRunner));
  mRunner := TAnswerRunner.Create(TAtlasVcsOutcome.TimedOut, '', '');
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.TimedOut, OutcomeWith(mRunner));
end;

procedure TAtlasGitContentsFailureTests.CutOutputFails(const AContents: string);
var
  mRunner: IAtlasVcsRunner;
begin
  mRunner := TAnswerRunner.Create(TAtlasVcsOutcome.Ok, 'aa blob 5~', AContents);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed, OutcomeWith(mRunner));
  mRunner := TAnswerRunner.Create(TAtlasVcsOutcome.Ok, 'aa blob 5~', 'aa blob 5~abcde~');
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, OutcomeWith(mRunner));
  mRunner := TAnswerRunner.Create(TAtlasVcsOutcome.Ok, '', '');
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed, OutcomeWith(mRunner));
end;

procedure TAtlasGitContentsFailureTests.NothingAskedCallsNothing;
var
  mRunner: TAnswerRunner;
  mKeep: IAtlasVcsRunner;
  mVcs: IAtlasVersionControl;
  mContents: TArray<TAtlasVcsContent>;
begin
  mRunner := TAnswerRunner.Create(TAtlasVcsOutcome.Failed, '', '');
  mKeep := mRunner;
  mVcs := TAtlasGitVersionControl.Create(Root, mKeep, 'git');
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, (mVcs as IAtlasVcsContents).Contents(nil, cMaxBytes,
    mContents));
  Assert.AreEqual(0, mRunner.Calls);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasGitContentsTests);
  TDUnitX.RegisterTestFixture(TAtlasGitContentsFailureTests);

end.
