/// <summary>Auswahl, Filter und Aufteilung des Fensters „Bau-Zwilling“.</summary>
/// <remarks>
/// Fenster „Bau-Zwilling“ (#2303) ohne VCL: Tönung der Zeilen, Filter „Nur Auffälliges“ und Suche, erste Zeile zum
/// Zeigen, Meldungen ohne Info, Fortschritt in Prozent, Höhe der Meldungen.</remarks>
unit Atlas.IDE.Build.Twin.Hosting.View.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Build.Framework.MatrixRows.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTwinViewTests = class
  private
    /// <summary>Sauber gebaut, gebaut mit Warnung, fehlgeschlagen, übersprungen, wartet.</summary>
    class function Mixed: TArray<TAtlasMatrixRow>; static;
  public
    [Test]
    procedure ToneFollowsTheResult;
    [Test]
    procedure WithoutFilterAllRowsAreShown;
    [Test]
    procedure OnlyNotableDropsCleanAndWaitingRows;
    [Test]
    procedure SearchFindsProjectsTargetsAndMessages;
    [Test]
    procedure FirstBadRowIsShownFirst;
    [Test]
    procedure SelectionFollowsProjectAndTarget;
    [Test]
    procedure InfoIsNoMessage;
    [Test]
    procedure MessageToneFollowsSeverity;
    [Test]
    procedure PercentCountsProjectsOrTargets;
    [Test]
    procedure MessagesGiveWayBeforeTheList;
  end;

implementation

uses
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.Twin.Contract,
  Atlas.IDE.Build.Twin.Hosting.View,
  Atlas.Tests.MatrixRows;

class function TAtlasTwinViewTests.Mixed: TArray<TAtlasMatrixRow>;
begin
  Result := [TMatrixRows.Project('A.dproj', TAtlasMatrixState.Succeeded),
    TMatrixRows.Project('B.dproj', TAtlasMatrixState.Succeeded),
    TMatrixRows.Project('C.dproj', TAtlasMatrixState.Failed),
    TMatrixRows.Project('D.dproj', TAtlasMatrixState.Skipped),
    TMatrixRows.Project('E.dproj', TAtlasMatrixState.Pending)];
  Result[1].Warnings := 1;
  SetLength(Result[2].Messages, 1);
  Result[2].Messages[0].Text := 'Undeklarierter Bezeichner';
  Result[2].Messages[0].FileName := 'Suche.pas';
  Result[2].Messages[0].Severity := TAtlasCompilerSeverity.Error;
end;

procedure TAtlasTwinViewTests.ToneFollowsTheResult;
var
  mRows: TArray<TAtlasMatrixRow>;
begin
  mRows := Mixed;
  Assert.AreEqual(Ord(TAtlasTwinTone.Good), Ord(TAtlasTwinView.Tone(mRows[0])));
  Assert.AreEqual(Ord(TAtlasTwinTone.Warn), Ord(TAtlasTwinView.Tone(mRows[1])));
  Assert.AreEqual(Ord(TAtlasTwinTone.Bad), Ord(TAtlasTwinView.Tone(mRows[2])));
  Assert.AreEqual(Ord(TAtlasTwinTone.Muted), Ord(TAtlasTwinView.Tone(mRows[3])));
  Assert.AreEqual(Ord(TAtlasTwinTone.Muted), Ord(TAtlasTwinView.Tone(mRows[4])));
  Assert.AreEqual(Ord(TAtlasTwinTone.Active),
    Ord(TAtlasTwinView.Tone(TMatrixRows.Project('F', TAtlasMatrixState.Building))));
  Assert.AreEqual(Ord(TAtlasTwinTone.Bad),
    Ord(TAtlasTwinView.Tone(TMatrixRows.Project('G', TAtlasMatrixState.NotBuilt))));
end;

procedure TAtlasTwinViewTests.WithoutFilterAllRowsAreShown;
begin
  Assert.AreEqual(5, Integer(Length(TAtlasTwinView.Shown(Mixed, False, ''))));
end;

procedure TAtlasTwinViewTests.OnlyNotableDropsCleanAndWaitingRows;
var
  mShown: TArray<Integer>;
begin
  mShown := TAtlasTwinView.Shown(Mixed, True, '');
  Assert.AreEqual(3, Integer(Length(mShown)));
  Assert.AreEqual(1, mShown[0]);
  Assert.AreEqual(2, mShown[1]);
  Assert.AreEqual(3, mShown[2]);
end;

