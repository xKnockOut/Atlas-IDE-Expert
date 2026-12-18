/// <summary>Compilerläufe des Servers: Weg zum Compiler wählen, im eigenen Thread bauen und Meldungen
/// veröffentlichen.</summary>
/// <remarks>
/// Internals-Rolle Shell: Compilerläufe des Servers (#40, #261). Wählt den Weg zum Compiler (dcc oder keiner),
/// baut im eigenen Thread, merkt einen Auftrag während eines Laufs vor und veröffentlicht die Meldungen.
/// Ohne nutzbaren Compiler stehen Grund und Ausweg einmal je Grund und Sitzung als Meldung im Editor und dauerhaft
/// im Status (#28). Beenden bricht den Prozess ab, statt auf ihn zu warten.</remarks>
unit Shell.Composition.Compile;

interface

uses
  System.Classes,
  Atlas.Common.Logging.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Compiler.Contract,
  Atlas.Common.Compiler.Backend,
  Atlas.Common.Compiler.Edition,
  Atlas.Common.Compiler.Results,
  Atlas.Common.Index.WorkDoneProgress,
  Atlas.Common.JsonRpc.ServerStatus,
  Core.Compiler;

type
  /// <summary>Auftrag für AFileName (leer: das gewählte Projekt); False mit Grund in AError.</summary>
  TShellCompileJobFunc = reference to function(const AFileName: string; out AJob: TCoreCompileJob;
    out AError: string): Boolean;
  /// <summary>Meldungen eines Laufs sind da; AFiles sind die Dateien, deren Meldungen sich geändert haben.</summary>
  TShellCompilePublish = reference to procedure(const AFiles: TArray<string>);

  /// <summary>Was die Compilerläufe vom Server brauchen.</summary>
  TShellCompileServices = record
    Logger: ILogger;
    /// <summary>Für window/showMessage; nil ohne Editor.</summary>
    Transport: IJsonRpcTransport;
    Process: ICompilerProcess;
    Progress: TWorkDoneProgress;
    Editions: TCoreCompilerEditions;
    JobFor: TShellCompileJobFunc;
    Publish: TShellCompilePublish;
  end;

  TShellCompileHost = class
  private
    FServices: TShellCompileServices;
    FResults: TCompilerResults;
    FLock: TObject;
    FThread: TThread;
    FCompiling: Boolean;
    FStopping: Boolean;
    FHasPending: Boolean;
    FPending: TCoreCompileJob;
    FUnavailable: string;
    FChoice: TCompilerBackendChoice;
    FHasChoice: Boolean;
    FShown: TArray<string>;
    FRestricted: Boolean;
    /// <summary>Auftrag und Weg zum Compiler für AFileName; False, wenn sich kein Projekt findet.</summary>
    function Choose(const AFileName: string; out AJob: TCoreCompileJob; out AChoice: TCompilerBackendChoice): Boolean;
    /// <summary>Weg zum Compiler für AJob bei der Edition AEdition.</summary>
    function ChoiceFor(const AJob: TCoreCompileJob; AEdition: TCompilerEdition): TCompilerBackendChoice;
    /// <summary>Merkt den gewählten Weg AChoice.</summary>
    procedure Remember(const AChoice: TCompilerBackendChoice);
    /// <summary>Meldet einen nicht verfügbaren Compiler: einmal ins Log, mit AShow auch im Editor.</summary>
    procedure Unavailable(const AChoice: TCompilerBackendChoice; AShow: Boolean);
    /// <summary>Merkt den nicht verfügbaren Weg AChoice; AFirst beim ersten Mal; True, wenn der Hinweis zu zeigen
    /// ist.</summary>
    function MarkUnavailable(const AChoice: TCompilerBackendChoice; AShow: Boolean; out AFirst: Boolean): Boolean;
    /// <summary>Zeigt AText als Warnung im Editor.</summary>
    procedure ShowMessage(const AText: string);
    function Prepare(const AFileName: string; out AJob: TCoreCompileJob;
      out AChoice: TCompilerBackendChoice): Boolean;
    /// <summary>True, wenn AJob jetzt laufen soll; während eines Laufs wird er vorgemerkt, beim Beenden
    /// verworfen.</summary>
    function Enqueue(var AJob: TCoreCompileJob): Boolean;
    /// <summary>Startet den Thread für AJob, nachdem der vorige beendet ist.</summary>
    procedure Launch(const AJob: TCoreCompileJob);
    /// <summary>Vorgemerkter Auftrag in AJob; False ohne oder beim Beenden.</summary>
    function NextJob(var AJob: TCoreCompileJob): Boolean;
    /// <summary>Baut AJob und danach die vorgemerkten Aufträge.</summary>
    procedure Loop(const AJob: TCoreCompileJob);
    /// <summary>Baut AJob einmal; ein Abbruch beim Beenden bleibt still.</summary>
    procedure CompileOnce(const AJob: TCoreCompileJob);
    /// <summary>Baut AJob mit dcc und veröffentlicht die Meldungen.</summary>
    procedure CompileWithDcc(const AJob: TCoreCompileJob);
    procedure Unlicensed(const AJob: TCoreCompileJob);
    /// <summary>Veröffentlicht die Compilermeldungen AMessages mit Zusammenfassung; AVia nennt den Weg.</summary>
    procedure Publish(const AMessages: TArray<TCompilerMessage>; const AVia: string);
  public
    /// <summary>Übernimmt Progress und Editions.</summary>
    constructor Create(const AServices: TShellCompileServices);
    destructor Destroy; override;
    /// <summary>Startet einen Lauf für AFileName (leer: das gewählte Projekt). AManual: auf den Befehl; sonst nach
    /// dem Speichern. False, wenn kein nutzbarer Compiler da ist; AChoice sagt warum.</summary>
    function Start(const AFileName: string; AManual: Boolean; out AChoice: TCompilerBackendChoice): Boolean;
    /// <summary>Beenden: keinen Lauf mehr starten, den Prozess abbrechen.</summary>
    procedure Stop;
    /// <summary>Neues Projekt oder neue Installation: Der Compiler bekommt eine neue Chance (#40), der Status prüft
    /// den Weg neu (#261).</summary>
    procedure Reset;
    /// <summary>Weg zum Compiler für den Status (#261): zuletzt gewählt, sonst jetzt geprüft.</summary>
    procedure StatusOf(var AStatus: TServerStatus);
    /// <summary>Meldungen des letzten Laufs je Datei.</summary>
    property Results: TCompilerResults read FResults;
    /// <summary>Workspace Trust (#186): Ein Compilerlauf kann Build-Ereignisse des Projekts ausführen.</summary>
    property Restricted: Boolean read FRestricted write FRestricted;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Compiler.OutputParser,
  Atlas.Common.JsonRpc.Messages,
  Atlas.Text.LogMarks,
  Atlas.Common.Localization.Texts;

