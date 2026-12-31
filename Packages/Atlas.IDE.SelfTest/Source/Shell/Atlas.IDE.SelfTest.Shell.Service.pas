/// <summary>Der Selbsttest in der IDE: Umgebung, Zugang zur IDE, Sitzung und Fenster beim Start des Moduls anlegen und
/// verdrahten.</summary>
/// <remarks>
/// Der Selbsttest läuft in der IDE (#3638): Beim Start des Moduls entstehen die Umgebung, der Zugang zur IDE und die
/// Sitzung; das Fenster „Atlas-Selbsttest“ wird bei der IDE angemeldet (Desktop speichert und stellt es wieder her,
/// #879) und mit der Sitzung verdrahtet, sobald es einen Frame bekommt. Die Szenarien liest die Sitzung beim Zeigen des
/// Fensters neu (ein offenes Fenster bleibt unberührt, die Ergebnisse bleiben, auch wenn das Fenster geschlossen wird).
/// Nennt die Umgebung der IDE einen Satz (ATLAS_SELFTEST), spielt der Dienst ihn ohne Bedienung ab
/// (Atlas.IDE.SelfTest.Scenarios.Hosting.AutoRun) und beendet die IDE danach. Beim Stoppen verschwindet alles in umgekehrter
/// Reihenfolge: danach erreicht nichts mehr das Modul (Regel 3).</remarks>
unit Atlas.IDE.SelfTest.Shell.Service;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Session;

type
  TAtlasSelfTestService = class
  public
    /// <summary>Registry, aus der die Prüfpunkte der Module kommen, und Scope des Selbsttests, über den er Störungen
    /// anmeldet; nil gibt beide frei. Vor Start.</summary>
    class procedure Configure(const ARegistry: IAtlasModuleRegistry; const AScope: IAtlasModuleScope); static;
    /// <summary>Gibt es die Sitzung (Start ist gelaufen, Stop noch nicht)?</summary>
    class function Active: Boolean; static;
    /// <summary>Beim Start des Moduls: Umgebung, Zugang zur IDE und Sitzung anlegen, dazu der Lauf ohne Bedienung,
    /// falls verlangt.</summary>
    class procedure Start; static;
    /// <summary>Beendet einen laufenden Lauf und stellt zurück, was er gestört hat; die Sitzung bleibt. Vor dem
    /// Abmelden des Moduls: Das Zurückstellen meldet andere Module an und darf nicht in dessen Abmeldung fallen.
    /// </summary>
    class procedure EndRun; static;
    /// <summary>Beim Stoppen des Moduls: Fenster lösen und freigeben, danach Lauf ohne Bedienung und Sitzung.</summary>
    class procedure Stop; static;
    /// <summary>Fenster zeigen; ist es nicht schon sichtbar, vorher die Szenarien neu lesen.</summary>
    class procedure Show; static;
    /// <summary>Das Thema der IDE hat sich geändert: Fenster neu einfärben.</summary>
    class procedure ThemeChanged; static;
    /// <summary>Die Sitzung; nil, solange das Modul nicht läuft.</summary>
    class function Session: TAtlasSelfTestSession; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Foundation.SelfTest,
  Atlas.IDE.SelfTest.Scenarios.Contract,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Frame,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Window,
  Atlas.IDE.SelfTest.Scenarios.Providers.Service,
  Atlas.IDE.SelfTest.Scenarios.Hosting.AutoRun,
  Atlas.IDE.SelfTest.Shell.Disruption,
  Atlas.IDE.SelfTest.Adapters.Environment,
  Atlas.IDE.SelfTest.Adapters.IdeHost,
  Atlas.IDE.SelfTest.Adapters.Module,
  Atlas.IDE.SelfTest.Core.Probes;

var
  GRegistry: IAtlasModuleRegistry;
  GScope: IAtlasModuleScope;
  GEnvironment: IAtlasSelfTestEnvironment;
  GSession: TAtlasSelfTestSession;
  GAutoRun: TAtlasSelfTestAutoRun;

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

/// <summary>Frame AFrame mit der Sitzung verbinden; zerstört die IDE ihn, löst die Sitzung ihn wieder.</summary>
procedure Wire(AFrame: TAtlasSelfTestFrame);
begin
  if GSession = nil then
  begin
    Exit;
  end;
  AFrame.OnGone :=
    procedure
    begin
      if GSession <> nil then
      begin
        GSession.DetachView(AFrame);
      end;
    end;
  GSession.AttachView(AFrame);
end;

/// <summary>Der Lauf ohne Bedienung ist zu Ende: eine Zeile im Protokoll (Zählung, Bericht, Fehler).</summary>
procedure AutoRunDone;
var
  mLine: string;
