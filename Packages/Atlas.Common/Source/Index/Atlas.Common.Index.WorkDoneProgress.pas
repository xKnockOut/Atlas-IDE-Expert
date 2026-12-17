/// <summary>Fortschrittsanzeige über window/workDoneProgress/create und $/progress, gedrosselt auf fünf Meldungen je
/// Sekunde.</summary>
/// <remarks>
/// Fortschrittsanzeige über window/workDoneProgress/create und $/progress.
/// Die Antwort des Clients auf create wird nicht ausgewertet; Clients ohne
/// Unterstützung ignorieren die Nachrichten. Zwischenstände werden auf
/// höchstens fünf je Sekunde gedrosselt. Threadsicher, solange der
/// Transport es ist.</remarks>
unit Atlas.Common.Index.WorkDoneProgress;

interface

uses
  System.SysUtils,
  System.Diagnostics,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Index.Contract;

type
  TWorkDoneProgress = class
  private
    FTransport: IJsonRpcTransport;
    FToken: string;
    FLock: TObject;
    FLastReport: TStopwatch;
    FActive: Boolean;
    FPercent: Integer;
    /// <summary>Schickt eine $/progress-Benachrichtigung mit dem Token: AKind 'begin' (Titel), 'report' oder 'end'
    /// (Meldung, '' = ohne); APercent &lt; 0 oder 'end': ohne Prozentangabe. Nicht gesperrt, Aufrufer hält
    /// FLock.</summary>
    procedure SendProgress(const AKind, ATitleOrMessage: string; APercent: Integer);
  public
    const cMinReportIntervalMs = 200;
    /// <summary>Fortschritt über ATransport unter dem Token AToken; meldet noch nichts (Start).</summary>
    constructor Create(const ATransport: IJsonRpcTransport; const AToken: string);
    destructor Destroy; override;
    /// <summary>Legt per window/workDoneProgress/create den Token beim Client an und meldet 'begin' mit ATitle und 0 %;
    /// danach Active. Threadsicher.</summary>
    procedure Start(const ATitle: string);
    /// <summary>APercent &lt; 0: ohne Prozentangabe.</summary>
    procedure Report(const AMessage: string; APercent: Integer);
    /// <summary>Meldet 'end' mit AMessage und beendet die Meldung; ohne Start nichts. Threadsicher.</summary>
    procedure Finish(const AMessage: string);
    /// <summary>Adapter für den Symbolindex.</summary>
    function AsIndexProgress: TIndexProgressEvent;
    /// <summary>Zwischen Start und Finish True; Report meldet nur dann.</summary>
    property Active: Boolean read FActive;
    /// <summary>Zuletzt gemeldeter Fortschritt, auch wenn die Meldung gedrosselt wurde (#647); -1 ohne.</summary>
    property Percent: Integer read FPercent;
  end;

implementation

uses
  System.JSON,
  Atlas.Common.JsonRpc.Messages;

{ TWorkDoneProgress }

constructor TWorkDoneProgress.Create(const ATransport: IJsonRpcTransport; const AToken: string);
begin
  inherited Create;
  FTransport := ATransport;
  FToken := AToken;
  FLock := TObject.Create;
end;

destructor TWorkDoneProgress.Destroy;
begin
  FLock.Free;
  inherited;
end;

procedure TWorkDoneProgress.SendProgress(const AKind, ATitleOrMessage: string; APercent: Integer);
var
  mValue, mParams: TJSONObject;
  mNotification: TJSONObject;
begin
  mValue := TJSONObject.Create;
  mValue.AddPair('kind', AKind);
  if AKind = 'begin' then
  begin
    mValue.AddPair('title', ATitleOrMessage);
    mValue.AddPair('cancellable', TJSONBool.Create(False));
  end
  else if ATitleOrMessage <> '' then
  begin
    mValue.AddPair('message', ATitleOrMessage);
  end;
  if (AKind <> 'end') and (APercent >= 0) then
  begin
    mValue.AddPair('percentage', TJSONNumber.Create(APercent));
  end;
  mParams := TJSONObject.Create;
  mParams.AddPair('token', FToken);
  mParams.AddPair('value', mValue);
  mNotification := TJsonRpcMessages.Notification('$/progress', mParams);
  try
    FTransport.WriteMessage(mNotification);
  finally
    mNotification.Free;
  end;
end;

procedure TWorkDoneProgress.Start(const ATitle: string);
var
  mRequest, mParams: TJSONObject;
begin
  TMonitor.Enter(FLock);
  try
    mParams := TJSONObject.Create;
    mParams.AddPair('token', FToken);
    mRequest := TJSONObject.Create;
    try
      mRequest.AddPair('jsonrpc', '2.0');
      mRequest.AddPair('id', 'atlas/' + FToken);
      mRequest.AddPair('method', 'window/workDoneProgress/create');
      mRequest.AddPair('params', mParams);
      FTransport.WriteMessage(mRequest);
    finally
      mRequest.Free;
    end;
    SendProgress('begin', ATitle, 0);
    FActive := True;
    FPercent := 0;
    FLastReport := TStopwatch.StartNew;
  finally
    TMonitor.Exit(FLock);
  end;
end;

procedure TWorkDoneProgress.Report(const AMessage: string; APercent: Integer);
begin
  TMonitor.Enter(FLock);
  try
    if FActive and (APercent >= 0) then
    begin
      FPercent := APercent;
    end;
    if not FActive or (FLastReport.ElapsedMilliseconds < cMinReportIntervalMs) then
    begin
      Exit;
    end;
    SendProgress('report', AMessage, APercent);
    FLastReport := TStopwatch.StartNew;
  finally
    TMonitor.Exit(FLock);
  end;
end;

procedure TWorkDoneProgress.Finish(const AMessage: string);
begin
  TMonitor.Enter(FLock);
  try
    if not FActive then
    begin
      Exit;
    end;
    SendProgress('end', AMessage, -1);
    FActive := False;
  finally
    TMonitor.Exit(FLock);
  end;
end;

function TWorkDoneProgress.AsIndexProgress: TIndexProgressEvent;
begin
  Result :=
    procedure(AKind: TIndexProgressKind; const AMessage: string; APercent: Integer)
    var
      Name: string;
    begin
      case AKind of
        TIndexProgressKind.Started:
          Start(AMessage);
        TIndexProgressKind.Report:
          begin
            // Nur den Dateinamen zeigen.
            Name := AMessage;
            if LastDelimiter('\/', Name) > 0 then
            begin
              Name := Copy(Name, LastDelimiter('\/', Name) + 1, MaxInt);
            end;
            Report(Name, APercent);
          end;
        TIndexProgressKind.Finished:
          Finish(AMessage);
      end;
    end;
end;

end.