type
{$SCOPEDENUMS ON}
  TCompileHostText = (Restricted, TrustHint, NotUsable, NotLicensed, NoMessages, Compiling, Failed, Summary);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TCompileHostText] of TAtlasText = (
    (De: 'Der Arbeitsbereich ist nicht vertrauenswürdig'; En: 'The workspace is not trusted'),
    (De: 'Dem Ordner im Editor vertrauen; ein Compilerlauf kann Build-Ereignisse des Projekts ausführen.';
    En: 'Trust the folder in the editor; a compiler run can execute build events of the project.'),
    (De: 'Compiler nicht nutzbar'; En: 'Compiler not usable'),
    (De: 'Kommandozeilen-Compiler nicht lizenziert'; En: 'Command-line compiler not licensed'),
    (De: '%s endet mit Exit-Code %d ohne Meldungen:%s'; En: '%s ends with exit code %d without messages:%s'),
    (De: 'Projekt kompilieren'; En: 'Compile project'),
    (De: 'Fehlgeschlagen'; En: 'Failed'),
    (De: '%d Fehler, %d Warnungen, %d Hinweise'; En: '%d errors, %d warnings, %d hints'));

{ TShellCompileHost }

constructor TShellCompileHost.Create(const AServices: TShellCompileServices);
begin
  inherited Create;
  FServices := AServices;
  FResults := TCompilerResults.Create;
  FLock := TObject.Create;