begin
  if GAutoRun = nil then
  begin
    Exit;
  end;
  mLine := GAutoRun.Summary;
  if GAutoRun.ReportFile <> '' then
  begin
    mLine := mLine + ' · ' + GAutoRun.ReportFile;
  end;
  if GAutoRun.Error <> '' then
  begin
    mLine := mLine + ' · ' + GAutoRun.Error;
  end;
  TAtlasIdeHost.Log('Selbsttest: ' + mLine);
end;

/// <summary>Umgebungsvariable der IDE; '' ohne.</summary>
function EnvironmentValue(AName: string): string;
begin
  Result := GetEnvironmentVariable(AName);
end;

/// <summary>Den Lauf ohne Bedienung beginnen, wenn die Umgebung einen Satz nennt; sonst treibt der Zeitgeber nur die
/// Sitzung an.</summary>
procedure StartAutoRun(AEnvironment: TAtlasIdeSelfTestEnvironment);
var
  mOptions: TAtlasSelfTestAutoRunOptions;
begin
  mOptions := TAtlasSelfTestAutoRunOptions.FromEnvironment(EnvironmentValue);
  if not mOptions.Enabled then
  begin
    AEnvironment.OnTick := GSession.Tick;
    Exit;
  end;
  GAutoRun := TAtlasSelfTestAutoRun.Create(GSession, GEnvironment, mOptions);
  GAutoRun.OnDone := AutoRunDone;
  AEnvironment.OnTick := GAutoRun.Tick;
  GAutoRun.Start;
end;

{ TAtlasSelfTestService }

class procedure TAtlasSelfTestService.Configure(const ARegistry: IAtlasModuleRegistry;
  const AScope: IAtlasModuleScope);
begin
  GRegistry := ARegistry;
  GScope := AScope;
end;

class function TAtlasSelfTestService.Active: Boolean;
begin
  Result := GSession <> nil;
end;

class function TAtlasSelfTestService.Session: TAtlasSelfTestSession;
begin
  Result := GSession;
end;

class procedure TAtlasSelfTestService.Start;
var
  mEnvironment: TAtlasIdeSelfTestEnvironment;
  mHost: IAtlasScenarioHost;
  mScenarios: IAtlasScenarioService;
begin
  if GSession <> nil then
  begin
    Exit;
  end;
  mEnvironment := TAtlasIdeSelfTestEnvironment.Create;
  GEnvironment := mEnvironment;
  mHost := TAtlasIdeScenarioHost.Create(SourcesOf(GRegistry),
    TAtlasSelfTestDisruption.New(GRegistry, GScope, TAtlasSelfTestModule.cModuleId));
  mScenarios := TAtlasScenarioService.Create;
  GSession := TAtlasSelfTestSession.Create(mScenarios, mHost, GEnvironment);
  StartAutoRun(mEnvironment);
  TAtlasIdeSelfTestWindow.OnFrame :=
    procedure(AFrame: TAtlasSelfTestFrame)
    begin
      Wire(AFrame);
    end;
  // Früh anmelden, damit die IDE das Fenster im Desktop speichert und wiederherstellt (#879).
  TAtlasIdeSelfTestWindow.Prepare;
  // Das Fenster gab es schon (Paket neu geladen): neu verdrahten.
  if TAtlasIdeSelfTestWindow.ExistingFrame <> nil then
  begin
    Wire(TAtlasIdeSelfTestWindow.ExistingFrame);
  end;
end;

class procedure TAtlasSelfTestService.EndRun;
begin
  // Zuerst der Lauf ohne Bedienung: Sonst schriebe er jetzt einen Bericht und beendete die IDE.
  FreeAndNil(GAutoRun);
  if GSession <> nil then
  begin
    GSession.Stop;
  end;
end;

class procedure TAtlasSelfTestService.Stop;
var
  mFrame: TAtlasSelfTestFrame;
begin
  EndRun;
  mFrame := TAtlasIdeSelfTestWindow.ExistingFrame;
  if mFrame <> nil then
  begin
    mFrame.OnGone := nil;
  end;
  // Fenster zuerst: kein Ereignis des Frames erreicht die Sitzung mehr.
  TAtlasIdeSelfTestWindow.Release;
  // Die Sitzung hält den Zeitgeber der Umgebung; danach fällt die Umgebung mit ihm.
  FreeAndNil(GSession);
  GEnvironment := nil;
end;

class procedure TAtlasSelfTestService.Show;
begin
  if GSession = nil then
  begin
    Exit;
  end;
  if not TAtlasIdeSelfTestWindow.Visible then
  begin
    GSession.Reload;
  end;
  TAtlasIdeSelfTestWindow.Show;
end;

class procedure TAtlasSelfTestService.ThemeChanged;
begin
  TAtlasIdeSelfTestWindow.ApplyTheme;
end;

end.
