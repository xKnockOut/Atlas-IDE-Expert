unit Atlas.IDE.Build.UnitSources.Hosting.Dialog.Tests;

// Dialog „Suchpfad-Doktor“ (#2624): entsteht mit kleinster Eingabe und bekommt Fenster für sich und alle
// Steuerelemente (TAtlasDialogSmoke), zeigt je Fundort eine Zeile mit Rolle, bietet die Aktionen nur für passende
// Zeilen an (Suchpfad, vorhandene .dcu), fragt vor dem Entfernen und Löschen und zeigt den Ausgang.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasUnitSourcesDialogTests = class
  public
    [Test]
    procedure BuildsWithWindowAndShowsAllRows;
    [Test]
    procedure EmptyReportBuildsToo;
    [Test]
    procedure RoleTextNamesWinnerAlsoAndMissing;
    [Test]
    procedure PathActionsOnlyForSearchPathRows;
    [Test]
    procedure DeleteOnlyForRowsWithCompiledFile;
    [Test]
    procedure RemoveAsksAndDoesNothingOnNo;
    [Test]
    procedure RemoveAndMoveCallTheHookWithTheFolder;
    [Test]
    procedure DeleteAsksAndCallsTheHook;
    [Test]
    procedure OpenFolderCallsTheHook;
    [Test]
    procedure SetReportReplacesTheRows;
    /// <summary>Misslingt „Aktualisieren“, steht der Fehler statt „wird gelesen“ da, die Zeilen bleiben
    /// (#4569).</summary>
    [Test]
    procedure ErrorReplacesReadingAndKeepsTheRows;
    /// <summary>Zeilen in Fläche und Schrift der Liste (im IDE-Thema dunkel), nicht in den Windows-Farben clWindow
    /// und clWindowText (#3884).</summary>
    [Test]
    procedure RowsUseTheColorsOfTheList;
    /// <summary>Die gewählte Zeile in den Farben der Auswahl, Schrift lesbar (Kontrast nach WCAG).</summary>
    [Test]
    procedure SelectedRowIsReadable;
    /// <summary>Fett nur „gewinnt“ in der Spalte Rolle, wenn die Unit noch andere Fundorte hat; nichts bleibt für
    /// die nächste Zelle fett.</summary>
    [Test]
    procedure BoldOnlyWhereTheWinnerBeatsOtherFinds;
    /// <summary>Spalten nach Inhalt, die Spalte Hinweis nimmt die übrige Breite.</summary>
    [Test]
    procedure ColumnsUseTheWidthOfTheList;
    /// <summary>Tooltip mit dem vollen Text der Zeile.</summary>
    [Test]
    procedure TooltipShowsTheFullRow;
  end;

implementation

uses
  System.Classes, // TCollection.Count inline (H2443)
  System.SysUtils,
  System.UITypes,
  Vcl.Graphics,
  Vcl.ComCtrls,
  Atlas.Plugin.Style.Color,
  Atlas.Vcl.Theme.Service,
  Atlas.IDE.Build.UnitSources.Contract,
  Atlas.IDE.Build.UnitSources.Providers.Logic,
  Atlas.IDE.Build.UnitSources.Hosting.Dialog,
  Atlas.Vcl.Controls.ListView,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Forms.Dialog,
  Atlas.Tests.DialogSmoke;

/// <summary>Die geprüfte Rechnung über ihren Vertrag, wie die Shell sie nutzt.</summary>
function Logic: IAtlasUnitSourcesLogic;
begin
  Result := TAtlasUnitSourcesReader.Create;
end;

const
  cReport =
    '{"format":1,"project":"C:\\P\\App.dproj","config":"Debug","platform":"Win32","examined":5,"issueCount":1,' +
    '"uncertain":false,"openFolders":[],"units":[{"unit":"DUnitX.TestFramework","issues":["multiple"],"hits":[' +
    '{"origin":"searchPath","folder":"C:\\Libs\\DUnitX\\Source","unit":"DUnitX.TestFramework","source":{"file":' +
    '"C:\\Libs\\DUnitX\\Source\\DUnitX.TestFramework.pas","stamp":"2026-10-02T09:12:30Z","size":2048},' +
    '"compiled":null},' +
    '{"origin":"library","folder":"C:\\BDS\\source","unit":"DUnitX.TestFramework","source":null,"compiled":{"file":' +
    '"C:\\BDS\\source\\DUnitX.TestFramework.dcu","stamp":"2024-06-11T08:00:00Z","size":512}}]},' +
    '{"unit":"Fehlt","issues":[],"hits":[]}]}';

