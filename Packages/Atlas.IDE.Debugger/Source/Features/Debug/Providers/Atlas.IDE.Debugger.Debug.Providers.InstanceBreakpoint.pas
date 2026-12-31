/// <summary>Logik der Haltepunkte je Objekt für das Hosting: setzt die Logik aus der Root und nimmt sie beim Abmelden
/// zurück.</summary>
/// <remarks>
/// Logik der Haltepunkte je Objekt für das Hosting (#3093): füllt TAtlasInstanceBreakpointLogic aus
/// Atlas.IDE.Debugger.Debug.Contract.InstanceBreakpoint mit der Root
/// (Atlas.IDE.Debugger.Debug.Internals.InstanceBreakpoint) und legt sie in Atlas.IDE.Debugger.Debug.Hosting.Logic ab.</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.InstanceBreakpoint;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.InstanceBreakpoint;

/// <summary>Logik aus Root.</summary>
function InstanceBreakpointLogic: TAtlasInstanceBreakpointLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseInstanceBreakpointLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseInstanceBreakpointLogic;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Contract.Evaluate,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic,
  Atlas.IDE.Debugger.Debug.Internals.InstanceBreakpoint;

function InstanceBreakpointLogic: TAtlasInstanceBreakpointLogic;
begin
  Result.TryParseAddress :=
    function(const AValue: string; out AAddress: UInt64): Boolean
    begin
      Result := TAtlasInstanceBreakpoint.TryParseAddress(AValue, AAddress);
    end;
  Result.AddressText :=
    function(AValue: UInt64): string
    begin
      Result := TAtlasInstanceBreakpoint.AddressText(AValue);
    end;
  Result.FieldCondition :=
    function(const AFirst, ASecond: string): string
    begin
      Result := TAtlasInstanceBreakpoint.FieldCondition(AFirst, ASecond);
    end;
  Result.Combine :=
    function(const AFirst, ASecond: string): string
    begin
      Result := TAtlasInstanceBreakpoint.Combine(AFirst, ASecond);
    end;
  Result.RestrictToObject :=
    function(const AExisting: string; AAddress: UInt64; AStyle: TAtlasInstanceStyle): string
    begin
      Result := TAtlasInstanceBreakpoint.RestrictToObject(AExisting, AAddress, AStyle);
    end;
  Result.HasAddressCondition :=
    function(AValue: string): Boolean
    begin
      Result := TAtlasInstanceBreakpoint.HasAddressCondition(AValue);
    end;
  Result.Addresses :=
    function(AValue: string): TArray<UInt64>
    begin
      Result := TAtlasInstanceBreakpoint.Addresses(AValue);
    end;
  Result.WithoutAddress :=
    function(AValue: string): string
    begin
      Result := TAtlasInstanceBreakpoint.WithoutAddress(AValue);
    end;
  Result.ReplaceAddress :=
    function(const AFirst, ASecond: string): string
    begin
      Result := TAtlasInstanceBreakpoint.ReplaceAddress(AFirst, ASecond);
    end;
  Result.RoutineHasSelf :=
    function(const ALines: TArray<string>; ALine: Integer): Boolean
    begin
      Result := TAtlasInstanceBreakpoint.RoutineHasSelf(ALines, ALine);
    end;
  Result.FieldChoices :=
    function(AValue: string): TAtlasEvalParts
    begin
      Result := TAtlasInstanceBreakpoint.FieldChoices(AValue);
    end;
end;

procedure UseInstanceBreakpointLogic;
begin
  TAtlasDebugInstanceBreakpointSlot.Use(InstanceBreakpointLogic);
end;

procedure ReleaseInstanceBreakpointLogic;
begin
  TAtlasDebugInstanceBreakpointSlot.Release;
end;

end.
