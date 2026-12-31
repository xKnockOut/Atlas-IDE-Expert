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
///     (TAtlasIdeDebugSession.LaunchValue) und ob der Halt außerhalb des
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
  Atlas.IDE.Debugger.Debug.Hosting.Session;

type
  /// <summary>Laufende Sitzung oder nil; startet keinen Server.</summary>
  TAtlasUnavailableSessionFunc = reference to function: TLspSession;

  TAtlasIdeDebugUnavailable = class
  public const
    cRequestTimeoutMs = 3000;
  private type
    TListener = class(TAtlasDebugListener)
    public
      procedure DebugEnded; override;
    end;
  private class var
    FInstance: TAtlasIdeDebugUnavailable;
    FPatterns: TArray<string>;
    FPatternsLoaded: Boolean;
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
    constructor Create(const ASession: TAtlasUnavailableSessionFunc; const AMessage: TProc<string>);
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
    /// <summary>Datei (vollständig) und Zeile (0-basiert) des Ausführungspunkts; False ohne Quelltext.</summary>
    class function StopLocation(out AFileName: string; out ALine: Integer): Boolean; static;
    /// <summary>Tatsachen zum Start: Konfiguration und Debug-Informationen.</summary>
    class function LaunchFacts: TAtlasUnavailableLaunch; static;
    /// <summary>Im Hintergrund-Thread: fragen und lesen.</summary>
    class procedure Fetch(ASession: TLspSession; const AFileName: string; ALine: Integer; const AName: string;
      var AFacts: TAtlasUnavailableFacts); static;
    /// <summary>Texte der Erklärung in AValue.Note.</summary>
    class function Describe(const AValue: TAtlasDebugValue; const AExplanation: TAtlasUnavailableExplanation;
      const AFacts: TAtlasUnavailableFacts): TAtlasDebugValue; static;
    /// <summary>Herkunft des Schalters ASwitch als Text (Direktive oder Option AOption der Konfiguration
    /// AConfiguration).</summary>
    class function OriginText(const ASwitch: TAtlasUnavailableSwitch; const AOption, AConfiguration: string): string;
      static;
  public
    destructor Destroy; override;
    /// <summary>AMessage: Zeile für die Meldungsansicht.</summary>
    class procedure Start(const ASession: TAtlasUnavailableSessionFunc; const AMessage: TProc<string>); static;
    /// <summary>Beendet den Teil.</summary>
    class procedure Release; static;
    /// <summary>Teil gestartet?</summary>
    class function Started: Boolean; static;
    /// <summary>debug.explainUnavailable an (und Atlas an)?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Ergänzungen neu lesen (nach Änderung der Einstellungen).</summary>
    class procedure ApplySettings; static;
    /// <summary>Muster aus %LOCALAPPDATA%\Atlas\debug-unavailable.txt (einmal gelesen).</summary>
    class function Patterns: TArray<string>; static;
    /// <summary>„‹kein Zugriff›“ für die Werte im Editor; '' wenn abgeschaltet.</summary>
    class function InlineCaption: string; static;
    /// <summary>Für den Hover: AValue mit vorläufiger Erklärung; die fertige an ADone. Unverändert, wenn
    /// abgeschaltet, nicht gestartet oder kein bekannter Text.</summary>
    class function Explain(const AValue: TAtlasDebugValue; const ADone: TAtlasDebugValueEvent): TAtlasDebugValue;
      static;
    /// <summary>Korrektur AIndex aus AValue.Note.Fixes ausführen (nach Vorschau).</summary>
    class procedure Fix(const AValue: TAtlasDebugValue; AIndex: Integer); static;
  end;

implementation

uses
  System.IOUtils,
  System.JSON,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Settings.Values,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Files.Service,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Debugger.Debug.Hosting.Logic,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.Sources,
  Atlas.IDE.Debugger.Debug.Hosting.UnavailableFixes,
  Atlas.IDE.Debugger.Debug.Hosting.ExplainTexts,
  Atlas.Plugin.Calls.Optional,
  Atlas.Text.Files,
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic,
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

{ TAtlasIdeDebugUnavailable.TListener }

procedure TAtlasIdeDebugUnavailable.TListener.DebugEnded;
begin
  if (FInstance = nil) or not FInstance.FRestartPending then
  begin
    Exit;
  end;
  FInstance.FRestartPending := False;
  TAtlasIdeDebugUnavailableFixes.Run(FInstance.Say);
end;

{ TAtlasIdeDebugUnavailable }

constructor TAtlasIdeDebugUnavailable.Create(const ASession: TAtlasUnavailableSessionFunc;
  const AMessage: TProc<string>);
begin
  inherited Create;
  FSession := ASession;
  FMessage := AMessage;
  FWorkers := TAtlasWorkerSlot.Create(HInstance);
  FListener := TListener.Create;
  TAtlasIdeDebugSession.AddListener(FListener);
end;

destructor TAtlasIdeDebugUnavailable.Destroy;
begin
  if FListener <> nil then
  begin
    TAtlasIdeDebugSession.RemoveListener(FListener);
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

