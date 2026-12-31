/// <summary>Logik des Speicherverlaufs für das Hosting, umgesetzt mit den Internals des Features (#858,
/// #3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.Memory;

interface

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Contract.Memory;

type
  /// <summary>Setzt IAtlasDebugMemoryLogic um.</summary>
  TAtlasDebugMemoryLogic = class(TInterfacedObject, IAtlasDebugMemoryLogic)
  public
    /// <inheritdoc/>
    function NewTimeline: IAtlasMemoryTimeline;
    /// <inheritdoc/>
    function Bytes(AValue: Int64; const AFormat: TFormatSettings): string;
    /// <inheritdoc/>
    function Value(ASeries: TAtlasMemorySeries; AValue: Int64; const AFormat: TFormatSettings): string;
    /// <inheritdoc/>
    function Signed(ASeries: TAtlasMemorySeries; AValue: Int64; const AFormat: TFormatSettings): string;
    /// <inheritdoc/>
    function NewCounters: IAtlasMemoryCounters;
  end;

implementation

uses
{$IFDEF MSWINDOWS}
  Atlas.IDE.Debugger.Debug.Internals.MemoryCounters,
{$ENDIF}
  Atlas.IDE.Debugger.Debug.Internals.MemoryTimeline;

{ TAtlasDebugMemoryLogic }

function TAtlasDebugMemoryLogic.NewTimeline: IAtlasMemoryTimeline;
begin
  Result := TAtlasMemoryTimeline.Create;
end;

function TAtlasDebugMemoryLogic.Bytes(AValue: Int64; const AFormat: TFormatSettings): string;
begin
  Result := TAtlasMemoryFormat.Bytes(AValue, AFormat);
end;

function TAtlasDebugMemoryLogic.Value(ASeries: TAtlasMemorySeries; AValue: Int64;
  const AFormat: TFormatSettings): string;
begin
  Result := TAtlasMemoryFormat.Value(ASeries, AValue, AFormat);
end;

function TAtlasDebugMemoryLogic.Signed(ASeries: TAtlasMemorySeries; AValue: Int64;
  const AFormat: TFormatSettings): string;
begin
  Result := TAtlasMemoryFormat.Signed(ASeries, AValue, AFormat);
end;

function TAtlasDebugMemoryLogic.NewCounters: IAtlasMemoryCounters;
begin
{$IFDEF MSWINDOWS}
  Result := TAtlasMemoryCounters.Create;
{$ELSE}
  Result := nil;
{$ENDIF}
end;

end.