end;

destructor TShellCompileHost.Destroy;
begin
  // Stop ruft der Server, solange Diagnoselog und Syntaxprüfung noch leben.
  FServices.Progress.Free;
  FServices.Editions.Free;
  FLock.Free;
  FResults.Free;
  inherited Destroy;
end;

function TShellCompileHost.Choose(const AFileName: string; out AJob: TCoreCompileJob;
  out AChoice: TCompilerBackendChoice): Boolean;
var
  mError: string;
  mEdition: TCompilerEdition;
begin
  AJob := Default(TCoreCompileJob);
  Result := FServices.JobFor(AFileName, AJob, mError);
  if not Result then
  begin
    AChoice := TCompilerBackendChoice.Unavailable(mError, '');
    Exit;
  end;
  // Die Ausgabe der Installation zählt nur für auto und dcc; erkannt wird einmal je Installation (#261).
  mEdition := TCompilerEdition.Unknown;
  if (AJob.Settings.Backend = TCompilerBackendSetting.Auto) or (AJob.Settings.Backend = TCompilerBackendSetting.Dcc)
  then
  begin
    mEdition := FServices.Editions.Resolve(AJob.BdsRoot, AJob.Version, AJob.Request.Executable);
  end;
  AChoice := ChoiceFor(AJob, mEdition);
end;

function TShellCompileHost.ChoiceFor(const AJob: TCoreCompileJob; AEdition: TCompilerEdition): TCompilerBackendChoice;
begin
  Result := TCompilerBackends.Choose(AJob.Settings.Backend, AEdition);
end;

procedure TShellCompileHost.Remember(const AChoice: TCompilerBackendChoice);
begin
  System.TMonitor.Enter(FLock);
  try
    FChoice := AChoice;
    FHasChoice := True;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TShellCompileHost.Unavailable(const AChoice: TCompilerBackendChoice; AShow: Boolean);
var
  mFirst, mShow: Boolean;
begin
  mShow := MarkUnavailable(AChoice, AShow, mFirst);
  if mFirst then
  begin
    FServices.Logger.Warning('Kompilieren nicht möglich: ' + TLogMarks.Text(AChoice.Reason) +
      '. Nach dem Speichern wird bis zum nächsten Laden des Projekts nicht mehr kompiliert; ' +
      'der Befehl "Projekt kompilieren" versucht es erneut.');
  end;
  // Das Log sieht im Editor kaum jemand (#261): Grund und Ausweg einmal je Grund und Sitzung als Meldung;
  // dauerhaft steht es im Status (#28).
  if mShow and (FServices.Transport <> nil) then
  begin
    ShowMessage(AChoice.MessageText);
  end;
end;

function TShellCompileHost.MarkUnavailable(const AChoice: TCompilerBackendChoice; AShow: Boolean;
  out AFirst: Boolean): Boolean;
var
  mShown: string;
begin
  System.TMonitor.Enter(FLock);
  try
    AFirst := FUnavailable <> AChoice.Reason;
    FUnavailable := AChoice.Reason;
    FChoice := AChoice;
    FHasChoice := True;
    Result := AShow;
    for mShown in FShown do
    begin
      Result := Result and (mShown <> AChoice.Reason);
    end;
    if Result then
    begin
      FShown := FShown + [AChoice.Reason];
    end;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TShellCompileHost.ShowMessage(const AText: string);
var
  mParams, mNotification: TJSONObject;
begin
  mParams := TJSONObject.Create;
  mParams.AddPair('type', TJSONNumber.Create(2));
  mParams.AddPair('message', AText);
  mNotification := TJsonRpcMessages.Notification('window/showMessage', mParams);
  try
    FServices.Transport.WriteMessage(mNotification);
  finally
    mNotification.Free;
  end;
