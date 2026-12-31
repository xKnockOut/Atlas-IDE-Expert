/// <summary>Inhalt des Fensters „Atlas-Branches“ ohne VCL (#2586): Zellen, Statuszeile, Gründe und Texte des
/// Dialogs.</summary>
unit Atlas.IDE.VersionControl.BranchOverview.Hosting.Cells.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  /// <summary>TAtlasBranchOverviewCells.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasBranchOverviewCellsTests = class
  private
    FLanguage: TAtlasLanguage;
  public
    /// <summary>Deutsche Texte für die Vergleiche.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Sprache zurücksetzen.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Name, Stand, Abstand, Zeit, Autor und Issue eines Branchs.</summary>
    [Test]
    procedure CellsOfBranch;
    /// <summary>Der Stand nennt alles, was fürs Löschen zählt.</summary>
    [Test]
    procedure StateNamesWhatMatters;
    /// <summary>Vor der Messung und nach einer gescheiterten steht nie „0“.</summary>
    [Test]
    procedure UnmeasuredBranchHasNoNumbers;
    /// <summary>Statuszeile je Art und während der Messung.</summary>
    [Test]
    procedure StatusLine;
    /// <summary>Ein Branch steht in der Einzahl; ohne Basis sagt die Zeile, was zu tun ist.</summary>
    [Test]
    procedure StatusLineOfOneBranchAndWithoutBase;
    /// <summary>Frage vor dem Umschalten: eine, mehrere und nicht feststellbare Änderungen.</summary>
    [Test]
    procedure SwitchQuestion;
    /// <summary>Hinweis statt der Liste, je nachdem, was fehlt.</summary>
    [Test]
    procedure NoticeNamesReason;
    /// <summary>Leertext: keine Branches oder keiner passt.</summary>
    [Test]
    procedure EmptyText;
    /// <summary>Grund, warum sich ein Branch nicht löschen lässt.</summary>
    [Test]
    procedure BlockText;
    /// <summary>Überschrift des Dialogs mit Einzahl, Mehrzahl und Server.</summary>
    [Test]
    procedure DeleteHeader;
    /// <summary>Befehle des Dialogs im Klartext.</summary>
    [Test]
    procedure CommandText;
    /// <summary>Meldung nach dem Löschen nennt gescheiterte Branches und die Liste.</summary>
    [Test]
    procedure DeleteMessage;
    /// <summary>Nicht geschriebene Liste und seit der Vorschau geänderte Branches bekommen eine eigene Meldung.
    /// </summary>
    [Test]
    procedure DeleteMessagesWithoutDeletion;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Branches,
  Atlas.IDE.VersionControl.BranchOverview.Contract,
  Atlas.IDE.VersionControl.BranchOverview.Hosting.Cells;

/// <summary>Daten mit dem einen Branch AName im Stand AState.</summary>
function One(const AName: string; AState: TAtlasVcsBranchMergeState): TAtlasBranchOverviewData;
begin
  Result := Default(TAtlasBranchOverviewData);
  Result.Kind := TAtlasVcsKind.Git;
  Result.Root := 'Kasse';
  Result.Main := 'main';
  Result.Base := 'main';
  SetLength(Result.Branches, 1);
  Result.Branches[0].Name := AName;
  Result.Branches[0].LocalName := AName;
  Result.Branches[0].State := AState;
  Result.Branches[0].Ahead := 2;
  Result.Branches[0].Behind := 41;
end;

/// <summary>Zellen des ersten Branchs nach der Messung.</summary>
function CellsOf(const AData: TAtlasBranchOverviewData): TArray<string>;
begin
  Result := TAtlasBranchOverviewCells.Cells(AData, 0, TAtlasBranchRole.Branch, False);
end;

/// <summary>Zelle „Stand“ des ersten Branchs in der Rolle ARole.</summary>
function State(const AData: TAtlasBranchOverviewData; ARole: TAtlasBranchRole): string;
begin
  Result := TAtlasBranchOverviewCells.Cells(AData, 0, ARole, False)[1];
end;

{ TAtlasBranchOverviewCellsTests }

procedure TAtlasBranchOverviewCellsTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasBranchOverviewCellsTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasBranchOverviewCellsTests.CellsOfBranch;
var
  mData: TAtlasBranchOverviewData;
  mWhen: TDateTime;
