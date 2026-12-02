unit Atlas.IDE.Debugger.Debug.Composition.ExceptionRules;

// Logik des Bereichs ExceptionRules für das Hosting (#3093): füllt TAtlasDebugExceptionRulesLogic aus Root und legt
// sie in TAtlasDebugExceptionRulesSlot ab (Atlas.IDE.Debugger.Debug.Hosting.Logic).

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Exceptions;

/// <summary>Logik aus Root.</summary>
function ExceptionRulesLogic: TAtlasDebugExceptionRulesLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseExceptionRulesLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseExceptionRulesLogic;

implementation

uses
  System.JSON,
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Hosting.StopsLogic,
  Atlas.IDE.Debugger.Debug.ExceptionRules,
  Atlas.IDE.Debugger.Debug.IgnoreList;

function ExceptionRulesLogic: TAtlasDebugExceptionRulesLogic;
begin
  Result.SuggestPattern :=
    function(const AMessage: string): string
    begin
      Result := TAtlasExceptionRules.SuggestPattern(AMessage);
    end;
  Result.ValidPattern :=
    function(const APattern: string; ARegex: Boolean; out AError: string): Boolean
    begin
      Result := TAtlasExceptionRules.ValidPattern(APattern, ARegex, AError);
    end;
  Result.MoveRule :=
    function(var ARules: TAtlasExceptionRuleList; AIndex, ADelta: Integer): Boolean
    begin
      Result := TAtlasExceptionRules.MoveRule(ARules, AIndex, ADelta);
    end;
  Result.Combined :=
    function(const APersonal, AProject: TAtlasExceptionRuleList): TAtlasExceptionRuleList
    begin
      Result := TAtlasExceptionRules.Combined(APersonal, AProject);
    end;
  Result.FirstMatch :=
    function(const ARules: TAtlasExceptionRuleList; const AFacts: TAtlasExceptionFacts;
      AKinds: TAtlasExceptionRuleKinds): Integer
    begin
      Result := TAtlasExceptionRules.FirstMatch(ARules, AFacts, AKinds);
    end;
  Result.Kinds :=
    function(AMessages, APlaces: Boolean): TAtlasExceptionRuleKinds
    begin
      Result := TAtlasExceptionRules.Kinds(AMessages, APlaces);
    end;
  Result.NeedsAncestors :=
    function(const ARules: TAtlasExceptionRuleList; const AClass: string; AKinds: TAtlasExceptionRuleKinds): Boolean
    begin
      Result := TAtlasExceptionRules.NeedsAncestors(ARules, AClass, AKinds);
    end;
  Result.OwnRoutine :=
    function(const AFrames: TAtlasDebugFrames): string
    begin
      Result := TAtlasExceptionRules.OwnRoutine(AFrames);
    end;
  Result.OwnUnit :=
    function(const AFrames: TAtlasDebugFrames): string
    begin
      Result := TAtlasExceptionRules.OwnUnit(AFrames);
    end;
  Result.SameRules :=
    function(const ALeft, ARight: TAtlasExceptionRuleList): Boolean
    begin
      Result := TAtlasExceptionRules.SameRules(ALeft, ARight);
    end;
  Result.WithProjectRules :=
    function(const AText, ASkeleton: string; const ARules: TAtlasExceptionRuleList): string
    begin
      Result := TAtlasExceptionRules.WithProjectRules(AText, ASkeleton, ARules);
    end;
  Result.ParseRules :=
    function(AValue: TJSONValue): TAtlasExceptionRuleList
    begin
      Result := TAtlasExceptionRules.Parse(AValue);
    end;
  Result.PutRule :=
    function(var ARules: TAtlasExceptionRuleList; const ARule: TAtlasExceptionRule): Boolean
    begin
      Result := TAtlasExceptionRules.Put(ARules, ARule);
    end;
  Result.RuleHasMessage :=
    function(const ARule: TAtlasExceptionRule): Boolean
    begin
      Result := ARule.HasMessage;
    end;
  Result.RuleKey :=
    function(const ARule: TAtlasExceptionRule): string
    begin
      Result := ARule.Key;
    end;
  Result.RuleMatches :=
    function(const ARule: TAtlasExceptionRule; const AFacts: TAtlasExceptionFacts): Boolean
    begin
      Result := ARule.Matches(AFacts);
    end;
  Result.LoadIgnoreList :=
    function(const AFolder: string): TAtlasDebugIgnoreList
    begin
      Result := TAtlasDebugIgnoreList.Load(AFolder);
    end;
  Result.SaveIgnoreList :=
    function(const AFolder: string; const AList: TAtlasDebugIgnoreList): Boolean
    begin
      Result := TAtlasDebugIgnoreList.Save(AFolder, AList);
    end;
  Result.IgnoresClass :=
    function(const AList: TAtlasDebugIgnoreList; const AClass: string): Boolean
    begin
      Result := AList.IgnoresClass(AClass);
    end;
  Result.IgnoresLocation :=
    function(const AList: TAtlasDebugIgnoreList; const AProject, AClass, AFileName: string; ALine: Integer): Boolean
    begin
      Result := AList.IgnoresLocation(AProject, AClass, AFileName, ALine);
    end;
  Result.HasMessageRules :=
    function(const AList: TAtlasDebugIgnoreList; const AClass: string): Boolean
    begin
      Result := AList.HasMessageRules(AClass);
    end;
  Result.AddIgnoredClass :=
    function(var AList: TAtlasDebugIgnoreList; const AClass: string): Boolean
    begin
      Result := AList.AddClass(AClass);
    end;
  Result.RemoveIgnoredClass :=
    function(var AList: TAtlasDebugIgnoreList; const AClass: string): Boolean
    begin
      Result := AList.RemoveClass(AClass);
    end;
  Result.AddIgnoredLocation :=
    function(var AList: TAtlasDebugIgnoreList; const AProject, AClass, AFileName: string; ALine: Integer): Boolean
    begin
      Result := AList.AddLocation(AProject, AClass, AFileName, ALine);
    end;
  Result.RemoveMessageRules :=
    function(var AList: TAtlasDebugIgnoreList; const AClass: string): Integer
    begin
      Result := AList.RemoveMessageRules(AClass);
    end;
end;

procedure UseExceptionRulesLogic;
begin
  TAtlasDebugExceptionRulesSlot.Use(ExceptionRulesLogic);
end;

procedure ReleaseExceptionRulesLogic;
begin
  TAtlasDebugExceptionRulesSlot.Release;
end;

end.
