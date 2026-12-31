/// <summary>Fenster „Atlas – Tastenkürzel“: Suchfeld, Filter und die Liste aller Belegungen mit Konflikten.</summary>
/// <remarks>
/// Fenster „Atlas – Tastenkürzel“ (#520), reine VCL: oben das Suchfeld (Taste
/// wie „Strg+Umschalt+P“ oder Text aus Befehl, Kategorie, Herkunft), „Nur
/// Konflikte“, „Auch Befehle ohne Taste“ (dazu die Palettenbefehle von Atlas
/// ohne Taste, #2938, und die Befehle der IDE ohne Taste, #3759) und die
/// Anzahl; darunter die Liste mit Taste, Befehl, Herkunft (IDE, Atlas, Erweiterung), Kontext (global, Editor, Designer,
/// Willkommensseite), „Selten per Tastatur“ (Zählung der Tastenkürzel-Tipps,
/// #600: „5× Maus, 0× Tastatur“) und Hinweis. Doppelt belegte Kürzel stehen rot, der
/// Hinweis sagt, welche Belegung gewinnt und warum. Unten „Als HTML
/// exportieren“ (OnExport; die IDE-Schicht schreibt die Datei und öffnet sie im
/// Browser), „Tastenkonflikte…“ (OnSettings), „Aktualisieren“ (OnRefresh),
/// „Zuweisen …“ (OnAssign mit der markierten Zeile, auch per Doppelklick; nur
/// für zuweisbare Zeilen, TAtlasKeyItem.Assignable: Atlas-Befehle, #2938, und
/// Befehle der IDE, #3759) und „Schließen“. Das Fenster ist nicht modal und schließt mit Esc; es zeigt, was
/// SetItems bekommt (ausgewertet mit TAtlasKeyMap.Analyze).
/// Grundlage ist TAtlasDialog: Fläche, Liste und Knöpfe zeichnet das IDE-Thema,
/// auch nach einem Themenwechsel; eigene Farbe hat nur die Schrift der
/// Konflikte (Fehlerfarbe aus TAtlasUiTheme). Die Spalte „Hinweis“ nimmt die
/// übrige Breite der Liste (TAtlasListView.FillColumn) und wächst mit dem
/// Fenster.</remarks>
unit Atlas.IDE.Base.Commands.Hosting.KeyMapForm;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Atlas.Text.TestSeam,
  Atlas.Plugin.Commands.KeyConflicts,
  Atlas.Plugin.Commands.KeyMap,
  Atlas.Vcl.Forms.Dialog,
  Atlas.Vcl.Controls.ListView;

