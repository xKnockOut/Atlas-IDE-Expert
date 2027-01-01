/// <summary>Visualisierer für häufige Typen (#835) beim Debugger der IDE: Ersatztext und Ansichtsfenster je
/// Art.</summary>
/// <remarks>
/// Visualisierer für häufige Typen (#835) beim Debugger der IDE:
/// - Je Art aus debug.visualizers.types ein Visualisierer
///   (IOTADebuggerVisualizer250, IOTADebuggerVisualizerValueReplacer), Arten mit
///   Ansicht zusätzlich als IOTADebuggerVisualizerExternalViewer (Lupe in
///   Überwachten Ausdrücken, Lokalen Variablen und Debug-Inspektor). Eigene
///   Objekte je Art, weil GetReplacementValue nicht sagt, welche Anmeldung
///   gegriffen hat.
/// - Ersatztext und Ansicht rechnet der Kern (TAtlasVisualizers) mit den
///   Rückrufen von TAtlasIdeDebugEvaluator; der Ersatztext hat
///   debug.visualizers.timeoutMs für alle Auswertungen zusammen, das
///   Ansichtsfenster cViewBudgetFactor-mal so viel. Gelingt nichts, bleibt der
///   Text der IDE.
/// - ApplySettings meldet neu an, wenn sich Schalter oder Arten ändern (die
///   übrigen Einstellungen liest Atlas je Wert); Stop meldet alles ab und
///   schließt offene Ansichtsfenster.
/// - Das Ansichtsfenster (TAtlasIdeViewerUpdater) holt seinen Inhalt über eine
///   Quelle (TAtlasViewSource); die eigenen Wertdarstellungen (#854) nutzen es
///   mit ihrer Tabelle. Jedes Fenster gehört einer Gruppe, damit Stop nur die
///   eigenen schließt.
/// - Visualisierer der Open Tools API laufen laut Embarcadero nur mit dem
///   32-Bit-Debugger ohne LLDB. Für Win64 und Hover holt HoverText den Text
///   für den Atlas-Tooltip aus dem Kern (Art aus Typ und Vorfahren laut Server).
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.Visualizers;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  System.Generics.Collections,
  ToolsAPI,
  Atlas.IDE.Debugger.Debug.Contract.Visualizers,
  Atlas.Plugin.Settings.VisualizerKinds,
  Atlas.IDE.Debugger.Debug.Hosting.Viewer,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  /// <summary>Inhalt des Ansichtsfensters für einen Wert.</summary>
  TAtlasViewSource = reference to function(const AExpression, ATypeName, AEvalResult: string): TAtlasVisualizerView;

  {$SCOPEDENUMS ON}
  /// <summary>Wem ein Ansichtsfenster gehört (Stop schließt nur die eigenen).</summary>
  TAtlasViewerGroup = (Visualizers, DisplayRules);
  {$SCOPEDENUMS OFF}

  TAtlasIdeVisualizers = class;

  TAtlasIdeVisualizer = class(TInterfacedObject, IOTADebuggerVisualizer, IOTADebuggerVisualizer250,
    IOTADebuggerVisualizerValueReplacer)
  protected
    FOwner: TAtlasIdeVisualizers;
  private
    FKind: TAtlasVisualizerKind;
    FTypes: TArray<TAtlasVisualizerType>;
  public
    /// <summary>Legt den Visualisierer für die Art AKind an.</summary>
    constructor Create(AOwner: TAtlasIdeVisualizers; AKind: TAtlasVisualizerKind);
    { IOTADebuggerVisualizer }
    /// <summary>Anzahl der unterstützten Typen.</summary>
    function GetSupportedTypeCount: Integer;
    /// <summary>Typ Index mit dem Schalter für Nachfahren.</summary>
    procedure GetSupportedType(Index: Integer; var TypeName: string; var AllDescendants: Boolean); overload;
    /// <summary>Kennung des Visualisierers.</summary>
    function GetVisualizerIdentifier: string;
    /// <summary>Name des Visualisierers in der IDE.</summary>
    function GetVisualizerName: string;
    /// <summary>Beschreibung des Visualisierers in der IDE.</summary>
    function GetVisualizerDescription: string;
    { IOTADebuggerVisualizer250 }
    /// <summary>Typ Index mit den Schaltern für Nachfahren und generische Typen.</summary>
    procedure GetSupportedType(Index: Integer; var TypeName: string; var AllDescendants: Boolean;
      var IsGeneric: Boolean); overload;
    { IOTADebuggerVisualizerValueReplacer }
    /// <summary>Ersatztext für den Wert; unverändert, wenn die Art abgeschaltet ist oder nichts passt.</summary>
    function GetReplacementValue(const Expression, TypeName, EvalResult: string): string;
    /// <summary>Art des Visualisierers.</summary>
    property Kind: TAtlasVisualizerKind read FKind;
  end;

  /// <summary>Visualisierer mit Ansichtsfenster.</summary>
  TAtlasIdeViewerVisualizer = class(TAtlasIdeVisualizer, IOTADebuggerVisualizerExternalViewer)
  public
    { IOTADebuggerVisualizerExternalViewer }
    /// <summary>Text des Menüeintrags für das Ansichtsfenster.</summary>
    function GetMenuText: string;
    /// <summary>Öffnet das Ansichtsfenster für den Ausdruck.</summary>
    function Show(const Expression, TypeName, EvalResult: string; SuggestedLeft,
      SuggestedTop: Integer): IOTADebuggerVisualizerExternalViewerUpdater;
  end;

  /// <summary>Verbindung zwischen dem Debugger und einem offenen Ansichtsfenster.</summary>
  TAtlasIdeViewerUpdater = class(TInterfacedObject, IOTADebuggerVisualizerExternalViewerUpdater)
  private
    FOwner: TAtlasIdeVisualizers;
    FGroup: TAtlasViewerGroup;
    FSource: TAtlasViewSource;
    FForm: TAtlasDebugViewer;
    FClosed: TOTAVisualizerClosedProcedure;
    /// <summary>Fenster geschlossen: abmelden und die IDE benachrichtigen.</summary>
    procedure FormClosed(Sender: TObject);
  public
    /// <summary>Öffnet das Fenster an APosition (links oben), noch ohne Wert; den zeigt RefreshVisualizer.</summary>
    constructor Create(AOwner: TAtlasIdeVisualizers; AGroup: TAtlasViewerGroup; const ASource: TAtlasViewSource;
      const APosition: TPoint);
    destructor Destroy; override;
    { IOTADebuggerVisualizerExternalViewerUpdater }
    /// <summary>Schließt das Ansichtsfenster.</summary>
    procedure CloseVisualizer;
    /// <summary>Zeigt im Fenster, warum der Wert nicht verfügbar ist.</summary>
    procedure MarkUnavailable(Reason: TOTAVisualizerUnavailableReason);
    /// <summary>Liest den Wert neu und zeigt ihn.</summary>
    procedure RefreshVisualizer(const Expression, TypeName, EvalResult: string);
    /// <summary>Merkt den Rückruf der IDE für das Schließen.</summary>
    procedure SetClosedCallback(ClosedProc: TOTAVisualizerClosedProcedure);
    /// <summary>Fenster sofort freigeben (Entladen: keine eingereihte Freigabe) und den Debugger benachrichtigen.
    /// </summary>
    procedure Shutdown;
    /// <summary>Gruppe des Ansichtsfensters.</summary>
    property Group: TAtlasViewerGroup read FGroup;
  end;

  TAtlasIdeVisualizers = class
  private
    FDebug: TAtlasDebugContext;
  public const
    /// <summary>Das Ansichtsfenster darf so viel länger auswerten als der Ersatztext (bis 1000 Zeilen).</summary>
    cViewBudgetFactor = 25;
  private
    FRegistered: TList<IOTADebuggerVisualizer>;
    FSignature: string;
    FViewers: TList<TAtlasIdeViewerUpdater>;
    /// <summary>Kennung der aktuellen Einstellungen der Visualisierer.</summary>
    function SettingsSignature: string;
    /// <summary>Meldet alle Visualisierer bei der IDE ab.</summary>
    procedure Unregister;
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext);
    /// <summary>Optionen aus den Einstellungen (debug.visualizers.*).</summary>
    function Options: TAtlasVisualizerOptions;
    /// <summary>Visualisierer angemeldet?</summary>
    function Started: Boolean;
    /// <summary>Meldet die Visualisierer der eingeschalteten Arten beim Debugger an.</summary>
    procedure Start;
    /// <summary>Schließt die Ansichtsfenster und meldet die Visualisierer ab.</summary>
    procedure Stop;
    /// <summary>Nach einer Einstellungsänderung: aus = Stop, sonst neu anmelden, wenn sich etwas geändert hat.
    /// </summary>
    procedure ApplySettings;
    /// <summary>Ersatztext für den Atlas-Tooltip: Art aus ATypeChain (Typ zuerst, dann Vorfahren); ohne Art für
    /// Objekte Klassenname und Name (#3110). '' = den Wert der IDE zeigen (aus, nichts auswertbar).</summary>
    function HoverText(const AExpression: string; const ATypeChain: array of string;
      const AEvalResult: string): string; overload;
    /// <summary>Wie oben; ACalls: Aufrufe erlaubt (ClassName, wenn der Typ fehlt), etwa mit „Nebenwirkungen
    /// erlauben“ im Fenster „Auswerten“.</summary>
    function HoverText(const AExpression: string; const ATypeChain: array of string;
      const AEvalResult: string; ACalls: Boolean): string; overload;
    /// <summary>Ansicht für den Wert; Budget wie das Ansichtsfenster.</summary>
    function ViewOf(AKind: TAtlasVisualizerKind; const AExpression, ATypeName,
      AEvalResult: string): TAtlasVisualizerView;
    /// <summary>Quelle für das Ansichtsfenster einer Art.</summary>
    function KindSource(AKind: TAtlasVisualizerKind): TAtlasViewSource;
    /// <summary>Offene Ansichtsfenster der Gruppe sofort freigeben (Entladen, Abschalten).</summary>
    procedure CloseViewers(AGroup: TAtlasViewerGroup);
    /// <summary>Nimmt AViewer in die offenen Ansichtsfenster auf.</summary>
    procedure ViewerOpened(AViewer: TAtlasIdeViewerUpdater);
    /// <summary>Entfernt AViewer aus den offenen Ansichtsfenstern.</summary>
    procedure ViewerClosed(AViewer: TAtlasIdeViewerUpdater);
  end;