end;

/// <summary>Grund für Workspace Trust (#186).</summary>
function RestrictedChoice: TCompilerBackendChoice;
begin
  Result := TCompilerBackendChoice.Unavailable(cTexts[TCompileHostText.Restricted].Text,
    cTexts[TCompileHostText.TrustHint].Text);
end;

/// <summary>Kein nutzbarer Weg: bewusst abgeschaltet nur im Status, sonst Grund und Ausweg einmal als Meldung (#261).
/// </summary>
function TShellCompileHost.Prepare(const AFileName: string; out AJob: TCoreCompileJob;
  out AChoice: TCompilerBackendChoice): Boolean;
begin
  try
    Result := Choose(AFileName, AJob, AChoice);
  except
    on ECompilerCancelled do
      Exit(False); // Beenden läuft.
  end;
  if not Result then
  begin
    // Ohne Projekt oder Installation: nur ins Log, wie bisher (#40).
    Unavailable(AChoice, False);
  end
  else if AChoice.Usable or (AJob.Settings.Backend = TCompilerBackendSetting.Off) then
  begin
    Remember(AChoice);
    Result := AChoice.Usable;
  end
  else
  begin
    Unavailable(AChoice, True);
    Result := False;
  end;
end;

function TShellCompileHost.Enqueue(var AJob: TCoreCompileJob): Boolean;
begin
  System.TMonitor.Enter(FLock);
  try
    // Beenden läuft schon: keinen neuen Thread mehr starten.
    Result := not FStopping and not FCompiling;
    if FCompiling and not FStopping then
    begin
      // Der laufende Lauf startet danach den neuesten Stand; ein vorgemerkter Befehl bleibt ein Befehl.
      AJob.Manual := AJob.Manual or (FHasPending and FPending.Manual);
      FPending := AJob;
      FHasPending := True;
    end;
    FCompiling := FCompiling or Result;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TShellCompileHost.Launch(const AJob: TCoreCompileJob);
var
  mJob: TCoreCompileJob;
begin
  if FThread <> nil then
  begin
    FThread.WaitFor;
    FreeAndNil(FThread);
  end;
  mJob := AJob;
  FThread := TThread.CreateAnonymousThread(
    procedure
    begin
      TThread.NameThreadForDebugging('Atlas.Compile');
      Loop(mJob);
    end);
  FThread.FreeOnTerminate := False;
  FThread.Start;
end;

function TShellCompileHost.NextJob(var AJob: TCoreCompileJob): Boolean;
begin
  System.TMonitor.Enter(FLock);
  try
    Result := not FStopping and FHasPending;
    if Result then
    begin
      AJob := FPending;
      FHasPending := False;
    end
    else
    begin
      FCompiling := False;
    end;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TShellCompileHost.Loop(const AJob: TCoreCompileJob);
var
  mJob: TCoreCompileJob;
  mDone: Boolean;
begin
  mJob := AJob;
  mDone := False;
  try
    try
      repeat
        CompileOnce(mJob);
        mDone := not NextJob(mJob);
      until mDone;
    except
      // Sonst läge die Ausnahme ungelesen in FatalException und FCompiling bliebe True.
      on E: Exception do
        FServices.Logger.Error(Format('Compilerlauf abgebrochen: %s: %s', [E.ClassName, TLogMarks.Text(E.Message)]));
    end;
  finally
    if not mDone then
    begin
      System.TMonitor.Enter(FLock);
      try
        FCompiling := False;
        FHasPending := False;
      finally
        System.TMonitor.Exit(FLock);
      end;
    end;
  end;
end;

procedure TShellCompileHost.CompileOnce(const AJob: TCoreCompileJob);
begin
  try
    // Im try: Wirft schon der Start des Fortschritts, endet der Lauf geordnet.
    CompileWithDcc(AJob);
  except
    on ECompilerCancelled do
      ; // Beenden: nichts mehr melden, der Transport ist schon zu.
    on E: Exception do
    begin
      Unavailable(TCompilerBackendChoice.Unavailable(E.Message, ''), False);
      FServices.Progress.Finish(cTexts[TCompileHostText.Failed].Text);
    end;
  end;
