/// <summary>Senke, die den Text jedes Eintrags umschreibt (etwa anonymisiert, #647) und an eine andere Senke
/// weitergibt.</summary>
/// <remarks>
/// Senke, die den Text jedes Eintrags umschreibt und an eine andere Senke
/// weitergibt, z. B. anonymisiert in die Logdatei (#647). Die Umschreibung
/// bekommt den Text mit Kennzeichen (TLogEntry.Text, #1478), damit sie
/// Namen, Pfade und fremden Text sicher erkennt.</remarks>
unit Atlas.Common.Logging.Providers.TransformSink;

interface

uses
  System.SysUtils,
  Atlas.Common.Logging.Contract;

type
  TLogTextTransform = reference to function(const AText: string): string;

  TTransformLogSink = class(TInterfacedObject, ILogSink)
  private
    FInner: ILogSink;
    FTransform: TLogTextTransform;
  public
    /// <summary>Senke, die den Text jedes Eintrags mit ATransform umschreibt und an AInner weitergibt (Referenz
    /// gehalten).</summary>
    constructor Create(const AInner: ILogSink; const ATransform: TLogTextTransform);
    { ILogSink }
    /// <inheritdoc/>
    procedure Write(const AEntry: TLogEntry);
  end;

implementation

{ TTransformLogSink }

constructor TTransformLogSink.Create(const AInner: ILogSink; const ATransform: TLogTextTransform);
begin
  inherited Create;
  FInner := AInner;
  FTransform := ATransform;
end;

procedure TTransformLogSink.Write(const AEntry: TLogEntry);
begin
  FInner.Write(TLogEntry.Create(AEntry.Timestamp, AEntry.Level, FTransform(AEntry.Text)));
end;

end.
