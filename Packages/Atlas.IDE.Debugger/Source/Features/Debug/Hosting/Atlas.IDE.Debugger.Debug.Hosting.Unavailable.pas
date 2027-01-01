/// <summary>„kein Zugriff auf Wert“ beim Debuggen erklären (#840) in der IDE: Grund im Hover und Korrekturen nach
/// Bestätigung.</summary>
/// <remarks>
/// „kein Zugriff auf Wert“ beim Debuggen erklären (#840) in der IDE:
///   - Explain (Hover, über IAtlasDebugValueDetails):
///     Erkennt TAtlasDebugUnavailable den Fehlertext des Debuggers (bekannte
///     Texte und Ergänzungen aus %LOCALAPPDATA%\Atlas\debug-unavailable.txt),
///     steht sofort „‹kein Zugriff›“ mit „Ursache wird ermittelt …“ im Tooltip.
///     Atlas liest den Ausführungspunkt (oberster Rahmen), gleicht dessen Datei
///     im Hauptthread ab und fragt im Hintergrund atlas/debugUnavailable für
///     den ersten Bezeichner des Ausdrucks. Ohne laufenden Server, ohne Quelltext
///     am Halt oder ohne Antwort erklärt Atlas nur mit den Tatsachen des
///     Plugins (startet keinen Server).
///   - Tatsachen des Plugins: Konfiguration und Optionen beim Start
///     (TAtlasIdeDebugSession.Launch.Value) und ob der Halt außerhalb des
///     eigenen Codes liegt (TAtlasIdeDebugSources.OwnCode, #578).
///   - Texte der Ursache, der Herkunft des Schalters, der geprüften Punkte und
///     der Korrekturen kommen aus TAtlasExplainStrings
///     (Atlas.IDE.Debugger.Debug.Hosting.ExplainTexts).
///   - Fix (Klick auf eine Korrektur im Tooltip), jede erst nach einer Vorschau
///     mit Bestätigung (ausgeführt von TAtlasIdeDebugUnavailableFixes):
///       RestartWithDebug: Programm zurücksetzen (Aktion der IDE wie Strg+F2),
///         Konfiguration mit Debug-Informationen wählen („Debug“ zuerst) und
///         nach dem Ende der Sitzung „Start“ auslösen. Zurück: die frühere
///         Konfiguration in der Projektverwaltung wieder wählen.
///       RoutineOptimization, UnitOptimization: Einfügungen des Servers über
///         TAtlasDebugHost.ApplyEdit; Strg+Z bzw. „Letzte Atlas-Änderung
///         zurücknehmen“ nimmt sie zurück.
///       DebugDcus: DCC_DebugDCUs in der Konfiguration des Starts auf true. Die
///         Projektoptionen kennen kein Strg+Z; die Vorschau nennt den alten
///         Wert, die Meldungsansicht wiederholt ihn mit dem Weg zurück.
///       ShowDirective: springt zur Direktive des Schalters.
/// Ohne debug.explainUnavailable bleibt der Wert unverändert (Fehler wie bisher
/// ausgeblendet). Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.Unavailable;

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.Plugin.Diagnostics.WorkerSlot,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Hover.Contract.DebugValue,
  Atlas.IDE.Debugger.Debug.Contract.Unavailable,
  Atlas.IDE.Debugger.Debug.Hosting.Listener,
  Atlas.IDE.Debugger.Debug.Contract,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  /// <summary>Laufende Sitzung oder nil; startet keinen Server.</summary>
  TAtlasUnavailableSessionFunc = reference to function: TLspSession;

  TAtlasIdeDebugUnavailable = class;

  /// <summary>Laufender Teil zu TAtlasIdeDebugUnavailable; es legt ihn beim Start an und gibt ihn frei.</summary>
  TAtlasIdeDebugUnavailableWorker = class
  private
    FOwner: TAtlasIdeDebugUnavailable;
  public const
    cRequestTimeoutMs = 3000;
  private type
    TListener = class(TAtlasDebugListener)
    private
      FOwner: TAtlasIdeDebugUnavailable;
    public
      /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
      constructor Create(AOwner: TAtlasIdeDebugUnavailable);
      procedure DebugEnded; override;
    end;
  private
    FSession: TAtlasUnavailableSessionFunc;
    FMessage: TProc<string>;
    FListener: IAtlasDebugListener;
    FWorkers: TAtlasWorkerSlot;
    FRequest: Integer;
    // Letzte Erklärung: die Korrekturen brauchen ihre Tatsachen (Einfügungen, Schalter).
    FLastExpression: string;
    FLastFacts: TAtlasUnavailableFacts;
    FLastExplanation: TAtlasUnavailableExplanation;
    // Nach dem Zurücksetzen „Start“ auslösen (RestartWithDebug).
    FRestartPending: Boolean;
    /// <summary>Legt den Teil an; ASession liefert die Sitzung, AMessage schreibt eine Zeile in die
    /// Meldungsansicht.</summary>
    constructor Create(AOwner: TAtlasIdeDebugUnavailable; const ASession: TAtlasUnavailableSessionFunc;
      const AMessage: TProc<string>);
    /// <summary>Gibt AValue mit wartender Erklärung zurück und ermittelt den Grund im Hintergrund; ADone erhält das
    /// Ergebnis.</summary>
    function ExplainValue(const AValue: TAtlasDebugValue; const ADone: TAtlasDebugValueEvent): TAtlasDebugValue;
    /// <summary>Übernimmt die Tatsachen zur Anfrage ARequest und meldet die Erklärung, wenn die Anfrage noch
    /// gilt.</summary>
    procedure Accept(ARequest: Integer; const AValue: TAtlasDebugValue; const AFacts: TAtlasUnavailableFacts;
      const ADone: TAtlasDebugValueEvent);
    /// <summary>Führt die Korrektur AFix zum Wert AValue aus, wenn sie zur letzten Erklärung passt.</summary>
    procedure RunFix(const AValue: TAtlasDebugValue; AFix: TAtlasUnavailableFix);
    /// <summary>Ohne Server oder Quelltext: nur die Tatsachen des Plugins.</summary>
    function ExplainLocally(const AValue: TAtlasDebugValue; const AFacts: TAtlasUnavailableFacts): TAtlasDebugValue;
    /// <summary>Im Hintergrund nach dem ersten Bezeichner von AValue.Expression fragen; die Antwort geht über
    /// Accept an ADone.</summary>
    procedure StartFetch(ASession: TLspSession; const AFileName: string; ALine: Integer;
      const AValue: TAtlasDebugValue; const AFacts: TAtlasUnavailableFacts; const ADone: TAtlasDebugValueEvent);
    /// <summary>Startet das Programm mit Debug-Informationen neu.</summary>
    procedure RestartWithDebug;
    /// <summary>Schreibt AText in die Meldungsansicht.</summary>
    procedure Say(AText: string);
  public
    destructor Destroy; override;
  end;

  TAtlasIdeDebugUnavailable = class
  private
    FDebug: TAtlasDebugContext;
    FInstance: TAtlasIdeDebugUnavailableWorker;
    FPatterns: TArray<string>;
    FPatternsLoaded: Boolean;
    /// <summary>Datei (vollständig) und Zeile (0-basiert) des Ausführungspunkts; False ohne Quelltext.</summary>
    function StopLocation(out AFileName: string; out ALine: Integer): Boolean;
    /// <summary>Tatsachen zum Start: Konfiguration und Debug-Informationen.</summary>
    function LaunchFacts: TAtlasUnavailableLaunch;
    /// <summary>Im Hintergrund-Thread: fragen und lesen.</summary>
    procedure Fetch(ASession: TLspSession; const AFileName: string; ALine: Integer; const AName: string;
      var AFacts: TAtlasUnavailableFacts);
    /// <summary>Texte der Erklärung in AValue.Note.</summary>
    function Describe(const AValue: TAtlasDebugValue; const AExplanation: TAtlasUnavailableExplanation;
      const AFacts: TAtlasUnavailableFacts): TAtlasDebugValue;
    /// <summary>Herkunft des Schalters ASwitch als Text (Direktive oder Option AOption der Konfiguration
    /// AConfiguration).</summary>
    function OriginText(const ASwitch: TAtlasUnavailableSwitch; const AOption, AConfiguration: string): string;
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext);
    /// <summary>AMessage: Zeile für die Meldungsansicht.</summary>
    procedure Start(const ASession: TAtlasUnavailableSessionFunc; const AMessage: TProc<string>);
    /// <summary>Beendet den Teil.</summary>
    procedure Release;
    /// <summary>Teil gestartet?</summary>
    function Started: Boolean;
    /// <summary>debug.explainUnavailable an (und Atlas an)?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Ergänzungen neu lesen (nach Änderung der Einstellungen).</summary>
    procedure ApplySettings;
    /// <summary>Muster aus %LOCALAPPDATA%\Atlas\debug-unavailable.txt (einmal gelesen).</summary>
    function Patterns: TArray<string>;
    /// <summary>„‹kein Zugriff›“ für die Werte im Editor; '' wenn abgeschaltet.</summary>
    function InlineCaption: string;
    /// <summary>Für den Hover: AValue mit vorläufiger Erklärung; die fertige an ADone. Unverändert, wenn
    /// abgeschaltet, nicht gestartet oder kein bekannter Text.</summary>
    function Explain(const AValue: TAtlasDebugValue; const ADone: TAtlasDebugValueEvent): TAtlasDebugValue;
    /// <summary>Korrektur AIndex aus AValue.Note.Fixes ausführen (nach Vorschau).</summary>
    procedure Fix(const AValue: TAtlasDebugValue; AIndex: Integer);
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  System.IOUtils,
  System.JSON,
  ToolsAPI,
  Atlas.Plugin.Settings.Values,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Files.Service,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.UnavailableFixes,
  Atlas.IDE.Debugger.Debug.Hosting.ExplainTexts,
  Atlas.Plugin.Calls.Optional,
  Atlas.Text.Files,
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.Text.AppData;

