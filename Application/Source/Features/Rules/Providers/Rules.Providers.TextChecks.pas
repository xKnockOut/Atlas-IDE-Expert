/// <summary>Anbieter von IRuleTextChecks: Prüfung eines Dateitexts mit den Regeln, Projekten und Symbolen des
/// Hosts.</summary>
/// <remarks>
/// Anbieter von IRuleTextChecks (Rules.Contract.Api): TFileChecker.CheckText je Datei mit den Regeln,
/// Projekten und Symbolen, die der Host beim Anlegen mitgibt, wie bisher bei den Prüfungen der MCP-Werkzeuge.
/// CheckStored (get_diagnostics über das ganze Projekt, #3957) fragt zuerst den Befund-Cache des Hosts.
/// CheckOver (get_merge_risks, #3637) ersetzt dabei den Index des Projekts durch eine Kopie mit einem anderen Stand
/// und prüft auf Wunsch nur ausgewählte Regeln. Ohne Auswahl bleiben die Regeln weg, die in den Rümpfen anderer Units
/// lesen (Reichweite Bodies, Rules.Internals.Scopes): Deren Texte kämen vom gespeicherten Stand, unused-public-member hielte ein
/// Mitglied für ungenutzt, das erst der andere Stand einer Unit verwendet.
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
  Rules.Internals.BoundProvider,
  Rules.Internals.Checker,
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
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Findings.Contract.Scopes,
  Atlas.Common.Pascal.StringLiterals,
  Rules.Internals.CodeActions,
  Rules.Internals.Scopes;

/// <summary>Läuft die Regel AId über einem fremden Index? Mit AIds nur die genannten, ohne alle, die nicht in den
/// Rümpfen anderer Units lesen.</summary>
function RunsOver(const AId: string; const AIds: TArray<string>): Boolean;
begin
  if AIds = nil then
  begin
    Result := TRuleScopes.ReachOf(AId) <> TRuleReach.Bodies;
  end
  else
  begin
    Result := MatchText(AId, AIds);
  end;
end;

/// <summary>Regeln aus ARules für die Auswahl AIds (RunsOver).</summary>
function RulesOf(const ARules: TArray<IRule>; const AIds: TArray<string>): TArray<IRule>;
var
  mRule: IRule;
begin
  Result := nil;
  for mRule in ARules do
  begin
    if RunsOver(mRule.Descriptor.Id, AIds) then
    begin
      Result := Result + [mRule];
    end;
  end;
end;

/// <summary>Kennt AIndex die Unit AUnitName, auch ohne einen der Namespaces ANamespaces geschrieben (Neu für
/// Firma.Neu)?</summary>
function Knows(const AIndex: ISymbolIndex; const ANamespaces: TArray<string>; const AUnitName: string): Boolean;
var
  mUnit: TUnitIndex;
  mNamespace: string;
begin
  Result := AIndex.FindUnit(AUnitName, mUnit);
  for mNamespace in ANamespaces do
  begin
    Result := Result or AIndex.FindUnit(mNamespace + '.' + AUnitName, mUnit);
  end;
end;

/// <summary>Kennt AIndex die Unit AUnitName, ASaved (der Index des Projekts, auch nil) aber nicht?</summary>
function OnlyIn(const AIndex, ASaved: ISymbolIndex; const ANamespaces: TArray<string>; const AUnitName: string):
  Boolean;
begin
  Result := Knows(AIndex, ANamespaces, AUnitName) and
    ((ASaved = nil) or not Knows(ASaved, ANamespaces, AUnitName));
end;

/// <summary>AFindings ohne nicht gefundene Units in uses, die es nur in AIndex gibt: Die Unit-Suche des Projekts sieht
/// die Platte, dort fehlt eine Unit, die erst der andere Stand anlegt.</summary>
function WithoutNewUnits(const AFindings: TArray<TRuleFinding>; const AIndex, ASaved: ISymbolIndex;
  const ANamespaces: TArray<string>; const AText: string): TArray<TRuleFinding>;
const
  cRule = 'uses-unit-not-found';
var
  mFinding: TRuleFinding;
begin
  Result := nil;
  for mFinding in AFindings do
  begin
    if not SameText(mFinding.RuleId, cRule) or
      not OnlyIn(AIndex, ASaved, ANamespaces, TStringLiterals.TextOf(AText, mFinding.Range)) then
    begin
      Result := Result + [mFinding];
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
  mSaved: ISymbolIndex;
  mScopes: TFindingScopes;
begin
  mOrigin := TCheckOrigin.ForFile(FProject, FSource, AFileName);
  mSaved := mOrigin.Project.Services.Index;
  mOrigin.Project.Services.Index := AIndex;
  mOrigin.Project.Services.EnsureUnit := nil;
  mOrigin.Project.Services.NameFacts := nil;
  mOrigin.Project.Services.Memory := nil;
  mOrigin.Project.Services.Queries := nil;
  Result := WithoutNewUnits(TFileChecker.CheckText(RulesOf(FRules, ARules), ASettings, ARelativePath, AText, mOrigin,
    mScopes), AIndex, mSaved, mOrigin.Project.Services.Namespaces, AText);
end;

function TRuleTextChecksProvider.Actions(const AFileName, ARelativePath, AText: string;
  const ASettings: TServerSettings; const ARange: TTextRange): TArray<TCodeAction>;
begin
  Result := TRuleCodeActions.ForRange(Check(AFileName, ARelativePath, AText, ASettings), AText, ARange);
end;

end.