end;

/// <summary>Starter bzw. Community Edition (#261): dcc ist da, darf aber nicht von der Kommandozeile bauen. Merken,
/// damit auto künftig gleich richtig wählt, und Grund und Ausweg melden.</summary>
procedure TShellCompileHost.Unlicensed(const AJob: TCoreCompileJob);
begin
  FServices.Editions.Remember(AJob.BdsRoot, AJob.Version, AJob.Request.Executable, TCompilerEdition.NoCommandLine);
  Unavailable(ChoiceFor(AJob, TCompilerEdition.NoCommandLine), True);
  FServices.Progress.Finish(cTexts[TCompileHostText.NotLicensed].Text);
end;

procedure TShellCompileHost.Publish(const AMessages: TArray<TCompilerMessage>; const AVia: string);
var
  mItem: TCompilerMessage;
  mCounts: array[TCompilerSeverity] of Integer;
  mSummary: string;
begin
  System.TMonitor.Enter(FLock);
  try
    FUnavailable := '';
  finally
    System.TMonitor.Exit(FLock);
  end;
  FillChar(mCounts, SizeOf(mCounts), 0);
  for mItem in AMessages do
  begin
    Inc(mCounts[mItem.Severity]);
    if mItem.FileName = '' then
    begin
      FServices.Logger.Warning(Format('Compiler: %s %s', [mItem.Code, TLogMarks.Text(mItem.Text)]));
    end;
  end;
  FServices.Publish(FResults.Replace(AMessages));
  mSummary := cTexts[TCompileHostText.Summary].Fmt([mCounts[TCompilerSeverity.Error] +
    mCounts[TCompilerSeverity.Fatal], mCounts[TCompilerSeverity.Warning], mCounts[TCompilerSeverity.Hint]]);
  FServices.Logger.Info(Format('Kompiliert über %s: %s', [AVia, mSummary]));
  FServices.Progress.Finish(mSummary);
end;

/// <summary>Die ersten drei nicht leeren Zeilen der Ausgabe, je mit Leerzeichen davor.</summary>
function OutputStart(const ALines: TArray<string>): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to Min(Length(ALines), 3) - 1 do
  begin
    if Trim(ALines[mIndex]) <> '' then
    begin
      Result := Result + ' ' + Trim(ALines[mIndex]);
    end;
  end;
end;

/// <summary>Führt AJob aus und sammelt die Ausgabe in ALines; Exit-Code.</summary>
function RunCompiler(const AProcess: ICompilerProcess; const AJob: TCoreCompileJob; ALines: TList<string>): Integer;
begin
  ForceDirectories(AJob.OutputDir);
  Result := AProcess.Run(AJob.Request,
    procedure(const ALine: string)
    begin
      ALines.Add(ALine);
    end);
end;

procedure TShellCompileHost.CompileWithDcc(const AJob: TCoreCompileJob);
var
  mLines: TList<string>;
  mOutput: TArray<string>;
  mMessages: TArray<TCompilerMessage>;
  mCode: Integer;
begin
  mLines := TList<string>.Create;
  try
    FServices.Progress.Start(cTexts[TCompileHostText.Compiling].Text);
    mCode := RunCompiler(FServices.Process, AJob, mLines);
    mOutput := mLines.ToArray;
  finally
    mLines.Free;
  end;
  mMessages := TCompilerOutputParser.Parse(mOutput, AJob.Request.WorkingDir);
  if (mCode <> 0) and (Length(mMessages) = 0) and TCompilerEditions.HasLicenseText(mOutput) then
  begin
    Unlicensed(AJob);
  end
  else if (mCode <> 0) and (Length(mMessages) = 0) then
  begin
    // Abbruch ohne eine einzige Meldung: Der Compiler selbst ist nicht nutzbar. Bisherige Meldungen bleiben stehen.
    Unavailable(TCompilerBackendChoice.Unavailable(cTexts[TCompileHostText.NoMessages].Fmt([
      ExtractFileName(AJob.Request.Executable), mCode, OutputStart(mOutput)]), ''), False);
    FServices.Progress.Finish(cTexts[TCompileHostText.NotUsable].Text);
  end
  else
  begin
    Publish(mMessages, Format('%s (Exit-Code %d)', [ExtractFileName(AJob.Request.Executable), mCode]));
  end;