procedure TAtlasTwinViewTests.SearchFindsProjectsTargetsAndMessages;
begin
  Assert.AreEqual(1, Integer(Length(TAtlasTwinView.Shown(Mixed, False, 'undeklariert'))));
  Assert.AreEqual(2, TAtlasTwinView.Shown(Mixed, False, 'suche.PAS')[0]);
  Assert.AreEqual(5, Integer(Length(TAtlasTwinView.Shown(Mixed, False, 'win64'))));
  Assert.AreEqual(0, Integer(Length(TAtlasTwinView.Shown(Mixed, False, 'dproj'))), 'die Endung zählt nicht');
  Assert.AreEqual(3, Integer(Length(TAtlasTwinView.Shown(Mixed, True, 'win64'))), 'beide Filter gelten');
end;

procedure TAtlasTwinViewTests.FirstBadRowIsShownFirst;
begin
  Assert.AreEqual(2, TAtlasTwinView.FirstBad(Mixed));
  Assert.AreEqual(0, TAtlasTwinView.FirstBad([TMatrixRows.Project('A', TAtlasMatrixState.Succeeded)]));
  Assert.AreEqual(-1, TAtlasTwinView.FirstBad(nil));
end;

procedure TAtlasTwinViewTests.SelectionFollowsProjectAndTarget;
var
  mRow: TAtlasMatrixRow;
begin
  mRow := TMatrixRows.Project('C.dproj', TAtlasMatrixState.Building);
  Assert.AreEqual(2, TAtlasTwinView.IndexOf(Mixed, mRow));
  mRow.Combo.Platform := 'Win32';
  Assert.AreEqual(-1, TAtlasTwinView.IndexOf(Mixed, mRow));
  mRow.Combo.Platform := 'Win64';
  mRow.IsTestRun := True;
  Assert.AreEqual(-1, TAtlasTwinView.IndexOf(Mixed, mRow), 'der Testlauf ist eine eigene Zeile');
end;

procedure TAtlasTwinViewTests.InfoIsNoMessage;
var
  mRow: TAtlasMatrixRow;
begin
  mRow := TMatrixRows.Project('A.dproj', TAtlasMatrixState.Succeeded);
  SetLength(mRow.Messages, 2);
  mRow.Messages[0].Severity := TAtlasCompilerSeverity.Info;
  mRow.Messages[1].Severity := TAtlasCompilerSeverity.Hint;
  Assert.AreEqual(1, Integer(Length(TAtlasTwinView.Messages(mRow))));
end;

procedure TAtlasTwinViewTests.MessageToneFollowsSeverity;
const
  cTones: array[TAtlasCompilerSeverity] of TAtlasTwinTone = (TAtlasTwinTone.Plain, TAtlasTwinTone.Plain,
    TAtlasTwinTone.Warn, TAtlasTwinTone.Bad, TAtlasTwinTone.Bad);
var
  mMessage: TAtlasCompilerMessage;
  mSeverity: TAtlasCompilerSeverity;
begin
  mMessage := Default(TAtlasCompilerMessage);
  for mSeverity := Low(TAtlasCompilerSeverity) to High(TAtlasCompilerSeverity) do
  begin
    mMessage.Severity := mSeverity;
    Assert.AreEqual(Ord(cTones[mSeverity]), Ord(TAtlasTwinView.MessageTone(mMessage)));
  end;
end;

procedure TAtlasTwinViewTests.PercentCountsProjectsOrTargets;
var
  mState: TAtlasTwinRunState;
begin
  mState := Default(TAtlasTwinRunState);
  Assert.AreEqual(0, TAtlasTwinView.Percent(mState));
  mState.Target := 2;
  mState.Targets := 4;
  Assert.AreEqual(25, TAtlasTwinView.Percent(mState), 'älteres Skript: ein Ziel von vier fertig');
  mState.Done := 2;
  mState.Total := 7;
  Assert.AreEqual(28, TAtlasTwinView.Percent(mState));
end;

procedure TAtlasTwinViewTests.MessagesGiveWayBeforeTheList;
begin
  Assert.AreEqual(150, TAtlasTwinView.MessagesHeight(400, 150));
  Assert.AreEqual(100, TAtlasTwinView.MessagesHeight(200, 150));
  Assert.AreEqual(60, TAtlasTwinView.MessagesHeight(120, 150), 'nie unter der Mindesthöhe');
  Assert.AreEqual(60, TAtlasTwinView.MessagesHeight(400, 10));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTwinViewTests);

end.
