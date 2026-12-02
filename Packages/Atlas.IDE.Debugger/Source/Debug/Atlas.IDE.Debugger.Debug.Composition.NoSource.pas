unit Atlas.IDE.Debugger.Debug.Composition.NoSource;

// Logik des Bereichs NoSource für das Hosting (#3093): füllt TAtlasDebugNoSourceLogic aus Root und legt sie in
// TAtlasDebugNoSourceSlot ab (Atlas.IDE.Debugger.Debug.Hosting.Logic).

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.NoSource;

/// <summary>Logik aus Root.</summary>
function NoSourceLogic: TAtlasDebugNoSourceLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseNoSourceLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseNoSourceLogic;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Hosting.StopsLogic,
  Atlas.IDE.Debugger.Debug.NoSource,
  Atlas.IDE.Debugger.Debug.NoSourceFlow;

function NoSourceLogic: TAtlasDebugNoSourceLogic;
begin
  Result.ParsePlace :=
    function(const AHeader: string): TAtlasNoSourcePlace
    begin
      Result := TAtlasNoSourcePlace.Parse(AHeader);
    end;
  Result.Decide :=
    function(const AFacts: TAtlasNoSourceFacts): TAtlasNoSourceReason
    begin
      Result := TAtlasNoSource.Decide(AFacts);
    end;
  Result.WaysFor :=
    function(AReason: TAtlasNoSourceReason; AHasOwnFrame, ADebugConfiguration: Boolean): TAtlasNoSourceWays
    begin
      Result := TAtlasNoSource.Ways(AReason, AHasOwnFrame, ADebugConfiguration);
    end;
  Result.DebugInfoOff :=
    function(const ASource: string): Boolean
    begin
      Result := TAtlasNoSource.DebugInfoOff(ASource);
    end;
  Result.Locate :=
    procedure(const APlace: TAtlasNoSourcePlace; const AFolders: TArray<string>; const AExists: TFunc<string, Boolean>;
      var AFacts: TAtlasNoSourceFacts)
    begin
      TAtlasNoSource.Locate(APlace, AFolders, AExists, AFacts);
    end;
  Result.IsUnder :=
    function(const AFileName: string; const AFolders: TArray<string>): Boolean
    begin
      Result := TAtlasNoSource.IsUnder(AFileName, AFolders);
    end;
  Result.AddIgnored :=
    function(const AList, AUnit: string): string
    begin
      Result := TAtlasNoSource.AddIgnored(AList, AUnit);
    end;
  Result.Watches :=
    function(AEnabled, AReturning, APaused, AJustMyCode: Boolean): Boolean
    begin
      Result := TAtlasNoSourceFlow.Watches(AEnabled, AReturning, APaused, AJustMyCode);
    end;
  Result.HasOwnFrame :=
    function(const AFrames: TAtlasDebugFrames): Boolean
    begin
      Result := TAtlasNoSourceFlow.HasOwnFrame(AFrames);
    end;
  Result.KeepsReturning :=
    function(const AFrames: TAtlasDebugFrames; AReturns, AMax: Integer): Boolean
    begin
      Result := TAtlasNoSourceFlow.KeepsReturning(AFrames, AReturns, AMax);
    end;
  Result.Ignored :=
    function(const AFacts: TAtlasNoSourceFacts; const AIgnored: string): Boolean
    begin
      Result := TAtlasNoSourceFlow.Ignored(AFacts, AIgnored);
    end;
  Result.IgnoreName :=
    function(const AFacts: TAtlasNoSourceFacts): string
    begin
      Result := TAtlasNoSourceFlow.IgnoreName(AFacts);
    end;
  Result.SourceName :=
    function(const AFacts: TAtlasNoSourceFacts): string
    begin
      Result := TAtlasNoSourceFlow.SourceName(AFacts);
    end;
  Result.OrUnknown :=
    function(const AValue, AUnknown: string): string
    begin
      Result := TAtlasNoSourceFlow.OrUnknown(AValue, AUnknown);
    end;
end;

procedure UseNoSourceLogic;
begin
  TAtlasDebugNoSourceSlot.Use(NoSourceLogic);
end;

procedure ReleaseNoSourceLogic;
begin
  TAtlasDebugNoSourceSlot.Release;
end;

end.