implementation

uses
  Vcl.Forms,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Debugger.Debug.Hosting.Evaluator,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.ValuesTexts;

const
  cIdentifierPrefix = 'Atlas.Visualizer.';

function KindCaption(AKind: TAtlasVisualizerKind): string;
const
  cIds: array[TAtlasVisualizerKind] of TAtlasValuesTextId = (TAtlasValuesTextId.DebugVisualizerKindLists,
    TAtlasValuesTextId.DebugVisualizerKindDictionaries, TAtlasValuesTextId.DebugVisualizerKindDataSets,
    TAtlasValuesTextId.DebugVisualizerKindBytes, TAtlasValuesTextId.DebugVisualizerKindJson,
    TAtlasValuesTextId.DebugVisualizerKindColors, TAtlasValuesTextId.DebugVisualizerKindGuid,
    TAtlasValuesTextId.DebugVisualizerKindGeometry, TAtlasValuesTextId.DebugVisualizerKindGraphics);
begin
  Result := TAtlasValuesStrings.Text(cIds[AKind]);
end;

{ TAtlasIdeVisualizer }

constructor TAtlasIdeVisualizer.Create(AOwner: TAtlasIdeVisualizers; AKind: TAtlasVisualizerKind);
begin
  FOwner := AOwner;
  inherited Create;
  FKind := AKind;
  FTypes := FOwner.FDebug.ValueLogic.Visualizers.SupportedTypes(AKind);
