/// <summary>Meldet Build-Konfiguration, Zielplattform und Defines des aktiven Projekts an den Server (#615).</summary>
/// <remarks>
/// Der Problem-Controller ruft Tick etwa einmal je Sekunde im Hauptthread auf; gelesen wird über die Open Tools API
/// (CurrentConfiguration, CurrentPlatform, DCC_Define der aktiven Konfiguration samt geerbter Werte, also auch
/// ungespeicherte Projektoptionen). Was zu tun ist, entscheidet TAtlasBuildTargetTracker; die Anfrage
/// atlas.server.selectBuild läuft in einem eigenen Thread, die Antwort kommt über TThread.Queue zurück. Der Server
/// lädt danach das Projekt neu und bittet um neues Holen der Diagnosen; so stimmen die abgeblendeten {$IFDEF}-Zweige
/// wieder.</remarks>
unit Atlas.ToolsApi.Build.Target;

interface

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.Generics.Collections,
  ToolsAPI,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Build.Target;

type
  TAtlasIdeBuildTargetLog = reference to procedure(const AMessage: string);

  TAtlasIdeBuildTarget = class
  public const
    cSelectBuildCommand = 'atlas.server.selectBuild';
    cIntervalMs = 1000;
    /// <summary>Kennt der Server das Projekt (noch) nicht, erst so viel später wieder fragen.</summary>
    cRetryMs = 10000;
    cRequestTimeoutMs = 10000;
  private type
    TDone = reference to procedure(AResult: TJSONValue);

    TRequest = class(TThread)
    private
      FSession: TLspSession;
      FArguments: TJSONArray;
      FDone: TDone;
      /// <summary>Antwort des Servers; gehört der Anfrage und wird mit ihr frei.</summary>
      FAnswer: TJSONValue;
      /// <summary>Ging die Antwort schon an FDone? Nur im Hauptthread.</summary>
      FDelivered: Boolean;
    protected
      procedure Execute; override;
    public
      /// <summary>Hauptthread, nach dem Ende der Anfrage: gibt die Antwort an ADone, genau einmal.</summary>
      procedure Deliver;
      /// <summary>Startet die Anfrage atlas.server.selectBuild sofort im eigenen Thread. Übernimmt AArguments; ADone
      /// läuft im Hauptthread mit der Antwort (nil bei Fehler oder Zeitlimit) und darf sie nicht freigeben.</summary>
      constructor Create(ASession: TLspSession; AArguments: TJSONArray; const ADone: TDone);
      destructor Destroy; override;
    end;
  private
    FTracker: TAtlasBuildTargetTracker;
    FLog: TAtlasIdeBuildTargetLog;
    FSession: TLspSession;
    FCheckedAt: UInt64;
    // Zeitpunkt der Antwort ohne Projekt; FRetryPending bis RetryMs danach.
    FRetryFrom: UInt64;
    FRetryPending: Boolean;
    // Laufende bzw. angehaltene Anfragen; frei, sobald fertig.
    FRequests: TObjectList<TRequest>;
    // Zählt Sitzungen: Antworten einer alten Sitzung verwerfen.
    FGeneration: Integer;
    /// <summary>Schickt den Stand ATarget mit AAction im Hintergrund an den Server; die Antwort zählt nur in derselben
    /// Sitzung. Hat eine Abfrage kein geladenes Projekt ergeben, wird sie nach cRetryMs wiederholt.</summary>
    procedure Send(ASession: TLspSession; const ATarget: TAtlasBuildTarget; AAction: TAtlasBuildTargetAction);
    /// <summary>Gibt beendete Anfragen frei; eine noch eingereihte oder nach einer Ausnahme fehlende Antwort stellt
    /// sie vorher zu, sonst fragt der Tracker nie wieder.</summary>
    procedure FreeFinished;
  public
    /// <summary>ALog schreibt Meldungen ins Protokoll des Plugins (Hauptthread).</summary>
    constructor Create(const ALog: TAtlasIdeBuildTargetLog);
    destructor Destroy; override;
    /// <summary>Stand des aktiven Projekts der IDE; False ohne Projekt.</summary>
    class function Read(out ATarget: TAtlasBuildTarget): Boolean; static;
    /// <summary>Hauptthread: höchstens alle IntervalMs prüfen und bei Bedarf an ASession senden.</summary>
    procedure Tick(ASession: TLspSession; ANow: UInt64);
    /// <summary>Anfragen anhalten; mit AWait auf sie warten (vor dem Ende der Sitzung).</summary>
    procedure Stop(AWait: Boolean);
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.Plugin.Diagnostics.Guard;

{ TAtlasIdeBuildTarget.TRequest }

constructor TAtlasIdeBuildTarget.TRequest.Create(ASession: TLspSession; AArguments: TJSONArray;
  const ADone: TDone);
begin
  FSession := ASession;
  FArguments := AArguments;
  FDone := ADone;
  inherited Create(False);
end;

destructor TAtlasIdeBuildTarget.TRequest.Destroy;
begin
  inherited Destroy;
  // Nicht gesendet (Thread nie gelaufen): Argumente selbst freigeben.
  FArguments.Free;
  FAnswer.Free;
end;

procedure TAtlasIdeBuildTarget.TRequest.Execute;
var
  mArguments: TJSONArray;
begin
  try
    mArguments := FArguments;
    // ExecuteCommand übernimmt die Argumente.
    FArguments := nil;
    FAnswer := FSession.ExecuteCommand(cSelectBuildCommand, mArguments, cRequestTimeoutMs);
    if not Terminated then
    begin
      Queue(Deliver);
    end;
  except
    on E: Exception do
    begin
      TAtlasGuard.Report(TAtlasFeature.Build, E);
    end;
  end;