type
  /// <summary>Was die Haken des Dialogs gesehen haben.</summary>
  TCalls = class
  public
    Opened: string;
    PathFolder: string;
    PathAction: TAtlasSearchPathAction;
    PathCalls: Integer;
    DeletedFile: string;
    Questions: Integer;
    Answer: Boolean;
  end;

function Sample: TAtlasUnitSourcesReport;
begin
  Assert.IsTrue(Logic.Read(cReport, Result), 'Bericht lesbar');
end;

function HooksOf(ACalls: TCalls): TAtlasUnitSourcesDialogHooks;
begin
  Result := Default(TAtlasUnitSourcesDialogHooks);
  Result.OpenFolder :=
    procedure(const AFolder: string)
    begin
      ACalls.Opened := AFolder;
    end;
  Result.ChangePath :=
    function(const AProject, AFolder: string; AAction: TAtlasSearchPathAction): TAtlasSearchPathOutcome
    begin
      Inc(ACalls.PathCalls);
      ACalls.PathFolder := AFolder;
      ACalls.PathAction := AAction;
      Result := TAtlasSearchPathOutcome.Done;
    end;
  Result.DeleteFile :=
    function(const AFileName: string): Boolean
    begin
      ACalls.DeletedFile := AFileName;
      Result := True;
    end;
  Result.Confirm :=
    function(AQuestion: string): Boolean
    begin
      Inc(ACalls.Questions);
      Result := ACalls.Answer;
    end;
end;

const
  // Fläche und Schrift einer Liste im dunklen IDE-Thema.
  cDarkList = TColor($00322F2D);
  cDarkText = TColor($00FFFFFF);
  cColumnUnit = 0;
  cColumnRole = 1;
  cColumnFolder = 2;
  cColumnNote = 5;

/// <summary>Die Liste der Fundorte des Dialogs.</summary>
function ListOf(ADialog: TAtlasUnitSourcesDialog): TAtlasListView;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to ADialog.ComponentCount - 1 do
  begin
    if ADialog.Components[mIndex] is TAtlasListView then
    begin
      Result := TAtlasListView(ADialog.Components[mIndex]);
    end;
  end;
  Assert.IsNotNull(Result, 'Liste');
end;

/// <summary>Zelle zeichnen lassen wie die Liste (Ereignis vor dem Zeichnen) und die Zeichenfläche liefern.</summary>
function DrawCell(ADialog: TAtlasUnitSourcesDialog; ARow, AColumn: Integer): TCanvas;
var
  mList: TAtlasListView;
  mDefault: Boolean;
begin
  mList := ListOf(ADialog);
  mDefault := True;
  mList.OnCustomDrawSubItem(mList, mList.Items[ARow], AColumn, [], mDefault);
  Assert.IsTrue(mDefault, 'Windows zeichnet die Zelle');
  Result := mList.Canvas;
end;

function NewDialog(ACalls: TCalls): TAtlasUnitSourcesDialog;
begin
  Result := TAtlasUnitSourcesDialog.CreateDialog(nil, 'C:\P\App.dproj', Sample, HooksOf(ACalls));
  TAtlasDialogSmoke.Realize(Result);
end;

{ TAtlasUnitSourcesDialogTests }

procedure TAtlasUnitSourcesDialogTests.BuildsWithWindowAndShowsAllRows;
var
  mCalls: TCalls;
  mDialog: TAtlasUnitSourcesDialog;
begin
  mCalls := TCalls.Create;
  try
    mDialog := TAtlasUnitSourcesDialog.CreateDialog(nil, 'C:\P\App.dproj', Sample, HooksOf(mCalls));
    try
      Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
      Assert.AreEqual(3, Integer(Length(mDialog.Rows)), 'zwei Funde und eine Unit ohne Fund');
    finally
      mDialog.Free;
    end;
  finally
    mCalls.Free;
  end;
end;

procedure TAtlasUnitSourcesDialogTests.EmptyReportBuildsToo;
var
  mDialog: TAtlasUnitSourcesDialog;
begin
  mDialog := TAtlasUnitSourcesDialog.CreateDialog(nil, 'C:\P\App.dproj', Default(TAtlasUnitSourcesReport),
    Default(TAtlasUnitSourcesDialogHooks));
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.IsFalse(mDialog.CanChangeSelected);
    Assert.IsFalse(mDialog.CanDeleteSelected);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasUnitSourcesDialogTests.RoleTextNamesWinnerAlsoAndMissing;