end;

function TAtlasIdeVisualizer.GetSupportedTypeCount: Integer;
begin
  Result := Length(FTypes);
end;

procedure TAtlasIdeVisualizer.GetSupportedType(Index: Integer; var TypeName: string; var AllDescendants: Boolean);
begin
  if not FOwner.FDebug.ValueLogic.Visualizers.ValidType(Index, Length(FTypes)) then
  begin
    Exit;
  end;
  TypeName := FTypes[Index].TypeName;
  AllDescendants := FTypes[Index].AllDescendants;
end;

function TAtlasIdeVisualizer.GetVisualizerIdentifier: string;
begin
  Result := cIdentifierPrefix + TAtlasVisualizerSettings.cKindNames[FKind];
end;

function TAtlasIdeVisualizer.GetVisualizerName: string;
begin
  Result := Format(TAtlasValuesStrings.Text(TAtlasValuesTextId.DebugVisualizerName), [KindCaption(FKind)]);
end;

function TAtlasIdeVisualizer.GetVisualizerDescription: string;
begin
  Result := Format(TAtlasValuesStrings.Text(TAtlasValuesTextId.DebugVisualizerDescription), [KindCaption(FKind)]);
end;

procedure TAtlasIdeVisualizer.GetSupportedType(Index: Integer; var TypeName: string; var AllDescendants: Boolean;
  var IsGeneric: Boolean);