type
  /// <summary>Zuweisen der Taste für eine Zeile (#2938).</summary>
  TAtlasKeyAssignEvent = reference to procedure(const AItem: TAtlasKeyItem);

  /// <summary>Grundlage des Fensters: Texte der Spalten und Hinweise sowie die Ereignisse der Knöpfe.</summary>
  TAtlasKeyMapForm = class(TAtlasDialog)
  private
    FOnExport: TProc;
    FOnSettings: TProc;
    FOnRefresh: TProc;
    FOnAssign: TAtlasKeyAssignEvent;
    FBottom: TPanel;
    FButtons: TAtlasButtonRow;
    FExportButton: TButton;
    FSettingsButton: TButton;
    FRefreshButton: TButton;
    FAssignButton: TButton;
    FCloseButton: TButton;
    /// <summary>Neuer Knopf ACaption in der Knopfleiste, der AOnClick auslöst.</summary>
    function AddButton(const ACaption: string; AOnClick: TNotifyEvent): TButton;
  protected
    /// <summary>Fuß mit den Knöpfen; „Zuweisen …“ ohne Ereignis und gesperrt (die Ableitung kennt die Auswahl).
    /// </summary>
    procedure CreateBottom;
    /// <summary>„Als HTML exportieren“: löst OnExport aus.</summary>
    procedure ExportClick(Sender: TObject);
    /// <summary>„Tastenkonflikte…“: löst OnSettings aus.</summary>
    procedure SettingsClick(Sender: TObject);
    /// <summary>„Aktualisieren“: löst OnRefresh aus.</summary>
    procedure RefreshClick(Sender: TObject);
    /// <summary>„Schließen“: schließt das Fenster.</summary>
    procedure CloseClick(Sender: TObject);
    /// <summary>Beim Schließen nur verstecken; die IDE-Schicht gibt das Fenster beim Entladen frei.</summary>
    procedure FormClose(Sender: TObject; var Action: TCloseAction);
  public
    /// <summary>Anzeigetext der Herkunft von AItem: Atlas, IDE oder Erweiterung.</summary>
    class function OriginText(const AItem: TAtlasKeyItem): string; static;
    /// <summary>Anzeigetext des Kontexts AContext, etwa Editor oder Designer.</summary>
    class function ContextText(AContext: TAtlasKeyContext): string; static;
    /// <summary>Anzeigetext des Grunds AReason für den Gewinner eines Konflikts.</summary>
    class function ReasonText(AReason: TAtlasKeyReason): string; static;
    /// <summary>Hinweis zur Belegung AItems[AIndex]: wer gewinnt und warum; ohne Konflikt „in Atlas zugewiesen“
    /// bei einer zusätzlichen Taste für einen Befehl der IDE (#3759), sonst ''.</summary>
    class function HintText(const AItems: TArray<TAtlasKeyItem>; AIndex: Integer): string; static;
    /// <summary>Spaltenköpfe: Taste, Befehl, Herkunft, Kontext, Selten per Tastatur, Hinweis.</summary>
    class function Headers: TArray<string>; static;
    /// <summary>Zellen der Belegung AItems[AIndex] in der Reihenfolge von Headers.</summary>
    class function Cells(const AItems: TArray<TAtlasKeyItem>; AIndex: Integer): TArray<string>; static;
    /// <summary>Spalte „Selten per Tastatur“ (#600): „5× Maus, 0× Tastatur“, sonst leer.</summary>
    class function RarelyText(const AItem: TAtlasKeyItem): string; static;
    /// <summary>Spalte „Taste“: der Text der Taste, ohne Taste „(keine)“ (#2938).</summary>
    class function KeyText(const AItem: TAtlasKeyItem): string; static;
    /// <summary>„812 Kürzel, 3 Konflikte“ bzw. „12 von 812 Kürzeln, 3 Konflikte“.</summary>
    class function SummaryText(AShown, ATotal, AConflicts: Integer): string; static;
    /// <summary>Knopf „Als HTML exportieren“ geklickt.</summary>
    property OnExport: TProc read FOnExport write FOnExport;
    /// <summary>Knopf „Tastenkonflikte…“ geklickt.</summary>
    property OnSettings: TProc read FOnSettings write FOnSettings;
    /// <summary>Knopf „Aktualisieren“ geklickt.</summary>
    property OnRefresh: TProc read FOnRefresh write FOnRefresh;
    /// <summary>Knopf „Zuweisen …“ für den gewählten Befehl geklickt.</summary>
    property OnAssign: TAtlasKeyAssignEvent read FOnAssign write FOnAssign;
    /// <summary>Knopf „Als HTML exportieren“ (für Tests).</summary>
    [TestSeam]
    property ExportButton: TButton read FExportButton;
    /// <summary>Knopf „Tastenkonflikte…“ (für Tests).</summary>
    [TestSeam]
    property SettingsButton: TButton read FSettingsButton;
    /// <summary>Knopf „Aktualisieren“ (für Tests).</summary>
    [TestSeam]
    property RefreshButton: TButton read FRefreshButton;
    /// <summary>Knopf „Zuweisen …“ (für Tests).</summary>
    [TestSeam]
    property AssignButton: TButton read FAssignButton;
    /// <summary>Knopf „Schließen“ (für Tests).</summary>
    [TestSeam]
    property CloseButton: TButton read FCloseButton;
  end;

  TAtlasKeyMapWindow = class(TAtlasKeyMapForm)
  public const
    /// <summary>Innenbreite und -höhe beim Öffnen, logische Pixel.</summary>
    cWidth = 1150;
    cHeight = 560;
    /// <summary>Mindestbreite der Spalte „Hinweis“, logische Pixel.</summary>
    cHintMinWidth = 240;
  private
    FItems: TArray<TAtlasKeyItem>;
    FKeyed: TArray<TAtlasKeyItem>;
    FKeyless: TArray<TAtlasKeyItem>;
    FShown: TArray<Integer>;
    FTop: TPanel;
    FSearch: TEdit;
    FOnlyConflicts: TCheckBox;
    FWithoutKey: TCheckBox;
    FSummary: TLabel;
    FList: TAtlasListView;
    /// <summary>Filtert die Belegungen nach Suchtext, „Nur Konflikte“ und „Auch Befehle ohne Taste“ und zeigt
    /// sie.</summary>
    procedure ApplyFilter;
    /// <summary>„Zuweisen …“: reicht den gewählten Eintrag an OnAssign, wenn er eine Taste bekommen kann.</summary>
    procedure AssignClick(Sender: TObject);
    /// <summary>„Zuweisen …“ nur für eine zuweisbare markierte Zeile.</summary>
    procedure ListSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    /// <summary>Suchtext geändert: filtert neu.</summary>
    procedure SearchChange(Sender: TObject);
    /// <summary>„Nur Konflikte“ umgeschaltet: filtert neu.</summary>
    procedure OnlyConflictsClick(Sender: TObject);
    /// <summary>Liefert der virtuellen Liste die Spalten der Zeile Item.</summary>
    procedure ListData(Sender: TObject; Item: TListItem);
    /// <summary>Zeichnet eine Zeile in den Farben des Themas; doppelt belegte Kürzel in der Fehlerfarbe.</summary>
    procedure ListCustomDrawItem(Sender: TCustomListView; Item: TListItem; State: TCustomDrawState;
      var DefaultDraw: Boolean);
    /// <summary>Klick auf den Spaltenkopf (#3878): FShown nach der Spalte sortieren.</summary>
    procedure ListSortRequest(Sender: TObject; AColumn: Integer; ADescending: Boolean);
    /// <summary>FShown nach der Sortierung der Liste ordnen; Gleichstand in der Reihenfolge der Kürzel.</summary>
    procedure SortShown;
    /// <summary>Kopf mit Suchfeld, „Nur Konflikte“ und Anzahl.</summary>
    procedure CreateTop;
    /// <summary>Liste mit den Spalten aus Headers.</summary>
    procedure CreateList;
  protected
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    /// <summary>Nach dem Anwenden des Themas (das Fenster ist neu erzeugt): Zeilenzahl der virtuellen Liste und
    /// Breite der Spalte „Hinweis“ neu setzen.</summary>
    procedure DoShow; override;
    procedure ThemeChanged; override;
  public
    /// <summary>Fenster mit Suchfeld, Filtern, Liste und Knöpfen; ohne Einträge.</summary>
    constructor CreateKeyMap(AOwner: TComponent);
    /// <summary>Druckbare HTML-Seite der gezeigten Zeilen; ACreated ist der Zeitpunkt als Text.</summary>
    function ExportHtml(const ACreated: string): string;
    /// <summary>Belegungen setzen (auch bei offenem Fenster); Suche und Filter bleiben.</summary>
    procedure SetItems(const AItems: TArray<TAtlasKeyItem>); overload;
    /// <summary>Wie SetItems, dazu die Palettenbefehle ohne Taste (#2938), gezeigt mit „Auch Befehle ohne
    /// Taste“.</summary>
    procedure SetItems(const AItems, AKeyless: TArray<TAtlasKeyItem>); overload;
    /// <summary>Markierte Zeile; False ohne.</summary>
    function SelectedItem(out AItem: TAtlasKeyItem): Boolean;
    /// <summary>Suchtext setzen, z. B. für einen Einstieg mit Taste (#600, #766).</summary>
    procedure SetQuery(const AText: string);
    /// <summary>Alle Belegungen hinter dem Filter, ohne Taste hinten.</summary>
    property Items: TArray<TAtlasKeyItem> read FItems;
    /// <summary>Indizes in Items der gezeigten Zeilen, in Reihenfolge der Liste.</summary>
    property Shown: TArray<Integer> read FShown;
    /// <summary>Liste der gezeigten Belegungen (für Tests).</summary>
    [TestSeam]
    property List: TAtlasListView read FList;
    /// <summary>Suchfeld (für Tests).</summary>
    [TestSeam]
    property SearchEdit: TEdit read FSearch;
    /// <summary>Kästchen „Nur Konflikte“ (für Tests).</summary>
    [TestSeam]
    property OnlyConflictsBox: TCheckBox read FOnlyConflicts;
    /// <summary>Kästchen „Auch Befehle ohne Taste“ (für Tests).</summary>
    [TestSeam]
    property WithoutKeyBox: TCheckBox read FWithoutKey;
    /// <summary>Anzeige der Anzahl (für Tests).</summary>
    [TestSeam]
    property SummaryLabel: TLabel read FSummary;
  end;

