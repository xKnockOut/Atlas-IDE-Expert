/// <summary>Tests für die Entscheidungen zu Merge-Konflikten im Editor (#1892): Zuordnung der Zeilen, Änderungen je
/// Knopf, betroffene Dateien, Sprung zum nächsten Block und das Angebot nach dem letzten.</summary>
unit Atlas.IDE.VersionControl.Conflicts.Providers.Plan.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.VersionControl.Conflicts.Contract;

type
  /// <summary>Tests von TAtlasConflictPlan.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasConflictPlanTests = class
  private
    /// <summary>Prüfling.</summary>
    FPlan: IAtlasConflictPlan;
    /// <summary>Text AText nach dem Klick auf AButton im ersten Block, wie ihn der Editor danach zeigt.</summary>
    function Clicked(const AText: string; AButton: TAtlasConflictButton): string;
  public
    /// <summary>Legt den Prüfling an.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt ihn frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Jede Zeile eines Dreiwege-Blocks gehört zu Marke, eigener, Basis oder anderer Fassung.</summary>
    [Test]
    procedure AssignsEveryLine;
    /// <summary>Die Knopfzeile steht nur an der ersten Marke eines Blocks.</summary>
    [Test]
    procedure ButtonsStandAtTheFirstMarker;
    /// <summary>Jeder Knopf ergibt denselben Text wie die Korrektur des Servers; Vergleichen ändert nichts.</summary>
    [Test]
    procedure EditsMatchTheServer;
    /// <summary>Endet die Datei mit der letzten Marke, liegt keine Änderung hinter dem Text.</summary>
    [Test]
    procedure EditsStayInsideTheFile;
    /// <summary>Nur Dateien im Konflikt, sortiert, jede einmal.</summary>
    [Test]
    procedure ListsConflictedFiles;
    /// <summary>Der Puffer der offenen Datei ersetzt den Stand der Platte; eine andere Datei kommt nur mit Blöcken
    /// dazu.</summary>
    [Test]
    procedure OpenFileReplacesDisk;
    /// <summary>Sprung: erst hinter dem Cursor, dann die nächste Datei mit Blöcken, am Ende wieder vorn.</summary>
    [Test]
    procedure JumpsRoundTheFiles;
    /// <summary>Angebot nur ohne übrige Blöcke, im Konflikt und nach der Einstellung.</summary>
    [Test]
    procedure OffersResolvingAfterTheLastBlock;
    /// <summary>Eine Marke ohne vollständigen Block: Die Datei gilt nicht als gelöst, auch nicht mit always.
    /// </summary>
    [Test]
    procedure NeverOffersResolvingWithASingleMarker;
    /// <summary>Windows-Zeilenenden: Die Änderungen löschen ganze Zeilen samt #13#10.</summary>
    [Test]
    procedure EditsKeepWindowsLineBreaks;
    /// <summary>Auch eine Datei ohne Marken bleibt in der Liste, bis sie als gelöst markiert ist.</summary>
    [Test]
    procedure ListsFilesWithoutMarkers;
    /// <summary>Angehalten wird nur, was der Benutzer übersetzt.</summary>
    [Test]
    procedure ChecksOnlyRealBuilds;
    /// <summary>Geprüft werden Projektquelltext, Units und ihre Formulare, keine Ressourcen oder Packages.</summary>
    [Test]
    procedure BuildCoversForms;
    /// <summary>Mit dem Projektquelltext speichert die IDE die .dproj; andere Dateien haben keine.</summary>
    [Test]
    procedure NamesTheProjectFileSavedAlong;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.ConflictMarkers,
  Atlas.Text.ConflictMarkers.Contract,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Lsp.Contract,
  Atlas.IDE.VersionControl.Conflicts.Providers.Plan;

const
  /// <summary>Unit mit einem Block samt Basis.</summary>
  cThreeWay = 'unit A;'#10'<<<<<<< HEAD'#10'X := 1;'#10'||||||| base'#10'X := 0;'#10'======='#10'X := 2;'#10 +
    '>>>>>>> topic'#10'end.'#10;
  /// <summary>Unit ohne Block.</summary>
  cClean = 'unit A;'#10'end.'#10;
  /// <summary>Block ohne Basis.</summary>
  cBlock = '<<<<<<< HEAD'#10'X := 1;'#10'======='#10'X := 2;'#10'>>>>>>> topic'#10;
  /// <summary>Ohne Trennmarke: zwei einzelne Marken in den Zeilen 1 und 4.</summary>
  cBroken = 'unit A;'#10'<<<<<<< HEAD'#10'X := 1;'#10'X := 2;'#10'>>>>>>> topic'#10'end.'#10;

/// <summary>Änderung AKind an APath.</summary>
function Change(const APath: string; AKind: TAtlasVcsChangeKind): TAtlasVcsChange;
begin
  Result := Default(TAtlasVcsChange);
  Result.Path := APath;
  Result.Kind := AKind;
