/// <summary>Designer-Leiste in der IDE über dem Formular-Designer.</summary>
/// <remarks>
/// Designer-Leiste (#1442) in der IDE:
/// - Zeigt ein Editorfenster den Formular-Designer, steht über ihm eine
///   Symbolleiste (TAtlasDesignerBar) an Stelle von Brotkrumen und
///   Editorleiste; zurück im Code ist es umgekehrt. Ein- und ausgeblendet wird
///   über den Leisten-Host (ShowIn, TAtlasIdeDesignerView), angelegt je
///   Editorfenster wie die übrigen Leisten (#1248).
/// - Komponenten suchen: Fenster TAtlasComponentSearchWindow über die
///   Komponenten des Formulars im Designer, groß oder klein
///   (editor.designerBar.searchStyle). Taste editor.designerBar.searchKey
///   (Vorgabe Alt+^) nur, solange der Designer den Fokus hat: Tastaturbindungen
///   der IDE wirken nur im Code-Editor, darum über TAtlasKeyHook, angemeldet nur
///   solange ein Designer gezeigt wird. Die Liste enthält auch die
///   Komponenten eingebetteter Frames; Enter zeigt die Wahl über
///   TAtlasIdeShowComponent (verdeckte Registerseiten werden aktiv),
///   Strg+Enter fügt sie der Auswahl hinzu (#539).
/// - Nichtvisuelle: führt die Aktion der IDE hinter Strg+H aus und zeigt ihren
///   Zustand (gedrückt = ausgeblendet). Atlas blendet nichts selbst aus.
/// - Elternelement auswählen: Parent der ersten Auswahl, auf dem Formular das
///   Formular selbst.
/// - Tab-Reihenfolge (#603): Marken mit der TabOrder über den
///   Steuerelementen, Menü mit „Reihenfolge klicken“, „Nach Lesereihenfolge
///   sortieren“ und Rückgängig (TAtlasIdeDesignerTabOrder).
/// - Ausrichten (experimentell, editor.designerBar.align): Menü am Pfeil,
///   Klick auf das Symbol wiederholt den letzten Befehl (TAtlasDesignerAlign).
/// - Gleiche auswählen (#738, designer.selectSimilar): Menü mit Trefferzahlen
///   (TAtlasIdeDesignerSelect); Pfeil und Symbol öffnen es. Darin die
///   Auswahlsätze (#739, designer.selectionSets) samt ihren Tasten; dazu die
///   räumliche Navigation mit Alt+Pfeil (#745, designer.spatialNavigation)
///   und das Menü „Anordnen“ (#730 ff.), alles über TAtlasIdeDesignerCommands.
/// - Werkzeuge mit eigenem Knopf (#734 ff.), ebenfalls über
///   TAtlasIdeDesignerCommands: Symbol schaltet, Pfeil öffnet das Menü.
/// - Andockbare Fenster der Leiste (Atlas-Struktur, Ereignis-Karte) öffnet
///   Present auch aus dem Hauptmenü; ohne laufende Leiste fehlen die Einträge.
/// - Eigene Sicherung TAtlasFeature.DesignerBar. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.Bar;

interface

uses
  System.SysUtils,
  Atlas.Plugin.ActivityBar.Contract,
  Atlas.IDE.Designer.Forms.Hosting.Context,
  Atlas.IDE.Designer.Forms.Hosting.Commands,
  Atlas.ToolsApi.EditorBars.Host;

