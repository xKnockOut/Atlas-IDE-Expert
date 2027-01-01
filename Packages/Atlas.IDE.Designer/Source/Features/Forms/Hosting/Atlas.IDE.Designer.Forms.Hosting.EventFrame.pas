/// <summary>Ereignis-Karte (#612), Inhalt des andockbaren Fensters, reine VCL.</summary>
/// <remarks>
///   [Filter          ] [Alle Ereignisse ▾] [☐ Nur Befunde] [Gruppe: Handler ▾]
///   btnOkClick (2)
///     btnOk   TButton   OnClick    btnOkClick   5
///     actOk   TAction   OnExecute  btnOkClick   5
///   FormDestroy
///     frmKunden TfrmKunden OnDestroy FormDestroy 3  leer
/// - Gruppen als eigene Überschriftzeilen; Befunde in der Fehlerfarbe.
/// - Doppelklick meldet OnJump (zum Handler), ein zweiter Doppelklick auf
///   dieselbe Zeile OnShow (Komponente im Designer); Kontextmenü: Im Designer
///   zeigen, Handler umbenennen, Leeren Handler entfernen.
/// - Filter, Ereignis, „Nur Befunde“ und Gruppe melden OnOptions.
/// - OnPainted: Die Liste wird gezeichnet, das Fenster ist also zu sehen;
///   daran wacht der ruhende Takt der IDE-Seite wieder auf.
/// - ShowRows füllt die Liste nur bei neuem Aufbau (andere Zahl oder Lage der
///   Überschriften) neu und setzt sonst nur geänderte Einträge, die Klappliste
///   der Ereignisse nur bei anderen Ereignissen: Jede Zeile kostete beim
///   Neufüllen mehrere Nachrichten, und jede läuft durch die Hooks aller Module
///   der IDE (Hänger über 1 s beim Tippen in großen Formularen).</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.EventFrame;

interface

uses
  Winapi.Windows, // vor Vcl.Graphics, sonst verdeckt es TBitmap
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Vcl.Menus,
  Atlas.IDE.Designer.Forms.Hosting.Logic,
  Atlas.IDE.Designer.Forms.Contract.EventMap;