function TAtlasIdeDebugUnavailable.ExplainValue(const AValue: TAtlasDebugValue;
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
  mLocated := StopLocation(mFileName, mLine);
  mFacts := TAtlasUnavailableFacts.Create(LaunchFacts, mLocated and
    not TAtlasDebugCallStackSlot.Get.IsOwnFile(TAtlasIdeDebugSources.OwnCode, mFileName));
  mName := TAtlasDebugUnavailableSlot.Get.RootName(AValue.Expression);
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
  if not TAtlasDebugUnavailableSlot.Get.AskServer(mSession <> nil, mBuffer <> nil, mName) then
  begin
    Result := ExplainLocally(AValue, mFacts);
    Exit;
  end;
  mFileName := mBuffer.FileName;
  // Im Hauptthread: Die Sitzung führt ihre Dokumentstände nicht threadsicher.
  mSession.Sync(mFileName, TAtlasEditorBuffer.Text(mBuffer));
  StartFetch(mSession, mFileName, mLine, AValue, mFacts, ADone);
end;

procedure TAtlasIdeDebugUnavailable.Accept(ARequest: Integer; const AValue: TAtlasDebugValue;
  const AFacts: TAtlasUnavailableFacts; const ADone: TAtlasDebugValueEvent);
var
  mExplanation: TAtlasUnavailableExplanation;
begin
  FWorkers.Prune;
  // Nur die jüngste Anfrage; ein Halt danach macht die Erklärung wertlos (der Hover fragt neu).
  if (ARequest <> FRequest) or not Enabled or (TAtlasIdeDebugSession.StoppedThread = nil) then
  begin
    Exit;
  end;
  mExplanation := TAtlasDebugUnavailableSlot.Get.Explain(AFacts);
  FLastExpression := AValue.Expression;
  FLastFacts := AFacts;
  FLastExplanation := mExplanation;
  if Assigned(ADone) then
  begin
    ADone(Describe(AValue, mExplanation, AFacts));
  end;
end;

procedure TAtlasIdeDebugUnavailable.RunFix(const AValue: TAtlasDebugValue; AFix: TAtlasUnavailableFix);
begin
  // Die Tatsachen gehören zur letzten Erklärung; für einen anderen Ausdruck fehlen sie.
  if not TAtlasDebugUnavailableSlot.Get.FixAllowed(AValue.Expression, FLastExpression, FLastExplanation, AFix) then
  begin
    Exit;
  end;
  case AFix of
    TAtlasUnavailableFix.RestartWithDebug:
      RestartWithDebug;
    TAtlasUnavailableFix.RoutineOptimization, TAtlasUnavailableFix.UnitOptimization:
      TAtlasIdeDebugUnavailableFixes.ApplyEdit(AFix, FLastFacts, Say);
    TAtlasUnavailableFix.DebugDcus:
      TAtlasIdeDebugUnavailableFixes.UseDebugDcus(FLastFacts.Launch.Configuration, Say);
    TAtlasUnavailableFix.ShowDirective:
      TAtlasIdeDebugUnavailableFixes.ShowDirective(FLastExplanation.Switch);
  end;
end;

function TAtlasIdeDebugUnavailable.ExplainLocally(const AValue: TAtlasDebugValue;
  const AFacts: TAtlasUnavailableFacts): TAtlasDebugValue;
begin
  FLastExpression := AValue.Expression;
  FLastFacts := AFacts;
  FLastExplanation := TAtlasDebugUnavailableSlot.Get.Explain(AFacts);
  Result := Describe(AValue, FLastExplanation, AFacts);
end;

procedure TAtlasIdeDebugUnavailable.StartFetch(ASession: TLspSession; const AFileName: string; ALine: Integer;
  const AValue: TAtlasDebugValue; const AFacts: TAtlasUnavailableFacts; const ADone: TAtlasDebugValueEvent);
var
  mName: string;
  mRequest: Integer;
  mFacts: TAtlasUnavailableFacts;
  mValue: TAtlasDebugValue;
  mWorker: TThread;
begin
  mName := TAtlasDebugUnavailableSlot.Get.RootName(AValue.Expression);
  mRequest := FRequest;
  mFacts := AFacts;
  mValue := AValue;
  mWorker := TThread.CreateAnonymousThread(
    procedure
    var
      mAnswer: TAtlasUnavailableFacts;
    begin
      mAnswer := mFacts;
      Fetch(ASession, AFileName, ALine, mName, mAnswer);
      // Atlas gehört der Eintrag: beim Entladen verworfen.
      TAtlasMainThread.Queue(TAtlasFeature.Debugger,
        procedure
        begin
          if FInstance <> nil then
          begin
            TAtlasGuard.Run(TAtlasFeature.Debugger,
              procedure
              begin
                if FInstance <> nil then
                begin
                  FInstance.Accept(mRequest, mValue, mAnswer, ADone);
                end;
              end);
          end;
        end);
    end);
  FWorkers.Start(mWorker);
end;

procedure TAtlasIdeDebugUnavailable.RestartWithDebug;
begin
  if not TAtlasIdeDebugUnavailableFixes.PrepareRestart(Say) then
  begin
    Exit;
  end;
  if not TAtlasIdeDebugSession.Active then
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

procedure TAtlasIdeDebugUnavailable.Say(AText: string);
begin
  TAtlasCalls.Send(FMessage, AText);
end;

class function TAtlasIdeDebugUnavailable.StopLocation(out AFileName: string; out ALine: Integer): Boolean;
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
  TAtlasIdeDebugSources.MarkFrames(mFrames);
  AFileName := mFrames[0].FileName;
  ALine := mFrames[0].Line - 1;
end;

class function TAtlasIdeDebugUnavailable.LaunchFacts: TAtlasUnavailableLaunch;
begin
  Result := Default(TAtlasUnavailableLaunch);
  Result.Configuration := TAtlasIdeDebugSession.LaunchConfiguration;
  Result.Known := Result.Configuration <> '';
  Result.DebugInfo := TAtlasIdeDebugSession.LaunchValue(cDebugInfoOption);
  Result.LocalSymbols := TAtlasIdeDebugSession.LaunchValue(TAtlasUnavailableOptions.cLocalSymbolsOption);
  Result.Optimization := TAtlasIdeDebugSession.LaunchValue(TAtlasUnavailableOptions.cOptimizeOption);
  Result.DebugDcus := TAtlasIdeDebugSession.LaunchValue(cDebugDcusOption);
end;

class procedure TAtlasIdeDebugUnavailable.Fetch(ASession: TLspSession; const AFileName: string; ALine: Integer;
  const AName: string; var AFacts: TAtlasUnavailableFacts);
var
  mResponse: TJSONValue;
begin
  mResponse := nil;
  try
    try
      mResponse := ASession.DebugUnavailable(AFileName, ALine, AName, cRequestTimeoutMs);
      TAtlasDebugUnavailableSlot.Get.ReadServer(AFacts, mResponse);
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

class function TAtlasIdeDebugUnavailable.Describe(const AValue: TAtlasDebugValue;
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
  if TAtlasDebugUnavailableSlot.Get.WithLifetime(AExplanation.Cause) then
  begin
    mNote.Reason := TAtlasDebugUnavailableSlot.Get.Joined(mNote.Reason, LifetimeText(AExplanation.Lifetime, AFacts));
  end;
  if TAtlasDebugUnavailableSlot.Get.OptionOf(AExplanation.Cause) <> '' then
  begin
    mNote.Origin := OriginText(AExplanation.Switch, TAtlasDebugUnavailableSlot.Get.OptionOf(AExplanation.Cause),
      AExplanation.Configuration);
  end;
  for mFix in AExplanation.Fixes do
  begin
    mNote.Fixes := mNote.Fixes + [TAtlasDebugValueFix.Create(Ord(mFix),
      TAtlasIdeDebugUnavailableFixes.FixText(mFix))];
  end;
  Result.Note := mNote;
end;

class function TAtlasIdeDebugUnavailable.OriginText(const ASwitch: TAtlasUnavailableSwitch;
  const AOption, AConfiguration: string): string;
begin
  case TAtlasDebugUnavailableSlot.Get.OriginOf(ASwitch) of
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

class procedure TAtlasIdeDebugUnavailable.Start(const ASession: TAtlasUnavailableSessionFunc;
  const AMessage: TProc<string>);
begin
  if FInstance = nil then
  begin
    FInstance := TAtlasIdeDebugUnavailable.Create(ASession, AMessage);
  end;
end;

class procedure TAtlasIdeDebugUnavailable.Release;
var
  mInstance: TAtlasIdeDebugUnavailable;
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

class function TAtlasIdeDebugUnavailable.Started: Boolean;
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

class procedure TAtlasIdeDebugUnavailable.ApplySettings;
begin
  FPatternsLoaded := False;
  FPatterns := nil;
end;

class function TAtlasIdeDebugUnavailable.Patterns: TArray<string>;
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
        FPatterns := TAtlasDebugUnavailableSlot.Get.ParsePatterns(mText);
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

class function TAtlasIdeDebugUnavailable.InlineCaption: string;
begin
  Result := '';
  if (FInstance <> nil) and Enabled then
  begin
    Result := TAtlasExplainStrings.Text(TAtlasExplainTextId.DebugUnavailableCaption);
  end;
end;

class function TAtlasIdeDebugUnavailable.Explain(const AValue: TAtlasDebugValue;
  const ADone: TAtlasDebugValueEvent): TAtlasDebugValue;
begin
  Result := AValue;
  if (FInstance = nil) or not Enabled or not TAtlasDebugUnavailableSlot.Get.CanExplain(AValue, Patterns) then
  begin
    Exit;
  end;
  Result := FInstance.ExplainValue(AValue, ADone);
end;

class procedure TAtlasIdeDebugUnavailable.Fix(const AValue: TAtlasDebugValue; AIndex: Integer);
var
  mFix: TAtlasUnavailableFix;
begin
  if (FInstance <> nil) and Enabled and TAtlasDebugUnavailableSlot.Get.FixOf(AValue, AIndex, mFix) then
  begin
    FInstance.RunFix(AValue, mFix);
  end;
end;

end.