implementation

uses
  Atlas.Vcl.Controls.FilterBar,
  Atlas.Vcl.Controls.ListView.Sort,
  Winapi.Windows,
  System.Math,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Theme.Service,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Base.Commands.Hosting.Texts;

const
  /// <summary>Breiten der Spalten Taste bis „Selten per Tastatur“, logische Pixel; „Hinweis“ füllt den Rest.</summary>
  cColumnWidths: array[0..4] of Integer = (140, 260, 90, 120, 140);
  // Maße des Fensters in logischen Pixeln (96 dpi), skaliert mit ScaleValue.
  /// <summary>Kleinste Innenbreite und -höhe.</summary>
  cMinWidth = 640;
  cMinHeight = 320;
  /// <summary>Rand links und rechts, Abstand zwischen Elementen nebeneinander.</summary>
  cEdge = 12;
  cGap = 8;
  /// <summary>Kopf: Höhe, Oberkante und Größe von Suchfeld und „Nur Konflikte“, Breite der Anzahl.</summary>
  cTopHeight = 40;
  cSearchTop = 9;
  cSearchWidth = 360;
  cSearchHeight = 23;
  cConflictsLeft = cEdge + cSearchWidth + 2 * cGap;
  cConflictsTop = 11;
  cConflictsWidth = 180;
  cConflictsHeight = 19;
  cWithoutKeyLeft = cConflictsLeft + cConflictsWidth + cGap;
  cWithoutKeyWidth = 220;
  cSummaryWidth = 300;
  /// <summary>Fuß: Höhe und Abstand der Knöpfe oben und unten.</summary>
  cBottomHeight = 44;
  cButtonTop = 9;

