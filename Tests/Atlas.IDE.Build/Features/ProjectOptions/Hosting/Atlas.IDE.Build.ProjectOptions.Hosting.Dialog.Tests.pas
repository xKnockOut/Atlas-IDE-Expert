unit Atlas.IDE.Build.ProjectOptions.Hosting.Dialog.Tests;

// Dialog „Projektoptionen“ (#525): entsteht mit kleinster Eingabe und bekommt Fenster für sich und alle
// Steuerelemente (TAtlasDialogSmoke), zeigt je Option eine Zeile, filtert nach Abweichungen und Suchtext, nennt Wert
// und Herkunft einer Zelle und zeigt eine neue Antwort des Servers. Bearbeiten (#3875) mit dem Wörterbuch-Double als
// Schreibvertrag: Markierung ungespeicherter Zellen, Kontextmenü, Speichern und Verwerfen, nur lesend ohne Vertrag.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasProjectOptionsDialogTests = class
  public
    [Test]
    procedure BuildsWithWindowAndShowsAllRows;
    [Test]
    procedure FilterKeepsOnlyDeviations;
    [Test]
    procedure SearchFiltersByName;
    [Test]
    procedure CellHintNamesValueAndOrigin;
    [Test]
    procedure CellHintOfMissingValueSaysNotSet;
    [Test]
    procedure CellHintOutsideTableIsEmpty;
    [Test]
    procedure ShowViewReplacesTable;
    [Test]
    procedure CompareSelectionAddsSecondProject;
    [Test]
    procedure SingleProjectHasNoChoice;
    [Test]
    procedure RunEditMarksCellPending;
    [Test]
    procedure ContextMenuOffersFourActionsWithTwoProjects;
    [Test]
    procedure ContextMenuWithoutOwnValueHidesReset;
    [Test]
    procedure CellHintSaysChangedNotSaved;
    [Test]
    procedure ResetWithoutInheritedValueStaysMarked;
    [Test]
    procedure DiscardButtonRestoresAndClearsMarks;
    [Test]
    procedure SaveButtonEnabledOnlyWithPending;
    [Test]
    procedure ShowViewKeepsPendingOverlay;
    [Test]
    procedure EditingDisabledWithoutStore;
    [Test]
    procedure RunEditOfSearchPathNormalizesAsList;
    [Test]
    procedure CloseLeavesOpenDialogReadOnly;
    /// <summary>Unter der letzten Zeile gibt es kein Menü, auch nicht zur zuvor angeklickten Zelle; über die Tastatur
    /// gilt danach wieder die markierte Zeile (#4586).</summary>
    [Test]
    procedure EmptyAreaHasNoContextMenu;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  System.UITypes,
  Vcl.Controls,
  Vcl.ComCtrls,
  Atlas.Plugin.Dialogs.Contract,
  Atlas.Vcl.Controls.ListView,
  Atlas.IDE.Build.ProjectOptions.Contract,
  Atlas.IDE.Build.ProjectOptions.Providers.View,
  Atlas.IDE.Build.ProjectOptions.Providers.Editing,
  Atlas.IDE.Build.ProjectOptions.Hosting.Dialog,
  Atlas.IDE.Build.ProjectOptions.Hosting.Service,
  Atlas.IDE.Build.ProjectOptions.Hosting.Texts,
  Atlas.Tests.ProjectOptionsStoreDouble,
  Atlas.Tests.DialogSmoke;

/// <summary>Die geprüfte Rechnung über ihren Vertrag, wie die Shell sie nutzt.</summary>
function Logic: IAtlasProjectOptionsLogic;
begin
  Result := TAtlasProjectOptionsReader.Create;
end;

/// <summary>Bearbeiten der Zellen über seinen Vertrag, wie die Shell es hereinreicht.</summary>
function Editing: IAtlasProjectOptionsEditing;
begin
  Result := TAtlasProjectOptionsEditing.Create;
end;

