unit Rules.IndexDependency;

// Regeln, die bei einer fehlenden Unit aus uses schweigen oder nur teilweise prüfen (#2993). Jede Regel meldet es über
// IRuleIndexDependency (Rules.Contract); get_index_coverage und --index-coverage nennen sie als Folge der Lücken im
// Index (Atlas.Common.Index.Coverage).

interface

uses
  Atlas.Common.Index.Coverage,
  Rules.Contract;

type
  TRuleIndexDependencies = class
  public
    /// <summary>Die Regeln aus ARules mit IRuleIndexDependency, in ihrer Reihenfolge; Partial: prüft nur teilweise.
    /// </summary>
    class function Collect(const ARules: TArray<IRule>): TArray<TIndexDependentRule>; static;
  end;

implementation

uses
  System.SysUtils;

{ TRuleIndexDependencies }

class function TRuleIndexDependencies.Collect(const ARules: TArray<IRule>): TArray<TIndexDependentRule>;
var
  mRule: IRule;
  mDependency: IRuleIndexDependency;
begin
  Result := nil;
  for mRule in ARules do
  begin
    if Supports(mRule, IRuleIndexDependency, mDependency) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := TIndexDependentRule.Make(mRule.Descriptor.Id,
        mDependency.IndexDependency = TRuleIndexDependency.Partial);
    end;
  end;
end;

end.
