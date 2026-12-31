unit Atlas.IDE.Debugger.Debug.Internals.BreakpointAnchorStore.Tests;

// Anker der Haltepunkte (#841), Bestand und Durchlauf: Änderung von außen verschiebt, eigenes Bearbeiten nimmt den
// Anker neu, gespeicherte Anker werden immer nachgezogen, Verwaiste gemeldet; dazu Laden und Speichern.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Debugger.Debug.Contract.BreakpointAnchors;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasBreakpointAnchorStoreTests = class
  private
    FFolder: string;
    /// <summary>Vorhandene Quelldatei der Haltepunkte.</summary>
    FFile: string;
    FStore: IAtlasBreakpointAnchorStore;
    FMoves: TAtlasAnchorMoves;
    FOrphans: TAtlasAnchorOrphans;
    /// <summary>Ein Durchlauf mit einem Haltepunkt an ALine und dem Text ASource, Dateizeit ADay.</summary>
    procedure Pass(ALine: Integer; const ASource: string; ADay: Integer);
    /// <summary>Wie Pass mit mehreren Haltepunkten; Ergebnis: von der IDE mitgenommene als „6>8“.</summary>
    function PassLines(const ALines: TArray<Integer>; const ASource: string; ADay: Integer): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure FirstPassOnlyRemembers;
    [Test]
    procedure ReloadedFileMovesBreakpoint;
    [Test]
    procedure EditingOnlyTakesNewAnchor;
    [Test]
    procedure VanishedLineIsOrphanedOnce;
    [Test]
    procedure StoredAnchorFollowsInNextSession;
    [Test]
    procedure LoadDropsDeletedFiles;
    [Test]
    procedure KeepFileSurvivesUnreadableText;
    [Test]
    procedure MissingBreakpointLosesAnchor;
    [Test]
    procedure AbortedPassChangesNothing;
    [Test]
    procedure ForgetAndAnchor;
    [Test]
    procedure SaveReportsReasonAndClearsDirty;
    /// <summary>Zeilen darüber eingefügt, die IDE nimmt die Haltepunkte mit: Beide werden gemeldet (#4570).</summary>
    [Test]
    procedure CarriedByIdeIsReported;
    /// <summary>Viele Zeilen eingefügt und von der IDE mitgenommen: Atlas verschiebt nicht noch einmal.</summary>
    [Test]
    procedure CarriedInBulkIsNotMovedAgain;
    /// <summary>Haltepunkte, die an ihrer Zeile bleiben, gelten nicht als mitgenommen (#4570).</summary>
    [Test]
    procedure NotCarriedStaysWithBreakpoint;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.IDE.Debugger.Debug.Internals.BreakpointAnchorStore,
  Atlas.Tests.TempFolder;

const
  cLine = 6;
  cBody =
    'procedure Speichere;' + #10 +
    'begin' + #10 +
    '  Pruefe;' + #10 +
    '  Schreibe;' + #10 +
    'end;' + #10 +
    'end.' + #10;
  /// <summary>„Schreibe“ steht in Zeile 6 (ab 0).</summary>
  cSource = 'unit Kunden;' + #10 + 'interface' + #10 + 'implementation' + #10 + cBody;
  /// <summary>Zwei Zeilen mehr davor: „Schreibe“ in Zeile 8.</summary>
  cLonger = 'unit Kunden;' + #10 + 'interface' + #10 + 'implementation' + #10 + '// neu' + #10 + '' + #10 + cBody;
  cWithout = 'unit Kunden;' + #10 + 'interface' + #10 + 'implementation' + #10 + 'end.' + #10;

{ TAtlasBreakpointAnchorStoreTests }

procedure TAtlasBreakpointAnchorStoreTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasAnchorStore' + IntToStr(Random(MaxInt)));
  TDirectory.CreateDirectory(FFolder);
  FFile := TPath.Combine(FFolder, 'Kunden.pas');
  TFile.WriteAllText(FFile, cSource);
  FStore := TAtlasBreakpointAnchorStore.Create(FFolder);
end;

procedure TAtlasBreakpointAnchorStoreTests.TearDown;
begin
  FStore := nil;
  FMoves := nil;
  FOrphans := nil;
  FFile := '';
  TTestTempFolder.Remove(FFolder);
end;

procedure TAtlasBreakpointAnchorStoreTests.Pass(ALine: Integer; const ASource: string; ADay: Integer);
begin
  FStore.BeginPass;
  FStore.FollowFile(FFile, TArray<Integer>.Create(ALine), ASource, EncodeDate(2026, 1, ADay));
  FStore.FinishPass(FMoves, FOrphans);
