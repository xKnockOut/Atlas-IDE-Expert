unit Atlas.IDE.Tests.Testing.Hosting.Dialogs.Tests;

// Rauchtest der Dialoge von Atlas.IDE.Tests: Jeder Dialog entsteht mit kleinster Eingabe, bekommt Fenster für
// sich und alle Steuerelemente, durchläuft DoShow wie beim Zeigen und wird freigegeben (TAtlasDialogSmoke).
// Dialoge mit eigenen Tests stehen dort; Tools/Check-DialogTests.ps1 prüft, dass jeder Dialog gebaut wird.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasTestsDialogSmokeTests = class
  public
    [Test]
    procedure FromDebugStop;
    [Test]
    procedure BoundaryCases;
    [Test]
    procedure CaseTable;
    [Test]
    procedure Compare;
    [Test]
    procedure CompareApproval;
    [Test]
    procedure ListDialog;
    [Test]
    procedure Slowest;
    [Test]
    procedure Benchmark;
    [Test]
    procedure Traces;
    [Test]
    procedure ListKeysChooseOnReturn;
    [Test]
    procedure SlowestWithPhases;
    [Test]
    procedure Bisect;
    /// <summary>„Tests wählen“: Zeilen nach DoShow, Suche und Kreuz ändern die Auswahl.</summary>
    [Test]
    procedure PickTests;
    /// <summary>„Tests wählen“ öffnet, bevor die Testunits gelesen sind, und füllt die Liste danach.</summary>
    [Test]
    procedure PickTestsWaitsForRows;
    /// <summary>Haben die Testprojekte keine Tests, schließt sich das Fenster nach dem Lesen.</summary>
    [Test]
    procedure PickTestsClosesWithoutRows;
  end;

implementation

uses
  System.SysUtils,
  System.UITypes,
  Atlas.IDE.Tests.Testing.Hosting.ListKeys,
  Atlas.IDE.Tests.Testing.Internals.FromDebugStop,
  Atlas.IDE.Tests.Testing.Internals.BoundaryCases,
  Atlas.IDE.Tests.Testing.Internals.CaseTable,
  Atlas.IDE.Tests.Testing.Internals.Lists,
  Atlas.IDE.Tests.Testing.Hosting.ListText,
  Atlas.IDE.Tests.Testing.Internals.Durations,
  Atlas.IDE.Tests.Testing.Internals.Compare,
  Atlas.IDE.Tests.Testing.Contract.Compare,
  Atlas.IDE.Tests.Testing.Hosting.FromDebugStopDialog,
  Atlas.IDE.Tests.Testing.Hosting.BoundaryCasesDialog,
  Atlas.IDE.Tests.Testing.Hosting.CaseTableDialog,
  Atlas.IDE.Tests.Testing.Hosting.CompareDialog,
  Atlas.IDE.Tests.Testing.Hosting.ListDialog,
  Atlas.IDE.Tests.Testing.Hosting.SlowestDialog,
  Atlas.IDE.Tests.Testing.Hosting.BenchmarkDialog,
  Atlas.IDE.Tests.Testing.Contract.Benchmark,
  Atlas.IDE.Tests.Testing.Hosting.TracesDialog,
  Atlas.IDE.Tests.Testing.Contract.Traces,
  Atlas.IDE.Tests.Testing.Hosting.BisectDialog,
  Atlas.IDE.Tests.Testing.Contract.Bisect,
  Atlas.Tests.DialogSmoke,
  Atlas.IDE.Tests.Testing.Contract.FromDebugStop,
  Atlas.IDE.Tests.Testing.Contract.Durations,
  Atlas.IDE.Tests.Testing.Contract.BoundaryCases,
  Atlas.IDE.Tests.Testing.Contract.CaseTable,
  Atlas.IDE.Tests.Testing.Contract.Lists,
  Atlas.IDE.Tests.Testing.Contract.PickTests,
  Atlas.IDE.Tests.Testing.Hosting.PickTestsDialog,
  Atlas.IDE.Tests.Testing.Hosting.Texts,
  Atlas.IDE.Base.Foundation.Tests;

{ TAtlasTestsDialogSmokeTests }

procedure TAtlasTestsDialogSmokeTests.FromDebugStop;
var
  mRow: TAtlasStopValueRow;
  mDescription: TAtlasStopDescription;
  mDialog: TAtlasTestFromDebugDialog;
