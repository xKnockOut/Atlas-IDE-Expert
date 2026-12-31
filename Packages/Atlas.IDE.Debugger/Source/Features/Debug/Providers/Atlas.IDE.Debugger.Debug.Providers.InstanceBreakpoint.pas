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
    function AddressText(AAddress: UInt64): string;
    /// <inheritdoc/>
    function FieldCondition(const AField, AValue: string): string;
    /// <inheritdoc/>
    function Combine(const AExisting, AAdded: string): string;
    /// <inheritdoc/>
    function RestrictToObject(const AExisting: string; AAddress: UInt64): string;
    /// <inheritdoc/>
    function HasAddressCondition(const ACondition: string): Boolean;
    /// <inheritdoc/>
    function Addresses(const ACondition: string): TArray<UInt64>;
    /// <inheritdoc/>
    function WithoutAddress(const ACondition: string): string;
    /// <inheritdoc/>
    function ReplaceAddress(const ACondition, AFieldCondition: string): string;
    /// <inheritdoc/>
    function ResolveAddress(const ACondition: string; AAnswer: TAtlasOrphanAnswer;
      const AFieldCondition: string): string;
    /// <inheritdoc/>
    function RoutineHasSelf(const ALines: TArray<string>; ALine: Integer): Boolean;
    /// <inheritdoc/>
    function FieldChoices(const ASelfValue: string): TAtlasEvalParts;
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

function TAtlasInstanceBreakpointLogic.AddressText(AAddress: UInt64): string;
begin
  Result := TAtlasInstanceBreakpoint.AddressText(AAddress);
end;

function TAtlasInstanceBreakpointLogic.FieldCondition(const AField, AValue: string): string;
begin
  Result := TAtlasInstanceBreakpoint.FieldCondition(AField, AValue);
end;

function TAtlasInstanceBreakpointLogic.Combine(const AExisting, AAdded: string): string;
begin
  Result := TAtlasInstanceBreakpoint.Combine(AExisting, AAdded);
end;

function TAtlasInstanceBreakpointLogic.RestrictToObject(const AExisting: string; AAddress: UInt64): string;
begin
  Result := TAtlasInstanceBreakpoint.RestrictToObject(AExisting, AAddress);
end;

function TAtlasInstanceBreakpointLogic.HasAddressCondition(const ACondition: string): Boolean;
begin
  Result := TAtlasInstanceBreakpoint.HasAddressCondition(ACondition);
end;

function TAtlasInstanceBreakpointLogic.Addresses(const ACondition: string): TArray<UInt64>;
begin
  Result := TAtlasInstanceBreakpoint.Addresses(ACondition);
end;

function TAtlasInstanceBreakpointLogic.WithoutAddress(const ACondition: string): string;
begin
  Result := TAtlasInstanceBreakpoint.WithoutAddress(ACondition);
end;

function TAtlasInstanceBreakpointLogic.ReplaceAddress(const ACondition, AFieldCondition: string): string;
begin
  Result := TAtlasInstanceBreakpoint.ReplaceAddress(ACondition, AFieldCondition);
end;

function TAtlasInstanceBreakpointLogic.ResolveAddress(const ACondition: string; AAnswer: TAtlasOrphanAnswer;
  const AFieldCondition: string): string;
begin
  Result := TAtlasInstanceBreakpoint.ResolveAddress(ACondition, AAnswer, AFieldCondition);
end;

function TAtlasInstanceBreakpointLogic.RoutineHasSelf(const ALines: TArray<string>; ALine: Integer): Boolean;
begin
  Result := TAtlasInstanceBreakpoint.RoutineHasSelf(ALines, ALine);
end;

function TAtlasInstanceBreakpointLogic.FieldChoices(const ASelfValue: string): TAtlasEvalParts;
begin
  Result := TAtlasInstanceBreakpoint.FieldChoices(ASelfValue);
end;

end.
