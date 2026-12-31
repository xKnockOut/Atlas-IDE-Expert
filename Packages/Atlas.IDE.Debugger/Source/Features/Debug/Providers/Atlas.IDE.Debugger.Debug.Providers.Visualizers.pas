/// <summary>Logik der Visualisierer und der eigenen Wertdarstellung für das Hosting, umgesetzt mit den Internals des
/// Features (#3093).</summary>
/// <remarks>Optionen und Kennung lesen die aktuellen Einstellungen.</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.Visualizers;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Visualizers,
  System.SysUtils,
  Atlas.Plugin.Registration.Contract,
  Atlas.Plugin.Settings.Contract.VisualizerKinds;

type
  /// <summary>Setzt IAtlasDebugVisualizersLogic um.</summary>
  TAtlasDebugVisualizersLogic = class(TInterfacedObject, IAtlasDebugVisualizersLogic)
  public
    /// <inheritdoc/>
    function SupportedTypes(AKind: TAtlasVisualizerKind): TAtlasVisualizerTypes;
    /// <inheritdoc/>
    function KindOfChain(const ATypeNames: TArray<string>; out AKind: TAtlasVisualizerKind): Boolean;
    /// <inheritdoc/>
    function Replacement(AKind: TAtlasVisualizerKind; const AExpression, ATypeName, AEvalResult: string;
      const AOptions: TAtlasVisualizerOptions; const AContext: TAtlasVisualizerContext): string;
    /// <inheritdoc/>
    function ObjectSummary(const AExpression, ATypeName, AEvalResult: string; const AOptions: TAtlasVisualizerOptions;
      const AContext: TAtlasVisualizerContext): string;
    /// <inheritdoc/>
    function View(AKind: TAtlasVisualizerKind; const AExpression, ATypeName, AEvalResult: string;
      const AOptions: TAtlasVisualizerOptions; const AContext: TAtlasVisualizerContext): TAtlasVisualizerView;
    /// <inheritdoc/>
    function IsStructured(const AText: string): Boolean;
    /// <inheritdoc/>
    function Unquote(const AText: string): string;
    /// <inheritdoc/>
    function HexLineAt(const ABytes: TBytes; ALine: Integer): string;
    /// <inheritdoc/>
    function HexLineCount(ALength: Integer): Integer;
    /// <inheritdoc/>
    function RgbToColor(ARgb: Cardinal): Cardinal;
    /// <inheritdoc/>
    function HasViewer(AKind: TAtlasVisualizerKind): Boolean;
    /// <inheritdoc/>
    function Options: TAtlasVisualizerOptions;
    /// <inheritdoc/>
    function Signature: string;
    /// <inheritdoc/>
    function NeedsReregister(AStarted: Boolean; const AOld, ANew: string): Boolean;
    /// <inheritdoc/>
    function Wants(AEnabled: Boolean; AKind: TAtlasVisualizerKind; const AKinds: TAtlasVisualizerKinds): Boolean;
    /// <inheritdoc/>
    function Shown(const AOwn, AEvalResult: string): string;
    /// <inheritdoc/>
    function ValidType(AIndex, ACount: Integer): Boolean;
    /// <inheritdoc/>
    function RuleRender(const ARule: TAtlasDisplayRule; const AExpression: string;
      const AOptions: TAtlasDisplayRuleOptions; const AEval: TAtlasVisualizerEval): string;
    /// <inheritdoc/>
    function RuleView(const ARule: TAtlasDisplayRule; const AExpression, AEvalResult: string;
      const AOptions: TAtlasDisplayRuleOptions; const AEval: TAtlasVisualizerEval): TAtlasVisualizerView;
    /// <inheritdoc/>
    function NewDisplayRules: IAtlasDisplayRules;
    /// <inheritdoc/>
    function AddSettingsRule: IAtlasRegistration;
  end;

implementation

uses
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Debugger.Debug.Internals.Visualizers,
  Atlas.IDE.Debugger.Debug.Internals.Visualizers.Format,
  Atlas.IDE.Debugger.Debug.Internals.VisualizerFlow,
  Atlas.IDE.Debugger.Debug.Internals.DisplayRules,
  Atlas.IDE.Debugger.Debug.Internals.Settings;

{ TAtlasDebugVisualizersLogic }

function TAtlasDebugVisualizersLogic.SupportedTypes(AKind: TAtlasVisualizerKind): TAtlasVisualizerTypes;
begin
  Result := TAtlasVisualizers.SupportedTypes(AKind);
end;

function TAtlasDebugVisualizersLogic.KindOfChain(const ATypeNames: TArray<string>;
  out AKind: TAtlasVisualizerKind): Boolean;
begin
  Result := TAtlasVisualizers.KindOfChain(ATypeNames, AKind);
end;

