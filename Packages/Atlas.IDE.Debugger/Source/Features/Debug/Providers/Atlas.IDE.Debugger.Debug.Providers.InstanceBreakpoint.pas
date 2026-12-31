/// <summary>Logik der Haltepunkte je Objekt für das Hosting, umgesetzt mit den Internals des Features
/// (#3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.InstanceBreakpoint;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.InstanceBreakpoint,
  Atlas.IDE.Debugger.Debug.Contract.Evaluate;

type
  /// <summary>Setzt IAtlasInstanceBreakpointLogic um.</summary>
  TAtlasInstanceBreakpointLogic = class(TInterfacedObject, IAtlasInstanceBreakpointLogic)
  public
    /// <inheritdoc/>
    function TryParseAddress(const AValue: string; out AAddress: UInt64): Boolean;
    /// <inheritdoc/>
    function AddressText(AValue: UInt64): string;
    /// <inheritdoc/>
    function FieldCondition(const AFirst, ASecond: string): string;
    /// <inheritdoc/>
    function Combine(const AFirst, ASecond: string): string;
    /// <inheritdoc/>
    function RestrictToObject(const AExisting: string; AAddress: UInt64; AStyle: TAtlasInstanceStyle): string;
    /// <inheritdoc/>
    function HasAddressCondition(AValue: string): Boolean;
    /// <inheritdoc/>
    function Addresses(AValue: string): TArray<UInt64>;
    /// <inheritdoc/>
    function WithoutAddress(AValue: string): string;
    /// <inheritdoc/>
    function ReplaceAddress(const AFirst, ASecond: string): string;
    /// <inheritdoc/>
    function RoutineHasSelf(const ALines: TArray<string>; ALine: Integer): Boolean;
    /// <inheritdoc/>
    function FieldChoices(AValue: string): TAtlasEvalParts;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Internals.InstanceBreakpoint;

{ TAtlasInstanceBreakpointLogic }

function TAtlasInstanceBreakpointLogic.TryParseAddress(const AValue: string; out AAddress: UInt64): Boolean;
begin
  Result := TAtlasInstanceBreakpoint.TryParseAddress(AValue, AAddress);
end;

function TAtlasInstanceBreakpointLogic.AddressText(AValue: UInt64): string;
begin
  Result := TAtlasInstanceBreakpoint.AddressText(AValue);
end;

function TAtlasInstanceBreakpointLogic.FieldCondition(const AFirst, ASecond: string): string;
begin
  Result := TAtlasInstanceBreakpoint.FieldCondition(AFirst, ASecond);
end;

function TAtlasInstanceBreakpointLogic.Combine(const AFirst, ASecond: string): string;
begin
  Result := TAtlasInstanceBreakpoint.Combine(AFirst, ASecond);
end;

function TAtlasInstanceBreakpointLogic.RestrictToObject(const AExisting: string; AAddress: UInt64;
  AStyle: TAtlasInstanceStyle): string;
begin
  Result := TAtlasInstanceBreakpoint.RestrictToObject(AExisting, AAddress, AStyle);
end;

function TAtlasInstanceBreakpointLogic.HasAddressCondition(AValue: string): Boolean;
begin
  Result := TAtlasInstanceBreakpoint.HasAddressCondition(AValue);
end;

function TAtlasInstanceBreakpointLogic.Addresses(AValue: string): TArray<UInt64>;
begin
  Result := TAtlasInstanceBreakpoint.Addresses(AValue);
end;

function TAtlasInstanceBreakpointLogic.WithoutAddress(AValue: string): string;
begin
  Result := TAtlasInstanceBreakpoint.WithoutAddress(AValue);
end;

function TAtlasInstanceBreakpointLogic.ReplaceAddress(const AFirst, ASecond: string): string;
begin
  Result := TAtlasInstanceBreakpoint.ReplaceAddress(AFirst, ASecond);
end;

function TAtlasInstanceBreakpointLogic.RoutineHasSelf(const ALines: TArray<string>; ALine: Integer): Boolean;
begin
  Result := TAtlasInstanceBreakpoint.RoutineHasSelf(ALines, ALine);
end;

function TAtlasInstanceBreakpointLogic.FieldChoices(AValue: string): TAtlasEvalParts;
begin
  Result := TAtlasInstanceBreakpoint.FieldChoices(AValue);
end;

end.