/// <summary>Zelle AColumn der Belegung AItems[AIndex]; '' außerhalb.</summary>
function CellOf(const AItems: TArray<TAtlasKeyItem>; AIndex, AColumn: Integer): string;
var
  mCells: TArray<string>;
begin
  Result := '';
  mCells := TAtlasKeyMapForm.Cells(AItems, AIndex);
  if (AColumn >= 0) and (AColumn <= High(mCells)) then
  begin
    Result := mCells[AColumn];
  end;
end;

{ TAtlasKeyMapForm, TAtlasKeyMapWindow }

{ TAtlasKeyMapWindow }

constructor TAtlasKeyMapWindow.CreateKeyMap(AOwner: TComponent);
begin
  inherited CreateDialog(AOwner, TAtlasCommandsStrings.Text(TAtlasCommandsTextId.KeyMapTitle), cWidth);
  BorderStyle := bsSizeable;
  BorderIcons := [biSystemMenu, biMaximize];
  KeyPreview := True;
  ClientHeight := ScaleValue(cHeight);
  Constraints.MinWidth := ScaleValue(cMinWidth);
  Constraints.MinHeight := ScaleValue(cMinHeight);
  OnClose := FormClose;
  CreateTop;
  CreateBottom;
  FAssignButton.OnClick := AssignClick;
  CreateList;
  ApplyFilter;
end;

procedure TAtlasKeyMapWindow.KeyDown(var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_ESCAPE) and (Shift = []) then
  begin
    Key := 0;
    Close;
    Exit;
  end;
  inherited;
end;

procedure TAtlasKeyMapWindow.DoShow;
begin
  inherited;
  ApplyFilter;
end;

procedure TAtlasKeyMapWindow.ThemeChanged;
begin
  inherited;
  ApplyFilter;
end;

procedure TAtlasKeyMapWindow.ApplyFilter;
begin
  // Ohne Taste hinten: Die Indizes der Gewinner (Winner) aus Analyze bleiben gültig.
  FItems := FKeyed;
  if FWithoutKey.Checked then
  begin
    FItems := FKeyed + FKeyless;
  end;
  FShown := TAtlasKeyMap.Filter(FItems, FSearch.Text, FOnlyConflicts.Checked);
  SortShown;
  FList.Items.Count := Length(FShown);
  FList.FitColumns;
  FList.Invalidate;
  FSummary.Caption := SummaryText(Length(FShown), Length(FItems), TAtlasKeyMap.ConflictCount(FItems));
  ListSelectItem(nil, nil, False);
end;

function TAtlasKeyMapWindow.SelectedItem(out AItem: TAtlasKeyItem): Boolean;
var
  mRow: Integer;
begin
  AItem := Default(TAtlasKeyItem);
  mRow := -1;
  if FList.Selected <> nil then
  begin
    mRow := FList.Selected.Index;
  end;
  Result := (mRow >= 0) and (mRow <= High(FShown));
  if Result then
  begin
    AItem := FItems[FShown[mRow]];
  end;
end;

procedure TAtlasKeyMapWindow.ListSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
var
  mItem: TAtlasKeyItem;
begin
  // Die Liste entsteht nach den Knöpfen.
  if (FAssignButton = nil) or (FList = nil) then
  begin
    Exit;
  end;
  FAssignButton.Enabled := SelectedItem(mItem) and mItem.Assignable;
end;

procedure TAtlasKeyMapWindow.AssignClick(Sender: TObject);
var
  mItem: TAtlasKeyItem;
begin
  if SelectedItem(mItem) and mItem.Assignable and Assigned(OnAssign) then
  begin
    OnAssign(mItem);
  end;
end;

procedure TAtlasKeyMapWindow.SearchChange(Sender: TObject);
begin
  ApplyFilter;
end;

{ TAtlasKeyMapForm }

procedure TAtlasKeyMapForm.ExportClick(Sender: TObject);
begin
  if Assigned(FOnExport) then
  begin
    FOnExport();
  end;
end;

procedure TAtlasKeyMapForm.SettingsClick(Sender: TObject);
begin
  if Assigned(FOnSettings) then
  begin
    FOnSettings();
  end;
end;

procedure TAtlasKeyMapForm.RefreshClick(Sender: TObject);
begin
  if Assigned(FOnRefresh) then
  begin
    FOnRefresh();
  end;