type
  TAtlasEventFrame = class(TFrame)
  private type
    /// <summary>Anfangseinträge einer Klappliste: Items braucht ein Fenster, gefüllt wird in CreateWnd.</summary>
    TComboFill = record
      Combo: TComboBox;
      Items: TArray<string>;
    end;

    /// <summary>Zuletzt gezeigt; ShowRows und FillEvents setzen nur Geändertes neu.</summary>
    TShown = record
      /// <summary>Je Listeneintrag seine Spalten, mit #9 verbunden.</summary>
      ItemTexts: TArray<string>;
      /// <summary>Ereignisse der Klappliste (ohne „Alle“).</summary>
      Events: TArray<string>;
    end;

    /// <summary>Steuerelemente: Leiste mit Filter, Ereignis, „nur Befunde“, Gruppe; Liste mit Kontextmenü.</summary>
    TParts = record
      Top: TFlowPanel;
      Filter: TEdit;
      Event: TComboBox;
      OnlyFindings: TCheckBox;
      Group: TComboBox;
      List: TListView;
      Menu: TPopupMenu;
      RemoveItem: TMenuItem;
      /// <summary>Untermenü „Leiste anpassen“ (#3546); gilt auch ohne gewählte Zeile.</summary>
      BarItem: TMenuItem;
    end;

    /// <summary>Rückrufe an die IDE-Seite.</summary>
    TCallbacks = record
      OnJump: TProc<TAtlasEventRow>;
      OnShow: TProc<TAtlasEventRow>;
      OnRename: TProc<TAtlasEventRow>;
      OnRemove: TProc<TAtlasEventRow>;
      OnOptions: TProc;
      OnPainted: TProc;
    end;
  private
    FLogic: TAtlasDesignerLogic;
    FComboFills: TArray<TComboFill>;
    FParts: TParts;
    FRows: TArray<TAtlasEventRow>;
    /// <summary>Je Listeneintrag der Index in FRows; -1 für eine Gruppenüberschrift.</summary>
    FItemRows: TArray<Integer>;
    FShown: TShown;
    FLastJump: Integer;
    FUpdating: Boolean;
    FErrorColor: TColor;
    FCallbacks: TCallbacks;
    /// <summary>Auswahlliste mit den Einträgen AItems in der oberen Zeile.</summary>
    function AddCombo(const AItems: array of string): TComboBox;
    /// <summary>Eintrag des Kontextmenüs für die gewählte Zeile; ACommand: cShowCommand, cRenameCommand oder
    /// cRemoveCommand, ausgeführt von RowCommandClick.</summary>
    function AddMenuItem(const ACaption: string; ACommand: Integer): TMenuItem;
    /// <summary>Zeile der gewählten Zuweisung in ARow; False ohne Auswahl oder bei einem Gruppenkopf.</summary>
    function SelectedRow(out ARow: TAtlasEventRow): Boolean;
    /// <summary>Filter oder Gruppierung geändert: meldet es.</summary>
    procedure OptionsChanged(Sender: TObject);
    /// <summary>Doppelklick: springt zum Handler, beim zweiten Mal zur Komponente.</summary>
    procedure ListDblClick(Sender: TObject);
    /// <summary>Schaltet die Einträge des Kontextmenüs nach der Auswahl frei.</summary>
    procedure MenuPopup(Sender: TObject);
    /// <summary>Befehl des Menüeintrags (Tag) mit der gewählten Zeile: OnShow, OnRename oder OnRemove.</summary>
    procedure RowCommandClick(Sender: TObject);
    /// <summary>Gruppenköpfe lassen sich nicht wählen.</summary>
    procedure ListSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    /// <summary>Zeichnet Gruppenköpfe und Befunde hervorgehoben.</summary>
    procedure ListCustomDrawItem(Sender: TCustomListView; Item: TListItem; State: TCustomDrawState;
      var DefaultDraw: Boolean);
    /// <summary>Nach dem Zeichnen der Liste: meldet es.</summary>
    procedure ListPaint(Sender: TCustomListView; const ARect: TRect; var DefaultDraw: Boolean);
  protected
    procedure CreateWnd; override;
    /// <summary>Füllt die Auswahl der Ereignisse mit AEvents, wenn sie sich geändert haben.</summary>
    procedure FillEvents(const AEvents: TArray<string>);
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Zeilen in der Reihenfolge der Gruppe; AFinding: Text je Befund; AEvents: Auswahl im Ereignis-Feld.
    /// </summary>
    procedure ShowRows(const ARows: TArray<TAtlasEventRow>; const AEvents: TArray<string>;
      const AFinding: TFunc<TAtlasEventRow, string>);
    /// <summary>Text des Filters.</summary>
    function FilterText: string;
    /// <summary>Gewähltes Ereignis; '' = alle.</summary>
    function EventFilter: string;
    /// <summary>Nur Zeilen mit Befund?</summary>
    function OnlyFindings: Boolean;
    /// <summary>Gewählte Gruppierung.</summary>
    function Group: TAtlasEventGroup;
    /// <summary>Logik des Features; setzt das Werkzeug, sobald es den Frame bekommt.</summary>
    property Logic: TAtlasDesignerLogic read FLogic write FLogic;
    /// <summary>Farbe der Befunde.</summary>
    property ErrorColor: TColor read FErrorColor write FErrorColor;
    /// <summary>Sprung zum Handler der Zeile.</summary>
    property OnJump: TProc<TAtlasEventRow> read FCallbacks.OnJump write FCallbacks.OnJump;
    /// <summary>Komponente der Zeile im Designer zeigen.</summary>
    property OnShow: TProc<TAtlasEventRow> read FCallbacks.OnShow write FCallbacks.OnShow;
    /// <summary>Handler der Zeile umbenennen.</summary>
    property OnRename: TProc<TAtlasEventRow> read FCallbacks.OnRename write FCallbacks.OnRename;
    /// <summary>Zuweisungen des Handlers der Zeile entfernen.</summary>
    property OnRemove: TProc<TAtlasEventRow> read FCallbacks.OnRemove write FCallbacks.OnRemove;
    /// <summary>Filter oder Gruppierung geändert.</summary>
    property OnOptions: TProc read FCallbacks.OnOptions write FCallbacks.OnOptions;
    /// <summary>Die Liste wird gezeichnet, ist also zu sehen; bei jedem Zeichnen, auch ohne Änderung.</summary>
    property OnPainted: TProc read FCallbacks.OnPainted write FCallbacks.OnPainted;
  end;

implementation