const
  cAnswer =
    '{"columns":[' +
    '{"project":"C:\\P\\App.dproj","config":"Debug","platform":"Win32","caption":"Debug · Win32","base":false},' +
    '{"project":"C:\\P\\App.dproj","config":"Release","platform":"Win32","caption":"Release · Win32","base":false}],' +
    '"rows":[' +
    '{"name":"DCC_Define","group":"defines","list":true,"differs":true,"cells":[' +
    '{"present":true,"value":"DEBUG;TRACE","origin":"Konfiguration Debug","differs":true,"onlyHere":["DEBUG"]},' +
    '{"present":true,"value":"RELEASE;TRACE","origin":"Konfiguration Release","differs":true,' +
    '"onlyHere":["RELEASE"]}]},' +
    '{"name":"DCC_Optimize","group":"compiler","list":false,"differs":false,"cells":[' +
    '{"present":true,"value":"false","origin":"Projekt","differs":false,"onlyHere":[]},' +
    '{"present":true,"value":"false","origin":"Projekt","differs":false,"onlyHere":[]}]},' +
    '{"name":"Debugger_Launcher","group":"linker","list":false,"differs":true,"cells":[' +
    '{"present":false,"value":"","origin":"","differs":true,"onlyHere":[]},' +
    '{"present":true,"value":"x.exe","origin":"Projekt","differs":true,"onlyHere":[]}]}]}';

  cApp = 'C:\P\App.dproj';
  cTool = 'C:\Q\Tool.dproj';
  /// <summary>Zwei Projekte, je Spalte Debug · Win32.</summary>
  cTwoProjects =
    '{"columns":[' +
    '{"project":"C:\\P\\App.dproj","config":"Debug","platform":"Win32","caption":"Debug · Win32","base":false},' +
    '{"project":"C:\\Q\\Tool.dproj","config":"Debug","platform":"Win32","caption":"Debug · Win32","base":false}],' +
    '"rows":[' +
    '{"name":"DCC_Optimize","group":"compiler","list":false,"differs":true,"cells":[' +
    '{"present":true,"value":"false","origin":"Projekt","differs":true,"onlyHere":[]},' +
    '{"present":true,"value":"true","origin":"Projekt","differs":true,"onlyHere":[]}]}]}';
  /// <summary>Ein Projekt, eine Spalte, nur der Suchpfad als Liste.</summary>
  cSearchPath =
    '{"columns":[' +
    '{"project":"C:\\P\\App.dproj","config":"Debug","platform":"Win32","caption":"Debug · Win32","base":false}],' +
    '"rows":[' +
    '{"name":"DCC_UnitSearchPath","group":"paths","list":true,"differs":false,"cells":[' +
    '{"present":true,"value":"src","origin":"Projekt","differs":false,"onlyHere":[]}]}]}';
  /// <summary>Zeile von DCC_Optimize in der Anzeige von SampleView; Spalte 2 ist Debug · Win32.</summary>
  cOptimizeRow = 1;
  cDebugColumn = 2;

function SampleView: TAtlasProjectOptionsView;
begin
  Assert.IsTrue(Logic.Read(cAnswer, Result), 'Antwort lesbar');
end;

function TwoProjectView: TAtlasProjectOptionsView;
begin
  Assert.IsTrue(Logic.Read(cTwoProjects, Result), 'Antwort lesbar');
end;

/// <summary>Double mit den Ebenen von SampleView; DCC_Optimize auf der Basis false.</summary>
function NewStore: TAtlasProjectOptionsStoreDouble;
begin
  Result := TAtlasProjectOptionsStoreDouble.Create;
  Result.AddSite(TAtlasProjectOptionsStoreDouble.BaseSite(cApp));
  Result.AddSite(TAtlasProjectOptionsStoreDouble.Site(cApp, 'Debug', 'Win32'));
  Result.AddSite(TAtlasProjectOptionsStoreDouble.Site(cApp, 'Release', 'Win32'));
  Result.Put(TAtlasProjectOptionsStoreDouble.BaseSite(cApp), 'DCC_Optimize', 'false');
end;

function Has(const AActions: TArray<TAtlasProjectOptionAction>; AAction: TAtlasProjectOptionAction): Boolean;
begin
  Result := Editing.Offers(AActions, AAction);
end;

function Projects(const AFiles: array of string): TArray<string>;
var
  mFile: string;
begin
  Result := nil;
  for mFile in AFiles do
  begin
    Result := Result + [mFile];
  end;
end;

{ TAtlasProjectOptionsDialogTests }

procedure TAtlasProjectOptionsDialogTests.BuildsWithWindowAndShowsAllRows;
var
  mDialog: TAtlasProjectOptionsDialog;