type
  TAtlasIdeDesignerBar = class
  public type
    THooks = record
      /// <summary>Zeile in der Meldungsansicht.</summary>
      Message: TProc<string>;
      /// <summary>Geltender Takt der Leiste in ms, nach Hängern länger (#4009).</summary>
      TickMs: TFunc<Integer>;
      /// <summary>Legt die Werkzeuge und Fenster der Leiste an; gehört danach der Leiste.</summary>
      NewCommands: TFunc<TProc<string>, TAtlasIdeDesignerCommands>;
    end;
  private
    /// <summary>Leisten, Takt und Fenster (TDesignerBarState).</summary>
    FState: TAtlasEditorBarState;
  public
    /// <summary>Legt die Leisten mit den Diensten AHooks an und startet den Takt.</summary>
    constructor Create(AContext: TAtlasDesignerContext; const AHooks: THooks);
    destructor Destroy; override;
    /// <summary>Übernimmt geänderte Einstellungen in die Leisten.</summary>
    procedure ApplySettings;
    /// <summary>Übernimmt das IDE-Thema in die Leisten.</summary>
    procedure ThemeChanged;
    /// <summary>Andockbares Fenster AId der Leiste (Atlas-Struktur, Ereignis-Karte) aus dem Hauptmenü öffnen oder
    /// nach vorn holen; False ohne solches Fenster.</summary>
    function Present(const AId: string): Boolean;
    /// <summary>Andockbares Fenster AId der Leiste zu sehen (Aktivitätsleiste, #3055)?</summary>
    function ViewShown(const AId: string): Boolean;
    /// <summary>Andockbares Fenster AId der Leiste schließen.</summary>
    procedure HideView(const AId: string);
    /// <summary>Andockbares Fenster AId der Leiste auf der Seite ASide andocken.</summary>
    procedure DockView(const AId: string; ASide: TAtlasActivitySide);
  end;

implementation

uses
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.ExtCtrls,
  Vcl.Menus,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Designer.Forms.Contract.Components,
  Atlas.Plugin.Toolbar.Icons,
  Atlas.IDE.Designer.Forms.Hosting.Settings,
  Atlas.IDE.Designer.Forms.Hosting.Texts,
  Atlas.IDE.Designer.Forms.Hosting.BarView,
  Atlas.IDE.Designer.Forms.Hosting.LifeMark,
  Atlas.IDE.Designer.Forms.Hosting.Search,
  Atlas.IDE.Designer.Forms.Hosting.Access,
  Atlas.IDE.Designer.Forms.Hosting.Views,
  Atlas.IDE.Designer.Forms.Hosting.NonVisualAction,
  Atlas.IDE.Designer.Forms.Hosting.OpenWatch,
  Atlas.IDE.Designer.Forms.Hosting.SearchItems,
  Atlas.IDE.Designer.Forms.Hosting.BarActions,
  Atlas.IDE.Designer.Forms.Hosting.TabOrder,
  Atlas.ToolsApi.Theme.Style,
  Atlas.ToolsApi.Keys.Hook,
  Atlas.Plugin.Settings.Access;

const
  cKeyPriority = 50;
  cIdSearch = 'search';
  cIdNonVisual = 'nonVisual';
  cIdParent = 'parent';
  cIdAlign = 'align';

