/// <summary>Logik der Visualisierer und der eigenen Wertdarstellung für das Hosting: setzt die Logik aus der Root und
/// nimmt sie beim Abmelden zurück.</summary>
/// <remarks>
/// Logik der Visualisierer und der eigenen Wertdarstellung für das Hosting (#3093): füllt TAtlasDebugVisualizersLogic
/// mit TAtlasVisualizers, TAtlasVisualizerFormat, TAtlasVisualizerFlow, TAtlasDisplayRender und TAtlasDisplayRules
/// (Root) und legt sie in TAtlasDebugVisualizersSlot ab. Optionen und Kennung lesen die aktuellen Einstellungen.
/// </remarks>
unit Atlas.IDE.Debugger.Debug.Providers.Visualizers;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Visualizers;

/// <summary>Logik der Visualisierer aus Root.</summary>
function VisualizersLogic: TAtlasDebugVisualizersLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseVisualizersLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseVisualizersLogic;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.Contract.VisualizerKinds,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic,
  Atlas.IDE.Debugger.Debug.Internals.Visualizers,
  Atlas.IDE.Debugger.Debug.Internals.Visualizers.Format,
  Atlas.IDE.Debugger.Debug.Internals.VisualizerFlow,
  Atlas.IDE.Debugger.Debug.Internals.DisplayRules;

/// <summary>Arten, Ersatztexte und Ansichten.</summary>
procedure FillValues(var ALogic: TAtlasDebugVisualizersLogic);
begin
  ALogic.SupportedTypes :=
    function(AKind: TAtlasVisualizerKind): TAtlasVisualizerTypes
    begin
      Result := TAtlasVisualizers.SupportedTypes(AKind);
    end;
  ALogic.KindOfChain :=
    function(const ATypeNames: TArray<string>; out AKind: TAtlasVisualizerKind): Boolean
    begin
      Result := TAtlasVisualizers.KindOfChain(ATypeNames, AKind);
    end;
  ALogic.Replacement :=
    function(AKind: TAtlasVisualizerKind; const AExpression, ATypeName, AEvalResult: string;
      const AOptions: TAtlasVisualizerOptions; const AContext: TAtlasVisualizerContext): string
    begin
      Result := TAtlasVisualizers.Replacement(AKind, AExpression, ATypeName, AEvalResult, AOptions, AContext);
    end;
  ALogic.ObjectSummary :=
    function(const AExpression, ATypeName, AEvalResult: string; const AOptions: TAtlasVisualizerOptions;
      const AContext: TAtlasVisualizerContext): string
    begin
      Result := TAtlasVisualizers.ObjectSummary(AExpression, ATypeName, AEvalResult, AOptions, AContext);
    end;
  ALogic.View :=
    function(AKind: TAtlasVisualizerKind; const AExpression, ATypeName, AEvalResult: string;
      const AOptions: TAtlasVisualizerOptions; const AContext: TAtlasVisualizerContext): TAtlasVisualizerView
    begin
      Result := TAtlasVisualizers.View(AKind, AExpression, ATypeName, AEvalResult, AOptions, AContext);
    end;
end;

/// <summary>Texte, Hex-Zeilen und Farben für das Ansichtsfenster.</summary>
procedure FillFormat(var ALogic: TAtlasDebugVisualizersLogic);
begin
  ALogic.IsStructured :=
    function(const AText: string): Boolean
    begin
      Result := TAtlasVisualizerFormat.IsStructured(AText);
    end;
  ALogic.Unquote :=
    function(const AText: string): string
    begin
      Result := TAtlasVisualizerFormat.Unquote(AText);
    end;
  ALogic.HexLineAt :=
    function(const ABytes: TBytes; ALine: Integer): string
    begin
      Result := TAtlasVisualizerFormat.HexLineAt(ABytes, ALine);
    end;
  ALogic.HexLineCount :=
    function(ALength: Integer): Integer
    begin
      Result := TAtlasVisualizerFormat.HexLineCount(ALength);
    end;
  ALogic.RgbToColor :=
    function(ARgb: Cardinal): Cardinal
    begin
      Result := TAtlasVisualizerFormat.RgbToColor(ARgb);
    end;
end;

/// <summary>Anmeldung beim Debugger und Einstellungen.</summary>
procedure FillFlow(var ALogic: TAtlasDebugVisualizersLogic);
begin
  ALogic.HasViewer :=
    function(AKind: TAtlasVisualizerKind): Boolean
    begin
      Result := TAtlasVisualizerFlow.HasViewer(AKind);
    end;
  ALogic.Options :=
    function: TAtlasVisualizerOptions
    begin
      Result := TAtlasVisualizerFlow.OptionsOf(TAtlasSettings.Current);
    end;
  ALogic.Signature :=
    function: string
    begin
      Result := TAtlasVisualizerFlow.Signature(TAtlasSettings.Current);
    end;
  ALogic.NeedsReregister :=
    function(AStarted: Boolean; const AOld, ANew: string): Boolean
    begin
      Result := TAtlasVisualizerFlow.NeedsReregister(AStarted, AOld, ANew);
    end;
  ALogic.Wants :=
    function(AEnabled: Boolean; AKind: TAtlasVisualizerKind; const AKinds: TAtlasVisualizerKinds): Boolean
    begin
      Result := TAtlasVisualizerFlow.Wants(AEnabled, AKind, AKinds);
    end;
  ALogic.Shown :=
    function(const AOwn, AEvalResult: string): string
    begin
      Result := TAtlasVisualizerFlow.Shown(AOwn, AEvalResult);
    end;
  ALogic.ValidType :=
    function(AIndex, ACount: Integer): Boolean
    begin
      Result := TAtlasVisualizerFlow.ValidType(AIndex, ACount);
    end;
end;

/// <summary>Eigene Darstellung je Typ (#854).</summary>
procedure FillRules(var ALogic: TAtlasDebugVisualizersLogic);
begin
  ALogic.RuleRender :=
    function(const ARule: TAtlasDisplayRule; const AExpression: string; const AOptions: TAtlasDisplayRuleOptions;
      const AEval: TAtlasVisualizerEval): string
    begin
      Result := TAtlasDisplayRender.Render(ARule, AExpression, AOptions, AEval);
    end;
  ALogic.RuleView :=
    function(const ARule: TAtlasDisplayRule; const AExpression, AEvalResult: string;
      const AOptions: TAtlasDisplayRuleOptions; const AEval: TAtlasVisualizerEval): TAtlasVisualizerView
    begin
      Result := TAtlasDisplayRender.View(ARule, AExpression, AEvalResult, AOptions, AEval);
    end;
  ALogic.NewDisplayRules :=
    function: IAtlasDisplayRules
    begin
      Result := TAtlasDisplayRules.Create;
    end;
end;

function VisualizersLogic: TAtlasDebugVisualizersLogic;
begin
  Result := Default(TAtlasDebugVisualizersLogic);
  FillValues(Result);
  FillFormat(Result);
  FillFlow(Result);
  FillRules(Result);
end;

procedure UseVisualizersLogic;
begin
  TAtlasDebugVisualizersSlot.Use(VisualizersLogic);
end;

procedure ReleaseVisualizersLogic;
begin
  TAtlasDebugVisualizersSlot.Release;
end;

end.
