/// <summary>Werkzeuge mit eigenem Knopf in der Designer-Leiste.</summary>
/// <remarks>
/// An einer Stelle für die Befehle der Leiste (TAtlasIdeDesignerCommands,
/// #734 ff.): Ein Klick
/// auf das Symbol schaltet das Werkzeug ein und aus (gedrückt = an), der Pfeil
/// öffnet sein Menü. Der Takt der Leiste lässt die Werkzeuge der Auswahl im
/// Designer folgen.
/// - Abstandsgriffe (#734, designer.gapHandles, TAtlasIdeGapHandles).
/// - Gemeinsame Größengriffe (#737, designer.multiResize, TAtlasIdeMultiResize).
/// - Schnellleiste über einer Mehrfachauswahl (#735, designer.selectionBar,
///   TAtlasIdeSelectionBar).
/// - Lupe (#743, designer.magnifier, TAtlasIdeMagnifier).
/// - Eigenschaften suchen (#524, designer.propertySearch,
///   TAtlasIdePropertySearch): Knopf ohne Menü, öffnet den Dialog.
/// - Verwendungen im Code (#750, designer.usages, TAtlasIdeDesignerUsages):
///   Knopf ohne Menü; der Takt führt Taste und Zähler im Statusfeld nach.
/// - Rückgängig im Designer (#1887, designer.undo, experimentell,
///   TAtlasIdeDesignerUndo): Symbol nimmt den letzten Schritt zurück, der
///   Pfeil listet die Schritte; der Takt meldet Strg+Z an und ab.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.Tools;

interface

uses
  System.SysUtils,
  System.Types,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Designer.Forms.Hosting.Context,
  Atlas.IDE.Designer.Forms.Hosting.BarView,
  Atlas.IDE.Designer.Forms.Hosting.HandleTool,
  Atlas.IDE.Designer.Forms.Hosting.PropertyPainter,
  Atlas.IDE.Designer.Forms.Hosting.GapHandles,
  Atlas.IDE.Designer.Forms.Hosting.MultiResize,
  Atlas.IDE.Designer.Forms.Hosting.SelectionBar,
  Atlas.IDE.Designer.Forms.Hosting.Magnifier,
  Atlas.IDE.Designer.Forms.Hosting.Undo,
  Atlas.IDE.Designer.Forms.Hosting.PropertySearch,
  Atlas.IDE.Designer.Forms.Hosting.Usages;

type
  TAtlasIdeDesignerTools = class
  private
    FGaps: TAtlasIdeGapHandles;
    FResize: TAtlasIdeMultiResize;
    FBar: TAtlasIdeSelectionBar;
    FMagnifier: TAtlasIdeMagnifier;
    FUndo: TAtlasIdeDesignerUndo;
    /// <summary>Eigenschaften suchen; gehört der Composition des Moduls.</summary>
    FSearch: TAtlasIdePropertySearch;
    /// <summary>Verwendungen im Code; gehört der Composition des Moduls.</summary>
    FUsages: TAtlasIdeDesignerUsages;
    /// <summary>Werkzeug mit Griffen zum Knopf AId; nil ohne.</summary>
    function HandleToolOf(const AId: string): TAtlasIdeHandleTool;
  public
    /// <summary>AOnMessage: Zeile in der Meldungsansicht; APainter: Format-Pinsel für die Schnellleiste. ASearch und
    /// AUsages gehören dem Aufrufer und leben länger als die Werkzeuge.</summary>
    constructor Create(AContext: TAtlasDesignerContext; const AOnMessage: TProc<string>;
      APainter: TAtlasIdePropertyPainter; ASearch: TAtlasIdePropertySearch; AUsages: TAtlasIdeDesignerUsages);
    destructor Destroy; override;
    /// <summary>Knöpfe nach den Einstellungen.</summary>
    function Buttons(const ASettings: TAtlasPluginSettings): TArray<TAtlasDesignerButton>;
    /// <summary>Klick auf das Symbol des Knopfs AId; False, wenn er nicht hierher gehört.</summary>
    function Toggle(const AId: string): Boolean;
    /// <summary>Gehört der Knopf AId mit Menü hierher?</summary>
    function HasMenu(const AId: string): Boolean;
    /// <summary>Menü des Knopfs AId an APoint (Bildschirm).</summary>
    procedure Popup(const AId: string; const APoint: TPoint);
    /// <summary>Takt der Leiste, solange sie gezeigt wird.</summary>
    procedure Tick;
    /// <summary>Alles ausblenden (Leiste aus, Designer weg).</summary>
    procedure Hide;
    /// <summary>Übernimmt die Farben der IDE in alle Werkzeuge.</summary>
    procedure ApplyTheme;
  end;

implementation

{ TAtlasIdeDesignerTools }

constructor TAtlasIdeDesignerTools.Create(AContext: TAtlasDesignerContext; const AOnMessage: TProc<string>;
  APainter: TAtlasIdePropertyPainter; ASearch: TAtlasIdePropertySearch; AUsages: TAtlasIdeDesignerUsages);