type
  TDesignerBarState = class;

  /// <summary>Taste für „Komponenten suchen“, solange der Designer den Fokus hat.</summary>
  TSearchKeyClient = class(TAtlasKeyClient)
  private
    FOwner: TDesignerBarState;
  protected
    function WantsKey(AKey: Word; AShift: TShiftState): Boolean; override;
    procedure HandleKey(AKey: Word; AShift: TShiftState); override;
  public
    /// <summary>Taste, die das Suchfenster von AOwner öffnet; AOwner lebt länger als sie.</summary>
    constructor Create(AOwner: TDesignerBarState);
  end;

  TDesignerBarState = class(TAtlasEditorBarState)
  private
    FContext: TAtlasDesignerContext;
    FHooks: TAtlasIdeDesignerBar.THooks;
    /// <summary>Beendet bei der Freigabe, was noch eingereiht ist oder am Suchfenster hängt.</summary>
    FLife: IAtlasLifeMark;
    FTimer: TTimer;
    /// <summary>Offene Formular-Designer: ohne Designer ruht der Takt.</summary>
    FOpen: TAtlasDesignerOpenWatch;
    FHost: TAtlasEditorBarHost;
    FKeyClient: TSearchKeyClient;
    FSearch: TAtlasComponentSearchWindow;
    /// <summary>Wahl im Suchfenster bis zum Ende der Sitzung: Kind, Fields, Grouping, Preview, Bounds.</summary>
    FSearchChoice: TAtlasComponentSearchOptions;
    FTabOrder: TAtlasIdeDesignerTabOrder;
    FAlignMenu: TPopupMenu;
    FCommands: TAtlasIdeDesignerCommands;
    FLastAlign: TAtlasAlignKind;
    /// <summary>Aktion der IDE hinter Strg+H (nicht sichtbare Komponenten).</summary>
    FNonVisual: TAtlasIdeNonVisualAction;
    /// <summary>Zeile im Protokoll und in der Meldungsansicht. Ohne const, damit Say als TProc<string> weitergeht.
    /// </summary>
    procedure Say(AText: string);
    procedure OpenChanged;
    procedure Tick(Sender: TObject);
    function CreateBar: TAtlasDesignerBar;
    function Buttons: TArray<TAtlasDesignerButton>;
    function NonVisualButton: TAtlasDesignerButton;
    function ToolButtons: TArray<TAtlasDesignerButton>;
    procedure UpdateBars;
    procedure UpdateKeyClient;
    procedure Command(const AId: string);
    procedure ShowMenu(const AId: string; const APoint: TPoint);
    procedure ToggleNonVisual;
    procedure AlignMenuClick(Sender: TObject);
    function SearchOptions(const AEditor: IOTAFormEditor; ARoot: TComponent): TAtlasComponentSearchOptions;
    procedure WireSearch(AWindow: TAtlasComponentSearchWindow; ACompact: Boolean);
    /// <summary>AWindow schließt sich: seine Wahl für das nächste Mal merken.</summary>
    procedure SearchClosed(AWindow: TAtlasComponentSearchWindow; ACompact: Boolean);
    procedure CloseSearch;
    procedure Later(const AAction: TProc);
    /// <summary>Farben der Leisten und Werkzeuge; AWithViews auch die andockbaren Fenster.</summary>
    procedure ApplyColors(AWithViews: Boolean);
  public
    constructor Create(AContext: TAtlasDesignerContext; const AHooks: TAtlasIdeDesignerBar.THooks);
    destructor Destroy; override;
    procedure Reset; override;
    procedure ApplyTheme; override;
    procedure OpenSearch;
    /// <summary>Fenster AId öffnen oder nach vorn holen, danach die Knöpfe (gedrückt) nachziehen.</summary>
    function Present(const AId: string): Boolean;
  end;

function AlignCaption(AKind: TAtlasAlignKind): string;
begin
  case AKind of
    TAtlasAlignKind.Rights: Result := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerAlignRights);
    TAtlasAlignKind.Tops: Result := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerAlignTops);
    TAtlasAlignKind.Bottoms: Result := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerAlignBottoms);
    TAtlasAlignKind.CentersH: Result := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerAlignCentersH);
    TAtlasAlignKind.CentersV: Result := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerAlignCentersV);
    TAtlasAlignKind.CenterInParentH: Result := TAtlasDesignerStrings.Text(
      TAtlasDesignerTextId.DesignerAlignCenterInParentH);
    TAtlasAlignKind.CenterInParentV: Result := TAtlasDesignerStrings.Text(
      TAtlasDesignerTextId.DesignerAlignCenterInParentV);
    TAtlasAlignKind.SameWidth: Result := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerAlignSameWidth);
    TAtlasAlignKind.SameHeight: Result := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerAlignSameHeight);
    TAtlasAlignKind.SpaceH: Result := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerAlignSpaceH);
    TAtlasAlignKind.SpaceV: Result := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerAlignSpaceV);
  else
    Result := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerAlignLefts);
  end;
end;

{ TSearchKeyClient }

constructor TSearchKeyClient.Create(AOwner: TDesignerBarState);
begin
  inherited Create(cKeyPriority);
  FOwner := AOwner;
end;

function TSearchKeyClient.WantsKey(AKey: Word; AShift: TShiftState): Boolean;
var
  mKey: Integer;
begin
  mKey := TAtlasSettings.Current.DesignerSearchKey;
  Result := (mKey <> 0) and (ShortCut(AKey, AShift) = TShortCut(mKey)) and TAtlasDesignerAccess.Focused;