begin
  mRow := Default(TAtlasStopValueRow);
  mRow.Name := 'AWert';
  mRow.TypeName := 'Integer';
  mRow.Accessible := True;
  mRow.Text := '42';
  mRow.Literal := '42';
  mRow.Chosen := True;
  mDescription := Default(TAtlasStopDescription);
  mDescription.ClassName := 'TRechner';
  mDescription.Method := 'Teile';
  mDescription.ResultType := 'Integer';
  mDescription.TestUnit := 'Rechner.Tests';
  mDescription.TestName := 'Teile42';
  mDescription.Rows := TArray<TAtlasStopValueRow>.Create(mRow);
  mDialog := TAtlasTestFromDebugDialog.CreateDialog(nil, mDescription, Default(TAtlasStopChoice), 'Rechner.pas:12');
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.AreEqual(1, Integer(mDialog.ValueList.Items.Count), 'Werte nach DoShow');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTestsDialogSmokeTests.BoundaryCases;
var
  mParameter: TAtlasBoundaryParameter;
  mCase: TAtlasBoundaryCase;
  mSuggestion: TAtlasBoundarySuggestion;
  mDialog: TAtlasTestsBoundaryDialog;
begin
  mParameter := Default(TAtlasBoundaryParameter);
  mParameter.Name := 'AWert';
  mParameter.TypeName := 'Integer';
  mCase := Default(TAtlasBoundaryCase);
  mCase.Name := 'Null';
  mCase.Value := '0';
  mCase.Values := TArray<string>.Create('0');
  mCase.Use := True;
  mSuggestion := Default(TAtlasBoundarySuggestion);
  mSuggestion.Routine := 'TRechner.Teile';
  mSuggestion.ResultType := 'Integer';
  mSuggestion.Parameters := TArray<TAtlasBoundaryParameter>.Create(mParameter);
  mSuggestion.Cases := TArray<TAtlasBoundaryCase>.Create(mCase);
  mDialog := TAtlasTestsBoundaryDialog.CreateDialog(nil, mSuggestion, '');
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTestsDialogSmokeTests.CaseTable;
var
  mRow: TAtlasTestCaseRow;
  mTable: TAtlasTestCaseTable;
  mDialog: TAtlasTestsCaseTableDialog;
begin
  mRow := Default(TAtlasTestCaseRow);
  mRow.From := 0;
  mRow.Name := 'Null';
  mRow.Values := TArray<string>.Create('0', '0');
  mTable := Default(TAtlasTestCaseTable);
  mTable.Fixture := 'TRechnerTests';
  mTable.Method := 'Teile';
  mTable.Editable := True;
  mTable.Rows := TArray<TAtlasTestCaseRow>.Create(mRow);
  mDialog := TAtlasTestsCaseTableDialog.CreateDialog(nil, mTable, Default(TAtlasTestCaseTableHooks));
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.AreEqual(-1, mDialog.DebugRow);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTestsDialogSmokeTests.Compare;
var
  mDialog: TAtlasTestsCompareDialog;
begin
  mDialog := TAtlasTestsCompareDialog.CreateDialog(nil, 'TRechnerTests.Teile', 'a' + sLineBreak + 'c',
    TAtlasTestCompare.Build('a' + sLineBreak + 'b', 'a' + sLineBreak + 'c', False));
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.IsNull(mDialog.AcceptButton, 'ohne Freigabe kein Übernehmen');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTestsDialogSmokeTests.CompareApproval;
var
  mDialog: TAtlasTestsCompareDialog;
begin
  mDialog := TAtlasTestsCompareDialog.CreateDialog(nil, 'TRechnerTests.Bericht', '{"a": 2}',
    TAtlasTestCompare.Build('{"a": 1}', '{"a": 2}', True), True);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.IsNotNull(mDialog.AcceptButton);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTestsDialogSmokeTests.ListDialog;
var
  mList: TAtlasTestList;
  mDialog: TAtlasTestsListDialog;
begin
  mList := Default(TAtlasTestList);
  mList.Name := 'Langsame';
  mDialog := TAtlasTestsListDialog.CreateFor(nil, mList, True, TArray<string>.Create('Alle'),
    TArray<string>.Create('Benchmark'), Default(TAtlasTestListTexts));
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTestsDialogSmokeTests.Slowest;
var
  mRow: TAtlasTestSlowRow;
  mList: TAtlasTestSlowList;
  mDialog: TAtlasTestsSlowestDialog;