end;

procedure TAtlasKeyMapForm.CloseClick(Sender: TObject);
begin
  Close;
end;

procedure TAtlasKeyMapForm.FormClose(Sender: TObject; var Action: TCloseAction);
begin
  // Nur verstecken: Die IDE-Schicht hält das Fenster und gibt es beim Entladen frei.
  Action := caHide;
end;

class function TAtlasKeyMapForm.OriginText(const AItem: TAtlasKeyItem): string;
begin
  case AItem.Origin of
    TAtlasKeyOrigin.Atlas:
      Result := TAtlasCommandsStrings.Text(TAtlasCommandsTextId.KeyMapOriginAtlas);
    TAtlasKeyOrigin.Plugin:
      Result := TAtlasCommandsStrings.Fmt(TAtlasCommandsTextId.KeyMapOriginPlugin, [AItem.OriginName]);
  else
    Result := TAtlasCommandsStrings.Text(TAtlasCommandsTextId.KeyMapOriginIde);
  end;
end;

class function TAtlasKeyMapForm.ContextText(AContext: TAtlasKeyContext): string;
begin
  case AContext of
    TAtlasKeyContext.Editor:
      Result := TAtlasCommandsStrings.Text(TAtlasCommandsTextId.KeyMapContextEditor);
    TAtlasKeyContext.Designer:
      Result := TAtlasCommandsStrings.Text(TAtlasCommandsTextId.KeyMapContextDesigner);
    TAtlasKeyContext.WelcomePage:
      Result := TAtlasCommandsStrings.Text(TAtlasCommandsTextId.KeyMapContextWelcome);
    TAtlasKeyContext.SearchBar:
      Result := TAtlasCommandsStrings.Text(TAtlasCommandsTextId.KeyMapContextSearchBar);
  else
    Result := TAtlasCommandsStrings.Text(TAtlasCommandsTextId.KeyMapContextGlobal);
  end;
end;

class function TAtlasKeyMapForm.ReasonText(AReason: TAtlasKeyReason): string;
begin
  case AReason of
    TAtlasKeyReason.AtlasPriority:
      Result := TAtlasCommandsStrings.Text(TAtlasCommandsTextId.KeyMapReasonAtlasPriority);
    TAtlasKeyReason.AtlasYields:
      Result := TAtlasCommandsStrings.Text(TAtlasCommandsTextId.KeyMapReasonAtlasYields);
    TAtlasKeyReason.EditorBinding:
      Result := TAtlasCommandsStrings.Text(TAtlasCommandsTextId.KeyMapReasonEditorBinding);
    TAtlasKeyReason.LastBinding:
      Result := TAtlasCommandsStrings.Text(TAtlasCommandsTextId.KeyMapReasonLastBinding);
    TAtlasKeyReason.FirstAction:
      Result := TAtlasCommandsStrings.Text(TAtlasCommandsTextId.KeyMapReasonFirstAction);
    TAtlasKeyReason.OwnWindow:
      Result := TAtlasCommandsStrings.Text(TAtlasCommandsTextId.KeyMapReasonOwnWindow);
    TAtlasKeyReason.NoneActive:
      Result := TAtlasCommandsStrings.Text(TAtlasCommandsTextId.KeyMapNoneActive);
  else
    Result := '';
  end;
end;

procedure TAtlasKeyMapWindow.OnlyConflictsClick(Sender: TObject);
begin
  ApplyFilter;
end;

procedure TAtlasKeyMapWindow.ListData(Sender: TObject; Item: TListItem);
var
  mValues: TArray<string>;
  mIndex: Integer;
begin
  if (Item.Index < 0) or (Item.Index > High(FShown)) then
  begin
    Exit;
  end;
  mValues := Cells(FItems, FShown[Item.Index]);
  Item.Caption := mValues[0];
  for mIndex := 1 to High(mValues) do
  begin
    Item.SubItems.Add(mValues[mIndex]);
  end;
end;

procedure TAtlasKeyMapWindow.SortShown;
var
  mColumn: Integer;
  mDescending: Boolean;
  mItems: TArray<TAtlasKeyItem>;
begin
  mColumn := FList.SortColumn;
  if mColumn < 0 then
  begin
    Exit;
  end;
  mDescending := FList.SortDescending;
  mItems := FItems;
  TArray.Sort<Integer>(FShown, TComparer<Integer>.Construct(
    function(const ALeft, ARight: Integer): Integer
    begin
      Result := TAtlasListSort.CompareCellTexts(CellOf(mItems, ALeft, mColumn), CellOf(mItems, ARight, mColumn));
      if mDescending then
      begin
        Result := -Result;
      end;
      if Result = 0 then
      begin
        // TArray.Sort ist nicht stabil.
        Result := CompareValue(ALeft, ARight);
      end;
    end));
