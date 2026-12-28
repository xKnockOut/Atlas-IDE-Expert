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
///   Ansichtsfenster ViewBudgetFactor-mal so viel. Gelingt nichts, bleibt der
///   Text der IDE.
/// - ApplySettings meldet neu an, wenn sich Schalter, Arten oder Grenzen
///   ändern; Stop meldet alles ab und schließt offene Ansichtsfenster.
/// - Das Ansichtsfenster (TAtlasIdeViewerUpdater) holt seinen Inhalt über eine
///   Quelle (TAtlasViewSource); die eigenen Wertdarstellungen (#854) nutzen es
///   mit ihrer Tabelle. Jedes Fenster gehört einer Gruppe, damit Stop nur die
///   eigenen schließt.
/// - Visualisierer der Open Tools API laufen laut Embarcadero nur mit dem
///   32-Bit-Debugger ohne LLDB. Für Win64 und Hover bereitet HoverText den Wert
///   im Atlas-Tooltip auf (Art aus Typ und Vorfahren laut Server).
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
  Atlas.IDE.Debugger.Debug.Hosting.Viewer;

type
  /// <summary>Inhalt des Ansichtsfensters für einen Wert.</summary>
  TAtlasViewSource = reference to function(const AExpression, ATypeName, AEvalResult: string): TAtlasVisualizerView;

  {$SCOPEDENUMS ON}
  /// <summary>Wem ein Ansichtsfenster gehört (Stop schließt nur die eigenen).</summary>
  TAtlasViewerGroup = (Visualizers, DisplayRules);
  {$SCOPEDENUMS OFF}

  TAtlasIdeVisualizer = class(TInterfacedObject, IOTADebuggerVisualizer, IOTADebuggerVisualizer250,
    IOTADebuggerVisualizerValueReplacer)
  private
    FKind: TAtlasVisualizerKind;
    FTypes: TArray<TAtlasVisualizerType>;
  public
    /// <summary>Legt den Visualisierer für die Art AKind an.</summary>
    constructor Create(AKind: TAtlasVisualizerKind);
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
    FGroup: TAtlasViewerGroup;
    FSource: TAtlasViewSource;
    FForm: TAtlasDebugViewer;
    FClosed: TOTAVisualizerClosedProcedure;
    /// <summary>Fenster geschlossen: abmelden und die IDE benachrichtigen.</summary>
    procedure FormClosed(Sender: TObject);
  public
    /// <summary>Fenster an APosition (links oben) öffnen und den Wert zeigen.</summary>
    constructor Create(AGroup: TAtlasViewerGroup; const ASource: TAtlasViewSource; const AExpression, ATypeName,
      AEvalResult: string; const APosition: TPoint);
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
  public const
    /// <summary>Das Ansichtsfenster darf so viel länger auswerten als der Ersatztext (bis 1000 Zeilen).</summary>
    cViewBudgetFactor = 25;
  private class var
    FRegistered: TList<IOTADebuggerVisualizer>;
    FSignature: string;
    FViewers: TList<TAtlasIdeViewerUpdater>;
    /// <summary>Kennung der aktuellen Einstellungen der Visualisierer.</summary>
    class function SettingsSignature: string; static;
    /// <summary>Meldet alle Visualisierer bei der IDE ab.</summary>
    class procedure Unregister; static;
  public
    /// <summary>Optionen aus den Einstellungen (debug.visualizers.*).</summary>
    class function Options: TAtlasVisualizerOptions; static;
    /// <summary>Visualisierer angemeldet?</summary>
    class function Started: Boolean; static;
    /// <summary>Meldet die Visualisierer der eingeschalteten Arten beim Debugger an.</summary>
    class procedure Start; static;
    /// <summary>Schließt die Ansichtsfenster und meldet die Visualisierer ab.</summary>
    class procedure Stop; static;
    /// <summary>Nach einer Einstellungsänderung: aus = Stop, sonst neu anmelden, wenn sich etwas geändert hat.
    /// </summary>
    class procedure ApplySettings; static;
    /// <summary>Ersatztext für den Atlas-Tooltip: Art aus ATypeChain (Typ zuerst, dann Vorfahren); ohne Art für
    /// Objekte Klassenname und Name (#3110). '' = den Wert der IDE zeigen (aus, nichts auswertbar).</summary>
    class function HoverText(const AExpression: string; const ATypeChain: array of string;
      const AEvalResult: string): string; overload; static;
    /// <summary>Wie oben; ACalls: Aufrufe erlaubt (ClassName, wenn der Typ fehlt), etwa mit „Nebenwirkungen
    /// erlauben“ im Fenster „Auswerten“.</summary>
    class function HoverText(const AExpression: string; const ATypeChain: array of string;
      const AEvalResult: string; ACalls: Boolean): string; overload; static;
    /// <summary>Ansicht für den Wert; Budget wie das Ansichtsfenster.</summary>
    class function ViewOf(AKind: TAtlasVisualizerKind; const AExpression, ATypeName,
      AEvalResult: string): TAtlasVisualizerView; static;
    /// <summary>Quelle für das Ansichtsfenster einer Art.</summary>
    class function KindSource(AKind: TAtlasVisualizerKind): TAtlasViewSource; static;
    /// <summary>Offene Ansichtsfenster der Gruppe sofort freigeben (Entladen, Abschalten).</summary>
    class procedure CloseViewers(AGroup: TAtlasViewerGroup); static;
    /// <summary>Nimmt AViewer in die offenen Ansichtsfenster auf.</summary>
    class procedure ViewerOpened(AViewer: TAtlasIdeViewerUpdater); static;
    /// <summary>Entfernt AViewer aus den offenen Ansichtsfenstern.</summary>
    class procedure ViewerClosed(AViewer: TAtlasIdeViewerUpdater); static;
  end;

