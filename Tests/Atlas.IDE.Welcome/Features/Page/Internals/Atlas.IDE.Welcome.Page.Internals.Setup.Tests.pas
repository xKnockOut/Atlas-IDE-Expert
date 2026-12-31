unit Atlas.IDE.Welcome.Page.Internals.Setup.Tests;

// Anzeige der Einrichtungskarte (#758): Laufzeit, Zeilen der Funde, Makros und Stand der Schritte.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasSetupCardsTests = class
  public
    [Test]
    procedure CountsElapsedSeconds;
    [Test]
    procedure ListsFindingsUnitsFirst;
    [Test]
    procedure CardStepsFollowFacts;
    [Test]
    procedure ListsMacrosShortly;
    [Test]
    procedure FinishedRunFollowsResult;
  end;

implementation

uses
  Atlas.Plugin.Projects.Summary,
  Atlas.Plugin.Projects.Setup,
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Contract.Views,
  Atlas.IDE.Welcome.Page.Internals.Setup;

function Facts(AConfig, ABaseline, AClean: Boolean): TAtlasSetupFacts;
begin
  Result := Default(TAtlasSetupFacts);
  Result.Project := 'C:\Projekte\XmlInspector\XmlInspector.dproj';
  Result.ConfigExists := AConfig;
  Result.BaselineExists := ABaseline;
  Result.Setup := TAtlasProjectSetup.Empty;
  Result.Setup.Checked := AClean;
end;

function Finding(const AName, AFile: string; ALine, ACount: Integer): TAtlasSetupFinding;
begin
  Result := Default(TAtlasSetupFinding);
  Result.Name := AName;
  Result.FileName := AFile;
  Result.Line := ALine;
  Result.Count := ACount;
end;

{ TAtlasSetupCardsTests }

procedure TAtlasSetupCardsTests.CountsElapsedSeconds;
begin
  Assert.AreEqual(12, TAtlasSetupCards.Elapsed(1000, 13999));
  Assert.AreEqual(0, TAtlasSetupCards.Elapsed(0, 5000), 'nicht gestartet');
  Assert.AreEqual(0, TAtlasSetupCards.Elapsed(5000, 1000));
end;

procedure TAtlasSetupCardsTests.ListsFindingsUnitsFirst;
var
  mSetup: TAtlasProjectSetup;
  mLines: TArray<TAtlasSetupLine>;
  mMore: Integer;
begin
  mSetup := TAtlasProjectSetup.Empty;
  mLines := TAtlasSetupCards.Lines(mSetup, 6, mMore);
  Assert.AreEqual(0, Integer(Length(mLines)), 'ohne Prüfung keine Zeilen');
  mSetup.Checked := True;
  mSetup.MissingUnits := [Finding('Xml.Helpers', 'Src\Main.pas', 12, 2), Finding('Legacy', 'App.dpr', 4, 1)];
  mSetup.MissingUnitCount := 5;
  mSetup.UndefinedDefines := [Finding('USE_LOG', 'App.dpr', 3, 1)];
  mSetup.UndefinedDefineCount := 1;
  mLines := TAtlasSetupCards.Lines(mSetup, 6, mMore);
  Assert.AreEqual(3, Integer(Length(mLines)));
  Assert.AreEqual<TAtlasSetupFindingKind>(TAtlasSetupFindingKind.MissingUnit, mLines[0].Kind);
  Assert.AreEqual('Xml.Helpers', mLines[0].Name, 'fehlende Unit mit Namen');
  Assert.AreEqual('Src\Main.pas', mLines[0].FileName);
  Assert.AreEqual(12, mLines[0].Line);
  Assert.AreEqual(2, Integer(mLines[0].Count));
  Assert.AreEqual<TAtlasSetupFindingKind>(TAtlasSetupFindingKind.UndefinedDefine, mLines[2].Kind);
  // Drei weitere Units stehen nur in der Zahl.
  Assert.AreEqual(3, mMore);
  mLines := TAtlasSetupCards.Lines(mSetup, 2, mMore);
  Assert.AreEqual(2, Integer(Length(mLines)));
  Assert.AreEqual(4, mMore);
end;

procedure TAtlasSetupCardsTests.CardStepsFollowFacts;
var
  mCard: TAtlasSetupCard;
begin
  mCard := TAtlasSetupCard.Empty;
  Assert.IsFalse(mCard.Visible);
  Assert.IsFalse(mCard.StepDone(TAtlasSetupStep.Found));
  mCard.Facts := Facts(True, False, False);
  mCard.ShowCard := True;
  Assert.IsTrue(mCard.Visible);
  Assert.IsTrue(mCard.StepDone(TAtlasSetupStep.Found));
  Assert.IsTrue(mCard.StepDone(TAtlasSetupStep.Config), 'Datei liegt neben der .dproj: Schritt 2 abgehakt');
  Assert.IsFalse(mCard.StepDone(TAtlasSetupStep.Baseline));
  mCard.ShowCard := False;
  mCard.ShowNew := True;
  Assert.IsTrue(mCard.Visible, 'nur Knöpfe');
end;

procedure TAtlasSetupCardsTests.ListsMacrosShortly;
begin
  Assert.AreEqual('', TAtlasSetupCards.MacroList(nil));
  Assert.AreEqual('$(A)', TAtlasSetupCards.MacroList(['A']));
  Assert.AreEqual('$(A), $(B), $(C), …', TAtlasSetupCards.MacroList(['A', 'B', 'C', 'D']));
end;

procedure TAtlasSetupCardsTests.FinishedRunFollowsResult;
begin
  Assert.AreEqual<TAtlasSetupRun>(TAtlasSetupRun.Done, TAtlasSetupCards.Finished(True));
  Assert.AreEqual<TAtlasSetupRun>(TAtlasSetupRun.Failed, TAtlasSetupCards.Finished(False));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSetupCardsTests);

end.
