unit Atlas.IDE.Build.VersionInfo.Hosting.Dialog.Tests;

// Dialog „Versionsinfo“ (#790): entsteht mit kleinster Eingabe und bekommt Fenster für sich und alle Steuerelemente
// (TAtlasDialogSmoke), zeigt je Versionsoption und Schlüssel eine Zeile und je Basis, Konfiguration und Plattform eine
// Spalte, schreibt Eingaben, „Für alle setzen“ und „Abweichung entfernen“ über OnWrite in die Projektoptionen und
// zeigt danach den neuen Stand. Das Eingabefeld über einer Zelle lässt Enter und Esc nicht an den Dialog.
// Klick und Überfahren füllen die Liste nicht neu und machen höchstens die alte und die neue Zeile ungültig (#3883).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasVersionInfoDialogTests = class
  public
    [Test]
    procedure BuildsWithWindowAndShowsAllRows;
    [Test]
    procedure LabelsNameRowsAndColumns;
    [Test]
    procedure EditWritesTheValueToTheCellsLevel;
    [Test]
    procedure EditWithWrongNumberWritesNothing;
    [Test]
    procedure EditWithInheritedValueWritesNothing;
    [Test]
    procedure SetForAllWritesTheBaseAndClearsDeviations;
    [Test]
    procedure RemoveDeviationMakesTheCellInherited;
    [Test]
    procedure BaseCellHasNothingToRemove;
    [Test]
    procedure FailedWriteKeepsTheTable;
    [Test]
    procedure CellHintNamesValueAndOrigin;
    [Test]
    procedure CellHintOfUnsetValueSaysNotSet;
    [Test]
    procedure BeginEditAndEnterApplies;
    [Test]
    procedure EscapeClosesTheEditWithoutWriting;
    [Test]
    procedure CellEditKeepsEnterAndEscapeFromTheDialog;
    [Test]
    procedure ListStartsWithTheMajorVersion;
    [Test]
    procedure SelectCellRedrawsOnlyOldAndNewRow;
    [Test]
    procedure HoverKeepsTheRowsAndRedrawsNoOtherRow;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  Winapi.Windows,
  Winapi.Messages,
  Winapi.CommCtrl,
  Vcl.Controls,
  Atlas.Vcl.Controls.ListView,
  Atlas.IDE.Build.VersionInfo.Contract,
  Atlas.IDE.Build.VersionInfo.Providers.View,
  Atlas.IDE.Build.VersionInfo.Hosting.Texts,
  Atlas.IDE.Build.VersionInfo.Hosting.Dialog,
  Atlas.Tests.DialogSmoke;

const
  cRowBuild = 3;
  cRowCompany = 7;
  cColumnBase = 0;
  cColumnDebug32 = 1;
  cColumnRelease32 = 3;

type
  /// <summary>Nimmt die Schreibaufträge des Dialogs auf.</summary>
  TWriteRecorder = class
  public
    Writes: TArray<TAtlasVersionWrite>;
    Succeed: Boolean;
    constructor Create;
    function Write(const AWrites: TArray<TAtlasVersionWrite>): Boolean;
  end;

constructor TWriteRecorder.Create;
begin
  inherited Create;
  Succeed := True;
end;

function TWriteRecorder.Write(const AWrites: TArray<TAtlasVersionWrite>): Boolean;
begin
  Writes := Writes + AWrites;
  Result := Succeed;
end;

function Level(const ASite: TAtlasVersionSite; const AName, AValue: string): TAtlasVersionLevel;
begin
  Result := Default(TAtlasVersionLevel);
  Result.Site := ASite;
  Result := Result.WithValue(AName, AValue);
end;

function Column(const ASite: TAtlasVersionSite): TAtlasVersionColumn;
begin
  Result := Default(TAtlasVersionColumn);
  Result.Site := ASite;
end;

/// <summary>Projekt mit Basis, Debug und Release je für Win32 und Win64; die Basis trägt Version und Schlüssel,
/// Release Win32 weicht bei der Buildnummer ab, wenn ADeviation gesetzt ist.</summary>
function Sample(ADeviation: Boolean): TAtlasVersionSnapshot;
var
  mBase: TAtlasVersionLevel;
