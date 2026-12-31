/// <summary>Gelernte Vorschläge (#1890) in der IDE: An- und Abmelden des Anbieters, die Projektgruppe und die Liste der
/// Muster.</summary>
/// <remarks>
/// Den Vorschlag selbst liefert Atlas.IDE.Editor.Typing.Adapters.LearnedGhost, die Lernzähler führt
/// IAtlasLearnedStore. Der Befehl „Gelernte Vorschläge anzeigen …“ holt atlas.server.learnedPatterns im Hintergrund und
/// zeigt sie modal (Atlas.IDE.Editor.Typing.Hosting.LearnedList). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Typing.Hosting.LearnedSuggestions;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Lsp.BackgroundRequest,
  Atlas.IDE.Editor.Typing.Contract.GhostProviders,
  Atlas.IDE.Editor.Typing.Contract.Learned,
  Atlas.IDE.Base.Foundation.GhostSuggestions;

type
  TAtlasIdeLearnedSuggestions = class
  private class var
    FSessionOf: TFunc<TLspSession>;
    FMessage: TProc<string>;
    FRules: IAtlasLearnedRules;
    FStore: IAtlasLearnedStore;
    FProvider: IAtlasGhostProvider;
    FProviders: TAtlasGhostProviderAccess;
    FListRequest: TAtlasBackgroundRequest;
    /// <summary>Liste „Gelernte Vorschläge“ mit APatterns und den Lernzählern zeigen.</summary>
    class procedure ShowList(const APatterns: TArray<TAtlasLearnedPattern>); static;
  public
    /// <summary>Meldet den Anbieter AProvider (von der Composition) über AProviders an. ASessionOf liefert die
    /// laufende Sitzung oder nil; AMessage meldet, wenn die Liste nicht verfügbar ist; ARules rechnet Argumente und
    /// Antworten der Liste, AStore führt die Lernzähler.</summary>
    class procedure Install(const ASessionOf: TFunc<TLspSession>; const AMessage: TProc<string>;
      const AProvider: IAtlasGhostProvider; const AProviders: TAtlasGhostProviderAccess;
      const ARules: IAtlasLearnedRules; const AStore: IAtlasLearnedStore); static;
    /// <summary>Meldet den Anbieter ab und gibt Anfrage, Lernzähler und Regeln frei.</summary>
    class procedure Uninstall; static;
    /// <summary>Atlas an und suggestions.learned an?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Projektgruppe für die Lernzähler: Pfad der .groupproj, sonst des Projekts, '' ohne; False, wenn die IDE
    /// ihre Dienste nicht bereitstellt.</summary>
    class function ProjectGroup(out AGroup: string): Boolean; static;
    /// <summary>Befehl „Gelernte Vorschläge anzeigen …“.</summary>
    class procedure ShowPatterns; static;
  end;

implementation

uses
  System.JSON,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.Uris,
  Atlas.Plugin.Editor.Settings,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Editor.Typing.Hosting.LearnedList,
  Atlas.IDE.Editor.Typing.Hosting.Settings,
  Atlas.IDE.Editor.Typing.Hosting.Texts;

{ TAtlasIdeLearnedSuggestions }

class procedure TAtlasIdeLearnedSuggestions.Install(const ASessionOf: TFunc<TLspSession>;
  const AMessage: TProc<string>; const AProvider: IAtlasGhostProvider; const AProviders: TAtlasGhostProviderAccess;
  const ARules: IAtlasLearnedRules; const AStore: IAtlasLearnedStore);
begin
  FSessionOf := ASessionOf;
  FMessage := AMessage;
  FRules := ARules;
  FProviders := AProviders;
  // Der angemeldete Anbieter zählt in derselben Ablage, darum bleibt die erste.
  if FStore = nil then
  begin
    FStore := AStore;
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
  FStore := nil;
  FRules := nil;
  FSessionOf := nil;
  FMessage := nil;
end;

class function TAtlasIdeLearnedSuggestions.Enabled: Boolean;
begin
  Result := TAtlasEditorSettings.Current.Enabled and TAtlasTypingSettings.Current.SuggestionsLearned;
end;

class function TAtlasIdeLearnedSuggestions.ProjectGroup(out AGroup: string): Boolean;
var
  mServices: IOTAModuleServices;
  mGroup: IOTAProjectGroup;
  mProject: IOTAProject;
begin
  AGroup := '';
  Result := Supports(BorlandIDEServices, IOTAModuleServices, mServices);
  if not Result then
  begin
    Exit;
  end;
  mGroup := mServices.MainProjectGroup;
  if mGroup <> nil then
  begin
    AGroup := mGroup.FileName;
    Exit;
  end;
  mProject := GetActiveProject;
  if mProject <> nil then
  begin
    AGroup := mProject.FileName;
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
  mSession := TLspSession.From(FSessionOf);
  if (mSession = nil) or not mSession.Initialized or (FListRequest = nil) or FListRequest.Busy or
    (FRules = nil) or (FStore = nil) then
  begin
    if Assigned(FMessage) then
    begin
      FMessage(TAtlasLearnedTexts.Text(TAtlasLearnedText.NoServer));
    end;
    Exit;
  end;
  FStore.UpdateGroup;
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

/// <summary>Zeile der Liste für APattern mit den Lernzählern aus AStore.</summary>
function ListItemOf(const AStore: IAtlasLearnedStore; const APattern: TAtlasLearnedPattern): TAtlasLearnedListItem;
begin
  Result.Pattern := APattern;
  Result.On_ := not AStore.IsOff(APattern.Id);
  AStore.Counts(APattern.Id, Result.Accepted, Result.Rejected);
end;

class procedure TAtlasIdeLearnedSuggestions.ShowList(const APatterns: TArray<TAtlasLearnedPattern>);
var
  mItems: TArray<TAtlasLearnedListItem>;
  mPattern: TAtlasLearnedPattern;
  mEvents: TAtlasLearnedListEvents;
  mList: TArray<TAtlasLearnedPattern>;
begin
  if FStore = nil then
  begin
    Exit;
  end;
  mItems := nil;
  for mPattern in APatterns do
  begin
    mItems := mItems + [ListItemOf(FStore, mPattern)];
  end;
  mList := APatterns;
  mEvents.Toggle :=
    procedure(AIndex: Integer; AOn: Boolean)
    begin
      FStore.SetOff(mList[AIndex].Id, not AOn);
    end;
  mEvents.Forget :=
    function(AIndex: Integer): TAtlasLearnedListItem
    begin
      FStore.Forget(mList[AIndex].Id);
      Result := ListItemOf(FStore, mList[AIndex]);
    end;
  mEvents.GoTo_ :=
    procedure(AIndex: Integer)
    begin
      TAtlasIdeNavigation.GoToLocation(mList[AIndex].Evidence[0].FileName, mList[AIndex].Evidence[0].Line, 0);
    end;
  TAtlasLearnedList.Execute(mItems, mEvents);
end;

end.