end;

procedure TAtlasKeyMapWindow.ListSortRequest(Sender: TObject; AColumn: Integer; ADescending: Boolean);
var
  mSelected, mIndex, mShown: Integer;
begin
  // Gewählten Eintrag merken und nach dem Sortieren wieder wählen (#3878).
  mSelected := -1;
  if (FList.ItemIndex >= 0) and (FList.ItemIndex <= High(FShown)) then
  begin
    mSelected := FShown[FList.ItemIndex];
  end;
  SortShown;
  mShown := -1;
  for mIndex := 0 to High(FShown) do
  begin
    if FShown[mIndex] = mSelected then
    begin
      mShown := mIndex;
    end;
  end;
  FList.SelectShownIndex(mShown);
  ListSelectItem(nil, nil, False);
end;

procedure TAtlasKeyMapWindow.ListCustomDrawItem(Sender: TCustomListView; Item: TListItem;
  State: TCustomDrawState; var DefaultDraw: Boolean);
begin
  DefaultDraw := True;
  if (Item.Index < 0) or (Item.Index > High(FShown)) then
  begin
    Exit;
  end;
  // Hintergrund und Schrift in den Farben des Themas; gewählt laut Item.Selected (nicht cdsSelected, das in der IDE
  // bei jeder Zeile gesetzt ist: helle Schrift auf weißer Fläche).
  TAtlasUiTheme.RowColors(Sender.Canvas, FList, Item.Selected, False);
  // Doppelt belegte Kürzel in der Fehlerfarbe der Fensterfläche (#520); ausgewählt in der Farbe der Auswahl.
  if FItems[FShown[Item.Index]].Conflict and not Item.Selected then
  begin
    Sender.Canvas.Font.Color := TAtlasUiTheme.TextColor(TAtlasSignalKind.Error);
  end;
end;

function TAtlasKeyMapForm.AddButton(const ACaption: string; AOnClick: TNotifyEvent): TButton;
begin
  Result := FButtons.AddButton(ACaption);
  Result.OnClick := AOnClick;
end;

procedure TAtlasKeyMapWindow.CreateTop;
var
  mSearchBar: TAtlasFilterBar;
begin
  FTop := TPanel.Create(Self);
  FTop.Height := ScaleValue(cTopHeight);
  FTop.Align := alTop;
  FTop.Parent := Self;
  FTop.BevelOuter := bvNone;
  // Filterleiste: Esc schließt weiter das Fenster, Enter geht an das Fenster.
  mSearchBar := TAtlasFilterBar.Create(Self);
  mSearchBar.Parent := FTop;
  mSearchBar.SetBounds(ScaleValue(cEdge), ScaleValue(cSearchTop), ScaleValue(cSearchWidth), ScaleValue(cSearchHeight));
  mSearchBar.Delay := 0;
  mSearchBar.PassEnter := True;
  mSearchBar.EscMode := TAtlasFilterEsc.PassThrough;
  mSearchBar.OnFilter := SearchChange;
  FSearch := mSearchBar.Edit;
  FSearch.AlignWithMargins := False;
  FSearch.TextHint := TAtlasCommandsStrings.Text(TAtlasCommandsTextId.KeyMapSearchHint);
  FOnlyConflicts := TCheckBox.Create(Self);
  FOnlyConflicts.Parent := FTop;
  FOnlyConflicts.SetBounds(ScaleValue(cConflictsLeft), ScaleValue(cConflictsTop), ScaleValue(cConflictsWidth),
    ScaleValue(cConflictsHeight));
  FOnlyConflicts.Caption := TAtlasCommandsStrings.Text(TAtlasCommandsTextId.KeyMapOnlyConflicts);
  FOnlyConflicts.OnClick := OnlyConflictsClick;
  FWithoutKey := TCheckBox.Create(Self);
  FWithoutKey.Parent := FTop;
  FWithoutKey.SetBounds(ScaleValue(cWithoutKeyLeft), ScaleValue(cConflictsTop), ScaleValue(cWithoutKeyWidth),
    ScaleValue(cConflictsHeight));
  FWithoutKey.Caption := TAtlasCommandsStrings.Text(TAtlasCommandsTextId.KeyMapWithoutKey);
  FWithoutKey.OnClick := OnlyConflictsClick;
  FSummary := TLabel.Create(Self);
  FSummary.Parent := FTop;
  // Rechts im Kopf, mit dem Fenster mitwachsend (alRight statt Anker: die Breite steht erst nach dem Anzeigen fest).
  FSummary.AutoSize := False;
  FSummary.Align := alRight;
  FSummary.AlignWithMargins := True;
  FSummary.Margins.SetBounds(ScaleValue(cGap), 0, ScaleValue(cEdge), 0);
  FSummary.Width := ScaleValue(cSummaryWidth);
  FSummary.Alignment := taRightJustify;
  FSummary.Layout := tlCenter;
