/// <summary>Gelernte Vorschläge in der IDE: Sitzung und Lernzähler für den Anbieter und die Liste der Muster.</summary>
/// <remarks>
/// Gelernte Vorschläge (#1890) in der IDE: Sitzung und Lernzähler für den Anbieter der Schattentext-
/// Vorschläge (Atlas.IDE.Editor.Typing.Adapters.LearnedGhost, angemeldet über den Anbieterzugang aus
/// Atlas.IDE.Editor.Typing.Hosting.GhostProviders) und der Befehl „Gelernte Vorschläge anzeigen …“. Argumente,
/// Antworten und Lernzähler rechnet IAtlasLearnedRules.
/// - Was folgt, rechnet der Server aus dem Index (atlas.server.suggestNext);
///   das Plugin schickt den Puffer, die Schwellen suggestions.minCount und
///   suggestions.minShare und die Zuschläge aus den Lernzählern.
/// - Lernzähler (IAtlasLearnedUsage) je Projektgruppe in
///   %LOCALAPPDATA%\Atlas\learned-suggestions.json, gelesen beim Start und
///   geschrieben nach jeder Änderung (TAtlasDataFile). Ohne
///   suggestions.learnFromUsage zählt Atlas nicht, abgeschaltete Muster bleiben
///   aus.
/// - Die Liste holt atlas.server.learnedPatterns im Hintergrund und zeigt sie
///   modal (Atlas.IDE.Editor.Typing.Hosting.LearnedList).
/// Nur im Hauptthread, außer der Arbeit des Anbieters.</remarks>
unit Atlas.IDE.Editor.Typing.Hosting.LearnedSuggestions;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Lsp.BackgroundRequest,
  Atlas.IDE.Editor.Typing.Hosting.GhostProviders,
  Atlas.IDE.Editor.Typing.Contract.Learned,
  Atlas.IDE.Base.Foundation.GhostSuggestions;

type
  TAtlasIdeLearnedSuggestions = class
  private class var
    FSessionOf: TFunc<TLspSession>;
    FMessage: TProc<string>;
    FRules: IAtlasLearnedRules;
    FUsage: IAtlasLearnedUsage;
    FProvider: IAtlasGhostProvider;
    FProviders: TAtlasGhostProviderAccess;
    FListRequest: TAtlasBackgroundRequest;
    /// <summary>Datei nicht lesbar: nicht überschreiben.</summary>
    FKept: Boolean;
    /// <summary>Datei der Lernzähler unter %LOCALAPPDATA%\Atlas.</summary>
    class function UsageFile: string; static;
    /// <summary>Lernzähler lesen; ohne gültige Datei leer, eine nicht schreibbare Datei bleibt unangetastet.</summary>
    class procedure Load; static;
    /// <summary>Geänderte Lernzähler schreiben, wenn die Datei geschrieben werden darf.</summary>
    class procedure Save; static;
    /// <summary>Liste „Gelernte Vorschläge“ mit APatterns und den Lernzählern zeigen.</summary>
    class procedure ShowList(const APatterns: TArray<TAtlasLearnedPattern>); static;
  public
    /// <summary>Meldet den Anbieter AProvider (von der Composition) über AProviders an. ASessionOf liefert die
    /// laufende Sitzung oder nil; AMessage meldet, wenn die Liste nicht verfügbar ist; ARules rechnet Argumente,
    /// Antworten und Lernzähler.</summary>
    class procedure Install(const ASessionOf: TFunc<TLspSession>; const AMessage: TProc<string>;
      const AProvider: IAtlasGhostProvider; const AProviders: TAtlasGhostProviderAccess;
      const ARules: IAtlasLearnedRules); static;
    /// <summary>Meldet den Anbieter ab und gibt Anfrage, Lernzähler und Regeln frei.</summary>
    class procedure Uninstall; static;
    /// <summary>Laufende Sitzung oder nil.</summary>
    class function Session: TLspSession; static;
    /// <summary>Atlas an und suggestions.learned an?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Setzt die Projektgruppe und liefert die Zuschläge der Lernzähler; False vor Install.</summary>
    class function AdjustOf(AFromUsage: Boolean; out AAdjust: TArray<TAtlasLearnedAdjust>): Boolean; static;
    /// <summary>Projektgruppe für die Lernzähler setzen (Pfad der .groupproj, sonst des Projekts).</summary>
    class procedure UpdateGroup; static;
    /// <summary>Befehl „Gelernte Vorschläge anzeigen …“.</summary>
    class procedure ShowPatterns; static;
    /// <summary>Übernahme von AId zählen und speichern, wenn aus der Nutzung gelernt wird.</summary>
    class procedure Accepted(const AId: string); static;
    /// <summary>Verwerfen von AId zählen und speichern, wenn aus der Nutzung gelernt wird.</summary>
    class procedure Rejected(const AId: string); static;
  end;