end;

procedure TSearchKeyClient.HandleKey(AKey: Word; AShift: TShiftState);
begin
  TAtlasGuard.Run(TAtlasFeature.DesignerBar, FOwner.OpenSearch);
end;

{ TDesignerBarState }

constructor TDesignerBarState.Create(AContext: TAtlasDesignerContext; const AHooks: TAtlasIdeDesignerBar.THooks);
begin
  inherited Create;
  FContext := AContext;
  FHooks := AHooks;
  FLife := TAtlasLifeMark.Create;
  FNonVisual := TAtlasIdeNonVisualAction.Create;
  FSearchChoice := Default(TAtlasComponentSearchOptions);
  FSearchChoice.Kind := TAtlasDesignerKind.All;
  FSearchChoice.Fields := [TAtlasDesignerField.Name, TAtlasDesignerField.Caption, TAtlasDesignerField.ClassName];
  FSearchChoice.Grouping := TAtlasDesignerGrouping.Hierarchy;
  FSearchChoice.Preview := True;
  FLastAlign := TAtlasAlignKind.Lefts;
  FHost := TAtlasEditorBarHost.Create('Designer-Leiste', TAtlasFeature.DesignerBar,
    function(AEditorParent: TWinControl): TControl
    begin
      Result := CreateBar;
    end, nil);
  // Oben neben dem Editor-Bereich, nicht im EditorPanel: Dort lag die Designfläche darunter.
  FHost.Placement.DockTop;
  FHost.Placement.ShowIn := TAtlasEditorBarView.Designer;
  FAlignMenu := TPopupMenu.Create(nil);
  FCommands := FHooks.NewCommands(Say);
  FTabOrder := TAtlasIdeDesignerTabOrder.Create(AContext, Say);
  FKeyClient := TSearchKeyClient.Create(Self);
  FTimer := TTimer.Create(nil);
  FTimer.Interval := FHooks.TickMs();
  FTimer.OnTimer := Tick;
  // Takt nur bei offenem Formular-Designer, sonst liefe er immer, auch auf der Willkommensseite.
  FOpen := TAtlasDesignerOpenWatch.Create(OpenChanged);
  FTimer.Enabled := FOpen.Any;
end;

procedure TDesignerBarState.Say(AText: string);
begin
  TAtlasGuard.Log('Designer-Leiste: ' + AText);
  if Assigned(FHooks.Message) then
  begin
    FHooks.Message(AText);
  end;
end;

procedure TDesignerBarState.OpenChanged;
begin
  if not FOpen.Any then
  begin
    // Ein letzter Takt räumt Leisten, Tab-Marken und Tasten ab, danach ruht der Takt.
    TAtlasGuard.Run(TAtlasFeature.DesignerBar,
      procedure
      begin
        Tick(nil);
      end);
  end;
  FTimer.Enabled := FOpen.Any;
end;

destructor TDesignerBarState.Destroy;
begin
  FLife.Finish;
  FOpen.Free;
  FTimer.Free;
  TAtlasKeyHook.Remove(FKeyClient);
  FKeyClient.Free;
  CloseSearch;
  FTabOrder.Free;
  FAlignMenu.Free;
  FCommands.Free;
  FNonVisual.Free;
  FHost.Free;
  inherited Destroy;
end;

procedure TDesignerBarState.Tick(Sender: TObject);
begin
  // Nach Hängern gebremst (#4009): der nächste Takt kommt später.
  FTimer.Interval := FHooks.TickMs();
  // Sicherung ausgelöst: Leisten weg, bis die Funktion wieder eingeschaltet ist.
  if not FHost.Guard then
  begin
    TAtlasKeyHook.Remove(FKeyClient);
    FTabOrder.Hide;
    FCommands.Hide;
    Exit;
  end;
  if not TAtlasSettings.Current.EditorDesignerBar then
  begin
    TAtlasKeyHook.Remove(FKeyClient);
    FTabOrder.Hide;
    FCommands.Hide;
    if FHost.Count > 0 then
    begin
      FHost.Clear;
    end;
    Exit;
  end;
  TAtlasGuard.Run(TAtlasFeature.DesignerBar,
    procedure
    begin
      FHost.Ensure;
      UpdateKeyClient;
      UpdateBars;
      FTabOrder.Update;
      FCommands.Tick;
    end);
