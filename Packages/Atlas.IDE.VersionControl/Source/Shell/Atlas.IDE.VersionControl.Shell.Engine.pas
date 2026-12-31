/// <summary>Hält den einen Dienst der Versionsverwaltung (IAtlasVcsEngine) und setzt zusammen, was er von außen
/// bekommt.</summary>
/// <remarks>
/// Prozessläufer (vor ändernden Befehlen mit Marke im lokalen Verlauf, #4005), Auswahl der Umsetzung für Git und SVN,
/// Schalter der Teamdatei, Beobachten der Anmeldekonsole und der Ort von settings.json. Derselbe Dienst geht als
/// IAtlasVcsService an Features, Base und andere Module. Die Komposition startet und stoppt ihn; er entsteht beim
/// ersten Zugriff. Nur die Shell ruft sie. Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Shell.Engine;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.VersionControl,
  Atlas.IDE.VersionControl.Repository.Contract,
  Atlas.IDE.VersionControl.Repository.Hosting.LoginWatch;

type
  /// <summary>Der eine Dienst der Versionsverwaltung und die beobachteten Anmeldekonsolen.</summary>
  TAtlasVcsShellEngine = class
  private class var
    FLogins: TAtlasVcsLoginWatch;
    FEngine: IAtlasVcsEngine;
    FService: IAtlasVcsService;
  private
    /// <summary>Prozessläufer, Auswahl der Umsetzung, Teamdatei, Anmeldekonsole und Einstellungsdatei für
    /// IAtlasVcsEngine.</summary>
    class function Backend: TAtlasIdeVcsBackend; static;
  public
    /// <summary>Beginn, Ende und Zeitlimits des Dienstes.</summary>
    class function Engine: IAtlasVcsEngine; static;
    /// <summary>Derselbe Dienst für Features, Base und andere Module.</summary>
    class function Service: IAtlasVcsService; static;
    /// <summary>Dienst loslassen, wenn das Package geht.</summary>
    class procedure ReleaseEngine; static;
    /// <summary>Beobachtete Anmeldekonsolen loslassen (beim Anhalten des Moduls).</summary>
    class procedure ReleaseLogins; static;
  end;

implementation

uses
  Atlas.Text.AppData,
  Atlas.Plugin.Settings.Layers,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Tools,
  Atlas.VersionControl.Repository.Composition,
  Atlas.ToolsApi.Projects.TeamFile,
  Atlas.IDE.VersionControl.Repository.Adapters.Service,
  Atlas.IDE.VersionControl.Repository.Providers.Engine,
  Atlas.IDE.VersionControl.Shell.LocalHistoryMarker;

{ TAtlasVcsShellEngine }

class function TAtlasVcsShellEngine.Engine: IAtlasVcsEngine;
begin
  if FEngine = nil then
  begin
    FEngine := TAtlasVcsEngine.Create(Backend);
  end;
  Result := FEngine;
end;

class function TAtlasVcsShellEngine.Service: IAtlasVcsService;
begin
  if FService = nil then
  begin
    FService := TAtlasVcsServiceAdapter.Create(Engine);
  end;
  Result := FService;
end;

class procedure TAtlasVcsShellEngine.ReleaseEngine;
begin
  FService := nil;
  // Andere können den Dienst noch halten: Anhalten hängt nicht an der letzten Referenz.
  if FEngine <> nil then
  begin
    FEngine.Stop;
  end;
  FEngine := nil;
end;

class function TAtlasVcsShellEngine.Backend: TAtlasIdeVcsBackend;
begin
  Result.NewRunner :=
    function(ACancelled: TFunc<Boolean>): IAtlasVcsRunner
    begin
      Result := TAtlasVcsShellLocalHistoryMarker.NewRunner(ACancelled);
    end;
  Result.Open :=
    function(const AFolder: string; AProvider: TAtlasVcsProvider; const ARunner: IAtlasVcsRunner;
      ATimeoutMs: Cardinal): IAtlasVersionControl
    begin
      if ATimeoutMs = 0 then
      begin
        Exit(TAtlasVersionControl.Open(AFolder, AProvider, ARunner));
      end;
      Result := TAtlasVersionControl.Open(AFolder, AProvider, ARunner,
        function(AKind: TAtlasVcsKind): string
        begin
          Result := TAtlasVcsTools.Find(AKind);
        end,
        ATimeoutMs);
    end;
  Result.SetToolMissing :=
    procedure(AHandler: TProc<TAtlasVcsKind>)
    begin
      TAtlasVcsNotices.OnToolMissing := AHandler;
    end;
  Result.TeamFileWanted :=
    function: Boolean
    begin
      Result := TAtlasIdeTeamFile.Wanted;
    end;
  Result.OpenLogin :=
    function(const ACommandLine, AFolder: string; const AClosed: TProc): Boolean
    begin
      if FLogins = nil then
      begin
        FLogins := TAtlasVcsLoginWatch.Create;
      end;
      Result := FLogins.Open(ACommandLine, AFolder, AClosed);
    end;
  Result.SettingsFile :=
    function: string
    begin
      Result := TAtlasSettingsFiles.GlobalFile(TAppData.Roaming);
    end;
end;

class procedure TAtlasVcsShellEngine.ReleaseLogins;
begin
  FreeAndNil(FLogins);
end;

initialization

finalization
  TAtlasVcsShellEngine.ReleaseEngine;

end.
