unit Atlas.IDE.VersionControl.WorkingCopies.Hosting.Cells.Tests;

// Zellen und Meldungen des Fensters „Arbeitskopien“ ohne VCL (#3990): Spalten je Zeile, Meldung nach dem
// Aktualisieren, Frage vor dem Festschreiben und Name einer Zeile.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasVcsWorkingCopyCellsTests = class
  private
    FLanguage: TAtlasLanguage;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure MainRowOfSvn;
    [Test]
    procedure NestedRowsAreIndented;
    [Test]
    procedure PathOfForeignAndGitRows;
    [Test]
    procedure RevisionByKindAndState;
    [Test]
    procedure ChangedWhileLoading;
    [Test]
    procedure IncomingByState;
    [Test]
    procedure PullMessagePerOutcome;
    [Test]
    procedure PinQuestionNamesCopyRevisionAndOwner;
    [Test]
    procedure PinQuestionWithoutPinnableRow;
    [Test]
    procedure RowNameFallsBackToName;
  end;

implementation

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Internals.SvnExternals,
  Atlas.VersionControl.Repository.WorkingCopies,
  Atlas.IDE.VersionControl.WorkingCopies.Hosting.Cells;

const
  cRepository = 'https://svn.firma.local/repo';
  cDefinition = '^/Packages/Basis/trunk Basis'#10'-r 4711 ^/Packages/Kunden/trunk Kunden'#10;
  cMark = #$2514' ';

function Root: string;
begin
  Result := PathDelim + 'projekte' + PathDelim + 'kasse';
end;

function Row(AKind: TAtlasVcsWorkingCopyKind; const APath, ARepositoryPath: string): TAtlasVcsWorkingCopyRow;
begin
  Result := TAtlasVcsWorkingCopyRow.Make(AKind, Root, APath);
  Result.RepositoryPath := ARepositoryPath;
end;

/// <summary>SVN-Liste mit den Externals aus cDefinition, deren Eigentümer AOwner ist ('' = Wurzel); Basis hat
/// schon eine Revision (festschreibbar), Kunden ist fest.</summary>
function SvnList(const AOwner: string): TAtlasVcsWorkingCopyList;
begin
  Result := TAtlasVcsWorkingCopyList.Empty;
  Result.Kind := TAtlasVcsKind.Svn;
  Result.Root := Root;
  Result.Outcome := TAtlasVcsOutcome.Ok;
  Result.Definitions := TArray<TAtlasVcsSvnExternalDefinition>.Create(TAtlasVcsSvnExternalDefinition.Make(AOwner,
    cDefinition));
  Result.Externals := TAtlasSvnExternals.ParseAll(Result.Definitions, cRepository + '/Kasse/trunk', cRepository);
  Result.Rows := TAtlasVcsWorkingCopies.FromSvn(Root, 'Kasse/trunk', '48231', Result.Externals, '');
  Result.Rows[1].Revision := '48211';
end;

{ TAtlasVcsWorkingCopyCellsTests }

procedure TAtlasVcsWorkingCopyCellsTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasVcsWorkingCopyCellsTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasVcsWorkingCopyCellsTests.MainRowOfSvn;
var
  mRow: TAtlasVcsWorkingCopyRow;
  mCells: TArray<string>;
begin
  mRow := Row(TAtlasVcsWorkingCopyKind.Main, '', 'Kasse/branches/KASSE-42');
  mRow.Revision := '48231';
  mRow.Changed := 2;
  mRow.Loaded := True;
  mCells := TAtlasVcsWorkingCopyCells.Cells(TAtlasVcsKind.Svn, mRow, 'Kasse', False);
  Assert.AreEqual(TAtlasVcsWorkingCopyCells.cColumnCount, Integer(Length(mCells)));
  Assert.AreEqual('Kasse', mCells[0], 'Wurzel unter dem Namen');
  Assert.AreEqual('^/Kasse/branches/KASSE-42', mCells[1]);
  Assert.AreEqual('r48231', mCells[2]);
  Assert.AreEqual('2', mCells[3]);
  Assert.AreEqual('auf Klick', mCells[4], 'Server nie von selbst fragen');
end;

procedure TAtlasVcsWorkingCopyCellsTests.NestedRowsAreIndented;
var
  mRow: TAtlasVcsWorkingCopyRow;
begin
  mRow := Row(TAtlasVcsWorkingCopyKind.External, 'Packages/Basis', 'Packages/Basis/trunk');
  mRow.Depth := 1;
  Assert.AreEqual(cMark + 'Packages\Basis', TAtlasVcsWorkingCopyCells.Cells(TAtlasVcsKind.Svn, mRow, 'Kasse',
    False)[0], 'erste Ebene ohne Einzug');
  mRow.Depth := 3;
  Assert.AreEqual('        ' + cMark + 'Packages\Basis', TAtlasVcsWorkingCopyCells.Cells(TAtlasVcsKind.Svn, mRow,
    'Kasse', False)[0], 'je weitere Ebene vier Leerzeichen');
