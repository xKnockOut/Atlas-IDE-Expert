/// <summary>Inhalt des Fensters „Atlas-Commits aufteilen“ ohne VCL (#2589): Zeilen des Baums, Knopf, Statuszeile und
/// Meldungen.</summary>
unit Atlas.IDE.VersionControl.CommitSplit.Hosting.Cells.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.VersionControl.CommitSplit.Contract,
  Atlas.IDE.VersionControl.CommitSplit.Hosting.Cells;

type
  /// <summary>TAtlasCommitSplitCells.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasCommitSplitCellsTests = class
  private
    FLanguage: TAtlasLanguage;
    FData: TAtlasCommitSplitData;
    /// <summary>Texte der Zeilen, LF getrennt; Blöcke und Abhängigkeiten eingerückt, Warnungen mit „!“ davor.
    /// </summary>
    function RowText(const ACommits: TArray<string>): string;
  public
    /// <summary>Deutsche Texte und eine Aufteilung mit zwei Gruppen und einem Block außen vor.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Sprache zurücksetzen.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Gruppen mit Zahl der Blöcke und Dateien, darunter Abhängigkeit und Blöcke, zuletzt „Nicht
    /// aufnehmen“.</summary>
    [Test]
    procedure RowsOfProposal;
    /// <summary>Jede Zeile kennt ihre Gruppe und ihre Blöcke.</summary>
    [Test]
    procedure RowsKnowTheirBlocks;
    /// <summary>„Nicht aufnehmen“ steht auch leer da: als Ziel zum Ziehen.</summary>
    [Test]
    procedure EmptySkippedRowStays;
    /// <summary>Nach dem Anlegen stehen Haken und Hash an den Gruppen, Abhängigkeiten fehlen.</summary>
    [Test]
    procedure RowsAfterCreating;
    /// <summary>Je anderer Gruppe eine Zeile; ab dem vierten Bezeichner wird gezählt.</summary>
    [Test]
    procedure NeedsAreGathered;
    /// <summary>Ein Bezeichner aus einem Block, der außen vor bleibt, ist eine Warnung.</summary>
    [Test]
    procedure NeedFromSkippedWarns;
    /// <summary>SVN: eine Zeile je Datei, Gruppen heißen Listen.</summary>
    [Test]
    procedure SvnRowsAreFiles;
    /// <summary>Dateien ohne Zeilen und umbenannte Dateien.</summary>
    [Test]
    procedure WholeAndRenamedFiles;
    /// <summary>Der Knopf nennt die Zahl der Commits bzw. Listen.</summary>
    [Test]
    procedure ApplyCaptionCounts;
    /// <summary>Statuszeile vor und nach dem Anlegen; dieselbe Datei im Index und daneben zählt einmal.</summary>
    [Test]
    procedure StatusLine;
    /// <summary>Leertext: keine Änderungen, keine Arbeitskopie oder keine Antwort.</summary>
    [Test]
    procedure EmptyTextNamesReason;
    /// <summary>Beim Laden steht der Schritt mit den Dateien da, ohne ihre Zahl der allgemeine Text.</summary>
    [Test]
    procedure LoadingTextNamesStep;
    /// <summary>Die Meldung nennt den ersten Commit, der sich allein nicht bauen ließe, sonst Hinweise.</summary>
    [Test]
    procedure DataNoteWarnsFirst;
    /// <summary>Meldung nach dem Anlegen, unter SVN mit den Dateien außen vor.</summary>
    [Test]
    procedure CreatedNoteNamesUndo;
    /// <summary>Kam unter SVN keine Datei in eine Liste, steht nur da, warum.</summary>
    [Test]
    procedure NothingCreatedWarns;
    /// <summary>Dateien, die SVN nur mit ihrem Ordner überträgt, stehen mit Namen in einer Warnung.</summary>
    [Test]
    procedure NeedFolderWarns;
    /// <summary>Jeder Grund, warum nichts angelegt wurde, hat einen eigenen Text; die Meldung von git steht dabei.
    /// </summary>
    [Test]
    procedure ApplyNoteNamesProblem;
    /// <summary>Lange Meldungen eines Hooks werden gekürzt und stehen in einer Zeile.</summary>
    [Test]
    procedure ApplyNoteShortensDetails;
    /// <summary>Geänderte Dateien und die Sicherung stehen in der Meldung; dann ist nicht alles wie vorher.</summary>
    [Test]
    procedure ApplyNoteNamesChangedFiles;
    /// <summary>Nach einem fremden Commit ist nicht alles wie vorher; genannt wird die Sicherung und was dort fehlt.
    /// </summary>
    [Test]
    procedure ApplyNoteNamesForeignCommit;
    /// <summary>Jeder Grund gegen „Rückgängig“ hat einen eigenen Text.</summary>
    [Test]
    procedure UndoNoteNamesProblem;
    /// <summary>Fehlendes Programm und Zeitüberschreitung.</summary>
    [Test]
    procedure OutcomeNoteNamesTool;
  end;