begin
  mWhen := EncodeDate(2026, 12, 21) + EncodeTime(9, 12, 0, 0);
  mData := One('fix/beleg-44', TAtlasVcsBranchMergeState.Unmerged);
  mData.Branches[0].TipDate := TTimeZone.Local.ToUniversalTime(mWhen);
  mData.Branches[0].Author := 'Jonas';
  SetLength(mData.Issues, 1);
  mData.Issues[0].Key := '#44';
  Assert.AreEqual('fix/beleg-44|2 nicht gemergt|2|41|2026-12-21 09:12|Jonas|#44',
    string.Join('|', CellsOf(mData)));
  mData.Branches[0].TipDate := 0;
  mData.Issues := nil;
  Assert.AreEqual('fix/beleg-44|2 nicht gemergt|2|41||Jonas|',
    string.Join('|', CellsOf(mData)));
  Assert.AreEqual(TAtlasBranchOverviewCells.cColumnCount, Integer(Length(CellsOf(mData))));
end;

procedure TAtlasBranchOverviewCellsTests.StateNamesWhatMatters;
var
  mData: TAtlasBranchOverviewData;
begin
  mData := One('x', TAtlasVcsBranchMergeState.Contained);
  Assert.AreEqual('gemergt', State(mData, TAtlasBranchRole.Branch));
  mData.Branches[0].Gone := True;
  Assert.AreEqual('gemergt · auf dem Server gelöscht', State(mData, TAtlasBranchRole.Branch));
  mData.Branches[0].Gone := False;
  mData.Branches[0].Worktree := 'D:\wt\38';
  Assert.AreEqual('gemergt · ausgecheckt in D:\wt\38', State(mData, TAtlasBranchRole.Branch));
  mData := One('x', TAtlasVcsBranchMergeState.Equivalent);
  Assert.AreEqual('gleichwertig enthalten', State(mData, TAtlasBranchRole.Branch));
  mData.Branches[0].State := TAtlasVcsBranchMergeState.Unused;
  Assert.AreEqual('ohne eigene Commits', State(mData, TAtlasBranchRole.Branch));
  mData.Branches[0].State := TAtlasVcsBranchMergeState.Equivalent;
  mData.Branches[0].Current := True;
  Assert.AreEqual('aktueller Branch · gleichwertig enthalten', State(mData, TAtlasBranchRole.Branch));
  mData := One('main', TAtlasVcsBranchMergeState.Contained);
  Assert.AreEqual('Hauptbranch', State(mData, TAtlasBranchRole.Main), 'gegen sich selbst ist er nicht „gemergt“');
  mData.Branches[0].Current := True;
  Assert.AreEqual('aktueller Branch · Hauptbranch', State(mData, TAtlasBranchRole.Main));
  Assert.AreEqual('aktueller Branch · Basis', State(mData, TAtlasBranchRole.Base));
end;

procedure TAtlasBranchOverviewCellsTests.UnmeasuredBranchHasNoNumbers;
var
  mData: TAtlasBranchOverviewData;
  mCells: TArray<string>;
begin
  mData := One('x', TAtlasVcsBranchMergeState.Unknown);
  mData.Branches[0].Ahead := -1;
  mData.Branches[0].Behind := -1;
  mCells := TAtlasBranchOverviewCells.Cells(mData, 0, TAtlasBranchRole.Branch, True);
  Assert.AreEqual('wird ermittelt …', mCells[1]);
  Assert.AreEqual('', mCells[2]);
  Assert.AreEqual('', mCells[3]);
  Assert.AreEqual('nicht ermittelt', State(mData, TAtlasBranchRole.Branch));
end;

procedure TAtlasBranchOverviewCellsTests.StatusLine;
var
  mData: TAtlasBranchOverviewData;
  mCounts: TAtlasBranchCounts;
begin
  mData := One('x', TAtlasVcsBranchMergeState.Contained);
  mCounts := Default(TAtlasBranchCounts);
  mCounts.Total := 8;
  mCounts.Merged := 3;
  mCounts.Equivalent := 1;
  mCounts.Unknown := 2;
  Assert.AreEqual('Kasse (Git) · 8 Branches · 3 gemergt · 1 gleichwertig',
    TAtlasBranchOverviewCells.Status(mData, 'Kasse', mCounts, False));
  Assert.AreEqual('Kasse (Git) · 8 Branches · 3 gemergt · 1 gleichwertig · 2 werden ermittelt …',
    TAtlasBranchOverviewCells.Status(mData, 'Kasse', mCounts, True));
  mData.Kind := TAtlasVcsKind.Svn;
  mData.SvnFolder := 'Kasse/branches';
  Assert.AreEqual('Kasse (SVN) · ^/Kasse/branches · 8 Branches · 3 gemergt',
    TAtlasBranchOverviewCells.Status(mData, 'Kasse', mCounts, False));
  mData.SvnFolder := 'B%C3%BCro%20neu/branches';
  Assert.AreEqual('Kasse (SVN) · ^/Büro neu/branches · 8 Branches · 3 gemergt',
    TAtlasBranchOverviewCells.Status(mData, 'Kasse', mCounts, False));
