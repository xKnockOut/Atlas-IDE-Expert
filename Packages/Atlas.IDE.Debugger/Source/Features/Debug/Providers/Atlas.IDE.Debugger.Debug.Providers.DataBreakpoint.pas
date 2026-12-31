/// <summary>Logik der Datenhaltepunkte für das Hosting, umgesetzt mit den Internals des Features (#3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.DataBreakpoint;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.DataBreakpoint,
  System.SysUtils;

type
  /// <summary>Setzt IAtlasDataBreakpointLogic um.</summary>
  TAtlasDataBreakpointLogic = class(TInterfacedObject, IAtlasDataBreakpointLogic)
  public
    /// <inheritdoc/>
    function ExpressionAt(const ALine: string; ACharacter: Integer): string;
    /// <inheritdoc/>
    function AddressExpression(AValue: string): string;
    /// <inheritdoc/>
    function SizeExpression(AValue: string): string;
    /// <inheritdoc/>
    function ElementSizeAddress(const ABytes: TBytes): UInt64;
    /// <inheritdoc/>
    function TextExpression(AKind: TAtlasDataValueKind; AAddress: UInt64; const AElementSize: TBytes): string;
    /// <inheritdoc/>
    function TryParseSize(const AValue: string; out ASize: Integer): Boolean;
    /// <inheritdoc/>
    function MaxLength(AValue: Integer): Integer;
    /// <inheritdoc/>
    function Plan(AAddress: UInt64; ASize, AMaxLength: Integer): TAtlasDataWatchPlan;
    /// <inheritdoc/>
    function FreeSlots(AValue: Integer): Integer;
    /// <inheritdoc/>
    function KindOf(const AValue: string; const ABytes: TBytes; APartial: Boolean): TAtlasDataValueKind;
    /// <inheritdoc/>
    function ValueText(AKind: TAtlasDataValueKind; const ABytes: TBytes): string;
    /// <inheritdoc/>
    function Changed(const AOld, ANew: TBytes): Boolean;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Internals.DataBreakpoint;

{ TAtlasDataBreakpointLogic }

function TAtlasDataBreakpointLogic.ExpressionAt(const ALine: string; ACharacter: Integer): string;
begin
  Result := TAtlasDataBreakpoint.ExpressionAt(ALine, ACharacter);
end;

function TAtlasDataBreakpointLogic.AddressExpression(AValue: string): string;
begin
  Result := TAtlasDataBreakpoint.AddressExpression(AValue);
end;

function TAtlasDataBreakpointLogic.SizeExpression(AValue: string): string;
begin
  Result := TAtlasDataBreakpoint.SizeExpression(AValue);
end;

function TAtlasDataBreakpointLogic.ElementSizeAddress(const ABytes: TBytes): UInt64;
begin
  Result := TAtlasDataBreakpoint.ElementSizeAddress(ABytes);
end;

function TAtlasDataBreakpointLogic.TextExpression(AKind: TAtlasDataValueKind; AAddress: UInt64;
  const AElementSize: TBytes): string;
begin
  Result := TAtlasDataBreakpoint.TextExpression(AKind, AAddress, AElementSize);
end;

function TAtlasDataBreakpointLogic.TryParseSize(const AValue: string; out ASize: Integer): Boolean;
begin
  Result := TAtlasDataBreakpoint.TryParseSize(AValue, ASize);
end;

function TAtlasDataBreakpointLogic.MaxLength(AValue: Integer): Integer;
begin
  Result := TAtlasDataBreakpoint.MaxLength(AValue);
end;

function TAtlasDataBreakpointLogic.Plan(AAddress: UInt64; ASize, AMaxLength: Integer): TAtlasDataWatchPlan;
begin
  Result := TAtlasDataBreakpoint.Plan(AAddress, ASize, AMaxLength);
end;

function TAtlasDataBreakpointLogic.FreeSlots(AValue: Integer): Integer;
begin
  Result := TAtlasDataBreakpoint.FreeSlots(AValue);
end;

function TAtlasDataBreakpointLogic.KindOf(const AValue: string; const ABytes: TBytes;
  APartial: Boolean): TAtlasDataValueKind;
begin
  Result := TAtlasDataBreakpoint.KindOf(AValue, ABytes, APartial);
end;

function TAtlasDataBreakpointLogic.ValueText(AKind: TAtlasDataValueKind; const ABytes: TBytes): string;
begin
  Result := TAtlasDataBreakpoint.ValueText(AKind, ABytes);
end;

function TAtlasDataBreakpointLogic.Changed(const AOld, ANew: TBytes): Boolean;
begin
  Result := TAtlasDataBreakpoint.Changed(AOld, ANew);
end;

end.