begin
  if not FOwner.FDebug.ValueLogic.Visualizers.ValidType(Index, Length(FTypes)) then
  begin
    Exit;
  end;
  TypeName := FTypes[Index].TypeName;
  AllDescendants := FTypes[Index].AllDescendants;
  IsGeneric := FTypes[Index].IsGeneric;
end;

function TAtlasIdeVisualizer.GetReplacementValue(const Expression, TypeName, EvalResult: string): string;
var
  mOptions: TAtlasVisualizerOptions;
begin
  // '' wäre ein leerer Wert in der Liste der IDE: ohne eigenen Text bleibt der der IDE.
  Result := EvalResult;
  try
    mOptions := FOwner.Options;
    if not FOwner.FDebug.ValueLogic.Visualizers.Wants(TAtlasSettings.Current.DebugVisualizers, FKind,
      mOptions.Kinds) then
    begin
      Exit;
    end;
    Result := FOwner.FDebug.ValueLogic.Visualizers.Shown(FOwner.FDebug.ValueLogic.Visualizers.Replacement(FKind,
      Expression,
      TypeName, EvalResult, mOptions, TAtlasIdeDebugEvaluator.Context(
      TAtlasDebuggerSettings.Current.DebugVisualizerTimeoutMs)),
      EvalResult);
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Debugger, E);
  end;
end;

{ TAtlasIdeViewerVisualizer }

function TAtlasIdeViewerVisualizer.GetMenuText: string;
begin
  Result := TAtlasValuesStrings.Text(TAtlasValuesTextId.DebugViewerMenu);
end;

function TAtlasIdeViewerVisualizer.Show(const Expression, TypeName, EvalResult: string; SuggestedLeft,
  SuggestedTop: Integer): IOTADebuggerVisualizerExternalViewerUpdater;
begin
  Result := nil;
  try
    Result := TAtlasIdeViewerUpdater.Create(FOwner, TAtlasViewerGroup.Visualizers, FOwner.KindSource(Kind),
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

{ TAtlasIdeViewerUpdater }

constructor TAtlasIdeViewerUpdater.Create(AOwner: TAtlasIdeVisualizers; AGroup: TAtlasViewerGroup;
  const ASource: TAtlasViewSource; const APosition: TPoint);
begin
  FOwner := AOwner;
  inherited Create;
  FGroup := AGroup;
  FSource := ASource;
  FForm := TAtlasDebugViewer.CreateViewer(FOwner.FDebug, Application);
  FForm.OnClosed := FormClosed;
  FForm.Left := APosition.X;
  FForm.Top := APosition.Y;
  FForm.MakeFullyVisible;
  FForm.Show;
  FOwner.ViewerOpened(Self);
end;

destructor TAtlasIdeViewerUpdater.Destroy;
begin
  FOwner.ViewerClosed(Self);
  if FForm <> nil then
  begin
    FForm.OnClosed := nil;
    FForm.Release;
    FForm := nil;
  end;
  inherited;
end;

procedure TAtlasIdeViewerUpdater.FormClosed(Sender: TObject);
var
  mClosed: TOTAVisualizerClosedProcedure;
begin
  // Das Fenster gibt sich selbst frei (caFree).
  FForm := nil;
  FOwner.ViewerClosed(Self);
  mClosed := FClosed;
  FClosed := nil;
  if Assigned(mClosed) then
  begin
    mClosed;
  end;
end;

procedure TAtlasIdeViewerUpdater.CloseVisualizer;
begin
  if FForm <> nil then
  begin
    FForm.Close;
  end;
end;

procedure TAtlasIdeViewerUpdater.MarkUnavailable(Reason: TOTAVisualizerUnavailableReason);
begin
  if FForm = nil then
  begin
    Exit;
  end;
  if Reason = ovurProcessRunning then
  begin
    FForm.MarkUnavailable(TAtlasValuesStrings.Text(TAtlasValuesTextId.DebugViewerRunning));
  end
  else
  begin
    FForm.MarkUnavailable(TAtlasValuesStrings.Text(TAtlasValuesTextId.DebugViewerOutOfScope));
  end;
end;

procedure TAtlasIdeViewerUpdater.RefreshVisualizer(const Expression, TypeName, EvalResult: string);
begin
  if FForm = nil then
  begin
    Exit;
  end;
  try
    FForm.ShowView(Expression, FSource(Expression, TypeName, EvalResult));
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Debugger, E);
  end;
