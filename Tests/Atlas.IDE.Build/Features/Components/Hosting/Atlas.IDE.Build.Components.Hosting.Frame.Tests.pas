unit Atlas.IDE.Build.Components.Hosting.Frame.Tests;

// Inhalt des Fensters „Atlas Components“ (#3618): Liste mit Gruppen, Filter, Detailbereich, Statuszeile, Befehle und
// die Zustände leer, lädt und Fehler; CSV-Export (#3886) mit Knopf, Kontextmenü, Strg+E, gezeigten Zeilen und Hinweis
// in der Statuszeile; Strg+S in der Liste vor dem gleichen Kürzel des Fensters (in der IDE: Datei speichern).

interface

uses
  Vcl.Forms,
  DUnitX.TestFramework,
  Atlas.IDE.Build.Components.Hosting.Frame;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasComponentsFrameTests = class
  private
    FForm: TForm;
    FFrame: TAtlasComponentsFrame;
    FRefreshed: Integer;
    FCompleted: Integer;
    FExported: Integer;
    FSaved: Integer;
    FWindowSaved: Integer;
    procedure AddWindowSave;
    procedure DoComplete(ASender: TObject);
    procedure DoExport(ASender: TObject);
    procedure DoRefresh(ASender: TObject);
    procedure DoSave(ASender: TObject);
    procedure DoWindowSave(ASender: TObject);
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ListsRowsInGroups;
    [Test]
    procedure OnlyMissingNarrowsTheList;
    [Test]
    procedure SearchNarrowsTheList;
    [Test]
    procedure SelectionShowsDetailsAndEnablesComplete;
    [Test]
    procedure InstallationRowsCannotBeCompleted;
    [Test]
    procedure StatusLineCountsComponents;
    [Test]
    procedure EmptyAndFailedStatesShowTheirMessage;
    [Test]
    procedure RefreshButtonFiresEventAndWaitsWhileLoading;
    [Test]
    procedure RefreshKeepsTheSelection;
    [Test]
    procedure CompleteButtonFiresEventForTheSelectedRow;
    [Test]
    procedure ExportButtonMenuAndKeyFireEvent;
    [Test]
    procedure ExportNeedsShownRows;
    [Test]
    procedure SaveButtonAndMenuFireEvent;
    [Test]
    procedure CtrlSInTheListComesBeforeTheWindow;
    [Test]
    procedure CtrlSOutsideTheListBelongsToTheWindow;
    [Test]
    procedure SaveWaitsWhileLoading;
    [Test]
    procedure ShownRowsFollowFilterAndOrder;
    [Test]
    procedure ShownRowsFollowSortedList;
    [Test]
    procedure NoticeStaysInStatusUntilNewData;
    /// <summary>#4600: Auch über den Zustand „wird geladen“ hinweg bleibt die Auswahl.</summary>
    [Test]
    procedure ReloadKeepsTheSelection;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.Actions,
  Vcl.ActnList,
  Vcl.Controls,
  Vcl.Menus,
  Atlas.IDE.Build.Components.Contract,
  Atlas.IDE.Build.Components.Providers.View,
  Atlas.Tests.ComponentsAnswer;

const
  cAnswer =
    '{"project":"C:\\P\\Kasse.dproj","config":"Release","platform":"Win64","root":"Kasse","mapState":"reconciled",' +
    '"mapFile":"C:\\P\\Kasse.map","components":[' +
    '{"name":"Spring4D","version":"2.0","license":"Apache-2.0","folder":"C:\\Lib\\Spring4D","origin":"library",' +
    '"usedBy":["Kasse.Main"],"missing":[]},' +
    '{"name":"Zeos","version":"","license":"","folder":"C:\\Lib\\Zeos","origin":"library","usedBy":[],' +
    '"missing":["version","license"]},' +
    '{"name":"Vcl","version":"13.0","license":"Embarcadero","origin":"installation","usedBy":[],"missing":[]}]}';

/// <summary>Strg+AKey auf dem echten Weg an AControl: Die VCL prüft mit CN_KEYDOWN zuerst die Kontextmenüs des
/// Steuerelements und seiner Eltern, dann die Kürzel des Fensters; OnKeyDown käme erst danach.</summary>
procedure SendCtrl(AControl: TWinControl; AKey: Char);
const
  cPressed = $80;
  cTries = 5;
var
  mBefore, mState: TKeyboardState;
  mTry: Integer;
