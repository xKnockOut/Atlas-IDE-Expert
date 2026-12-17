/// <summary>Senke mit den letzten Logzeilen im Speicher für den Fehlerbericht (#108); fester Ringpuffer,
/// threadsicher.</summary>
/// <remarks>
/// Senke, die die letzten Logzeilen im Speicher hält (#108): Auszug für den
/// Fehlerbericht, auch ohne --log. Fester Ringpuffer, die ältesten Zeilen
/// werden verdrängt. Threadsicher. Die Zeilen behalten die Kennzeichen für
/// Namen, Pfade und fremden Text (TLogEntry.ToText, #1478): Wer sie
/// weitergibt, anonymisiert sie oder entfernt die Kennzeichen (TLogMarks.Plain).</remarks>
unit Atlas.Common.Logging.Providers.RecentSink;

interface

uses
  System.SysUtils,
  Atlas.Common.Logging.Contract;

type
  IRecentLogLines = interface
    ['{2F8D6A41-7C3E-4B19-8E50-1A9C4D7B3E62}']
    /// <summary>Gemerkte Zeilen, älteste zuerst, je Eintrag wie TLogEntry.ToText.</summary>
    function Lines: TArray<string>;
  end;

  TRecentLogSink = class(TInterfacedObject, ILogSink, IRecentLogLines)
  public const
    cDefaultCapacity = 200;
  private
    FLock: TObject;
    FLines: TArray<string>;
    FNext: Integer;
    FCount: Integer;
  public
    /// <summary>Ringpuffer mit cDefaultCapacity Zeilen.</summary>
    constructor Create; overload;
    /// <summary>Ringpuffer mit ACapacity Zeilen (mindestens 1); ältere Zeilen werden verdrängt.</summary>
    constructor Create(ACapacity: Integer); overload;
    destructor Destroy; override;
    { ILogSink }
    /// <inheritdoc/>
    procedure Write(const AEntry: TLogEntry);
    { IRecentLogLines }
    /// <summary>Die gepufferten Zeilen, älteste zuerst, mit den Kennzeichen des Logtexts; threadsicher
    /// (Kopie).</summary>
    function Lines: TArray<string>;
  end;

implementation

{ TRecentLogSink }

constructor TRecentLogSink.Create;
begin
  Create(cDefaultCapacity);
end;

constructor TRecentLogSink.Create(ACapacity: Integer);
begin
  inherited Create;
  FLock := TObject.Create;
  if ACapacity < 1 then
  begin
    ACapacity := 1;
  end;
  SetLength(FLines, ACapacity);
end;

destructor TRecentLogSink.Destroy;
begin
  FLock.Free;
  inherited;
end;

procedure TRecentLogSink.Write(const AEntry: TLogEntry);
begin
  TMonitor.Enter(FLock);
  try
    FLines[FNext] := AEntry.ToText;
    FNext := (FNext + 1) mod Length(FLines);
    if FCount < Length(FLines) then
    begin
      Inc(FCount);
    end;
  finally
    TMonitor.Exit(FLock);
  end;
end;

function TRecentLogSink.Lines: TArray<string>;
var
  mIndex, mFirst: Integer;
begin
  TMonitor.Enter(FLock);
  try
    SetLength(Result, FCount);
    mFirst := (FNext - FCount + Length(FLines)) mod Length(FLines);
    for mIndex := 0 to FCount - 1 do
    begin
      Result[mIndex] := FLines[(mFirst + mIndex) mod Length(FLines)];
    end;
  finally
    TMonitor.Exit(FLock);
  end;
end;

end.