uses
  Atlas.Vcl.Controls.FilterBar,
  Atlas.Vcl.Controls.ListView,
  Vcl.Themes,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Theme.Service,
  Atlas.IDE.Designer.Forms.Hosting.ViewTexts,
  Atlas.Vcl.Forms.Dialog,
  Atlas.Vcl.Controls.BarCustomizer;

{$R *.dfm}

const
  cBasePpi = 96;
  cColumnWidths: array[0..5] of Integer = (120, 100, 100, 150, 60, 180);
  cColumnTexts: array[0..5] of TAtlasDesignerViewTextId = (TAtlasDesignerViewTextId.EmColComponent,
    TAtlasDesignerViewTextId.EmColClass, TAtlasDesignerViewTextId.EmColEvent, TAtlasDesignerViewTextId.EmColHandler,
    TAtlasDesignerViewTextId.EmColLines, TAtlasDesignerViewTextId.EmColFinding);
  cComboWidth = 140;
  cCheckBoxBox = 24;
  /// <summary>Breite des Filterfelds, logische Pixel.</summary>
  cFilterWidth = 240;

  cNoGroup = '–';
  cLinesColumn = 4;
  /// <summary>Befehle des Kontextmenüs (Tag der Einträge).</summary>
  cShowCommand = 0;
  cRenameCommand = 1;
  cRemoveCommand = 2;

{ TAtlasEventFrame }

/// <summary>Leiste anpassen (#3546); ausgeblendete Filter wirken nicht, der Weg zurück auch im Menü der Liste.
/// </summary>
function CustomizeEventBar(AFrame: TFrame; const AParts: TAtlasEventFrame.TParts;
  const AOptionsChanged: TNotifyEvent): TMenuItem;
var
  mBars: TAtlasBarCustomizer;
  mFilter: TEdit;
  mOnlyFindings: TCheckBox;
  mEvent: TComboBox;
  mChanged: TNotifyEvent;
begin
  mBars := TAtlasBarCustomizer.Create(AFrame, 'designer.events');
  mFilter := AParts.Filter;
  mOnlyFindings := AParts.OnlyFindings;
  mEvent := AParts.Event;
  mChanged := AOptionsChanged;
  // Die Filterleiste um das Feld ein- und ausblenden.
  mBars.Add('filter', TAtlasBarCustomizer.Text(TAtlasBarTextId.SearchField), [mFilter.Parent]);
  mBars.SetOnHide('filter',
    procedure
    begin
      mFilter.Text := '';
    end);
  mBars.AddControl('onlyFindings', mOnlyFindings);
  mBars.SetOnHide('onlyFindings',
    procedure
    begin
      mOnlyFindings.Checked := False;
    end);
  mBars.Add('grouping', TAtlasBarCustomizer.Text(TAtlasBarTextId.Grouping), [AParts.Group]);
  mBars.Add('event', TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.EmColEvent), [mEvent]);
  mBars.SetOnHide('event',
    procedure
    begin
      if mEvent.ItemIndex > 0 then
      begin
        mEvent.ItemIndex := 0;
        mChanged(nil);
      end;
    end);
  mBars.AddBars([AParts.Top]);
  Result := mBars.AddToMenu(AParts.Menu, -1);
  mBars.Load;
end;

/// <summary>Kontextmenü und Liste der Ereignisse samt Spalten.</summary>
procedure CreateEventList(AFrame: TAtlasEventFrame);
var
  mIndex: Integer;
  mColumn: TListColumn;
