/// <summary>Befehle der Designer-Leiste für Auswahl und Anordnen in der IDE.</summary>
/// <remarks>
/// Befehle der Designer-Leiste für Auswahl und Anordnen in der IDE, an einer
/// Stelle für die Leiste (Atlas.IDE.Designer.Forms.Hosting.Bar):
/// - Menüknöpfe „Gleiche auswählen“ (#738, mit den Auswahlsätzen #739,
///   TAtlasIdeDesignerSelect) und „Anordnen“ (#730 ff.,
///   TAtlasIdeDesignerArrange); Symbol und Pfeil öffnen das Menü.
/// - Tasten im Designer: Auswahlsätze und räumliche Navigation (#745,
///   TAtlasIdeDesignerNavigate), angemeldet nur, solange ein Designer gezeigt
///   wird.
/// - Werkzeuge mit eigenem Knopf (#734 ff., TAtlasIdeDesignerTools): Symbol
///   schaltet ein und aus, Pfeil öffnet das Menü; sie folgen dem Takt der
///   Leiste (Tick).
/// - Designer-Ansichten mit eigenem Knopf ohne Menü (#605 ff.,
///   TAtlasIdeDesignerViews): Abstände messen, Größe ausprobieren, Skalierung
///   und Texte; ein Klick schaltet bzw. öffnet.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.Commands;

interface

uses
  System.SysUtils,
  System.Types,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Designer.Forms.Hosting.Context,
  Atlas.IDE.Designer.Forms.Hosting.BarView,
  Atlas.IDE.Designer.Forms.Hosting.Select,
  Atlas.IDE.Designer.Forms.Hosting.Arrange,
  Atlas.IDE.Designer.Forms.Hosting.Navigate,
  Atlas.IDE.Designer.Forms.Contract.Throttles,
  Atlas.IDE.Designer.Forms.Hosting.Tools,
  Atlas.IDE.Designer.Forms.Hosting.PropertySearch,
  Atlas.IDE.Designer.Forms.Hosting.Usages,
  Atlas.IDE.Designer.Forms.Hosting.Views;

type
  TAtlasIdeDesignerCommands = class
  public const
    cIdSelect = 'selectSimilar';
    cIdArrange = 'arrange';
  private
    FSelect: TAtlasIdeDesignerSelect;
    FArrange: TAtlasIdeDesignerArrange;
    FNavigate: TAtlasIdeDesignerNavigate;
    FTools: TAtlasIdeDesignerTools;
    FViews: TAtlasIdeDesignerViews;
  public
    /// <summary>AOnMessage: Zeile in der Meldungsansicht; AThrottles: Takte der andockbaren Fenster. ASearch
    /// und AUsages gehören dem Aufrufer und leben länger als die Befehle.</summary>
    constructor Create(AContext: TAtlasDesignerContext; const AOnMessage: TProc<string>;
      const AThrottles: TAtlasDesignerThrottles; ASearch: TAtlasIdePropertySearch; AUsages: TAtlasIdeDesignerUsages);
    destructor Destroy; override;
    /// <summary>Menüknöpfe nach den Einstellungen.</summary>
    function Buttons(const ASettings: TAtlasPluginSettings): TArray<TAtlasDesignerButton>;
    /// <summary>Gehört der Knopf AId hierher (Klick auf das Symbol öffnet das Menü)?</summary>
    function Handles(const AId: string): Boolean;
    /// <summary>Hat der Knopf AId ein Menü von hier (Pfeil)?</summary>
    function HasMenu(const AId: string): Boolean;
    /// <summary>Klick auf das Symbol eines Werkzeugs; False, wenn der Knopf nicht hierher gehört.</summary>
    function Execute(const AId: string): Boolean;
    /// <summary>Andockbares Fenster AId aus dem Hauptmenü öffnen oder nach vorn holen; False ohne solches.</summary>
    function Present(const AId: string): Boolean;
    /// <summary>Knöpfe mit andockbarem Fenster (Atlas-Struktur, Ereignis-Karte) für die Aktivitätsleiste.</summary>
    property Views: TAtlasIdeDesignerViews read FViews;
    /// <summary>Takt der Leiste, solange sie gezeigt wird.</summary>
    procedure Tick;
    /// <summary>Fenster der Werkzeuge ausblenden (Leiste aus).</summary>
    procedure Hide;
    /// <summary>Menü des Knopfs AId an APoint (Bildschirm).</summary>
    procedure Popup(const AId: string; const APoint: TPoint);
    /// <summary>Tasten an- oder abmelden (Designer gezeigt).</summary>
    procedure UpdateKeys(AWanted: Boolean);
    /// <summary>Übernimmt das IDE-Thema in die Werkzeuge und Ansichten.</summary>
    procedure ApplyTheme;
    /// <summary>Wie ApplyTheme, aber ohne die andockbaren Fenster (Atlas-Struktur, Ereignis-Karte …): für geänderte
    /// Einstellungen, die deren Thema nicht berühren.</summary>
    procedure ApplyToolTheme;
  end;

