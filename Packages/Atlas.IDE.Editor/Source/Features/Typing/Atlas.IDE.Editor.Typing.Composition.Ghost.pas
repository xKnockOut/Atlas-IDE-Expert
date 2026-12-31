/// <summary>Teil der Composition der Tipphilfen: meldet gelernte Vorschläge und Schattentext an und ab
/// (#1890).</summary>
/// <remarks>
/// Meldet beide mit dem Zugang zu den Anbietern aus der Liste von Base (von der Shell) und dem Anbieter der gelernten
/// Vorschläge an und in umgekehrter Reihenfolge ab. Vor den gelernten Vorschlägen steht die Absicherung nach .Create
/// (#3254): Sie folgt festen Regeln und gewinnt, wenn beide etwas vorschlagen.</remarks>
unit Atlas.IDE.Editor.Typing.Composition.Ghost;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Editor.Typing.Hosting.Ghost,
  Atlas.IDE.Editor.Typing.Contract.GhostProviders,
  Atlas.IDE.Base.Foundation.GhostSuggestions,
  Atlas.IDE.Base.Foundation.EditorPreview;

type
  TAtlasTypingGhostComposition = record
  private
    class var FGuard: IAtlasGhostProvider;
    class var FProviders: TAtlasGhostProviderAccess;
  public
    /// <summary>Gelernte Vorschläge und Schattentext anmelden; ASession liefert die laufende Sitzung, AMessage schreibt
    /// in die Meldungsansicht, AProviders ist der Zugang zur Anbieterliste von Base, ABusy sperrt, AStatus ist das
    /// Statusfeld, APreview zeigt den Vorschlag.</summary>
    class procedure Install(const ASession: TFunc<TLspSession>; const AMessage: TProc<string>;
      const AProviders: TAtlasGhostProviderAccess; const ABusy: TFunc<Boolean>; const AStatus: TAtlasGhostStatus;
      const APreview: IAtlasEditorPreview); static;
    /// <summary>Schattentext und gelernte Vorschläge abmelden.</summary>
    class procedure Uninstall; static;
  end;

implementation

uses
  Atlas.Plugin.Editor.Settings,
  Atlas.IDE.Editor.Typing.Contract.Learned,
  Atlas.IDE.Editor.Typing.Contract.Suggestions,
  Atlas.IDE.Editor.Typing.Providers.Ghost,
  Atlas.IDE.Editor.Typing.Hosting.LearnedSuggestions,
  Atlas.IDE.Editor.Typing.Hosting.Suggestions.Settings,
  Atlas.IDE.Editor.Typing.Providers.Learned,
  Atlas.IDE.Editor.Typing.Providers.LearnedStore,
  Atlas.IDE.Editor.Typing.Adapters.LearnedGhost,
  Atlas.IDE.Editor.Typing.Adapters.GuardGhost;

/// <summary>Zugriff auf die wirksamen Einstellungen suggestions.*.</summary>
function Suggestions: TAtlasSuggestionsFunc;
begin
  Result :=
    function: TAtlasSuggestionsValues
    begin
      Result := TAtlasSuggestionsSettings.Current;
    end;
end;

/// <summary>Lernzähler in ihrer Datei; die Projektgruppe nennt das Hosting.</summary>
function LearnedStore: IAtlasLearnedStore;
begin
  Result := TAtlasLearnedStore.New(TAtlasLearnedStore.DefaultFileName,
    function(out AGroup: string): Boolean
    begin
      Result := TAtlasIdeLearnedSuggestions.ProjectGroup(AGroup);
    end,
    function: Boolean
    begin
      Result := TAtlasEditorSettings.Current.SuggestionsLearnFromUsage;
    end);
end;

/// <summary>Anbieter der gelernten Vorschläge (#1890) mit Sitzung und Lernzählern.</summary>
function LearnedGhostProvider(const ASession: TFunc<TLspSession>; const AStore: IAtlasLearnedStore):
  IAtlasGhostProvider;
var
  mHost: TAtlasLearnedGhostHost;
begin
  mHost.Enabled :=
    function: Boolean
    begin
      Result := TAtlasIdeLearnedSuggestions.Enabled;
    end;
  mHost.Session := ASession;
  mHost.Suggestions := Suggestions();
  mHost.Store := AStore;
  Result := TAtlasLearnedGhostProvider.Create(mHost);
end;

{ TAtlasTypingGhostComposition }

class procedure TAtlasTypingGhostComposition.Install(const ASession: TFunc<TLspSession>; const AMessage: TProc<string>;
  const AProviders: TAtlasGhostProviderAccess; const ABusy: TFunc<Boolean>; const AStatus: TAtlasGhostStatus;
  const APreview: IAtlasEditorPreview);
var
  mStore: IAtlasLearnedStore;
begin
  // Absicherung nach .Create (#3254) zuerst: Der erste Vorschlag gewinnt.
  if (FGuard = nil) and Assigned(AProviders.Add) then
  begin
    FProviders := AProviders;
    FGuard := TAtlasGuardGhostProvider.Create(ASession, Suggestions());
    FProviders.Add(FGuard);
  end;
  mStore := LearnedStore;
  TAtlasIdeLearnedSuggestions.Install(ASession, AMessage, LearnedGhostProvider(ASession, mStore), AProviders,
    TAtlasLearnedRules.New, mStore);
  TAtlasIdeGhostSuggestions.Install(ABusy, AStatus, AProviders, TAtlasGhostRules.New, APreview);
end;

class procedure TAtlasTypingGhostComposition.Uninstall;
begin
  TAtlasIdeGhostSuggestions.Uninstall;
  TAtlasIdeLearnedSuggestions.Uninstall;
  if (FGuard <> nil) and Assigned(FProviders.Remove) then
  begin
    FProviders.Remove(FGuard);
  end;
  FGuard := nil;
  FProviders := Default(TAtlasGhostProviderAccess);
end;

end.
