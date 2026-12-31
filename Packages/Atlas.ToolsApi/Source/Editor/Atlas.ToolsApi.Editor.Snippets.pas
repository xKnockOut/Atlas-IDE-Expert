/// <summary>Code-Vorlagen der IDE als Feature von Base: mitgelieferte, Live Templates, eigene und die des
/// Projekts.</summary>
/// <remarks>
/// Code-Vorlagen der IDE (#51) als eigenes Feature von Base (#2935): mitgelieferte, Live Templates der IDE
/// (abschaltbar, ImportIdeTemplates), eigene aus %APPDATA%\Atlas\Snippets und die des Projekts aus der Projektdatei
/// .atlas (#486); neu gelesen, wenn sich ein Ordner ändert (höchstens alle 3 s). Vervollständigung, Erzeugen-Menü
/// (#719) und „Neu mit Atlas“ (#759) lesen hier. Nur im Hauptthread.</remarks>
unit Atlas.ToolsApi.Editor.Snippets;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Completion.Snippets;

type
  TAtlasIdeSnippets = class
  private class var
    FStamp: string;
    FChecked: UInt64;
    FVersion: Integer;
    FAll: TAtlasSnippetList;
    FFiles: TAtlasSnippetList;
    FPostfix: TAtlasSnippetList;
    FTeamFolder: TFunc<string>;
    FLog: TProc<string>;
  public
    /// <summary>Dienste von Base, setzt die Shell: Vorlagenordner der Projektdatei .atlas (#486) und
    /// Diagnoseprotokoll; ohne sie gibt es keine Projektvorlagen und kein Protokoll.</summary>
    class procedure Use(const ATeamFolder: TFunc<string>; const ALog: TProc<string>); static;
    /// <summary>Ordner der eigenen Code-Vorlagen: %APPDATA%\Atlas\Snippets.</summary>
    class function SnippetFolder: string; static;
    /// <summary>Live Templates der laufenden IDE; '' ohne Version.</summary>
    class function IdeTemplateFolder: string; static;
    /// <summary>Ordner neu lesen, wenn sie sich geändert haben; auch ohne Code-Vorlagen in der Liste
    /// (Postfix-Vorlagen #188 hängen an completion.postfixTemplates).</summary>
    class procedure Refresh; static;
    /// <summary>Zählt jedes neue Lesen; die Vervollständigung übernimmt die Listen, wenn er sich ändert.</summary>
    class function Version: Integer; static;
    /// <summary>Code-Vorlagen für Liste und Erzeugen-Menü: mitgeliefert, aus der IDE, eigene und des Projekts,
    /// ohne Postfix- und Dateivorlagen. Liest nicht neu.</summary>
    class function All: TAtlasSnippetList; static;
    /// <summary>Eigene Postfix-Vorlagen (#188) für den Server. Liest nicht neu.</summary>
    class function Postfix: TAtlasSnippetList; static;
    /// <summary>Alle Code-Vorlagen für das Erzeugen-Menü (#719), frisch gelesen; leer, wenn Code-Vorlagen aus sind
    /// (completion.snippets).</summary>
    class function Snippets: TAtlasSnippetList; static;
    /// <summary>Eigene Dateivorlagen (#759), frisch gelesen; leer, wenn Code-Vorlagen aus sind.</summary>
    class function FileSnippets: TAtlasSnippetList; static;
  end;

implementation

uses
  System.Classes,
  ToolsAPI,
  Atlas.Plugin.Completion.SnippetFormat,
  Atlas.Plugin.Completion.LiveTemplates,
  Atlas.Plugin.Projects.OptionValues,
  Atlas.Plugin.Settings.Access,
  Atlas.Text.AppData;

const
  /// <summary>Kürzester Abstand zwischen zwei Blicken in die Vorlagenordner.</summary>
  cSnippetCheckMs = 3000;

{ TAtlasIdeSnippets }

class procedure TAtlasIdeSnippets.Use(const ATeamFolder: TFunc<string>; const ALog: TProc<string>);
begin
  FTeamFolder := ATeamFolder;
  FLog := ALog;
end;

class function TAtlasIdeSnippets.SnippetFolder: string;
begin
  Result := TAppData.Roaming;
  if Result <> '' then
  begin
    Result := IncludeTrailingPathDelimiter(Result) + 'Atlas\Snippets';
  end;
end;

class function TAtlasIdeSnippets.IdeTemplateFolder: string;
var
  mServices: IOTAServices;
