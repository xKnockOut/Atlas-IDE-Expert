/// <summary>Tests des Fensters mit dem Ergebnis der Suche nach dem verursachenden Commit bzw. Block.</summary>
unit Atlas.IDE.Tests.Testing.Hosting.BreakingCommitDialog.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tests.Testing.Contract.BreakingSearch;

type
  /// <summary>Aufbau, Auswahl und Knöpfe des Fensters je Zustand.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TBreakingCommitDialogTests = class
  private
    /// <summary>Ergebnis mit ARows Läufen; der letzte ist rot und der Verursacher.</summary>
    function Found(ARows: Integer): TAtlasBreakingInfo;
    /// <summary>Ergebnis ohne Läufe mit der Aussage ASummary.</summary>
    function Empty(const ASummary: string): TAtlasBreakingInfo;
  public
    /// <summary>Gefüllt: Zeilen, Auswahl auf dem Verursacher, Startfokus auf der Liste.</summary>
    [Test]
    procedure RowsWithCulpritSelected;
    /// <summary>Erster Knopf ist die Vorgabe, „Schließen“ der letzte und liegt auf Esc.</summary>
    [Test]
    procedure FirstActionIsDefault;
    /// <summary>Ohne Läufe keine Liste, nur „Schließen“, das Enter und Esc nimmt.</summary>
    [Test]
    procedure WithoutRowsOnlyClose;
    /// <summary>Eine lange Aussage macht das Fenster höher.</summary>
    [Test]
    procedure LongSummaryNeedsMoreHeight;
    /// <summary>Jede Wahl kommt über ihr ModalResult zurück, alles andere heißt „geschlossen“.</summary>
    [Test]
    procedure ChoiceFromModalResult;
    /// <summary>Sehr viele Läufe: Die Höhe bleibt, die Liste rollt.</summary>
    [Test]
    procedure ManyRowsKeepTheHeight;
  end;

implementation

uses
  System.SysUtils,
  System.UITypes,
  Atlas.IDE.Tests.Testing.Hosting.BreakingCommitDialog,
  Atlas.Tests.DialogSmoke;

const
  /// <summary>Aussage mit einer Zeile.</summary>
  cSummary = 'Verursacher: c57e8c4.';

{ TBreakingCommitDialogTests }

function TBreakingCommitDialogTests.Found(ARows: Integer): TAtlasBreakingInfo;
var
  mIndex: Integer;
begin
  Result := Empty(cSummary);
  Result.Stats := '3 Stände gebaut (23 Commits im Bereich)';
  SetLength(Result.Rows, ARows);
  for mIndex := 0 to ARows - 1 do
  begin
    Result.Rows[mIndex] := Default(TAtlasBreakingRow);
    Result.Rows[mIndex].Step := (mIndex + 1).ToString;
    Result.Rows[mIndex].Subject := 'Commit ' + mIndex.ToString;
    Result.Rows[mIndex].Outcome := 'gut';
  end;
  Result.Rows[ARows - 1].Failed := True;
  Result.Rows[ARows - 1].Selected := True;
  SetLength(Result.Actions, 2);
  Result.Actions[0].Caption := 'Zum Commit';
  Result.Actions[0].Choice := TAtlasBreakingChoice.Open;
  Result.Actions[1].Caption := 'Vergleich';
  Result.Actions[1].Choice := TAtlasBreakingChoice.Compare;
end;

function TBreakingCommitDialogTests.Empty(const ASummary: string): TAtlasBreakingInfo;
begin
  Result := Default(TAtlasBreakingInfo);
  Result.Title := 'Atlas';
  Result.Summary := ASummary;
  Result.Columns := TArray<string>.Create('Schritt', 'Commit', 'Ergebnis');
end;

procedure TBreakingCommitDialogTests.RowsWithCulpritSelected;
var
  mDialog: TAtlasTestsBreakingCommitDialog;
