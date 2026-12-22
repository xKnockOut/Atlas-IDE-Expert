unit Atlas.Tests.RuleGapSample;

// Testhilfe zu den Regellücken (#3933): ein Regelkatalog mit einer Zuordnung und der Befund dazu. Der Compilercode
// E2010 gehört zur Regel type-mismatch, alle anderen haben keine.

interface

uses
  Atlas.Common.Compiler.Explain,
  Atlas.Common.Compiler.RuleGapScan;

type
  TRuleGapSample = record
  public const
    cRule = 'type-mismatch';
  public
    /// <summary>Regelkatalog. Als Funktion, die eine Closure liefert: Free Pascal bricht ab, wenn eine Methode aus
    /// einer anderen Unit als Referenz geht.</summary>
    class function Rules: TCompilerExplainRules; static;
    /// <summary>Prüfung von AFileName mit einem Befund der Regel type-mismatch in Zeile 2.</summary>
    class function Mismatch(const AFileName: string): TRuleGapCheck; static;
  end;

implementation

{ TRuleGapSample }

class function TRuleGapSample.Rules: TCompilerExplainRules;
begin
  Result :=
    function(const ACode: string): TArray<string>
    begin
      Result := nil;
      if ACode = 'E2010' then
      begin
        Result := TArray<string>.Create(cRule);
      end;
    end;
end;

class function TRuleGapSample.Mismatch(const AFileName: string): TRuleGapCheck;
begin
  Result := Default(TRuleGapCheck);
  SetLength(Result.Findings, 1);
  Result.Findings[0].FileName := AFileName;
  Result.Findings[0].Line := 2;
  Result.Findings[0].RuleId := cRule;
end;

end.