begin
  Assert.IsTrue(GetKeyboardState(mBefore), 'Tastaturzustand lesbar');
  mState := mBefore;
  mState[VK_SHIFT] := 0;
  mState[VK_MENU] := 0;
  mState[VK_CONTROL] := cPressed;
  try
    // Windows gleicht den Zustand des Threads mit der echten Tastatur ab; tippt jemand währenddessen, ist Strg wieder
    // los. Nur dann noch einmal: Eine angenommene Taste (Ergebnis nicht 0) geht nie zweimal hinaus.
    for mTry := 1 to cTries do
    begin
      Assert.IsTrue(SetKeyboardState(mState), 'Tastaturzustand gesetzt');
      if (AControl.Perform(CN_KEYDOWN, Ord(AKey), 0) <> 0) or (GetKeyState(VK_CONTROL) < 0) then
      begin
        Break;
      end;
    end;
  finally
    SetKeyboardState(mBefore);
  end;
end;

{ TAtlasComponentsFrameTests }

procedure TAtlasComponentsFrameTests.DoComplete(ASender: TObject);
begin
  Inc(FCompleted);
end;

procedure TAtlasComponentsFrameTests.DoExport(ASender: TObject);
begin
  Inc(FExported);
end;

procedure TAtlasComponentsFrameTests.DoRefresh(ASender: TObject);
begin
  Inc(FRefreshed);
end;

procedure TAtlasComponentsFrameTests.DoSave(ASender: TObject);
begin
  Inc(FSaved);
end;

procedure TAtlasComponentsFrameTests.DoWindowSave(ASender: TObject);
begin
  Inc(FWindowSaved);
end;

/// <summary>Strg+S als Kürzel des Fensters, wie „Datei speichern“ der IDE.</summary>
procedure TAtlasComponentsFrameTests.AddWindowSave;
var
  mAction: TAction;
begin
  mAction := TAction.Create(FForm);
  mAction.ActionList := TActionList.Create(FForm);
  mAction.ShortCut := ShortCut(Ord('S'), [ssCtrl]);
  mAction.OnExecute := DoWindowSave;
end;

procedure TAtlasComponentsFrameTests.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FForm.Width := 600;
  FForm.Height := 500;
  FFrame := TAtlasComponentsFrame.Create(FForm);
  FFrame.Parent := FForm;
  FFrame.Align := alClient;
  FForm.Show;
  FFrame.HandleNeeded;
  FRefreshed := 0;
  FCompleted := 0;
  FExported := 0;
  FSaved := 0;
  FWindowSaved := 0;
  FFrame.Logic := TAtlasComponentsReader.Create;
  FFrame.OnComplete := DoComplete;
  FFrame.OnExportCsv := DoExport;
  FFrame.OnRefresh := DoRefresh;
  FFrame.OnSave := DoSave;
  FFrame.SetData(TTestComponentsAnswer.Parse(cAnswer));
  // Ohne Application.Handle (Konsolenprogramm) prüft die VCL die Tasten des Menüs nur mit einem Fenster.
  FFrame.List.PopupMenu.WindowHandle := FForm.Handle;
end;

procedure TAtlasComponentsFrameTests.TearDown;
begin
  FForm.Free;
  FForm := nil;
  FFrame := nil;
end;

procedure TAtlasComponentsFrameTests.ListsRowsInGroups;
begin
  Assert.AreEqual(3, Integer(FFrame.List.Items.Count));
  Assert.AreEqual(2, Integer(FFrame.List.Groups.Count));
  // Installation vor den Bibliotheken.
  Assert.AreEqual('Vcl', FFrame.List.Items[0].Caption);
  Assert.AreEqual('Spring4D', FFrame.List.Items[1].Caption);
  Assert.AreEqual('Zeos', FFrame.List.Items[2].Caption);
end;

procedure TAtlasComponentsFrameTests.OnlyMissingNarrowsTheList;
begin
  FFrame.MissingBox.Checked := True;
  Assert.AreEqual(1, Integer(FFrame.List.Items.Count));
  Assert.AreEqual('Zeos', FFrame.List.Items[0].Caption);
  FFrame.MissingBox.Checked := False;
  Assert.AreEqual(3, Integer(FFrame.List.Items.Count));
end;

procedure TAtlasComponentsFrameTests.SearchNarrowsTheList;
begin
  // Die Leiste filtert verzögert; FilterNow wartet nicht auf den Zeitgeber.
  FFrame.Search.Edit.Text := 'apache';
  FFrame.Search.FilterNow;
  Assert.AreEqual(1, Integer(FFrame.List.Items.Count));
  Assert.AreEqual('Spring4D', FFrame.List.Items[0].Caption);
  FFrame.Search.Edit.Text := 'nichts davon';
  FFrame.Search.FilterNow;
  Assert.AreEqual(0, Integer(FFrame.List.Items.Count));