end;

procedure TAtlasKeyMapForm.CreateBottom;
begin
  FBottom := TPanel.Create(Self);
  FBottom.Height := ScaleValue(cBottomHeight);
  FBottom.Align := alBottom;
  FBottom.Parent := Self;
  FBottom.BevelOuter := bvNone;
  FCloseButton := TButton.Create(Self);
  FCloseButton.Parent := FBottom;
  FCloseButton.Caption := TAtlasCommandsStrings.Text(TAtlasCommandsTextId.KeyMapClose);
  FCloseButton.OnClick := CloseClick;
  FCloseButton.Align := alRight;
  FCloseButton.AlignWithMargins := True;
  FCloseButton.Margins.SetBounds(ScaleValue(cGap), ScaleValue(cButtonTop), ScaleValue(cEdge), ScaleValue(cButtonTop));
  FCloseButton.Cancel := True;
  // Knöpfe links in der Knopfleiste der Atlas-Dialoge: Breite nach dem Text (auch englisch).
  FButtons := TAtlasButtonRow.Create(Self);
  FButtons.Parent := FBottom;
  FButtons.AutoSize := False;
  FButtons.Align := alClient;
  FButtons.Margins.SetBounds(ScaleValue(cEdge), ScaleValue(cButtonTop), 0, 0);
  FCloseButton.Width := FButtons.ButtonWidth(FCloseButton.Caption);
  FExportButton := AddButton(TAtlasCommandsStrings.Text(TAtlasCommandsTextId.KeyMapExport), ExportClick);
  FSettingsButton := AddButton(TAtlasCommandsStrings.Text(TAtlasCommandsTextId.KeyMapConflictsButton), SettingsClick);
  FRefreshButton := AddButton(TAtlasCommandsStrings.Text(TAtlasCommandsTextId.KeyMapRefresh), RefreshClick);
  FAssignButton := AddButton(TAtlasCommandsStrings.Text(TAtlasCommandsTextId.KeyMapAssign), nil);
  FAssignButton.Hint := TAtlasCommandsStrings.Text(TAtlasCommandsTextId.KeyMapNotAssignable);
  FAssignButton.ShowHint := True;
  FAssignButton.Enabled := False;
end;

procedure TAtlasKeyMapWindow.CreateList;
var
  mHeaders: TArray<string>;
  mIndex: Integer;
begin
  FList := TAtlasListView.Create(Self);
  FList.Parent := Self;
  FList.Align := alClient;
  FList.AlignWithMargins := True;
  FList.Margins.SetBounds(ScaleValue(cEdge), 0, ScaleValue(cEdge), 0);
  FList.OwnerData := True;
  FList.ReadOnly := True;
  FList.RowSelect := True;
  FList.HideSelection := False;
  FList.OnData := ListData;
  FList.Sortable := True;
  FList.OnSortRequest := ListSortRequest;
  FList.OnCustomDrawItem := ListCustomDrawItem;
  FList.OnSelectItem := ListSelectItem;
  FList.OnDblClick := AssignClick;
  mHeaders := Headers;
  for mIndex := 0 to High(mHeaders) do
  begin
    if mIndex <= High(cColumnWidths) then
    begin
      FList.AddColumn(mHeaders[mIndex], cColumnWidths[mIndex]);
    end
    else
    begin
      FList.AddColumn(mHeaders[mIndex], cHintMinWidth);
    end;
  end;
  // „Hinweis“ (letzte Spalte) nimmt die übrige Breite, statt rechts abgeschnitten zu werden.
  FList.FillColumn(High(mHeaders), cHintMinWidth);
end;

function TAtlasKeyMapWindow.ExportHtml(const ACreated: string): string;
var
  mRows: TArray<TAtlasKeyHtmlRow>;
  mIndex: Integer;
  mSubtitle: string;
begin
  mRows := nil;
  for mIndex in FShown do
  begin
    mRows := mRows + [TAtlasKeyHtmlRow.Create(Cells(FItems, mIndex), FItems[mIndex].Conflict)];
  end;
  mSubtitle := TAtlasCommandsStrings.Fmt(TAtlasCommandsTextId.KeyMapCreated, [ACreated,
    SummaryText(Length(FShown), Length(FItems), TAtlasKeyMap.ConflictCount(FItems))]);
  if Trim(FSearch.Text) <> '' then
  begin
    mSubtitle := mSubtitle + ' · ' + TAtlasCommandsStrings.Fmt(TAtlasCommandsTextId.KeyMapFilter, [Trim(FSearch.Text)]);
  end;
  if TAtlasStrings.Language = TAtlasLanguage.German then
  begin
    Result := TAtlasKeyMap.Html('de', TAtlasCommandsStrings.Text(TAtlasCommandsTextId.KeyMapTitle), mSubtitle,
      TAtlasCommandsStrings.Text(TAtlasCommandsTextId.KeyMapPrint), Headers, mRows);
  end
  else
  begin
    Result := TAtlasKeyMap.Html('en', TAtlasCommandsStrings.Text(TAtlasCommandsTextId.KeyMapTitle), mSubtitle,
      TAtlasCommandsStrings.Text(TAtlasCommandsTextId.KeyMapPrint), Headers, mRows);
  end;