end;

/// <summary>Eigene Methode: Jede Leiste braucht ihre eigene gefangene Variable. Einordnen und Wächter: Host.</summary>
function TDesignerBarState.CreateBar: TAtlasDesignerBar;
var
  mBar: TAtlasDesignerBar;
  mHost: TAtlasEditorBarHost;
begin
  mBar := TAtlasDesignerBar.Create(nil);
  mHost := FHost;
  mBar.ApplyColors(TAtlasIdeStyle.BarColors(TAtlasSettings.Current.BreadcrumbsIdeColors));
  mBar.SetButtons(Buttons);
  mBar.OnDisabled :=
    procedure(ASender: TObject)
    begin
      mHost.Disabled(ASender);
    end;
  mBar.OnCommand :=
    procedure(AId: string)
    var
      mId: string;
      mPoint: TPoint;
    begin
      mId := AId;
      // Knöpfe nur mit Menü: Auch ein Klick auf das Symbol öffnet es, unter dem Knopf.
      if FCommands.Handles(mId) then
      begin
        mPoint := mBar.ClientToScreen(Point(mBar.ButtonRect(mId).Left, mBar.ButtonRect(mId).Bottom));
        Later(
          procedure
          begin
            ShowMenu(mId, mPoint);
          end);
        Exit;
      end;
      // Nach dem Klick: Die IDE holt den Fokus in den Designer; erst danach wirken.
      Later(
        procedure
        begin
          Command(mId);
        end);
    end;
  mBar.OnMenu :=
    procedure(AId: string; APoint: TPoint)
    var
      mId: string;
      mPoint: TPoint;
    begin
      mId := AId;
      mPoint := APoint;
      Later(
        procedure
        begin
          ShowMenu(mId, mPoint);
        end);
    end;
  Result := mBar;
end;

function TDesignerBarState.Buttons: TArray<TAtlasDesignerButton>;
var
  mButton: TAtlasDesignerButton;
begin
  Result := TArray<TAtlasDesignerButton>.Create(TAtlasDesignerButton.Create(cIdSearch,
    TAtlasToolbarIcon.ComponentSearch, TAtlasDesignerBarActions.SearchHint(TAtlasSettings.Current.DesignerSearchKey)));
  Result := Result + [NonVisualButton];
  mButton := TAtlasDesignerButton.Create(cIdParent, TAtlasToolbarIcon.SelectParent,
    TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerBarParentHint));
  mButton.GapBefore := True;
  Result := Result + [mButton];
  Result := Result + [FTabOrder.Button(TAtlasDesignerSettings.Current)] + ToolButtons;
end;

function TDesignerBarState.NonVisualButton: TAtlasDesignerButton;
var
  mEnabled, mPressed: Boolean;
begin
  Result := TAtlasDesignerButton.Create(cIdNonVisual, TAtlasToolbarIcon.NonVisual,
    TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerBarNonVisualHint));
  mEnabled := Result.Enabled;
  mPressed := Result.Pressed;
  if not FNonVisual.State(mEnabled, mPressed) then
  begin
    Result.Enabled := False;
    Result.Hint := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerBarNonVisualMissing);
    Exit;
  end;
  Result.Enabled := mEnabled;
  Result.Pressed := mPressed;
  // Ausgeblendet = durchgestrichenes Auge.
  if Result.Pressed then
  begin
    Result.Icon := TAtlasToolbarIcon.NonVisualHidden;
  end;
end;

/// <summary>Knöpfe mit Menü für die Auswahl: Gleiche auswählen, Anordnen, Ausrichten.</summary>
function TDesignerBarState.ToolButtons: TArray<TAtlasDesignerButton>;
var
  mButton: TAtlasDesignerButton;