begin
  AFrame.FParts.Menu := TPopupMenu.Create(AFrame);
  AFrame.FParts.Menu.OnPopup := AFrame.MenuPopup;
  AFrame.AddMenuItem(TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.EmShow), cShowCommand);
  AFrame.AddMenuItem(TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.EmRename), cRenameCommand);
  AFrame.FParts.RemoveItem := AFrame.AddMenuItem(TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.EmRemove),
    cRemoveCommand);
  AFrame.FParts.List := TAtlasListView.Create(AFrame);
  AFrame.FParts.List.Parent := AFrame;
  AFrame.FParts.List.Align := alClient;
  AFrame.FParts.List.ViewStyle := vsReport;
  AFrame.FParts.List.RowSelect := True;
  AFrame.FParts.List.ReadOnly := True;
  AFrame.FParts.List.HideSelection := False;
  // Keine Gruppen von Windows: Deren Köpfe folgen nicht dem IDE-Thema (dunkelblau auf dunkel). Überschriften
  // sind eigene Zeilen, gezeichnet in ListCustomDrawItem.
  AFrame.FParts.List.PopupMenu := AFrame.FParts.Menu;
  for mIndex := 0 to High(cColumnWidths) do
  begin
    mColumn := AFrame.FParts.List.Columns.Add;
    mColumn.Caption := TAtlasDesignerViewStrings.Text(cColumnTexts[mIndex]);
    mColumn.Width := MulDiv(cColumnWidths[mIndex], AFrame.CurrentPPI, cBasePpi);
  end;
  AFrame.FParts.List.Columns[cLinesColumn].Alignment := taRightJustify;
  AFrame.FParts.List.OnDblClick := AFrame.ListDblClick;
  AFrame.FParts.List.OnCustomDrawItem := AFrame.ListCustomDrawItem;
  AFrame.FParts.List.OnCustomDraw := AFrame.ListPaint;
  AFrame.FParts.List.OnSelectItem := AFrame.ListSelectItem;
end;

constructor TAtlasEventFrame.Create(AOwner: TComponent);
var
  mFilterBar: TAtlasFilterBar;
begin
  inherited Create(AOwner);
  // Der Name aus der DFM stört, wenn mehrere Frames denselben Besitzer haben.
  Name := '';
  FErrorColor := TAtlasUiTheme.TextColor(TAtlasSignalKind.Error);
  FLastJump := -1;
  // Fließende Leiste: Ist das Fenster schmal, brechen Häkchen und Auswahllisten in weitere Zeilen um, statt
  // den Filter auf null zu schrumpfen.
  FParts.Top := TFlowPanel.Create(Self);
  FParts.Top.Parent := Self;
  FParts.Top.Align := alTop;
  FParts.Top.BevelOuter := bvNone;
  FParts.Top.ShowCaption := False;
  FParts.Top.AutoWrap := True;
  FParts.Top.AutoSize := True;
  mFilterBar := TAtlasFilterBar.Create(Self);
  mFilterBar.Parent := FParts.Top;
  mFilterBar.FitToEdit;
  mFilterBar.Width := MulDiv(cFilterWidth, CurrentPPI, cBasePpi);
  mFilterBar.Delay := 0;
  mFilterBar.OnFilter := OptionsChanged;
  FParts.Filter := mFilterBar.Edit;
  FParts.Filter.TextHint := TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.StFilter);
  FParts.OnlyFindings := TCheckBox.Create(Self);
  FParts.OnlyFindings.Parent := FParts.Top;
  FParts.OnlyFindings.AlignWithMargins := True;
  FParts.OnlyFindings.Caption := TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.EmOnlyFindings);
  FParts.OnlyFindings.Width := TAtlasDialog.TextWidth(Font, FParts.OnlyFindings.Caption) +
    MulDiv(cCheckBoxBox, CurrentPPI, cBasePpi);
  FParts.OnlyFindings.Height := FParts.Filter.Height;
  FParts.OnlyFindings.OnClick := OptionsChanged;
  FParts.Group := AddCombo([TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.EmGroupComponent),
    TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.EmGroupEvent),
    TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.EmGroupHandler)]);
  FParts.Event := AddCombo([TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.EmAllEvents)]);
  CreateEventList(Self);
  FParts.BarItem := CustomizeEventBar(Self, FParts, OptionsChanged);
end;

procedure TAtlasEventFrame.CreateWnd;
var
  mFill: TComboFill;
  mItem: string;
begin
  inherited CreateWnd;
  for mFill in FComboFills do
  begin
    // Bei jedem neuen Fenster nur, solange die Liste noch leer ist (Einträge von FillEvents bleiben).
    if mFill.Combo.Items.Count = 0 then
    begin
      mFill.Combo.Items.BeginUpdate;
      try
        for mItem in mFill.Items do
        begin
          mFill.Combo.Items.Add(mItem);
        end;
      finally
        mFill.Combo.Items.EndUpdate;
      end;
      mFill.Combo.ItemIndex := 0;
    end;
  end;
end;

function TAtlasEventFrame.AddCombo(const AItems: array of string): TComboBox;
var
  mItem: string;