const
  cDebugDcusOption = TAtlasUnavailableOptions.cDebugDcusOption;
  cDebugInfoOption = TAtlasUnavailableOptions.cDebugInfoOption;

function CheckText(ACheck: TAtlasUnavailableCheck): string;
const
  cIds: array[TAtlasUnavailableCheck] of TAtlasExplainTextId = (TAtlasExplainTextId.DebugUnavailableCheckConfiguration,
    TAtlasExplainTextId.DebugUnavailableCheckSymbols, TAtlasExplainTextId.DebugUnavailableCheckOptimization,
    TAtlasExplainTextId.DebugUnavailableCheckLifetime, TAtlasExplainTextId.DebugUnavailableCheckInline,
    TAtlasExplainTextId.DebugUnavailableCheckLibrary);
begin
  Result := TAtlasExplainStrings.Text(cIds[ACheck]);
end;

/// <summary>Zusatz zur Lebensdauer (1-basierte Zeilen); '' ohne.</summary>
function LifetimeText(ALifetime: TAtlasValueLifetime; const AFacts: TAtlasUnavailableFacts): string;
begin
  case ALifetime of
    TAtlasValueLifetime.Unused:
      Result := TAtlasExplainStrings.Text(TAtlasExplainTextId.DebugUnavailableUnused);
    TAtlasValueLifetime.Before:
      Result := TAtlasExplainStrings.Fmt(TAtlasExplainTextId.DebugUnavailableNotYet, [AFacts.FirstUse + 1]);
    TAtlasValueLifetime.After:
      Result := TAtlasExplainStrings.Fmt(TAtlasExplainTextId.DebugUnavailableNoLonger, [AFacts.LastUse + 1]);
  else
    Result := '';
  end;