begin
  Result := FCommands.Buttons(TAtlasSettings.Current);
  if TAtlasDesignerSettings.Current.DesignerAlign then
  begin
    mButton := TAtlasDesignerButton.Create(cIdAlign, TAtlasToolbarIcon.AlignControls,
      TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerBarAlignHint, [AlignCaption(FLastAlign)]));
    mButton.Menu := True;
    Result := Result + [mButton];
  end;
  if Length(Result) > 0 then
  begin
    Result[0].GapBefore := True;
  end;
end;

procedure TDesignerBarState.UpdateBars;
var
  mButtons: TArray<TAtlasDesignerButton>;
begin
  if FHost.Count = 0 then
  begin
    Exit;
  end;
  mButtons := Buttons;
  FHost.ForEach(
    procedure(ABar: TControl)
    begin
      TAtlasDesignerBar(ABar).SetButtons(mButtons);
    end);
end;

procedure TDesignerBarState.UpdateKeyClient;
var
  mWanted: Boolean;
begin
  // Nur angemeldet, solange ein Designer gezeigt wird: sonst berührt Atlas keine Taste (TAtlasKeyHook).
  mWanted := FHost.Guard and TAtlasSettings.Current.EditorDesignerBar and
    (TAtlasSettings.Current.DesignerSearchKey <> 0) and TAtlasDesignerAccess.Shown;
  if mWanted then
  begin
    TAtlasKeyHook.Add(FKeyClient);
  end
  else
  begin
    TAtlasKeyHook.Remove(FKeyClient);
  end;
  mWanted := FHost.Guard and TAtlasSettings.Current.EditorDesignerBar and TAtlasDesignerAccess.Shown;
  FCommands.UpdateKeys(mWanted);
  FTabOrder.UpdateKeys(mWanted);
end;

procedure TDesignerBarState.Command(const AId: string);
begin
  if FCommands.Execute(AId) then
  begin
    UpdateBars;
    Exit;
  end;
  if SameText(AId, cIdSearch) then
  begin
    OpenSearch;
  end
  else if SameText(AId, cIdNonVisual) then
  begin
    ToggleNonVisual;
  end
  else if SameText(AId, cIdParent) then
  begin
    TAtlasDesignerBarActions.SelectParent(Say);
  end
  else if SameText(AId, TAtlasIdeDesignerTabOrder.cId) then
  begin
    FTabOrder.Toggle;
  end
  else if SameText(AId, cIdAlign) then
  begin
    TAtlasDesignerBarActions.AlignSelection(FContext, FLastAlign, Say);
  end;
  UpdateBars;
end;

procedure TDesignerBarState.ShowMenu(const AId: string; const APoint: TPoint);
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mKind: TAtlasAlignKind;
  mItem: TMenuItem;
  mCount: Integer;
begin
  if FCommands.HasMenu(AId) then
  begin
    FCommands.Popup(AId, APoint);
    Exit;
  end;
  if SameText(AId, TAtlasIdeDesignerTabOrder.cId) then
  begin
    FTabOrder.Popup(APoint);
    Exit;
  end;
  if not SameText(AId, cIdAlign) or not TAtlasDesignerAccess.Current(mEditor, mRoot) then
  begin
    Exit;
  end;
  mCount := Length(TAtlasDesignerAccess.Selection(mEditor, mRoot));
  FAlignMenu.Items.Clear;
  for mKind := Low(TAtlasAlignKind) to High(TAtlasAlignKind) do
  begin
    if FContext.Layout.DesignerAlign.StartsGroup(mKind) then
    begin
      mItem := TMenuItem.Create(FAlignMenu);
      mItem.Caption := '-';
      FAlignMenu.Items.Add(mItem);
    end;
    mItem := TMenuItem.Create(FAlignMenu);
    mItem.Caption := AlignCaption(mKind);
    mItem.Tag := Ord(mKind);
    mItem.Enabled := FContext.Layout.DesignerAlign.Applicable(mKind, mCount);
    mItem.Checked := mKind = FLastAlign;
    mItem.OnClick := AlignMenuClick;
    FAlignMenu.Items.Add(mItem);
  end;
  FAlignMenu.Popup(APoint.X, APoint.Y);