begin
  Result := TComboBox.Create(Self);
  Result.Parent := FParts.Top;
  Result.AlignWithMargins := True;
  Result.Style := csDropDownList;
  Result.Width := MulDiv(cComboWidth, CurrentPPI, cBasePpi);
  // Items braucht ein Fenster (ohne Parent: kein übergeordnetes Fenster): erst in CreateWnd füllen.
  SetLength(FComboFills, Length(FComboFills) + 1);
  FComboFills[High(FComboFills)].Combo := Result;
  FComboFills[High(FComboFills)].Items := nil;
  for mItem in AItems do
  begin
    FComboFills[High(FComboFills)].Items := FComboFills[High(FComboFills)].Items + [mItem];
  end;
  Result.OnChange := OptionsChanged;
end;

function TAtlasEventFrame.AddMenuItem(const ACaption: string; ACommand: Integer): TMenuItem;
begin
  Result := TMenuItem.Create(FParts.Menu);
  Result.Caption := ACaption;
  Result.Tag := ACommand;
  Result.OnClick := RowCommandClick;
  FParts.Menu.Items.Add(Result);
end;

function TAtlasEventFrame.SelectedRow(out ARow: TAtlasEventRow): Boolean;
begin
  // Überschriften (FItemRows = -1) sind keine Zeile.
  Result := (FParts.List.Selected <> nil) and (FParts.List.Selected.Index <= High(FItemRows)) and
    (FItemRows[FParts.List.Selected.Index] >= 0);
  if Result then
  begin
    ARow := FRows[FItemRows[FParts.List.Selected.Index]];
  end;
end;

procedure TAtlasEventFrame.OptionsChanged(Sender: TObject);
begin
  if not FUpdating and Assigned(FCallbacks.OnOptions) then
  begin
    FCallbacks.OnOptions();
  end;
end;

procedure TAtlasEventFrame.ListDblClick(Sender: TObject);
var
  mRow: TAtlasEventRow;
begin
  if not SelectedRow(mRow) then
  begin
    Exit;
  end;
  // Zweiter Doppelklick auf dieselbe Zeile: vom Handler zur Komponente.
  if (FParts.List.Selected.Index = FLastJump) and (mRow.Component <> '') and Assigned(FCallbacks.OnShow) then
  begin
    FLastJump := -1;
    FCallbacks.OnShow(mRow);
  end
  else if Assigned(FCallbacks.OnJump) then
  begin
    FLastJump := FParts.List.Selected.Index;
    FCallbacks.OnJump(mRow);
  end;
end;

procedure TAtlasEventFrame.MenuPopup(Sender: TObject);
var
  mRow: TAtlasEventRow;
  mHas: Boolean;
  mItem: Integer;
begin
  mHas := SelectedRow(mRow);
  for mItem := 0 to FParts.Menu.Items.Count - 1 do
  begin
    FParts.Menu.Items[mItem].Enabled := mHas or (FParts.Menu.Items[mItem] = FParts.BarItem);
  end;
  FParts.RemoveItem.Enabled := mHas and (mRow.Finding in [TAtlasEventFinding.Empty, TAtlasEventFinding.Unassigned]);
end;

procedure TAtlasEventFrame.RowCommandClick(Sender: TObject);
var
  mRow: TAtlasEventRow;
  mAction: TProc<TAtlasEventRow>;
begin
  case (Sender as TMenuItem).Tag of
    cShowCommand:
      mAction := FCallbacks.OnShow;
    cRenameCommand:
      mAction := FCallbacks.OnRename;
  else
    mAction := FCallbacks.OnRemove;
  end;
  if SelectedRow(mRow) and Assigned(mAction) then
  begin
    mAction(mRow);
  end;
end;

/// <summary>Spalten einer Zeile: Komponente, Klasse, Ereignis, Handler, Zeilen (leer ohne), Befund.</summary>
function RowTexts(const ARow: TAtlasEventRow; const AFinding: string): TArray<string>;
var
  mLines: string;
begin
  mLines := '';
  if ARow.Lines > 0 then
  begin
    mLines := IntToStr(ARow.Lines);
  end;
  Result := TArray<string>.Create(ARow.Component, ARow.ClassName, ARow.Event, ARow.Handler, mLines, AFinding);
end;

/// <summary>Spalten eines Eintrags setzen, nur geänderte: Jede gesetzte Spalte ist eine Nachricht an die Liste.
/// Die gelesenen Texte hält die VCL selbst.</summary>
procedure SetItemTexts(AItem: TListItem; const ATexts: TArray<string>);
var
  mIndex: Integer;
