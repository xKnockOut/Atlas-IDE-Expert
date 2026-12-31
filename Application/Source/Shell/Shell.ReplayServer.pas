/// <summary>Vollständiger Server für das Nachstellen eines Absturzfalls.</summary>
/// <remarks>
/// Host-Rolle Shell: der vollständige Server für das Nachstellen eines
/// Absturzfalls (--replay, #1355). Legt TServerComposition gegen den Transport
/// von Replay.Player an, mit settings.json aus dem Fall und ohne eigene
/// Absturzfälle (PrepareReplay), und schreibt das Ergebnis über den Logger auf
/// stderr. Die Logik des Nachstellens (Nachrichten, Warten, Bewertung) liegt in
/// Replay.Player und ist dort getestet; Testunits aus Tools/New-CrashTest.ps1
/// nutzen Run.</remarks>
unit Shell.ReplayServer;

interface

uses
  Atlas.Common.Logging.Contract,
  Atlas.Common.Diagnostics.CrashCase,
  Replay.Player;

type
  TShellReplayServer = class
  public
    /// <summary>TReplayServer mit TServerComposition.</summary>
    class function Server: TReplayServer; static;
    /// <summary>ACase isoliert bzw. mit den Projekten des Absturzes nachstellen.</summary>
    class function Run(const ACase: TCrashCase; APlace: TReplayPlace; const ALogger: ILogger): TReplayResult; static;
    /// <summary>Kommandozeile --replay: Ergebnis auf stderr, Exit-Code wie TReplayPlayer.ExitCodeOf.</summary>
    class function Main(const AFileName: string): Integer; static;
  end;

implementation

uses
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Logging.Providers.Logger,
  Atlas.Common.Logging.Providers.StreamSink,
  Framework.Server,
  Shell.Composition,
  Replay.Providers.Transport;

procedure RunComposition(const ATransport: IJsonRpcTransport; const ALogger: ILogger; const ASettingsFile: string);
var
  mComposition: TServerComposition;
begin
  mComposition := TServerComposition.Create(ATransport, ALogger);
  try
    mComposition.PrepareReplay(ASettingsFile);
    mComposition.Run;
  finally
    mComposition.Free;
  end;
end;

{ TShellReplayServer }

class function TShellReplayServer.Server: TReplayServer;
begin
  Result := RunComposition;
end;

class function TShellReplayServer.Run(const ACase: TCrashCase; APlace: TReplayPlace;
  const ALogger: ILogger): TReplayResult;
begin
  Result := TReplayPlayer.Run(ACase, APlace, ALogger, Server(), TReplayTransport.Factory());
end;

class function TShellReplayServer.Main(const AFileName: string): Integer;
var
  mLoggerImpl: TLogger;
  mLogger: ILogger;
  mResult: TReplayResult;
begin
  mLoggerImpl := TLogger.Create;
  mLogger := mLoggerImpl;
  mLoggerImpl.AddSink(TStreamLogSink.Create(TStdStreams.CreateError, True), TLogLevel.Warning);
  mResult := TReplayPlayer.Run(AFileName, mLogger, Server(), TReplayTransport.Factory());
  mLogger.Warning(mResult.Text);
  Result := TReplayPlayer.ExitCodeOf(mResult);
end;

end.