begin
  mDialog := TAtlasProjectOptionsDialog.CreateDialog(nil, Projects(['C:\P\App.dproj']), SampleView);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.AreEqual(3, Integer(Length(mDialog.Grid.Shown)));
    Assert.AreEqual(1, Integer(Length(mDialog.SelectedProjects)));
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasProjectOptionsDialogTests.FilterKeepsOnlyDeviations;
var
  mDialog: TAtlasProjectOptionsDialog;
begin
  mDialog := TAtlasProjectOptionsDialog.CreateDialog(nil, Projects(['C:\P\App.dproj']), SampleView);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.SetFilter(True, '');
    Assert.AreEqual(2, Integer(Length(mDialog.Grid.Shown)));
    Assert.AreEqual('DCC_Define', mDialog.Grid.Shown[0].Name);
    mDialog.SetFilter(False, '');
    Assert.AreEqual(3, Integer(Length(mDialog.Grid.Shown)));
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasProjectOptionsDialogTests.SearchFiltersByName;
var
  mDialog: TAtlasProjectOptionsDialog;
begin
  mDialog := TAtlasProjectOptionsDialog.CreateDialog(nil, Projects(['C:\P\App.dproj']), SampleView);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.SetFilter(False, 'optimize');
    Assert.AreEqual(1, Integer(Length(mDialog.Grid.Shown)));
    Assert.AreEqual('DCC_Optimize', mDialog.Grid.Shown[0].Name);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasProjectOptionsDialogTests.CellHintNamesValueAndOrigin;
var
  mDialog: TAtlasProjectOptionsDialog;
  mHint: string;
begin
  mDialog := TAtlasProjectOptionsDialog.CreateDialog(nil, Projects(['C:\P\App.dproj']), SampleView);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    // Spalte 0 und 1 sind Gruppe und Option, die Werte beginnen bei Spalte 2.
    mHint := mDialog.Grid.CellHint(0, 3);
    Assert.Contains(mHint, 'DCC_Define');
    Assert.Contains(mHint, 'Release');
    Assert.Contains(mHint, 'RELEASE; TRACE');
    Assert.Contains(mHint, 'Konfiguration Release');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasProjectOptionsDialogTests.CellHintOfMissingValueSaysNotSet;
var
  mDialog: TAtlasProjectOptionsDialog;
begin
  mDialog := TAtlasProjectOptionsDialog.CreateDialog(nil, Projects(['C:\P\App.dproj']), SampleView);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    Assert.AreNotEqual('', mDialog.Grid.CellHint(2, 2));
    Assert.DoesNotContain(mDialog.Grid.CellHint(2, 2), 'x.exe');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasProjectOptionsDialogTests.CellHintOutsideTableIsEmpty;
var
  mDialog: TAtlasProjectOptionsDialog;
begin
  mDialog := TAtlasProjectOptionsDialog.CreateDialog(nil, Projects(['C:\P\App.dproj']), SampleView);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    Assert.AreEqual('', mDialog.Grid.CellHint(-1, 2), 'keine Zeile');
    Assert.AreEqual('', mDialog.Grid.CellHint(0, 0), 'Gruppenspalte');
    Assert.AreEqual('', mDialog.Grid.CellHint(0, 1), 'Optionsspalte');
    Assert.AreEqual('', mDialog.Grid.CellHint(9, 2), 'Zeile hinter dem Ende');
    Assert.AreEqual('', mDialog.Grid.CellHint(0, 9), 'Spalte hinter dem Ende');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasProjectOptionsDialogTests.ShowViewReplacesTable;
var
  mDialog: TAtlasProjectOptionsDialog;
  mView: TAtlasProjectOptionsView;
begin
  mDialog := TAtlasProjectOptionsDialog.CreateDialog(nil, Projects(['C:\P\App.dproj']), SampleView);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mView := SampleView;
    SetLength(mView.Rows, 1);
    mDialog.ShowView(mView);
    Assert.AreEqual(1, Integer(Length(mDialog.Grid.Shown)));
    mDialog.ShowError('Fehler');
    Assert.AreEqual(1, Integer(Length(mDialog.Grid.Shown)), 'ein Fehler lässt die Tabelle stehen');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasProjectOptionsDialogTests.CompareSelectionAddsSecondProject;