end;

procedure TAtlasIdeViewerUpdater.SetClosedCallback(ClosedProc: TOTAVisualizerClosedProcedure);
begin
  FClosed := ClosedProc;
end;

procedure TAtlasIdeViewerUpdater.Shutdown;
var
  mForm: TAtlasDebugViewer;
  mClosed: TOTAVisualizerClosedProcedure;
begin
  mForm := FForm;
  mClosed := FClosed;
  FForm := nil;
  FClosed := nil;
  FOwner.ViewerClosed(Self);
  if mForm <> nil then
  begin
    mForm.OnClosed := nil;
    mForm.Free;
  end;
  if Assigned(mClosed) then
  begin
    mClosed;
  end;
end;

{ TAtlasIdeVisualizers }

constructor TAtlasIdeVisualizers.Create(ADebug: TAtlasDebugContext);
begin
  inherited Create;
  FDebug := ADebug;
end;

function TAtlasIdeVisualizers.SettingsSignature: string;
begin
  Result := FDebug.ValueLogic.Visualizers.Signature();
end;

procedure TAtlasIdeVisualizers.Unregister;
var
  mDebugger: IOTADebuggerServices;
  mVisualizer: IOTADebuggerVisualizer;
begin
  if FRegistered = nil then
  begin
    Exit;
  end;
  if Supports(BorlandIDEServices, IOTADebuggerServices, mDebugger) then
  begin
    for mVisualizer in FRegistered do
      try
        mDebugger.UnregisterDebugVisualizer(mVisualizer);
      except
        on E: Exception do
          TAtlasGuard.Report(TAtlasFeature.Debugger, E);
      end;
  end;
  FreeAndNil(FRegistered);
end;

function TAtlasIdeVisualizers.Options: TAtlasVisualizerOptions;
begin
  Result := FDebug.ValueLogic.Visualizers.Options();
end;

function TAtlasIdeVisualizers.Started: Boolean;
begin
  Result := FRegistered <> nil;
end;

procedure TAtlasIdeVisualizers.Start;
var
  mDebugger: IOTADebuggerServices;
  mKind: TAtlasVisualizerKind;
  mKinds: TAtlasVisualizerKinds;
  mVisualizer: IOTADebuggerVisualizer;
begin
  if Started or not Supports(BorlandIDEServices, IOTADebuggerServices, mDebugger) then
  begin
    Exit;
  end;
  FRegistered := TList<IOTADebuggerVisualizer>.Create;
  FSignature := SettingsSignature;
  mKinds := TAtlasVisualizerSettings.ParseKinds(TAtlasSettings.Current.DebugVisualizerTypes);
  for mKind := Low(TAtlasVisualizerKind) to High(TAtlasVisualizerKind) do
  begin
    if not (mKind in mKinds) then
    begin
      Continue;
    end;
    if FDebug.ValueLogic.Visualizers.HasViewer(mKind) then
    begin
      mVisualizer := TAtlasIdeViewerVisualizer.Create(Self, mKind);
    end
    else
    begin
      mVisualizer := TAtlasIdeVisualizer.Create(Self, mKind);
    end;
    try
      mDebugger.RegisterDebugVisualizer(mVisualizer);
      FRegistered.Add(mVisualizer);
    except
      on E: Exception do
        TAtlasGuard.Report(TAtlasFeature.Debugger, E);
    end;
  end;
