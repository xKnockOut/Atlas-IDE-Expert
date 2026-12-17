/// <summary>Andocken auf der Seite einer Aktivitätsleiste: wo ein Fenster liegt, aus den Namen seiner
/// Gastgeber.</summary>
/// <remarks>
/// Aktivitätsleisten (#3055), Andocken auf der Seite einer Leiste ohne VCL und OTA: Wo ein Fenster gerade liegt,
/// ergibt sich aus den Namen seiner Gastgeber von innen nach außen (Probe im Issue): Der linke Dockbereich des
/// Editorfensters heißt DockLeftPanel (eingeklappt als Reiter in LeftDockTabSet), der rechte DockRightPanel bzw.
/// RightTabDock. Liegt EditWindow_0 in der Kette ohne einen der beiden, ist das Fenster anderswo im Hauptfenster
/// angedockt (unten, in der Mitte); fehlt EditWindow_0 (auch ohne Gastgeber), schwebt es. Ohne Fenster ist die Lage
/// None. Andocken muss ein Fenster nur, wenn es nicht schon
/// auf der gewünschten Seite liegt.
/// </remarks>
unit Atlas.Plugin.ActivityBar.Docking;

interface

uses
  Atlas.Plugin.ActivityBar.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>Lage eines Fensters: unbekannt (keins), schwebend, links, rechts, anderswo im Hauptfenster.</summary>
  TAtlasActivityDockPlace = (None, Floating, Left, Right, Elsewhere);
{$SCOPEDENUMS OFF}

  TAtlasActivityDocking = class
  public const
    cEditWindow = 'EditWindow_0';
    cLeftPanel = 'DockLeftPanel';
    cLeftTabs = 'LeftDockTabSet';
    cRightPanel = 'DockRightPanel';
    cRightTabs = 'RightTabDock';
  public
    /// <summary>Lage eines Fensters aus den Namen seiner Gastgeber von innen nach außen.</summary>
    class function PlaceOf(const AHostNames: TArray<string>): TAtlasActivityDockPlace; static;
    /// <summary>Name des Dockbereichs der Seite ASide.</summary>
    class function PanelName(ASide: TAtlasActivitySide): string; static;
    /// <summary>Ein Fenster in APlace muss für die Seite ASide angedockt werden (es gibt eins und es liegt nicht
    /// schon dort). Ein Fenster, das der Nutzer als nicht andockbar eingestellt hat (ADockable False, Eintrag
    /// „Andockbar“ im Fenstermenü), wird nie angedockt.</summary>
    class function NeedsDock(APlace: TAtlasActivityDockPlace; ASide: TAtlasActivitySide;
      ADockable: Boolean): Boolean; static;
  end;

implementation

uses
  System.SysUtils;

class function TAtlasActivityDocking.PlaceOf(const AHostNames: TArray<string>): TAtlasActivityDockPlace;
var
  mName: string;
begin
  for mName in AHostNames do
  begin
    if SameText(mName, cLeftPanel) or SameText(mName, cLeftTabs) then
    begin
      Exit(TAtlasActivityDockPlace.Left);
    end;
    if SameText(mName, cRightPanel) or SameText(mName, cRightTabs) then
    begin
      Exit(TAtlasActivityDockPlace.Right);
    end;
    if SameText(mName, cEditWindow) then
    begin
      Exit(TAtlasActivityDockPlace.Elsewhere);
    end;
  end;
  Result := TAtlasActivityDockPlace.Floating;
end;

class function TAtlasActivityDocking.PanelName(ASide: TAtlasActivitySide): string;
begin
  if ASide = TAtlasActivitySide.Right then
  begin
    Result := cRightPanel;
  end
  else
  begin
    Result := cLeftPanel;
  end;
end;

class function TAtlasActivityDocking.NeedsDock(APlace: TAtlasActivityDockPlace; ASide: TAtlasActivitySide;
  ADockable: Boolean): Boolean;
begin
  if not ADockable then
  begin
    Exit(False);
  end;
  case APlace of
    TAtlasActivityDockPlace.None:
      Result := False;
    TAtlasActivityDockPlace.Left:
      Result := ASide <> TAtlasActivitySide.Left;
    TAtlasActivityDockPlace.Right:
      Result := ASide <> TAtlasActivitySide.Right;
  else
    Result := True;
  end;
end;

end.
