/// <summary>Der Selbsttest in der IDE: Umgebung, Zugang zur IDE, Sitzung und Fenster beim Start des Moduls anlegen und
/// verdrahten.</summary>
/// <remarks>
/// Der Selbsttest läuft in der IDE (#3638): Beim Start des Moduls entstehen die Umgebung, der Zugang zur IDE und die
/// Sitzung; das Fenster „Atlas-Selbsttest“ wird bei der IDE angemeldet (Desktop speichert und stellt es wieder her,
/// #879) und mit der Sitzung verdrahtet, sobald es einen Frame bekommt. Die Szenarien liest die Sitzung beim Zeigen des
/// Fensters neu (ein offenes Fenster bleibt unberührt, die Ergebnisse bleiben, auch wenn das Fenster geschlossen wird).
/// Nennt die Umgebung der IDE einen Satz (ATLAS_SELFTEST), spielt der Dienst ihn ohne Bedienung ab
/// (Atlas.IDE.SelfTest.Scenarios.Hosting.AutoRun) und beendet die IDE danach. Beim Stoppen verschwindet alles in
/// umgekehrter Reihenfolge: danach erreicht nichts mehr das Modul (Regel 3). Die Composition hält je Anmeldung des
/// Moduls ein solches Objekt.</remarks>
unit Atlas.IDE.SelfTest.Shell.Service;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.SelfTest.Scenarios.Contract,
  Atlas.IDE.SelfTest.Scenarios.Hosting.AutoRun,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Frame,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Session,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Window,
  Atlas.IDE.SelfTest.Adapters.Environment;

type
  /// <summary>Sitzung, Umgebung, Fenster und Lauf ohne Bedienung zwischen Start und Stop des Moduls.</summary>
  TAtlasSelfTestService = class
  private
    FRegistry: IAtlasModuleRegistry;
    FScope: IAtlasModuleScope;
    FEnvironment: IAtlasSelfTestEnvironment;
    FSession: TAtlasSelfTestSession;
    FAutoRun: TAtlasSelfTestAutoRun;
    FWindow: TAtlasIdeSelfTestWindow;
    /// <summary>Frame AFrame mit der Sitzung verbinden; zerstört die IDE ihn, löst die Sitzung ihn wieder.</summary>
    procedure Wire(AFrame: TAtlasSelfTestFrame);
    /// <summary>Der Lauf ohne Bedienung ist zu Ende: eine Zeile im Protokoll (Zählung, Bericht, Fehler).</summary>
    procedure AutoRunDone;
    /// <summary>Den Lauf ohne Bedienung beginnen, wenn die Umgebung einen Satz nennt; sonst treibt der Zeitgeber nur
    /// die Sitzung an.</summary>
    procedure StartAutoRun(AEnvironment: TAtlasIdeSelfTestEnvironment);
  public
    /// <summary>ARegistry: aus ihr kommen die Prüfpunkte der Module; AScope: Scope des Selbsttests, über den er
    /// Störungen anmeldet.</summary>
    constructor Create(const ARegistry: IAtlasModuleRegistry; const AScope: IAtlasModuleScope);
    /// <summary>Stoppt, was noch läuft.</summary>
    destructor Destroy; override;
    /// <summary>Gibt es die Sitzung (Start ist gelaufen, Stop noch nicht)?</summary>
    function Active: Boolean;
    /// <summary>Beim Start des Moduls: Umgebung, Zugang zur IDE und Sitzung anlegen, dazu der Lauf ohne Bedienung,
    /// falls verlangt.</summary>
    procedure Start;
    /// <summary>Beendet einen laufenden Lauf und stellt zurück, was er gestört hat; die Sitzung bleibt. Vor dem
    /// Abmelden des Moduls: Das Zurückstellen meldet andere Module an und darf nicht in dessen Abmeldung fallen.
    /// </summary>
    procedure EndRun;
    /// <summary>Beim Stoppen des Moduls: Fenster lösen und freigeben, danach Lauf ohne Bedienung und Sitzung.</summary>
    procedure Stop;
    /// <summary>Fenster zeigen; ist es nicht schon sichtbar, vorher die Szenarien neu lesen.</summary>
    procedure Show;
    /// <summary>Das Thema der IDE hat sich geändert: Fenster neu einfärben.</summary>
    procedure ThemeChanged;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Foundation.SelfTest,
  Atlas.IDE.SelfTest.Scenarios.Providers.Service,
  Atlas.IDE.SelfTest.Shell.Disruption,
  Atlas.IDE.SelfTest.Adapters.IdeHost,
  Atlas.IDE.SelfTest.Adapters.Module,
  Atlas.IDE.SelfTest.Core.Probes;