end;

procedure TAtlasComponentsFrameTests.SelectionShowsDetailsAndEnablesComplete;
var
  mRow: TAtlasComponentRow;
begin
  Assert.IsFalse(FFrame.CompleteButton.Enabled, 'ohne Auswahl nichts zu ergänzen');
  FFrame.List.Selected := FFrame.List.Items[2];
  Assert.IsTrue(FFrame.SelectedRow(mRow));
  Assert.AreEqual('Zeos', mRow.Name);
  Assert.IsTrue(Pos('Zeos', FFrame.DetailsText.Caption) > 0, FFrame.DetailsText.Caption);
  Assert.IsTrue(FFrame.CompleteButton.Enabled);
end;

procedure TAtlasComponentsFrameTests.InstallationRowsCannotBeCompleted;
begin
  FFrame.List.Selected := FFrame.List.Items[0];
  Assert.IsFalse(FFrame.CompleteButton.Enabled);
end;

procedure TAtlasComponentsFrameTests.StatusLineCountsComponents;
begin
  Assert.IsTrue(string(FFrame.Status.Caption).Contains('3'), FFrame.Status.Caption);
  Assert.IsTrue(string(FFrame.Status.Caption).Contains('Kasse'), FFrame.Status.Caption);
end;

procedure TAtlasComponentsFrameTests.EmptyAndFailedStatesShowTheirMessage;
begin
  FFrame.ShowState(TAtlasComponentsState.Empty, 'Kein Projekt geöffnet.');
  Assert.AreEqual(0, Integer(FFrame.List.Items.Count));
  Assert.AreEqual(Ord(TAtlasComponentsState.Empty), Ord(FFrame.State));
  Assert.IsFalse(FFrame.SaveButton.Enabled);
  FFrame.ShowState(TAtlasComponentsState.Failed, 'Keine Antwort.');
  Assert.AreEqual(Ord(TAtlasComponentsState.Failed), Ord(FFrame.State));
  Assert.IsFalse(FFrame.CompleteButton.Enabled);
end;

procedure TAtlasComponentsFrameTests.RefreshButtonFiresEventAndWaitsWhileLoading;
begin
  FFrame.RefreshButton.Click;
  Assert.AreEqual(1, FRefreshed);
  FFrame.ShowState(TAtlasComponentsState.Loading, 'Stückliste wird gelesen …');
  Assert.IsFalse(FFrame.RefreshButton.Enabled, 'während des Lesens nicht noch einmal');
end;

procedure TAtlasComponentsFrameTests.RefreshKeepsTheSelection;
var
  mRow: TAtlasComponentRow;
begin
  FFrame.List.Selected := FFrame.List.Items[2];
  FFrame.SetData(TTestComponentsAnswer.Parse(cAnswer));
  Assert.IsTrue(FFrame.SelectedRow(mRow));
  Assert.AreEqual('Zeos', mRow.Name);
end;

procedure TAtlasComponentsFrameTests.CompleteButtonFiresEventForTheSelectedRow;
begin
  FFrame.List.Selected := FFrame.List.Items[2];
  FFrame.CompleteButton.Click;
  Assert.AreEqual(1, FCompleted);
end;

procedure TAtlasComponentsFrameTests.ExportButtonMenuAndKeyFireEvent;
begin
  Assert.IsTrue(FFrame.ExportButton.Enabled);
  FFrame.ExportButton.Click;
  Assert.AreEqual(1, FExported);
  Assert.IsNotNull(FFrame.List.PopupMenu, 'Kontextmenü der Liste');
  Assert.AreEqual(2, Integer(FFrame.List.PopupMenu.Items.Count));
  FFrame.List.PopupMenu.Items[1].Click;
  Assert.AreEqual(2, FExported);
  SendCtrl(FFrame.List, 'E');
  Assert.AreEqual(3, FExported, 'Strg+E');
end;

procedure TAtlasComponentsFrameTests.ExportNeedsShownRows;
begin
  FFrame.Search.Edit.Text := 'nichts davon';
  FFrame.Search.FilterNow;
  Assert.IsFalse(FFrame.ExportButton.Enabled, 'nichts gezeigt, nichts zu exportieren');
  Assert.IsFalse(FFrame.List.PopupMenu.Items[1].Enabled);
  FFrame.ShowState(TAtlasComponentsState.Loading, 'Stückliste wird gelesen …');
  Assert.IsFalse(FFrame.ExportButton.Enabled);