begin
  mRow := Default(TAtlasTestSlowRow);
  mRow.Test := 'Rechner.Tests.TRechnerTests.Teile';
  mRow.DurationMs := 1200;
  mRow.DurationText := '1,2 s';
  mRow.Slow := True;
  mRow.Caption := '1,2 s · langsam';
  mRow.BeforeText := '388 ms';
  mRow.Series := #$2583#$2583#$2583#$2588;
  mRow.Slower := True;
  mRow.SlowerText := '3,1× langsamer';
  mList := Default(TAtlasTestSlowList);
  mList.Rows := TArray<TAtlasTestSlowRow>.Create(mRow, Default(TAtlasTestSlowRow));
  mList.SlowerCount := 1;
  mList.SlowMs := 500;
  mList.Factor := 3;
  mList.MinMs := 50;
  mDialog := TAtlasTestsSlowestDialog.CreateDialog(nil, mList);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.AreEqual(2, Integer(mDialog.List.Items.Count), 'Zeilen nach DoShow');
    Assert.IsTrue(mDialog.OnlySlower.Enabled, 'ein Test ist langsamer geworden');
    mDialog.OnlySlower.Checked := True;
    Assert.AreEqual(1, Integer(mDialog.List.Items.Count), 'Filter „Nur langsamer gewordene“');
    Assert.AreEqual('388 ms', mDialog.List.Items[0].SubItems[0], 'Spalte „vorher (Median)“');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTestsDialogSmokeTests.PickTests;
var
  mPick: TAtlasTestPickList;
  mDialog: TAtlasTestsPickDialog;
begin
  mPick := Default(TAtlasTestPickList);
  mPick.Caption := 'Beim Laden ohne Datei erscheint eine Meldung';
  mPick.Rows := TArray<TAtlasTestPickRow>.Create(
    TAtlasTestPickRow.Make('Laden.Tests.TLadenTests.OhneDatei', TAtlasNamedTestState.Passed),
    TAtlasTestPickRow.Make('Kasse.Tests.TKasseTests.Summe', TAtlasNamedTestState.Failed));
  mPick.Chosen := TArray<string>.Create('Kasse.Tests.TKasseTests.Summe');
  mDialog := TAtlasTestsPickDialog.CreateDialog(nil, mPick);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.AreEqual(2, Integer(mDialog.List.Items.Count), 'Zeilen nach DoShow');
    Assert.IsTrue(mDialog.List.Items[0].Checked, 'der gewählte Test steht vorn');
    mDialog.Search.Text := 'laden';
    Assert.AreEqual(1, Integer(mDialog.List.Items.Count), 'Suche');
    mDialog.List.Items[0].Checked := True;
    mDialog.List.OnItemChecked(mDialog.List, mDialog.List.Items[0]);
    Assert.AreEqual('Kasse.Tests.TKasseTests.Summe,Laden.Tests.TLadenTests.OhneDatei',
      string.Join(',', mDialog.Pick.Chosen), 'die Suche lässt die Auswahl stehen');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTestsDialogSmokeTests.PickTestsWaitsForRows;
var
  mPick: TAtlasTestPickList;
  mDialog: TAtlasTestsPickDialog;
  mReading: Boolean;
begin
  mReading := True;
  mPick := Default(TAtlasTestPickList);
  mPick.Chosen := TArray<string>.Create('Kasse.Tests.TKasseTests.Summe');
  mPick.Load :=
    function(out ARows: TArray<TAtlasTestPickRow>): Boolean
    begin
      ARows := nil;
      Result := not mReading;
      if Result then
      begin
        ARows := TArray<TAtlasTestPickRow>.Create(
          TAtlasTestPickRow.Make('Laden.Tests.TLadenTests.OhneDatei', TAtlasNamedTestState.Passed),
          TAtlasTestPickRow.Make('Kasse.Tests.TKasseTests.Summe', TAtlasNamedTestState.Failed));
      end;
    end;
  mDialog := TAtlasTestsPickDialog.CreateDialog(nil, mPick);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.Search.Text := 'kasse';
    mDialog.Poll;
    Assert.AreEqual(0, Integer(mDialog.List.Items.Count));
    Assert.AreEqual(TAtlasTestsHostingTexts.Fmt(TAtlasTestsHostingTextId.TestsPickLoading, [1]),
      mDialog.Note.Caption, 'liest noch');
    mReading := False;
    mDialog.Poll;
    Assert.AreEqual(1, Integer(mDialog.List.Items.Count), 'gelesen, der Suchtext gilt weiter');
    Assert.IsTrue(mDialog.List.Items[0].Checked, 'die Wahl von vorher');
    Assert.AreEqual(TAtlasTestsHostingTexts.Fmt(TAtlasTestsHostingTextId.TestsPickCount, [1, 1]),
      mDialog.Note.Caption);
    Assert.AreEqual(Integer(mrNone), Integer(mDialog.ModalResult), 'bleibt offen');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTestsDialogSmokeTests.PickTestsClosesWithoutRows;
