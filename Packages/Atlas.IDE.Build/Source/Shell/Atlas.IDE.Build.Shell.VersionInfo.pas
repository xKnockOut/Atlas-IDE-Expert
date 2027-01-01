/// <summary>Versionsinfo in der IDE: setzt die Dienste aus Projektoptionen und Einstellungen zusammen, dazu den
/// Teilnehmer für die Buildnummer.</summary>
/// <remarks>
/// Versionsinfo (#790) in der IDE: setzt die Dienste des Fensters „Versionsinfo“
/// (Atlas.IDE.Build.VersionInfo.Hosting.Service) mit allem zusammen, was nur die IDE kann: die aktive Projektdatei, den
/// Stand der Versionsoptionen aus den Projektoptionen der IDE (je Ebene der eigene Wert, auch ungespeicherte
/// Änderungen), das Schreiben und Entfernen eigener Werte je Ebene, die Einstellung dialogs.versionInfo.autoIncrement
/// und die Meldungsansicht. Dazu meldet der Teil den Teilnehmer
/// (Atlas.IDE.Build.VersionInfo.Adapters.Participant) an den Compile-Ereignissen an, der nach jedem Build des Benutzers
/// die Buildnummer erhöhen lässt. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.VersionInfo;

interface

type
  TAtlasBuildShellVersionInfo = class
  public
    /// <summary>Dienste an den Teil anmelden und den Teilnehmer an den Compile-Ereignissen anmelden.</summary>
    class procedure Start; static;
    /// <summary>Teilnehmer und Dienste zurücknehmen; spätere Ereignisse erreichen nichts mehr.</summary>
    class procedure Stop; static;
    /// <summary>Sind die Dienste angemeldet?</summary>
    class function Started: Boolean; static;
    /// <summary>Befehl „Versionsinfo (Atlas) …“.</summary>
    class procedure Show; static;
    /// <summary>Beschriftung des Befehls (gehört dem Fenster).</summary>
    class function Caption: string; static;
  end;

implementation

uses
  Atlas.IDE.Build.Shell.Settings,
  Atlas.IDE.Build.VersionInfo.Hosting.Texts,
  Atlas.Plugin.Build.Contract.Participants,
  Atlas.Plugin.Build.Events,
  Atlas.IDE.Base.Core.Host,
  Atlas.ToolsApi.Files.Service,
  Atlas.ToolsApi.Files.ProjectOptions,
  Atlas.IDE.Build.VersionInfo.Contract,
  Atlas.IDE.Build.VersionInfo.Providers.View,
  Atlas.IDE.Build.VersionInfo.Adapters.Participant,
  Atlas.IDE.Build.VersionInfo.Hosting.Service;

var
  GParticipant: IAtlasCompileParticipant;
  /// <summary>Dienst des Fensters; nil, solange der Teil nicht läuft.</summary>
  GService: IAtlasVersionInfoService;

procedure HostMessage(AText: string);
begin
  TAtlasIdeHost.Message(AText);
end;

/// <summary>Ebene der Projektoptionen als Ebene des Vertrags.</summary>
function SiteOf(const ASite: TAtlasIdeOptionSite): TAtlasVersionSite;
begin
  Result := TAtlasVersionSite.Make(ASite.IsBase, ASite.Config, ASite.Platform);
end;

/// <summary>Eigene Werte der Versionsoptionen einer Ebene.</summary>
function LevelValues(const ALogic: IAtlasVersionInfoLogic; const AProject: string;
  const ASite: TAtlasIdeOptionSite): TAtlasVersionLevel;
var
  mLevel: TAtlasVersionLevel;
  mOption, mValue: string;
begin
  mLevel := Default(TAtlasVersionLevel);
  mLevel.Site := SiteOf(ASite);
  for mOption in ALogic.OptionNames do
  begin
    if TAtlasIdeOptionLevels.OwnValue(AProject, ASite.IsBase, ASite.Config, ASite.Platform, mOption, mValue) and
      (mValue <> '') then
    begin
      mLevel := mLevel.WithValue(mOption, mValue);
    end;
  end;
  Result := mLevel;
end;

/// <summary>Stand der Versionsoptionen aus den Projektoptionen der IDE.</summary>
function LoadSnapshot(const AProject: string; out ASnapshot: TAtlasVersionSnapshot): Boolean;
var
  mLogic: IAtlasVersionInfoLogic;
  mSites: TArray<TAtlasIdeOptionSite>;
  mSite: TAtlasIdeOptionSite;
  mAll: TArray<TAtlasVersionSite>;
  mSnapshot: TAtlasVersionSnapshot;
