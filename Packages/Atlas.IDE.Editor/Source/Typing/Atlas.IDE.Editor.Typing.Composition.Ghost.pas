unit Atlas.IDE.Editor.Typing.Composition.Ghost;

// Teil der Composition der Tipphilfen: gelernte Vorschläge und Schattentext (#1890). Meldet beide mit dem Zugang zu
// den Anbietern aus der Liste von Base und dem Anbieter der gelernten Vorschläge an und in umgekehrter Reihenfolge ab.

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.Typing.Hosting.Ghost,
  Atlas.IDE.Base.Foundation.EditorPreview;

type
  TAtlasTypingGhostComposition = record
  public
    /// <summary>Gelernte Vorschläge und Schattentext anmelden; ABusy sperrt, AStatus ist das Statusfeld, APreview
    /// zeigt den Vorschlag.</summary>
    class procedure Install(const ABusy: TFunc<Boolean>; const AStatus: TAtlasGhostStatus;
      const APreview: IAtlasEditorPreview); static;
    /// <summary>Schattentext und gelernte Vorschläge abmelden.</summary>
    class procedure Uninstall; static;
  end;

implementation

uses
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Editor.Typing.Contract.Learned,
  Atlas.IDE.Editor.Typing.Hosting.GhostProviders,
  Atlas.IDE.Editor.Typing.Providers.Ghost,
  Atlas.IDE.Editor.Typing.Hosting.LearnedSuggestions,
  Atlas.IDE.Editor.Typing.Providers.Learned,
  Atlas.IDE.Editor.Typing.Adapters.LearnedGhost,
  Atlas.IDE.Base.Foundation.GhostSuggestions,
  Atlas.IDE.Base.Core.GhostSuggestions,
  Atlas.IDE.Foundation.Host,
  Atlas.ToolsApi.Windows.Messages;

/// <summary>Zugang zu den Anbietern des Schattentexts aus der Liste von Base; die Hosting-Units leeren ihn beim
/// Abmelden.</summary>
function GhostProviders: TAtlasGhostProviderAccess;
begin
  Result.Add :=
    procedure(const AProvider: IAtlasGhostProvider)
    begin
      TAtlasGhostProviders.Add(AProvider);
    end;
  Result.Remove :=
    procedure(const AProvider: IAtlasGhostProvider)
    begin
      TAtlasGhostProviders.Remove(AProvider);
    end;
  Result.Find :=
    function(AProvider: Pointer): IAtlasGhostProvider
    begin
      Result := TAtlasGhostProviders.Find(AProvider);
    end;
  Result.Watch :=
    procedure(const ARemoving: TAtlasGhostRemoving)
    begin
      TAtlasGhostProviders.Watch(ARemoving);
    end;
  Result.List :=
    function: TArray<IAtlasGhostProvider>
    begin
      Result := TAtlasGhostProviders.List;
    end;
  Result.AnyEnabled :=
    function: Boolean
    begin
      Result := TAtlasGhostProviders.AnyEnabled;
    end;
end;

/// <summary>Anbieter der gelernten Vorschläge (#1890) mit Sitzung und Lernzählern aus dem Hosting.</summary>
function LearnedGhostProvider: IAtlasGhostProvider;
var
  mHost: TAtlasLearnedGhostHost;
begin
  mHost.Enabled :=
    function: Boolean
    begin
      Result := TAtlasIdeLearnedSuggestions.Enabled;
    end;
  mHost.Session :=
    function: TLspSession
    begin
      Result := TAtlasIdeLearnedSuggestions.Session;
    end;
  mHost.AdjustOf :=
    function(AFromUsage: Boolean; out AAdjust: TArray<TAtlasLearnedAdjust>): Boolean
    begin
      Result := TAtlasIdeLearnedSuggestions.AdjustOf(AFromUsage, AAdjust);
    end;
  mHost.Accepted :=
    procedure(const AId: string)
    begin
      TAtlasIdeLearnedSuggestions.Accepted(AId);
    end;
  mHost.Rejected :=
    procedure(const AId: string)
    begin
      TAtlasIdeLearnedSuggestions.Rejected(AId);
    end;
  Result := TAtlasLearnedGhostProvider.Create(mHost);
end;

{ TAtlasTypingGhostComposition }

class procedure TAtlasTypingGhostComposition.Install(const ABusy: TFunc<Boolean>; const AStatus: TAtlasGhostStatus;
  const APreview: IAtlasEditorPreview);
begin
  TAtlasIdeLearnedSuggestions.Install(TAtlasIdeHost.RunningSession, TAtlasIdeMessages.Sink(), LearnedGhostProvider,
    GhostProviders, TAtlasLearnedRules.New);
  TAtlasIdeGhostSuggestions.Install(ABusy, AStatus, GhostProviders, TAtlasGhostRules.New, APreview);
end;

class procedure TAtlasTypingGhostComposition.Uninstall;
begin
  TAtlasIdeGhostSuggestions.Uninstall;
  TAtlasIdeLearnedSuggestions.Uninstall;
end;

end.
