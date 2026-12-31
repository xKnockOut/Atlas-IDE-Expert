/// <summary>Logik des Werteverlaufs aus Logpunkten für das Hosting, umgesetzt mit den Internals des Features
/// (#3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.ValueSeries;

interface

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Contract.ValueSeries;

type
  /// <summary>Setzt IAtlasDebugValueSeriesLogic um.</summary>
  TAtlasDebugValueSeriesLogic = class(TInterfacedObject, IAtlasDebugValueSeriesLogic)
  public
    /// <inheritdoc/>
    function Split(const ALine, APrefix: string; out AMessage, APlace: string): Boolean;
    /// <inheritdoc/>
    function CanRecord(const ATemplate: string): Boolean;
    /// <inheritdoc/>
    function PointOf(const ATemplate, AMessage: string; AAtMs: Int64; const AThread, ALine: string;
      out APoint: TAtlasValuePoint): Boolean;
    /// <inheritdoc/>
    function ValueText(AValue: Double; const AFormat: TFormatSettings): string;
    /// <inheritdoc/>
    function NewSeriesSet: IAtlasValueSeriesSet;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Internals.Logpoint,
  Atlas.IDE.Debugger.Debug.Internals.ValueSeries;

{ TAtlasDebugValueSeriesLogic }

function TAtlasDebugValueSeriesLogic.Split(const ALine, APrefix: string; out AMessage, APlace: string): Boolean;
begin
  Result := TAtlasLogpointValue.Split(ALine, APrefix, AMessage, APlace);
end;

function TAtlasDebugValueSeriesLogic.CanRecord(const ATemplate: string): Boolean;
begin
  Result := TAtlasLogpointValue.CanRecord(TAtlasLogpoints.Parse(ATemplate));
end;

function TAtlasDebugValueSeriesLogic.PointOf(const ATemplate, AMessage: string; AAtMs: Int64;
  const AThread, ALine: string; out APoint: TAtlasValuePoint): Boolean;
begin
  Result := TAtlasLogpointValue.PointOf(TAtlasLogpoints.Parse(ATemplate), AMessage, AAtMs, AThread, ALine,
    APoint);
end;

function TAtlasDebugValueSeriesLogic.ValueText(AValue: Double; const AFormat: TFormatSettings): string;
begin
  Result := TAtlasValueText.Text(AValue, AFormat);
end;

function TAtlasDebugValueSeriesLogic.NewSeriesSet: IAtlasValueSeriesSet;
begin
  Result := TAtlasValueSeriesSet.Create;
end;

end.
