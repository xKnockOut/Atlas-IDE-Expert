/// <summary>Untermenü „Leiste anpassen“ der Andockfenster (#3546): blendet angemeldete Elemente einer Leiste ein und
/// aus und merkt sich die Wahl.</summary>
/// <remarks>
/// Leiste anpassen in den Andockfenstern (#3546, Baustein aus der Atlas-Prüfung #3541): Ein Fenster meldet die
/// Elemente seiner Leisten mit Kennung und Beschriftung an (Knöpfe, Auswahllisten, Filter, Suchfeld, Status- oder
/// Tastenzeile). Rechtsklick auf eine angemeldete Leiste öffnet das Untermenü „Leiste anpassen“ mit einem Häkchen
/// je Element und „Alle zeigen“; AddToMenu setzt dasselbe Untermenü in ein vorhandenes Kontextmenü (Liste), damit
/// man auch ohne sichtbare Leiste zurückkommt.
/// - Ausgeblendet wird über Visible. Eine Leiste, in der nichts mehr sichtbar ist, verschwindet; beim Einblenden
///   kommt sie an ihre alte Stelle zurück (Reihenfolge der alTop-/alBottom-Geschwister vom ersten Apply).
/// - Zeigt das Fenster ein Element selbst nur zeitweise, meldet es das über SetAvailable und ruft danach Apply,
///   statt Visible selbst zu setzen; im Menü ist das Element dann gesperrt.
/// - Ein ausgeblendeter Filter soll nicht unsichtbar filtern: SetOnHide setzt ihn beim Ausblenden und beim Laden
///   auf seine Vorgabe.
/// - Gespeichert werden die AUSgeblendeten Kennungen je Fenster in ui.windowBars.hiddenControls (TAtlasWindowBars);
///   SetStore ersetzt das (Atlas-Prüfung mit eigener Einstellung, Tests). ApplyAll liest nach einer Änderung der
///   Einstellungen alle lebenden Leisten neu.
/// - Die Einträge des Untermenüs stehen fest, bevor das Menü aufgeht: Add und EndGroup bauen sie neu, Apply und das
///   Aufgehen des eigenen Menüs setzen Häkchen und Sperre. Erst beim Aufklappen (OnClick des Untermenüs) zu füllen
///   reicht in der IDE nicht: Ihr Kontextmenü der Andockfenster (Andocken, Immer im Vordergrund) übernimmt nur die
///   vorhandenen Einträge und ruft dieses OnClick nicht, das Untermenü bliebe leer.</remarks>
unit Atlas.Vcl.Controls.BarCustomizer;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.Menus;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte des Menüs und häufige Beschriftungen von Elementen, die viele Fenster haben.</summary>
  TAtlasBarTextId = (CustomizeBar, ShowAll, StatusLine, KeyLine, SearchField, Grouping, Sorting);

  /// <summary>Lesen und Schreiben der ausgeblendeten Kennungen eines Fensters (Komma-Liste).</summary>
  TAtlasBarStore = record
    Load: TFunc<string>;
    Save: TProc<string>;
  end;

  TAtlasBarCustomizer = class(TComponent)
  private type
    TEntry = record
      Id: string;
      Caption: string;
      Controls: TArray<TControl>;
      Available: TFunc<Boolean>;
      OnHide: TProc;
      GroupEnd: Boolean;
    end;
    TOrder = record
      Parent: TWinControl;
      Controls: TArray<TControl>;
    end;
  private class var
    FLive: TList<TAtlasBarCustomizer>;
  private
    FWindowId: string;
    FEntries: TArray<TEntry>;
    FBars: TArray<TWinControl>;
    FHidden: TArray<string>;
    FOrders: TArray<TOrder>;
    FBarMenu: TPopupMenu;
    FSubMenus: TArray<TMenuItem>;
    FStore: TAtlasBarStore;
    FOnChanged: TProc;
    /// <summary>Position des Elements AId (ohne Groß-/Kleinschreibung) in der Anmeldeliste; -1, wenn es nicht
    /// angemeldet ist.</summary>
    function IndexOf(const AId: string): Integer;
    /// <summary>Alle Untermenüs „Leiste anpassen“ neu aufbauen (ARebuild) oder nur Häkchen und Sperre setzen.
    /// </summary>
    procedure RefreshMenus(ARebuild: Boolean);
    /// <summary>Vor dem Aufklappen des Leistenmenüs: Häkchen und Sperre der Einträge auffrischen, ohne das Untermenü
    /// neu zu bauen.</summary>
    procedure BarMenuPopup(Sender: TObject);
    /// <summary>Klick auf einen Menüeintrag: blendet das Element (Tag = Position) ein bzw. aus und speichert.</summary>
    procedure ToggleClick(Sender: TObject);
    /// <summary>„Alle zeigen“: leert die Ausblendliste und speichert.</summary>
    procedure ShowAllClick(Sender: TObject);
    /// <summary>Merkt einmal je Elternfenster die Reihenfolge seiner mit alTop bzw. alBottom ausgerichteten
    /// Steuerelemente nach Top, damit ein wieder gezeigtes Element an seinen alten Platz kommt.</summary>
    procedure TakeOrder(AControl: TControl);
    /// <summary>Zeigt bzw. versteckt AControl; ein wieder gezeigtes Element mit alTop/alBottom rückt an seinen
    /// gemerkten Platz statt ans Ende.</summary>
    procedure SetShown(AControl: TControl; AShown: Boolean);
    /// <summary>Ruft OnHide jedes ausgeblendeten Elements, etwa damit ein verstecktes Filterfeld nicht weiter
    /// filtert.</summary>
    procedure ResetHidden;
  protected
    procedure Notification(AComponent: TComponent; AOperation: TOperation); override;
  public
    /// <summary>Anpassung für das Fenster AWindowId (Schlüssel der Einstellung ui.windowBars.hiddenControls) mit
    /// eigenem Leistenmenü; meldet sich für ApplyAll an.</summary>
    constructor Create(AOwner: TComponent; const AWindowId: string); reintroduce;
    destructor Destroy; override;
    /// <summary>Liest bei allen lebenden Anpassungen die Ausblendliste neu und wendet sie an, etwa nach einer Änderung
    /// der Einstellungen.</summary>
    class procedure ApplyAll; static;
    /// <summary>Text AId in der aktuellen Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasBarTextId): string; static;
    /// <summary>Neues Element; AControls gehören zusammen (Beschriftung und Feld).</summary>
    procedure Add(const AId, ACaption: string; const AControls: array of TControl);
    /// <summary>Neues Element mit der Beschriftung von AControl (Knopf, Kontrollkästchen), ohne Kürzelzeichen.
    /// </summary>
    procedure AddControl(const AId: string; AControl: TControl);
    /// <summary>Trennstrich im Menü nach dem zuletzt angemeldeten Element.</summary>
    procedure EndGroup;
    /// <summary>Setzt für Element AId die Abfrage AAvailable; liefert sie False, bleibt es unabhängig von der
    /// Ausblendliste versteckt und sein Menüeintrag gesperrt. nil = immer verfügbar; unbekannte Kennungen werden
    /// übergangen.</summary>
    procedure SetAvailable(const AId: string; const AAvailable: TFunc<Boolean>);
    /// <summary>Setzt für Element AId den Rückruf AOnHide, der beim Ausblenden läuft (etwa Filter leeren); unbekannte
    /// Kennungen werden übergangen.</summary>
    procedure SetOnHide(const AId: string; const AOnHide: TProc);
    /// <summary>Leisten, die verschwinden, wenn nichts in ihnen sichtbar ist; Rechtsklick zeigt das Menü, wenn
    /// sie noch keines haben.</summary>
    procedure AddBars(const ABars: array of TWinControl);
    /// <summary>Rechtsklick auf AControl (etwa die Statuszeile) zeigt das Menü.</summary>
    procedure AttachMenu(AControl: TControl);
    /// <summary>Untermenü „Leiste anpassen“ an AIndex (-1: am Ende) in AMenu.</summary>
    function AddToMenu(AMenu: TPopupMenu; AIndex: Integer): TMenuItem;
    /// <summary>Ersetzt Lesen und Speichern der Ausblendliste (Standard: Einstellung des Fensters), etwa für
    /// Tests.</summary>
    procedure SetStore(const AStore: TAtlasBarStore);
    /// <summary>Ausgeblendete Kennungen aus der Einstellung lesen und anwenden.</summary>
    procedure Load;
    /// <summary>Sichtbarkeit nach Ausblendliste und Verfügbarkeit.</summary>
    procedure Apply;
    /// <summary>Setzt die ausgeblendeten Kennungen (unbekannte fallen weg), ruft OnHide, wendet die Sichtbarkeit an,
    /// speichert und meldet OnChanged.</summary>
    procedure SetHidden(const AHidden: TArray<string>);
    /// <summary>True, wenn AId in der Ausblendliste steht.</summary>
    function IsHidden(const AId: string): Boolean;
    /// <summary>Ausgeblendete Kennungen in Anmeldereihenfolge; leer, wenn alles gezeigt wird.</summary>
    property Hidden: TArray<string> read FHidden;
    /// <summary>Kennung des Fensters, unter der die Ausblendliste gespeichert wird.</summary>
    property WindowId: string read FWindowId;
    /// <summary>Kontextmenü der Leisten mit dem Untermenü „Leiste anpassen“; gehört der Anpassung.</summary>
    property BarMenu: TPopupMenu read FBarMenu;
    /// <summary>Nach einer Änderung über das Menü (gespeichert ist sie dann schon).</summary>
    property OnChanged: TProc read FOnChanged write FOnChanged;
  end;

