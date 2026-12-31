/// <summary>Logik der Exception-Regeln für das Hosting, umgesetzt mit den Internals des Features (#3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.ExceptionRules;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Exceptions,
  Atlas.IDE.Debugger.Debug.Contract.CallStack;

type
  /// <summary>Setzt IAtlasDebugExceptionRulesLogic um.</summary>
  TAtlasDebugExceptionRulesLogic = class(TInterfacedObject, IAtlasDebugExceptionRulesLogic)
  public
    /// <inheritdoc/>
    function NewRuleBook(const AHost: IAtlasExceptionRuleHost): IAtlasExceptionRuleBook;
    /// <inheritdoc/>
    function SuggestPattern(const AMessage: string): string;
    /// <inheritdoc/>
    function ValidPattern(const APattern: string; ARegex: Boolean; out AError: string): Boolean;
    /// <inheritdoc/>
    function MoveRule(var ARules: TAtlasExceptionRuleList; AIndex, ADelta: Integer): Boolean;
    /// <inheritdoc/>
    function OwnRoutine(const AFrames: TAtlasDebugFrames): string;
    /// <inheritdoc/>
    function OwnUnit(const AFrames: TAtlasDebugFrames): string;
    /// <inheritdoc/>
    function SameRules(const ALeft, ARight: TAtlasExceptionRuleList): Boolean;
    /// <inheritdoc/>
    function RuleHasMessage(const ARule: TAtlasExceptionRule): Boolean;
    /// <inheritdoc/>
    function RuleKey(const ARule: TAtlasExceptionRule): string;
    /// <inheritdoc/>
    function RuleMatches(const ARule: TAtlasExceptionRule; const AFacts: TAtlasExceptionFacts): Boolean;
    /// <inheritdoc/>
    function LoadIgnoreList(const AFolder: string): TAtlasDebugIgnoreList;
    /// <inheritdoc/>
    function SaveIgnoreList(const AFolder: string; const AList: TAtlasDebugIgnoreList): Boolean;
    /// <inheritdoc/>
    function IgnoresClass(const AList: TAtlasDebugIgnoreList; const AClass: string): Boolean;
    /// <inheritdoc/>
    function IgnoresLocation(const AList: TAtlasDebugIgnoreList; const AProject, AClass, AFileName: string;
      ALine: Integer): Boolean;
    /// <inheritdoc/>
    function HasMessageRules(const AList: TAtlasDebugIgnoreList; const AClass: string): Boolean;
    /// <inheritdoc/>
    function AddIgnoredClass(var AList: TAtlasDebugIgnoreList; const AClass: string): Boolean;
    /// <inheritdoc/>
    function RemoveIgnoredClass(var AList: TAtlasDebugIgnoreList; const AClass: string): Boolean;
    /// <inheritdoc/>
    function AddIgnoredLocation(var AList: TAtlasDebugIgnoreList; const AProject, AClass, AFileName: string;
      ALine: Integer): Boolean;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Internals.ExceptionRuleBook,
  Atlas.IDE.Debugger.Debug.Internals.ExceptionRules,
  Atlas.IDE.Debugger.Debug.Internals.IgnoreList;

{ TAtlasDebugExceptionRulesLogic }

function TAtlasDebugExceptionRulesLogic.NewRuleBook(const AHost: IAtlasExceptionRuleHost): IAtlasExceptionRuleBook;
begin
  Result := TAtlasExceptionRuleBook.Create(AHost);
end;

function TAtlasDebugExceptionRulesLogic.SuggestPattern(const AMessage: string): string;
begin
  Result := TAtlasExceptionRules.SuggestPattern(AMessage);
end;

function TAtlasDebugExceptionRulesLogic.ValidPattern(const APattern: string; ARegex: Boolean;
  out AError: string): Boolean;
begin
  Result := TAtlasExceptionRules.ValidPattern(APattern, ARegex, AError);
end;

function TAtlasDebugExceptionRulesLogic.MoveRule(var ARules: TAtlasExceptionRuleList; AIndex, ADelta: Integer): Boolean;
begin
  Result := TAtlasExceptionRules.MoveRule(ARules, AIndex, ADelta);
end;

function TAtlasDebugExceptionRulesLogic.OwnRoutine(const AFrames: TAtlasDebugFrames): string;
begin
  Result := TAtlasExceptionRules.OwnRoutine(AFrames);
end;

function TAtlasDebugExceptionRulesLogic.OwnUnit(const AFrames: TAtlasDebugFrames): string;
begin
  Result := TAtlasExceptionRules.OwnUnit(AFrames);
end;

function TAtlasDebugExceptionRulesLogic.SameRules(const ALeft, ARight: TAtlasExceptionRuleList): Boolean;
begin
  Result := TAtlasExceptionRules.SameRules(ALeft, ARight);
end;

function TAtlasDebugExceptionRulesLogic.RuleHasMessage(const ARule: TAtlasExceptionRule): Boolean;
begin
  Result := ARule.HasMessage;
end;

function TAtlasDebugExceptionRulesLogic.RuleKey(const ARule: TAtlasExceptionRule): string;
begin
  Result := ARule.Key;
end;

function TAtlasDebugExceptionRulesLogic.RuleMatches(const ARule: TAtlasExceptionRule;
  const AFacts: TAtlasExceptionFacts): Boolean;
begin
  Result := ARule.Matches(AFacts);
end;

function TAtlasDebugExceptionRulesLogic.LoadIgnoreList(const AFolder: string): TAtlasDebugIgnoreList;
begin
  Result := TAtlasDebugIgnoreList.Load(AFolder);
end;

function TAtlasDebugExceptionRulesLogic.SaveIgnoreList(const AFolder: string;
  const AList: TAtlasDebugIgnoreList): Boolean;
begin
  Result := TAtlasDebugIgnoreList.Save(AFolder, AList);
end;

function TAtlasDebugExceptionRulesLogic.IgnoresClass(const AList: TAtlasDebugIgnoreList; const AClass: string): Boolean;
begin
  Result := AList.IgnoresClass(AClass);
end;

function TAtlasDebugExceptionRulesLogic.IgnoresLocation(const AList: TAtlasDebugIgnoreList;
  const AProject, AClass, AFileName: string; ALine: Integer): Boolean;
begin
  Result := AList.IgnoresLocation(AProject, AClass, AFileName, ALine);
end;

function TAtlasDebugExceptionRulesLogic.HasMessageRules(const AList: TAtlasDebugIgnoreList;
  const AClass: string): Boolean;
begin
  Result := AList.HasMessageRules(AClass);
end;

function TAtlasDebugExceptionRulesLogic.AddIgnoredClass(var AList: TAtlasDebugIgnoreList;
  const AClass: string): Boolean;
begin
  Result := AList.AddClass(AClass);
end;

function TAtlasDebugExceptionRulesLogic.RemoveIgnoredClass(var AList: TAtlasDebugIgnoreList;
  const AClass: string): Boolean;
begin
  Result := AList.RemoveClass(AClass);
end;

function TAtlasDebugExceptionRulesLogic.AddIgnoredLocation(var AList: TAtlasDebugIgnoreList;
  const AProject, AClass, AFileName: string; ALine: Integer): Boolean;
begin
  Result := AList.AddLocation(AProject, AClass, AFileName, ALine);
end;

end.