implementation

uses
  Vcl.Forms,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Debugger.Debug.Hosting.Evaluator,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.ValuesTexts,
  Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic;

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

constructor TAtlasIdeVisualizer.Create(AKind: TAtlasVisualizerKind);
begin
  inherited Create;
  FKind := AKind;
  FTypes := TAtlasDebugVisualizersSlot.Get.SupportedTypes(AKind);
end;

function TAtlasIdeVisualizer.GetSupportedTypeCount: Integer;
begin
  Result := Length(FTypes);
end;

procedure TAtlasIdeVisualizer.GetSupportedType(Index: Integer; var TypeName: string; var AllDescendants: Boolean);
begin
  if not TAtlasDebugVisualizersSlot.Get.ValidType(Index, Length(FTypes)) then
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
  if not TAtlasDebugVisualizersSlot.Get.ValidType(Index, Length(FTypes)) then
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
    mOptions := TAtlasIdeVisualizers.Options;
    if not TAtlasDebugVisualizersSlot.Get.Wants(TAtlasSettings.Current.DebugVisualizers, FKind, mOptions.Kinds) then
    begin
      Exit;
    end;
    Result := TAtlasDebugVisualizersSlot.Get.Shown(TAtlasDebugVisualizersSlot.Get.Replacement(FKind, Expression,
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
    Result := TAtlasIdeViewerUpdater.Create(TAtlasViewerGroup.Visualizers, TAtlasIdeVisualizers.KindSource(Kind),
      Expression, TypeName, EvalResult, Point(SuggestedLeft, SuggestedTop));
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Debugger, E);
  end;
end;

{ TAtlasIdeViewerUpdater }

constructor TAtlasIdeViewerUpdater.Create(AGroup: TAtlasViewerGroup; const ASource: TAtlasViewSource;
  const AExpression, ATypeName, AEvalResult: string; const APosition: TPoint);
begin
  inherited Create;
  FGroup := AGroup;
  FSource := ASource;
  FForm := TAtlasDebugViewer.CreateViewer(Application);
  FForm.OnClosed := FormClosed;
  FForm.Left := APosition.X;
  FForm.Top := APosition.Y;
  FForm.MakeFullyVisible;
  FForm.Show;
  TAtlasIdeVisualizers.ViewerOpened(Self);
  RefreshVisualizer(AExpression, ATypeName, AEvalResult);
end;

destructor TAtlasIdeViewerUpdater.Destroy;
begin
  TAtlasIdeVisualizers.ViewerClosed(Self);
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
  TAtlasIdeVisualizers.ViewerClosed(Self);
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
  TAtlasIdeVisualizers.ViewerClosed(Self);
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

class function TAtlasIdeVisualizers.SettingsSignature: string;
begin
  Result := TAtlasDebugVisualizersSlot.Get.Signature();
end;

class procedure TAtlasIdeVisualizers.Unregister;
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

class function TAtlasIdeVisualizers.Options: TAtlasVisualizerOptions;
begin
  Result := TAtlasDebugVisualizersSlot.Get.Options();
end;

class function TAtlasIdeVisualizers.Started: Boolean;
begin
  Result := FRegistered <> nil;
end;

class procedure TAtlasIdeVisualizers.Start;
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
    if TAtlasDebugVisualizersSlot.Get.HasViewer(mKind) then
    begin
      mVisualizer := TAtlasIdeViewerVisualizer.Create(mKind);
    end
    else
    begin
      mVisualizer := TAtlasIdeVisualizer.Create(mKind);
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

class procedure TAtlasIdeVisualizers.Stop;
begin
  CloseViewers(TAtlasViewerGroup.Visualizers);
  Unregister;
  FSignature := '';
end;

class procedure TAtlasIdeVisualizers.ApplySettings;
begin
  if not TAtlasSettings.Current.DebugVisualizers then
  begin
    Stop;
    Exit;
  end;
  // Arten geändert: neu anmelden. Nicht gestartet: Das übernimmt RegisterFeatures.
  if TAtlasDebugVisualizersSlot.Get.NeedsReregister(Started, FSignature, SettingsSignature) then
  begin
    Unregister;
    Start;
  end;
end;

class function TAtlasIdeVisualizers.HoverText(const AExpression: string; const ATypeChain: array of string;
  const AEvalResult: string): string;
begin
  Result := HoverText(AExpression, ATypeChain, AEvalResult, False);
end;

class function TAtlasIdeVisualizers.HoverText(const AExpression: string; const ATypeChain: array of string;
  const AEvalResult: string; ACalls: Boolean): string;
var
  mWanted: TAtlasVisualizerOptions;
  mKind: TAtlasVisualizerKind;
  mTypeName, mClassName: string;
  mContext: TAtlasVisualizerContext;
  mChain: TArray<string>;
begin
  Result := '';
  if not TAtlasSettings.Current.DebugVisualizers then
  begin
    Exit;
  end;
  mWanted := Options;
  if ACalls then
  begin
    mWanted.Evaluation := TAtlasVisualizerEvaluation.Calls;
  end;
  mChain := nil;
  for mTypeName in ATypeChain do
  begin
    mChain := mChain + [mTypeName];
  end;
  try
    mContext := TAtlasIdeDebugEvaluator.Context(TAtlasDebuggerSettings.Current.DebugVisualizerTimeoutMs);
    // Typ unbekannt (Fenster „Auswerten“): mit erlaubten Aufrufen fragt Atlas das Objekt selbst (#3110).
    if (Length(mChain) = 0) and ACalls and TAtlasDebugVisualizersSlot.Get.IsStructured(AEvalResult) and
      mContext.Eval('(' + AExpression + ').ClassName', TAtlasVisualizerEvaluation.Calls, mClassName) then
    begin
      mChain := [TAtlasDebugVisualizersSlot.Get.Unquote(mClassName)];
    end;
    mTypeName := '';
    if Length(mChain) > 0 then
    begin
      mTypeName := mChain[0];
    end;
    if (Length(mChain) > 0) and TAtlasDebugVisualizersSlot.Get.KindOfChain(mChain, mKind) then
    begin
      if TAtlasDebugVisualizersSlot.Get.Wants(True, mKind, mWanted.Kinds) then
      begin
        Result := TAtlasDebugVisualizersSlot.Get.Replacement(mKind, AExpression, mTypeName, AEvalResult, mWanted,
          mContext);
      end;
      Exit;
    end;
    // Objekt ohne Art: Klassenname und Name statt des ersten Felds (#3110).
    Result := TAtlasDebugVisualizersSlot.Get.ObjectSummary(AExpression, mTypeName, AEvalResult, mWanted, mContext);
  except
    on E: Exception do
    begin
      TAtlasGuard.Report(TAtlasFeature.Debugger, E);
      Result := '';
    end;
  end;
end;

class function TAtlasIdeVisualizers.ViewOf(AKind: TAtlasVisualizerKind; const AExpression, ATypeName,
  AEvalResult: string): TAtlasVisualizerView;
begin
  Result := TAtlasDebugVisualizersSlot.Get.View(AKind, AExpression, ATypeName, AEvalResult, Options,
    TAtlasIdeDebugEvaluator.Context(TAtlasDebuggerSettings.Current.DebugVisualizerTimeoutMs * cViewBudgetFactor));
end;

class function TAtlasIdeVisualizers.KindSource(AKind: TAtlasVisualizerKind): TAtlasViewSource;
begin
  Result :=
    function(const AExpression, ATypeName, AEvalResult: string): TAtlasVisualizerView
    begin
      Result := ViewOf(AKind, AExpression, ATypeName, AEvalResult);
    end;
end;

class procedure TAtlasIdeVisualizers.CloseViewers(AGroup: TAtlasViewerGroup);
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

class procedure TAtlasIdeVisualizers.ViewerOpened(AViewer: TAtlasIdeViewerUpdater);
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

class procedure TAtlasIdeVisualizers.ViewerClosed(AViewer: TAtlasIdeViewerUpdater);
begin
  if FViewers <> nil then
  begin
    FViewers.Remove(AViewer);
  end;
end;

end.