end;

procedure TAtlasVcsWorkingCopyCellsTests.PathOfForeignAndGitRows;
var
  mRow: TAtlasVcsWorkingCopyRow;
begin
  mRow := Row(TAtlasVcsWorkingCopyKind.External, 'Fremd', 'Packages/Fremd/trunk');
  mRow.Url := 'https://svn.lieferant.de/k/trunk';
  Assert.AreEqual('anderes Repository: https://svn.lieferant.de/k/trunk', TAtlasVcsWorkingCopyCells.Cells(
    TAtlasVcsKind.Svn, mRow, 'Kasse', False)[1], 'URL vor dem Pfad');
  mRow := Row(TAtlasVcsWorkingCopyKind.Main, '', 'feature/12-x');
  Assert.AreEqual('feature/12-x', TAtlasVcsWorkingCopyCells.Cells(TAtlasVcsKind.Git, mRow, 'Kasse', False)[1],
    'Git: Branch ohne ^/');
  mRow := Row(TAtlasVcsWorkingCopyKind.External, 'Leer', '');
  Assert.AreEqual('', TAtlasVcsWorkingCopyCells.Cells(TAtlasVcsKind.Svn, mRow, 'Kasse', False)[1],
    'ohne Pfad kein ^/');
end;

procedure TAtlasVcsWorkingCopyCellsTests.RevisionByKindAndState;
var
  mRow: TAtlasVcsWorkingCopyRow;
begin
  mRow := Row(TAtlasVcsWorkingCopyKind.External, 'Kunden', 'Packages/Kunden/trunk');
  Assert.AreEqual('wird ermittelt …', TAtlasVcsWorkingCopyCells.Cells(TAtlasVcsKind.Svn, mRow, 'Kasse', False)[2]);
  mRow.Loaded := True;
  Assert.AreEqual('', TAtlasVcsWorkingCopyCells.Cells(TAtlasVcsKind.Svn, mRow, 'Kasse', False)[2],
    'geladen ohne Revision');
  mRow.Fixed := True;
  mRow.FixedRevision := '4711';
  Assert.AreEqual('r4711 · fest', TAtlasVcsWorkingCopyCells.Cells(TAtlasVcsKind.Svn, mRow, 'Kasse', False)[2],
    'feste Revision, solange die Arbeitskopie keine meldet');
  mRow.Revision := '4712';
  Assert.AreEqual('r4712 · fest', TAtlasVcsWorkingCopyCells.Cells(TAtlasVcsKind.Svn, mRow, 'Kasse', False)[2],
    'Revision der Arbeitskopie zuerst');
  mRow := Row(TAtlasVcsWorkingCopyKind.Main, '', 'main');
  mRow.Loaded := True;
  mRow.Revision := 'abc1234';
  Assert.AreEqual('abc1234', TAtlasVcsWorkingCopyCells.Cells(TAtlasVcsKind.Git, mRow, 'Kasse', False)[2],
    'Git ohne r');
end;

procedure TAtlasVcsWorkingCopyCellsTests.ChangedWhileLoading;
var
  mRow: TAtlasVcsWorkingCopyRow;
begin
  mRow := Row(TAtlasVcsWorkingCopyKind.Submodule, 'lib', '');
  Assert.AreEqual('wird ermittelt …', TAtlasVcsWorkingCopyCells.Cells(TAtlasVcsKind.Git, mRow, 'Kasse', False)[3]);
  mRow.Loaded := True;
  Assert.AreEqual('', TAtlasVcsWorkingCopyCells.Cells(TAtlasVcsKind.Git, mRow, 'Kasse', False)[3],
    'geladen, Änderungen noch offen');
  mRow.Changed := 0;
  Assert.AreEqual('0', TAtlasVcsWorkingCopyCells.Cells(TAtlasVcsKind.Git, mRow, 'Kasse', False)[3],
    'null Änderungen sind eine Zahl');
end;

procedure TAtlasVcsWorkingCopyCellsTests.IncomingByState;
var
  mRow: TAtlasVcsWorkingCopyRow;
begin
  mRow := Row(TAtlasVcsWorkingCopyKind.External, 'Basis', 'Packages/Basis/trunk');
  mRow.Incoming := 0;
  Assert.AreEqual('prüft …', TAtlasVcsWorkingCopyCells.Cells(TAtlasVcsKind.Svn, mRow, 'Kasse', True)[4],
    'Prüfen geht vor der alten Zahl');
  Assert.AreEqual('0', TAtlasVcsWorkingCopyCells.Cells(TAtlasVcsKind.Svn, mRow, 'Kasse', False)[4]);
  mRow.Incoming := -1;
  mRow.Outcome := TAtlasVcsOutcome.LoginNeeded;
  Assert.AreEqual(AtlasVcsOutcomeName(TAtlasVcsOutcome.LoginNeeded), TAtlasVcsWorkingCopyCells.Cells(
    TAtlasVcsKind.Svn, mRow, 'Kasse', False)[4], 'Fehler beim Prüfen');
  mRow.Outcome := TAtlasVcsOutcome.Ok;
  Assert.AreEqual('', TAtlasVcsWorkingCopyCells.Cells(TAtlasVcsKind.Git, mRow, 'Kasse', False)[4],
    'Git fragt keinen Server');
  mRow.RepositoryPath := '';
  Assert.AreEqual('', TAtlasVcsWorkingCopyCells.Cells(TAtlasVcsKind.Svn, mRow, 'Kasse', False)[4],
    'fremdes Repository ohne Pfad');
