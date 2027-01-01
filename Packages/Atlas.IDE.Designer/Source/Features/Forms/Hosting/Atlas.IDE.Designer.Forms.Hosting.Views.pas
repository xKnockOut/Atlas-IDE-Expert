/// <summary>Eigene Knöpfe der Designer-Leiste für die größeren Designer-Funktionen.</summary>
/// <remarks>
/// An einer Stelle für TAtlasIdeDesignerCommands (#605 ff.); jede Funktion
/// hat einen eigenen Knopf und eine eigene Einstellung, damit sie nicht mit
/// dem Menü „Anordnen“ kollidiert:
/// - Abstände messen (#605, designer.measureDistances und
///   designer.measureAltKey, TAtlasIdeDesignerMeasure): Schalter.
/// - Größe ausprobieren (#606, designer.resizePreview, TAtlasIdeResizePreview):
///   Fenster mit der Probegröße.
/// - Skalierung und Texte (#607, designer.scalePreview, TAtlasIdeScalePreview):
///   Fenster mit Skalierung, Bildschirm und langen Texten.
/// - Sprechende Namen (#608, designer.nameSuggest, TAtlasIdeNameSuggest):
///   Dialog mit Vorschlägen für Standardnamen.
/// - Atlas-Struktur (#609, designer.structure, TAtlasIdeStructure):
///   andockbares Fenster mit Baum, Gruppen und Verknüpfungen.
/// - Datenbindung (#610, designer.dataBindings, TAtlasIdeDataBindings):
///   Brotkrumenleiste mit dem Datenkonstrukt der Auswahl unter dem Designer.
/// - In Frame auslagern (#611, designer.extractFrame, TAtlasIdeExtractFrame):
///   Dialog mit Vorschau je Datei.
/// - Ereignis-Karte (#612, designer.eventMap, TAtlasIdeEventMap): andockbares
///   Fenster mit allen Ereignissen des Formulars.
/// Die beiden andockbaren Fenster öffnet Present auch aus dem Hauptmenü
/// (Ansicht › Atlas › Designer, Atlas › Designer).
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.Views;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.ActivityBar.Contract,
  Atlas.IDE.Designer.Forms.Contract.Throttles,
  Atlas.IDE.Designer.Forms.Hosting.Context,
  Atlas.IDE.Designer.Forms.Hosting.BarView,
  Atlas.IDE.Designer.Forms.Hosting.Measure,
  Atlas.IDE.Designer.Forms.Hosting.NameSuggest,
  Atlas.IDE.Designer.Forms.Hosting.Structure,
  Atlas.IDE.Designer.Forms.Hosting.DataBindings,
  Atlas.IDE.Designer.Forms.Hosting.ExtractFrame,
  Atlas.IDE.Designer.Forms.Hosting.EventMap,
  Atlas.IDE.Designer.Forms.Hosting.ResizePreview,
  Atlas.IDE.Designer.Forms.Hosting.ScalePreview;

type
  TAtlasIdeDesignerViews = class
  private
    FMeasure: TAtlasIdeDesignerMeasure;
    FResize: TAtlasIdeResizePreview;
    FScale: TAtlasIdeScalePreview;
    FNames: TAtlasIdeNameSuggest;
    FStructure: TAtlasIdeStructure;
    FBindings: TAtlasIdeDataBindings;
    FExtract: TAtlasIdeExtractFrame;
    FEvents: TAtlasIdeEventMap;
  public
    /// <summary>AOnMessage: Zeile in der Meldungsansicht; AThrottles: Takte der andockbaren Fenster.</summary>
    constructor Create(AContext: TAtlasDesignerContext; const AOnMessage: TProc<string>;
      const AThrottles: TAtlasDesignerThrottles);
    destructor Destroy; override;
    /// <summary>Knöpfe nach den Einstellungen.</summary>
    function Buttons(const ASettings: TAtlasPluginSettings): TArray<TAtlasDesignerButton>;
    /// <summary>Klick auf den Knopf AId ohne Menü; False, wenn er nicht hierher gehört.</summary>
    function Run(const AId: string): Boolean;
    /// <summary>Andockbares Fenster AId (Atlas-Struktur, Ereignis-Karte) aus dem Hauptmenü öffnen oder nach vorn
    /// holen; False, wenn AId kein solches Fenster ist.</summary>
    function Present(const AId: string): Boolean;
    /// <summary>Andockbares Fenster AId zu sehen (Aktivitätsleiste, #3055); False ohne solches Fenster.</summary>
    function ViewShown(const AId: string): Boolean;
    /// <summary>Andockbares Fenster AId schließen; False ohne solches Fenster.</summary>
    function HideView(const AId: string): Boolean;
    /// <summary>Andockbares Fenster AId auf der Seite ASide andocken; False ohne solches Fenster.</summary>
    function DockView(const AId: string; ASide: TAtlasActivitySide): Boolean;
    /// <summary>Übernimmt die Farben der IDE in alle Funktionen.</summary>
    procedure ApplyTheme;
  end;

implementation

uses
  Atlas.IDE.Designer.Forms.Hosting.Pulse,
  Atlas.IDE.Designer.Forms.Hosting.Settings;