end;

procedure TDesignerBarState.ToggleNonVisual;
begin
  if not FNonVisual.Toggle then
  begin
    Say(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerBarNonVisualMissing));
  end;
end;

procedure TDesignerBarState.AlignMenuClick(Sender: TObject);
var
  mKind: TAtlasAlignKind;
begin
  mKind := TAtlasAlignKind(TMenuItem(Sender).Tag);
  TAtlasGuard.Run(TAtlasFeature.DesignerBar,
    procedure
    begin
      FLastAlign := mKind;
      TAtlasDesignerBarActions.AlignSelection(FContext, mKind, Say);
      UpdateBars;
    end);
end;

/// <summary>Optionen des Suchfensters: Formular, gemerkte Wahl und die erste Auswahl im Designer.</summary>
function TDesignerBarState.SearchOptions(const AEditor: IOTAFormEditor;
  ARoot: TComponent): TAtlasComponentSearchOptions;
var
  mSelected: TArray<TComponent>;
begin
  Result := FSearchChoice;
  Result.Compact := SameText(TAtlasDesignerSettings.Current.DesignerSearchStyle,
    TAtlasDesignerSettings.cDesignerSearchPopup);
  Result.Fuzzy := TAtlasDesignerSettings.Current.DesignerFuzzySearch;
  Result.FormName := ARoot.Name;
  Result.FormBounds := TRect.Empty;
  if ARoot is TWinControl then
  begin
    Result.FormBounds := Rect(0, 0, TWinControl(ARoot).ClientWidth, TWinControl(ARoot).ClientHeight);
  end;
  Result.Current := '';
  mSelected := TAtlasDesignerAccess.Selection(AEditor, ARoot);
  if Length(mSelected) > 0 then
  begin
    Result.Current := mSelected[0].Name;
  end;
end;

/// <summary>Eigene Methode, damit die anonymen Methoden nur Fenster, ACompact und Marke fangen.</summary>
procedure TDesignerBarState.WireSearch(AWindow: TAtlasComponentSearchWindow; ACompact: Boolean);
var
  mLife: IAtlasLifeMark;
begin
  mLife := FLife;
  AWindow.OnAction :=
    procedure(AAction: TAtlasComponentSearchAction; const AItem: TAtlasDesignerItem)
    var
      mItem: TAtlasDesignerItem;
    begin
      mItem := AItem;
      if not mLife.Alive then
      begin
        Exit;
      end;
      TAtlasGuard.Run(TAtlasFeature.DesignerBar,
        procedure
        begin
          TAtlasDesignerBarActions.SearchAction(FContext, AAction, mItem);
        end);
    end;
  AWindow.OnClosed :=
    procedure
    begin
      if mLife.Alive then
      begin
        SearchClosed(AWindow, ACompact);
      end;
    end;
end;

procedure TDesignerBarState.SearchClosed(AWindow: TAtlasComponentSearchWindow; ACompact: Boolean);
begin
  if FSearch <> AWindow then
  begin
    Exit;
  end;
  FSearchChoice.Kind := AWindow.Kind;
  FSearchChoice.Fields := AWindow.Fields;
  if not ACompact then
  begin
    FSearchChoice.Grouping := AWindow.Grouping;
    FSearchChoice.Preview := AWindow.PreviewVisible;
    FSearchChoice.Bounds := AWindow.BoundsRect;
  end;
  FSearch := nil;
end;

procedure TDesignerBarState.CloseSearch;
var
  mWindow: TAtlasComponentSearchWindow;
begin
  if FSearch = nil then
  begin
    Exit;
  end;
  mWindow := FSearch;
  FSearch := nil;
  mWindow.OnClosed := nil;
  mWindow.OnAction := nil;
  mWindow.Free;
end;

procedure TDesignerBarState.Later(const AAction: TProc);
begin
  TAtlasLifeMark.Later(FLife, AAction);
end;