implementation

uses
  System.IOUtils,
  System.JSON,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Files.DataFile,
  Atlas.Plugin.Lsp.Uris,
  Atlas.Plugin.Editor.Settings,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Editor.Typing.Hosting.LearnedList,
  Atlas.IDE.Editor.Typing.Hosting.Settings,
  Atlas.Text.AppData;

const
  cUsageFile = 'learned-suggestions.json';
  cUsageKind = 'Gelernte Vorschläge'; // german-ok Protokoll

{ TAtlasIdeLearnedSuggestions }

class function TAtlasIdeLearnedSuggestions.UsageFile: string;
begin
  Result := TPath.Combine(TPath.Combine(TAppData.Local, 'Atlas'), cUsageFile);
end;

class procedure TAtlasIdeLearnedSuggestions.Load;
var
  mLoad: TAtlasDataLoad;
begin
  mLoad := TAtlasDataFile.Load(UsageFile, cUsageKind,
    function(const AText: string): Boolean
    begin
      Result := FUsage.FromJson(AText);
    end);
  FKept := not TAtlasDataFile.Writable(mLoad);
  if mLoad <> TAtlasDataLoad.Loaded then
  begin
    FUsage.Clear;
  end;
  FUsage.MarkSaved;
end;

class procedure TAtlasIdeLearnedSuggestions.Save;
begin
  if (FUsage = nil) or FKept or not FUsage.Changed then
  begin
    Exit;
  end;
  try
    TAtlasDataFile.Write(UsageFile, FUsage.ToJson);
    FUsage.MarkSaved;
  except
    on E: Exception do
      TAtlasDataFile.ReportNotWritten(cUsageKind, E);
  end;
end;

class procedure TAtlasIdeLearnedSuggestions.Install(const ASessionOf: TFunc<TLspSession>;
  const AMessage: TProc<string>; const AProvider: IAtlasGhostProvider; const AProviders: TAtlasGhostProviderAccess;
  const ARules: IAtlasLearnedRules);
begin
  FSessionOf := ASessionOf;
  FMessage := AMessage;
  FRules := ARules;
  FProviders := AProviders;
  if (FUsage = nil) and (FRules <> nil) then
  begin
    FUsage := FRules.NewUsage;
    Load;
  end;
  if FListRequest = nil then
  begin
    FListRequest := TAtlasBackgroundRequest.Create(TAtlasFeature.LearnedSuggestions);
  end;
  if (FProvider = nil) and (AProvider <> nil) and Assigned(FProviders.Add) then
  begin
    FProvider := AProvider;
    FProviders.Add(FProvider);
  end;
end;

class procedure TAtlasIdeLearnedSuggestions.Uninstall;
begin
  if (FProvider <> nil) and Assigned(FProviders.Remove) then
  begin
    FProviders.Remove(FProvider);
  end;
  FProvider := nil;
  FProviders := Default(TAtlasGhostProviderAccess);
  FreeAndNil(FListRequest);
  FUsage := nil;
  FRules := nil;
  FSessionOf := nil;
  FMessage := nil;
end;

class function TAtlasIdeLearnedSuggestions.Session: TLspSession;
begin
  Result := TLspSession.From(FSessionOf);
end;

class function TAtlasIdeLearnedSuggestions.Enabled: Boolean;
begin
  Result := TAtlasEditorSettings.Current.Enabled and TAtlasTypingSettings.Current.SuggestionsLearned;
end;

class function TAtlasIdeLearnedSuggestions.AdjustOf(AFromUsage: Boolean;
  out AAdjust: TArray<TAtlasLearnedAdjust>): Boolean;
begin
  AAdjust := nil;
  Result := FUsage <> nil;
  if Result then
  begin
    UpdateGroup;
    AAdjust := FUsage.AdjustList(AFromUsage);
  end;
end;

class procedure TAtlasIdeLearnedSuggestions.UpdateGroup;
var
  mServices: IOTAModuleServices;
  mGroup: IOTAProjectGroup;
  mProject: IOTAProject;