implementation

uses
  Atlas.Plugin.Toolbar.Icons,
  Atlas.IDE.Designer.Forms.Hosting.Settings,
  Atlas.IDE.Designer.Forms.Hosting.Texts;

{ TAtlasIdeDesignerCommands }

constructor TAtlasIdeDesignerCommands.Create(AContext: TAtlasDesignerContext; const AOnMessage: TProc<string>;
  const AThrottles: TAtlasDesignerThrottles; ASearch: TAtlasIdePropertySearch; AUsages: TAtlasIdeDesignerUsages);
begin
  inherited Create;
  FSelect := TAtlasIdeDesignerSelect.Create(AContext, AOnMessage);
  FArrange := TAtlasIdeDesignerArrange.Create(AContext, AOnMessage);
  FNavigate := TAtlasIdeDesignerNavigate.Create(AContext);
  FTools := TAtlasIdeDesignerTools.Create(AContext, AOnMessage, FArrange.Painter, ASearch, AUsages);
  FViews := TAtlasIdeDesignerViews.Create(AContext, AOnMessage, AThrottles);
end;

destructor TAtlasIdeDesignerCommands.Destroy;
begin
  FViews.Free;
  FTools.Free;
  FNavigate.Free;
  FArrange.Free;
  FSelect.Free;
  inherited Destroy;
end;

function TAtlasIdeDesignerCommands.Buttons(const ASettings: TAtlasPluginSettings): TArray<TAtlasDesignerButton>;
var
  mButton: TAtlasDesignerButton;
begin
  Result := nil;
  if TAtlasDesignerSettings.From(ASettings).DesignerSelectSimilar or ASettings.DesignerSelectionSets then
  begin
    mButton := TAtlasDesignerButton.Create(cIdSelect, TAtlasToolbarIcon.SelectSimilar,
      TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSelectHint));
    mButton.Menu := True;
    Result := Result + [mButton];
  end;
  if TAtlasIdeDesignerArrange.Available(ASettings) then
  begin
    mButton := TAtlasDesignerButton.Create(cIdArrange, TAtlasToolbarIcon.Arrange,
      TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerArrangeHint));
    mButton.Menu := True;
    Result := Result + [mButton];
  end;
  Result := Result + FTools.Buttons(ASettings) + FViews.Buttons(ASettings);
end;

function TAtlasIdeDesignerCommands.Handles(const AId: string): Boolean;
begin
  Result := SameText(AId, cIdSelect) or SameText(AId, cIdArrange);
end;

function TAtlasIdeDesignerCommands.HasMenu(const AId: string): Boolean;
begin
  Result := Handles(AId) or FTools.HasMenu(AId);
end;

function TAtlasIdeDesignerCommands.Execute(const AId: string): Boolean;
begin
  Result := FTools.Toggle(AId) or FViews.Run(AId);
end;

function TAtlasIdeDesignerCommands.Present(const AId: string): Boolean;
begin
  Result := FViews.Present(AId);
end;

procedure TAtlasIdeDesignerCommands.Tick;
begin
  FTools.Tick;
end;

procedure TAtlasIdeDesignerCommands.Hide;
begin
  FTools.Hide;
end;

procedure TAtlasIdeDesignerCommands.Popup(const AId: string; const APoint: TPoint);
begin
  if FTools.HasMenu(AId) then
  begin
    FTools.Popup(AId, APoint);
  end
  else if SameText(AId, cIdSelect) then
  begin
    FSelect.Popup(APoint);
  end
  else if SameText(AId, cIdArrange) then
  begin
    FArrange.Popup(APoint);
  end;
end;

procedure TAtlasIdeDesignerCommands.UpdateKeys(AWanted: Boolean);
begin
  FSelect.UpdateKeys(AWanted);
  FNavigate.UpdateKeys(AWanted);
  FArrange.UpdateKeys(AWanted);
end;

procedure TAtlasIdeDesignerCommands.ApplyTheme;
begin
  ApplyToolTheme;
  FViews.ApplyTheme;
end;

procedure TAtlasIdeDesignerCommands.ApplyToolTheme;
begin
  FNavigate.ApplyTheme;
  FArrange.ApplyTheme;
  FTools.ApplyTheme;
end;

end.