implementation

uses
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Settings.ItemList,
  Atlas.Plugin.Settings.WindowBars,
  Atlas.Plugin.Localization.Language,
  // System.Types für die Inline-Fassung von TList.Remove (H2443).
  System.Types,
  Atlas.Vcl.Controls.Menus;

type
  TControlAccess = class(TControl);

const
  cTexts: array[TAtlasBarTextId] of TAtlasUiText = (
    (De: 'Leiste anpassen'; En: 'Customize bar'),
    (De: 'Alle zeigen'; En: 'Show all'),
    (De: 'Statuszeile'; En: 'Status line'),
    (De: 'Tastenzeile'; En: 'Key line'),
    (De: 'Suchfeld'; En: 'Search field'),
    (De: 'Gruppierung'; En: 'Grouping'),
    (De: 'Sortierung'; En: 'Sorting'));

function DefaultStore(const AWindowId: string): TAtlasBarStore;
begin
  Result.Load :=
    function: string
    begin
      Result := string.Join(TAtlasItemList.cDelimiter,
        TAtlasWindowBars.HiddenOf(TAtlasSettings.Current.WindowBarsHidden, AWindowId));
    end;
  Result.Save :=
    procedure(AText: string)
    var
      mNext: TAtlasPluginSettings;
    begin
      mNext := TAtlasSettings.Stored;
      mNext.WindowBarsHidden := TAtlasWindowBars.WithHidden(mNext.WindowBarsHidden, AWindowId,
        AText.Split([TAtlasItemList.cDelimiter]));
      TAtlasSettings.Update(mNext);
    end;