end;

{ TAtlasIdeDebugUnavailableWorker.TListener }

constructor TAtlasIdeDebugUnavailableWorker.TListener.Create(AOwner: TAtlasIdeDebugUnavailable);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TAtlasIdeDebugUnavailableWorker.TListener.DebugEnded;
begin
  if (FOwner.FInstance = nil) or not FOwner.FInstance.FRestartPending then
  begin
    Exit;
  end;
  FOwner.FInstance.FRestartPending := False;
  TAtlasIdeDebugUnavailableFixes.Run(FOwner.FInstance.Say);
end;

{ TAtlasIdeDebugUnavailableWorker }

constructor TAtlasIdeDebugUnavailableWorker.Create(AOwner: TAtlasIdeDebugUnavailable;
  const ASession: TAtlasUnavailableSessionFunc;
  const AMessage: TProc<string>);
begin
  FOwner := AOwner;
  inherited Create;
  FSession := ASession;
  FMessage := AMessage;
  FWorkers := TAtlasWorkerSlot.Create(HInstance);
  FListener := TListener.Create(FOwner);
  FOwner.FDebug.Session.AddListener(FListener);
end;

destructor TAtlasIdeDebugUnavailableWorker.Destroy;
begin
  if FListener <> nil then
  begin
    FOwner.FDebug.Session.RemoveListener(FListener);
  end;
  FListener := nil;
  // Laufende Anfragen halten die Sitzung als rohen Zeiger: abwarten.
  if FWorkers <> nil then
  begin
    FWorkers.Stop(TAtlasWorkerSlot.cWaitForever);
  end;
  FreeAndNil(FWorkers);
  FLastFacts := Default(TAtlasUnavailableFacts);
  FLastExplanation := Default(TAtlasUnavailableExplanation);
  inherited Destroy;