begin
  Result := '';
  if Supports(BorlandIDEServices, IOTAServices, mServices) then
  begin
    Result := TAtlasLiveTemplates.Folder(TAtlasProjectOptionValues.VersionOfRegistryKey(mServices.GetBaseRegistryKey));
  end;
end;

class procedure TAtlasIdeSnippets.Refresh;
var
  mFolder, mIdeFolder, mTeamFolder, mStamp: string;
  mErrors, mTeamErrors: TArray<string>;
  mOwn, mIde, mTeam: TAtlasSnippetList;
  mStats: TAtlasLiveTemplateStats;
begin
  if (FChecked <> 0) and (TThread.GetTickCount64 - FChecked < cSnippetCheckMs) then
  begin
    Exit;
  end;
  FChecked := TThread.GetTickCount64;
  mFolder := SnippetFolder;
  mIdeFolder := '';
  if TAtlasSettings.Current.ImportIdeTemplates then
  begin
    mIdeFolder := IdeTemplateFolder;
  end;
  // Vorlagen des Projekts aus der Projektdatei .atlas (#486): gelten für alle im Team, vor den eigenen.
  mTeamFolder := '';
  if Assigned(FTeamFolder) then
  begin
    mTeamFolder := FTeamFolder();
  end;
  mStamp := TAtlasSnippets.FolderStamp(mFolder) + '#' + TAtlasLiveTemplates.FolderStamp(mIdeFolder) + '#' +
    mTeamFolder + '#' + TAtlasSnippets.FolderStamp(mTeamFolder);
  if mStamp = FStamp then
  begin
    Exit;
  end;
  FStamp := mStamp;
  mOwn := TAtlasSnippets.LoadFolder(mFolder, mErrors);
  mTeam := TAtlasSnippets.LoadFolder(mTeamFolder, mTeamErrors);
  mOwn := TAtlasSnippets.Merge(mOwn, mTeam);
  // Postfix-Vorlagen (#188) bietet der Server hinter Ausdrücken an, nicht die Liste am Anweisungsanfang.
  FPostfix := TAtlasSnippets.Postfixes(mOwn);
  mOwn := TAtlasSnippets.WithoutPostfix(mOwn);
  // Dateivorlagen (#759) legen eine ganze Datei an; „Neu mit Atlas“ holt sie über FileSnippets.
  FFiles := TAtlasSnippets.FileTemplates(mOwn);
  mOwn := TAtlasSnippets.WithoutFileTemplates(mOwn);
  mIde := TAtlasLiveTemplates.LoadFolder(mIdeFolder, mStats);
  // Ohne Datei- und Ordnernamen: Das Diagnoselog nennt keine Namen (#647).
  if Assigned(FLog) then
  begin
    FLog(Format(
      'Code-Vorlagen: %d eigene, %d fehlerhafte übersprungen; ' + // german-ok: Protokollzeile
      '%d aus der IDE, %d übersprungen, %d Skripte entfallen; ' + // german-ok: Protokollzeile
      '%d aus der Projektdatei, %d fehlerhafte übersprungen', // german-ok: Protokollzeile
      [Integer(Length(mOwn)),
      Integer(Length(mErrors)), mStats.Templates, mStats.Skipped, mStats.Scripts, Integer(Length(mTeam)),
      Integer(Length(mTeamErrors))]));
  end;
  FAll := TAtlasSnippets.Merge(TAtlasSnippets.Merge(TAtlasSnippets.BuiltIn, mIde), mOwn);
  Inc(FVersion);
end;

class function TAtlasIdeSnippets.Version: Integer;
begin
  Result := FVersion;
end;

class function TAtlasIdeSnippets.All: TAtlasSnippetList;
begin
  Result := FAll;
end;

class function TAtlasIdeSnippets.Postfix: TAtlasSnippetList;
begin
  Result := FPostfix;
end;

class function TAtlasIdeSnippets.Snippets: TAtlasSnippetList;
begin
  Result := nil;
  if not TAtlasSettings.Current.Snippets then
  begin
    Exit;
  end;
  Refresh;
  Result := FAll;
end;

class function TAtlasIdeSnippets.FileSnippets: TAtlasSnippetList;
begin
  Result := nil;
  if not TAtlasSettings.Current.Snippets then
  begin
    Exit;
  end;
  Refresh;
  Result := FFiles;
end;

end.