end;

/// <summary>Datei AFileName mit Blöcken ab den Zeilen ALines.</summary>
function FileWith(const AFileName: string; const ALines: TArray<Integer>): TAtlasConflictFile;
begin
  Result.FileName := AFileName;
  Result.Lines := ALines;
end;

{ TAtlasConflictPlanTests }

procedure TAtlasConflictPlanTests.Setup;
begin
  FPlan := TAtlasConflictPlan.Create;
end;

procedure TAtlasConflictPlanTests.TearDown;
begin
  FPlan := nil;
end;

function TAtlasConflictPlanTests.Clicked(const AText: string; AButton: TAtlasConflictButton): string;
var
  mLines: TArray<string>;
  mEdits: TArray<TLspTextEdit>;
  mIndex, mLine: Integer;
begin
  mLines := AText.Split([#10]);
  mEdits := FPlan.Edits(AText, FPlan.Blocks(AText)[0].StartLine, AButton);
  // Von hinten, damit die Zeilennummern der übrigen Änderungen stimmen.
  for mIndex := High(mEdits) downto 0 do
  begin
    Assert.AreEqual('', mEdits[mIndex].NewText);
    Assert.AreEqual(0, mEdits[mIndex].StartPos.Character);
    if mEdits[mIndex].EndPos.Character > 0 then
    begin
      Assert.AreEqual(Integer(Length(mLines[mEdits[mIndex].EndPos.Line])), mEdits[mIndex].EndPos.Character);
      mLines[mEdits[mIndex].EndPos.Line] := '';
    end;
    for mLine := mEdits[mIndex].StartPos.Line to mEdits[mIndex].EndPos.Line - 1 do
    begin
      Delete(mLines, mEdits[mIndex].StartPos.Line, 1);
    end;
  end;
  Result := string.Join(#10, mLines);
end;

procedure TAtlasConflictPlanTests.AssignsEveryLine;
const
  cExpected: array[0..9] of TAtlasConflictPart = (TAtlasConflictPart.None, TAtlasConflictPart.Marker,
    TAtlasConflictPart.Mine, TAtlasConflictPart.Marker, TAtlasConflictPart.Base, TAtlasConflictPart.Marker,
    TAtlasConflictPart.Theirs, TAtlasConflictPart.Marker, TAtlasConflictPart.None, TAtlasConflictPart.None);
var
  mBlocks: TArray<TConflictBlock>;
  mLine: Integer;
begin
  mBlocks := FPlan.Blocks(cThreeWay);
  for mLine := Low(cExpected) to High(cExpected) do
  begin
    Assert.AreEqual(Ord(cExpected[mLine]), Ord(FPlan.PartOf(mBlocks, mLine)), 'Zeile ' + mLine.ToString);
  end;
  Assert.AreEqual(Ord(TAtlasConflictPart.None), Ord(FPlan.PartOf(nil, 1)));
end;

procedure TAtlasConflictPlanTests.ButtonsStandAtTheFirstMarker;
var
  mBlocks: TArray<TConflictBlock>;
begin
  mBlocks := FPlan.Blocks(cThreeWay + cThreeWay);
  Assert.AreEqual(0, FPlan.BlockStartingAt(mBlocks, 1));
  Assert.AreEqual(1, FPlan.BlockStartingAt(mBlocks, 10));
  Assert.AreEqual(-1, FPlan.BlockStartingAt(mBlocks, 7));
end;

procedure TAtlasConflictPlanTests.EditsMatchTheServer;
begin
  Assert.AreEqual(TConflictMarkers.ResolveAll(cThreeWay, TConflictChoice.Mine),
    Clicked(cThreeWay, TAtlasConflictButton.Mine));
  Assert.AreEqual(TConflictMarkers.ResolveAll(cThreeWay, TConflictChoice.Theirs),
    Clicked(cThreeWay, TAtlasConflictButton.Theirs));
  Assert.AreEqual(TConflictMarkers.ResolveAll(cThreeWay, TConflictChoice.Both),
    Clicked(cThreeWay, TAtlasConflictButton.Both));
  Assert.AreEqual(0, Integer(Length(FPlan.Edits(cThreeWay, 1, TAtlasConflictButton.Compare))));
  Assert.AreEqual(0, Integer(Length(FPlan.Edits(cThreeWay, 2, TAtlasConflictButton.Mine))), 'kein Block ab Zeile 3');
end;

procedure TAtlasConflictPlanTests.EditsStayInsideTheFile;
const
  cAtEnd = 'a'#10'<<<<<<< m'#10'b'#10'======='#10'c'#10'>>>>>>> topic';
var
  mEdits: TArray<TLspTextEdit>;
begin
  mEdits := FPlan.Edits(cAtEnd, 1, TAtlasConflictButton.Mine);
  Assert.AreEqual(5, mEdits[High(mEdits)].EndPos.Line);
  Assert.AreEqual(Integer(Length('>>>>>>> topic')), mEdits[High(mEdits)].EndPos.Character);
  Assert.AreEqual('a'#10'b'#10, Clicked(cAtEnd, TAtlasConflictButton.Mine));
end;

procedure TAtlasConflictPlanTests.ListsConflictedFiles;
begin
  Assert.AreEqual('C:\p\A.pas;C:\p\B.dfm', string.Join(';', FPlan.Conflicted([
    Change('C:\p\B.dfm', TAtlasVcsChangeKind.Conflicted), Change('C:\p\M.pas', TAtlasVcsChangeKind.Modified),
    Change('C:\p\A.pas', TAtlasVcsChangeKind.Conflicted), Change('C:\P\b.DFM', TAtlasVcsChangeKind.Conflicted)])));
end;

procedure TAtlasConflictPlanTests.OpenFileReplacesDisk;
var
  mFiles: TArray<TAtlasConflictFile>;
begin
  mFiles := FPlan.WithOpen([FileWith('A.pas', [3, 9]), FileWith('B.pas', [1])], 'a.PAS', FPlan.Blocks(cThreeWay));
  Assert.AreEqual(2, Integer(Length(mFiles)));
  Assert.AreEqual(2, FPlan.Count(mFiles));
  Assert.AreEqual(1, mFiles[0].Lines[0]);
  // Alle Blöcke im Puffer gelöst: bleibt als „noch nicht als gelöst markiert“ stehen.
  mFiles := FPlan.WithOpen([FileWith('A.pas', [3])], 'A.pas', nil);
  Assert.AreEqual(1, Integer(Length(mFiles)));
  Assert.AreEqual(0, FPlan.Count(mFiles));
  // Nicht im Konflikt gemeldet, aber mit Blöcken: kommt dazu; ohne Blöcke nicht.
  Assert.AreEqual(1, Integer(Length(FPlan.WithOpen(nil, 'C.pas', FPlan.Blocks(cThreeWay)))));
  Assert.AreEqual(0, Integer(Length(FPlan.WithOpen(nil, 'C.pas', nil))));
  Assert.AreEqual(0, Integer(Length(FPlan.WithOpen(nil, '', nil))));
end;

procedure TAtlasConflictPlanTests.JumpsRoundTheFiles;
var
  mFiles: TArray<TAtlasConflictFile>;

  function Target(const AFileName: string; ALine: Integer): string;
  var
    mSpot: TAtlasConflictSpot;
  begin
    Result := '-';
    if FPlan.Next(mFiles, AFileName, ALine, mSpot) then
    begin
      Result := mSpot.FileName + ':' + mSpot.Line.ToString;
    end;
  end;

begin
  mFiles := [FileWith('A.pas', [2, 8]), FileWith('B.pas', nil), FileWith('C.pas', [5])];
  Assert.AreEqual('A.pas:2', Target('A.pas', 0));
  Assert.AreEqual('A.pas:8', Target('a.pas', 2));
  Assert.AreEqual('C.pas:5', Target('A.pas', 8));
  Assert.AreEqual('A.pas:2', Target('C.pas', 5));
  Assert.AreEqual('A.pas:2', Target('Andere.pas', 100));
  Assert.AreEqual('C.pas:5', Target('B.pas', 1));
  mFiles := [FileWith('A.pas', [2])];
  Assert.AreEqual('A.pas:2', Target('A.pas', 2), 'einziger Block');
  mFiles := [FileWith('B.pas', nil)];
  Assert.AreEqual('-', Target('B.pas', 0));
  // Projektdateien zeigt die IDE nicht als Text: Der Sprung endete im Projektquelltext, und von dort begänne die
  // Runde von vorn.
  mFiles := [FileWith('P.dproj', [40]), FileWith('G.GROUPPROJ', [7]), FileWith('U.pas', [3])];
  Assert.AreEqual('U.pas:3', Target('P.dpr', 40));
  Assert.AreEqual('U.pas:3', Target('U.pas', 3));
  mFiles := [FileWith('P.dproj', [40])];
  Assert.AreEqual('-', Target('P.dpr', 0), 'nur die Projektdatei');
end;

procedure TAtlasConflictPlanTests.OffersResolvingAfterTheLastBlock;
begin
  Assert.AreEqual(Ord(TAtlasConflictResolve.Ask), Ord(FPlan.AfterResolving('ask', cClean, True)));
  Assert.AreEqual(Ord(TAtlasConflictResolve.Mark), Ord(FPlan.AfterResolving('always', cClean, True)));
  Assert.AreEqual(Ord(TAtlasConflictResolve.Skip), Ord(FPlan.AfterResolving('never', cClean, True)));
  Assert.AreEqual(Ord(TAtlasConflictResolve.Skip), Ord(FPlan.AfterResolving('always', cBlock, True)));
  Assert.AreEqual(Ord(TAtlasConflictResolve.Skip), Ord(FPlan.AfterResolving('ask', cClean, False)));
end;

procedure TAtlasConflictPlanTests.NeverOffersResolvingWithASingleMarker;
begin
  // Trennmarke von Hand gelöscht: kein vollständiger Block mehr, aber die Marken stehen noch da.
  Assert.AreEqual(0, Integer(Length(FPlan.Blocks(cBroken))));
  Assert.AreEqual(Ord(TAtlasConflictResolve.Skip), Ord(FPlan.AfterResolving('always', cBroken, True)));
  Assert.AreEqual(1, FPlan.StrayLine(cBroken), 'erste einzelne Marke');
  Assert.AreEqual(-1, FPlan.StrayLine(cClean));
  Assert.AreEqual(-1, FPlan.StrayLine(cBlock), 'Marken eines vollständigen Blocks zählen nicht');
end;

procedure TAtlasConflictPlanTests.EditsKeepWindowsLineBreaks;
var
  mText: string;
  mEdits, mSame: TArray<TLspTextEdit>;
  mIndex: Integer;
begin
  mText := cThreeWay.Replace(#10, #13#10);
  mEdits := FPlan.Edits(mText, 1, TAtlasConflictButton.Theirs);
  mSame := FPlan.Edits(cThreeWay, 1, TAtlasConflictButton.Theirs);
  Assert.AreEqual(Integer(Length(mSame)), Integer(Length(mEdits)));
  Assert.IsTrue(Length(mEdits) > 0);
  for mIndex := 0 to High(mEdits) do
  begin
    // Ganze Zeilen: Anfang einer Zeile bis Anfang einer anderen, dazwischen jedes #13#10.
    Assert.AreEqual(mSame[mIndex].StartPos.Line, mEdits[mIndex].StartPos.Line);
    Assert.AreEqual(mSame[mIndex].EndPos.Line, mEdits[mIndex].EndPos.Line);
    Assert.AreEqual(0, mEdits[mIndex].StartPos.Character);
    Assert.AreEqual(0, mEdits[mIndex].EndPos.Character);
    Assert.AreEqual('', mEdits[mIndex].NewText);
  end;
end;

procedure TAtlasConflictPlanTests.ListsFilesWithoutMarkers;
var
  mFiles: TArray<TAtlasConflictFile>;
begin
  mFiles := FPlan.Listing(['A.pas', 'B.pas'], [FileWith('b.PAS', [4, 7]), FileWith('Fremd.pas', [1])]);
  Assert.AreEqual(2, Integer(Length(mFiles)));
  Assert.AreEqual('A.pas', mFiles[0].FileName);
  Assert.AreEqual(0, Integer(Length(mFiles[0].Lines)));
  Assert.AreEqual('B.pas', mFiles[1].FileName);
  Assert.AreEqual(2, FPlan.Count(mFiles));
end;

procedure TAtlasConflictPlanTests.ChecksOnlyRealBuilds;
var
  mKind: TAtlasCompileKind;
begin
  for mKind := Low(TAtlasCompileKind) to High(TAtlasCompileKind) do
  begin
    Assert.AreEqual(not (mKind in [TAtlasCompileKind.Check, TAtlasCompileKind.Clean]),
      FPlan.ChecksBuild(mKind, False), Ord(mKind).ToString);
    Assert.IsFalse(FPlan.ChecksBuild(mKind, True), 'im Hintergrund ' + Ord(mKind).ToString);
  end;
end;

procedure TAtlasConflictPlanTests.BuildCoversForms;
begin
  Assert.AreEqual('P.dpr;P.dpk;A.pas;A.dfm;A.fmx;B.PAS;B.dfm;B.fmx;Defs.inc', string.Join(';',
    FPlan.BuildSources(['P.dproj', 'A.pas', 'B.PAS', 'Defs.inc', 'P.res', 'rtl.dcp', ''])));
  Assert.AreEqual('A.dfm;A.fmx', string.Join(';', FPlan.FormsOf('A.pas')));
  Assert.AreEqual(0, Integer(Length(FPlan.FormsOf('A.dfm'))));
end;

procedure TAtlasConflictPlanTests.NamesTheProjectFileSavedAlong;
begin
  Assert.AreEqual('P.dproj', FPlan.ProjectFileOf('P.dpr'));
  Assert.AreEqual('P.dproj', FPlan.ProjectFileOf('P.DPK'));
  Assert.AreEqual('', FPlan.ProjectFileOf('A.pas'));
  Assert.AreEqual('', FPlan.ProjectFileOf('P.dproj'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasConflictPlanTests);

end.