{ TAtlasIdeDesignerViews }

constructor TAtlasIdeDesignerViews.Create(AContext: TAtlasDesignerContext; const AOnMessage: TProc<string>;
  const AThrottles: TAtlasDesignerThrottles);
begin
  inherited Create;
  FMeasure := TAtlasIdeDesignerMeasure.Create(AContext);
  FResize := TAtlasIdeResizePreview.Create(AContext, AOnMessage);
  FScale := TAtlasIdeScalePreview.Create(AContext, AOnMessage);
  FNames := TAtlasIdeNameSuggest.Create(AContext, AOnMessage);
  FStructure := TAtlasIdeStructure.Create(AContext, AOnMessage, TAtlasDesignerPulse.Create(AThrottles.Structure));
  FBindings := TAtlasIdeDataBindings.Create(AContext);
  FExtract := TAtlasIdeExtractFrame.Create(AContext, AOnMessage);
  FEvents := TAtlasIdeEventMap.Create(AContext, AOnMessage, TAtlasDesignerPulse.Create(AThrottles.EventMap));
end;

destructor TAtlasIdeDesignerViews.Destroy;
begin
  FEvents.Free;
  FExtract.Free;
  FBindings.Free;
  FStructure.Free;
  FNames.Free;
  FScale.Free;
  FResize.Free;
  FMeasure.Free;
  inherited Destroy;
end;

function TAtlasIdeDesignerViews.Buttons(const ASettings: TAtlasPluginSettings): TArray<TAtlasDesignerButton>;
var
  mDesigner: TAtlasDesignerValues;
  mAll: TArray<TAtlasDesignerButton>;
  mButton: TAtlasDesignerButton;
begin
  mDesigner := TAtlasDesignerSettings.From(ASettings);
  Result := nil;
  mAll := [FMeasure.Button(mDesigner), FResize.Button(mDesigner), FScale.Button(mDesigner),
    FNames.Button(mDesigner), FStructure.Button(mDesigner), FBindings.Button(mDesigner),
    FExtract.Button(mDesigner), FEvents.Button(mDesigner)];
  for mButton in mAll do
  begin
    if mButton.Id <> '' then
    begin
      Result := Result + [mButton];
    end;
  end;
end;

function TAtlasIdeDesignerViews.Run(const AId: string): Boolean;
begin
  Result := True;
  if SameText(AId, TAtlasIdeDesignerMeasure.cId) then
  begin
    FMeasure.Toggle;
  end
  else if SameText(AId, TAtlasIdeResizePreview.cId) then
  begin
    FResize.Toggle;
  end
  else if SameText(AId, TAtlasIdeScalePreview.cId) then
  begin
    FScale.Toggle;
  end
  else if SameText(AId, TAtlasIdeNameSuggest.cId) then
  begin
    FNames.Run;
  end
  else if SameText(AId, TAtlasIdeStructure.cId) then
  begin
    FStructure.Toggle;
  end
  else if SameText(AId, TAtlasIdeDataBindings.cId) then
  begin
    FBindings.Toggle;
  end
  else if SameText(AId, TAtlasIdeExtractFrame.cId) then
  begin
    FExtract.Run;
  end
  else if SameText(AId, TAtlasIdeEventMap.cId) then
  begin
    FEvents.Toggle;
  end
  else
  begin
    Result := False;
  end;
end;

function TAtlasIdeDesignerViews.Present(const AId: string): Boolean;
begin
  Result := True;
  if SameText(AId, TAtlasIdeStructure.cId) then
  begin
    FStructure.Present;
  end
  else if SameText(AId, TAtlasIdeEventMap.cId) then
  begin
    FEvents.Present;
  end
  else
  begin
    Result := False;
  end;
end;

function TAtlasIdeDesignerViews.ViewShown(const AId: string): Boolean;
begin
  Result := (SameText(AId, TAtlasIdeStructure.cId) and FStructure.IsShown) or
    (SameText(AId, TAtlasIdeEventMap.cId) and FEvents.IsShown);
end;

function TAtlasIdeDesignerViews.HideView(const AId: string): Boolean;
begin
  Result := True;
  if SameText(AId, TAtlasIdeStructure.cId) then
  begin
    FStructure.HideWindow;
  end
  else if SameText(AId, TAtlasIdeEventMap.cId) then
  begin
    FEvents.HideWindow;
  end
  else
  begin
    Result := False;
  end;
end;

function TAtlasIdeDesignerViews.DockView(const AId: string; ASide: TAtlasActivitySide): Boolean;
begin
  Result := True;
  if SameText(AId, TAtlasIdeStructure.cId) then
  begin
    FStructure.DockTo(ASide);
  end
  else if SameText(AId, TAtlasIdeEventMap.cId) then
  begin
    FEvents.DockTo(ASide);
  end
  else
  begin
    Result := False;
  end;
end;

procedure TAtlasIdeDesignerViews.ApplyTheme;
begin
  FMeasure.ApplyTheme;
  FStructure.ApplyTheme;
  FBindings.ApplyTheme;
  FEvents.ApplyTheme;
end;

end.