begin
  if AItem.Caption <> ATexts[0] then
  begin
    AItem.Caption := ATexts[0];
  end;
  for mIndex := 1 to High(ATexts) do
  begin
    if mIndex > AItem.SubItems.Count then
    begin
      AItem.SubItems.Add(ATexts[mIndex]);
    end
    else if AItem.SubItems[mIndex - 1] <> ATexts[mIndex] then
    begin
      AItem.SubItems[mIndex - 1] := ATexts[mIndex];
    end;
  end;
end;

/// <summary>Gleicher Aufbau: gleich viele Einträge, Überschriften (-1) an denselben Stellen.</summary>
function SameShape(const AOld, ANew: TArray<Integer>): Boolean;
var
  mIndex: Integer;
begin
  Result := Length(AOld) = Length(ANew);
  mIndex := 0;
  while Result and (mIndex <= High(ANew)) do
  begin
    Result := (AOld[mIndex] < 0) = (ANew[mIndex] < 0);
    Inc(mIndex);
  end;
end;

/// <summary>Gleiche Ereignisse in gleicher Reihenfolge.</summary>
function SameTexts(const AOld, ANew: TArray<string>): Boolean;
var
  mIndex: Integer;
begin
  Result := Length(AOld) = Length(ANew);
  mIndex := 0;
  while Result and (mIndex <= High(ANew)) do
  begin
    Result := AOld[mIndex] = ANew[mIndex];
    Inc(mIndex);
  end;
end;

procedure TAtlasEventFrame.ListSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  // Überschriften sind nicht wählbar: Windows malt die Auswahl ohne Fokus hell (weiß im dunklen Thema), und
  // eine gewählte Überschrift hat ohnehin keine Aktion.
  if Selected and (Item <> nil) and (Item.Index <= High(FItemRows)) and (FItemRows[Item.Index] < 0) then
  begin
    Item.Selected := False;
  end;
end;

procedure TAtlasEventFrame.ListCustomDrawItem(Sender: TCustomListView; Item: TListItem; State: TCustomDrawState;
  var DefaultDraw: Boolean);
var
  mRow: Integer;
begin
  // Aufgebaut wie die Liste der Atlas-Prüfung (TAtlasProblemsFrameList.ListCustomDrawItem).
  DefaultDraw := True;
  if (Item = nil) or (Item.Index > High(FItemRows)) then
  begin
    Exit;
  end;
  mRow := FItemRows[Item.Index];
  if mRow < 0 then
  begin
    Sender.Canvas.Font.Style := [fsBold];
  end
  else
  begin
    Sender.Canvas.Font.Style := [];
  end;
  // Farben immer ausdrücklich aus dem Stil der Liste: Nach geänderter Schrift (fett) zeichnet die Liste sonst mit
  // Systemfarben, im dunklen Thema also weiße Zellen. Ausgewählt laut Item.Selected: cdsSelected ist in der IDE
  // bei jeder Zeile gesetzt.
  TAtlasUiTheme.RowColors(Sender.Canvas, FParts.List, Item.Selected, False);
  if not Item.Selected and (mRow >= 0) and (FRows[mRow].Finding <> TAtlasEventFinding.None) then
  begin
    Sender.Canvas.Font.Color := FErrorColor;
  end;
end;

procedure TAtlasEventFrame.ListPaint(Sender: TCustomListView; const ARect: TRect; var DefaultDraw: Boolean);
begin
  DefaultDraw := True;
  if Assigned(FCallbacks.OnPainted) then
  begin
    FCallbacks.OnPainted();
  end;
end;

procedure TAtlasEventFrame.FillEvents(const AEvents: TArray<string>);
var
  mCurrent, mEvent: string;
begin
  // Gleiche Ereignisse: nichts anfassen (jeder Eintrag der Klappliste ist eine Nachricht).
  if SameTexts(FShown.Events, AEvents) and (FParts.Event.Items.Count = Length(AEvents) + 1) then
  begin
    Exit;
  end;
  FShown.Events := AEvents;
  mCurrent := EventFilter;
  FParts.Event.Items.BeginUpdate;
  try
    while FParts.Event.Items.Count > 1 do
    begin
      FParts.Event.Items.Delete(1);
    end;
    for mEvent in AEvents do
    begin
      FParts.Event.Items.Add(mEvent);
    end;
    FParts.Event.ItemIndex := FParts.Event.Items.IndexOf(mCurrent);
    if FParts.Event.ItemIndex < 0 then
    begin
      FParts.Event.ItemIndex := 0;
    end;
  finally
    FParts.Event.Items.EndUpdate;
  end;
