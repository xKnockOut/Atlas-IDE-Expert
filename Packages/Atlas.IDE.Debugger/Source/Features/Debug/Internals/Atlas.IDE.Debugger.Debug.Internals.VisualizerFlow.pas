/// <summary>Entscheidungen der Debug-Visualisierer (#835) außerhalb von Erkennung und Text, ohne IDE prüfbar
/// (#1967).</summary>
/// <remarks>
/// Welche Arten ein Ansichtsfenster haben, Optionen aus den Einstellungen, wann neu angemeldet wird, wann eine Art
/// greift, welcher Text in der Liste der IDE und welcher im Atlas-Tooltip steht.
/// Atlas.IDE.Debugger.Debug.Hosting.Visualizers meldet bei der IDE an und wertet aus.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.VisualizerFlow;

interface

uses
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Settings.VisualizerKinds,
  Atlas.IDE.Debugger.Debug.Contract.Visualizers;

type
  TAtlasVisualizerFlow = class
  public const
    /// <summary>Arten mit Ansichtsfenster; TGUID und Geometrie haben nur den Ersatztext.</summary>
    cViewerKinds = [TAtlasVisualizerKind.Lists, TAtlasVisualizerKind.Dictionaries, TAtlasVisualizerKind.DataSets,
      TAtlasVisualizerKind.Bytes, TAtlasVisualizerKind.Json, TAtlasVisualizerKind.Colors,
      TAtlasVisualizerKind.Graphics];
  public
    /// <summary>Hat AKind ein Ansichtsfenster?</summary>
    class function HasViewer(AKind: TAtlasVisualizerKind): Boolean; static;
    /// <summary>Optionen der Visualisierer aus ASettings.</summary>
    class function OptionsOf(const ASettings: TAtlasPluginSettings): TAtlasVisualizerOptions; static;
    /// <summary>Angemeldet wird je Art; nur Schalter und Arten verlangen eine neue Anmeldung, der Rest wird je Wert
    /// gelesen.</summary>
    class function Signature(const ASettings: TAtlasPluginSettings): string; static;
    /// <summary>Gestartet (AStarted) und Schalter oder Arten geändert: neu anmelden?</summary>
    class function NeedsReregister(AStarted: Boolean; const AOld, ANew: string): Boolean; static;
    /// <summary>Greift AKind: Visualisierer an (AEnabled) und die Art gewählt?</summary>
    class function Wants(AEnabled: Boolean; AKind: TAtlasVisualizerKind; const AKinds: TAtlasVisualizerKinds): Boolean;
      static;
    /// <summary>Text in der Liste der IDE: der eigene, sonst der der IDE ('' wäre ein leerer Wert).</summary>
    class function Shown(const AOwn, AEvalResult: string): string; static;
    /// <summary>Text für den Atlas-Tooltip: Ersatztext der Art aus ATypeChain (Typ zuerst, dann Vorfahren), wenn sie in
    /// AOptions gewählt ist; ohne Art für Objekte Klassenname und Name (#3110). Ohne Typ fragt ACalls das Objekt nach
    /// ClassName. '' = den Text der IDE lassen.</summary>
    class function HoverText(const AExpression: string; const ATypeChain: TArray<string>; const AEvalResult: string;
      ACalls: Boolean; const AOptions: TAtlasVisualizerOptions; const AContext: TAtlasVisualizerContext): string;
      static;
    /// <summary>Gehört AIndex zu ACount unterstützten Typen?</summary>
    class function ValidType(AIndex, ACount: Integer): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Internals.Settings,
  Atlas.IDE.Debugger.Debug.Internals.Visualizers,
  Atlas.IDE.Debugger.Debug.Internals.Visualizers.Format;

{ TAtlasVisualizerFlow }

class function TAtlasVisualizerFlow.HasViewer(AKind: TAtlasVisualizerKind): Boolean;
begin
  Result := AKind in cViewerKinds;
