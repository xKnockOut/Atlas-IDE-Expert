/// <summary>Logdateien je Startprofil (#4002): welche Liste für den nächsten Start gilt, Text für Eingabefelder und
/// volle Pfade, ohne VCL und Open Tools API.</summary>
/// <remarks>
/// Logdateien je Startprofil (#4002), Teil ohne VCL und Open Tools API: Das Ereignisprotokoll liest beim Debuggen die
/// Logdateien des Programms mit. Sie stehen im aktiven Startprofil (persönlich oder in der .atlas des Teams); ohne
/// aktives Profil gilt die Liste des Projekts (TAtlasStartProfileState.LogFiles). Pfade sind relativ zum Ordner der
/// .atlas bzw. der .dproj oder beginnen mit einem Makro wie $(OUTPUTDIR); persönliche dürfen absolut sein.</remarks>
unit Atlas.Plugin.StartProfiles.LogFiles;

interface

uses
  Atlas.Plugin.Projects.PathCheck,
  Atlas.Plugin.Settings.TeamFile,
  Atlas.Plugin.StartProfiles.Store;

type
  /// <summary>Liste der Logdateien, die für den nächsten Start gilt, und woher sie kommt.</summary>
  TAtlasStartLogFileList = record
    /// <summary>Name des aktiven Startprofils; '' = ohne Profil.</summary>
    Profile: string;
    /// <summary>Profil aus der .atlas: nur dort zu ändern.</summary>
    Team: Boolean;
    /// <summary>Ordner, ab dem relative Pfade gelten.</summary>
    BaseFolder: string;
    /// <summary>Einträge wie gespeichert.</summary>
    Files: TArray<string>;
  end;

  /// <summary>Eine Logdatei mit vollem Pfad.</summary>
  TAtlasStartLogFile = record
    /// <summary>Wie eingetragen.</summary>
    Entry: string;
    /// <summary>Voller Pfad; '' bei unbekanntem Makro.</summary>
    FileName: string;
    /// <summary>Erstes unbekanntes Makro ohne „$(“ und „)“; '' ohne.</summary>
    UnknownMacro: string;
  end;

  /// <summary>Liste der Logdateien eines Startprofils bzw. Projekts.</summary>
  TAtlasStartLogFiles = class
  public const
    /// <summary>Trenner in einzeiligen Eingabefeldern.</summary>
    cSeparator = '; ';
  public
    /// <summary>Einträge aus AText, getrennt durch Zeilenumbruch oder „;“; ohne leere und ohne doppelte.</summary>
    class function Parse(const AText: string): TArray<string>; static;
    /// <summary>AFiles in einer Zeile, mit cSeparator getrennt.</summary>
    class function Text(const AFiles: TArray<string>): string; static;
    /// <summary>Eintrag für die gewählte Datei AFileName: relativ, wenn sie unter ABaseFolder liegt, sonst der volle
    /// Pfad.</summary>
    class function EntryFor(const ABaseFolder, AFileName: string): string; static;
    /// <summary>Liste für den nächsten Start: die des aktiven Profils (bei gleichem Namen das aus ATeam), ohne
    /// aktives Profil die des Projekts.</summary>
    class function Current(const ATeam: TAtlasTeamSettings; const AState: TAtlasStartProfileState):
      TAtlasStartLogFileList; static;
    /// <summary>Trägt AFiles dort ein, woher AList kommt; False bei einem Profil aus der .atlas.</summary>
    class function Put(var AState: TAtlasStartProfileState; const AList: TAtlasStartLogFileList;
      const AFiles: TArray<string>): Boolean; static;
    /// <summary>Volle Pfade zu AList, Makros über AVariable (nil = keine); jede Datei einmal.</summary>
    class function Resolve(const AList: TAtlasStartLogFileList; const AVariable: TAtlasPathVariable):
      TArray<TAtlasStartLogFile>; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Plugin.Settings.TeamFile.Reader;

{ TAtlasStartLogFiles }

class function TAtlasStartLogFiles.Parse(const AText: string): TArray<string>;
var
  mPart: string;
begin
  Result := nil;
  for mPart in AText.Split([#13, #10, ';']) do
  begin
    if (Trim(mPart) <> '') and not MatchText(Trim(mPart), Result) then
    begin
      Result := Result + [Trim(mPart)];
    end;
  end;
end;

class function TAtlasStartLogFiles.Text(const AFiles: TArray<string>): string;
begin
  Result := string.Join(cSeparator, AFiles);
end;

class function TAtlasStartLogFiles.EntryFor(const ABaseFolder, AFileName: string): string;
begin
  Result := AFileName;
  if (ABaseFolder <> '') and StartsText(ABaseFolder + '\', AFileName) then
  begin
    Result := Copy(AFileName, Length(ABaseFolder) + 2, MaxInt);
  end;
end;

class function TAtlasStartLogFiles.Current(const ATeam: TAtlasTeamSettings;
  const AState: TAtlasStartProfileState): TAtlasStartLogFileList;
var
  mEntry: TAtlasStartProfileEntry;
begin
  Result := Default(TAtlasStartLogFileList);
  if TAtlasStartProfiles.Find(TAtlasStartProfiles.Merge(ATeam, AState), AState.Active, mEntry) then
  begin
    Result.Profile := mEntry.Profile.Name;
    Result.Team := mEntry.Source = TAtlasStartProfileSource.Team;
    Result.BaseFolder := mEntry.BaseFolder;
    Result.Files := mEntry.Profile.LogFiles;
  end
  else
  begin
    Result.BaseFolder := FolderOf(AState.Project);
    Result.Files := AState.LogFiles;
  end;
end;

class function TAtlasStartLogFiles.Put(var AState: TAtlasStartProfileState; const AList: TAtlasStartLogFileList;
  const AFiles: TArray<string>): Boolean;
var
  mIndex: Integer;
begin
  Result := not AList.Team;
  if not Result then
  begin
    Exit;
  end;
  if AList.Profile = '' then
  begin
    AState.LogFiles := AFiles;
    Exit;
  end;
  mIndex := AState.IndexOf(AList.Profile);
  Result := mIndex >= 0;
  if Result then
  begin
    AState.Profiles[mIndex].LogFiles := AFiles;
  end;
end;

class function TAtlasStartLogFiles.Resolve(const AList: TAtlasStartLogFileList;
  const AVariable: TAtlasPathVariable): TArray<TAtlasStartLogFile>;
var
  mEntry: string;
  mFile: TAtlasStartLogFile;
  mKnown: TArray<string>;
begin
  Result := nil;
  mKnown := nil;
  for mEntry in AList.Files do
  begin
    mFile.Entry := mEntry;
    mFile.FileName := TAtlasPathCheck.ExpandPath(mEntry, AList.BaseFolder, AVariable, mFile.UnknownMacro);
    if (mFile.FileName = '') or not MatchText(mFile.FileName, mKnown) then
    begin
      Result := Result + [mFile];
      mKnown := mKnown + [mFile.FileName];
    end;
  end;
end;

end.
