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
  private class var
    FState: TAtlasEditorBarState;
    FHooks: THooks;
  public
    /// <summary>Merkt die Dienste AHooks und legt den Zustand der Leiste an.</summary>
    class procedure Install(const AHooks: THooks); static;
    /// <summary>Gibt den Zustand frei und vergisst die Dienste.</summary>
    class procedure Uninstall; static;
    /// <summary>Übernimmt geänderte Einstellungen in die Leisten.</summary>
    class procedure ApplySettings; static;
    /// <summary>Übernimmt das IDE-Thema in die Leisten.</summary>
    class procedure ThemeChanged; static;
    /// <summary>Läuft die Leiste (editor.designerBar an)?</summary>
    class function Running: Boolean; static;
    /// <summary>Andockbares Fenster AId der Leiste (Atlas-Struktur, Ereignis-Karte) aus dem Hauptmenü öffnen oder
    /// nach vorn holen; False ohne laufende Leiste oder ohne solches Fenster.</summary>
    class function Present(const AId: string): Boolean; static;
    /// <summary>Andockbares Fenster AId der Leiste zu sehen (Aktivitätsleiste, #3055); False ohne laufende Leiste.
    /// </summary>
    class function ViewShown(const AId: string): Boolean; static;
    /// <summary>Andockbares Fenster AId der Leiste schließen; nichts ohne laufende Leiste.</summary>
    class procedure HideView(const AId: string); static;
    /// <summary>Andockbares Fenster AId der Leiste auf der Seite ASide andocken; nichts ohne laufende Leiste.
    /// </summary>
    class procedure DockView(const AId: string; ASide: TAtlasActivitySide); static;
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
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.IDE.Designer.Forms.Contract.Components,
  Atlas.Plugin.Toolbar.Icons,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Designer.Forms.Hosting.Texts,
  Atlas.IDE.Designer.Forms.Hosting.BarView,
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
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Designer.Forms.Hosting.LayoutLogic;

const
  cKeyPriority = 50;
  cIdSearch = 'search';
  cIdNonVisual = 'nonVisual';
  cIdParent = 'parent';
  cIdAlign = 'align';

type
  /// <summary>Taste für „Komponenten suchen“, solange der Designer den Fokus hat.</summary>
  TSearchKeyClient = class(TAtlasKeyClient)
  protected
    function WantsKey(AKey: Word; AShift: TShiftState): Boolean; override;
    procedure HandleKey(AKey: Word; AShift: TShiftState); override;
  end;

  TDesignerBarState = class(TAtlasEditorBarState)
  private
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
    procedure OpenChanged;
    procedure Tick(Sender: TObject);
    function CreateBar: TAtlasDesignerBar;
    function Buttons: TArray<TAtlasDesignerButton>;
    function NonVisualButton: TAtlasDesignerButton;
    function ToolButtons(const ASettings: TAtlasPluginSettings): TArray<TAtlasDesignerButton>;
    procedure UpdateBars;
    procedure UpdateKeyClient;
    procedure Command(const AId: string);
    procedure ShowMenu(const AId: string; const APoint: TPoint);
    procedure ToggleNonVisual;
    procedure AlignMenuClick(Sender: TObject);
    function SearchOptions(const AEditor: IOTAFormEditor; ARoot: TComponent): TAtlasComponentSearchOptions;
    class procedure WireSearch(AWindow: TAtlasComponentSearchWindow; ACompact: Boolean); static;
    procedure CloseSearch;
    procedure Later(const AAction: TProc);
    /// <summary>Farben der Leisten und Werkzeuge; AWithViews auch die andockbaren Fenster.</summary>
    procedure ApplyColors(AWithViews: Boolean);
  public
    constructor Create;
    destructor Destroy; override;
    procedure Reset; override;
    procedure ApplyTheme; override;
    procedure OpenSearch;
    /// <summary>Fenster AId öffnen oder nach vorn holen, danach die Knöpfe (gedrückt) nachziehen.</summary>
    function Present(const AId: string): Boolean;
  end;