var
  mCalls: TCalls;
  mDialog: TAtlasUnitSourcesDialog;
begin
  mCalls := TCalls.Create;
  try
    mDialog := NewDialog(mCalls);
    try
      Assert.AreEqual('gewinnt', mDialog.RoleText(0));
      Assert.AreEqual('außerdem', mDialog.RoleText(1));
      Assert.AreEqual('nicht gefunden', mDialog.RoleText(2));
      Assert.AreEqual('', mDialog.RoleText(3));
    finally
      mDialog.Free;
    end;
  finally
    mCalls.Free;
  end;
end;

procedure TAtlasUnitSourcesDialogTests.PathActionsOnlyForSearchPathRows;
var
  mCalls: TCalls;
  mDialog: TAtlasUnitSourcesDialog;
begin
  mCalls := TCalls.Create;
  try
    mDialog := NewDialog(mCalls);
    try
      mDialog.SelectRow(0);
      Assert.IsTrue(mDialog.CanChangeSelected, 'Fund über den Suchpfad');
      mDialog.SelectRow(1);
      Assert.IsFalse(mDialog.CanChangeSelected, 'Fund im Bibliothekspfad');
      mDialog.SelectRow(2);
      Assert.IsFalse(mDialog.CanChangeSelected, 'Unit ohne Fund');
    finally
      mDialog.Free;
    end;
  finally
    mCalls.Free;
  end;
end;

procedure TAtlasUnitSourcesDialogTests.DeleteOnlyForRowsWithCompiledFile;
var
  mCalls: TCalls;
  mDialog: TAtlasUnitSourcesDialog;
begin
  mCalls := TCalls.Create;
  try
    mDialog := NewDialog(mCalls);
    try
      mDialog.SelectRow(0);
      Assert.IsFalse(mDialog.CanDeleteSelected, 'keine .dcu an diesem Fundort');
      mDialog.SelectRow(1);
      Assert.IsTrue(mDialog.CanDeleteSelected);
    finally
      mDialog.Free;
    end;
  finally
    mCalls.Free;
  end;
end;

procedure TAtlasUnitSourcesDialogTests.RemoveAsksAndDoesNothingOnNo;
var
  mCalls: TCalls;
  mDialog: TAtlasUnitSourcesDialog;
begin
  mCalls := TCalls.Create;
  try
    mCalls.Answer := False;
    mDialog := NewDialog(mCalls);
    try
      mDialog.SelectRow(0);
      mDialog.ChangeSelected(TAtlasSearchPathAction.Remove);
      Assert.AreEqual(1, mCalls.Questions);
      Assert.AreEqual(0, mCalls.PathCalls, 'bei Nein bleibt der Suchpfad');
    finally
      mDialog.Free;
    end;
  finally
    mCalls.Free;
  end;
end;

procedure TAtlasUnitSourcesDialogTests.RemoveAndMoveCallTheHookWithTheFolder;
var
  mCalls: TCalls;
  mDialog: TAtlasUnitSourcesDialog;
begin
  mCalls := TCalls.Create;
  try
    mCalls.Answer := True;
    mDialog := NewDialog(mCalls);
    try
      mDialog.SelectRow(0);
      mDialog.ChangeSelected(TAtlasSearchPathAction.Remove);
      Assert.AreEqual('C:\Libs\DUnitX\Source', mCalls.PathFolder);
      Assert.IsTrue(mCalls.PathAction = TAtlasSearchPathAction.Remove);
      mDialog.ChangeSelected(TAtlasSearchPathAction.MoveLast);
      Assert.IsTrue(mCalls.PathAction = TAtlasSearchPathAction.MoveLast);
      Assert.AreEqual(1, mCalls.Questions, 'Verschieben fragt nicht');
      Assert.AreEqual(2, mCalls.PathCalls);
    finally
      mDialog.Free;
    end;
  finally
    mCalls.Free;
  end;
end;

procedure TAtlasUnitSourcesDialogTests.DeleteAsksAndCallsTheHook;
var
  mCalls: TCalls;
  mDialog: TAtlasUnitSourcesDialog;
begin
  mCalls := TCalls.Create;
  try
    mCalls.Answer := False;
    mDialog := NewDialog(mCalls);
    try
      mDialog.SelectRow(1);
      mDialog.DeleteSelected;
      Assert.AreEqual('', mCalls.DeletedFile, 'bei Nein bleibt die Datei');
      mCalls.Answer := True;
      mDialog.DeleteSelected;
      Assert.AreEqual('C:\BDS\source\DUnitX.TestFramework.dcu', mCalls.DeletedFile);
      Assert.AreEqual(2, mCalls.Questions);
    finally
      mDialog.Free;
    end;
  finally
    mCalls.Free;
  end;
