/// <summary>Regeln der Tabellen „Projekte“ (vcs.projects) und „Server“ der Seite Versionsverwaltung.</summary>
/// <remarks>Ohne VCL und IDE; die Seite (Shell.SettingsProjects, Shell.SettingsProjectAdd, Shell.SettingsServers) zeigt
/// die Ergebnisse nur an.</remarks>
unit Atlas.IDE.VersionControl.Repository.Providers.SettingsTables;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Projects.Contract.VersionControl,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.VersionControl.Repository.Contract.SettingsTables;

type
  /// <summary>IAtlasVcsSettingsTables allein aus den übergebenen Werten, ohne eigenen Zustand.</summary>
  TAtlasVcsSettingsTables = class(TInterfacedObject, IAtlasVcsSettingsTables)
  public
    /// <inheritdoc/>
    function ProjectsJson(const AProjects: TArray<TAtlasVcsProjectMapping>): string;
    /// <inheritdoc/>
    function BranchValid(const ABranch: string): Boolean;
    /// <inheritdoc/>
    function ProviderFor(const AProjectFile, ADetectedProject: string; AKind: TAtlasVcsKind): string;
    /// <inheritdoc/>
    function ServerRows(const ASources: TAtlasVcsServerSources; const AOld: TArray<TAtlasVcsServerRow>;
      const AState: TFunc<string, TAtlasVcsServerCheck>): TArray<TAtlasVcsServerRow>;
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.Text.ProjectMatching,
  Atlas.IDE.VersionControl.Framework.Projects.Mappings;

/// <summary>Index der Zeile für AFolder in ARows; -1 ohne.</summary>
function IndexOfFolder(const ARows: TArray<TAtlasVcsServerRow>; const AFolder: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(ARows) do
  begin
    if TPathKeys.Same(ARows[mIndex].Folder, AFolder) then
    begin
      Result := mIndex;
      Exit;
    end;
  end;
end;

/// <summary>Hängt an ARows die Zeile AName für AFolder an, wenn es einen Ordner gibt und er noch fehlt.</summary>
procedure AddRow(var ARows: TArray<TAtlasVcsServerRow>; const AName, AFolder: string;
  const AState: TFunc<string, TAtlasVcsServerCheck>);
var
  mRow: TAtlasVcsServerRow;
begin
  if (AFolder = '') or (IndexOfFolder(ARows, AFolder) >= 0) then
  begin
    Exit;
  end;
  mRow.Name := AName;
  mRow.Folder := AFolder;
  mRow.Check := TAtlasVcsServerCheck.Empty;
  if Assigned(AState) then
  begin
    mRow.Check := AState(AFolder);
  end;
  mRow.Checking := False;
  ARows := ARows + [mRow];
end;

/// <summary>Laufende Prüfungen aus AOld bleiben in ARows sichtbar.</summary>
procedure KeepChecking(var ARows: TArray<TAtlasVcsServerRow>; const AOld: TArray<TAtlasVcsServerRow>);
var
  mIndex: Integer;
  mOldRow: TAtlasVcsServerRow;
begin
  for mIndex := 0 to High(ARows) do
  begin
    for mOldRow in AOld do
    begin
      if mOldRow.Checking and TPathKeys.Same(mOldRow.Folder, ARows[mIndex].Folder) then
      begin
        ARows[mIndex].Checking := True;
      end;
    end;
  end;
end;

{ TAtlasVcsSettingsTables }

function TAtlasVcsSettingsTables.ProjectsJson(const AProjects: TArray<TAtlasVcsProjectMapping>): string;
var
  mKept: TArray<TAtlasVcsProjectMapping>;
  mMapping: TAtlasVcsProjectMapping;
begin
  mKept := nil;
  for mMapping in AProjects do
  begin
    if (mMapping.Match <> '') and (TAtlasVcsProjects.IndexOfMatch(mKept, mMapping.Match) < 0) then
    begin
      mKept := mKept + [mMapping];
    end;
  end;
  Result := TAtlasVcsProjects.ToJson(mKept);
end;

function TAtlasVcsSettingsTables.BranchValid(const ABranch: string): Boolean;
var
  mIndex: Integer;
begin
  Result := True;
  for mIndex := 1 to Length(ABranch) do
  begin
    if CharInSet(ABranch[mIndex], [' ', #9]) then
    begin
      Result := False;
      Exit;
    end;
  end;
end;

function TAtlasVcsSettingsTables.ProviderFor(const AProjectFile, ADetectedProject: string;
  AKind: TAtlasVcsKind): string;
begin
  Result := 'auto';
  if not TPathKeys.Same(ADetectedProject, AProjectFile) then
  begin
    Exit;
  end;
  if AKind = TAtlasVcsKind.Git then
  begin
    Result := 'git';
  end
  else if AKind = TAtlasVcsKind.Svn then
  begin
    Result := 'svn';
  end;
end;

function TAtlasVcsSettingsTables.ServerRows(const ASources: TAtlasVcsServerSources;
  const AOld: TArray<TAtlasVcsServerRow>;
  const AState: TFunc<string, TAtlasVcsServerCheck>): TArray<TAtlasVcsServerRow>;
var
  mRows: TArray<TAtlasVcsServerRow>;
  mMapping: TAtlasVcsProjectMapping;
  mFolder: string;
begin
  mRows := nil;
  // Erst das aktuelle Projekt, dann die Zeilen der Tabelle Projekte; .dproj und .groupproj gelten für ihren Ordner.
  if ASources.ProjectFile <> '' then
  begin
    AddRow(mRows, ExtractFileName(TAtlasProjectMatching.CurrentMatch(ASources.ProjectFile, ASources.GroupFile)),
      ExtractFileDir(ASources.ProjectFile), AState);
  end;
  for mMapping in ASources.Projects do
  begin
    if TAtlasProjectMatching.KindOf(mMapping.Match) = TAtlasProjectMatch.Folder then
    begin
      mFolder := ExcludeTrailingPathDelimiter(mMapping.Match);
      AddRow(mRows, ExtractFileName(mFolder), mFolder, AState);
    end
    else
    begin
      AddRow(mRows, ExtractFileName(mMapping.Match), ExtractFileDir(mMapping.Match), AState);
    end;
  end;
  AddRow(mRows, ExtractFileName(ASources.Extra), ASources.Extra, AState);
  KeepChecking(mRows, AOld);
  Result := mRows;
end;

end.