begin
  Result := Default(TAtlasVersionSnapshot);
  Result.Project := 'C:\P\App.dproj';
  Result.Columns := [Column(TAtlasVersionSite.Make(True, '', '')),
    Column(TAtlasVersionSite.Make(False, 'Debug', 'Win32')), Column(TAtlasVersionSite.Make(False, 'Debug', 'Win64')),
    Column(TAtlasVersionSite.Make(False, 'Release', 'Win32')),
    Column(TAtlasVersionSite.Make(False, 'Release', 'Win64'))];
  mBase := Level(TAtlasVersionSite.Make(True, '', ''), 'VerInfo_MajorVer', '1');
  mBase := mBase.WithValue('VerInfo_Build', '5');
  mBase := mBase.WithValue('VerInfo_IncludeVerInfo', 'true');
  mBase := mBase.WithValue('VerInfo_Keys', 'CompanyName=ACME;FileDescription=Main app');
  Result.Levels := [mBase];
  if ADeviation then
  begin
    Result.Levels := Result.Levels + [Level(TAtlasVersionSite.Make(False, 'Release', 'Win32'), 'VerInfo_Build', '9')];
  end;
end;

/// <summary>Fläche der Zeilen AFirst bis ALast der Liste.</summary>
function RowsRect(AList: TAtlasListView; AFirst, ALast: Integer): TRect;
var
  mLast: TRect;
begin
  Result := Default(TRect);
  mLast := Default(TRect);
  ListView_GetItemRect(AList.Handle, AFirst, Result, LVIR_BOUNDS);
  ListView_GetItemRect(AList.Handle, ALast, mLast, LVIR_BOUNDS);
  Result.Bottom := mLast.Bottom;
end;

/// <summary>Ungültige Fläche der Liste liegt ganz in ARows (oder es gibt keine).</summary>
procedure AssertDirtyWithin(AList: TAtlasListView; const ARows: TRect; const AWhat: string);
var
  mDirty: TRect;
begin
  mDirty := Default(TRect);
  if GetUpdateRect(AList.Handle, mDirty, False) then
  begin
    Assert.IsTrue(mDirty.Top >= ARows.Top, AWhat + ': nichts darüber ungültig');
    Assert.IsTrue(mDirty.Bottom <= ARows.Bottom, AWhat + ': nichts darunter ungültig');
  end;
end;

function NewDialog(const ASnapshot: TAtlasVersionSnapshot; const ARecorder: TWriteRecorder): TAtlasVersionInfoDialog;
begin
  Result := TAtlasVersionInfoDialog.CreateDialog(nil, 'App.dproj', ASnapshot, TAtlasVersionInfoView.Create);
  Result.OnWrite :=
    function(const AWrites: TArray<TAtlasVersionWrite>): Boolean
    begin
      Result := ARecorder.Write(AWrites);
    end;
end;

{ TAtlasVersionInfoDialogTests }

procedure TAtlasVersionInfoDialogTests.BuildsWithWindowAndShowsAllRows;
var
  mDialog: TAtlasVersionInfoDialog;
  mRecorder: TWriteRecorder;
begin
  mRecorder := TWriteRecorder.Create;
  mDialog := NewDialog(Sample(False), mRecorder);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    // Sieben Optionen und die zehn üblichen Schlüssel.
    Assert.AreEqual(17, Integer(Length(mDialog.Table.Rows)));
    Assert.AreEqual(5, Integer(Length(mDialog.Table.Columns)));
    Assert.IsFalse(mDialog.CanSetForAll, 'ohne gewählte Zelle');
    Assert.IsFalse(mDialog.CanRemove, 'ohne gewählte Zelle');
  finally
    mDialog.Free;
    mRecorder.Free;
  end;
end;

procedure TAtlasVersionInfoDialogTests.LabelsNameRowsAndColumns;
var
  mDialog: TAtlasVersionInfoDialog;
  mRecorder: TWriteRecorder;
begin
  mRecorder := TWriteRecorder.Create;
  mDialog := NewDialog(Sample(False), mRecorder);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    Assert.AreEqual('Build', TAtlasVersionInfoStrings.RowLabel(mDialog.Table.Rows[cRowBuild].Name));
    Assert.AreEqual('CompanyName', TAtlasVersionInfoStrings.RowLabel(mDialog.Table.Rows[cRowCompany].Name));
    Assert.AreEqual('Release / Win32',
      TAtlasVersionInfoStrings.ColumnCaption(mDialog.Table.SiteAt(cColumnRelease32)));
  finally
    mDialog.Free;
    mRecorder.Free;
  end;
end;

procedure TAtlasVersionInfoDialogTests.EditWritesTheValueToTheCellsLevel;
var
  mDialog: TAtlasVersionInfoDialog;
  mRecorder: TWriteRecorder;