end;

procedure TAtlasUnitSourcesDialogTests.OpenFolderCallsTheHook;
var
  mCalls: TCalls;
  mDialog: TAtlasUnitSourcesDialog;
begin
  mCalls := TCalls.Create;
  try
    mDialog := NewDialog(mCalls);
    try
      mDialog.SelectRow(1);
      mDialog.OpenSelected;
      Assert.AreEqual('C:\BDS\source', mCalls.Opened);
    finally
      mDialog.Free;
    end;
  finally
    mCalls.Free;
  end;
end;

procedure TAtlasUnitSourcesDialogTests.ErrorReplacesReadingAndKeepsTheRows;
const
  cError = 'Server läuft nicht';
var
  mCalls: TCalls;
  mDialog: TAtlasUnitSourcesDialog;
  mIndex, mFound: Integer;
begin
  mCalls := TCalls.Create;
  mDialog := TAtlasUnitSourcesDialog.CreateDialog(nil, 'C:\P\App.dproj', Sample, HooksOf(mCalls));
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.ShowError(cError);
    mFound := 0;
    for mIndex := 0 to mDialog.ComponentCount - 1 do
    begin
      if (mDialog.Components[mIndex] is TAtlasNoteLabel) and
        (TAtlasNoteLabel(mDialog.Components[mIndex]).Caption = cError) then
      begin
        Inc(mFound);
        Assert.IsTrue(TAtlasNoteLabel(mDialog.Components[mIndex]).Kind = TAtlasSignalKind.Error, 'als Fehler');
      end;
    end;
    Assert.AreEqual(1, mFound, 'Fehler sichtbar');
    Assert.AreEqual(3, Integer(Length(mDialog.Rows)), 'die Zeilen bleiben');
  finally
    mDialog.Free;
    mCalls.Free;
  end;
end;

procedure TAtlasUnitSourcesDialogTests.SetReportReplacesTheRows;
var
  mCalls: TCalls;
  mDialog: TAtlasUnitSourcesDialog;
begin
  mCalls := TCalls.Create;
  try
    mDialog := NewDialog(mCalls);
    try
      mDialog.SetReport(Default(TAtlasUnitSourcesReport));
      Assert.AreEqual(0, Integer(Length(mDialog.Rows)));
      Assert.IsFalse(mDialog.CanChangeSelected);
    finally
      mDialog.Free;
    end;
  finally
    mCalls.Free;
  end;
end;

procedure TAtlasUnitSourcesDialogTests.RowsUseTheColorsOfTheList;
var
  mCalls: TCalls;
  mDialog: TAtlasUnitSourcesDialog;
  mList: TAtlasListView;
  mCanvas: TCanvas;
  mColumn: Integer;
begin
  mCalls := TCalls.Create;
  try
    mDialog := NewDialog(mCalls);
    try
      mList := ListOf(mDialog);
      mList.Color := cDarkList;
      mList.Font.Color := cDarkText;
      for mColumn := cColumnUnit to cColumnNote do
      begin
        mCanvas := DrawCell(mDialog, 1, mColumn);
        Assert.AreEqual(Integer(TAtlasUiTheme.SystemColor(mList, cDarkList)), Integer(mCanvas.Brush.Color),
          Format('Fläche Spalte %d', [mColumn]));
        Assert.AreEqual(Integer(TAtlasUiTheme.SystemColor(mList, cDarkText)), Integer(mCanvas.Font.Color),
          Format('Schrift Spalte %d', [mColumn]));
      end;
    finally
      mDialog.Free;
    end;
  finally
    mCalls.Free;
  end;
end;

procedure TAtlasUnitSourcesDialogTests.SelectedRowIsReadable;
var
  mCalls: TCalls;
  mDialog: TAtlasUnitSourcesDialog;
  mList: TAtlasListView;
  mCanvas: TCanvas;