end;

function TAtlasIdeDebugUnavailableWorker.ExplainValue(const AValue: TAtlasDebugValue;
  const ADone: TAtlasDebugValueEvent): TAtlasDebugValue;
var
  mSession: TLspSession;
  mBuffer: IOTAEditBuffer;
  mFileName, mName: string;
  mLine: Integer;
  mFacts: TAtlasUnavailableFacts;
  mLocated: Boolean;
begin
  Result := AValue;
  Result.Note.Caption := TAtlasExplainStrings.Text(TAtlasExplainTextId.DebugUnavailableCaption);
  Result.Note.Pending := True;
  mLocated := FOwner.StopLocation(mFileName, mLine);
  mFacts := TAtlasUnavailableFacts.Create(FOwner.LaunchFacts, mLocated and
    not FOwner.FDebug.CallStackLogic.IsOwnFile(FOwner.FDebug.Sources.OwnCode, mFileName));
  mName := FOwner.FDebug.ValueLogic.Unavailable.RootName(AValue.Expression);
  mSession := nil;
  if Assigned(FSession) then
  begin
    mSession := FSession();
  end;
  mBuffer := nil;
  if mLocated then
  begin
    mBuffer := TAtlasIdeFiles.BufferOf(mFileName);
  end;
  Inc(FRequest);
  if not FOwner.FDebug.ValueLogic.Unavailable.AskServer(mSession <> nil, mBuffer <> nil, mName) then
  begin
    Result := ExplainLocally(AValue, mFacts);
    Exit;
  end;
  mFileName := mBuffer.FileName;
  // Im Hauptthread: Die Sitzung führt ihre Dokumentstände nicht threadsicher.
  mSession.Sync(mFileName, TAtlasEditorBuffer.Text(mBuffer));
  StartFetch(mSession, mFileName, mLine, AValue, mFacts, ADone);
end;

procedure TAtlasIdeDebugUnavailableWorker.Accept(ARequest: Integer; const AValue: TAtlasDebugValue;
  const AFacts: TAtlasUnavailableFacts; const ADone: TAtlasDebugValueEvent);
var
  mExplanation: TAtlasUnavailableExplanation;
begin
  FWorkers.Prune;
  // Nur die jüngste Anfrage; ein Halt danach macht die Erklärung wertlos (der Hover fragt neu).
  if (ARequest <> FRequest) or not TAtlasIdeDebugUnavailable.Enabled or (TAtlasIdeDebugSession.StoppedThread = nil) then
  begin
    Exit;
  end;
  mExplanation := FOwner.FDebug.ValueLogic.Unavailable.Explain(AFacts);
  FLastExpression := AValue.Expression;
  FLastFacts := AFacts;
  FLastExplanation := mExplanation;
  if Assigned(ADone) then
  begin
    ADone(FOwner.Describe(AValue, mExplanation, AFacts));
  end;
end;

procedure TAtlasIdeDebugUnavailableWorker.RunFix(const AValue: TAtlasDebugValue; AFix: TAtlasUnavailableFix);
begin
  // Die Tatsachen gehören zur letzten Erklärung; für einen anderen Ausdruck fehlen sie.
  if not FOwner.FDebug.ValueLogic.Unavailable.FixAllowed(AValue.Expression, FLastExpression, FLastExplanation,
    AFix) then
  begin
    Exit;
  end;
  case AFix of
    TAtlasUnavailableFix.RestartWithDebug:
      RestartWithDebug;
    TAtlasUnavailableFix.RoutineOptimization, TAtlasUnavailableFix.UnitOptimization:
      FOwner.FDebug.UnavailableFixes.ApplyEdit(AFix, FLastFacts, Say);
    TAtlasUnavailableFix.DebugDcus:
      FOwner.FDebug.UnavailableFixes.UseDebugDcus(FLastFacts.Launch.Configuration, Say);
    TAtlasUnavailableFix.ShowDirective:
      TAtlasIdeDebugUnavailableFixes.ShowDirective(FLastExplanation.Switch);
  end;
