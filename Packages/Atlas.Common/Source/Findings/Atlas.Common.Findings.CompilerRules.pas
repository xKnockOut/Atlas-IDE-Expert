/// <summary>Prüfregeln zu Compilermeldungen aus einem Regelkatalog.</summary>
/// <remarks>
/// Verbindet den Katalog (TFindingRuleInfo.CompilerCodes) mit TCompilerExplainer; gemeinsam für den Server und das
/// MCP-Werkzeug explain_compiler_message (#2621).</remarks>
unit Atlas.Common.Findings.CompilerRules;

interface

uses
  Atlas.Common.Compiler.Explain,
  Atlas.Common.Findings.Contract;

type
  /// <summary>Alle Regeln des Katalogs in der Sprache ALanguage ("de" oder "en").</summary>
  TFindingRuleInfosFunc = reference to function(const ALanguage: string): TArray<TFindingRuleInfo>;

  /// <summary>Sucht Prüfregeln über ihre Compilermeldungen.</summary>
  TFindingCompilerRules = record
  public
    /// <summary>Kennungen der Regeln aus ACatalog, die eine Meldung unter "compilerCodes" führen; nil ohne
    /// ACatalog.</summary>
    class function RulesOf(const ACatalog: TFindingRuleInfosFunc): TCompilerExplainRules; static;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Common.Localization.Texts;

{ TFindingCompilerRules }

class function TFindingCompilerRules.RulesOf(const ACatalog: TFindingRuleInfosFunc): TCompilerExplainRules;
var
  mCatalog: TFindingRuleInfosFunc;
begin
  Result := nil;
  if not Assigned(ACatalog) then
  begin
    Exit;
  end;
  mCatalog := ACatalog;
  Result :=
    function(const ACode: string): TArray<string>
    var
      mRule: TFindingRuleInfo;
    begin
      Result := nil;
      for mRule in mCatalog(TAtlasLocale.Code(TTextLanguage.English)) do
      begin
        if IndexText(ACode, mRule.CompilerCodes) >= 0 then
        begin
          Result := Result + [mRule.Id];
        end;
      end;
    end;
end;

end.