begin
  mSnapshot := Default(TAtlasVersionSnapshot);
  mSites := TAtlasIdeOptionLevels.Sites(AProject);
  Result := Length(mSites) > 0;
  if Result then
  begin
    mSnapshot.Project := AProject;
    mLogic := TAtlasVersionInfoView.Create;
    mAll := nil;
    for mSite in mSites do
    begin
      mAll := mAll + [SiteOf(mSite)];
      mSnapshot.Levels := mSnapshot.Levels + [LevelValues(mLogic, AProject, mSite)];
    end;
    mSnapshot.Columns := mLogic.ColumnsOf(mAll);
  end;
  ASnapshot := mSnapshot;
end;

/// <summary>Schreibt jeden Auftrag in die Projektoptionen der IDE; der erste, der scheitert, bricht ab.</summary>
function WriteChanges(const AProject: string; const AWrites: TArray<TAtlasVersionWrite>): Boolean;
var
  mWrite: TAtlasVersionWrite;
begin
  Result := True;
  for mWrite in AWrites do
  begin
    if mWrite.Remove then
    begin
      Result := TAtlasIdeOptionLevels.RemoveOwnValue(AProject, mWrite.Site.IsBase, mWrite.Site.Config,
        mWrite.Site.Platform, mWrite.Option);
    end
    else
    begin
      Result := TAtlasIdeOptionLevels.SetOwnValue(AProject, mWrite.Site.IsBase, mWrite.Site.Config,
        mWrite.Site.Platform, mWrite.Option, mWrite.Value);
    end;
    if not Result then
    begin
      Exit;
    end;
  end;
end;

/// <summary>Reicht das Ende eines Builds an den Dienst; nach dem Abmelden ohne Wirkung.</summary>
procedure ProjectBuilt(const AProject, AConfig, APlatform: string; ASucceeded: Boolean);
begin
  if GService <> nil then
  begin
    GService.ProjectBuilt(AProject, AConfig, APlatform, ASucceeded);
  end;
end;

{ TAtlasBuildShellVersionInfo }

class procedure TAtlasBuildShellVersionInfo.Start;
var
  mLogic: IAtlasVersionInfoLogic;
  mServices: TAtlasVersionInfoServices;
  mEvents: TAtlasCompileEvents;
begin
  mServices := Default(TAtlasVersionInfoServices);
  mLogic := TAtlasVersionInfoView.Create;
  mServices.Logic := mLogic;
  mServices.Project :=
    function: string
    begin
      Result := TAtlasIdeFiles.ActiveProjectFile;
    end;
  mServices.Snapshot := LoadSnapshot;
  mServices.Write := WriteChanges;
  mServices.AutoMode :=
    function: TAtlasVersionAutoMode
    begin
      Result := mLogic.AutoModeOf(TAtlasBuildShellSettings.Current.DialogsVersionInfoAutoIncrement);
    end;
  mServices.Message := HostMessage;
  GService := TAtlasVersionInfoService.Create(mServices);
  mEvents := TAtlasIdeHost.CompileEvents;
  if mEvents <> nil then
  begin
    GParticipant := TAtlasVersionInfoParticipant.Create(ProjectBuilt);
    mEvents.Add(GParticipant);
  end;
end;

class procedure TAtlasBuildShellVersionInfo.Stop;
var
  mEvents: TAtlasCompileEvents;
begin
  mEvents := TAtlasIdeHost.CompileEvents;
  if (mEvents <> nil) and (GParticipant <> nil) then
  begin
    mEvents.Remove(GParticipant);
  end;
  GParticipant := nil;
  if GService <> nil then
  begin
    GService.Close;
    GService := nil;
  end;
end;

class function TAtlasBuildShellVersionInfo.Started: Boolean;
begin
  Result := GService <> nil;
end;

class procedure TAtlasBuildShellVersionInfo.Show;
begin
  if GService <> nil then
  begin
    GService.Execute;
  end;
end;

class function TAtlasBuildShellVersionInfo.Caption: string;
begin
  Result := TAtlasVersionInfoStrings.Text(TAtlasVersionInfoTextId.Command);
end;

end.