end;

function TAtlasBreakpointAnchorStoreTests.PassLines(const ALines: TArray<Integer>; const ASource: string;
  ADay: Integer): string;
var
  mMove: TAtlasAnchorMove;
begin
  FStore.BeginPass;
  FStore.FollowFile(FFile, ALines, ASource, EncodeDate(2026, 1, ADay));
  FStore.FinishPass(FMoves, FOrphans);
  Result := '';
  for mMove in FStore.Carried do
  begin
    Result := Result + Format('%d>%d ', [mMove.FromLine, mMove.ToLine]);
  end;
  Result := Trim(Result);
end;

procedure TAtlasBreakpointAnchorStoreTests.FirstPassOnlyRemembers;
var
  mError: string;
begin
  Assert.IsFalse(FStore.Dirty);
  Pass(cLine, cSource, 1);
  Assert.IsTrue(FStore.Dirty);
  Assert.AreEqual(0, Integer(Length(FMoves)));
  Assert.AreEqual(0, Integer(Length(FOrphans)));
  Assert.IsTrue(FStore.Save(mError), mError);
  Pass(cLine, cSource, 2);
  Assert.IsFalse(FStore.Dirty, 'gleicher Text: nichts zu tun');
end;

procedure TAtlasBreakpointAnchorStoreTests.ReloadedFileMovesBreakpoint;
begin
  Pass(cLine, cSource, 1);
  Pass(cLine, cLonger, 2);
  Assert.AreEqual(1, Integer(Length(FMoves)));
  Assert.AreEqual(FFile, FMoves[0].FileName);
  Assert.AreEqual(cLine, FMoves[0].FromLine);
  Assert.AreEqual(cLine + 2, FMoves[0].ToLine);
  Pass(cLine + 2, cSource, 3);
  Assert.AreEqual(1, Integer(Length(FMoves)), 'der Anker steht schon an der neuen Zeile');
  Assert.AreEqual(cLine, FMoves[0].ToLine);
end;

procedure TAtlasBreakpointAnchorStoreTests.EditingOnlyTakesNewAnchor;
begin
  Pass(cLine, cSource, 1);
  // Gleiche Datei auf der Platte, wenige Zeilen mehr: Die IDE nimmt den Haltepunkt selbst mit.
  Pass(cLine, cLonger, 1);
  Assert.AreEqual(0, Integer(Length(FMoves)));
  Assert.AreEqual(0, Integer(Length(FOrphans)));
end;

procedure TAtlasBreakpointAnchorStoreTests.VanishedLineIsOrphanedOnce;
begin
  Pass(cLine, cSource, 1);
  Pass(cLine, cWithout, 2);
  Assert.AreEqual(1, Integer(Length(FOrphans)));
  Assert.AreEqual(cLine, FOrphans[0].Item.Line);
  Pass(cLine, cWithout, 2);
  Assert.AreEqual(0, Integer(Length(FOrphans)), 'unverändert: kein zweites Mal');
  Pass(cLine, cLonger, 3);
  Assert.AreEqual(1, Integer(Length(FMoves)), 'der alte Anker findet einen späteren Stand wieder');
  Assert.AreEqual(cLine + 2, FMoves[0].ToLine);
end;

procedure TAtlasBreakpointAnchorStoreTests.StoredAnchorFollowsInNextSession;
var
  mError: string;
begin
  Pass(cLine, cSource, 1);
  Assert.IsTrue(FStore.Save(mError), mError);
  FStore := TAtlasBreakpointAnchorStore.Create(FFolder);
  FStore.Load;
  Pass(cLine, cLonger, 2);
  Assert.AreEqual(1, Integer(Length(FMoves)));
  Assert.AreEqual(cLine + 2, FMoves[0].ToLine);
end;

procedure TAtlasBreakpointAnchorStoreTests.LoadDropsDeletedFiles;
var
  mError: string;
begin
  Pass(cLine, cSource, 1);
  Assert.IsTrue(FStore.Save(mError), mError);
  TFile.Delete(FFile);
  FStore := TAtlasBreakpointAnchorStore.Create(FFolder);
  FStore.Load;
  Pass(cLine, cLonger, 2);
  Assert.AreEqual(0, Integer(Length(FMoves)), 'ohne gespeicherten Anker ist der Haltepunkt neu');
end;