end;

function TAtlasIdeDebugUnavailableWorker.ExplainLocally(const AValue: TAtlasDebugValue;
  const AFacts: TAtlasUnavailableFacts): TAtlasDebugValue;
begin
  FLastExpression := AValue.Expression;
  FLastFacts := AFacts;
  FLastExplanation := FOwner.FDebug.ValueLogic.Unavailable.Explain(AFacts);
  Result := FOwner.Describe(AValue, FLastExplanation, AFacts);
end;

procedure TAtlasIdeDebugUnavailableWorker.StartFetch(ASession: TLspSession; const AFileName: string; ALine: Integer;
  const AValue: TAtlasDebugValue; const AFacts: TAtlasUnavailableFacts; const ADone: TAtlasDebugValueEvent);
var
  mOwner: TAtlasIdeDebugUnavailable;
  mName: string;
  mRequest: Integer;
  mFacts: TAtlasUnavailableFacts;
  mValue: TAtlasDebugValue;
  mWorker: TThread;
begin
  mName := FOwner.FDebug.ValueLogic.Unavailable.RootName(AValue.Expression);
  mRequest := FRequest;
  mFacts := AFacts;
  mValue := AValue;
  mOwner := FOwner;
  mWorker := TThread.CreateAnonymousThread(
    procedure
    var
      mAnswer: TAtlasUnavailableFacts;
    begin
      mAnswer := mFacts;
      mOwner.Fetch(ASession, AFileName, ALine, mName, mAnswer);
      // Beim Entladen verworfen; der Besitzer gilt bis dahin.
      mOwner.FDebug.Queue(
        procedure
        begin
          if mOwner.FInstance <> nil then
          begin
            mOwner.FInstance.Accept(mRequest, mValue, mAnswer, ADone);
          end;
        end);
    end);
  FWorkers.Start(mWorker);
end;

procedure TAtlasIdeDebugUnavailableWorker.RestartWithDebug;
begin
  if not FOwner.FDebug.UnavailableFixes.PrepareRestart(Say) then
  begin
    Exit;
  end;
  if not FOwner.FDebug.Session.Active then
  begin
    TAtlasIdeDebugUnavailableFixes.Run(Say);
    Exit;
  end;
  // Start erst, wenn der letzte Prozess weg ist (TListener.DebugEnded).
  FRestartPending := True;
  if not TAtlasIdeDebugUnavailableFixes.Reset(Say) then
  begin
    FRestartPending := False;
  end;
end;

procedure TAtlasIdeDebugUnavailableWorker.Say(AText: string);
begin
  TAtlasCalls.Send(FMessage, AText);
end;

{ TAtlasIdeDebugUnavailable }

constructor TAtlasIdeDebugUnavailable.Create(ADebug: TAtlasDebugContext);
begin
  inherited Create;
  FDebug := ADebug;
end;

function TAtlasIdeDebugUnavailable.StopLocation(out AFileName: string; out ALine: Integer): Boolean;
var
  mFrames: TAtlasDebugFrames;
begin
  AFileName := '';
  ALine := -1;
  Result := (TAtlasIdeDebugSession.ReadStack(TAtlasIdeDebugSession.StoppedThread, 1, mFrames) =
    TAtlasDebugStackRead.Ready) and (Length(mFrames) > 0) and mFrames[0].HasSource;
  if not Result then
  begin
    Exit;
  end;
  FDebug.Sources.MarkFrames(mFrames);
  AFileName := mFrames[0].FileName;
  ALine := mFrames[0].Line - 1;
end;