function State: TDesignerBarState;
begin
  Result := TDesignerBarState(TAtlasIdeDesignerBar.FState);
end;

/// <summary>Zeile im Protokoll und in der Meldungsansicht. Ohne const, damit Say als TProc<string> an
/// TAtlasDesignerBarActions geht.</summary>
procedure Say(AText: string);
begin
  TAtlasGuard.Log('Designer-Leiste: ' + AText);
  if Assigned(TAtlasIdeDesignerBar.FHooks.Message) then
  begin
    TAtlasIdeDesignerBar.FHooks.Message(AText);
  end;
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

function TSearchKeyClient.WantsKey(AKey: Word; AShift: TShiftState): Boolean;
var
  mKey: Integer;
begin
  mKey := TAtlasSettings.Current.DesignerSearchKey;
  Result := (mKey <> 0) and (ShortCut(AKey, AShift) = TShortCut(mKey)) and TAtlasDesignerAccess.Focused;
end;

procedure TSearchKeyClient.HandleKey(AKey: Word; AShift: TShiftState);
begin
  if TAtlasIdeDesignerBar.FState = nil then
  begin
    Exit;
  end;
  TAtlasGuard.Run(TAtlasFeature.DesignerBar,
    procedure
    begin
      State.OpenSearch;
    end);
end;

{ TDesignerBarState }

constructor TDesignerBarState.Create;
begin
  inherited Create;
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
  FCommands := TAtlasIdeDesignerBar.FHooks.NewCommands(
    procedure(AText: string)
    begin
      Say(AText);
    end);
  FTabOrder := TAtlasIdeDesignerTabOrder.Create(
    procedure(AText: string)
    begin
      Say(AText);
    end);
  FKeyClient := TSearchKeyClient.Create(cKeyPriority);
  FTimer := TTimer.Create(nil);
  FTimer.Interval := TAtlasIdeDesignerBar.FHooks.TickMs();
  FTimer.OnTimer := Tick;
  // Takt nur bei offenem Formular-Designer, sonst liefe er immer, auch auf der Willkommensseite.
  FOpen := TAtlasDesignerOpenWatch.Create(OpenChanged);
  FTimer.Enabled := FOpen.Any;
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
  FTimer.Interval := TAtlasIdeDesignerBar.FHooks.TickMs();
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
  mSettings: TAtlasPluginSettings;
  mButton: TAtlasDesignerButton;
begin
  mSettings := TAtlasSettings.Current;
  Result := TArray<TAtlasDesignerButton>.Create(TAtlasDesignerButton.Create(cIdSearch,
    TAtlasToolbarIcon.ComponentSearch, TAtlasDesignerBarActions.SearchHint(mSettings.DesignerSearchKey)));
  Result := Result + [NonVisualButton];
  mButton := TAtlasDesignerButton.Create(cIdParent, TAtlasToolbarIcon.SelectParent,
    TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerBarParentHint));
  mButton.GapBefore := True;
  Result := Result + [mButton];
  Result := Result + [FTabOrder.Button(mSettings)] + ToolButtons(mSettings);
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
function TDesignerBarState.ToolButtons(const ASettings: TAtlasPluginSettings): TArray<TAtlasDesignerButton>;
var
  mButton: TAtlasDesignerButton;
begin
  Result := FCommands.Buttons(ASettings);
  if ASettings.DesignerAlign then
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
    TAtlasDesignerBarActions.AlignSelection(FLastAlign, Say);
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
    if TAtlasLayoutLogic.DesignerAlign.StartsGroup(mKind) then
    begin
      mItem := TMenuItem.Create(FAlignMenu);
      mItem.Caption := '-';
      FAlignMenu.Items.Add(mItem);
    end;
    mItem := TMenuItem.Create(FAlignMenu);
    mItem.Caption := AlignCaption(mKind);
    mItem.Tag := Ord(mKind);
    mItem.Enabled := TAtlasLayoutLogic.DesignerAlign.Applicable(mKind, mCount);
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
      TAtlasDesignerBarActions.AlignSelection(mKind, Say);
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
  Result.Compact := SameText(TAtlasSettings.Current.DesignerSearchStyle,
    TAtlasPluginSettings.cDesignerSearchPopup);
  Result.Fuzzy := TAtlasSettings.Current.DesignerFuzzySearch;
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