procedure TAtlasBreakpointAnchorStoreTests.KeepFileSurvivesUnreadableText;
begin
  Pass(cLine, cSource, 1);
  FStore.BeginPass;
  FStore.KeepFile(FFile, TArray<Integer>.Create(cLine));
  FStore.FinishPass(FMoves, FOrphans);
  Pass(cLine, cLonger, 2);
  Assert.AreEqual(1, Integer(Length(FMoves)));
end;

procedure TAtlasBreakpointAnchorStoreTests.MissingBreakpointLosesAnchor;
begin
  Pass(cLine, cSource, 1);
  FStore.BeginPass;
  FStore.FinishPass(FMoves, FOrphans);
  Pass(cLine, cLonger, 2);
  Assert.AreEqual(0, Integer(Length(FMoves)), 'neuer Haltepunkt an der alten Zeile');
end;

procedure TAtlasBreakpointAnchorStoreTests.AbortedPassChangesNothing;
begin
  Pass(cLine, cSource, 1);
  FStore.BeginPass;
  Pass(cLine, cLonger, 2);
  Assert.AreEqual(1, Integer(Length(FMoves)));
end;

procedure TAtlasBreakpointAnchorStoreTests.ForgetAndAnchor;
var
  mError: string;
begin
  Pass(cLine, cSource, 1);
  Assert.IsTrue(FStore.Save(mError), mError);
  FStore.Forget(FFile, cLine);
  Assert.IsTrue(FStore.Dirty);
  Assert.IsTrue(FStore.Save(mError), mError);
  FStore.Anchor(FFile, cLine - 1, cSource);
  Assert.IsTrue(FStore.Dirty);
  Pass(cLine - 1, cLonger, 2);
  Assert.AreEqual(1, Integer(Length(FMoves)));
  Assert.AreEqual(cLine + 1, FMoves[0].ToLine);
end;

procedure TAtlasBreakpointAnchorStoreTests.SaveReportsReasonAndClearsDirty;
var
  mStore: IAtlasBreakpointAnchorStore;
  mError: string;
begin
  // Eine Datei steht dort, wo der Ordner sein müsste.
  mStore := TAtlasBreakpointAnchorStore.Create(FFile);
  mStore.Anchor(FFile, cLine, cSource);
  Assert.IsFalse(mStore.Save(mError));
  Assert.AreNotEqual('', mError);
  Assert.IsFalse(mStore.Dirty, 'nicht bei jedem Takt erneut versuchen');
end;

procedure TAtlasBreakpointAnchorStoreTests.CarriedByIdeIsReported;
begin
  Assert.AreEqual('', PassLines([4, cLine], cSource, 1));
  Assert.AreEqual('6>8 4>6', PassLines([6, 8], cLonger, 1), 'in der Reihenfolge zum Umhängen');
  Assert.AreEqual(0, Integer(Length(FMoves)), 'zu verschieben ist nichts');
  Assert.AreEqual('', PassLines([6, 8], cLonger, 1), 'nur einmal');
  Assert.AreEqual('6>4 8>6', PassLines([4, 6], cSource, 1), 'Zeilen wieder gelöscht');
end;

procedure TAtlasBreakpointAnchorStoreTests.CarriedInBulkIsNotMovedAgain;
const
  cHead = 'unit Kunden;' + #10 + 'interface' + #10 + 'implementation' + #10;
begin
  // Der zweite Haltepunkt liegt dort, wo der erste war: Abstand gleich der Zahl eingefügter Zeilen.
  PassLines([4, 10], cHead + '' + #10 + 'const' + #10 + '  c1 = 1;' + #10 + '  c2 = 2;' + #10 + '' + #10 + '' + #10 +
    cBody, 1);
  Assert.AreEqual('10>16 4>10', PassLines([10, 16], cHead + '{' + #10 + '  1' + #10 + '  2' + #10 + '  3' + #10 +
    '  4' + #10 + '}' + #10 + '' + #10 + 'const' + #10 + '  c1 = 1;' + #10 + '  c2 = 2;' + #10 + '' + #10 + '' + #10 +
    cBody, 1));
  Assert.AreEqual(0, Integer(Length(FMoves)));
end;

procedure TAtlasBreakpointAnchorStoreTests.NotCarriedStaysWithBreakpoint;
begin
  PassLines([4, cLine], cSource, 1);
  Assert.AreEqual('', PassLines([4, 6], cLonger, 2), 'von außen: Atlas verschiebt selbst');
  Assert.AreEqual(2, Integer(Length(FMoves)));
  Assert.AreEqual('', PassLines([8], cLonger, 2), 'gelöschter Haltepunkt');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBreakpointAnchorStoreTests);

end.