end;

/// <summary>Kennungen von AEntries in ihrer Reihenfolge.</summary>
function IdsOf(const AEntries: TArray<TAtlasBarCustomizer.TEntry>): TArray<string>;
var
  mIndex: Integer;
begin
  SetLength(Result, Length(AEntries));
  for mIndex := 0 to High(AEntries) do
  begin
    Result[mIndex] := AEntries[mIndex].Id;
  end;
end;

/// <summary>Das Fenster zeigt AEntry gerade (ohne SetAvailable immer).</summary>
function IsAvailable(const AEntry: TAtlasBarCustomizer.TEntry): Boolean;
begin
  Result := not Assigned(AEntry.Available) or AEntry.Available();
end;

/// <summary>Einträge von ASub neu: ein Häkchen je Element (Tag = Index), Trennstriche, „Alle zeigen“ (Tag -1).
/// </summary>
procedure FillSubMenu(ASub: TMenuItem; const AEntries: TArray<TAtlasBarCustomizer.TEntry>;
  AToggle, AShowAll: TNotifyEvent);
var
  mIndex: Integer;
begin
  ASub.Clear;
  for mIndex := 0 to High(AEntries) do
  begin
    TAtlasMenus.Add(ASub, ASub, AEntries[mIndex].Caption, mIndex, AToggle);
    if AEntries[mIndex].GroupEnd and (mIndex < High(AEntries)) then
    begin
      ASub.Add(NewLine);
    end;
  end;
  ASub.Add(NewLine);
  TAtlasMenus.Add(ASub, ASub, TAtlasBarCustomizer.Text(TAtlasBarTextId.ShowAll), -1, AShowAll);