var
  mDialog: TAtlasProjectOptionsDialog;
  mAsked: TArray<string>;
begin
  mDialog := TAtlasProjectOptionsDialog.CreateDialog(nil, Projects(['C:\P\App.dproj', 'C:\Q\Tool.dproj']),
    SampleView);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.OnLoad :=
      procedure(const AProjects: TArray<string>; AWithBase: Boolean)
      begin
        mAsked := Copy(AProjects);
      end;
    Assert.AreEqual(1, Integer(Length(mDialog.SelectedProjects)));
    mDialog.SelectCompare(1);
    Assert.AreEqual(2, Integer(Length(mDialog.SelectedProjects)));
    Assert.AreEqual('C:\Q\Tool.dproj', mDialog.SelectedProjects[1]);
    Assert.AreEqual(2, Integer(Length(mAsked)), 'der Dialog holt die Tabelle für beide Projekte');
    // Dasselbe Projekt zweimal vergleicht nichts.
    mDialog.SelectCompare(0);
    Assert.AreEqual(1, Integer(Length(mDialog.SelectedProjects)));
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasProjectOptionsDialogTests.SingleProjectHasNoChoice;
var
  mDialog: TAtlasProjectOptionsDialog;
begin
  mDialog := TAtlasProjectOptionsDialog.CreateDialog(nil, Projects(['C:\P\App.dproj']), SampleView);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.SelectCompare(0);
    Assert.AreEqual(1, Integer(Length(mDialog.SelectedProjects)));
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasProjectOptionsDialogTests.RunEditMarksCellPending;
var
  mStore: TAtlasProjectOptionsStoreDouble;
  mSession: IAtlasProjectOptionsSession;
  mDialog: TAtlasProjectOptionsDialog;
  mValue: string;
begin
  mStore := NewStore;
  mSession := Editing.NewSession(mStore.Store);
  mDialog := TAtlasProjectOptionsDialog.CreateDialog(nil, Projects([cApp]), SampleView, Editing, mSession);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    Assert.IsFalse(mDialog.Grid.Shown[cOptimizeRow].Cells[0].Pending);
    mDialog.Grid.RunAction(cOptimizeRow, cDebugColumn, TAtlasProjectOptionAction.Edit, 'TRUE');
    Assert.AreEqual('DCC_Optimize', mDialog.Grid.Shown[cOptimizeRow].Name);
    Assert.IsTrue(mDialog.Grid.Shown[cOptimizeRow].Cells[0].Pending, 'geänderte Zelle markiert');
    Assert.AreEqual('true', mDialog.Grid.Shown[cOptimizeRow].Cells[0].Value, 'normalisiert und aus der IDE');
    Assert.IsFalse(mDialog.Grid.Shown[cOptimizeRow].Cells[1].Pending, 'Release unverändert');
    // Genau prüfen: Assert.Contains ignoriert Groß-/Kleinschreibung und ließe 'TRUE' durch.
    Assert.IsTrue(mStore.OwnValue(TAtlasProjectOptionsStoreDouble.Site(cApp, 'Debug', 'Win32'), 'DCC_Optimize',
      mValue), 'eigener Wert auf Debug · Win32');
    Assert.AreEqual('true', mValue);
  finally
    mDialog.Free;
    mSession := nil;
    mStore.Free;
  end;
end;

procedure TAtlasProjectOptionsDialogTests.ContextMenuOffersFourActionsWithTwoProjects;
var
  mStore: TAtlasProjectOptionsStoreDouble;
  mSession: IAtlasProjectOptionsSession;
  mDialog: TAtlasProjectOptionsDialog;
  mActions: TArray<TAtlasProjectOptionAction>;