procedure TDesignerBarState.Reset;
begin
  if not TAtlasSettings.Current.EditorDesignerBar then
  begin
    FHost.Clear;
    FTabOrder.Hide;
    CloseSearch;
  end;
  UpdateKeyClient;
  // Geänderte Einstellungen (editor.designerBar.*, Farben der Leiste) betreffen nicht das Thema der andockbaren
  // Fenster. Deren ApplyIdeTheme arbeitete bei großem Formular sekundenlang an Baum und Liste mit tausenden Zeilen
  // (#3431: 4,6 s beim Speichern der Einstellungen); das Thema reicht ThemeChanged weiter.
  ApplyColors(False);
end;

function TDesignerBarState.Present(const AId: string): Boolean;
begin
  Result := FCommands.Present(AId);
  if Result then
  begin
    UpdateBars;
  end;
end;

procedure TDesignerBarState.ApplyTheme;
begin
  ApplyColors(True);
end;

procedure TDesignerBarState.ApplyColors(AWithViews: Boolean);
begin
  FHost.ForEach(
    procedure(ABar: TControl)
    begin
      TAtlasDesignerBar(ABar).ApplyColors(TAtlasIdeStyle.BarColors(TAtlasSettings.Current.BreadcrumbsIdeColors));
    end);
  FTabOrder.ApplyTheme;
  if AWithViews then
  begin
    FCommands.ApplyTheme;
  end
  else
  begin
    FCommands.ApplyToolTheme;
  end;
end;

procedure TDesignerBarState.OpenSearch;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mOptions: TAtlasComponentSearchOptions;
  mArea: TRect;
  mWindow: TAtlasComponentSearchWindow;
begin
  if not TAtlasDesignerAccess.Current(mEditor, mRoot) then
  begin
    Say(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSearchNoForm));
    Exit;
  end;
  // Schon offen: neu aufbauen, das Formular kann ein anderes sein.
  CloseSearch;
  mOptions := SearchOptions(mEditor, mRoot);
  mWindow := TAtlasComponentSearchWindow.CreateSearch(nil, mOptions, TAtlasDesignerSearchItems.ItemsOf(mRoot,
    TAtlasDesignerAccess.DesignerOf(mEditor)), TAtlasIdeStyle.Colors, FContext);
  FSearch := mWindow;
  WireSearch(mWindow, mOptions.Compact);
  mArea := Screen.WorkAreaRect;
  if mRoot is TWinControl then
  begin
    mArea := Screen.MonitorFromWindow(TWinControl(mRoot).Handle).WorkareaRect;
  end;
  mWindow.ShowOver(mArea);
end;

{ TAtlasIdeDesignerBar }

constructor TAtlasIdeDesignerBar.Create(AContext: TAtlasDesignerContext; const AHooks: THooks);
begin
  inherited Create;
  FState := TDesignerBarState.Create(AContext, AHooks);
end;

destructor TAtlasIdeDesignerBar.Destroy;
begin
  FState.Free;
  inherited Destroy;
end;

procedure TAtlasIdeDesignerBar.ApplySettings;
begin
  TAtlasEditorBarState.ResetOf(FState);
end;

procedure TAtlasIdeDesignerBar.ThemeChanged;
begin
  TAtlasEditorBarState.ThemeOf(FState);
end;

function TAtlasIdeDesignerBar.Present(const AId: string): Boolean;
begin
  Result := TDesignerBarState(FState).Present(AId);
end;

function TAtlasIdeDesignerBar.ViewShown(const AId: string): Boolean;
begin
  Result := TDesignerBarState(FState).FCommands.Views.ViewShown(AId);
end;

procedure TAtlasIdeDesignerBar.HideView(const AId: string);
begin
  if TDesignerBarState(FState).FCommands.Views.HideView(AId) then
  begin
    TDesignerBarState(FState).UpdateBars;
  end;
end;

procedure TAtlasIdeDesignerBar.DockView(const AId: string; ASide: TAtlasActivitySide);
begin
  TDesignerBarState(FState).FCommands.Views.DockView(AId, ASide);
end;

end.