begin
  mDialog := TAtlasTestsBreakingCommitDialog.CreateDialog(nil, Found(3));
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.AreEqual(3, Integer(mDialog.List.Items.Count), 'Zeilen');
    Assert.AreEqual(2, mDialog.List.SelectedRow, 'Auswahl');
    Assert.AreEqual('gut', mDialog.List.Items[0].SubItems[1]);
    Assert.IsTrue(mDialog.ActiveControl = mDialog.List, 'Startfokus');
  finally
    mDialog.Free;
  end;
end;

procedure TBreakingCommitDialogTests.FirstActionIsDefault;
var
  mDialog: TAtlasTestsBreakingCommitDialog;
begin
  mDialog := TAtlasTestsBreakingCommitDialog.CreateDialog(nil, Found(1));
  try
    Assert.AreEqual(3, Integer(Length(mDialog.Buttons)));
    Assert.IsTrue(mDialog.Buttons[0].Default, 'Enter');
    Assert.IsFalse(mDialog.Buttons[1].Default, 'nur einer');
    Assert.IsFalse(mDialog.Buttons[2].Default, 'nur einer');
    Assert.IsTrue(mDialog.Buttons[2].Cancel, 'Esc');
    Assert.IsTrue(TAtlasTestsBreakingCommitDialog.ChoiceOf(mDialog.Buttons[1].ModalResult) =
      TAtlasBreakingChoice.Compare);
  finally
    mDialog.Free;
  end;
end;

procedure TBreakingCommitDialogTests.WithoutRowsOnlyClose;
var
  mDialog: TAtlasTestsBreakingCommitDialog;
begin
  mDialog := TAtlasTestsBreakingCommitDialog.CreateDialog(nil, Empty(cSummary));
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 0);
    Assert.IsTrue(mDialog.List = nil, 'keine leere Liste');
    Assert.AreEqual(1, Integer(Length(mDialog.Buttons)));
    Assert.IsTrue(mDialog.Buttons[0].Default and mDialog.Buttons[0].Cancel);
    Assert.IsTrue(mDialog.ActiveControl = mDialog.Buttons[0], 'Startfokus');
  finally
    mDialog.Free;
  end;
end;

procedure TBreakingCommitDialogTests.LongSummaryNeedsMoreHeight;
var
  mShort, mLong: TAtlasTestsBreakingCommitDialog;
begin
  mShort := TAtlasTestsBreakingCommitDialog.CreateDialog(nil, Empty(cSummary));
  try
    mLong := TAtlasTestsBreakingCommitDialog.CreateDialog(nil, Empty(cSummary + sLineBreak + StringOfChar('x', 400)));
    try
      Assert.IsTrue(mLong.ClientHeight > mShort.ClientHeight);
    finally
      mLong.Free;
    end;
  finally
    mShort.Free;
  end;
end;

procedure TBreakingCommitDialogTests.ChoiceFromModalResult;
var
  mChoice: TAtlasBreakingChoice;
begin
  for mChoice := Low(TAtlasBreakingChoice) to High(TAtlasBreakingChoice) do
  begin
    Assert.IsTrue(TAtlasTestsBreakingCommitDialog.ChoiceOf(TAtlasTestsBreakingCommitDialog.cChoiceBase +
      Ord(mChoice)) = mChoice);
  end;
  Assert.IsTrue(TAtlasTestsBreakingCommitDialog.ChoiceOf(mrCancel) = TAtlasBreakingChoice.Close);
end;

procedure TBreakingCommitDialogTests.ManyRowsKeepTheHeight;
var
  mFew, mMany: TAtlasTestsBreakingCommitDialog;
begin
  mFew := TAtlasTestsBreakingCommitDialog.CreateDialog(nil, Found(2));
  try
    mMany := TAtlasTestsBreakingCommitDialog.CreateDialog(nil, Found(200));
    try
      Assert.AreEqual(Integer(mFew.ClientHeight), Integer(mMany.ClientHeight));
    finally
      mMany.Free;
    end;
  finally
    mFew.Free;
  end;
end;

end.
