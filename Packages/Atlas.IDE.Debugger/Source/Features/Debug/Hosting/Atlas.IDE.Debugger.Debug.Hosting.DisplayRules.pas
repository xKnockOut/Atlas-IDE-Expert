/// <summary>Eigene Wertdarstellung je Typ beim Debugger der IDE: Regeln laden und als Visualizer anmelden.</summary>
/// <remarks>
/// Eigene Wertdarstellung je Typ beim Debugger der IDE (#854):
/// - Regeln: Sobald ein Prozess läuft, fragt ein Zeitgeber einmal je Projekt
///   und Stand der Projektdatei atlas.server.debugDisplayRules (nur, wenn der
///   Server ohnehin läuft) und nimmt die Regeln aus .atlas (debugDisplayRules)
///   dazu. Antwortet der Server nicht, gelten die Regeln der Projektdatei, und
///   der nächste Versuch folgt nach RetryMs.
/// - Anmeldung: Ein Visualisierer (IOTADebuggerVisualizer250,
///   IOTADebuggerVisualizerValueReplacer, IOTADebuggerVisualizerExternalViewer)
///   für alle Typen mit Regel und ihre Erben, jeweils mit AllDescendants. Bei
///   neuen Regeln wird er ab- und neu angemeldet.
/// - Ersatztext und Hover: TAtlasDisplayRender mit den Rückrufen von
///   TAtlasIdeInternalEvaluator; Zeitbudget debug.visualizers.timeoutMs für alle
///   Platzhalter zusammen, Höchstlänge debug.visualizers.maxLength.
/// - Ansichtsfenster (Lupe): Unterelemente aus atlas-debug-children, „Alle
///   Felder“ schaltet auf die ganze Feldliste. Die Fenster der IDE (Überwachte
///   Ausdrücke, Lokale Variablen) klappen weiter alle Felder auf: Die Open
///   Tools API kennt keine Auswahl der Unterelemente.
/// - debug.displayRules aus: abmelden, Fenster schließen; die IDE zeigt ihre
///   eigenen Werte. Visualisierer der Open Tools API laufen laut Embarcadero
///   nur mit dem 32-Bit-Debugger ohne LLDB; Win64 erreicht die Regel über den
///   Atlas-Tooltip (HoverText).
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.DisplayRules;

interface

uses
  System.SysUtils,
  Vcl.ExtCtrls,
  ToolsAPI,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Debugger.Debug.Contract.Visualizers,
  Atlas.IDE.Debugger.Debug.Hosting.Context,
  Atlas.IDE.Debugger.Debug.Hosting.Visualizers;

