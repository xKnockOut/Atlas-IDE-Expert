/// <summary>Anbieter von IRuleWorkspaceExample: Vorschlag einer Regel aus einer Stelle im Code.</summary>
/// <remarks>
/// Anbieter von IRuleWorkspaceExample (Rules.Contract.Api): Was an einer Stelle im Code taugt für eine Regel? Das
/// Symbol löst forbidden-symbol selbst auf (TForbiddenSymbolRule.Suggest), also trägt der Vorschlag den Namen so, wie
/// die Regel ihn vergleicht; steht die Stelle in einer uses-Klausel, ist es die Unit (forbidden-uses). Umfeld und
/// Text je Datei wie bei der Prüfung im Editor (TRuleContextProvider, offene Dokumente vor der Platte) (#2609).
/// </remarks>
unit Rules.Providers.RuleExample;

interface

uses
  Atlas.Common.Documents.Contract,
  Rules.Contract.CheckContext,
  Rules.Contract.Api;

type
  TRuleExampleProvider = class(TInterfacedObject, IRuleWorkspaceExample)
  private
    FContexts: TRuleContextProvider;
    FRead: TDocumentReadText;
  public
    /// <summary>AContexts gibt das Umfeld je Datei (URI), ARead den Text (Editor vor Platte).</summary>
    constructor Create(const AContexts: TRuleContextProvider; const ARead: TDocumentReadText);
    /// <inheritdoc/>
    function Suggest(const AFileName: string; ALine, ACharacter: Integer;
      out ASuggestion: TRuleExampleSuggestion): Boolean;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Pascal.UsesClauses,
  Rules.Internals.Builtin.ForbiddenSymbols,
  Rules.Internals.CheckContext;

/// <summary>Der Eintrag der uses-Klausel (nicht contains oder requires) an APosition; False ohne.</summary>
function UsedUnitAt(ATree: TSyntaxTree; const APosition: TTextPosition; out AName: string): Boolean;
var
  mReference: TUsesReference;
begin
  for mReference in TPascalUses.References(ATree.Tokens) do
  begin
    if (mReference.List = TUsesListKind.UsesList) and mReference.Range.Encloses(APosition) then
    begin
      AName := mReference.Name;
      Exit(True);
    end;
  end;
  AName := '';
  Result := False;
end;

{ TRuleExampleProvider }

constructor TRuleExampleProvider.Create(const AContexts: TRuleContextProvider; const ARead: TDocumentReadText);
begin
  inherited Create;
  FContexts := AContexts;
  FRead := ARead;
end;

function TRuleExampleProvider.Suggest(const AFileName: string; ALine, ACharacter: Integer;
  out ASuggestion: TRuleExampleSuggestion): Boolean;
var
  mText, mUsed: string;
  mContext: TRuleCheckContext;
  mTree: TSyntaxTree;
  mPosition: TTextPosition;
  mSymbol: TForbiddenSuggestion;
begin
  ASuggestion := Default(TRuleExampleSuggestion);
  Result := False;
  if not (Assigned(FRead) and FRead(AFileName, mText) and
    TRuleContexts.Lookup(FContexts, TDocumentUris.FromPath(AFileName), mContext)) then
  begin
    Exit;
  end;
  mPosition := TTextPosition.Create(ALine, ACharacter);
  mTree := TSyntaxTreeCache.ParseFile(AFileName, mText, mContext.Services.SourceOf);
  try
    if UsedUnitAt(mTree, mPosition, mUsed) then
    begin
      ASuggestion.Kind := TRuleExampleKind.UsedUnit;
      ASuggestion.Name := mUsed;
      ASuggestion.Written := mUsed;
      ASuggestion.Overloads := 1;
    end
    else if TForbiddenSymbolRule.Suggest(mContext.RuleContext(mText, mTree), mPosition, mSymbol) then
    begin
      ASuggestion.Kind := TRuleExampleKind.Symbol;
      ASuggestion.Name := mSymbol.Name;
      ASuggestion.Written := mSymbol.Written;
      ASuggestion.SymbolKind := mSymbol.KindName;
      ASuggestion.FirstArgument := mSymbol.FirstArgument;
      ASuggestion.Overloads := mSymbol.Overloads;
      ASuggestion.DeclaringUnit := mSymbol.DeclaringUnit;
    end;
    Result := ASuggestion.Kind <> TRuleExampleKind.None;
  finally
    mTree.Free;
  end;
end;

end.