function TAtlasDebugVisualizersLogic.Replacement(AKind: TAtlasVisualizerKind;
  const AExpression, ATypeName, AEvalResult: string; const AOptions: TAtlasVisualizerOptions;
  const AContext: TAtlasVisualizerContext): string;
begin
  Result := TAtlasVisualizers.Replacement(AKind, AExpression, ATypeName, AEvalResult, AOptions, AContext);
end;

function TAtlasDebugVisualizersLogic.ObjectSummary(const AExpression, ATypeName, AEvalResult: string;
  const AOptions: TAtlasVisualizerOptions; const AContext: TAtlasVisualizerContext): string;
begin
  Result := TAtlasVisualizers.ObjectSummary(AExpression, ATypeName, AEvalResult, AOptions, AContext);
end;

function TAtlasDebugVisualizersLogic.View(AKind: TAtlasVisualizerKind;
  const AExpression, ATypeName, AEvalResult: string; const AOptions: TAtlasVisualizerOptions;
  const AContext: TAtlasVisualizerContext): TAtlasVisualizerView;
begin
  Result := TAtlasVisualizers.View(AKind, AExpression, ATypeName, AEvalResult, AOptions, AContext);
end;

function TAtlasDebugVisualizersLogic.IsStructured(const AText: string): Boolean;
begin
  Result := TAtlasVisualizerFormat.IsStructured(AText);
end;

function TAtlasDebugVisualizersLogic.Unquote(const AText: string): string;
begin
  Result := TAtlasVisualizerFormat.Unquote(AText);
end;

function TAtlasDebugVisualizersLogic.HexLineAt(const ABytes: TBytes; ALine: Integer): string;
begin
  Result := TAtlasVisualizerFormat.HexLineAt(ABytes, ALine);
end;

function TAtlasDebugVisualizersLogic.HexLineCount(ALength: Integer): Integer;
begin
  Result := TAtlasVisualizerFormat.HexLineCount(ALength);
end;

function TAtlasDebugVisualizersLogic.RgbToColor(ARgb: Cardinal): Cardinal;
begin
  Result := TAtlasVisualizerFormat.RgbToColor(ARgb);
end;

function TAtlasDebugVisualizersLogic.HasViewer(AKind: TAtlasVisualizerKind): Boolean;
begin
  Result := TAtlasVisualizerFlow.HasViewer(AKind);
end;

function TAtlasDebugVisualizersLogic.Options: TAtlasVisualizerOptions;
begin
  Result := TAtlasVisualizerFlow.OptionsOf(TAtlasSettings.Current);
end;

function TAtlasDebugVisualizersLogic.Signature: string;
begin
  Result := TAtlasVisualizerFlow.Signature(TAtlasSettings.Current);
end;

function TAtlasDebugVisualizersLogic.NeedsReregister(AStarted: Boolean; const AOld, ANew: string): Boolean;
begin
  Result := TAtlasVisualizerFlow.NeedsReregister(AStarted, AOld, ANew);
end;

function TAtlasDebugVisualizersLogic.Wants(AEnabled: Boolean; AKind: TAtlasVisualizerKind;
  const AKinds: TAtlasVisualizerKinds): Boolean;
begin
  Result := TAtlasVisualizerFlow.Wants(AEnabled, AKind, AKinds);
end;

function TAtlasDebugVisualizersLogic.Shown(const AOwn, AEvalResult: string): string;
begin
  Result := TAtlasVisualizerFlow.Shown(AOwn, AEvalResult);
end;

function TAtlasDebugVisualizersLogic.ValidType(AIndex, ACount: Integer): Boolean;
begin
  Result := TAtlasVisualizerFlow.ValidType(AIndex, ACount);
end;

function TAtlasDebugVisualizersLogic.RuleRender(const ARule: TAtlasDisplayRule; const AExpression: string;
  const AOptions: TAtlasDisplayRuleOptions; const AEval: TAtlasVisualizerEval): string;
begin
  Result := TAtlasDisplayRender.Render(ARule, AExpression, AOptions, AEval);
end;

function TAtlasDebugVisualizersLogic.RuleView(const ARule: TAtlasDisplayRule; const AExpression, AEvalResult: string;
  const AOptions: TAtlasDisplayRuleOptions; const AEval: TAtlasVisualizerEval): TAtlasVisualizerView;
begin
  Result := TAtlasDisplayRender.View(ARule, AExpression, AEvalResult, AOptions, AEval);
end;

function TAtlasDebugVisualizersLogic.NewDisplayRules: IAtlasDisplayRules;
begin
  Result := TAtlasDisplayRules.Create;
end;

function TAtlasDebugVisualizersLogic.AddSettingsRule: IAtlasRegistration;
begin
  Result := TAtlasVisualizerCoreSettings.AddRule;
end;

end.