begin
  mRecorder := TWriteRecorder.Create;
  mDialog := NewDialog(Sample(False), mRecorder);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.SelectCell(cRowBuild, cColumnRelease32);
    Assert.IsTrue(mDialog.EditCell(' 12 ') = TAtlasVersionProblem.None);
    Assert.AreEqual(1, Integer(Length(mRecorder.Writes)));
    Assert.AreEqual('release|win32', mRecorder.Writes[0].Site.Key);
    Assert.AreEqual('VerInfo_Build', mRecorder.Writes[0].Option);
    Assert.AreEqual('12', mRecorder.Writes[0].Value);
    Assert.AreEqual('12', mDialog.Table.CellText(cRowBuild, cColumnRelease32));
    Assert.AreEqual('5', mDialog.Table.CellText(cRowBuild, cColumnDebug32), 'andere Spalten erben weiter');
    Assert.IsTrue(mDialog.Table.Rows[cRowBuild].Cells[cColumnRelease32].Differs);
  finally
    mDialog.Free;
    mRecorder.Free;
  end;
end;

procedure TAtlasVersionInfoDialogTests.EditWithWrongNumberWritesNothing;
var
  mDialog: TAtlasVersionInfoDialog;
  mRecorder: TWriteRecorder;
begin
  mRecorder := TWriteRecorder.Create;
  mDialog := NewDialog(Sample(False), mRecorder);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.SelectCell(cRowBuild, cColumnRelease32);
    Assert.IsTrue(mDialog.EditCell('abc') = TAtlasVersionProblem.NotNumber);
    Assert.AreEqual(0, Integer(Length(mRecorder.Writes)));
    Assert.AreEqual('5', mDialog.Table.CellText(cRowBuild, cColumnRelease32));
  finally
    mDialog.Free;
    mRecorder.Free;
  end;
end;

procedure TAtlasVersionInfoDialogTests.EditWithInheritedValueWritesNothing;
var
  mDialog: TAtlasVersionInfoDialog;
  mRecorder: TWriteRecorder;
begin
  mRecorder := TWriteRecorder.Create;
  mDialog := NewDialog(Sample(False), mRecorder);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.SelectCell(cRowBuild, cColumnRelease32);
    // Der Wert gleicht dem geerbten: Die Konfiguration bekommt keinen eigenen.
    Assert.IsTrue(mDialog.EditCell('5') = TAtlasVersionProblem.None);
    Assert.AreEqual(0, Integer(Length(mRecorder.Writes)));
  finally
    mDialog.Free;
    mRecorder.Free;
  end;
end;

procedure TAtlasVersionInfoDialogTests.SetForAllWritesTheBaseAndClearsDeviations;
var
  mDialog: TAtlasVersionInfoDialog;
  mRecorder: TWriteRecorder;
begin
  mRecorder := TWriteRecorder.Create;
  mDialog := NewDialog(Sample(True), mRecorder);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.SelectCell(cRowBuild, cColumnRelease32);
    Assert.IsTrue(mDialog.CanSetForAll);
    mDialog.SetForAllCell;
    Assert.AreEqual(2, Integer(Length(mRecorder.Writes)));
    Assert.AreEqual('9', mDialog.Table.CellText(cRowBuild, cColumnBase));
    Assert.AreEqual('9', mDialog.Table.CellText(cRowBuild, cColumnDebug32));
    Assert.IsFalse(mDialog.Table.Rows[cRowBuild].Cells[cColumnRelease32].Own, 'die Abweichung ist weg');
    Assert.IsFalse(mDialog.Table.Rows[cRowBuild].Differs);
  finally
    mDialog.Free;
    mRecorder.Free;
  end;
end;

procedure TAtlasVersionInfoDialogTests.RemoveDeviationMakesTheCellInherited;
var
  mDialog: TAtlasVersionInfoDialog;
  mRecorder: TWriteRecorder;
begin
  mRecorder := TWriteRecorder.Create;
  mDialog := NewDialog(Sample(True), mRecorder);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.SelectCell(cRowBuild, cColumnRelease32);
    Assert.IsTrue(mDialog.CanRemove);
    mDialog.RemoveDeviation;
    Assert.AreEqual(1, Integer(Length(mRecorder.Writes)));
    Assert.IsTrue(mRecorder.Writes[0].Remove);
    Assert.AreEqual('5', mDialog.Table.CellText(cRowBuild, cColumnRelease32));
    Assert.IsFalse(mDialog.CanRemove, 'nichts mehr zu entfernen');
  finally
    mDialog.Free;
    mRecorder.Free;
  end;
end;

procedure TAtlasVersionInfoDialogTests.BaseCellHasNothingToRemove;
var
  mDialog: TAtlasVersionInfoDialog;
  mRecorder: TWriteRecorder;