/// <summary>Aufteilung unter Git: „Eins“ mit Block 0, „Zwei“ mit den Blöcken 1 und 2 (verwendet cX aus „Eins“), Block 3
/// bleibt außen vor.</summary>
function SampleSplit: TAtlasCommitSplitData;
/// <summary>Räumt nach einem Test auf: leert die Aufteilung AData und die Meldungen ACalls (sonst meldet der
/// Leckmonitor ihre Texte) und stellt die Sprache ALanguage ein.</summary>
procedure ClearSplit(var AData: TAtlasCommitSplitData; var ACalls: string; ALanguage: TAtlasLanguage);

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.CommitSplit,
  Atlas.Tests.Files;

/// <summary>Block der Datei AFile ab Zeile ANew (0-basiert) mit AAdded neuen und ARemoved entfernten Zeilen.</summary>
function Block(AFile, ANew, AAdded, ARemoved: Integer; const ASymbol: string): TAtlasSplitBlock;
begin
  Result := Default(TAtlasSplitBlock);
  Result.FileIndex := AFile;
  Result.NewStart := ANew;
  Result.NewCount := AAdded;
  Result.OldStart := ANew;
  Result.OldCount := ARemoved;
  Result.Symbol := ASymbol;
end;

/// <summary>Datei APath, früher AOld.</summary>
function FileOf(const APath, AOld: string): TAtlasSplitFile;
begin
  Result := Default(TAtlasSplitFile);
  Result.Path := APath;
  Result.OldPath := AOld;
end;

/// <summary>Gruppe ATitle mit ABlocks.</summary>
function Group(const ATitle: string; const ABlocks: TArray<Integer>): TAtlasSplitGroup;
begin
  Result := Default(TAtlasSplitGroup);
  Result.Title := ATitle;
  Result.Blocks := ABlocks;
end;

/// <summary>Bezeichner AName aus der Gruppe AGroup.</summary>
function Need(AGroup: Integer; const AName: string): TAtlasSplitNeed;
begin
  Result.Group := AGroup;
  Result.Name := AName;
end;

function SampleSplit: TAtlasCommitSplitData;
begin
  Result := Default(TAtlasCommitSplitData);
  Result.Status := TAtlasCommitSplitStatus.Ready;
  Result.Kind := TAtlasVcsKind.Git;
  Result.Root := '/k';
  Result.Stamp := 'S1';
  Result.Files := TArray<TAtlasSplitFile>.Create(FileOf('/k/Src/A.pas', ''), FileOf('/k/B.pas', ''));
  Result.Blocks := TArray<TAtlasSplitBlock>.Create(Block(0, 13, 1, 1, 'cX'), Block(0, 87, 3, 0, 'TA.Los'),
    Block(1, 4, 0, 2, ''), Block(1, 9, 1, 0, ''));
  Result.Groups := TArray<TAtlasSplitGroup>.Create(Group('Eins', [0]), Group('Zwei', [1, 2]));
  Result.Groups[1].Needs := TArray<TAtlasSplitNeed>.Create(Need(0, 'cX'));
  Result.Skipped := TArray<Integer>.Create(3);
end;

procedure ClearSplit(var AData: TAtlasCommitSplitData; var ACalls: string; ALanguage: TAtlasLanguage);
begin
  AData := Default(TAtlasCommitSplitData);
  ACalls := '';
  TAtlasStrings.Language := ALanguage;
end;