end;

procedure TAtlasVcsWorkingCopyCellsTests.PullMessagePerOutcome;
begin
  Assert.AreEqual('Atlas: Kasse aktualisiert.', TAtlasVcsWorkingCopyCells.PullMessage(TAtlasPullOutcome.Updated,
    TAtlasVcsOutcome.Ok, 'Kasse'));
  Assert.AreEqual('Atlas: Kasse ist aktuell.', TAtlasVcsWorkingCopyCells.PullMessage(TAtlasPullOutcome.UpToDate,
    TAtlasVcsOutcome.Ok, 'Kasse'));
  Assert.AreEqual(TAtlasStrings.Fmt(TAtlasTextId.WelcomeQuickMsgPullBlocked, ['Kasse']),
    TAtlasVcsWorkingCopyCells.PullMessage(TAtlasPullOutcome.Blocked, TAtlasVcsOutcome.Failed, 'Kasse'));
  Assert.AreEqual(TAtlasStrings.Fmt(TAtlasTextId.WelcomeQuickMsgPullLogin, ['Kasse']),
    TAtlasVcsWorkingCopyCells.PullMessage(TAtlasPullOutcome.Failed, TAtlasVcsOutcome.LoginNeeded, 'Kasse'),
    'Anmeldung fehlt');
  Assert.AreEqual(Format('Atlas: Aktualisieren von Kasse gescheitert: %s.', [AtlasVcsOutcomeName(
    TAtlasVcsOutcome.TimedOut)]), TAtlasVcsWorkingCopyCells.PullMessage(TAtlasPullOutcome.NoWorkingCopy,
    TAtlasVcsOutcome.TimedOut, 'Kasse'), 'sonst mit Grund');
end;

procedure TAtlasVcsWorkingCopyCellsTests.PinQuestionNamesCopyRevisionAndOwner;
var
  mText: string;
begin
  Assert.IsTrue(TAtlasVcsWorkingCopyCells.PinQuestion(SvnList(''), 1, 'Kasse', mText));
  Assert.AreEqual('Basis auf r48211 festschreiben?'#13#10#13#10'Atlas ändert svn:externals in „Kasse“ nur in ' +
    'der Arbeitskopie; committen musst du selbst.', StringReplace(mText, sLineBreak, #13#10, [rfReplaceAll]),
    'Eigentümer Wurzel: Name des Projekts');
  Assert.IsTrue(TAtlasVcsWorkingCopyCells.PinQuestion(SvnList('Packages/Sub'), 1, 'Kasse', mText));
  Assert.IsTrue(Pos('„Packages\Sub“', mText) > 0, 'Eigentümer mit \ wie im Explorer: ' + mText);
end;

procedure TAtlasVcsWorkingCopyCellsTests.PinQuestionWithoutPinnableRow;
var
  mText: string;
begin
  mText := 'alt';
  Assert.IsFalse(TAtlasVcsWorkingCopyCells.PinQuestion(SvnList(''), 2, 'Kasse', mText), 'schon fest');
  Assert.AreEqual('', mText);
  Assert.IsFalse(TAtlasVcsWorkingCopyCells.PinQuestion(SvnList(''), 0, 'Kasse', mText), 'Wurzel');
  Assert.IsFalse(TAtlasVcsWorkingCopyCells.PinQuestion(SvnList(''), 9, 'Kasse', mText), 'keine Zeile');
end;

procedure TAtlasVcsWorkingCopyCellsTests.RowNameFallsBackToName;
var
  mList: TAtlasVcsWorkingCopyList;
begin
  mList := SvnList('');
  Assert.AreEqual('Kasse', TAtlasVcsWorkingCopyCells.RowName(mList, 0, 'Kasse'), 'Wurzel');
  Assert.AreEqual('Basis', TAtlasVcsWorkingCopyCells.RowName(mList, 1, 'Kasse'));
  Assert.AreEqual('Kunden', TAtlasVcsWorkingCopyCells.RowName(mList, High(mList.Rows), 'Kasse'), 'letzte Zeile');
  Assert.AreEqual('Kasse', TAtlasVcsWorkingCopyCells.RowName(mList, -1, 'Kasse'), 'vor der ersten Zeile');
  Assert.AreEqual('Kasse', TAtlasVcsWorkingCopyCells.RowName(mList, Length(mList.Rows), 'Kasse'),
    'hinter der letzten Zeile');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasVcsWorkingCopyCellsTests);

end.
