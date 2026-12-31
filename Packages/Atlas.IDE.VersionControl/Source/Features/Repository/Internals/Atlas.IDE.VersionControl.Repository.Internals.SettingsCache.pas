/// <summary>Gelesene Einstellungen der Versionsverwaltung: vcs.* der globalen Einstellungsdatei und Abschnitt vcs der
/// .atlas, neu gelesen bei geändertem Zeitstempel.</summary>
/// <remarks>
/// vcs.git.path und vcs.svn.path gehen beim Lesen an TAtlasVcsTools.Configure, ein neuer Pfad gilt damit ohne Neustart.
/// Was die Dateien bedeuten, entscheiden TAtlasVcsPluginSettings und TAtlasTeamFileParser. Current und TeamOf aus jedem
/// Thread; TeamFileOn setzt nur der Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Repository.Internals.SettingsCache;

interface

uses
  System.SysUtils,
  System.SyncObjs,
  System.Generics.Collections,
  Atlas.IDE.VersionControl.Repository.Internals.Settings,
  Atlas.Plugin.Settings.TeamFile;

type
  /// <summary>Abschnitt vcs einer .atlas mit Zeitstempel der Datei.</summary>
  TAtlasTeamVcsEntry = record
    /// <summary>Zeitstempel der gelesenen Datei.</summary>
    Age: TDateTime;
    /// <summary>Abschnitt vcs; leer, wenn die Datei ungültig ist.</summary>
    Vcs: TAtlasTeamVcs;
  end;

  /// <summary>Merkt sich beide Dateien, bis sie sich ändern oder Forget kommt.</summary>
  TAtlasVcsSettingsCache = class
  private
    FFile: TFunc<string>;
    FLock: TCriticalSection;
    FValues: TAtlasVcsPluginSettings;
    /// <summary>Zeitstempel der Datei, aus der FValues stammen.</summary>
    FAge: TDateTime;
    /// <summary>.atlas je Datei (Schlüssel aus TPathKeys).</summary>
    FTeams: TDictionary<string, TAtlasTeamVcsEntry>;
    FTeamFileOn: Boolean;
  public
    /// <summary>AFile nennt die globale Einstellungsdatei ('' = keine, dann gelten die Vorgaben).</summary>
    constructor Create(const AFile: TFunc<string>);
    /// <inheritdoc/>
    destructor Destroy; override;
    /// <summary>Werte vcs.* der globalen Datei; Vorgaben, wenn sie fehlt oder nicht lesbar ist.</summary>
    function Current: TAtlasVcsPluginSettings;
    /// <summary>Abschnitt vcs der .atlas für AFolder (dort, sonst in der Wurzel des Repositorys); leer ohne Datei,
    /// wenn sie nicht lesbar ist oder TeamFileOn aus ist.</summary>
    function TeamOf(const AFolder: string): TAtlasTeamVcs;
    /// <summary>Beide Dateien beim nächsten Zugriff neu lesen, auch bei gleichem Zeitstempel.</summary>
    procedure Forget;
    /// <summary>Gilt die .atlas (Einstellung TeamFile)?</summary>
    property TeamFileOn: Boolean read FTeamFileOn write FTeamFileOn;
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.Plugin.Files.TextFile,
  Atlas.Plugin.Settings.TeamFile.Reader,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Tools;

const
  /// <summary>Zeitstempel für FAge: noch nichts gemerkt bzw. ohne Einstellungsdatei (dann gelten die Vorgaben, und der
  /// Unterschied zu cNotCached hält sie im Zwischenspeicher).</summary>
  cNotCached = -1;
  cNoSettingsFile = -2;

/// <summary>Werte aus der Datei AFileName; Vorgaben, wenn sie gesperrt oder unlesbar ist.</summary>
function ReadSettings(const AFileName: string): TAtlasVcsPluginSettings;
begin
  try
    Result := TAtlasVcsPluginSettings.Parse(TAtlasTextFile.Load(AFileName).Text);
  except
    // Gesperrt oder unlesbar: Vorgaben.
    on E: Exception do
    begin
      if not TAtlasTextFile.IsReadError(E) then
      begin
        raise;
      end;
      Result := TAtlasVcsPluginSettings.Default;
    end;
  end;
end;