end;

{ TAtlasBarCustomizer }

constructor TAtlasBarCustomizer.Create(AOwner: TComponent; const AWindowId: string);
begin
  inherited Create(AOwner);
  FWindowId := AWindowId;
  FStore := DefaultStore(AWindowId);
  FBarMenu := TPopupMenu.Create(Self);
  FBarMenu.OnPopup := BarMenuPopup;
  AddToMenu(FBarMenu, -1);
  if FLive = nil then
  begin
    FLive := TList<TAtlasBarCustomizer>.Create;
  end;
  FLive.Add(Self);
end;

destructor TAtlasBarCustomizer.Destroy;
begin
  if FLive <> nil then
  begin
    FLive.Remove(Self);
    if FLive.Count = 0 then
    begin
      FreeAndNil(FLive);
    end;
  end;
  inherited Destroy;
end;

class procedure TAtlasBarCustomizer.ApplyAll;
var
  mIndex: Integer;
begin
  if FLive = nil then
  begin
    Exit;
  end;
  for mIndex := FLive.Count - 1 downto 0 do
  begin
    FLive[mIndex].Load;
  end;
end;

class function TAtlasBarCustomizer.Text(AId: TAtlasBarTextId): string;
begin
  Result := cTexts[AId].Text;
end;

function TAtlasBarCustomizer.IndexOf(const AId: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FEntries) do
  begin
    if SameText(FEntries[mIndex].Id, AId) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

procedure TAtlasBarCustomizer.Add(const AId, ACaption: string; const AControls: array of TControl);
var
  mEntry: TEntry;
  mIndex: Integer;
begin
  mEntry := Default(TEntry);
  mEntry.Id := AId;
  mEntry.Caption := ACaption;
  SetLength(mEntry.Controls, Length(AControls));
  for mIndex := 0 to High(AControls) do
  begin
    mEntry.Controls[mIndex] := AControls[mIndex];
  end;
  FEntries := FEntries + [mEntry];
  RefreshMenus(True);
end;

procedure TAtlasBarCustomizer.AddControl(const AId: string; AControl: TControl);
begin
  Add(AId, StripHotkey(TControlAccess(AControl).Caption), [AControl]);
end;

procedure TAtlasBarCustomizer.EndGroup;
begin
  if FEntries <> nil then
  begin
    FEntries[High(FEntries)].GroupEnd := True;
    RefreshMenus(True);
  end;
end;

procedure TAtlasBarCustomizer.SetAvailable(const AId: string; const AAvailable: TFunc<Boolean>);
var
  mIndex: Integer;
begin
  mIndex := IndexOf(AId);
  if mIndex >= 0 then
  begin
    FEntries[mIndex].Available := AAvailable;
  end;
end;

procedure TAtlasBarCustomizer.SetOnHide(const AId: string; const AOnHide: TProc);
var
  mIndex: Integer;
begin
  mIndex := IndexOf(AId);
  if mIndex >= 0 then
  begin
    FEntries[mIndex].OnHide := AOnHide;
  end;
end;

procedure TAtlasBarCustomizer.AddBars(const ABars: array of TWinControl);
var
  mBar: TWinControl;
begin
  for mBar in ABars do
  begin
    FBars := FBars + [mBar];
    AttachMenu(mBar);
  end;
end;

procedure TAtlasBarCustomizer.AttachMenu(AControl: TControl);
begin
  if TControlAccess(AControl).PopupMenu = nil then
  begin
    TControlAccess(AControl).PopupMenu := FBarMenu;
  end;
end;

