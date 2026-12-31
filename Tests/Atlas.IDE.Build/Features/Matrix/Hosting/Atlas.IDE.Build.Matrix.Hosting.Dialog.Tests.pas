unit Atlas.IDE.Build.Matrix.Hosting.Dialog.Tests;

// Dialog „Alle Kombinationen bauen“ (#553): entsteht mit kleinster Eingabe und bekommt Fenster für sich und alle
// Steuerelemente (TAtlasDialogSmoke), zeigt je Kombination eine Zeile und je Meldung der gewählten eine Zeile, trägt
// die Marke „nur hier“ und springt nur zu einer gewählten Meldung.

interface

uses
  DUnitX.TestFramework,
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.Framework.MatrixRows.Matrix;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasMatrixDialogTests = class
  private
    function Combo(const AConfig, APlatform: string): TAtlasMatrixCombo;
    function Msg(ASeverity: TAtlasCompilerSeverity; const ACode, AFile: string; ALine: Integer): TAtlasCompilerMessage;
    function Rows: TArray<TAtlasMatrixRow>;
  public
    [Test]
    procedure BuildsWithWindowAndOneRowPerCombination;
    [Test]
    procedure BuildsWithoutAnyRow;
    [Test]
    procedure ShowsTheMessagesOfTheSelectedCombination;
    [Test]
    procedure MarksTheMessageThatOccursOnlyThere;
    [Test]
    procedure InfoMessagesAreNotListed;
    [Test]
    procedure JumpNeedsASelectedMessage;
    [Test]
    procedure JumpClosesWithOkAndNamesThePlace;
    [Test]
    procedure NotBuiltRowShowsItsReason;
  end;

implementation

uses
  System.UITypes,
  Atlas.IDE.Build.Matrix.Hosting.Dialog,
  Atlas.Tests.DialogSmoke;

function TAtlasMatrixDialogTests.Combo(const AConfig, APlatform: string): TAtlasMatrixCombo;
begin
  Result.Config := AConfig;
  Result.Platform := APlatform;
end;

function TAtlasMatrixDialogTests.Msg(ASeverity: TAtlasCompilerSeverity; const ACode, AFile: string;
  ALine: Integer): TAtlasCompilerMessage;
begin
  Result := Default(TAtlasCompilerMessage);
  Result.Severity := ASeverity;
  Result.Code := ACode;
  Result.FileName := AFile;
  Result.Line := ALine;
  Result.Text := 'text ' + ACode;
end;

function TAtlasMatrixDialogTests.Rows: TArray<TAtlasMatrixRow>;
begin
  SetLength(Result, 3);
  Result[0] := TAtlasBuildMatrix.Built(Combo('Debug', 'Win32'), True, 1500,
    TArray<TAtlasCompilerMessage>.Create(Msg(TAtlasCompilerSeverity.Warning, 'W1036', 'C:\P\Unit1.pas', 30)));
  Result[1] := TAtlasBuildMatrix.Built(Combo('Debug', 'Win64'), False, 1700,
    TArray<TAtlasCompilerMessage>.Create(Msg(TAtlasCompilerSeverity.Warning, 'W1036', 'C:\P\Unit1.pas', 30),
      Msg(TAtlasCompilerSeverity.Error, 'E2010', 'C:\P\Unit1.pas', 12),
      Msg(TAtlasCompilerSeverity.Info, '', '', 0)));
  Result[2] := TAtlasBuildMatrix.NewRow(Combo('Release', 'Win64'));
  Result[2].State := TAtlasMatrixState.NotBuilt;
  Result[2].Reason := 'Debugger läuft';
  TAtlasBuildMatrix.MarkOnlyHere(Result);
end;

procedure TAtlasMatrixDialogTests.BuildsWithWindowAndOneRowPerCombination;
var
  mDialog: TAtlasMatrixDialog;
begin
  mDialog := TAtlasMatrixDialog.CreateDialog(nil, Rows);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.AreEqual(3, mDialog.RowCount);
    Assert.AreEqual('Debug|Win32', mDialog.ResultText(0, 0));
    Assert.AreEqual('1', mDialog.ResultText(1, 3), 'ein Fehler');
    Assert.AreEqual('1', mDialog.ResultText(1, 6), 'eine Meldung nur hier');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasMatrixDialogTests.BuildsWithoutAnyRow;
var
  mDialog: TAtlasMatrixDialog;
begin
  mDialog := TAtlasMatrixDialog.CreateDialog(nil, nil);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.AreEqual(0, mDialog.RowCount);
    Assert.AreEqual(0, mDialog.MessageCount);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasMatrixDialogTests.ShowsTheMessagesOfTheSelectedCombination;
var
  mDialog: TAtlasMatrixDialog;
begin
  mDialog := TAtlasMatrixDialog.CreateDialog(nil, Rows);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.SelectRow(0);
    Assert.AreEqual(1, mDialog.MessageCount);
    mDialog.SelectRow(1);
    Assert.AreEqual(2, mDialog.MessageCount);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasMatrixDialogTests.MarksTheMessageThatOccursOnlyThere;
var
  mDialog: TAtlasMatrixDialog;
begin
  mDialog := TAtlasMatrixDialog.CreateDialog(nil, Rows);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.SelectRow(1);
    Assert.IsFalse(mDialog.MessageMarked(0), 'gemeinsame Warnung');
    Assert.IsTrue(mDialog.MessageMarked(1), 'Fehler nur unter Win64');
    Assert.IsTrue(mDialog.NoteText.Contains('1'), mDialog.NoteText);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasMatrixDialogTests.InfoMessagesAreNotListed;
var
  mDialog: TAtlasMatrixDialog;
begin
  mDialog := TAtlasMatrixDialog.CreateDialog(nil, Rows);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.SelectRow(1);
    Assert.AreEqual(2, mDialog.MessageCount, 'ohne die Info-Meldung');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasMatrixDialogTests.JumpNeedsASelectedMessage;
var
  mDialog: TAtlasMatrixDialog;
begin
  mDialog := TAtlasMatrixDialog.CreateDialog(nil, Rows);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.SelectRow(1);
    mDialog.PressJump;
    Assert.IsFalse(mDialog.HasJump);
    Assert.AreNotEqual(Integer(mrOk), Integer(mDialog.ModalResult));
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasMatrixDialogTests.JumpClosesWithOkAndNamesThePlace;
var
  mDialog: TAtlasMatrixDialog;
begin
  mDialog := TAtlasMatrixDialog.CreateDialog(nil, Rows);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.SelectRow(1);
    mDialog.SelectMessage(1);
    mDialog.PressJump;
    Assert.IsTrue(mDialog.HasJump);
    Assert.AreEqual(Integer(mrOk), Integer(mDialog.ModalResult));
    Assert.AreEqual(12, mDialog.JumpTarget.Line);
    Assert.AreEqual('C:\P\Unit1.pas', mDialog.JumpTarget.FileName);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasMatrixDialogTests.NotBuiltRowShowsItsReason;
var
  mDialog: TAtlasMatrixDialog;
begin
  mDialog := TAtlasMatrixDialog.CreateDialog(nil, Rows);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.SelectRow(2);
    Assert.AreEqual('Debugger läuft', mDialog.NoteText);
    Assert.AreEqual(0, mDialog.MessageCount);
  finally
    mDialog.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasMatrixDialogTests);

end.