var
  mPick: TAtlasTestPickList;
  mDialog: TAtlasTestsPickDialog;
begin
  mPick := Default(TAtlasTestPickList);
  mPick.Load :=
    function(out ARows: TArray<TAtlasTestPickRow>): Boolean
    begin
      ARows := nil;
      Result := True;
    end;
  mDialog := TAtlasTestsPickDialog.CreateDialog(nil, mPick);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.Poll;
    Assert.AreEqual(Integer(mrCancel), Integer(mDialog.ModalResult));
    Assert.IsFalse(Assigned(mDialog.Pick.Load), 'der Ablauf sagt danach, dass es keine Tests gibt');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTestsDialogSmokeTests.Benchmark;
var
  mNow, mBefore: TAtlasBenchmarkRow;
  mView: TAtlasBenchmarkView;
  mDialog: TAtlasTestsBenchmarkDialog;
begin
  mNow := Default(TAtlasBenchmarkRow);
  mNow.Caption := 'Rechner.Tests.TRechnerTests.Teile';
  mNow.Median := '2,12 s';
  mNow.Spread := '±0,05';
  mNow.Range := '2,05 … 2,21';
  mNow.Runs := '6 von 7';
  mNow.Change := '12 % schneller';
  mBefore := Default(TAtlasBenchmarkRow);
  mBefore.Caption := 'letzter Commit 3fa81c2';
  mBefore.Median := '2,41 s';
  mBefore.Before := True;
  mView := Default(TAtlasBenchmarkView);
  mView.Title := 'TRechnerTests.Teile';
  mView.Rows := TArray<TAtlasBenchmarkRow>.Create(mNow, mBefore);
  mView.Notes := TArray<string>.Create('Ausreißer verworfen: Lauf 3');
  mDialog := TAtlasTestsBenchmarkDialog.CreateDialog(nil, mView);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.AreEqual(2, Integer(mDialog.List.Items.Count), 'Zeilen nach DoShow');
    // Einrückung wie TAtlasTestsBenchmarkRows.Caption (Hosting.ResultLists): vier Leerzeichen.
    Assert.AreEqual('    letzter Commit 3fa81c2',
      mDialog.List.Items[1].Caption, 'Zeile des früheren Stands eingerückt');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTestsDialogSmokeTests.Traces;
var
  mFile, mKey: TAtlasTraceRow;
  mView, mAfter: TAtlasTraceView;
  mRemove: TAtlasTraceRemoveFunc;
  mDialog: TAtlasTestsTracesDialog;
begin
  mFile := Default(TAtlasTraceRow);
  mFile.Fixture := 'TTestExport';
  mFile.Text := '+ Projektordner\Export\out.csv (angelegt)';
  mFile.FileName := 'Tests\Export.Tests.pas';
  mFile.Line := 12;
  mFile.Removable := True;
  mKey := Default(TAtlasTraceRow);
  mKey.Fixture := 'TTestSettings';
  mKey.Text := '~ %APPDATA%\Demo\recent.json (geändert)';
  mAfter := Default(TAtlasTraceView);
  mAfter.Title := 'Spuren der Tests: Lauf je Fixture';
  mAfter.Rows := TArray<TAtlasTraceRow>.Create(mKey);
  mView := Default(TAtlasTraceView);
  mView.Title := mAfter.Title;
  mView.Rows := TArray<TAtlasTraceRow>.Create(mFile, mKey);
  mView.Notes := TArray<string>.Create('Die Suche brach nach 30 s ab.');
  mRemove :=
    function: TAtlasTraceView
    begin
      Result := mAfter;
    end;
  mDialog := TAtlasTestsTracesDialog.CreateDialog(nil, mView, mRemove);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.AreEqual(2, Integer(mDialog.List.Items.Count), 'Zeilen nach DoShow');
    mDialog.RemoveTraces;
    Assert.AreEqual(1, Integer(mDialog.List.Items.Count), 'Zeilen nach „Spuren entfernen“');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTestsDialogSmokeTests.ListKeysChooseOnReturn;