begin
  mStore := TAtlasProjectOptionsStoreDouble.Create;
  mStore.AddSite(TAtlasProjectOptionsStoreDouble.BaseSite(cApp));
  mStore.AddSite(TAtlasProjectOptionsStoreDouble.Site(cApp, 'Debug', 'Win32'));
  mStore.AddSite(TAtlasProjectOptionsStoreDouble.Site(cTool, 'Debug', 'Win32'));
  mStore.Put(TAtlasProjectOptionsStoreDouble.Site(cApp, 'Debug', 'Win32'), 'DCC_Optimize', 'false');
  mStore.Put(TAtlasProjectOptionsStoreDouble.Site(cTool, 'Debug', 'Win32'), 'DCC_Optimize', 'true');
  mSession := Editing.NewSession(mStore.Store);
  mDialog := TAtlasProjectOptionsDialog.CreateDialog(nil, Projects([cApp, cTool]), TwoProjectView, Editing, mSession);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mActions := mDialog.Grid.MenuActions(0, cDebugColumn);
    Assert.IsTrue(Has(mActions, TAtlasProjectOptionAction.Edit), 'Bearbeiten');
    Assert.IsTrue(Has(mActions, TAtlasProjectOptionAction.MoveToBase), 'Auf Basis übernehmen');
    Assert.IsTrue(Has(mActions, TAtlasProjectOptionAction.CopyToAll), 'In alle Spalten übernehmen');
    Assert.IsTrue(Has(mActions, TAtlasProjectOptionAction.ResetToInherited), 'Zurücksetzen');
    Assert.IsTrue(Has(mActions, TAtlasProjectOptionAction.TakeFromOther), 'aus dem anderen Projekt');
    mDialog.Grid.RunAction(0, cDebugColumn, TAtlasProjectOptionAction.TakeFromOther, '');
    Assert.AreEqual('true', mDialog.Grid.Shown[0].Cells[0].Value);
    Assert.IsTrue(mDialog.Grid.Shown[0].Cells[0].Pending);
  finally
    mDialog.Free;
    mSession := nil;
    mStore.Free;
  end;
end;

/// <summary>Die Tabelle des Dialogs.</summary>
function ListOf(ADialog: TAtlasProjectOptionsDialog): TAtlasListView;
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
  Assert.IsNotNull(Result, 'Tabelle');
end;

/// <summary>Zeigt die Tabelle nach einem Aufruf des Kontextmenüs bei APoint ein Menü?</summary>
function OpensMenu(AList: TAtlasListView; const APoint: TPoint): Boolean;
var
  mHandled: Boolean;
begin
  mHandled := False;
  AList.OnContextPopup(AList, APoint, mHandled);
  Result := not mHandled;
end;

procedure TAtlasProjectOptionsDialogTests.EmptyAreaHasNoContextMenu;
var
  mStore: TAtlasProjectOptionsStoreDouble;
  mSession: IAtlasProjectOptionsSession;
  mDialog: TAtlasProjectOptionsDialog;
  mList: TAtlasListView;
  mCell, mEmpty: TPoint;
  mRow: TRect;
begin
  mStore := NewStore;
  mSession := Editing.NewSession(mStore.Store);
  mDialog := TAtlasProjectOptionsDialog.CreateDialog(nil, Projects([cApp]), SampleView, Editing, mSession);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mList := ListOf(mDialog);
    // Mitte der Zelle Debug · Win32 und ein Punkt weit unter der letzten Zeile.
    mRow := mList.Items[cOptimizeRow].DisplayRect(drBounds);
    mCell := TPoint.Create(mList.Columns[0].Width + mList.Columns[1].Width + mList.Columns[2].Width div 2,
      (mRow.Top + mRow.Bottom) div 2);
    mEmpty := TPoint.Create(mCell.X, mCell.Y + 10 * mRow.Height);
    Assert.IsTrue(OpensMenu(mList, mCell), 'auf der Zelle');
    Assert.IsFalse(OpensMenu(mList, mEmpty), 'unter den Zeilen');
    Assert.IsTrue(OpensMenu(mList, mCell), 'wieder auf der Zelle');
    mList.OnMouseDown(mList, mbLeft, [], mEmpty.X, mEmpty.Y);
    mList.Selected := nil;
    Assert.IsFalse(OpensMenu(mList, TPoint.Create(-1, -1)), 'Tastatur ohne markierte Zeile');
    mList.SelectRow(cOptimizeRow);
    Assert.IsTrue(OpensMenu(mList, TPoint.Create(-1, -1)), 'Tastatur mit markierter Zeile');
  finally
    mDialog.Free;
    mSession := nil;
    mStore.Free;
  end;
end;