end;

procedure TAtlasBranchOverviewCellsTests.StatusLineOfOneBranchAndWithoutBase;
var
  mData: TAtlasBranchOverviewData;
  mCounts: TAtlasBranchCounts;
begin
  mData := One('x', TAtlasVcsBranchMergeState.Contained);
  mCounts := Default(TAtlasBranchCounts);
  mCounts.Total := 1;
  mCounts.Unknown := 1;
  Assert.AreEqual('Kasse (Git) · 1 Branch · 0 gemergt · 0 gleichwertig · 1 wird ermittelt …',
    TAtlasBranchOverviewCells.Status(mData, 'Kasse', mCounts, True));
  mData.Main := '';
  mData.Base := '';
  mCounts.Total := 2;
  mCounts.Unknown := 2;
  Assert.AreEqual('Kasse (Git) · 2 Branches · 0 gemergt · 0 gleichwertig · kein Hauptbranch erkannt, unter „Basis“ ' +
    'einen Branch wählen', TAtlasBranchOverviewCells.Status(mData, 'Kasse', mCounts, True));
  mData.Kind := TAtlasVcsKind.Svn;
  mData.SvnFolder := 'Kasse/branches';
  mData.Base := 'trunk';
  mCounts.Total := 1;
  Assert.AreEqual('Kasse (SVN) · ^/Kasse/branches · 1 Branch · 0 gemergt',
    TAtlasBranchOverviewCells.Status(mData, 'Kasse', mCounts, False));
end;

procedure TAtlasBranchOverviewCellsTests.SwitchQuestion;
begin
  Assert.AreEqual('Auf fix/a umschalten? Eine geänderte Datei der Arbeitskopie wandert mit.',
    TAtlasBranchOverviewCells.SwitchQuestion('fix/a', 1));
  Assert.AreEqual('Auf fix/a umschalten? 3 geänderte Dateien der Arbeitskopie wandern mit.',
    TAtlasBranchOverviewCells.SwitchQuestion('fix/a', 3));
  Assert.IsTrue(TAtlasBranchOverviewCells.SwitchQuestion('fix/a', -1).Contains('nicht feststellen'));
end;

procedure TAtlasBranchOverviewCellsTests.NoticeNamesReason;
var
  mData: TAtlasBranchOverviewData;

  function Notice(AKind: TAtlasVcsKind; AOutcome: TAtlasVcsOutcome): string;
  begin
    mData.Kind := AKind;
    mData.Outcome := AOutcome;
    Result := TAtlasBranchOverviewCells.Notice(mData);
  end;

begin
  mData := Default(TAtlasBranchOverviewData);
  mData.SvnFolder := 'Kasse/branches';
  Assert.AreEqual('', Notice(TAtlasVcsKind.Git, TAtlasVcsOutcome.Ok));
  Assert.Contains(Notice(TAtlasVcsKind.None, TAtlasVcsOutcome.NoWorkingCopy), 'keiner Arbeitskopie');
  Assert.StartsWith('git wurde nicht gefunden', Notice(TAtlasVcsKind.Git, TAtlasVcsOutcome.ToolMissing));
  Assert.StartsWith('svn wurde nicht gefunden', Notice(TAtlasVcsKind.Svn, TAtlasVcsOutcome.ToolMissing));
  Assert.EndsWith('Anmeldung am Server nötig.', Notice(TAtlasVcsKind.Svn, TAtlasVcsOutcome.LoginNeeded));
  Assert.EndsWith('Zeitlimit abgelaufen.', Notice(TAtlasVcsKind.Svn, TAtlasVcsOutcome.TimedOut));
  Assert.EndsWith('git hat es abgelehnt.', Notice(TAtlasVcsKind.Git, TAtlasVcsOutcome.Failed));
  mData.SvnFolder := '';
  Assert.StartsWith('Der Ort der Branches', Notice(TAtlasVcsKind.Svn, TAtlasVcsOutcome.Failed));
end;

procedure TAtlasBranchOverviewCellsTests.EmptyText;
var
  mData: TAtlasBranchOverviewData;
begin
  mData := One('main', TAtlasVcsBranchMergeState.Contained);
  Assert.StartsWith('Kein Branch passt', TAtlasBranchOverviewCells.EmptyText(mData));
  mData.Branches := nil;
  Assert.StartsWith('Neben dem Hauptbranch', TAtlasBranchOverviewCells.EmptyText(mData));
end;

procedure TAtlasBranchOverviewCellsTests.BlockText;
var
  mBlock: TAtlasVcsCleanupBlock;