type
  /// <summary>Laufende Sitzung oder nil; startet keinen Server.</summary>
  TAtlasDisplayRulesSessionFunc = reference to function: TLspSession;

  TAtlasIdeDisplayRules = class;

  TAtlasIdeDisplayVisualizer = class(TInterfacedObject, IOTADebuggerVisualizer, IOTADebuggerVisualizer250,
    IOTADebuggerVisualizerValueReplacer, IOTADebuggerVisualizerExternalViewer)
  private
    FOwner: TAtlasIdeDisplayRules;
    FTypes: TArray<string>;
  public
    /// <summary>Legt den Visualizer für die Typen ATypes an.</summary>
    constructor Create(AOwner: TAtlasIdeDisplayRules; const ATypes: TArray<string>);
    /// <summary>Löst den Besitzer: Hält die IDE den Visualizer nach dem Abmelden fest, lässt er deren Text stehen.
    /// </summary>
    procedure Detach;
    { IOTADebuggerVisualizer }
    /// <summary>Anzahl der Typen.</summary>
    function GetSupportedTypeCount: Integer;
    /// <summary>Typ Index; gilt auch für Nachfahren.</summary>
    procedure GetSupportedType(Index: Integer; var TypeName: string; var AllDescendants: Boolean); overload;
    /// <summary>Kennung des Visualizers.</summary>
    function GetVisualizerIdentifier: string;
    /// <summary>Name des Visualizers.</summary>
    function GetVisualizerName: string;
    /// <summary>Beschreibung des Visualizers.</summary>
    function GetVisualizerDescription: string;
    { IOTADebuggerVisualizer250 }
    /// <summary>Typ Index; gilt auch für Nachfahren.</summary>
    procedure GetSupportedType(Index: Integer; var TypeName: string; var AllDescendants: Boolean;
      var IsGeneric: Boolean); overload;
    { IOTADebuggerVisualizerValueReplacer }
    /// <summary>Text nach der Regel zum Typ TypeName; ohne Regel EvalResult.</summary>
    function GetReplacementValue(const Expression, TypeName, EvalResult: string): string;
    { IOTADebuggerVisualizerExternalViewer }
    /// <summary>Beschriftung des Menüeintrags.</summary>
    function GetMenuText: string;
    /// <summary>Öffnet den Betrachter für Expression an SuggestedLeft, SuggestedTop.</summary>
    function Show(const Expression, TypeName, EvalResult: string; SuggestedLeft,
      SuggestedTop: Integer): IOTADebuggerVisualizerExternalViewerUpdater;
  end;

  TAtlasIdeDisplayRules = class
  private
    FDebug: TAtlasDebugContext;
    FVisualizers: TAtlasIdeVisualizers;
  public const
    cCommand = 'atlas.server.debugDisplayRules';
    cTickMs = 1000;
    cTimeoutMs = 3000;
    cRetryMs = 15000;
  private
    FRules: IAtlasDisplayRules;
    FSession: TAtlasDisplayRulesSessionFunc;
    FTimer: TTimer;
    FTicker: TObject;
    FVisualizer: IOTADebuggerVisualizer;
    FFetchedKey: string;
    FServerKey: string;
    FRetryAt: UInt64;
    /// <summary>Läuft ein Prozess im Debugger?</summary>
    class function Debugging: Boolean; static;
    /// <summary>Schlüssel aus aktivem Projekt und Stand der Projektdatei.</summary>
    function StateKey: string;
    /// <summary>Lädt die Regeln für den Schlüssel AKey aus Projektdatei und Server.</summary>
    procedure Fetch(const AKey: string);
    /// <summary>Meldet den Visualizer für die Typen der Regeln an.</summary>
    procedure Register;
    /// <summary>Meldet den Visualizer ab.</summary>
    procedure Unregister;
    /// <summary>Quelle des Ansichtsfensters; eigene Routine, damit der Rahmen keine anderen Methodenreferenzen hält.
    /// </summary>
    function DisplaySource: TAtlasViewSource;
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext; AVisualizers: TAtlasIdeVisualizers);
    /// <summary>Ist die Wertdarstellung gestartet?</summary>
    function Started: Boolean;
    /// <summary>Startet die Wertdarstellung mit der Sitzungsquelle ASession.</summary>
    procedure Start(const ASession: TAtlasDisplayRulesSessionFunc);
    /// <summary>Beendet sie: Betrachter schließen, Visualizer abmelden.</summary>
    procedure Stop;
    /// <summary>Nach einer Einstellungsänderung: aus = Stop; an = beim nächsten Takt neu lesen.</summary>
    procedure ApplySettings;
    /// <summary>Zeitgeber: Regeln holen, wenn ein Prozess läuft und Projekt oder .atlas sich geändert haben.
    /// </summary>
    procedure Tick;
    /// <summary>Einstellungen für die Regeln: Aufrufe erlaubt, Höchstlänge.</summary>
    class function Options: TAtlasDisplayRuleOptions; static;
    /// <summary>Regel zum Typ des Werts (Debugger) bzw. zur Kette aus dem Hover.</summary>
    function FindRule(const ATypeName: string; out ARule: TAtlasDisplayRule): Boolean;
    /// <summary>Ersatztext für den Atlas-Tooltip: erstes Glied von ATypeChain mit Regel; '' ohne.</summary>
    function HoverText(const AExpression: string; const ATypeChain: array of string): string;
    /// <summary>Ersatztext für den Debugger; '' = Text der IDE lassen.</summary>
    function ReplacementText(const AExpression, ATypeName: string): string;
    /// <summary>Darstellung von AExpression nach der Regel zum Typ ATypeName; ohne Regel der Text
    /// AEvalResult.</summary>
    function ViewOf(const AExpression, ATypeName, AEvalResult: string): TAtlasVisualizerView;
  end;

implementation

uses
  System.Types,
  System.Generics.Collections,
  Winapi.Windows,
  System.JSON,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.TeamFile,
  Atlas.Plugin.Lsp.Client,
  Atlas.Text.DebugDisplay,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.ValuesTexts,
  Atlas.ToolsApi.Files.Service;

const
  cVisualizerIdentifier = 'Atlas.Visualizer.DisplayRules';

type
  /// <summary>Hält den Zeitgeber; OnTimer braucht eine Methode.</summary>
  TTicker = class
  private
    FOwner: TAtlasIdeDisplayRules;
  public
    /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
    constructor Create(AOwner: TAtlasIdeDisplayRules);
    procedure Timer(Sender: TObject);
  end;