begin
  mRecorder := TWriteRecorder.Create;
  mDialog := NewDialog(Sample(True), mRecorder);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.SelectCell(cRowBuild, cColumnBase);
    Assert.IsFalse(mDialog.CanRemove);
    mDialog.RemoveDeviation;
    Assert.AreEqual(0, Integer(Length(mRecorder.Writes)));
  finally
    mDialog.Free;
    mRecorder.Free;
  end;
end;

procedure TAtlasVersionInfoDialogTests.FailedWriteKeepsTheTable;
var
  mDialog: TAtlasVersionInfoDialog;
  mRecorder: TWriteRecorder;
begin
  mRecorder := TWriteRecorder.Create;
  mRecorder.Succeed := False;
  mDialog := NewDialog(Sample(False), mRecorder);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.SelectCell(cRowBuild, cColumnRelease32);
    mDialog.EditCell('12');
    Assert.AreEqual(1, Integer(Length(mRecorder.Writes)), 'der Schreibversuch fand statt');
    Assert.AreEqual('5', mDialog.Table.CellText(cRowBuild, cColumnRelease32), 'die Tabelle zeigt den alten Stand');
  finally
    mDialog.Free;
    mRecorder.Free;
  end;
end;

procedure TAtlasVersionInfoDialogTests.CellHintNamesValueAndOrigin;
var
  mDialog: TAtlasVersionInfoDialog;
  mRecorder: TWriteRecorder;
  mHint: string;
begin
  mRecorder := TWriteRecorder.Create;
  mDialog := NewDialog(Sample(True), mRecorder);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mHint := mDialog.CellHint(cRowBuild, cColumnRelease32);
    Assert.Contains(mHint, 'Release / Win32');
    Assert.Contains(mHint, '9');
    mHint := mDialog.CellHint(cRowBuild, cColumnDebug32);
    Assert.Contains(mHint, '5');
    Assert.AreEqual('', mDialog.CellHint(99, 0));
  finally
    mDialog.Free;
    mRecorder.Free;
  end;
end;

procedure TAtlasVersionInfoDialogTests.CellHintOfUnsetValueSaysNotSet;
var
  mDialog: TAtlasVersionInfoDialog;
  mRecorder: TWriteRecorder;
begin
  mRecorder := TWriteRecorder.Create;
  mDialog := NewDialog(Sample(False), mRecorder);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    // Zeile „Release“ (Index 2): keine Ebene setzt sie.
    Assert.AreEqual('', mDialog.Table.CellText(2, cColumnBase));
    Assert.IsFalse(mDialog.CellHint(2, cColumnBase) = '');
    Assert.IsFalse(mDialog.Table.Rows[2].Cells[cColumnBase].Present);
  finally
    mDialog.Free;
    mRecorder.Free;
  end;
end;

procedure TAtlasVersionInfoDialogTests.BeginEditAndEnterApplies;
var
  mDialog: TAtlasVersionInfoDialog;
  mRecorder: TWriteRecorder;
begin
  mRecorder := TWriteRecorder.Create;
  mDialog := NewDialog(Sample(False), mRecorder);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.SelectCell(cRowBuild, cColumnRelease32);
    mDialog.BeginEdit;
    Assert.IsTrue(mDialog.Editor.Editing);
    Assert.AreEqual('5', mDialog.Editor.Box.Text, 'das Feld beginnt mit dem Wert der Zelle');
    mDialog.Editor.Box.Text := '7';
    mDialog.Editor.Commit;
    Assert.IsFalse(mDialog.Editor.Editing);
    Assert.AreEqual('7', mDialog.Table.CellText(cRowBuild, cColumnRelease32));
  finally
    mDialog.Free;
    mRecorder.Free;
  end;
end;

procedure TAtlasVersionInfoDialogTests.EscapeClosesTheEditWithoutWriting;
var
  mDialog: TAtlasVersionInfoDialog;
  mRecorder: TWriteRecorder;
begin
  mRecorder := TWriteRecorder.Create;
  mDialog := NewDialog(Sample(False), mRecorder);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.SelectCell(cRowBuild, cColumnRelease32);
    mDialog.BeginEdit;
    mDialog.Editor.Box.Text := '7';
    mDialog.Editor.Cancel;
    Assert.IsFalse(mDialog.Editor.Editing);
    Assert.AreEqual(0, Integer(Length(mRecorder.Writes)));
    Assert.AreEqual('5', mDialog.Table.CellText(cRowBuild, cColumnRelease32));
  finally
    mDialog.Free;
    mRecorder.Free;
  end;