begin
  Assert.AreEqual('', TAtlasBranchOverviewCells.BlockText(TAtlasVcsCleanupBlock.None));
  for mBlock := TAtlasVcsCleanupBlock.Current to TAtlasVcsCleanupBlock.Unknown do
  begin
    Assert.AreNotEqual('', TAtlasBranchOverviewCells.BlockText(mBlock));
  end;
  Assert.AreEqual('Der Branch ist in einem anderen Ordner ausgecheckt.',
    TAtlasBranchOverviewCells.BlockText(TAtlasVcsCleanupBlock.Worktree));
  Assert.AreEqual('', TAtlasBranchOverviewCells.BlockText(TAtlasVcsCleanupBlock.RemoteNotIncluded),
    'erst im Dialog zu entscheiden');
end;

procedure TAtlasBranchOverviewCellsTests.DeleteHeader;
begin
  Assert.AreEqual('So wird kein Branch gelöscht:', TAtlasBranchOverviewCells.DeleteHeader(TAtlasVcsKind.Git, 0));
  Assert.AreEqual('1 Branch wird gelöscht:', TAtlasBranchOverviewCells.DeleteHeader(TAtlasVcsKind.Git, 1));
  Assert.AreEqual('3 Branches werden gelöscht:', TAtlasBranchOverviewCells.DeleteHeader(TAtlasVcsKind.Git, 3));
  Assert.AreEqual('1 Branch wird auf dem Server gelöscht:',
    TAtlasBranchOverviewCells.DeleteHeader(TAtlasVcsKind.Svn, 1));
  Assert.AreEqual('3 Branches werden auf dem Server gelöscht:',
    TAtlasBranchOverviewCells.DeleteHeader(TAtlasVcsKind.Svn, 3));
end;

procedure TAtlasBranchOverviewCellsTests.CommandText;
begin
  Assert.AreEqual('git branch -d a'#13#10'git push origin --delete refs/heads/a',
    TAtlasBranchOverviewCells.CommandText(TAtlasVcsKind.Git, [TAtlasVcsBranchStep.Make(['branch', '-d', 'a'], False,
    False), TAtlasVcsBranchStep.Make(['push', 'origin', '--delete', 'refs/heads/a'], True, True)]));
  Assert.AreEqual('', TAtlasBranchOverviewCells.CommandText(TAtlasVcsKind.Git, nil));
end;

procedure TAtlasBranchOverviewCellsTests.DeleteMessage;
var
  mRun: TAtlasBranchDeleteRun;
begin
  mRun := Default(TAtlasBranchDeleteRun);
  mRun.Reason := TAtlasVcsOutcome.Ok;
  mRun.Deleted := 3;
  Assert.AreEqual('Atlas: 3 Branches gelöscht. Wiederherstellungsliste: L.txt',
    TAtlasBranchOverviewCells.DeleteMessage(TAtlasVcsKind.Git, mRun, 'L.txt'));
  mRun.Deleted := 1;
  Assert.AreEqual('Atlas: 1 Branch gelöscht. Wiederherstellungsliste: L.txt',
    TAtlasBranchOverviewCells.DeleteMessage(TAtlasVcsKind.Git, mRun, 'L.txt'));
  mRun.Failed := [TAtlasVcsBranchStep.Make(['branch', '-d', 'a'], False, False)];
  mRun.Skipped := 2;
  mRun.Reason := TAtlasVcsOutcome.LoginNeeded;
  Assert.AreEqual('Atlas: 1 Branch gelöscht, 3 nicht (Anmeldung am Server nötig): git branch -d a. ' +
    'Wiederherstellungsliste: L.txt', TAtlasBranchOverviewCells.DeleteMessage(TAtlasVcsKind.Git, mRun, 'L.txt'));
end;

procedure TAtlasBranchOverviewCellsTests.DeleteMessagesWithoutDeletion;
var
  mRun: TAtlasBranchDeleteRun;
begin
  mRun := Default(TAtlasBranchDeleteRun);
  mRun.Reason := TAtlasVcsOutcome.Ok;
  Assert.AreEqual('', TAtlasBranchOverviewCells.ChangedMessage(mRun));
  mRun.Changed := ['fix/a', 'fix/b'];
  Assert.AreEqual('', TAtlasBranchOverviewCells.DeleteMessage(TAtlasVcsKind.Git, mRun, 'L.txt'), 'nichts gelöscht');
  Assert.IsTrue(TAtlasBranchOverviewCells.ChangedMessage(mRun).Contains('fix/a, fix/b'),
    TAtlasBranchOverviewCells.ChangedMessage(mRun));
  mRun.SaveFailed := True;
  Assert.IsTrue(TAtlasBranchOverviewCells.DeleteMessage(TAtlasVcsKind.Git, mRun, 'L.txt').Contains('L.txt'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBranchOverviewCellsTests);

end.