{ TTicker }

constructor TTicker.Create(AOwner: TAtlasIdeDisplayRules);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TTicker.Timer(Sender: TObject);
begin
  FOwner.Tick;
end;

{ TAtlasIdeDisplayVisualizer }

constructor TAtlasIdeDisplayVisualizer.Create(AOwner: TAtlasIdeDisplayRules; const ATypes: TArray<string>);
begin
  FOwner := AOwner;
  inherited Create;
  FTypes := ATypes;
end;

procedure TAtlasIdeDisplayVisualizer.Detach;
begin
  FOwner := nil;
end;

function TAtlasIdeDisplayVisualizer.GetSupportedTypeCount: Integer;
begin
  Result := Length(FTypes);
end;

procedure TAtlasIdeDisplayVisualizer.GetSupportedType(Index: Integer; var TypeName: string;
  var AllDescendants: Boolean);
begin
  if (Index < 0) or (Index > High(FTypes)) then
  begin
    Exit;
  end;
  TypeName := FTypes[Index];
  AllDescendants := True;
end;

function TAtlasIdeDisplayVisualizer.GetVisualizerIdentifier: string;
begin
  Result := cVisualizerIdentifier;
end;

function TAtlasIdeDisplayVisualizer.GetVisualizerName: string;
begin
  Result := TAtlasValuesStrings.Text(TAtlasValuesTextId.DebugDisplayName);
end;

function TAtlasIdeDisplayVisualizer.GetVisualizerDescription: string;
begin
  Result := TAtlasValuesStrings.Text(TAtlasValuesTextId.DebugDisplayDescription);
end;

procedure TAtlasIdeDisplayVisualizer.GetSupportedType(Index: Integer; var TypeName: string;
  var AllDescendants: Boolean; var IsGeneric: Boolean);
begin
  if (Index < 0) or (Index > High(FTypes)) then
  begin
    Exit;
  end;
  TypeName := FTypes[Index];
  AllDescendants := True;
  IsGeneric := False;
end;

function TAtlasIdeDisplayVisualizer.GetReplacementValue(const Expression, TypeName, EvalResult: string): string;
var
  mText: string;
begin
  // '' wäre ein leerer Wert in der Liste der IDE: ohne eigenen Text bleibt der der IDE.
  Result := EvalResult;
  if FOwner = nil then
  begin
    Exit;
  end;
  try
    mText := FOwner.ReplacementText(Expression, TypeName);
    if mText <> '' then
    begin
      Result := mText;
    end;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Debugger, E);
  end;
end;

function TAtlasIdeDisplayVisualizer.GetMenuText: string;
begin
  Result := TAtlasValuesStrings.Text(TAtlasValuesTextId.DebugViewerMenu);
end;

{ TAtlasIdeDisplayRules }

constructor TAtlasIdeDisplayRules.Create(ADebug: TAtlasDebugContext; AVisualizers: TAtlasIdeVisualizers);
begin
  inherited Create;
  FDebug := ADebug;
  FVisualizers := AVisualizers;
end;

function TAtlasIdeDisplayRules.DisplaySource: TAtlasViewSource;
begin
  Result :=
    function(const AExpression, ATypeName, AEvalResult: string): TAtlasVisualizerView
    begin
      Result := ViewOf(AExpression, ATypeName, AEvalResult);
    end;
end;

{ TAtlasIdeDisplayVisualizer }

function TAtlasIdeDisplayVisualizer.Show(const Expression, TypeName, EvalResult: string; SuggestedLeft,
  SuggestedTop: Integer): IOTADebuggerVisualizerExternalViewerUpdater;
begin
  Result := nil;
  if FOwner = nil then
  begin
    Exit;
  end;
  try
    Result := TAtlasIdeViewerUpdater.Create(FOwner.FVisualizers, TAtlasViewerGroup.DisplayRules, FOwner.DisplaySource(),
      Point(SuggestedLeft, SuggestedTop));
    Result.RefreshVisualizer(Expression, TypeName, EvalResult);
  except
    on E: Exception do
    begin
      // Ohne Wert kein Fenster: Die Freigabe schließt es.
      Result := nil;
      TAtlasGuard.Report(TAtlasFeature.Debugger, E);
    end;
  end;
end;

{ TAtlasIdeDisplayRules }

class function TAtlasIdeDisplayRules.Debugging: Boolean;
var
  mDebugger: IOTADebuggerServices;