var
  mKey: Word;
  mChosen: Integer;
  mChoose: TProc;
begin
  mChosen := 0;
  mChoose :=
    procedure
    begin
      Inc(mChosen);
    end;
  mKey := vkReturn;
  TAtlasTestsListKeys.ChooseOnReturn(mKey, mChoose);
  Assert.AreEqual(1, mChosen, 'Eingabetaste wählt');
  Assert.AreEqual(0, Integer(mKey), 'Taste verbraucht');
  mKey := vkEscape;
  TAtlasTestsListKeys.ChooseOnReturn(mKey, mChoose);
  Assert.AreEqual(1, mChosen, 'andere Tasten wählen nicht');
  Assert.AreEqual(Integer(vkEscape), Integer(mKey), 'Taste bleibt');
end;

procedure TAtlasTestsDialogSmokeTests.Bisect;
var
  mInfo: TAtlasBisectInfo;
  mDialog: TAtlasTestsBisectDialog;
begin
  mInfo := Default(TAtlasBisectInfo);
  mInfo.Summary := 'Rechner.Tests.TRechnerTests.Teile wird rot, wenn diese 2 Tests vorher laufen:';
  mInfo.Culprits := TArray<string>.Create('Rechner.Tests.TStateTests.Set', 'Rechner.Tests.TStateTests.Reset');
  mInfo.Stats := '11 Läufe in 3:40 min.';
  mDialog := TAtlasTestsBisectDialog.CreateDialog(nil, mInfo);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.AreEqual(2, Integer(mDialog.List.Items.Count), 'Verursacher nach DoShow');
    Assert.AreEqual(0, mDialog.ChosenIndex, 'erste Zeile gewählt');
    Assert.IsTrue(TAtlasTestsBisectDialog.ChoiceOf(mrYes) = TAtlasBisectChoice.GoToCulprit);
    Assert.IsTrue(TAtlasTestsBisectDialog.ChoiceOf(mrRetry) = TAtlasBisectChoice.DebugBoth);
    Assert.IsTrue(TAtlasTestsBisectDialog.ChoiceOf(mrCancel) = TAtlasBisectChoice.Close);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTestsDialogSmokeTests.SlowestWithPhases;
var
  mRow: TAtlasTestSlowRow;
  mList: TAtlasTestSlowList;
  mDialog: TAtlasTestsSlowestDialog;
begin
  mRow := Default(TAtlasTestSlowRow);
  mRow.Test := 'Rechner.Tests.TRechnerTests.Teile';
  mRow.DurationText := '1,2 s';
  mRow.Caption := '1,2 s';
  mRow.SetupText := '900 ms';
  mRow.TestText := '200 ms';
  mRow.TearDownText := '90 ms';
  mList := Default(TAtlasTestSlowList);
  mList.Rows := TArray<TAtlasTestSlowRow>.Create(mRow);
  mList.HasPhases := True;
  mDialog := TAtlasTestsSlowestDialog.CreateDialog(nil, mList);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.AreEqual(1, Integer(mDialog.List.Items.Count));
    // Dauer | vorher | Verlauf | Setup | Ausführung | TearDown | Test: Die Zeiten stehen vor dem Namen des Tests.
    Assert.AreEqual('900 ms', mDialog.List.Items[0].SubItems[2], 'Spalte „Setup“');
    Assert.AreEqual('200 ms', mDialog.List.Items[0].SubItems[3], 'Spalte „Ausführung“');
    Assert.AreEqual('90 ms', mDialog.List.Items[0].SubItems[4], 'Spalte „TearDown“');
    Assert.AreEqual('Rechner.Tests.TRechnerTests.Teile', mDialog.List.Items[0].SubItems[5]);
  finally
    mDialog.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTestsDialogSmokeTests);

end.