end;

class function TAtlasVisualizerFlow.OptionsOf(const ASettings: TAtlasPluginSettings): TAtlasVisualizerOptions;
var
  mVisualizer: TAtlasVisualizerCoreValues;
begin
  mVisualizer := TAtlasVisualizerCoreSettings.From(ASettings);
  Result := TAtlasVisualizers.DefaultOptions;
  Result.Kinds := TAtlasVisualizerSettings.ParseKinds(ASettings.DebugVisualizerTypes);
  Result.NameFields := TAtlasVisualizerSettings.ParseNameFields(mVisualizer.DebugVisualizerNameFields);
  Result.MaxLength := ASettings.DebugVisualizerMaxLength;
  Result.Evaluation := TAtlasVisualizerSettings.ParseEvaluation(mVisualizer.DebugVisualizerEvaluation);
  Result.MaxImagePixels := mVisualizer.DebugVisualizerMaxImagePixels;
end;

class function TAtlasVisualizerFlow.Signature(const ASettings: TAtlasPluginSettings): string;
begin
  Result := BoolToStr(ASettings.DebugVisualizers, True) + '|' + ASettings.DebugVisualizerTypes;
end;

class function TAtlasVisualizerFlow.NeedsReregister(AStarted: Boolean; const AOld, ANew: string): Boolean;
begin
  Result := AStarted and (AOld <> ANew);
end;

class function TAtlasVisualizerFlow.Wants(AEnabled: Boolean; AKind: TAtlasVisualizerKind;
  const AKinds: TAtlasVisualizerKinds): Boolean;
begin
  Result := AEnabled and (AKind in AKinds);
end;

class function TAtlasVisualizerFlow.Shown(const AOwn, AEvalResult: string): string;
begin
  Result := AOwn;
  if Result = '' then
  begin
    Result := AEvalResult;
  end;
end;

class function TAtlasVisualizerFlow.HoverText(const AExpression: string; const ATypeChain: TArray<string>;
  const AEvalResult: string; ACalls: Boolean; const AOptions: TAtlasVisualizerOptions;
  const AContext: TAtlasVisualizerContext): string;
var
  mOptions: TAtlasVisualizerOptions;
  mChain: TArray<string>;
  mKind: TAtlasVisualizerKind;
  mTypeName, mClassName: string;
begin
  Result := '';
  mOptions := AOptions;
  if ACalls then
  begin
    mOptions.Evaluation := TAtlasVisualizerEvaluation.Calls;
  end;
  mChain := ATypeChain;
  // Typ unbekannt (Fenster „Auswerten“): mit erlaubten Aufrufen fragt Atlas das Objekt selbst (#3110).
  if (Length(mChain) = 0) and ACalls and TAtlasVisualizerFormat.IsStructured(AEvalResult) and
    AContext.Eval('(' + AExpression + ').ClassName', TAtlasVisualizerEvaluation.Calls, mClassName) then
  begin
    mChain := [TAtlasVisualizerFormat.Unquote(mClassName)];
  end;
  mTypeName := '';
  if Length(mChain) > 0 then
  begin
    mTypeName := mChain[0];
  end;
  if (Length(mChain) > 0) and TAtlasVisualizers.KindOfChain(mChain, mKind) then
  begin
    if Wants(True, mKind, mOptions.Kinds) then
    begin
      Result := TAtlasVisualizers.Replacement(mKind, AExpression, mTypeName, AEvalResult, mOptions, AContext);
    end;
    Exit;
  end;
  // Objekt ohne Art: Klassenname und Name statt des ersten Felds (#3110).
  Result := TAtlasVisualizers.ObjectSummary(AExpression, mTypeName, AEvalResult, mOptions, AContext);
end;

class function TAtlasVisualizerFlow.ValidType(AIndex, ACount: Integer): Boolean;
begin
  Result := (AIndex >= 0) and (AIndex < ACount);
end;

end.