begin
  Result := Supports(BorlandIDEServices, IOTADebuggerServices, mDebugger) and (mDebugger.ProcessCount > 0);
end;

function TAtlasIdeDisplayRules.StateKey: string;
begin
  Result := TAtlasIdeFiles.ActiveProjectFile + '|' + IntToStr(FDebug.Host.TeamVersion());
end;

procedure TAtlasIdeDisplayRules.Register;
var
  mDebugger: IOTADebuggerServices;
  mTypes: TArray<string>;
begin
  Unregister;
  mTypes := FRules.TypeNames;
  if (Length(mTypes) = 0) or not Supports(BorlandIDEServices, IOTADebuggerServices, mDebugger) then
  begin
    Exit;
  end;
  FVisualizer := TAtlasIdeDisplayVisualizer.Create(Self, mTypes);
  try
    mDebugger.RegisterDebugVisualizer(FVisualizer);
  except
    on E: Exception do
    begin
      FVisualizer := nil;
      TAtlasGuard.Report(TAtlasFeature.Debugger, E);
    end;
  end;
end;

procedure TAtlasIdeDisplayRules.Unregister;
var
  mDebugger: IOTADebuggerServices;
begin
  if FVisualizer = nil then
  begin
    Exit;
  end;
  if Supports(BorlandIDEServices, IOTADebuggerServices, mDebugger) then
    try
      mDebugger.UnregisterDebugVisualizer(FVisualizer);
    except
      on E: Exception do
        TAtlasGuard.Report(TAtlasFeature.Debugger, E);
    end;
  (FVisualizer as TAtlasIdeDisplayVisualizer).Detach;
  FVisualizer := nil;
end;

function TAtlasIdeDisplayRules.Started: Boolean;
begin
  Result := FTimer <> nil;
end;

procedure TAtlasIdeDisplayRules.Start(const ASession: TAtlasDisplayRulesSessionFunc);
begin
  if Started then
  begin
    Exit;
  end;
  FSession := ASession;
  FRules := FDebug.ValueLogic.Visualizers.NewDisplayRules();
  FTicker := TTicker.Create(Self);
  FTimer := TTimer.Create(nil);
  FTimer.Interval := cTickMs;
  FTimer.OnTimer := TTicker(FTicker).Timer;
  FTimer.Enabled := True;
  FFetchedKey := '';
  FServerKey := '';
  FRetryAt := 0;
end;

procedure TAtlasIdeDisplayRules.Stop;
begin
  if FTimer <> nil then
  begin
    FTimer.Enabled := False;
  end;
  FVisualizers.CloseViewers(TAtlasViewerGroup.DisplayRules);
  Unregister;
  FreeAndNil(FTimer);
  FreeAndNil(FTicker);
  FRules := nil;
  FSession := nil;
  FFetchedKey := '';
  FServerKey := '';
end;

procedure TAtlasIdeDisplayRules.ApplySettings;
begin
  if not TAtlasDebuggerSettings.Current.DebugDisplayRules then
  begin
    Stop;
  end
  else
  begin
    FFetchedKey := '';
  end;
end;

/// <summary>Argumente für den Server: Projekt und Namen der Regeln aus der Projektdatei.</summary>
function ServerArguments(const AProject: string; const ANames: TArray<string>): string;
var
  mValues, mNames: TJSONArray;
  mName: string;
begin
  mValues := TJSONArray.Create;
  try
    if AProject = '' then
    begin
      mValues.AddElement(TJSONNull.Create);
    end
    else
    begin
      mValues.Add(TLspSession.PathToUri(AProject));
    end;
    mNames := TJSONArray.Create;
    for mName in ANames do
    begin
      mNames.Add(mName);
    end;
    mValues.AddElement(mNames);
    Result := mValues.ToJSON;
  finally
    mValues.Free;
  end;
end;

{ TAtlasIdeDisplayRules }

procedure TAtlasIdeDisplayRules.Fetch(const AKey: string);
var
  mTeam: TAtlasTeamSettings;
  mTeamRule: TAtlasTeamDisplayRule;
  mRule: TAtlasDisplayRule;
  mSession: TLspSession;
  mAnswer: TJSONValue;