procedure TAtlasProjectOptionsDialogTests.ContextMenuWithoutOwnValueHidesReset;
var
  mStore: TAtlasProjectOptionsStoreDouble;
  mSession: IAtlasProjectOptionsSession;
  mDialog: TAtlasProjectOptionsDialog;
  mActions: TArray<TAtlasProjectOptionAction>;
begin
  mStore := NewStore;
  mSession := Editing.NewSession(mStore.Store);
  mDialog := TAtlasProjectOptionsDialog.CreateDialog(nil, Projects([cApp]), SampleView, Editing, mSession);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mActions := mDialog.Grid.MenuActions(cOptimizeRow, cDebugColumn);
    Assert.IsTrue(Has(mActions, TAtlasProjectOptionAction.Edit));
    Assert.IsFalse(Has(mActions, TAtlasProjectOptionAction.ResetToInherited), 'geerbt: nichts zurückzusetzen');
    Assert.IsFalse(Has(mActions, TAtlasProjectOptionAction.TakeFromOther), 'nur ein Projekt');
    Assert.AreEqual(0, Integer(Length(mDialog.Grid.MenuActions(cOptimizeRow, 1))), 'Optionsspalte');
  finally
    mDialog.Free;
    mSession := nil;
    mStore.Free;
  end;
end;

procedure TAtlasProjectOptionsDialogTests.CellHintSaysChangedNotSaved;
var
  mStore: TAtlasProjectOptionsStoreDouble;
  mSession: IAtlasProjectOptionsSession;
  mDialog: TAtlasProjectOptionsDialog;
  mNote: string;
begin
  mNote := TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.PendingNote);
  mStore := NewStore;
  mSession := Editing.NewSession(mStore.Store);
  mDialog := TAtlasProjectOptionsDialog.CreateDialog(nil, Projects([cApp]), SampleView, Editing, mSession);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    Assert.DoesNotContain(mDialog.Grid.CellHint(cOptimizeRow, cDebugColumn), mNote);
    mDialog.Grid.RunAction(cOptimizeRow, cDebugColumn, TAtlasProjectOptionAction.Edit, 'true');
    Assert.Contains(mDialog.Grid.CellHint(cOptimizeRow, cDebugColumn), mNote);
    Assert.DoesNotContain(mDialog.Grid.CellHint(cOptimizeRow, cDebugColumn + 1), mNote);
  finally
    mDialog.Free;
    mSession := nil;
    mStore.Free;
  end;
end;

procedure TAtlasProjectOptionsDialogTests.ResetWithoutInheritedValueStaysMarked;
var
  mStore: TAtlasProjectOptionsStoreDouble;
  mSession: IAtlasProjectOptionsSession;
  mDialog: TAtlasProjectOptionsDialog;
begin
  // Debugger_Launcher nur in Release eigen gesetzt; Zurücksetzen lässt die Zelle ohne Wert, aber markiert.
  mStore := NewStore;
  mStore.Put(TAtlasProjectOptionsStoreDouble.Site(cApp, 'Release', 'Win32'), 'Debugger_Launcher', 'x.exe');
  mSession := Editing.NewSession(mStore.Store);
  mDialog := TAtlasProjectOptionsDialog.CreateDialog(nil, Projects([cApp]), SampleView, Editing, mSession);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.Grid.RunAction(2, cDebugColumn + 1, TAtlasProjectOptionAction.ResetToInherited, '');
    Assert.IsFalse(mDialog.Grid.Shown[2].Cells[1].Present, 'nirgends mehr gesetzt');
    Assert.IsTrue(mDialog.Grid.Shown[2].Cells[1].Pending, 'trotzdem markiert');
    Assert.Contains(mDialog.Grid.CellHint(2, cDebugColumn + 1),
      TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.PendingNote));
  finally
    mDialog.Free;
    mSession := nil;
    mStore.Free;
  end;
end;

procedure TAtlasProjectOptionsDialogTests.DiscardButtonRestoresAndClearsMarks;
var
  mStore: TAtlasProjectOptionsStoreDouble;
  mSession: IAtlasProjectOptionsSession;
  mDialog: TAtlasProjectOptionsDialog;
  mBefore: string;