end;

procedure TAtlasIdeVisualizers.Stop;
begin
  CloseViewers(TAtlasViewerGroup.Visualizers);
  Unregister;
  FSignature := '';
end;

procedure TAtlasIdeVisualizers.ApplySettings;
begin
  if not TAtlasSettings.Current.DebugVisualizers then
  begin
    Stop;
    Exit;
  end;
  // Arten geändert: neu anmelden. Nicht gestartet: Das übernimmt RegisterFeatures.
  if FDebug.ValueLogic.Visualizers.NeedsReregister(Started, FSignature, SettingsSignature) then
  begin
    Unregister;
    Start;
  end;
end;

function TAtlasIdeVisualizers.HoverText(const AExpression: string; const ATypeChain: array of string;
  const AEvalResult: string): string;
begin
  Result := HoverText(AExpression, ATypeChain, AEvalResult, False);
end;

function TAtlasIdeVisualizers.HoverText(const AExpression: string; const ATypeChain: array of string;
  const AEvalResult: string; ACalls: Boolean): string;
var
  mWanted: TAtlasVisualizerOptions;
  mTypeName: string;
  mChain: TArray<string>;
begin
  Result := '';
  if not TAtlasSettings.Current.DebugVisualizers then
  begin
    Exit;
  end;
  mWanted := Options;
  mChain := nil;
  for mTypeName in ATypeChain do
  begin
    mChain := mChain + [mTypeName];
  end;
  try
    Result := FDebug.ValueLogic.Visualizers.HoverText(AExpression, mChain, AEvalResult, ACalls, mWanted,
      TAtlasIdeDebugEvaluator.Context(TAtlasDebuggerSettings.Current.DebugVisualizerTimeoutMs));
  except
    on E: Exception do
    begin
      TAtlasGuard.Report(TAtlasFeature.Debugger, E);
      Result := '';
    end;
  end;
end;

function TAtlasIdeVisualizers.ViewOf(AKind: TAtlasVisualizerKind; const AExpression, ATypeName,
  AEvalResult: string): TAtlasVisualizerView;
begin
  Result := FDebug.ValueLogic.Visualizers.View(AKind, AExpression, ATypeName, AEvalResult, Options,
    TAtlasIdeDebugEvaluator.Context(TAtlasDebuggerSettings.Current.DebugVisualizerTimeoutMs * cViewBudgetFactor));
end;

function TAtlasIdeVisualizers.KindSource(AKind: TAtlasVisualizerKind): TAtlasViewSource;
begin
  Result :=
    function(const AExpression, ATypeName, AEvalResult: string): TAtlasVisualizerView
    begin
      Result := ViewOf(AKind, AExpression, ATypeName, AEvalResult);
    end;
end;

procedure TAtlasIdeVisualizers.CloseViewers(AGroup: TAtlasViewerGroup);
var
  mViewers: TArray<TAtlasIdeViewerUpdater>;
  mViewer: TAtlasIdeViewerUpdater;
begin
  // Sofort freigeben: Ihr Code liegt im Package, das gleich entladen werden kann; Close gäbe sie erst über eine
  // eingereihte Nachricht frei.
  if FViewers = nil then
  begin
    Exit;
  end;
  mViewers := FViewers.ToArray;
  for mViewer in mViewers do
  begin
    if mViewer.Group = AGroup then
    begin
      mViewer.Shutdown;
    end;
  end;
  if FViewers.Count = 0 then
  begin
    FreeAndNil(FViewers);
  end;
end;

procedure TAtlasIdeVisualizers.ViewerOpened(AViewer: TAtlasIdeViewerUpdater);
begin
  if FViewers = nil then
  begin
    FViewers := TList<TAtlasIdeViewerUpdater>.Create;
  end;
  if not FViewers.Contains(AViewer) then
  begin
    FViewers.Add(AViewer);
  end;
end;

procedure TAtlasIdeVisualizers.ViewerClosed(AViewer: TAtlasIdeViewerUpdater);
begin
  if FViewers <> nil then
  begin
    FViewers.Remove(AViewer);
  end;
end;

end.