begin
  FFetchedKey := AKey;
  FRetryAt := GetTickCount64 + cRetryMs;
  FRules.Clear;
  // Projektdatei zuerst: Regeln im Quelltext schlagen sie (TAtlasDisplayRules.Add).
  mTeam := FDebug.Host.Team();
  for mTeamRule in mTeam.DisplayRules do
  begin
    mRule := Default(TAtlasDisplayRule);
    mRule.TypeName := mTeamRule.TypeName;
    mRule.Template := mTeamRule.Template;
    mRule.Children := mTeamRule.Children;
    mRule.Origin := TDebugDisplayOrigin.Project;
    mRule.FileName := mTeam.FileName;
    mRule.Line := -1;
    FRules.Add(mRule);
  end;
  mSession := nil;
  if Assigned(FSession) then
  begin
    mSession := FSession();
  end;
  if mSession <> nil then
    try
      mAnswer := mSession.RunCommand(cCommand, ServerArguments(TAtlasIdeFiles.ActiveProjectFile, FRules.ProjectNames),
        cTimeoutMs);
      try
        if (mAnswer <> nil) and FRules.LoadJson(mAnswer.ToJSON) then
        begin
          FServerKey := AKey;
        end;
      finally
        mAnswer.Free;
      end;
    except
      on ELspClientError do
        // Server beschäftigt, weg oder zu alt: Regeln der Projektdatei gelten, später noch einmal.
        FServerKey := '';
    end;
  Register;
end;

procedure TAtlasIdeDisplayRules.Tick;
var
  mKey: string;
begin
  try
    if not Started or not TAtlasDebuggerSettings.Current.DebugDisplayRules or not Debugging then
    begin
      Exit;
    end;
    mKey := StateKey;
    // Gleicher Stand mit Antwort des Servers: nichts zu tun; ohne Antwort erst nach RetryMs wieder fragen.
    if (mKey = FFetchedKey) and ((FServerKey = mKey) or (GetTickCount64 < FRetryAt)) then
    begin
      Exit;
    end;
    Fetch(mKey);
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Debugger, E);
  end;
end;

class function TAtlasIdeDisplayRules.Options: TAtlasDisplayRuleOptions;
begin
  Result := Default(TAtlasDisplayRuleOptions);
  Result.AllowCalls := TAtlasDebuggerSettings.Current.DebugDisplayRulesAllowCalls;
  Result.MaxLength := TAtlasSettings.Current.DebugVisualizerMaxLength;
end;

function TAtlasIdeDisplayRules.FindRule(const ATypeName: string; out ARule: TAtlasDisplayRule): Boolean;
begin
  Result := (FRules <> nil) and TAtlasDebuggerSettings.Current.DebugDisplayRules and FRules.Find(ATypeName, ARule);
end;

function TAtlasIdeDisplayRules.HoverText(const AExpression: string; const ATypeChain: array of string): string;
var
  mRule: TAtlasDisplayRule;
begin
  Result := '';
  if (FRules = nil) or not TAtlasDebuggerSettings.Current.DebugDisplayRules or
    not FRules.FindChain(ATypeChain, mRule) then
  begin
    Exit;
  end;
  try
    Result := FDebug.ValueLogic.Visualizers.RuleRender(mRule, AExpression, Options,
      FDebug.ThreadEvaluator.Context(TAtlasDebuggerSettings.Current.DebugVisualizerTimeoutMs).Eval);
  except
    on E: Exception do
    begin
      TAtlasGuard.Report(TAtlasFeature.Debugger, E);
      Result := '';
    end;
  end;
end;

function TAtlasIdeDisplayRules.ReplacementText(const AExpression, ATypeName: string): string;
var
  mRule: TAtlasDisplayRule;
begin
  Result := '';
  if not FindRule(ATypeName, mRule) then
  begin
    Exit;
  end;
  Result := FDebug.ValueLogic.Visualizers.RuleRender(mRule, AExpression, Options,
    FDebug.ThreadEvaluator.Context(TAtlasDebuggerSettings.Current.DebugVisualizerTimeoutMs).Eval);
end;

function TAtlasIdeDisplayRules.ViewOf(const AExpression, ATypeName, AEvalResult: string): TAtlasVisualizerView;
var
  mRule: TAtlasDisplayRule;
begin
  Result := Default(TAtlasVisualizerView);
  if not FindRule(ATypeName, mRule) then
  begin
    Result.Mode := TAtlasVisualizerViewMode.Text;
    Result.Summary := AEvalResult;
    Result.Text := AEvalResult;
    Exit;
  end;
  Result := FDebug.ValueLogic.Visualizers.RuleView(mRule, AExpression, AEvalResult, Options,
    FDebug.ThreadEvaluator.Context(TAtlasDebuggerSettings.Current.DebugVisualizerTimeoutMs *
    TAtlasIdeVisualizers.cViewBudgetFactor).Eval);
end;

end.
