unit Atlas.Tests.RuleGapSample;

// Testhilfe zu den Regellücken (#3933): ein Regelkatalog mit einer Zuordnung und der Befund dazu. Der Compilercode
// E2010 gehört zur Regel type-mismatch, alle anderen haben keine.

interface

uses
  Atlas.Common.Compiler.Explain,
  Atlas.Common.Compiler.RuleGaps;

type
  TRuleGapSample = record
  public
    /// <summary>Regelkatalog. Als Funktion, die eine Closure liefert: Free Pascal bricht ab, wenn eine Methode aus
    /// einer anderen Unit als Referenz geht.</summary>
    class function Rules: TCompilerExplainRules; static;
    /// <summary>Befund der Regel type-mismatch in Zeile 2 von AFileName.</summary>
    class function Mismatch(const AFileName: string): TArray<TRuleGapFinding>; static;
  end;

implementation

const
  cRule = 'type-mismatch';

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

class function TRuleGapSample.Mismatch(const AFileName: string): TArray<TRuleGapFinding>;
begin
  Result := nil;
  SetLength(Result, 1);
  Result[0].FileName := AFileName;
  Result[0].Line := 2;
  Result[0].RuleId := cRule;
end;

end.