begin
  mStore := NewStore;
  mBefore := mStore.Snapshot;
  mSession := Editing.NewSession(mStore.Store);
  mDialog := TAtlasProjectOptionsDialog.CreateDialog(nil, Projects([cApp]), SampleView, Editing, mSession);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.Grid.RunAction(cOptimizeRow, cDebugColumn, TAtlasProjectOptionAction.Edit, 'true');
    mDialog.Grid.RunAction(cOptimizeRow, cDebugColumn, TAtlasProjectOptionAction.Edit, 'false');
    Assert.IsTrue(mDialog.DiscardButton.Enabled);
    mDialog.DiscardButton.Click;
    Assert.AreEqual(mBefore, mStore.Snapshot, 'neuer eigener Wert entfernt');
    Assert.IsFalse(mDialog.Grid.Shown[cOptimizeRow].Cells[0].Pending);
    Assert.IsFalse(mDialog.DiscardButton.Enabled);
    Assert.IsFalse(mDialog.SaveButton.Enabled);
  finally
    mDialog.Free;
    mSession := nil;
    mStore.Free;
  end;
end;

procedure TAtlasProjectOptionsDialogTests.SaveButtonEnabledOnlyWithPending;
var
  mStore: TAtlasProjectOptionsStoreDouble;
  mSession: IAtlasProjectOptionsSession;
  mDialog: TAtlasProjectOptionsDialog;
begin
  mStore := NewStore;
  mSession := Editing.NewSession(mStore.Store);
  mDialog := TAtlasProjectOptionsDialog.CreateDialog(nil, Projects([cApp]), SampleView, Editing, mSession);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    Assert.IsFalse(mDialog.SaveButton.Enabled, 'nichts geändert');
    mDialog.Grid.RunAction(cOptimizeRow, cDebugColumn, TAtlasProjectOptionAction.Edit, 'true');
    Assert.IsTrue(mDialog.SaveButton.Enabled);
    mDialog.SaveButton.Click;
    Assert.AreEqual(1, mStore.SaveCount);
    Assert.IsFalse(mDialog.SaveButton.Enabled, 'gespeichert');
  finally
    mDialog.Free;
    mSession := nil;
    mStore.Free;
  end;
end;

procedure TAtlasProjectOptionsDialogTests.ShowViewKeepsPendingOverlay;
var
  mStore: TAtlasProjectOptionsStoreDouble;
  mSession: IAtlasProjectOptionsSession;
  mDialog: TAtlasProjectOptionsDialog;
begin
  mStore := NewStore;
  mSession := Editing.NewSession(mStore.Store);
  mDialog := TAtlasProjectOptionsDialog.CreateDialog(nil, Projects([cApp]), SampleView, Editing, mSession);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.Grid.RunAction(cOptimizeRow, cDebugColumn, TAtlasProjectOptionAction.Edit, 'true');
    // Der Server liefert bis zum Speichern den Plattenstand (false).
    mDialog.ShowView(SampleView);
    Assert.AreEqual('true', mDialog.Grid.Shown[cOptimizeRow].Cells[0].Value);
    Assert.IsTrue(mDialog.Grid.Shown[cOptimizeRow].Cells[0].Pending);
  finally
    mDialog.Free;
    mSession := nil;
    mStore.Free;
  end;
end;

procedure TAtlasProjectOptionsDialogTests.EditingDisabledWithoutStore;
var
  mSession: IAtlasProjectOptionsSession;
  mDialog: TAtlasProjectOptionsDialog;
begin
  // Sitzung ohne Schreibvertrag (Modul abgemeldet): keine Menüeinträge, F2 tut nichts.
  mSession := Editing.NewSession(Default(TAtlasProjectOptionsStore));
  mDialog := TAtlasProjectOptionsDialog.CreateDialog(nil, Projects([cApp]), SampleView, Editing, mSession);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    Assert.AreEqual(0, Integer(Length(mDialog.Grid.MenuActions(cOptimizeRow, cDebugColumn))));
    mDialog.Grid.EditCell(cOptimizeRow, cDebugColumn);
    mDialog.Grid.RunAction(cOptimizeRow, cDebugColumn, TAtlasProjectOptionAction.Edit, 'true');
    Assert.IsFalse(mDialog.Grid.Shown[cOptimizeRow].Cells[0].Pending);
    Assert.IsFalse(mDialog.SaveButton.Enabled);
    // Sitzung zurückgenommen: ebenso nur lesend.
    mDialog.DetachSession;
    Assert.AreEqual(0, Integer(Length(mDialog.Grid.MenuActions(cOptimizeRow, cDebugColumn))));
  finally
    mDialog.Free;
    mSession := nil;
  end;
  // Ohne Sitzung: nur lesend.
  mDialog := TAtlasProjectOptionsDialog.CreateDialog(nil, Projects([cApp]), SampleView);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    Assert.AreEqual(0, Integer(Length(mDialog.Grid.MenuActions(cOptimizeRow, cDebugColumn))));
    mDialog.Grid.EditCell(cOptimizeRow, cDebugColumn);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasProjectOptionsDialogTests.RunEditOfSearchPathNormalizesAsList;