function TAtlasIdeDebugUnavailable.LaunchFacts: TAtlasUnavailableLaunch;
begin
  Result := Default(TAtlasUnavailableLaunch);
  Result.Configuration := FDebug.Session.Launch.Configuration;
  Result.Known := Result.Configuration <> '';
  Result.DebugInfo := FDebug.Session.Launch.Value(cDebugInfoOption);
  Result.LocalSymbols := FDebug.Session.Launch.Value(TAtlasUnavailableOptions.cLocalSymbolsOption);
  Result.Optimization := FDebug.Session.Launch.Value(TAtlasUnavailableOptions.cOptimizeOption);
  Result.DebugDcus := FDebug.Session.Launch.Value(cDebugDcusOption);
end;

procedure TAtlasIdeDebugUnavailable.Fetch(ASession: TLspSession; const AFileName: string; ALine: Integer;
  const AName: string; var AFacts: TAtlasUnavailableFacts);
var
  mResponse: TJSONValue;
begin
  mResponse := nil;
  try
    try
      mResponse := ASession.DebugUnavailable(AFileName, ALine, AName,
        TAtlasIdeDebugUnavailableWorker.cRequestTimeoutMs);
      FDebug.ValueLogic.Unavailable.ReadServer(AFacts, mResponse);
    except
      // Server langsam oder weg: nur die Tatsachen des Plugins.
      on ELspClientError do
      begin
        AFacts.Server := False;
      end;
    end;
  finally
    mResponse.Free;
  end;
end;

function TAtlasIdeDebugUnavailable.Describe(const AValue: TAtlasDebugValue;
  const AExplanation: TAtlasUnavailableExplanation; const AFacts: TAtlasUnavailableFacts): TAtlasDebugValue;
var
  mNote: TAtlasDebugValueNote;
  mCheck: TAtlasUnavailableCheck;
  mFix: TAtlasUnavailableFix;
begin
  Result := AValue;
  mNote := Default(TAtlasDebugValueNote);
  mNote.Caption := TAtlasExplainStrings.Text(TAtlasExplainTextId.DebugUnavailableCaption);
  case AExplanation.Cause of
    TAtlasUnavailableCause.ReleaseBuild:
      mNote.Reason := TAtlasExplainStrings.Fmt(TAtlasExplainTextId.DebugUnavailableRelease,
        [AExplanation.Configuration]);
    TAtlasUnavailableCause.NoDebugInfo:
      mNote.Reason := TAtlasExplainStrings.Text(TAtlasExplainTextId.DebugUnavailableNoDebugInfo);
    TAtlasUnavailableCause.NoLocalSymbols:
      mNote.Reason := TAtlasExplainStrings.Text(TAtlasExplainTextId.DebugUnavailableNoLocalSymbols);
    TAtlasUnavailableCause.Optimization:
      mNote.Reason := TAtlasExplainStrings.Text(TAtlasExplainTextId.DebugUnavailableOptimization);
    TAtlasUnavailableCause.Lifetime:
      mNote.Reason := TAtlasExplainStrings.Text(TAtlasExplainTextId.DebugUnavailableLifetime);
    TAtlasUnavailableCause.InlineRoutine:
      mNote.Reason := TAtlasExplainStrings.Fmt(TAtlasExplainTextId.DebugUnavailableInline, [AExplanation.RoutineName]);
    TAtlasUnavailableCause.LibraryFrame:
      mNote.Reason := TAtlasExplainStrings.Text(TAtlasExplainTextId.DebugUnavailableLibrary);
  else
    begin
      mNote.Reason := TAtlasExplainStrings.Text(TAtlasExplainTextId.DebugUnavailableUnknown);
      for mCheck in AExplanation.Checked do
      begin
        mNote.Checked := mNote.Checked + [CheckText(mCheck)];
      end;
    end;
  end;
  if FDebug.ValueLogic.Unavailable.WithLifetime(AExplanation.Cause) then
  begin
    mNote.Reason := FDebug.ValueLogic.Unavailable.Joined(mNote.Reason, LifetimeText(AExplanation.Lifetime, AFacts));
  end;
  if FDebug.ValueLogic.Unavailable.OptionOf(AExplanation.Cause) <> '' then
  begin
    mNote.Origin := OriginText(AExplanation.Switch, FDebug.ValueLogic.Unavailable.OptionOf(AExplanation.Cause),
      AExplanation.Configuration);
  end;
  for mFix in AExplanation.Fixes do
  begin
    mNote.Fixes := mNote.Fixes + [TAtlasDebugValueFix.Create(Ord(mFix),
      TAtlasIdeDebugUnavailableFixes.FixText(mFix))];
  end;
  Result.Note := mNote;
