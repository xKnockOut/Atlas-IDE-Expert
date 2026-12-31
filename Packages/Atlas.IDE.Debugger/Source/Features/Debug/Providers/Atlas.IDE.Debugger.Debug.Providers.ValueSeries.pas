/// <summary>Logik des Werteverlaufs aus Logpunkten für das Hosting: setzt die Logik aus der Root und nimmt sie beim
/// Abmelden zurück.</summary>
/// <remarks>
/// Logik des Werteverlaufs aus Logpunkten für das Hosting (#3093): füllt TAtlasDebugValueSeriesLogic mit
/// TAtlasLogpointValue, TAtlasValueText und TAtlasValueSeriesSet (Root); die Vorlage liest TAtlasLogpointTemplate.
/// Legt die Logik in TAtlasDebugValueSeriesSlot ab.</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.ValueSeries;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.ValueSeries;

/// <summary>Logik des Werteverlaufs aus Root.</summary>
function ValueSeriesLogic: TAtlasDebugValueSeriesLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseValueSeriesLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseValueSeriesLogic;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic,
  Atlas.IDE.Debugger.Debug.Internals.Logpoint,
  Atlas.IDE.Debugger.Debug.Internals.ValueSeries;

function ValueSeriesLogic: TAtlasDebugValueSeriesLogic;
begin
  Result := Default(TAtlasDebugValueSeriesLogic);
  Result.Split :=
    function(const ALine, APrefix: string; out AMessage, APlace: string): Boolean
    begin
      Result := TAtlasLogpointValue.Split(ALine, APrefix, AMessage, APlace);
    end;
  Result.CanRecord :=
    function(const ATemplate: string): Boolean
    begin
      Result := TAtlasLogpointValue.CanRecord(TAtlasLogpoints.Parse(ATemplate));
    end;
  Result.PointOf :=
    function(const ATemplate, AMessage: string; AAtMs: Int64; const AThread, ALine: string;
      out APoint: TAtlasValuePoint): Boolean
    begin
      Result := TAtlasLogpointValue.PointOf(TAtlasLogpoints.Parse(ATemplate), AMessage, AAtMs, AThread, ALine,
        APoint);
    end;
  Result.ValueText :=
    function(AValue: Double; const AFormat: TFormatSettings): string
    begin
      Result := TAtlasValueText.Text(AValue, AFormat);
    end;
  Result.NewSeriesSet :=
    function: IAtlasValueSeriesSet
    begin
      Result := TAtlasValueSeriesSet.Create;
    end;
end;

procedure UseValueSeriesLogic;
begin
  TAtlasDebugValueSeriesSlot.Use(ValueSeriesLogic);
end;

procedure ReleaseValueSeriesLogic;
begin
  TAtlasDebugValueSeriesSlot.Release;
end;

end.