begin
  inherited Create;
  FSearch := ASearch;
  FUsages := AUsages;
  FGaps := TAtlasIdeGapHandles.Create(AContext, AOnMessage);
  FResize := TAtlasIdeMultiResize.Create(AContext, TAtlasIdeMultiResize.cId, AOnMessage);
  FBar := TAtlasIdeSelectionBar.Create(AContext, AOnMessage, APainter);
  FMagnifier := TAtlasIdeMagnifier.Create(AContext, AOnMessage);
  FUndo := TAtlasIdeDesignerUndo.Create(AContext, AOnMessage);
end;

destructor TAtlasIdeDesignerTools.Destroy;
begin
  FUndo.Free;
  FMagnifier.Free;
  FBar.Free;
  FResize.Free;
  FGaps.Free;
  inherited Destroy;
end;

function TAtlasIdeDesignerTools.HandleToolOf(const AId: string): TAtlasIdeHandleTool;
begin
  Result := nil;
  if SameText(AId, TAtlasIdeGapHandles.cId) then
  begin
    Result := FGaps;
  end
  else if SameText(AId, TAtlasIdeMultiResize.cId) then
  begin
    Result := FResize;
  end;
end;

function TAtlasIdeDesignerTools.Buttons(const ASettings: TAtlasPluginSettings): TArray<TAtlasDesignerButton>;
begin
  Result := nil;
  if TAtlasIdeGapHandles.Available(ASettings) then
  begin
    Result := Result + [FGaps.Button];
  end;
  if TAtlasIdeMultiResize.Available(ASettings) then
  begin
    Result := Result + [FResize.Button];
  end;
  if TAtlasIdeSelectionBar.Available(ASettings) then
  begin
    Result := Result + [FBar.Button];
  end;
  if TAtlasIdeMagnifier.Available(ASettings) then
  begin
    Result := Result + [FMagnifier.Button];
  end;
  if TAtlasIdePropertySearch.Available(ASettings) then
  begin
    Result := Result + [TAtlasIdePropertySearch.Button];
  end;
  if TAtlasIdeDesignerUsages.Available(ASettings) then
  begin
    Result := Result + [TAtlasIdeDesignerUsages.Button];
  end;
  if TAtlasIdeDesignerUndo.Available(ASettings) then
  begin
    Result := Result + [FUndo.Button];
  end;
end;

function TAtlasIdeDesignerTools.Toggle(const AId: string): Boolean;
var
  mTool: TAtlasIdeHandleTool;
begin
  if SameText(AId, TAtlasIdeSelectionBar.cId) then
  begin
    FBar.Toggle;
    Exit(True);
  end;
  if SameText(AId, TAtlasIdeMagnifier.cId) then
  begin
    FMagnifier.Toggle;
    Exit(True);
  end;
  mTool := HandleToolOf(AId);
  Result := mTool <> nil;
  if Result then
  begin
    mTool.Toggle;
  end
  else if SameText(AId, TAtlasIdePropertySearch.cId) then
  begin
    FSearch.Run(True);
    Result := True;
  end
  else if SameText(AId, TAtlasIdeDesignerUsages.cId) then
  begin
    FUsages.Run;
    Result := True;
  end
  else if SameText(AId, TAtlasIdeDesignerUndo.cId) then
  begin
    FUndo.Undo;
    Result := True;
  end;
end;

function TAtlasIdeDesignerTools.HasMenu(const AId: string): Boolean;
begin
  Result := (HandleToolOf(AId) <> nil) or SameText(AId, TAtlasIdeSelectionBar.cId) or
    SameText(AId, TAtlasIdeMagnifier.cId) or SameText(AId, TAtlasIdeDesignerUndo.cId);
end;

procedure TAtlasIdeDesignerTools.Popup(const AId: string; const APoint: TPoint);
var
  mTool: TAtlasIdeHandleTool;
begin
  mTool := HandleToolOf(AId);
  if mTool <> nil then
  begin
    mTool.Popup(APoint);
  end
  else if SameText(AId, TAtlasIdeSelectionBar.cId) then
  begin
    FBar.Popup(APoint);
  end
  else if SameText(AId, TAtlasIdeMagnifier.cId) then
  begin
    FMagnifier.Popup(APoint);
  end
  else if SameText(AId, TAtlasIdeDesignerUndo.cId) then
  begin
    FUndo.Popup(APoint);
  end;
end;

procedure TAtlasIdeDesignerTools.Tick;
begin
  FGaps.Tick;
  FResize.Tick;
  FBar.Tick;
  FMagnifier.Tick;
  FUsages.Tick;
  FUndo.Tick;
end;

procedure TAtlasIdeDesignerTools.Hide;
begin
  FGaps.Hide;
  FResize.Hide;
  FBar.Hide;
  FMagnifier.Hide;
  FUsages.Hide;
  FUndo.Hide;
end;

procedure TAtlasIdeDesignerTools.ApplyTheme;
begin
  FGaps.ApplyTheme;
  FResize.ApplyTheme;
  FBar.ApplyTheme;
  FMagnifier.ApplyTheme;
end;

end.