end;

function TAtlasIdeDebugUnavailable.OriginText(const ASwitch: TAtlasUnavailableSwitch;
  const AOption, AConfiguration: string): string;
begin
  case FDebug.ValueLogic.Unavailable.OriginOf(ASwitch) of
    TAtlasUnavailableOrigin.Directive:
      Result := TAtlasExplainStrings.Fmt(TAtlasExplainTextId.DebugUnavailableOriginDirective, [ASwitch.OriginText,
        ExtractFileName(ASwitch.FileName), ASwitch.Line + 1]);
    TAtlasUnavailableOrigin.Project:
      Result := TAtlasExplainStrings.Fmt(TAtlasExplainTextId.DebugUnavailableOriginProject, [AOption, AConfiguration]);
    TAtlasUnavailableOrigin.Default:
      Result := TAtlasExplainStrings.Text(TAtlasExplainTextId.DebugUnavailableOriginDefault);
  else
    Result := '';
  end;
end;

procedure TAtlasIdeDebugUnavailable.Start(const ASession: TAtlasUnavailableSessionFunc;
  const AMessage: TProc<string>);
begin
  if FInstance = nil then
  begin
    FInstance := TAtlasIdeDebugUnavailableWorker.Create(Self, ASession, AMessage);
  end;
end;

procedure TAtlasIdeDebugUnavailable.Release;
var
  mInstance: TAtlasIdeDebugUnavailableWorker;
begin
  if FInstance = nil then
  begin
    Exit;
  end;
  mInstance := FInstance;
  FInstance := nil;
  mInstance.Free;
  FPatterns := nil;
  FPatternsLoaded := False;
end;

function TAtlasIdeDebugUnavailable.Started: Boolean;
begin
  Result := FInstance <> nil;
end;

class function TAtlasIdeDebugUnavailable.Enabled: Boolean;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasSettings.Current;
  Result := mSettings.Enabled and TAtlasDebuggerSettings.From(mSettings).DebugExplainUnavailable;
end;

procedure TAtlasIdeDebugUnavailable.ApplySettings;
begin
  FPatternsLoaded := False;
  FPatterns := nil;
end;

function TAtlasIdeDebugUnavailable.Patterns: TArray<string>;
var
  mFileName, mText: string;
begin
  if not FPatternsLoaded then
  begin
    FPatternsLoaded := True;
    FPatterns := nil;
    try
      mFileName := TPath.Combine(TPath.Combine(TAppData.Local, 'Atlas'),
        TAtlasUnavailableOptions.cUserFileName);
      if TFile.Exists(mFileName) then
      begin
        mText := TFile.ReadAllText(mFileName, TEncoding.UTF8);
        FPatterns := FDebug.ValueLogic.Unavailable.ParsePatterns(mText);
      end;
    except
      // Unlesbare Ergänzungen: es gelten die bekannten Texte.
      on E: Exception do
      begin
        if not TTextFiles.IsFileError(E) then
        begin
          raise;
        end;
        FPatterns := nil;
      end;
    end;
  end;
  Result := FPatterns;
end;

function TAtlasIdeDebugUnavailable.InlineCaption: string;
begin
  Result := '';
  if (FInstance <> nil) and Enabled then
  begin
    Result := TAtlasExplainStrings.Text(TAtlasExplainTextId.DebugUnavailableCaption);
  end;
end;

function TAtlasIdeDebugUnavailable.Explain(const AValue: TAtlasDebugValue;
  const ADone: TAtlasDebugValueEvent): TAtlasDebugValue;
begin
  Result := AValue;
  if (FInstance = nil) or not Enabled or not FDebug.ValueLogic.Unavailable.CanExplain(AValue, Patterns) then
  begin
    Exit;
  end;
  Result := FInstance.ExplainValue(AValue, ADone);
end;

procedure TAtlasIdeDebugUnavailable.Fix(const AValue: TAtlasDebugValue; AIndex: Integer);
var
  mFix: TAtlasUnavailableFix;
begin
  if (FInstance <> nil) and Enabled and FDebug.ValueLogic.Unavailable.FixOf(AValue, AIndex, mFix) then
  begin
    FInstance.RunFix(AValue, mFix);
  end;
end;

end.