function TAtlasBarCustomizer.AddToMenu(AMenu: TPopupMenu; AIndex: Integer): TMenuItem;
begin
  Result := TMenuItem.Create(AMenu);
  Result.Caption := Text(TAtlasBarTextId.CustomizeBar);
  if (AIndex < 0) or (AIndex > AMenu.Items.Count) then
  begin
    AMenu.Items.Add(Result);
  end
  else
  begin
    AMenu.Items.Insert(AIndex, Result);
  end;
  // Das Menü kann vor dem Customizer gehen (Kontextmenü der Liste): dann aus FSubMenus (Notification).
  Result.FreeNotification(Self);
  FSubMenus := FSubMenus + [Result];
  RefreshMenus(True);
end;

procedure TAtlasBarCustomizer.Notification(AComponent: TComponent; AOperation: TOperation);
var
  mIndex: Integer;
begin
  inherited Notification(AComponent, AOperation);
  if AOperation <> opRemove then
  begin
    Exit;
  end;
  for mIndex := High(FSubMenus) downto 0 do
  begin
    if FSubMenus[mIndex] = AComponent then
    begin
      Delete(FSubMenus, mIndex, 1);
    end;
  end;
end;

procedure TAtlasBarCustomizer.RefreshMenus(ARebuild: Boolean);
var
  mSub, mItem: TMenuItem;
  mIndex: Integer;
begin
  for mSub in FSubMenus do
  begin
    if ARebuild then
    begin
      FillSubMenu(mSub, FEntries, ToggleClick, ShowAllClick);
    end;
    for mIndex := 0 to mSub.Count - 1 do
    begin
      mItem := mSub.Items[mIndex];
      if not mItem.IsLine and (mItem.Tag >= 0) and (mItem.Tag <= High(FEntries)) then
      begin
        mItem.Checked := not IsHidden(FEntries[mItem.Tag].Id);
        mItem.Enabled := IsAvailable(FEntries[mItem.Tag]);
      end;
    end;
  end;
end;

procedure TAtlasBarCustomizer.BarMenuPopup(Sender: TObject);
begin
  RefreshMenus(False);
end;

procedure TAtlasBarCustomizer.ToggleClick(Sender: TObject);
begin
  SetHidden(TAtlasItemList.Toggle(IdsOf(FEntries), FHidden, FEntries[(Sender as TMenuItem).Tag].Id));
end;

procedure TAtlasBarCustomizer.ShowAllClick(Sender: TObject);
begin
  SetHidden(nil);
end;

procedure TAtlasBarCustomizer.ResetHidden;
var
  mEntry: TEntry;
begin
  for mEntry in FEntries do
  begin
    if Assigned(mEntry.OnHide) and IsHidden(mEntry.Id) then
    begin
      mEntry.OnHide();
    end;
  end;
end;

procedure TAtlasBarCustomizer.SetHidden(const AHidden: TArray<string>);
begin
  FHidden := TAtlasItemList.Parse(IdsOf(FEntries), string.Join(TAtlasItemList.cDelimiter, AHidden));
  ResetHidden;
  Apply;
  if Assigned(FStore.Save) then
  begin
    FStore.Save(string.Join(TAtlasItemList.cDelimiter, FHidden));
  end;
  if Assigned(FOnChanged) then
  begin
    FOnChanged();
  end;
end;

procedure TAtlasBarCustomizer.SetStore(const AStore: TAtlasBarStore);
begin
  FStore := AStore;
end;

procedure TAtlasBarCustomizer.Load;
var
  mText: string;
begin
  mText := '';
  if Assigned(FStore.Load) then
  begin
    mText := FStore.Load();
  end;
  FHidden := TAtlasItemList.Parse(IdsOf(FEntries), mText);
  ResetHidden;
  Apply;
end;

function TAtlasBarCustomizer.IsHidden(const AId: string): Boolean;
begin
  Result := TAtlasItemList.Contains(FHidden, AId);
end;

/// <summary>Reihenfolge der gleich ausgerichteten Geschwister von AControl merken, solange alle stehen, wie das
/// Fenster sie gebaut hat (erstes Apply).</summary>
procedure TAtlasBarCustomizer.TakeOrder(AControl: TControl);
var
  mOrder: TOrder;
  mIndex, mInner: Integer;
  mSwap: TControl;
