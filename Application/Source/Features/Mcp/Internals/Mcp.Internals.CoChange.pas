/// <summary>Begleitänderungen (coChange, #3921) für get_diagnostics und prepare_commit.</summary>
/// <remarks>
/// Hosted-Feature Mcp: Befunde co-change-missing aus den Regeln in coChange gegen die geänderten Dateien laut
/// Versionsverwaltung (IMcpVcs), wie AtlasServer --check --changed. Den Abgleich selbst macht
/// Atlas.Common.History.CoChange; hier nur die Anbindung an die MCP-Werkzeuge.</remarks>
unit Mcp.Internals.CoChange;

interface

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Findings.Output,
  Mcp.Contract.Vcs,
  Mcp.Internals.Prompts;

type
  TMcpCoChange = class
  public
    /// <summary>Ordner, auf den sich die Muster aus coChange beziehen: der von ASettingsFile (atlas.json), ohne
    /// Datei ARoot.</summary>
    class function ConfigRootOf(const ASettingsFile, ARoot: string): string; static;
    /// <summary>Befunde co-change-missing der Änderungen unter ARoot gegenüber ABase ('' = nicht eingecheckte);
    /// Muster relativ zu AConfigRoot. Ohne Regeln oder mit abgeschalteter Regel nil, ohne Frage an AVcs. Ohne
    /// Arbeitskopie nil und in ANote der Hinweis samt Grund, sonst ANote ''.</summary>
    class function Findings(const AVcs: IMcpVcs; const ASettings: TServerSettings; const ARoot, AConfigRoot,
      ABase: string; out ANote: string): TArray<TCheckedFile>; static;
    /// <summary>Nur die Einträge aus AFindings, deren voller Pfad in AFileNames steht.</summary>
    class function OfFiles(const AFindings: TArray<TCheckedFile>; const AFileNames: TArray<string>):
      TArray<TCheckedFile>; static;
    /// <summary>AFiles (Pfade relativ zu ARoot) mit den Befunden aus AFindings an der passenden Datei; Dateien, die
    /// in AFiles fehlen, kommen hinzu.</summary>
    class function Merged(const AFiles: TArray<TMcpChangedFile>; const ARoot: string;
      const AFindings: TArray<TCheckedFile>): TArray<TMcpChangedFile>; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.PathKeys,
  Atlas.Common.History.CoChange,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TMcpCoChangeText = (NoChanges);

const
  cTexts: array[TMcpCoChangeText] of TAtlasText = (
    (De: 'coChange: keine Prüfung der Begleitänderungen (%s)';
     En: 'coChange: no check of accompanying changes (%s)'));

{$SCOPEDENUMS OFF}

{ TMcpCoChange }

class function TMcpCoChange.ConfigRootOf(const ASettingsFile, ARoot: string): string;
begin
  if ASettingsFile = '' then
  begin
    Exit(ARoot);
  end;
  Result := ExtractFileDir(ASettingsFile);
end;

class function TMcpCoChange.Findings(const AVcs: IMcpVcs; const ASettings: TServerSettings; const ARoot,
  AConfigRoot, ABase: string; out ANote: string): TArray<TCheckedFile>;
var
  mChanges: IMcpVcsChanges;
  mError: string;
begin
  ANote := '';
  Result := nil;
  if not TCoChange.HasRules(ASettings) then
  begin
    Exit;
  end;
  if (AVcs = nil) or not AVcs.Changes(ARoot, ABase, ASettings, False, mChanges, mError) then
  begin
    ANote := cTexts[TMcpCoChangeText.NoChanges].Fmt([mError]);
    Exit;
  end;
  Result := TCoChange.CheckedFiles(ASettings, AConfigRoot, mChanges.Files);
end;

class function TMcpCoChange.OfFiles(const AFindings: TArray<TCheckedFile>; const AFileNames: TArray<string>):
  TArray<TCheckedFile>;
var
  mFile: TCheckedFile;
  mName: string;
begin
  Result := nil;
  for mFile in AFindings do
  begin
    for mName in AFileNames do
    begin
      if TPathKeys.Same(mFile.FullPath, mName) then
      begin
        Result := Result + [mFile];
        Break;
      end;
    end;
  end;
end;

class function TMcpCoChange.Merged(const AFiles: TArray<TMcpChangedFile>; const ARoot: string;
  const AFindings: TArray<TCheckedFile>): TArray<TMcpChangedFile>;
var
  mFile: TCheckedFile;
  mPath: string;
  mIndex: Integer;
  mAdded: TMcpChangedFile;
begin
  Result := Copy(AFiles);
  for mFile in AFindings do
  begin
    mPath := ExtractRelativePath(IncludeTrailingPathDelimiter(ARoot), mFile.FullPath);
    mIndex := High(Result);
    while (mIndex >= 0) and not TPathKeys.Same(Result[mIndex].Path, mPath) do
    begin
      Dec(mIndex);
    end;
    if mIndex < 0 then
    begin
      mAdded := Default(TMcpChangedFile);
      mAdded.Path := mPath;
      Result := Result + [mAdded];
      mIndex := High(Result);
    end;
    Result[mIndex].Findings := Result[mIndex].Findings + mFile.Findings;
  end;
end;

initialization
  TAtlasTextTables.Add('Mcp.Internals.CoChange', cTexts);

end.
