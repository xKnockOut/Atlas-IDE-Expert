/// <summary>Stellt einen Absturzfall aus seiner Datei nach (IReplayPlayer).</summary>
/// <remarks>
/// Hosted-Feature Replay (#1355): liest anfrage.json, lässt Replay.Internals.Player den Fall gegen den Server des Hosts
/// einspielen und ergänzt das Ergebnis um Text und Exit-Code.</remarks>
unit Replay.Providers.Player;

interface

uses
  Atlas.Common.Logging.Contract,
  Replay.Contract;

type
  /// <summary>IReplayPlayer gegen einen festen Server.</summary>
  TReplayPlayerProvider = class(TInterfacedObject, IReplayPlayer)
  private
    FLogger: ILogger;
    FServer: TReplayServer;
    FNewTransport: TReplayTransportFactory;
  public
    /// <summary>ALogger bekommt die Meldungen des Servers AServer; ANewTransport legt den Transport je Lauf an.
    /// </summary>
    constructor Create(const ALogger: ILogger; const AServer: TReplayServer;
      const ANewTransport: TReplayTransportFactory);
    /// <inheritdoc/>
    function Run(const AFileName: string; APlace: TReplayPlace): TReplayResult;
  end;

implementation

uses
  Atlas.Common.Diagnostics.CrashCase,
  Replay.Internals.Player;

{ TReplayPlayerProvider }

constructor TReplayPlayerProvider.Create(const ALogger: ILogger; const AServer: TReplayServer;
  const ANewTransport: TReplayTransportFactory);
begin
  inherited Create;
  FLogger := ALogger;
  FServer := AServer;
  FNewTransport := ANewTransport;
end;

function TReplayPlayerProvider.Run(const AFileName: string; APlace: TReplayPlace): TReplayResult;
var
  mCase: TCrashCase;
  mError: string;
begin
  if TCrashCases.Load(AFileName, mCase, mError) then
  begin
    Result := TReplayPlayer.Run(mCase, APlace, FLogger, FServer, FNewTransport);
  end
  else
  begin
    Result := Default(TReplayResult);
    Result.Outcome := TReplayOutcome.Unreadable;
    Result.Detail := mError;
  end;
  Result.Text := TReplayPlayer.TextOf(Result);
  Result.ExitCode := TReplayPlayer.ExitCodeOf(Result);
end;

end.