begin
  if (FUsage = nil) or not Supports(BorlandIDEServices, IOTAModuleServices, mServices) then
  begin
    Exit;
  end;
  mGroup := mServices.MainProjectGroup;
  if mGroup <> nil then
  begin
    FUsage.SetGroup(mGroup.FileName);
    Exit;
  end;
  mProject := GetActiveProject;
  if mProject <> nil then
  begin
    FUsage.SetGroup(mProject.FileName);
  end
  else
  begin
    FUsage.SetGroup('');
  end;
end;

class procedure TAtlasIdeLearnedSuggestions.ShowPatterns;
var
  mSession: TLspSession;
  mArguments: string;
  mPatterns: TArray<TAtlasLearnedPattern>;
  mProject: IOTAProject;
  mRules: IAtlasLearnedRules;
begin
  mSession := Session;
  if (mSession = nil) or not mSession.Initialized or (FListRequest = nil) or FListRequest.Busy or
    (FRules = nil) then
  begin
    if Assigned(FMessage) then
    begin
      FMessage(TAtlasLearnedTexts.Text(TAtlasLearnedText.NoServer));
    end;
    Exit;
  end;
  UpdateGroup;
  mProject := GetActiveProject;
  mArguments := '[]';
  if mProject <> nil then
  begin
    mArguments := FRules.ListArguments(TLspUris.FromPath(mProject.FileName));
  end;
  mPatterns := nil;
  mRules := FRules;
  FListRequest.Start(
    procedure
    var
      mValue: TJSONValue;
    begin
      mValue := mSession.RunCommand(cAtlasLearnedListCommand, mArguments, cAtlasLearnedListTimeoutMs);
      try
        mPatterns := mRules.ReadList(mValue);
      finally
        mValue.Free;
      end;
    end,
    procedure(AOk: Boolean; const AError: string)
    begin
      if AOk then
      begin
        ShowList(mPatterns);
      end
      else if Assigned(FMessage) then
      begin
        FMessage(TAtlasLearnedTexts.Text(TAtlasLearnedText.NoServer));
      end;
    end);
end;

class procedure TAtlasIdeLearnedSuggestions.Accepted(const AId: string);
begin
  if (FUsage <> nil) and TAtlasEditorSettings.Current.SuggestionsLearnFromUsage then
  begin
    UpdateGroup;
    FUsage.Accepted(AId);
    Save;
  end;
end;

class procedure TAtlasIdeLearnedSuggestions.Rejected(const AId: string);
begin
  if (FUsage <> nil) and TAtlasEditorSettings.Current.SuggestionsLearnFromUsage then
  begin
    UpdateGroup;
    FUsage.Rejected(AId);
    Save;
  end;
end;

/// <summary>Zeile der Liste für APattern mit den Lernzählern aus AUsage.</summary>
function ListItemOf(const AUsage: IAtlasLearnedUsage; const APattern: TAtlasLearnedPattern): TAtlasLearnedListItem;
begin
  Result.Pattern := APattern;
  Result.On_ := not AUsage.IsOff(APattern.Id);
  AUsage.Counts(APattern.Id, Result.Accepted, Result.Rejected);
end;

class procedure TAtlasIdeLearnedSuggestions.ShowList(const APatterns: TArray<TAtlasLearnedPattern>);
var
  mItems: TArray<TAtlasLearnedListItem>;
  mPattern: TAtlasLearnedPattern;
  mEvents: TAtlasLearnedListEvents;
  mList: TArray<TAtlasLearnedPattern>;
begin
  if FUsage = nil then
  begin
    Exit;
  end;
  mItems := nil;
  for mPattern in APatterns do
  begin
    mItems := mItems + [ListItemOf(FUsage, mPattern)];
  end;
  mList := APatterns;
  mEvents.Toggle :=
    procedure(AIndex: Integer; AOn: Boolean)
    begin
      FUsage.SetOff(mList[AIndex].Id, not AOn);
      Save;
    end;
  mEvents.Forget :=
    function(AIndex: Integer): TAtlasLearnedListItem
    begin
      FUsage.Forget(mList[AIndex].Id);
      Save;
      Result := ListItemOf(FUsage, mList[AIndex]);
    end;
  mEvents.GoTo_ :=
    procedure(AIndex: Integer)
    begin
      TAtlasIdeNavigation.GoToLocation(mList[AIndex].Evidence[0].FileName, mList[AIndex].Evidence[0].Line, 0);
    end;
  TAtlasLearnedList.Execute(mItems, mEvents);
end;

end.
