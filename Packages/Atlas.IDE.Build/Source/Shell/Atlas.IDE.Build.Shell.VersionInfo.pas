/// <summary>Versionsinfo in der IDE: setzt die Dienste aus Projektoptionen und Einstellungen zusammen, dazu den
/// Teilnehmer für die Buildnummer.</summary>
/// <remarks>
/// Versionsinfo (#790) in der IDE: setzt die Dienste des Fensters „Versionsinfo“
/// (Atlas.IDE.Build.VersionInfo.Hosting.Service) mit allem zusammen, was nur die IDE kann: die aktive Projektdatei, den
/// Stand der Versionsoptionen aus den Projektoptionen der IDE (je Ebene der eigene Wert, auch ungespeicherte
/// Änderungen), das Schreiben und Entfernen eigener Werte je Ebene, die Einstellung dialogs.versionInfo.autoIncrement
/// und die Meldungsansicht. Dazu meldet der Teil einen Teilnehmer an den Compile-Ereignissen an, der nach jedem
/// Build des Benutzers die Buildnummer erhöhen lässt. Nur im Hauptthread.</remarks>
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
  System.SysUtils,
  Atlas.Plugin.Build.Events,
  Atlas.IDE.Base.Core.Host,
  Atlas.ToolsApi.Files.Service,
  Atlas.ToolsApi.Files.ProjectOptions,
  Atlas.IDE.Build.VersionInfo.Contract,
  Atlas.IDE.Build.VersionInfo.Providers.View,
  Atlas.IDE.Build.VersionInfo.Hosting.Service;

type
  /// <summary>Nach jedem Build des Benutzers die Buildnummer erhöhen lassen (Einstellung und Plan: Dienst und Kern).
  /// </summary>
  TParticipant = class(TAtlasCompileParticipant)
  public
    procedure ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean;
      ADurationMs: Int64); override;
  end;

var
  GParticipant: TParticipant;
  GStarted: Boolean;

procedure HostMessage(AText: string);
begin
  TAtlasIdeHost.Message(AText);
end;

/// <summary>Hat die Konfiguration mindestens eine Plattformebene?</summary>
function ConfigHasPlatform(const ASites: TArray<TAtlasIdeOptionSite>; const AConfig: string): Boolean;
var
  mOther: TAtlasIdeOptionSite;
begin
  Result := False;
  for mOther in ASites do
  begin
    if not mOther.IsBase and (mOther.Platform <> '') and SameText(mOther.Config, AConfig) then
    begin
      Result := True;
    end;
  end;
end;

/// <summary>Steht die Ebene als Spalte in der Tabelle? Die Basis, ihre Plattformebenen nicht (sie wirken über die
/// Vererbung); eine Konfiguration nur, wenn sie keine Plattformebene hat, sonst ihre Plattformen.</summary>
function IsColumn(const ASites: TArray<TAtlasIdeOptionSite>; const ASite: TAtlasIdeOptionSite): Boolean;
begin
  if ASite.IsBase then
  begin
    Result := ASite.Platform = '';
  end
  else
  begin
    Result := (ASite.Platform <> '') or not ConfigHasPlatform(ASites, ASite.Config);
  end;
end;

/// <summary>Spalten der Tabelle: die Basis und je Konfiguration ihre Plattformen (ohne Plattformen die Konfiguration
/// selbst).</summary>
function ColumnsOf(const ASites: TArray<TAtlasIdeOptionSite>): TArray<TAtlasVersionColumn>;
var
  mSite: TAtlasIdeOptionSite;
  mColumn: TAtlasVersionColumn;
begin
  Result := nil;
  for mSite in ASites do
  begin
    if IsColumn(ASites, mSite) then
    begin
      mColumn := Default(TAtlasVersionColumn);
      mColumn.Site := TAtlasVersionSite.Make(mSite.IsBase, mSite.Config, mSite.Platform);
      Result := Result + [mColumn];
    end;
  end;
end;

/// <summary>Eigene Werte der Versionsoptionen einer Ebene.</summary>
function LevelValues(const AProject: string; const ASite: TAtlasIdeOptionSite): TAtlasVersionLevel;
var
  mLogic: IAtlasVersionInfoLogic;
  mLevel: TAtlasVersionLevel;
  mOption, mValue: string;
begin
  mLevel := Default(TAtlasVersionLevel);
  mLevel.Site := TAtlasVersionSite.Make(ASite.IsBase, ASite.Config, ASite.Platform);
  mLogic := TAtlasVersionInfoView.Create;
  for mOption in mLogic.OptionNames do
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
  mSites: TArray<TAtlasIdeOptionSite>;
  mSite: TAtlasIdeOptionSite;
  mSnapshot: TAtlasVersionSnapshot;
begin
  mSnapshot := Default(TAtlasVersionSnapshot);
  mSites := TAtlasIdeOptionLevels.Sites(AProject);
  Result := Length(mSites) > 0;
  if Result then
  begin
    mSnapshot.Project := AProject;
    mSnapshot.Columns := ColumnsOf(mSites);
    for mSite in mSites do
    begin
      mSnapshot.Levels := mSnapshot.Levels + [LevelValues(AProject, mSite)];
    end;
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

{ TParticipant }

procedure TParticipant.ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean;
  ADurationMs: Int64);
begin
  // Nur Builds des Benutzers (oder eines KI-Assistenten): nicht Atlas' eigene Hintergrundprüfung, nicht Code Insight
  // und nicht das Bauen beim Öffnen, das bei jedem Öffnen die Nummer hochzählen würde.
  if AProject.Background or (AProject.RequestedBy = 'open') or
    not (AProject.Kind in [TAtlasCompileKind.Make, TAtlasCompileKind.Build]) then
  begin
    Exit;
  end;
  TAtlasIdeVersionInfo.ProjectBuilt(AProject.FileName, AProject.Configuration, AProject.Platform, ASucceeded);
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
  TAtlasIdeVersionInfo.Install(mServices);
  mEvents := TAtlasIdeHost.CompileEvents;
  if mEvents <> nil then
  begin
    GParticipant := TParticipant.Create;
    mEvents.Add(GParticipant);
  end;
  GStarted := True;
end;

class procedure TAtlasBuildShellVersionInfo.Stop;
var
  mEvents: TAtlasCompileEvents;
begin
  mEvents := TAtlasIdeHost.CompileEvents;
  if (mEvents <> nil) and (GParticipant <> nil) then
  begin
    // Remove gibt den Teilnehmer frei.
    mEvents.Remove(GParticipant);
  end;
  GParticipant := nil;
  TAtlasIdeVersionInfo.Uninstall;
  GStarted := False;
end;

class function TAtlasBuildShellVersionInfo.Started: Boolean;
begin
  Result := GStarted;
end;

class procedure TAtlasBuildShellVersionInfo.Show;
begin
  TAtlasIdeVersionInfo.Execute;
end;

class function TAtlasBuildShellVersionInfo.Caption: string;
begin
  Result := TAtlasVersionInfoStrings.Text(TAtlasVersionInfoTextId.Command);
end;

end.