end;

procedure TAtlasIdeBuildTarget.TRequest.Deliver;
begin
  if FDelivered then
  begin
    Exit;
  end;
  FDelivered := True;
  FDone(FAnswer);
end;

{ TAtlasIdeBuildTarget }

constructor TAtlasIdeBuildTarget.Create(const ALog: TAtlasIdeBuildTargetLog);
begin
  inherited Create;
  FLog := ALog;
  FTracker := TAtlasBuildTargetTracker.Create;
  FRequests := TObjectList<TRequest>.Create(True);
end;

destructor TAtlasIdeBuildTarget.Destroy;
begin
  Stop(True);
  FRequests.Free;
  FTracker.Free;
  inherited Destroy;
end;

procedure TAtlasIdeBuildTarget.Send(ASession: TLspSession; const ATarget: TAtlasBuildTarget;
  AAction: TAtlasBuildTargetAction);
var
  mGeneration: Integer;
begin
  mGeneration := FGeneration;
  if AAction = TAtlasBuildTargetAction.Select then
  begin
    FLog(Format('Build-Auswahl an den Server: %s, %s, %d Symbole',
      [ATarget.Config, ATarget.Platform, Length(ATarget.Defines)]));
  end;
  FRequests.Add(TRequest.Create(ASession, ATarget.SelectArguments(TLspSession.PathToUri(ATarget.Project), AAction),
    procedure(AResult: TJSONValue)
    var
      Config, Platform: string;
    begin
      if mGeneration <> FGeneration then
      begin
        Exit;
      end;
      FTracker.Finished;
      if AResult = nil then
      begin
        FLog('Build-Auswahl: keine Antwort des Servers');
      end;
      if AAction <> TAtlasBuildTargetAction.Query then
      begin
        Exit;
      end;
      if TAtlasBuildTarget.FromSelection(AResult, ATarget.Project, Config, Platform) then
      begin
        FTracker.Baseline(ATarget.Project, Config, Platform, ATarget.Defines, True);
      end
      else
      begin
        // Projekt noch nicht geladen oder nicht im Arbeitsbereich: später noch einmal fragen.
        FRetryPending := True;
        FRetryFrom := TAtlasTicks.Now;
      end;
    end));
end;

procedure TAtlasIdeBuildTarget.FreeFinished;
var
  mIndex: Integer;
begin
  for mIndex := FRequests.Count - 1 downto 0 do
  begin
    if FRequests[mIndex].Finished then
    begin
      TThread.RemoveQueuedEvents(FRequests[mIndex]);
      FRequests[mIndex].Deliver;
      FRequests.Delete(mIndex);
    end;
  end;
end;

class function TAtlasIdeBuildTarget.Read(out ATarget: TAtlasBuildTarget): Boolean;
var
  mModules: IOTAModuleServices;
  mProject: IOTAProject;
  mConfigurations: IOTAProjectOptionsConfigurations;
  mConfig, mPlatform: IOTABuildConfiguration;
begin
  ATarget := Default(TAtlasBuildTarget);
  Result := False;
  if not Supports(BorlandIDEServices, IOTAModuleServices, mModules) then
  begin
    Exit;
  end;
  mProject := mModules.GetActiveProject;
  if (mProject = nil) or not SameText(ExtractFileExt(mProject.FileName), '.dproj') then
  begin
    Exit;
  end;
  ATarget.Project := mProject.FileName;
  ATarget.Config := mProject.CurrentConfiguration;
  ATarget.Platform := mProject.CurrentPlatform;
  if Supports(mProject.ProjectOptions, IOTAProjectOptionsConfigurations, mConfigurations) then
  begin
    mConfig := mConfigurations.ActiveConfiguration;
    if mConfig <> nil then
    begin
      // Werte der Plattform enthalten die der Konfiguration (geerbt).
      mPlatform := mConfig.PlatformConfiguration[ATarget.Platform];
      if mPlatform <> nil then
      begin
        mConfig := mPlatform;
      end;
      ATarget.Defines := TAtlasBuildTarget.ParseDefines(mConfig.GetValue('DCC_Define', True));
    end;
  end;
  Result := True;
end;

procedure TAtlasIdeBuildTarget.Tick(ASession: TLspSession; ANow: UInt64);
var
  mTarget: TAtlasBuildTarget;
  mAction: TAtlasBuildTargetAction;
begin
  FreeFinished;
  if ASession <> FSession then
  begin
    // Neuer Server: beginnt mit der Auswahl der Datei, also neu abgleichen.
    Stop(False);
    FSession := ASession;
  end;
  if (ASession = nil) or (ANow - FCheckedAt < cIntervalMs) then
  begin
    Exit;
  end;
  FCheckedAt := ANow;
  if FRetryPending and (ANow - FRetryFrom < cRetryMs) then
  begin
    Exit;
  end;
  FRetryPending := False;
  if not Read(mTarget) then
  begin
    Exit;
  end;
  mAction := FTracker.Decide(mTarget);
  if mAction <> TAtlasBuildTargetAction.None then
  begin
    Send(ASession, mTarget, mAction);
  end;
end;

procedure TAtlasIdeBuildTarget.Stop(AWait: Boolean);
var
  mRequest: TThread;
begin
  Inc(FGeneration);
  FTracker.Reset;
  for mRequest in FRequests do
  begin
    mRequest.Terminate;
  end;
  if not AWait then
  begin
    Exit;
  end;
  for mRequest in FRequests do
  begin
    mRequest.WaitFor;
    TThread.RemoveQueuedEvents(mRequest);
  end;
  FRequests.Clear;
end;

end.
