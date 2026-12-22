/// <summary>Anbieter von IRuleTextChecks: Prüfung eines Dateitexts mit den Regeln, Projekten und Symbolen des
/// Hosts.</summary>
/// <remarks>
/// Anbieter von IRuleTextChecks (Rules.Contract.Api): TFileChecker.CheckText je Datei mit den Regeln,
/// Projekten und Symbolen, die der Host beim Anlegen mitgibt, wie bisher bei den Prüfungen der MCP-Werkzeuge.
/// CheckOver (get_merge_risks, #3637) ersetzt dabei den Index des Projekts durch eine Kopie mit einem anderen Stand.
/// </remarks>
unit Rules.Providers.TextChecks;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.CodeActions.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Index.Contract,
  Rules.Checker,
  Rules.Contract.Api;

type
  /// <summary>Regeln, Projekt und Symbole aus dem Konstruktor von TBoundRuleProvider.</summary>
  TRuleTextChecksProvider = class(TBoundRuleProvider, IRuleTextChecks)
  public
    /// <inheritdoc/>
    function Check(const AFileName, ARelativePath, AText: string; const ASettings: TServerSettings):
      TArray<TRuleFinding>;
    /// <inheritdoc/>
    function CheckOver(const AIndex: ISymbolIndex; const AFileName, ARelativePath, AText: string;
      const ASettings: TServerSettings): TArray<TRuleFinding>;
    /// <inheritdoc/>
    function Actions(const AFileName, ARelativePath, AText: string; const ASettings: TServerSettings;
      const ARange: TTextRange): TArray<TCodeAction>;
  end;

implementation

uses
  Atlas.Common.Findings.Scopes,
  Rules.CodeActions;

{ TRuleTextChecksProvider }

function TRuleTextChecksProvider.Check(const AFileName, ARelativePath, AText: string;
  const ASettings: TServerSettings): TArray<TRuleFinding>;
var
  mScopes: TFindingScopes;
begin
  Result := TFileChecker.CheckText(FRules, ASettings, ARelativePath, AText,
    TCheckOrigin.ForFile(FProject, FSource, AFileName), mScopes);
end;

function TRuleTextChecksProvider.CheckOver(const AIndex: ISymbolIndex; const AFileName, ARelativePath,
  AText: string; const ASettings: TServerSettings): TArray<TRuleFinding>;
var
  mOrigin: TCheckOrigin;
  mScopes: TFindingScopes;
begin
  mOrigin := TCheckOrigin.ForFile(FProject, FSource, AFileName);
  mOrigin.Project.Services.Index := AIndex;
  mOrigin.Project.Services.EnsureUnit := nil;
  mOrigin.Project.Services.NameFacts := nil;
  mOrigin.Project.Services.Memory := nil;
  Result := TFileChecker.CheckText(FRules, ASettings, ARelativePath, AText, mOrigin, mScopes);
end;

function TRuleTextChecksProvider.Actions(const AFileName, ARelativePath, AText: string;
  const ASettings: TServerSettings; const ARange: TTextRange): TArray<TCodeAction>;
begin
  Result := TRuleCodeActions.ForRange(Check(AFileName, ARelativePath, AText, ASettings), AText, ARange);
end;

end.
