/// <summary>Logik des Stopps ohne Quelltext für das Hosting: setzt die Logik aus der Root und nimmt sie beim Abmelden
/// zurück.</summary>
/// <remarks>
/// Logik des Bereichs NoSource für das Hosting (#3093): füllt TAtlasDebugNoSourceLogic aus Root und legt sie in
/// TAtlasDebugNoSourceSlot ab (Atlas.IDE.Debugger.Debug.Hosting.Logic).</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.NoSource;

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
  Atlas.IDE.Debugger.Debug.Internals.NoSource,
  Atlas.IDE.Debugger.Debug.Internals.NoSourceFlow;

procedure FillNoSourceLogicPart1(var ALogic: TAtlasDebugNoSourceLogic);
begin
  ALogic.ParsePlace :=
    function(const AHeader: string): TAtlasNoSourcePlace
    begin
      Result := TAtlasNoSourcePlace.Parse(AHeader);
    end;
  ALogic.Decide :=
    function(const AFacts: TAtlasNoSourceFacts): TAtlasNoSourceReason
    begin
      Result := TAtlasNoSource.Decide(AFacts);
    end;
  ALogic.WaysFor :=
    function(AReason: TAtlasNoSourceReason; AHasOwnFrame, ADebugConfiguration: Boolean): TAtlasNoSourceWays
    begin
      Result := TAtlasNoSource.Ways(AReason, AHasOwnFrame, ADebugConfiguration);
    end;
  ALogic.DebugInfoOff :=
    function(const ASource: string): Boolean
    begin
      Result := TAtlasNoSource.DebugInfoOff(ASource);
    end;
  ALogic.Locate :=
    procedure(const APlace: TAtlasNoSourcePlace; const AFolders: TArray<string>; const AExists: TFunc<string, Boolean>;
      var AFacts: TAtlasNoSourceFacts)
    begin
      TAtlasNoSource.Locate(APlace, AFolders, AExists, AFacts);
    end;
  ALogic.IsUnder :=
    function(const AFileName: string; const AFolders: TArray<string>): Boolean
    begin
      Result := TAtlasNoSource.IsUnder(AFileName, AFolders);
    end;
  ALogic.AddIgnored :=
    function(const AList, AUnit: string): string
    begin
      Result := TAtlasNoSource.AddIgnored(AList, AUnit);
    end;
  ALogic.Watches :=
    function(AEnabled, AReturning, APaused, AJustMyCode: Boolean): Boolean
    begin
      Result := TAtlasNoSourceFlow.Watches(AEnabled, AReturning, APaused, AJustMyCode);
    end;
end;

procedure FillNoSourceLogicPart2(var ALogic: TAtlasDebugNoSourceLogic);
begin
  ALogic.HasOwnFrame :=
    function(const AFrames: TAtlasDebugFrames): Boolean
    begin
      Result := TAtlasNoSourceFlow.HasOwnFrame(AFrames);
    end;
  ALogic.KeepsReturning :=
    function(const AFrames: TAtlasDebugFrames; AReturns, AMax: Integer): Boolean
    begin
      Result := TAtlasNoSourceFlow.KeepsReturning(AFrames, AReturns, AMax);
    end;
  ALogic.Ignored :=
    function(const AFacts: TAtlasNoSourceFacts; const AIgnored: string): Boolean
    begin
      Result := TAtlasNoSourceFlow.Ignored(AFacts, AIgnored);
    end;
  ALogic.IgnoreName :=
    function(const AFacts: TAtlasNoSourceFacts): string
    begin
      Result := TAtlasNoSourceFlow.IgnoreName(AFacts);
    end;
  ALogic.SourceName :=
    function(const AFacts: TAtlasNoSourceFacts): string
    begin
      Result := TAtlasNoSourceFlow.SourceName(AFacts);
    end;
  ALogic.OrUnknown :=
    function(const AValue, AUnknown: string): string
    begin
      Result := TAtlasNoSourceFlow.OrUnknown(AValue, AUnknown);
    end;
end;

function NoSourceLogic: TAtlasDebugNoSourceLogic;
begin
  Result := Default(TAtlasDebugNoSourceLogic);
  FillNoSourceLogicPart1(Result);
  FillNoSourceLogicPart2(Result);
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