/// <summary>Eigene Methode, damit die anonymen Methoden nur das Fenster und ACompact fangen.</summary>
class procedure TDesignerBarState.WireSearch(AWindow: TAtlasComponentSearchWindow; ACompact: Boolean);
var
  mWindow: TAtlasComponentSearchWindow;
  mCompact: Boolean;
begin
  mWindow := AWindow;
  mCompact := ACompact;
  mWindow.OnAction :=
    procedure(AAction: TAtlasComponentSearchAction; const AItem: TAtlasDesignerItem)
    var
      mItem: TAtlasDesignerItem;
    begin
      mItem := AItem;
      if TAtlasIdeDesignerBar.FState = nil then
      begin
        Exit;
      end;
      TAtlasGuard.Run(TAtlasFeature.DesignerBar,
        procedure
        begin
          TAtlasDesignerBarActions.SearchAction(AAction, mItem);
        end);
    end;
  mWindow.OnClosed :=
    procedure
    begin
      if (TAtlasIdeDesignerBar.FState = nil) or (State.FSearch <> mWindow) then
      begin
        Exit;
      end;
      // Wahl merken bis zum Ende der Sitzung.
      State.FSearchChoice.Kind := mWindow.Kind;
      State.FSearchChoice.Fields := mWindow.Fields;
      if not mCompact then
      begin
        State.FSearchChoice.Grouping := mWindow.Grouping;
        State.FSearchChoice.Preview := mWindow.PreviewVisible;
        State.FSearchChoice.Bounds := mWindow.BoundsRect;
      end;
      State.FSearch := nil;
    end;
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
var
  mOwner: TDesignerBarState;
  mAction: TProc;
begin
  mOwner := Self;
  mAction := AAction;
  TAtlasMainThread.ForceQueue(TAtlasFeature.DesignerBar,
    procedure
    begin
      if TAtlasIdeDesignerBar.FState <> mOwner then
      begin
        Exit;
      end;
      TAtlasGuard.Run(TAtlasFeature.DesignerBar, mAction);
    end);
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
  mWindow := TAtlasComponentSearchWindow.CreateSearch(nil, mOptions,
    TAtlasDesignerSearchItems.ItemsOf(mRoot, TAtlasDesignerAccess.DesignerOf(mEditor)),
    TAtlasIdeStyle.Colors);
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

class procedure TAtlasIdeDesignerBar.Install(const AHooks: THooks);
begin
  FreeAndNil(FState);
  FHooks := AHooks;
  FState := TDesignerBarState.Create;
end;

class procedure TAtlasIdeDesignerBar.Uninstall;
begin
  FreeAndNil(FState);
  FHooks := Default(THooks);
end;

class procedure TAtlasIdeDesignerBar.ApplySettings;
begin
  TAtlasEditorBarState.ResetOf(FState);
end;

class function TAtlasIdeDesignerBar.Running: Boolean;
begin
  Result := FState <> nil;
end;

class function TAtlasIdeDesignerBar.Present(const AId: string): Boolean;
begin
  Result := (FState <> nil) and State.Present(AId);
end;

class function TAtlasIdeDesignerBar.ViewShown(const AId: string): Boolean;
begin
  Result := (FState <> nil) and State.FCommands.Views.ViewShown(AId);
end;

class procedure TAtlasIdeDesignerBar.HideView(const AId: string);
begin
  if (FState <> nil) and State.FCommands.Views.HideView(AId) then
  begin
    State.UpdateBars;
  end;
end;

class procedure TAtlasIdeDesignerBar.DockView(const AId: string; ASide: TAtlasActivitySide);
begin
  if FState <> nil then
  begin
    State.FCommands.Views.DockView(AId, ASide);
  end;
end;

class procedure TAtlasIdeDesignerBar.ThemeChanged;
begin
  TAtlasEditorBarState.ThemeOf(FState);
end;

end.
