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
  Atlas.IDE.Editor.Typing.Hosting.EnterWatch,
  Atlas.IDE.Editor.Typing.Hosting.Ghost,
  Atlas.IDE.Editor.Typing.Hosting.LearnedSuggestions,
  Atlas.IDE.Editor.Typing.Contract.GhostProviders,
  Atlas.IDE.Base.Foundation.GhostSuggestions,
  Atlas.IDE.Base.Foundation.EditorPreview;

type
  /// <summary>Dienste für gelernte Vorschläge und Schattentext.</summary>
  TAtlasTypingGhostHost = record
    /// <summary>Laufende Sitzung des Servers.</summary>
    Session: TFunc<TLspSession>;
    /// <summary>Zeile in die Meldungsansicht.</summary>
    Message: TProc<string>;
    /// <summary>Zugang zur Anbieterliste von Base.</summary>
    Providers: TAtlasGhostProviderAccess;
    /// <summary>Tippen gesperrt?</summary>
    Busy: TFunc<Boolean>;
    /// <summary>Statusfeld des Schattentexts.</summary>
    Status: TAtlasGhostStatus;
    /// <summary>Zeigt den Vorschlag im Editor.</summary>
    Preview: IAtlasEditorPreview;
  end;

  /// <summary>Besitzer der gelernten Vorschläge und des Schattentexts.</summary>
  TAtlasTypingGhostComposition = record
  private class var
    FGuard: IAtlasGhostProvider;
    FProviders: TAtlasGhostProviderAccess;
    FLearned: TAtlasIdeLearnedSuggestions;
    FGhost: TAtlasIdeGhostSuggestions;
  public
    /// <summary>Gelernte Vorschläge und Schattentext anlegen, schon laufende vorher freigeben; AEnterWatch meldet
    /// Enter und lebt länger.</summary>
    class procedure Install(AEnterWatch: TAtlasEnterWatch; const AHost: TAtlasTypingGhostHost); static;
    /// <summary>Schattentext und gelernte Vorschläge freigeben.</summary>
    class procedure Uninstall; static;
    /// <summary>Gelernte Vorschläge; nil ohne Install.</summary>
    class property Learned: TAtlasIdeLearnedSuggestions read FLearned;
    /// <summary>Schattentext; nil ohne Install.</summary>
    class property Ghost: TAtlasIdeGhostSuggestions read FGhost;
  end;

implementation

uses
  Atlas.Plugin.Editor.Settings,
  Atlas.IDE.Editor.Typing.Contract.Learned,
  Atlas.IDE.Editor.Typing.Contract.Suggestions,
  Atlas.IDE.Editor.Typing.Providers.Ghost,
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

class procedure TAtlasTypingGhostComposition.Install(AEnterWatch: TAtlasEnterWatch; const AHost: TAtlasTypingGhostHost);
var
  mStore: IAtlasLearnedStore;
begin
  Uninstall;
  // Absicherung nach .Create (#3254) zuerst: Der erste Vorschlag gewinnt.
  if Assigned(AHost.Providers.Add) then
  begin
    FProviders := AHost.Providers;
    FGuard := TAtlasGuardGhostProvider.Create(AHost.Session, Suggestions());
    FProviders.Add(FGuard);
  end;
  mStore := LearnedStore;
  FLearned := TAtlasIdeLearnedSuggestions.Create(AHost.Session, AHost.Message,
    LearnedGhostProvider(AHost.Session, mStore), AHost.Providers, TAtlasLearnedRules.New, mStore);
  FGhost := TAtlasIdeGhostSuggestions.Create(AEnterWatch, AHost.Busy, AHost.Status, AHost.Providers,
    TAtlasGhostRules.New, AHost.Preview);
end;

class procedure TAtlasTypingGhostComposition.Uninstall;
begin
  FreeAndNil(FGhost);
  FreeAndNil(FLearned);
  if (FGuard <> nil) and Assigned(FProviders.Remove) then
  begin
    FProviders.Remove(FGuard);
  end;
  FGuard := nil;
  FProviders := Default(TAtlasGhostProviderAccess);
end;

end.
