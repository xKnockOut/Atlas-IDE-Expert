/// <summary>Logik der Datenhaltepunkte für das Hosting: setzt die Logik aus der Root und nimmt sie beim Abmelden
/// zurück.</summary>
/// <remarks>
/// Logik der Datenhaltepunkte für das Hosting (#3093): füllt TAtlasDataBreakpointLogic aus
/// Atlas.IDE.Debugger.Debug.Contract.DataBreakpoint mit der Root
/// (Atlas.IDE.Debugger.Debug.Internals.DataBreakpoint) und legt sie in Atlas.IDE.Debugger.Debug.Hosting.Logic ab.</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.DataBreakpoint;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.DataBreakpoint;

/// <summary>Logik aus Root.</summary>
function DataBreakpointLogic: TAtlasDataBreakpointLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseDataBreakpointLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseDataBreakpointLogic;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic,
  Atlas.IDE.Debugger.Debug.Internals.DataBreakpoint;

function DataBreakpointLogic: TAtlasDataBreakpointLogic;
begin
  Result.ExpressionAt :=
    function(const ALine: string; ACharacter: Integer): string
    begin
      Result := TAtlasDataBreakpoint.ExpressionAt(ALine, ACharacter);
    end;
  Result.AddressExpression :=
    function(AValue: string): string
    begin
      Result := TAtlasDataBreakpoint.AddressExpression(AValue);
    end;
  Result.SizeExpression :=
    function(AValue: string): string
    begin
      Result := TAtlasDataBreakpoint.SizeExpression(AValue);
    end;
  Result.TextExpression :=
    function(AValue: UInt64): string
    begin
      Result := TAtlasDataBreakpoint.TextExpression(AValue);
    end;
  Result.TryParseSize :=
    function(const AValue: string; out ASize: Integer): Boolean
    begin
      Result := TAtlasDataBreakpoint.TryParseSize(AValue, ASize);
    end;
  Result.MaxLength :=
    function(AValue: Integer): Integer
    begin
      Result := TAtlasDataBreakpoint.MaxLength(AValue);
    end;
  Result.Plan :=
    function(AAddress: UInt64; ASize, AMaxLength: Integer): TAtlasDataWatchPlan
    begin
      Result := TAtlasDataBreakpoint.Plan(AAddress, ASize, AMaxLength);
    end;
  Result.FreeSlots :=
    function(AValue: Integer): Integer
    begin
      Result := TAtlasDataBreakpoint.FreeSlots(AValue);
    end;
  Result.KindOf :=
    function(const AValue: string; const ABytes: TBytes; APartial: Boolean): TAtlasDataValueKind
    begin
      Result := TAtlasDataBreakpoint.KindOf(AValue, ABytes, APartial);
    end;
  Result.ValueText :=
    function(AKind: TAtlasDataValueKind; const ABytes: TBytes): string
    begin
      Result := TAtlasDataBreakpoint.ValueText(AKind, ABytes);
    end;
  Result.Changed :=
    function(const AOld, ANew: TBytes): Boolean
    begin
      Result := TAtlasDataBreakpoint.Changed(AOld, ANew);
    end;
end;

procedure UseDataBreakpointLogic;
begin
  TAtlasDebugDataBreakpointSlot.Use(DataBreakpointLogic);
end;

procedure ReleaseDataBreakpointLogic;
begin
  TAtlasDebugDataBreakpointSlot.Release;
end;

end.