/// <summary>Die Quellen der Prüfpunkte laufender Module, bei jedem Aufruf neu aus der Registry (Regel 2).</summary>
function SourcesOf(const ARegistry: IAtlasModuleRegistry): TAtlasSelfTestSources;
begin
  Result :=
    function: TArray<IAtlasSelfTestSource>
    var
      mItem: IInterface;
      mSource: IAtlasSelfTestSource;
    begin
      Result := nil;
      for mItem in TAtlasModuleContributions.Active(ARegistry, IAtlasSelfTestSource) do
      begin
        if Supports(mItem, IAtlasSelfTestSource, mSource) then
        begin
          Result := Result + [mSource];
        end;
      end;
    end;
end;

/// <summary>Umgebungsvariable der IDE; '' ohne.</summary>
function EnvironmentValue(AName: string): string;
begin
  Result := GetEnvironmentVariable(AName);
end;

{ TAtlasSelfTestService }

constructor TAtlasSelfTestService.Create(const ARegistry: IAtlasModuleRegistry; const AScope: IAtlasModuleScope);
begin
  inherited Create;
  FRegistry := ARegistry;
  FScope := AScope;
end;

destructor TAtlasSelfTestService.Destroy;
begin
  Stop;
  inherited Destroy;
end;

function TAtlasSelfTestService.Active: Boolean;
begin
  Result := FSession <> nil;
end;

procedure TAtlasSelfTestService.Wire(AFrame: TAtlasSelfTestFrame);
begin
  AFrame.OnGone :=
    procedure
    begin
      FSession.DetachView(AFrame);
    end;
  FSession.AttachView(AFrame);
end;

procedure TAtlasSelfTestService.AutoRunDone;
var
  mLine: string;
begin
  mLine := FAutoRun.Summary;
  if FAutoRun.ReportFile <> '' then
  begin
    mLine := mLine + ' · ' + FAutoRun.ReportFile;
  end;
  if FAutoRun.Error <> '' then
  begin
    mLine := mLine + ' · ' + FAutoRun.Error;
  end;
  TAtlasIdeHost.Log('Selbsttest: ' + mLine);
end;

procedure TAtlasSelfTestService.StartAutoRun(AEnvironment: TAtlasIdeSelfTestEnvironment);
var
  mOptions: TAtlasSelfTestAutoRunOptions;
begin
  mOptions := TAtlasSelfTestAutoRunOptions.FromEnvironment(EnvironmentValue);
  if not mOptions.Enabled then
  begin
    AEnvironment.OnTick := FSession.Tick;
    Exit;
  end;
  FAutoRun := TAtlasSelfTestAutoRun.Create(FSession, FEnvironment, mOptions);
  FAutoRun.OnDone := AutoRunDone;
  AEnvironment.OnTick := FAutoRun.Tick;
  FAutoRun.Start;
end;

procedure TAtlasSelfTestService.Start;
var
  mEnvironment: TAtlasIdeSelfTestEnvironment;
  mHost: IAtlasScenarioHost;
  mScenarios: IAtlasScenarioService;
begin
  if FSession <> nil then
  begin
    Exit;
  end;
  mEnvironment := TAtlasIdeSelfTestEnvironment.Create;
  FEnvironment := mEnvironment;
  mHost := TAtlasIdeScenarioHost.Create(SourcesOf(FRegistry),
    TAtlasSelfTestDisruption.New(FRegistry, FScope, TAtlasSelfTestModule.cModuleId));
  mScenarios := TAtlasScenarioService.Create;
  FSession := TAtlasSelfTestSession.Create(mScenarios, mHost, FEnvironment);
  StartAutoRun(mEnvironment);
  // Früh anmelden, damit die IDE das Fenster im Desktop speichert und wiederherstellt (#879).
  FWindow := TAtlasIdeSelfTestWindow.Create(
    procedure(AFrame: TAtlasSelfTestFrame)
    begin
      Wire(AFrame);
    end);
end;

procedure TAtlasSelfTestService.EndRun;
begin
  // Zuerst der Lauf ohne Bedienung: Sonst schriebe er jetzt einen Bericht und beendete die IDE.
  FreeAndNil(FAutoRun);
  if FSession <> nil then
  begin
    FSession.Stop;
  end;
end;

procedure TAtlasSelfTestService.Stop;
begin
  if FSession = nil then
  begin
    Exit;
  end;
  EndRun;
  // Fenster zuerst: kein Ereignis des Frames erreicht die Sitzung mehr.
  if (FWindow <> nil) and (FWindow.ExistingFrame <> nil) then
  begin
    FWindow.ExistingFrame.OnGone := nil;
  end;
  FreeAndNil(FWindow);
  // Die Sitzung hält den Zeitgeber der Umgebung; danach fällt die Umgebung mit ihm.
  FreeAndNil(FSession);
  FEnvironment := nil;
end;

procedure TAtlasSelfTestService.Show;
begin
  if FWindow = nil then
  begin
    Exit;
  end;
  if not FWindow.Visible then
  begin
    FSession.Reload;
  end;
  FWindow.Show;
end;

procedure TAtlasSelfTestService.ThemeChanged;
begin
  if FWindow <> nil then
  begin
    FWindow.ApplyTheme;
  end;
end;

end.
