/// <summary>Anbieter von IRuleTextChecks: Prüfung eines Dateitexts mit den Regeln, Projekten und Symbolen des
/// Hosts.</summary>
/// <remarks>
/// Anbieter von IRuleTextChecks (Rules.Contract.Api): TFileChecker.CheckText je Datei mit den Regeln,
/// Projekten und Symbolen, die der Host beim Anlegen mitgibt, wie bisher bei den Prüfungen der MCP-Werkzeuge.
/// CheckStored (get_diagnostics über das ganze Projekt, #3957) fragt zuerst den Befund-Cache des Hosts.
/// CheckOver (get_merge_risks, #3637) ersetzt dabei den Index des Projekts durch eine Kopie mit einem anderen Stand
/// und prüft auf Wunsch nur ausgewählte Regeln.
/// </remarks>
unit Rules.Providers.TextChecks;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.CodeActions.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Checks.Contract,
  Atlas.Common.Pascal.Contract,
  Rules.Contract,
  Rules.Checker,
  Rules.Contract.Api;

type
  /// <summary>Regeln, Projekt und Symbole aus dem Konstruktor von TBoundRuleProvider.</summary>
  TRuleTextChecksProvider = class(TBoundRuleProvider, IRuleTextChecks)
  private
    FStore: IFindingsStore;
    /// <summary>Lauf für den Befund-Cache: alle Regeln oder nur die, die beim Treffer neu rechnen.</summary>
    function StoreRun(const AFileName, ARelativePath, AText: string; const ASettings: TServerSettings): TFindingsRun;
  public
    /// <summary>Prüfung mit den Regeln ARules, Projekt und Symbolen je Datei wie TBoundRuleProvider und dem Befund-Cache
    /// AStore des Hosts; nil = keiner.</summary>
    constructor Create(const ARules: TArray<IRule>; const AProject: TCheckProjectFunc;
      const ASource: TPascalSourceFunc; const AStore: IFindingsStore = nil);
    /// <inheritdoc/>
    function Check(const AFileName, ARelativePath, AText: string; const ASettings: TServerSettings):
      TArray<TRuleFinding>;
    /// <inheritdoc/>
    function CheckStored(const AFileName, ARelativePath, AText: string; const ASettings: TServerSettings):
      TArray<TRuleFinding>;
    /// <inheritdoc/>
    function CheckOver(const AIndex: ISymbolIndex; const ARules: TArray<string>; const AFileName, ARelativePath,
      AText: string; const ASettings: TServerSettings): TArray<TRuleFinding>;
    /// <inheritdoc/>
    function Actions(const AFileName, ARelativePath, AText: string; const ASettings: TServerSettings;
      const ARange: TTextRange): TArray<TCodeAction>;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Common.Findings.Scopes,
  Rules.CodeActions,
  Rules.Scopes;

/// <summary>Regeln aus ARules mit einer Id in AIds; alle ohne Ids.</summary>
function RulesOf(const ARules: TArray<IRule>; const AIds: TArray<string>): TArray<IRule>;
var
  mRule: IRule;
begin
  if AIds = nil then
  begin
    Result := ARules;
    Exit;
  end;
  Result := nil;
  for mRule in ARules do
  begin
    if MatchText(mRule.Descriptor.Id, AIds) then
    begin
      Result := Result + [mRule];
    end;
  end;
end;

{ TRuleTextChecksProvider }

constructor TRuleTextChecksProvider.Create(const ARules: TArray<IRule>; const AProject: TCheckProjectFunc;
  const ASource: TPascalSourceFunc; const AStore: IFindingsStore);
begin
  inherited Create(ARules, AProject, ASource);
  FStore := AStore;
end;

function TRuleTextChecksProvider.Check(const AFileName, ARelativePath, AText: string;
  const ASettings: TServerSettings): TArray<TRuleFinding>;
var
  mScopes: TFindingScopes;
begin
  Result := TFileChecker.CheckText(FRules, ASettings, ARelativePath, AText,
    TCheckOrigin.ForFile(FProject, FSource, AFileName), mScopes);
end;

function TRuleTextChecksProvider.StoreRun(const AFileName, ARelativePath, AText: string;
  const ASettings: TServerSettings): TFindingsRun;
begin
  Result :=
    function(AHit: TFindingsCacheHit): TArray<TRuleFinding>
    var
      mReach: TRuleReach;
      mScopes: TFindingScopes;
    begin
      mReach := TRuleScopes.ReachAt(AHit);
      Result := TRuleScopes.FindingsFrom(mReach, TFileChecker.CheckText(TRuleScopes.RulesFrom(mReach, FRules), ASettings,
        ARelativePath, AText, TCheckOrigin.ForFile(FProject, FSource, AFileName), mScopes));
    end;
end;

function TRuleTextChecksProvider.CheckStored(const AFileName, ARelativePath, AText: string;
  const ASettings: TServerSettings): TArray<TRuleFinding>;
begin
  if FStore = nil then
  begin
    Result := Check(AFileName, ARelativePath, AText, ASettings);
  end
  else
  begin
    Result := FStore.Obtain(AFileName, AText, StoreRun(AFileName, ARelativePath, AText, ASettings));
  end;
end;

function TRuleTextChecksProvider.CheckOver(const AIndex: ISymbolIndex; const ARules: TArray<string>;
  const AFileName, ARelativePath, AText: string; const ASettings: TServerSettings): TArray<TRuleFinding>;
var
  mOrigin: TCheckOrigin;
  mScopes: TFindingScopes;
begin
  mOrigin := TCheckOrigin.ForFile(FProject, FSource, AFileName);
  mOrigin.Project.Services.Index := AIndex;
  mOrigin.Project.Services.EnsureUnit := nil;
  mOrigin.Project.Services.NameFacts := nil;
  mOrigin.Project.Services.Memory := nil;
  Result := TFileChecker.CheckText(RulesOf(FRules, ARules), ASettings, ARelativePath, AText, mOrigin, mScopes);
end;

function TRuleTextChecksProvider.Actions(const AFileName, ARelativePath, AText: string;
  const ASettings: TServerSettings; const ARange: TTextRange): TArray<TCodeAction>;
begin
  Result := TRuleCodeActions.ForRange(Check(AFileName, ARelativePath, AText, ASettings), AText, ARange);
end;

end.