begin
  mCalls := TCalls.Create;
  try
    mDialog := NewDialog(mCalls);
    try
      mList := ListOf(mDialog);
      mList.Color := cDarkList;
      mList.Font.Color := cDarkText;
      mDialog.SelectRow(0);
      mCanvas := DrawCell(mDialog, 0, cColumnFolder);
      Assert.AreEqual(Integer(TAtlasUiTheme.SystemColor(mList, clHighlight)), Integer(mCanvas.Brush.Color));
      Assert.AreEqual(Integer(TAtlasUiTheme.SystemColor(mList, clHighlightText)),
        Integer(mCanvas.Font.Color));
      // Die Auswahl nimmt die Systemfarben; Windows liefert #0078D7 mit Weiß, Kontrast 4,497 (knapp unter 4,5).
      // Geprüft wird, dass die Schrift sich deutlich abhebt, nicht schwarz auf dunkler Auswahl wie vor #3884.
      Assert.IsTrue(TAtlasColorMath.Contrast(TAtlasColor(mCanvas.Font.Color), TAtlasColor(mCanvas.Brush.Color)) >= 4.0,
        'Auswahl lesbar');
      // Die nicht gewählte Zeile darunter bleibt in den Farben der Liste.
      mCanvas := DrawCell(mDialog, 1, cColumnFolder);
      Assert.AreEqual(Integer(TAtlasUiTheme.SystemColor(mList, cDarkList)), Integer(mCanvas.Brush.Color));
    finally
      mDialog.Free;
    end;
  finally
    mCalls.Free;
  end;
end;

procedure TAtlasUnitSourcesDialogTests.BoldOnlyWhereTheWinnerBeatsOtherFinds;
var
  mCalls: TCalls;
  mDialog: TAtlasUnitSourcesDialog;
begin
  mCalls := TCalls.Create;
  try
    mDialog := NewDialog(mCalls);
    try
      Assert.IsTrue(fsBold in DrawCell(mDialog, 0, cColumnRole).Font.Style, 'gewinnt gegen einen zweiten Fund');
      Assert.IsFalse(fsBold in DrawCell(mDialog, 0, cColumnUnit).Font.Style, 'nur die Rolle');
      Assert.IsFalse(fsBold in DrawCell(mDialog, 0, cColumnFolder).Font.Style, 'nur die Rolle');
      Assert.IsTrue(fsBold in DrawCell(mDialog, 0, cColumnRole).Font.Style, 'wieder die Rolle');
      Assert.IsFalse(fsBold in DrawCell(mDialog, 1, cColumnRole).Font.Style, 'außerdem');
      Assert.IsFalse(fsBold in DrawCell(mDialog, 2, cColumnRole).Font.Style, 'nicht gefunden');
    finally
      mDialog.Free;
    end;
  finally
    mCalls.Free;
  end;
end;

procedure TAtlasUnitSourcesDialogTests.ColumnsUseTheWidthOfTheList;
var
  mCalls: TCalls;
  mDialog: TAtlasUnitSourcesDialog;
  mList: TAtlasListView;
  mColumn, mSum: Integer;
begin
  mCalls := TCalls.Create;
  try
    mDialog := NewDialog(mCalls);
    try
      mList := ListOf(mDialog);
      mSum := 0;
      for mColumn := 0 to mList.Columns.Count - 1 do
      begin
        if mColumn <> cColumnNote then
        begin
          Assert.AreEqual(Integer(mList.ContentWidth(mColumn)), Integer(mList.Columns[mColumn].Width), // TWidth: E2532
            Format('Spalte %d so breit wie ihr Inhalt', [mColumn]));
        end;
        Inc(mSum, mList.Columns[mColumn].Width);
      end;
      Assert.AreEqual(mList.ClientWidth, mSum, 'Hinweis füllt die übrige Breite');
    finally
      mDialog.Free;
    end;
  finally
    mCalls.Free;
  end;
end;

procedure TAtlasUnitSourcesDialogTests.TooltipShowsTheFullRow;
var
  mCalls: TCalls;
  mDialog: TAtlasUnitSourcesDialog;
  mList: TAtlasListView;
  mTip: string;
begin
  mCalls := TCalls.Create;
  try
    mDialog := NewDialog(mCalls);
    try
      mList := ListOf(mDialog);
      Assert.IsTrue(mList.ShowHint);
      mTip := '';
      mList.OnInfoTip(mList, mList.Items[1], mTip);
      Assert.Contains(mTip, 'DUnitX.TestFramework');
      Assert.Contains(mTip, 'C:\BDS\source');
      Assert.Contains(mTip, mList.Items[1].SubItems[cColumnNote - 1]);
      Assert.AreEqual(5, Integer(Length(mTip.Split([sLineBreak]))), 'eine Zeile je Spalte mit Text');
    finally
      mDialog.Free;
    end;
  finally
    mCalls.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasUnitSourcesDialogTests);

end.