var
  mStore: TAtlasProjectOptionsStoreDouble;
  mSession: IAtlasProjectOptionsSession;
  mDialog: TAtlasProjectOptionsDialog;
  mView: TAtlasProjectOptionsView;
  mValue: string;
begin
  // Suchpfad mit Liste: dieselbe Werteart wie im Zelleneditor (Path + Liste → List), Einträge aufgeräumt.
  Assert.IsTrue(Logic.Read(cSearchPath, mView), 'Antwort lesbar');
  mStore := NewStore;
  mSession := Editing.NewSession(mStore.Store);
  mDialog := TAtlasProjectOptionsDialog.CreateDialog(nil, Projects([cApp]), mView, Editing, mSession);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.Grid.RunAction(0, cDebugColumn, TAtlasProjectOptionAction.Edit, ' src ; ; lib ;');
    Assert.IsTrue(mStore.OwnValue(TAtlasProjectOptionsStoreDouble.Site(cApp, 'Debug', 'Win32'),
      'DCC_UnitSearchPath', mValue), 'eigener Wert auf Debug · Win32');
    Assert.AreEqual('src;lib', mValue);
    Assert.IsTrue(mDialog.Grid.Shown[0].Cells[0].Pending);
  finally
    mDialog.Free;
    mSession := nil;
    mStore.Free;
  end;
end;

procedure TAtlasProjectOptionsDialogTests.CloseLeavesOpenDialogReadOnly;
var
  mStore: TAtlasProjectOptionsStoreDouble;
  mServices: TAtlasProjectOptionsServices;
  mService: TAtlasProjectOptionsService;
  mKeep: IAtlasDialogCommand;
  mDialog: TObject;
  mBefore: string;
begin
  mStore := NewStore;
  try
    mServices := Default(TAtlasProjectOptionsServices);
    mServices.Store := mStore.Store;
    mServices.Editing := Editing;
    mService := TAtlasProjectOptionsService.Create(mServices);
    mKeep := mService;
    mDialog := mService.OpenDialog(Projects([cApp]), SampleView);
    try
      TAtlasDialogSmoke.Realize(TAtlasProjectOptionsDialog(mDialog));
      Assert.IsTrue(Length(TAtlasProjectOptionsDialog(mDialog).Grid.MenuActions(cOptimizeRow, cDebugColumn)) > 0,
        'vor dem Abmelden bearbeitbar');
      mBefore := mStore.Snapshot;
      // Modul abgemeldet, Dialog noch offen: nur lesend, die (freigegebene) Sitzung wird nicht mehr erreicht.
      mKeep.Close;
      Assert.AreEqual(0, Integer(Length(TAtlasProjectOptionsDialog(mDialog).Grid.MenuActions(cOptimizeRow,
        cDebugColumn))));
      TAtlasProjectOptionsDialog(mDialog).Grid.RunAction(cOptimizeRow, cDebugColumn, TAtlasProjectOptionAction.Edit,
        'true');
      TAtlasProjectOptionsDialog(mDialog).Grid.EditCell(cOptimizeRow, cDebugColumn);
      Assert.AreEqual(mBefore, mStore.Snapshot, 'nichts geschrieben');
      Assert.IsFalse(TAtlasProjectOptionsDialog(mDialog).Grid.Shown[cOptimizeRow].Cells[0].Pending);
      Assert.IsFalse(TAtlasProjectOptionsDialog(mDialog).SaveButton.Enabled);
    finally
      mService.CloseDialog(mDialog);
    end;
  finally
    mStore.Free;
  end;
end;

end.
