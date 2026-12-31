/// <summary>IAtlasMetricsLensCaptions über TAtlasMetricsLens, erzeugt von der Shell mit dem Abruf der
/// Werte.</summary>
unit Atlas.IDE.Analysis.MetricsLens.Providers.Captions;

interface

uses
  Atlas.Plugin.Metrics.Values,
  Atlas.IDE.Analysis.MetricsLens.Contract;

type
  /// <summary>Zuletzt abgerufene Werte: Datei und Kennzahlen; False ohne.</summary>
  TAtlasMetricsLensFetch = reference to function(out AFileName: string; out AMetrics: TAtlasFileMetrics): Boolean;

  TAtlasMetricsLensCaptions = class(TInterfacedObject, IAtlasMetricsLensCaptions)
  private
    FFetch: TAtlasMetricsLensFetch;
    FMetrics: TAtlasFileMetrics;
  public
    /// <summary>Beschriftung über die Werte aus AFetch; bis zum ersten Read ohne Werte.</summary>
    constructor Create(const AFetch: TAtlasMetricsLensFetch);
    /// <inheritdoc/>
    function Read(out AFileName: string): Boolean;
    /// <inheritdoc/>
    function Available: Boolean;
    /// <inheritdoc/>
    function LensAt(ALine: Integer; out AName, AText: string; out AOver: Boolean): Boolean;
    /// <inheritdoc/>
    function LineMatches(const ALine, AName: string): Boolean;
  end;

implementation

uses
  Atlas.IDE.Analysis.MetricsLens.Internals.Caption;

{ TAtlasMetricsLensCaptions }

constructor TAtlasMetricsLensCaptions.Create(const AFetch: TAtlasMetricsLensFetch);
begin
  inherited Create;
  FFetch := AFetch;
end;

function TAtlasMetricsLensCaptions.Read(out AFileName: string): Boolean;
begin
  Result := FFetch(AFileName, FMetrics);
end;

function TAtlasMetricsLensCaptions.Available: Boolean;
begin
  Result := FMetrics.Enabled and ((Length(FMetrics.Methods) > 0) or (Length(FMetrics.Structures) > 0));
end;

function TAtlasMetricsLensCaptions.LensAt(ALine: Integer; out AName, AText: string; out AOver: Boolean): Boolean;
begin
  Result := TAtlasMetricsLens.LensAt(FMetrics, ALine, AName, AText, AOver);
end;

function TAtlasMetricsLensCaptions.LineMatches(const ALine, AName: string): Boolean;
begin
  Result := TAtlasMetricsLens.LineMatches(ALine, AName);
end;

end.