end;

procedure TAtlasComponentsFrameTests.SaveButtonAndMenuFireEvent;
begin
  FFrame.SaveButton.Click;
  Assert.AreEqual(1, FSaved);
  FFrame.List.PopupMenu.Items[0].Click;
  Assert.AreEqual(2, FSaved);
end;

procedure TAtlasComponentsFrameTests.CtrlSInTheListComesBeforeTheWindow;
begin
  AddWindowSave;
  SendCtrl(FFrame.List, 'S');
  Assert.AreEqual(1, FSaved, 'Stückliste gespeichert');
  Assert.AreEqual(0, FWindowSaved, 'Datei nicht gespeichert');
end;

procedure TAtlasComponentsFrameTests.CtrlSOutsideTheListBelongsToTheWindow;
begin
  AddWindowSave;
  SendCtrl(FFrame.Search.Edit, 'S');
  Assert.AreEqual(0, FSaved, 'Stückliste nicht gespeichert');
  Assert.AreEqual(1, FWindowSaved, 'Datei gespeichert');
end;

procedure TAtlasComponentsFrameTests.SaveWaitsWhileLoading;
begin
  FFrame.ShowState(TAtlasComponentsState.Loading, 'Stückliste wird gelesen …');
  Assert.IsFalse(FFrame.List.PopupMenu.Items[0].Enabled);
  SendCtrl(FFrame.List, 'S');
  Assert.AreEqual(0, FSaved);
end;

procedure TAtlasComponentsFrameTests.ShownRowsFollowFilterAndOrder;
var
  mRows: TAtlasComponentRows;
begin
  mRows := FFrame.ShownRows;
  Assert.AreEqual(3, Integer(Length(mRows)));
  Assert.AreEqual('Vcl', mRows[0].Name, 'Reihenfolge der Liste');
  Assert.AreEqual('Spring4D', mRows[1].Name);
  Assert.AreEqual('Zeos', mRows[2].Name);
  FFrame.MissingBox.Checked := True;
  mRows := FFrame.ShownRows;
  Assert.AreEqual(1, Integer(Length(mRows)));
  Assert.AreEqual('Zeos', mRows[0].Name);
end;

procedure TAtlasComponentsFrameTests.ShownRowsFollowSortedList;
var
  mRows: TAtlasComponentRows;
begin
  // Der CSV-Export folgt der angezeigten Sortierung (#3886).
  FFrame.List.SortBy(0, True);
  mRows := FFrame.ShownRows;
  Assert.AreEqual(3, Integer(Length(mRows)));
  Assert.AreEqual('Zeos', mRows[0].Name, 'absteigend nach Name');
  Assert.AreEqual('Vcl', mRows[1].Name);
  Assert.AreEqual('Spring4D', mRows[2].Name);
  FFrame.List.SortBy(0, False);
  mRows := FFrame.ShownRows;
  Assert.AreEqual('Spring4D', mRows[0].Name, 'aufsteigend nach Name');
  Assert.AreEqual('Zeos', mRows[2].Name);
end;

procedure TAtlasComponentsFrameTests.NoticeStaysInStatusUntilNewData;
begin
  FFrame.ShowNotice('CSV gespeichert: C:\P\Kasse-komponenten.csv (3 Zeilen).');
  Assert.IsTrue(string(FFrame.Status.Caption).Contains('Kasse-komponenten.csv'), FFrame.Status.Caption);
  FFrame.List.Selected := FFrame.List.Items[1];
  Assert.IsTrue(string(FFrame.Status.Caption).Contains('Kasse-komponenten.csv'), 'bleibt bei neuer Auswahl');
  FFrame.SetData(TTestComponentsAnswer.Parse(cAnswer));
  Assert.IsFalse(string(FFrame.Status.Caption).Contains('Kasse-komponenten.csv'), 'neue Daten, neuer Stand');
end;

procedure TAtlasComponentsFrameTests.ReloadKeepsTheSelection;
var
  mRow: TAtlasComponentRow;
begin
  FFrame.List.Selected := FFrame.List.Items[2];
  FFrame.ShowState(TAtlasComponentsState.Loading, 'lädt');
  FFrame.ShowState(TAtlasComponentsState.Loading, 'lädt');
  FFrame.SetData(TTestComponentsAnswer.Parse(cAnswer));
  Assert.IsTrue(FFrame.SelectedRow(mRow));
  Assert.AreEqual('Zeos', mRow.Name);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasComponentsFrameTests);

end.