/// <summary>Gibt es APath als Datei oder Ordner?</summary>
function TeamPathExists(const APath: string): Boolean;
begin
  // .git ist ein Ordner oder bei Worktrees eine Datei.
  Result := FileExists(APath) or DirectoryExists(APath);
end;

/// <summary>Abschnitt vcs der .atlas AFileName in AVcs (leer, wenn sie ungültig ist); False, wenn sie gesperrt
/// (gerade gespeichert) oder gelöscht ist: ohne Abschnitt, beim nächsten Mal neu.</summary>
function ReadTeamVcs(const AFileName: string; out AVcs: TAtlasTeamVcs): Boolean;
var
  mTeam: TAtlasTeamSettings;
begin
  AVcs := Default(TAtlasTeamVcs);
  Result := True;
  try
    mTeam := TAtlasTeamFileParser.Parse(TAtlasTextFile.Load(AFileName).Text, AFileName,
      TAtlasTeamFile.RootOf(ExtractFileDir(AFileName), TeamPathExists));
    if mTeam.Valid then
    begin
      AVcs := mTeam.Vcs;
    end;
  except
    on E: Exception do
    begin
      if not TAtlasTextFile.IsReadError(E) then
      begin
        raise;
      end;
      Result := False;
    end;
  end;
end;

{ TAtlasVcsSettingsCache }

constructor TAtlasVcsSettingsCache.Create(const AFile: TFunc<string>);
begin
  inherited Create;
  FFile := AFile;
  FLock := TCriticalSection.Create;
  FTeams := TDictionary<string, TAtlasTeamVcsEntry>.Create;
  FValues := TAtlasVcsPluginSettings.Default;
  FAge := cNotCached;
end;

destructor TAtlasVcsSettingsCache.Destroy;
begin
  FTeams.Free;
  FLock.Free;
  inherited Destroy;
end;

function TAtlasVcsSettingsCache.Current: TAtlasVcsPluginSettings;
var
  mFileName: string;
  mAge: TDateTime;
begin
  mFileName := FFile();
  if (mFileName = '') or not FileAge(mFileName, mAge) then
  begin
    Result := TAtlasVcsPluginSettings.Default;
    mAge := cNoSettingsFile;
  end
  else
  begin
    FLock.Enter;
    try
      if mAge = FAge then
      begin
        Exit(FValues);
      end;
    finally
      FLock.Leave;
    end;
    Result := ReadSettings(mFileName);
  end;
  // Ein geänderter Pfad gilt ohne Neustart: Configure vergisst dann das gemerkte Programm.
  TAtlasVcsTools.Configure(TAtlasVcsKind.Git, Result.GitPath);
  TAtlasVcsTools.Configure(TAtlasVcsKind.Svn, Result.SvnPath);
  FLock.Enter;
  try
    FValues := Result;
    FAge := mAge;
  finally
    FLock.Leave;
  end;
end;

function TAtlasVcsSettingsCache.TeamOf(const AFolder: string): TAtlasTeamVcs;
var
  mFileName, mKey: string;
  mAge: TDateTime;
  mEntry: TAtlasTeamVcsEntry;
begin
  Result := Default(TAtlasTeamVcs);
  if not FTeamFileOn or (AFolder = '') then
  begin
    Exit;
  end;
  mFileName := TAtlasTeamFile.Locate(ExcludeTrailingPathDelimiter(AFolder), TeamPathExists);
  if (mFileName = '') or not FileAge(mFileName, mAge) then
  begin
    Exit;
  end;
  mKey := TPathKeys.KeyOf(mFileName);
  FLock.Enter;
  try
    if FTeams.TryGetValue(mKey, mEntry) and (mEntry.Age = mAge) then
    begin
      Exit(mEntry.Vcs);
    end;
  finally
    FLock.Leave;
  end;
  if not ReadTeamVcs(mFileName, Result) then
  begin
    Exit;
  end;
  mEntry.Age := mAge;
  mEntry.Vcs := Result;
  FLock.Enter;
  try
    FTeams.AddOrSetValue(mKey, mEntry);
  finally
    FLock.Leave;
  end;
end;

procedure TAtlasVcsSettingsCache.Forget;
begin
  FLock.Enter;
  try
    FAge := cNotCached;
    FTeams.Clear;
  finally
    FLock.Leave;
  end;
end;

end.