/// <summary>Zahlen AValues durch Komma getrennt.</summary>
function Joined(const AValues: TArray<Integer>): string;
var
  mValue: Integer;
begin
  Result := '';
  for mValue in AValues do
  begin
    Result := Result + IntToStr(mValue) + ',';
  end;
end;

{ TAtlasCommitSplitCellsTests }

procedure TAtlasCommitSplitCellsTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FData := SampleSplit;
end;

procedure TAtlasCommitSplitCellsTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
  FData := Default(TAtlasCommitSplitData);
end;

function TAtlasCommitSplitCellsTests.RowText(const ACommits: TArray<string>): string;
var
  mRow: TAtlasSplitRow;
begin
  Result := '';
  for mRow in TAtlasCommitSplitCells.Rows(FData, ACommits) do
  begin
    if mRow.Kind <> TAtlasSplitRowKind.Group then
    begin
      Result := Result + '  ';
    end;
    if mRow.Warning then
    begin
      Result := Result + '!';
    end;
    Result := Result + mRow.Text + #10;
  end;
end;

procedure TAtlasCommitSplitCellsTests.RowsOfProposal;
begin
  Assert.AreEqual('1  Eins · 1 Block · 1 Datei'#10 +
    '  Src/A.pas:14  cX · +1 −1'#10 +
    '2  Zwei · 2 Blöcke · 2 Dateien'#10 +
    '  verwendet cX aus Commit 1 (Reihenfolge passt)'#10 +
    '  Src/A.pas:88–90  TA.Los · +3'#10 +
    '  B.pas:5 · −2'#10 +
    'Nicht aufnehmen · 1 Block · 1 Datei'#10 +
    '  B.pas:10 · +1'#10, RowText(nil));
end;

procedure TAtlasCommitSplitCellsTests.RowsKnowTheirBlocks;
var
  mRows: TArray<TAtlasSplitRow>;
begin
  mRows := TAtlasCommitSplitCells.Rows(FData, nil);
  Assert.AreEqual(8, Integer(Length(mRows)));
  Assert.AreEqual('1,2,', Joined(mRows[2].Blocks));
  Assert.AreEqual(1, mRows[3].Group);
  Assert.AreEqual<TAtlasSplitRowKind>(TAtlasSplitRowKind.Need, mRows[3].Kind);
  Assert.AreEqual('2,', Joined(mRows[5].Blocks));
  Assert.AreEqual(1, mRows[5].Group);
  Assert.AreEqual(cAtlasSplitSkipped, mRows[6].Group);
  Assert.AreEqual('3,', Joined(mRows[7].Blocks));
end;

procedure TAtlasCommitSplitCellsTests.EmptySkippedRowStays;
begin
  FData.Skipped := nil;
  Assert.EndsWith('Nicht aufnehmen · 0 Blöcke · 0 Dateien'#10, RowText(nil));
  Assert.DoesNotContain(RowText(TArray<string>.Create('a', 'b')), 'Nicht');
  FData := Default(TAtlasCommitSplitData);
  Assert.AreEqual('', RowText(nil), 'ohne Änderungen keine Zeile');
end;

procedure TAtlasCommitSplitCellsTests.RowsAfterCreating;
var
  mText: string;
begin
  mText := RowText(TArray<string>.Create('a41f09c2222', '7be210d3333'));
  Assert.StartsWith('✓ 1  Eins · a41f09c · 1 Block · 1 Datei'#10, mText);
  Assert.Contains(mText, '✓ 2  Zwei · 7be210d · 2 Blöcke');
  Assert.Contains(mText, 'Nicht aufgenommen · 1 Block');
  Assert.DoesNotContain(mText, 'verwendet');
end;

procedure TAtlasCommitSplitCellsTests.NeedsAreGathered;
begin
  FData.Groups[0].Needs := TArray<TAtlasSplitNeed>.Create(Need(1, 'A'), Need(cAtlasSplitSkipped, 'X'), Need(1, 'B'),
    Need(1, 'C'), Need(1, 'D'), Need(1, 'E'));
  Assert.Contains(RowText(nil), '  !⚠ verwendet A, B, C und 2 weitere, eingeführt erst in Commit 2'#10 +
    '  !⚠ verwendet X aus nicht aufgenommenen Blöcken'#10);
end;

procedure TAtlasCommitSplitCellsTests.NeedFromSkippedWarns;
var
  mNote: TAtlasSplitNote;
begin
  FData.Groups[1].Needs := TArray<TAtlasSplitNeed>.Create(Need(cAtlasSplitSkipped, 'X'));
  mNote := TAtlasCommitSplitCells.DataNote(FData);
  Assert.AreEqual<TAtlasSplitNoteLevel>(TAtlasSplitNoteLevel.Warning, mNote.Level);
  Assert.AreEqual('Commit 2 verwendet Bezeichner aus nicht aufgenommenen Blöcken und ließe sich allein nicht bauen.',
    mNote.Text);
end;

procedure TAtlasCommitSplitCellsTests.SvnRowsAreFiles;
begin
  FData.Kind := TAtlasVcsKind.Svn;
  FData.Groups[0].Blocks := TArray<Integer>.Create(0, 1);
  FData.Groups[1].Blocks := TArray<Integer>.Create(2, 3);
  FData.Skipped := nil;
  Assert.AreEqual('1  Eins · 1 Datei'#10 +
    '  Src/A.pas · 2 Blöcke'#10 +
    '2  Zwei · 1 Datei'#10 +
    '  verwendet cX aus Liste 1 (Reihenfolge passt)'#10 +
    '  B.pas · 2 Blöcke'#10 +
    'Nicht aufnehmen · 0 Dateien'#10, RowText(nil));
  Assert.Contains(RowText(TArray<string>.Create('Atlas 1: Eins', 'Atlas 2: Zwei')), '✓ 1  Eins · 1 Datei'#10);
  Assert.AreEqual('1  Eins · 1 Datei'#10'  Src/A.pas · 2 Blöcke'#10'✓ 2  Zwei · 1 Datei'#10'  B.pas · 2 Blöcke'#10,
    RowText(TArray<string>.Create('', 'Atlas 2: Zwei')), 'in die erste Liste kam keine Datei');
end;

procedure TAtlasCommitSplitCellsTests.WholeAndRenamedFiles;
begin
  FData.Files[0].OldPath := '/k/Alt.pas';
  FData.Blocks[0] := Block(0, 0, 0, 0, '');
  Assert.Contains(RowText(nil), '  Src/A.pas · ganze Datei · bisher Alt.pas'#10);
end;

procedure TAtlasCommitSplitCellsTests.ApplyCaptionCounts;
begin
  Assert.AreEqual('2 Commits anlegen', TAtlasCommitSplitCells.ApplyCaption(FData));
  FData.Kind := TAtlasVcsKind.Svn;
  Assert.AreEqual('2 Änderungslisten anlegen', TAtlasCommitSplitCells.ApplyCaption(FData));
  SetLength(FData.Groups, 1);
  Assert.AreEqual('1 Änderungsliste anlegen', TAtlasCommitSplitCells.ApplyCaption(FData));
  FData.Kind := TAtlasVcsKind.Git;
  Assert.AreEqual('1 Commit anlegen', TAtlasCommitSplitCells.ApplyCaption(FData));
  FData.Groups := nil;
  Assert.AreEqual('Commits anlegen', TAtlasCommitSplitCells.ApplyCaption(FData));
end;

procedure TAtlasCommitSplitCellsTests.StatusLine;
begin
  Assert.AreEqual('Kasse (Git) · 4 Blöcke · 2 Dateien · 2 Commits',
    TAtlasCommitSplitCells.Status(FData, 'Kasse', nil));
  Assert.AreEqual('Kasse (Git) · 2 Commits · 1 Block übrig',
    TAtlasCommitSplitCells.Status(FData, 'Kasse', TArray<string>.Create('a', 'b')));
  Assert.AreEqual('Kasse (Git) · 1 Commit · 1 Block übrig',
    TAtlasCommitSplitCells.Status(FData, 'Kasse', TArray<string>.Create('', 'b')));
  FData.Files := FData.Files + [FileOf('/k/B.pas', '')];
  FData.Blocks[3].FileIndex := 2;
  Assert.Contains(TAtlasCommitSplitCells.Status(FData, 'Kasse', nil), '2 Dateien');
  FData := Default(TAtlasCommitSplitData);
  Assert.AreEqual('Kasse', TAtlasCommitSplitCells.Status(FData, 'Kasse', nil));
  FData.Status := TAtlasCommitSplitStatus.Ready;
  FData.Kind := TAtlasVcsKind.Svn;
  Assert.AreEqual('Kasse (SVN)', TAtlasCommitSplitCells.Status(FData, 'Kasse', nil));
end;

procedure TAtlasCommitSplitCellsTests.EmptyTextNamesReason;
begin
  Assert.AreEqual('', TAtlasCommitSplitCells.EmptyText(FData));
  FData.Blocks := nil;
  Assert.AreEqual('Es gibt keine nicht übertragenen Änderungen.', TAtlasCommitSplitCells.EmptyText(FData));
  FData.Status := TAtlasCommitSplitStatus.NoVcs;
  FData.Reason := 'Konflikte in A.pas';
  Assert.AreEqual('Kein Vorschlag: Konflikte in A.pas', TAtlasCommitSplitCells.EmptyText(FData));
  FData.Status := TAtlasCommitSplitStatus.Failed;
  Assert.StartsWith('Der Server hat keine Aufteilung geliefert.', TAtlasCommitSplitCells.EmptyText(FData));
end;

procedure TAtlasCommitSplitCellsTests.LoadingTextNamesStep;
begin
  Assert.AreEqual('Änderungen werden gelesen und gruppiert …', TAtlasCommitSplitCells.LoadingText('reading', 0, 0));
  Assert.AreEqual('Änderungen werden gelesen … 5 von 9 Dateien', TAtlasCommitSplitCells.LoadingText('reading', 5, 9));
  Assert.AreEqual('Blöcke werden ihren Routinen zugeordnet … 5 von 9 Dateien',
    TAtlasCommitSplitCells.LoadingText('symbols', 5, 9));
  Assert.AreEqual('Nachrichten werden gebildet … 5 von 9 Dateien',
    TAtlasCommitSplitCells.LoadingText('messages', 5, 9));
end;

procedure TAtlasCommitSplitCellsTests.DataNoteWarnsFirst;
begin
  Assert.AreEqual('', TAtlasCommitSplitCells.DataNote(FData).Text);
  FData.Kind := TAtlasVcsKind.Svn;
  Assert.StartsWith('Subversion teilt nur ganze Dateien auf', TAtlasCommitSplitCells.DataNote(FData).Text);
  FData.Stale := True;
  Assert.StartsWith('Die Dateien haben sich geändert', TAtlasCommitSplitCells.DataNote(FData).Text);
  FData.Groups[0].Needs := TArray<TAtlasSplitNeed>.Create(Need(1, 'cY'));
  Assert.AreEqual('Liste 1 verwendet Bezeichner, die erst danach kommen, und ließe sich allein nicht bauen.',
    TAtlasCommitSplitCells.DataNote(FData).Text);
  Assert.AreEqual<TAtlasSplitNoteLevel>(TAtlasSplitNoteLevel.Warning, TAtlasCommitSplitCells.DataNote(FData).Level);
end;

procedure TAtlasCommitSplitCellsTests.CreatedNoteNamesUndo;
var
  mResult: TAtlasVcsSplitResult;
begin
  mResult := Default(TAtlasVcsSplitResult);
  Assert.StartsWith('3 Commits angelegt. Rückgängig geht, solange',
    TAtlasCommitSplitCells.CreatedNote(TAtlasVcsKind.Git, 3, mResult).Text);
  mResult.Skipped := TArray<string>.Create('a', 'b');
  Assert.AreEqual('1 Änderungsliste angelegt. Rückgängig entfernt sie wieder; die Dateien bleiben, wie sie sind. ' +
    'Außen vor: 2 Dateien, nicht versioniert oder schon in einer eigenen Änderungsliste.',
    TAtlasCommitSplitCells.CreatedNote(TAtlasVcsKind.Svn, 1, mResult).Text);
end;

procedure TAtlasCommitSplitCellsTests.NothingCreatedWarns;
var
  mResult: TAtlasVcsSplitResult;
  mNote: TAtlasSplitNote;
begin
  mResult := Default(TAtlasVcsSplitResult);
  mResult.Skipped := TArray<string>.Create(TTestData.Native('C:\k\Neu.pas'));
  mNote := TAtlasCommitSplitCells.CreatedNote(TAtlasVcsKind.Svn, 0, mResult);
  Assert.AreEqual<TAtlasSplitNoteLevel>(TAtlasSplitNoteLevel.Warning, mNote.Level);
  Assert.AreEqual('Außen vor: 1 Datei, nicht versioniert oder schon in einer eigenen Änderungsliste.', mNote.Text);
end;

procedure TAtlasCommitSplitCellsTests.NeedFolderWarns;
var
  mResult: TAtlasVcsSplitResult;
  mNote: TAtlasSplitNote;
begin
  mResult := Default(TAtlasVcsSplitResult);
  mResult.NeedFolder := TArray<string>.Create(TTestData.Native('C:\k\Neu\A.pas'), TTestData.Native('C:\k\Neu\B.pas'));
  mNote := TAtlasCommitSplitCells.CreatedNote(TAtlasVcsKind.Svn, 1, mResult);
  Assert.AreEqual<TAtlasSplitNoteLevel>(TAtlasSplitNoteLevel.Warning, mNote.Level);
  Assert.StartsWith('1 Änderungsliste angelegt.', mNote.Text);
  Assert.Contains(mNote.Text, 'wie sie sind. In keine Liste kommen: A.pas, B.pas. Dateien aus neuen');
  mNote := TAtlasCommitSplitCells.CreatedNote(TAtlasVcsKind.Svn, 0, mResult);
  Assert.StartsWith('In keine Liste kommen: A.pas, B.pas.', mNote.Text);
end;

procedure TAtlasCommitSplitCellsTests.ApplyNoteNamesProblem;
var
  mResult: TAtlasVcsSplitResult;
  mProblem: TAtlasVcsSplitProblem;
  mTexts: THashSet<string>;
begin
  mResult := Default(TAtlasVcsSplitResult);
  mResult.FailedCommit := 2;
  mResult.Details := 'pre-commit: Zeile zu lang.'#10;
  mTexts := THashSet<string>.Create;
  try
    for mProblem in [TAtlasVcsSplitProblem.Changed .. TAtlasVcsSplitProblem.NotRestored,
      TAtlasVcsSplitProblem.Interrupted, TAtlasVcsSplitProblem.HeadMoved] do
    begin
      mResult.Problem := mProblem;
      Assert.IsTrue(mTexts.Add(TAtlasCommitSplitCells.ApplyNote(TAtlasVcsKind.Git, mResult).Text));
    end;
  finally
    mTexts.Free;
  end;
  mResult.Problem := TAtlasVcsSplitProblem.Rejected;
  Assert.AreEqual('Commit 3 wurde abgelehnt (pre-commit: Zeile zu lang). Es ist alles wieder wie vorher.',
    TAtlasCommitSplitCells.ApplyNote(TAtlasVcsKind.Git, mResult).Text);
  mResult.FailedCommit := -1;
  mResult.Details := '';
  Assert.AreEqual('Das Anlegen wurde abgelehnt (svn). Es ist alles wieder wie vorher.',
    TAtlasCommitSplitCells.ApplyNote(TAtlasVcsKind.Svn, mResult).Text);
end;

procedure TAtlasCommitSplitCellsTests.ApplyNoteNamesChangedFiles;
var
  mResult: TAtlasVcsSplitResult;
begin
  mResult := Default(TAtlasVcsSplitResult);
  mResult.Problem := TAtlasVcsSplitProblem.Changed;
  Assert.StartsWith('Die Dateien haben sich', TAtlasCommitSplitCells.ApplyNote(TAtlasVcsKind.Git, mResult).Text);
  mResult.Details := TTestData.Native('C:\k\Lager.pas');
  Assert.StartsWith('Lager.pas hat sich', TAtlasCommitSplitCells.ApplyNote(TAtlasVcsKind.Git, mResult).Text);
  mResult.Problem := TAtlasVcsSplitProblem.HookChanged;
  mResult.ChangedFiles := TArray<string>.Create(TTestData.Native('C:\k\A.pas'), TTestData.Native('C:\k\B.pas'));
  mResult.Backup := 'refs/atlas/x';
  Assert.AreEqual('Ein Hook hat den Inhalt von Commit 1 geändert. Commits und Index sind wieder wie vorher. ' +
    'Seitdem geändert: A.pas, B.pas. Der Stand davor liegt unter refs/atlas/x.',
    TAtlasCommitSplitCells.ApplyNote(TAtlasVcsKind.Git, mResult).Text);
  mResult.ChangedFiles := nil;
  mResult.Problem := TAtlasVcsSplitProblem.NotRestored;
  Assert.EndsWith('Der Stand davor liegt unter refs/atlas/x.',
    TAtlasCommitSplitCells.ApplyNote(TAtlasVcsKind.Git, mResult).Text);
end;

procedure TAtlasCommitSplitCellsTests.ApplyNoteNamesForeignCommit;
var
  mResult: TAtlasVcsSplitResult;
  mText: string;
begin
  mResult := Default(TAtlasVcsSplitResult);
  mResult.Problem := TAtlasVcsSplitProblem.HeadMoved;
  mResult.Backup := 'refs/atlas/x';
  mResult.NotInBackup := TArray<string>.Create(TTestData.Native('C:\k\Fremd\'));
  mText := TAtlasCommitSplitCells.ApplyNote(TAtlasVcsKind.Git, mResult).Text;
  Assert.StartsWith('Beim Anlegen kam ein fremder Commit dazu', mText);
  Assert.DoesNotContain(mText, 'wieder wie vorher');
  Assert.EndsWith('liegt unter refs/atlas/x. Dort fehlt, weil git es nicht lesen konnte: Fremd.', mText);
end;

procedure TAtlasCommitSplitCellsTests.ApplyNoteShortensDetails;
var
  mResult: TAtlasVcsSplitResult;
  mText: string;
begin
  mResult := Default(TAtlasVcsSplitResult);
  mResult.Problem := TAtlasVcsSplitProblem.Rejected;
  mResult.Details := 'eins'#13#10'zwei ' + StringOfChar('x', 500);
  mText := TAtlasCommitSplitCells.ApplyNote(TAtlasVcsKind.Git, mResult).Text;
  Assert.Contains(mText, '(eins zwei xxx');
  Assert.Contains(mText, 'x …)');
  Assert.IsTrue(mText.Length < 300);
end;

procedure TAtlasCommitSplitCellsTests.UndoNoteNamesProblem;
var
  mResult: TAtlasVcsSplitResult;
  mProblem: TAtlasVcsSplitProblem;
  mTexts: THashSet<string>;
begin
  mTexts := THashSet<string>.Create;
  try
    mResult := Default(TAtlasVcsSplitResult);
    for mProblem in [TAtlasVcsSplitProblem.Busy, TAtlasVcsSplitProblem.Rejected,
      TAtlasVcsSplitProblem.NotRestored .. TAtlasVcsSplitProblem.Nothing] do
    begin
      mResult.Problem := mProblem;
      Assert.AreEqual<TAtlasSplitNoteLevel>(TAtlasSplitNoteLevel.Error, TAtlasCommitSplitCells.UndoNote(mResult).Level);
      Assert.IsTrue(mTexts.Add(TAtlasCommitSplitCells.UndoNote(mResult).Text));
    end;
  finally
    mTexts.Free;
  end;
end;

procedure TAtlasCommitSplitCellsTests.OutcomeNoteNamesTool;
begin
  Assert.StartsWith('git wurde nicht gefunden', TAtlasCommitSplitCells.OutcomeNote(TAtlasVcsKind.Git,
    TAtlasVcsOutcome.ToolMissing).Text);
  Assert.AreEqual('svn hat nicht rechtzeitig geantwortet.', TAtlasCommitSplitCells.OutcomeNote(TAtlasVcsKind.Svn,
    TAtlasVcsOutcome.TimedOut).Text);
  Assert.AreEqual('git hat den Aufruf abgelehnt.', TAtlasCommitSplitCells.OutcomeNote(TAtlasVcsKind.Git,
    TAtlasVcsOutcome.Failed).Text);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCommitSplitCellsTests);

end.