end;

procedure TAtlasVersionInfoDialogTests.CellEditKeepsEnterAndEscapeFromTheDialog;
var
  mDialog: TAtlasVersionInfoDialog;
  mRecorder: TWriteRecorder;
begin
  mRecorder := TWriteRecorder.Create;
  mDialog := NewDialog(Sample(False), mRecorder);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    Assert.AreEqual(1, Integer(mDialog.Editor.Box.Perform(CM_WANTSPECIALKEY, VK_ESCAPE, 0)));
    Assert.AreEqual(1, Integer(mDialog.Editor.Box.Perform(CM_WANTSPECIALKEY, VK_RETURN, 0)));
  finally
    mDialog.Free;
    mRecorder.Free;
  end;
end;

procedure TAtlasVersionInfoDialogTests.ListStartsWithTheMajorVersion;
var
  mDialog: TAtlasVersionInfoDialog;
  mRecorder: TWriteRecorder;
begin
  // Über „Release“ stehen genau Haupt- und Nebenversion, keine leeren Zeilen (#3883).
  mRecorder := TWriteRecorder.Create;
  mDialog := NewDialog(Sample(False), mRecorder);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    Assert.AreEqual(Integer(Length(mDialog.Table.Rows)), Integer(mDialog.List.Items.Count));
    Assert.AreEqual(TAtlasVersionInfoStrings.RowLabel(cVerInfoMajor), mDialog.List.Items[0].Caption);
    Assert.AreEqual(TAtlasVersionInfoStrings.RowLabel(cVerInfoMinor), mDialog.List.Items[1].Caption);
    Assert.AreEqual(TAtlasVersionInfoStrings.RowLabel(cVerInfoRelease), mDialog.List.Items[2].Caption);
  finally
    mDialog.Free;
    mRecorder.Free;
  end;
end;

procedure TAtlasVersionInfoDialogTests.SelectCellRedrawsOnlyOldAndNewRow;
var
  mDialog: TAtlasVersionInfoDialog;
  mRecorder: TWriteRecorder;
begin
  mRecorder := TWriteRecorder.Create;
  mDialog := NewDialog(Sample(False), mRecorder);
  try
    mDialog.Show;
    // Ein neu gefülltes Item hätte die Markierung nicht mehr.
    mDialog.List.Items[0].Data := Pointer(1);
    mDialog.SelectCell(cRowBuild, cColumnBase);
    ValidateRect(mDialog.List.Handle, nil);
    mDialog.SelectCell(cRowBuild + 1, cColumnDebug32);
    AssertDirtyWithin(mDialog.List, RowsRect(mDialog.List, cRowBuild, cRowBuild + 1), 'Klick');
    Assert.IsTrue(mDialog.List.Items[0].Data = Pointer(1), 'nicht neu gefüllt');
    Assert.AreEqual(Integer(cRowBuild + 1), Integer(mDialog.List.Selected.Index));
  finally
    mDialog.Free;
    mRecorder.Free;
  end;
end;

procedure TAtlasVersionInfoDialogTests.HoverKeepsTheRowsAndRedrawsNoOtherRow;
var
  mDialog: TAtlasVersionInfoDialog;
  mRecorder: TWriteRecorder;
  mCell: TRect;
  mRow: Integer;
begin
  mRecorder := TWriteRecorder.Create;
  mDialog := NewDialog(Sample(False), mRecorder);
  try
    mDialog.Show;
    mDialog.List.Items[0].Data := Pointer(1);
    mDialog.SelectCell(cRowBuild, cColumnBase);
    for mRow := cRowBuild + 1 to cRowBuild + 2 do
    begin
      mCell := Default(TRect);
      ListView_GetSubItemRect(mDialog.List.Handle, mRow, cColumnDebug32 + 1, LVIR_BOUNDS, @mCell);
      ValidateRect(mDialog.List.Handle, nil);
      mDialog.List.Perform(WM_MOUSEMOVE, 0, MakeLParam(Word(mCell.CenterPoint.X), Word(mCell.CenterPoint.Y)));
      AssertDirtyWithin(mDialog.List, RowsRect(mDialog.List, mRow, mRow), 'Überfahren');
    end;
    Assert.IsTrue(mDialog.List.Items[0].Data = Pointer(1), 'nicht neu gefüllt');
    Assert.AreEqual(Integer(cRowBuild), Integer(mDialog.List.Selected.Index), 'Auswahl bleibt');

  finally
    mDialog.Free;
    mRecorder.Free;
  end;
end;


end.
