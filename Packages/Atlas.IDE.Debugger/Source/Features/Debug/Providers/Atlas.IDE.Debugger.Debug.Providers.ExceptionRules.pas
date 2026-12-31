/// <summary>Logik der Exception-Regeln für das Hosting: setzt die Logik aus der Root und nimmt sie beim Abmelden
/// zurück.</summary>
/// <remarks>
/// Logik des Bereichs ExceptionRules für das Hosting (#3093): füllt TAtlasDebugExceptionRulesLogic aus Root und legt
/// sie in TAtlasDebugExceptionRulesSlot ab (Atlas.IDE.Debugger.Debug.Hosting.Logic).</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.ExceptionRules;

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
  Atlas.IDE.Debugger.Debug.Internals.ExceptionRules,
  Atlas.IDE.Debugger.Debug.Internals.IgnoreList;

procedure FillExceptionRulesLogicPart1(var ALogic: TAtlasDebugExceptionRulesLogic);
begin
  ALogic.SuggestPattern :=
    function(const AMessage: string): string
    begin
      Result := TAtlasExceptionRules.SuggestPattern(AMessage);
    end;
  ALogic.ValidPattern :=
    function(const APattern: string; ARegex: Boolean; out AError: string): Boolean
    begin
      Result := TAtlasExceptionRules.ValidPattern(APattern, ARegex, AError);
    end;
  ALogic.MoveRule :=
    function(var ARules: TAtlasExceptionRuleList; AIndex, ADelta: Integer): Boolean
    begin
      Result := TAtlasExceptionRules.MoveRule(ARules, AIndex, ADelta);
    end;
  ALogic.Combined :=
    function(const APersonal, AProject: TAtlasExceptionRuleList): TAtlasExceptionRuleList
    begin
      Result := TAtlasExceptionRules.Combined(APersonal, AProject);
    end;
  ALogic.FirstMatch :=
    function(const ARules: TAtlasExceptionRuleList; const AFacts: TAtlasExceptionFacts;
      AKinds: TAtlasExceptionRuleKinds): Integer
    begin
      Result := TAtlasExceptionRules.FirstMatch(ARules, AFacts, AKinds);
    end;
  ALogic.Kinds :=
    function(AMessages, APlaces: Boolean): TAtlasExceptionRuleKinds
    begin
      Result := TAtlasExceptionRules.Kinds(AMessages, APlaces);
    end;
  ALogic.NeedsAncestors :=
    function(const ARules: TAtlasExceptionRuleList; const AClass: string; AKinds: TAtlasExceptionRuleKinds): Boolean
    begin
      Result := TAtlasExceptionRules.NeedsAncestors(ARules, AClass, AKinds);
    end;
  ALogic.OwnRoutine :=
    function(const AFrames: TAtlasDebugFrames): string
    begin
      Result := TAtlasExceptionRules.OwnRoutine(AFrames);
    end;
end;

procedure FillExceptionRulesLogicPart2(var ALogic: TAtlasDebugExceptionRulesLogic);
begin
  ALogic.OwnUnit :=
    function(const AFrames: TAtlasDebugFrames): string
    begin
      Result := TAtlasExceptionRules.OwnUnit(AFrames);
    end;
  ALogic.SameRules :=
    function(const ALeft, ARight: TAtlasExceptionRuleList): Boolean
    begin
      Result := TAtlasExceptionRules.SameRules(ALeft, ARight);
    end;
  ALogic.WithProjectRules :=
    function(const AText, ASkeleton: string; const ARules: TAtlasExceptionRuleList): string
    begin
      Result := TAtlasExceptionRules.WithProjectRules(AText, ASkeleton, ARules);
    end;
  ALogic.ParseRules :=
    function(AValue: TJSONValue): TAtlasExceptionRuleList
    begin
      Result := TAtlasExceptionRules.Parse(AValue);
    end;
  ALogic.PutRule :=
    function(var ARules: TAtlasExceptionRuleList; const ARule: TAtlasExceptionRule): Boolean
    begin
      Result := TAtlasExceptionRules.Put(ARules, ARule);
    end;
  ALogic.RuleHasMessage :=
    function(const ARule: TAtlasExceptionRule): Boolean
    begin
      Result := ARule.HasMessage;
    end;
  ALogic.RuleKey :=
    function(const ARule: TAtlasExceptionRule): string
    begin
      Result := ARule.Key;
    end;
  ALogic.RuleMatches :=
    function(const ARule: TAtlasExceptionRule; const AFacts: TAtlasExceptionFacts): Boolean
    begin
      Result := ARule.Matches(AFacts);
    end;
  ALogic.LoadIgnoreList :=
    function(const AFolder: string): TAtlasDebugIgnoreList
    begin
      Result := TAtlasDebugIgnoreList.Load(AFolder);
    end;
end;

procedure FillExceptionRulesLogicPart3(var ALogic: TAtlasDebugExceptionRulesLogic);
begin
  ALogic.SaveIgnoreList :=
    function(const AFolder: string; const AList: TAtlasDebugIgnoreList): Boolean
    begin
      Result := TAtlasDebugIgnoreList.Save(AFolder, AList);
    end;
  ALogic.IgnoresClass :=
    function(const AList: TAtlasDebugIgnoreList; const AClass: string): Boolean
    begin
      Result := AList.IgnoresClass(AClass);
    end;
  ALogic.IgnoresLocation :=
    function(const AList: TAtlasDebugIgnoreList; const AProject, AClass, AFileName: string; ALine: Integer): Boolean
    begin
      Result := AList.IgnoresLocation(AProject, AClass, AFileName, ALine);
    end;
  ALogic.HasMessageRules :=
    function(const AList: TAtlasDebugIgnoreList; const AClass: string): Boolean
    begin
      Result := AList.HasMessageRules(AClass);
    end;
  ALogic.AddIgnoredClass :=
    function(var AList: TAtlasDebugIgnoreList; const AClass: string): Boolean
    begin
      Result := AList.AddClass(AClass);
    end;
  ALogic.RemoveIgnoredClass :=
    function(var AList: TAtlasDebugIgnoreList; const AClass: string): Boolean
    begin
      Result := AList.RemoveClass(AClass);
    end;
  ALogic.AddIgnoredLocation :=
    function(var AList: TAtlasDebugIgnoreList; const AProject, AClass, AFileName: string; ALine: Integer): Boolean
    begin
      Result := AList.AddLocation(AProject, AClass, AFileName, ALine);
    end;
  ALogic.RemoveMessageRules :=
    function(var AList: TAtlasDebugIgnoreList; const AClass: string): Integer
    begin
      Result := AList.RemoveMessageRules(AClass);
    end;
end;

function ExceptionRulesLogic: TAtlasDebugExceptionRulesLogic;
begin
  Result := Default(TAtlasDebugExceptionRulesLogic);
  FillExceptionRulesLogicPart1(Result);
  FillExceptionRulesLogicPart2(Result);
  FillExceptionRulesLogicPart3(Result);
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