end;

procedure TAtlasKeyMapWindow.SetItems(const AItems: TArray<TAtlasKeyItem>);
begin
  SetItems(AItems, nil);
end;

procedure TAtlasKeyMapWindow.SetItems(const AItems, AKeyless: TArray<TAtlasKeyItem>);
begin
  FKeyed := AItems;
  FKeyless := AKeyless;
  ApplyFilter;
end;

class function TAtlasKeyMapForm.HintText(const AItems: TArray<TAtlasKeyItem>; AIndex: Integer): string;
var
  mItem: TAtlasKeyItem;
begin
  Result := '';
  if (AIndex < 0) or (AIndex > High(AItems)) then
  begin
    Exit;
  end;
  mItem := AItems[AIndex];
  if not mItem.Conflict then
  begin
    if mItem.Custom and (mItem.IdeCommand <> '') then
    begin
      Result := TAtlasCommandsStrings.Text(TAtlasCommandsTextId.KeyMapAssignedInAtlas);
    end;
  end
  else if mItem.Winner < 0 then
  begin
    Result := ReasonText(TAtlasKeyReason.NoneActive);
  end
  else if mItem.Wins then
  begin
    Result := TAtlasCommandsStrings.Fmt(TAtlasCommandsTextId.KeyMapWins, [ReasonText(mItem.Reason)]);
  end
  else
  begin
    Result := TAtlasCommandsStrings.Fmt(TAtlasCommandsTextId.KeyMapLoses, [AItems[mItem.Winner].Command,
      OriginText(AItems[mItem.Winner]), ReasonText(mItem.Reason)]);
  end;
end;

class function TAtlasKeyMapForm.Headers: TArray<string>;
begin
  Result := [TAtlasCommandsStrings.Text(TAtlasCommandsTextId.KeyMapColumnKey),
    TAtlasCommandsStrings.Text(TAtlasCommandsTextId.KeyMapColumnCommand),
    TAtlasCommandsStrings.Text(TAtlasCommandsTextId.KeyMapColumnOrigin),
    TAtlasCommandsStrings.Text(TAtlasCommandsTextId.KeyMapColumnContext),
    TAtlasCommandsStrings.Text(TAtlasCommandsTextId.KeyMapColumnRarely),
    TAtlasCommandsStrings.Text(TAtlasCommandsTextId.KeyMapColumnHint)];
end;

class function TAtlasKeyMapForm.Cells(const AItems: TArray<TAtlasKeyItem>; AIndex: Integer): TArray<string>;
begin
  Result := [KeyText(AItems[AIndex]), AItems[AIndex].Command, OriginText(AItems[AIndex]),
    ContextText(AItems[AIndex].Context), RarelyText(AItems[AIndex]), HintText(AItems, AIndex)];
end;

class function TAtlasKeyMapForm.KeyText(const AItem: TAtlasKeyItem): string;
begin
  Result := AItem.KeyText;
  if AItem.ShortCut = 0 then
  begin
    Result := TAtlasCommandsStrings.Text(TAtlasCommandsTextId.KeyMapNoKey);
  end;
end;

class function TAtlasKeyMapForm.RarelyText(const AItem: TAtlasKeyItem): string;
begin
  // Aus der Zählung der Tastenkürzel-Tipps (#600); leer, solange der Befehl selten genutzt oder nicht gezählt ist.
  if AItem.RarelyByKeyboard then
  begin
    Result := TAtlasCommandsStrings.Fmt(TAtlasCommandsTextId.KeyMapRarely, [AItem.MouseUses, AItem.KeyUses]);
  end
  else
  begin
    Result := '';
  end;
end;

class function TAtlasKeyMapForm.SummaryText(AShown, ATotal, AConflicts: Integer): string;
begin
  if AShown = ATotal then
  begin
    Result := TAtlasCommandsStrings.Fmt(TAtlasCommandsTextId.KeyMapSummary, [ATotal, AConflicts]);
  end
  else
  begin
    Result := TAtlasCommandsStrings.Fmt(TAtlasCommandsTextId.KeyMapSummaryFiltered, [AShown, ATotal, AConflicts]);
  end;
end;

procedure TAtlasKeyMapWindow.SetQuery(const AText: string);
begin
  FSearch.Text := AText;
  ApplyFilter;
end;

end.