end;

/// <summary>Der Eintrag AIndex der Liste; ein neuer, wenn sie noch kürzer ist.</summary>
function ItemFor(AList: TListView; AIndex: Integer): TListItem;
begin
  if AIndex < AList.Items.Count then
  begin
    Result := AList.Items[AIndex];
  end
  else
  begin
    Result := AList.Items.Add;
  end;
end;

/// <summary>Dasselbe Ereignis derselben Komponente; Handler und Zeilenzahl dürfen abweichen.</summary>
function SameEvent(const AOld, ANew: TAtlasEventRow): Boolean;
begin
  Result := (ANew.Component = AOld.Component) and (ANew.Event = AOld.Event);
end;

procedure TAtlasEventFrame.ShowRows(const ARows: TArray<TAtlasEventRow>; const AEvents: TArray<string>;
  const AFinding: TFunc<TAtlasEventRow, string>);
var
  mHeaders, mTexts, mJoined, mShown: TArray<string>;
  mItemRows: TArray<Integer>;
  mInPlace, mSelected: Boolean;
  mOld, mNew: TAtlasEventRow;
  mHeader, mIndex: Integer;
begin
  FUpdating := True;
  FParts.List.Items.BeginUpdate;
  try
    FillEvents(AEvents);
    mSelected := SelectedRow(mOld);
    FRows := ARows;
    FLastJump := -1;
    // Überschriften in der Reihenfolge ihres ersten Auftretens, darunter ihre Zeilen; in einem Durchlauf (#3431).
    mItemRows := FLogic.Model.EventMap.Layout(ARows, Group, cNoGroup, mHeaders);
    // Gleicher Aufbau (meist beim Tippen im Code: nur Zeilenzahlen ändern sich): Einträge behalten.
    mInPlace := SameShape(FItemRows, mItemRows) and (Length(FShown.ItemTexts) = Length(mItemRows)) and
      (FParts.List.Items.Count = Length(mItemRows));
    if not mInPlace then
    begin
      FParts.List.Items.Clear;
    end;
    FItemRows := mItemRows;
    // Bricht AFinding die Schleife ab, baut der nächste Lauf neu auf, statt halb geänderte Einträge zu behalten.
    mShown := FShown.ItemTexts;
    FShown.ItemTexts := nil;
    mJoined := nil;
    SetLength(mJoined, Length(mItemRows));
    mHeader := 0;
    for mIndex := 0 to High(mItemRows) do
    begin
      if mItemRows[mIndex] < 0 then
      begin
        mTexts := TArray<string>.Create(mHeaders[mHeader]);
        Inc(mHeader);
      end
      else
      begin
        mTexts := RowTexts(ARows[mItemRows[mIndex]], AFinding(ARows[mItemRows[mIndex]]));
      end;
      mJoined[mIndex] := string.Join(#9, mTexts);
      if not mInPlace or (mJoined[mIndex] <> mShown[mIndex]) then
      begin
        SetItemTexts(ItemFor(FParts.List, mIndex), mTexts);
      end;
    end;
    FShown.ItemTexts := mJoined;
    // Steht an der Auswahl jetzt ein anderes Ereignis, fällt sie weg.
    if mInPlace and mSelected and not (SelectedRow(mNew) and SameEvent(mOld, mNew)) then
    begin
      FParts.List.Selected := nil;
    end;
  finally
    FParts.List.Items.EndUpdate;
    FUpdating := False;
  end;
end;

function TAtlasEventFrame.FilterText: string;
begin
  Result := Trim(FParts.Filter.Text);
end;

function TAtlasEventFrame.EventFilter: string;
begin
  Result := '';
  if FParts.Event.ItemIndex > 0 then
  begin
    Result := FParts.Event.Items[FParts.Event.ItemIndex];
  end;
end;

function TAtlasEventFrame.OnlyFindings: Boolean;
begin
  Result := FParts.OnlyFindings.Checked;
end;

function TAtlasEventFrame.Group: TAtlasEventGroup;
begin
  case FParts.Group.ItemIndex of
    1:
      Result := TAtlasEventGroup.Event;
    2:
      Result := TAtlasEventGroup.Handler;
  else
    Result := TAtlasEventGroup.Component;
  end;
end;

end.