begin
  if (AControl.Parent = nil) or not (AControl.Align in [alTop, alBottom]) then
  begin
    Exit;
  end;
  for mOrder in FOrders do
  begin
    if mOrder.Parent = AControl.Parent then
    begin
      Exit;
    end;
  end;
  mOrder.Parent := AControl.Parent;
  mOrder.Controls := nil;
  for mIndex := 0 to AControl.Parent.ControlCount - 1 do
  begin
    if AControl.Parent.Controls[mIndex].Align in [alTop, alBottom] then
    begin
      mOrder.Controls := mOrder.Controls + [AControl.Parent.Controls[mIndex]];
    end;
  end;
  for mIndex := 1 to High(mOrder.Controls) do
  begin
    mInner := mIndex;
    while (mInner > 0) and (mOrder.Controls[mInner - 1].Top > mOrder.Controls[mInner].Top) do
    begin
      mSwap := mOrder.Controls[mInner - 1];
      mOrder.Controls[mInner - 1] := mOrder.Controls[mInner];
      mOrder.Controls[mInner] := mSwap;
      Dec(mInner);
    end;
  end;
  FOrders := FOrders + [mOrder];
end;

/// <summary>Top für AControl in der gemerkten Reihenfolge AControls: knapp über dem nächsten sichtbaren Nachbarn
/// gleicher Ausrichtung, ohne ihn ans Ende.</summary>
function TopInOrder(const AControls: TArray<TControl>; AControl: TControl): Integer;
var
  mIndex: Integer;
  mFound: Boolean;
begin
  Result := AControl.Parent.ClientHeight;
  mFound := False;
  for mIndex := 0 to High(AControls) do
  begin
    if AControls[mIndex] = AControl then
    begin
      mFound := True;
    end
    else if mFound and AControls[mIndex].Visible and (AControls[mIndex].Align = AControl.Align) then
    begin
      Exit(AControls[mIndex].Top - 1);
    end;
  end;
end;

/// <summary>AControl zeigen oder verbergen; alTop/alBottom vor dem Zeigen vor das nächste sichtbare Geschwister
/// seiner gemerkten Reihenfolge setzen, sonst stellt die VCL es ans Ende.</summary>
procedure TAtlasBarCustomizer.SetShown(AControl: TControl; AShown: Boolean);
var
  mOrder: TOrder;
begin
  if AControl.Visible = AShown then
  begin
    Exit;
  end;
  if AShown and (AControl.Align in [alTop, alBottom]) then
  begin
    // An den alten Platz: knapp über den nächsten sichtbaren Nachbarn gleicher Ausrichtung, sonst ans Ende.
    for mOrder in FOrders do
    begin
      if mOrder.Parent <> AControl.Parent then
      begin
        Continue;
      end;
      AControl.Top := TopInOrder(mOrder.Controls, AControl);
      Break;
    end;
  end;
  AControl.Visible := AShown;
end;

procedure TAtlasBarCustomizer.Apply;
var
  mIndex: Integer;
  mControl: TControl;
  mBar: TWinControl;
  mAny: Boolean;
begin
  for mIndex := 0 to High(FEntries) do
  begin
    for mControl in FEntries[mIndex].Controls do
    begin
      TakeOrder(mControl);
    end;
  end;
  for mBar in FBars do
  begin
    TakeOrder(mBar);
  end;
  for mIndex := 0 to High(FEntries) do
  begin
    for mControl in FEntries[mIndex].Controls do
    begin
      SetShown(mControl, IsAvailable(FEntries[mIndex]) and not IsHidden(FEntries[mIndex].Id));
    end;
  end;
  for mBar in FBars do
  begin
    mAny := False;
    for mIndex := 0 to mBar.ControlCount - 1 do
    begin
      mAny := mAny or mBar.Controls[mIndex].Visible;
    end;
    SetShown(mBar, mAny);
  end;
  RefreshMenus(False);
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.Vcl.Controls.BarCustomizer', cTexts);

end.