end;

function TShellCompileHost.Start(const AFileName: string; AManual: Boolean;
  out AChoice: TCompilerBackendChoice): Boolean;
var
  mJob: TCoreCompileJob;
  mUnavailable: Boolean;
begin
  AChoice := Default(TCompilerBackendChoice);
  if FRestricted then
  begin
    AChoice := RestrictedChoice;
    if AManual then
    begin
      FServices.Logger.Warning('Kompilieren ist in einem nicht vertrauenswürdigen Arbeitsbereich abgeschaltet');
    end;
    Exit(False);
  end;
  System.TMonitor.Enter(FLock);
  try
    mUnavailable := FUnavailable <> '';
    if mUnavailable then
    begin
      AChoice := FChoice;
    end;
  finally
    System.TMonitor.Exit(FLock);
  end;
  Result := (AManual or not mUnavailable) and Prepare(AFileName, mJob, AChoice);
  // Nach dem Speichern nur, wenn der Weg das erlaubt (#261).
  if Result and (AManual or TCompilerBackends.RunsOnSave(AChoice.Backend)) then
  begin
    mJob.Backend := AChoice.Backend;
    mJob.Manual := AManual;
    if Enqueue(mJob) then
    begin
      Launch(mJob);
    end;
  end;
end;

procedure TShellCompileHost.Stop;
begin
  System.TMonitor.Enter(FLock);
  try
    FStopping := True;
    FHasPending := False;
  finally
    System.TMonitor.Exit(FLock);
  end;
  // Statt unbegrenzt auf dcc32 zu warten: Prozess beenden, dann endet der Thread sofort.
  if FServices.Process <> nil then
  begin
    FServices.Process.Cancel;
  end;
  if FThread <> nil then
  begin
    FThread.WaitFor;
    FreeAndNil(FThread);
  end;
end;

procedure TShellCompileHost.Reset;
begin
  System.TMonitor.Enter(FLock);
  try
    FUnavailable := '';
    FHasChoice := False;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TShellCompileHost.StatusOf(var AStatus: TServerStatus);
var
  mChoice: TCompilerBackendChoice;
  mJob: TCoreCompileJob;
  mKnown: Boolean;
begin
  // Zuletzt gewählt; sonst jetzt prüfen (die Ausgabe der Installation ist meist schon gemerkt). Eine Meldung zeigt
  // erst ein Compilerlauf.
  System.TMonitor.Enter(FLock);
  try
    mKnown := FHasChoice;
    mChoice := FChoice;
  finally
    System.TMonitor.Exit(FLock);
  end;
  if not mKnown and not FRestricted then
    try
      mKnown := Choose('', mJob, mChoice);
      if mKnown then
      begin
        Remember(mChoice);
      end;
    except
      on E: Exception do
        FServices.Logger.Debug('Weg zum Compiler nicht geprüft: ' + E.ClassName);
    end;
  if FRestricted then
  begin
    mChoice := TCompilerBackendChoice.Unavailable(cTexts[TCompileHostText.Restricted].Text, '');
    mKnown := True;
  end;
  if not mKnown then
  begin
    AStatus.Compiler := TCompilerBackends.UncheckedStatus;
    Exit;
  end;
  AStatus.Compiler := mChoice.StatusText;
  AStatus.CompilerBackend := TCompilerBackends.BackendText(mChoice.Backend);
  AStatus.CompilerReason := mChoice.MessageText;
end;

initialization
  TAtlasTextTables.Add('Shell.Composition.Compile', cTexts);

end.
