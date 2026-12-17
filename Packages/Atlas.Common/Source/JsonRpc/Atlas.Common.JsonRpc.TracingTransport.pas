/// <summary>Transport-Dekorator, der jede gelesene und geschriebene Nachricht mitschneidet (Fehlersuche,
/// Protokolltests).</summary>
/// <remarks>
/// Transport-Dekorator, der jede gelesene und geschriebene Nachricht in einen
/// Mitschnitt-Stream schreibt. Dient der Fehlersuche und als Quelle für
/// Protokolltests (Spezifikation, Abschnitte 8 und 10).
///
/// Format je Zeile: &lt;Zeitstempel&gt; &lt;Richtung&gt; &lt;JSON&gt;
///   --&gt;  vom Client empfangen
///   &lt;--  an den Client gesendet
///
/// Nach dem ersten Schreibfehler (z. B. Datenträger entfernt) schreibt der
/// Transport keinen Mitschnitt mehr und meldet das einmal über OnFailed
/// .
///
/// Die letzten Zeilen (höchstens RecentMinutes alt und RecentMaxBytes groß)
/// hält er zusätzlich im Speicher (#1356): Das Diagnosepaket nimmt den Trace
/// der letzten Minuten mit, ohne die (rotierende, offene) Datei zu lesen.</remarks>
unit Atlas.Common.JsonRpc.TracingTransport;

interface

uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.JsonRpc.Contract;

type
  /// <summary>Meldet den ersten Schreibfehler des Mitschnitts; danach schreibt der Transport keinen mehr.</summary>
  TJsonRpcTraceFailedEvent = reference to procedure(const AReason: string);

  TJsonRpcTracingTransport = class(TInterfacedObject, IJsonRpcTransport)
  public const
    cIncomingMarker = '-->';
    cOutgoingMarker = '<--';
    /// <summary>So lange und höchstens so viele Zeichen (UTF-16) hält RecentLines (#1356).</summary>
    cRecentMinutes = 10;
    cRecentMaxChars = 2 * 1024 * 1024;
  private type
    TRecentLine = record
      Time: TDateTime;
      Text: string;
    end;
  private
    FInner: IJsonRpcTransport;
    FTrace: TStream;
    FOwnsTrace: Boolean;
    FLock: TCriticalSection;
    /// <summary>Unter FLock: Nach dem ersten Schreibfehler wird nichts mehr geschrieben.</summary>
    FFailed: Boolean;
    /// <summary>Unter FLock; wird nach dem Melden geleert (einmalig, bricht Referenzzyklen).</summary>
    FOnFailed: TJsonRpcTraceFailedEvent;
    /// <summary>Unter FLock: letzte Zeilen für RecentLines und ihre Zeichen.</summary>
    FRecent: TQueue<TRecentLine>;
    FRecentChars: Int64;
    /// <summary>Hält ALine für RecentLines fest und verwirft Zeilen über cRecentMinutes oder cRecentMaxChars. Unter
    /// FLock.</summary>
    procedure Remember(ATime: TDateTime; const ALine: string);
    /// <summary>Schreibt eine Zeile mit Zeitstempel, Richtung AMarker und AText in den Mitschnitt; nach dem ersten
    /// Schreibfehler nicht mehr, der Fehler geht einmal an OnFailed.</summary>
    procedure WriteTrace(const AMarker, AText: string);
    /// <summary>Lesezugriff auf OnFailed unter FLock.</summary>
    function GetOnFailed: TJsonRpcTraceFailedEvent;
    /// <summary>Schreibzugriff auf OnFailed unter FLock.</summary>
    procedure SetOnFailed(const AValue: TJsonRpcTraceFailedEvent);
  public
    /// <summary>Schneidet die Nachrichten von AInner in ATrace mit; bei AOwnsTrace gibt der Transport ATrace
    /// frei.</summary>
    constructor Create(const AInner: IJsonRpcTransport; ATrace: TStream; AOwnsTrace: Boolean);
    destructor Destroy; override;
    { IJsonRpcTransport }
    /// <inheritdoc/>
    function ReadMessage: TJSONObject;
    /// <inheritdoc/>
    procedure WriteMessage(const AMessage: TJSONObject);
    /// <summary>Zeilen der letzten AMinutes vor ANow (höchstens RecentMinutes), älteste zuerst, im Format der Datei
    /// ohne Zeilenende.</summary>
    function RecentLines(AMinutes: Integer; ANow: TDateTime): TArray<string>;
    /// <summary>Höchstens einmal aufgerufen, außerhalb der Sperre, im schreibenden Thread.</summary>
    property OnFailed: TJsonRpcTraceFailedEvent read GetOnFailed write SetOnFailed;
  end;

implementation


uses
  Atlas.Text.Reporting;

{ TJsonRpcTracingTransport }

constructor TJsonRpcTracingTransport.Create(const AInner: IJsonRpcTransport; ATrace: TStream;
  AOwnsTrace: Boolean);
begin
  inherited Create;
  FInner := AInner;
  FTrace := ATrace;
  FOwnsTrace := AOwnsTrace;
  FLock := TCriticalSection.Create;
  FRecent := TQueue<TRecentLine>.Create;
end;

destructor TJsonRpcTracingTransport.Destroy;
begin
  FRecent.Free;
  FLock.Free;
  if FOwnsTrace then
  begin
    FTrace.Free;
  end;
  inherited;
end;

function TJsonRpcTracingTransport.GetOnFailed: TJsonRpcTraceFailedEvent;
begin
  FLock.Enter;
  try
    Result := FOnFailed;
  finally
    FLock.Leave;
  end;
end;

procedure TJsonRpcTracingTransport.SetOnFailed(const AValue: TJsonRpcTraceFailedEvent);
begin
  FLock.Enter;
  try
    FOnFailed := AValue;
  finally
    FLock.Leave;
  end;
end;

procedure TJsonRpcTracingTransport.Remember(ATime: TDateTime; const ALine: string);
var
  mLine: TRecentLine;
begin
  // Unter FLock aufgerufen.
  mLine.Time := ATime;
  mLine.Text := ALine;
  FRecent.Enqueue(mLine);
  Inc(FRecentChars, Length(ALine));
  while (FRecent.Count > 1) and ((FRecentChars > cRecentMaxChars) or
    (FRecent.Peek.Time < ATime - cRecentMinutes / MinsPerDay)) do
  begin
    Dec(FRecentChars, Length(FRecent.Dequeue.Text));
  end;
end;

procedure TJsonRpcTracingTransport.WriteTrace(const AMarker, AText: string);
var
  mData: TBytes;
  mReport: TJsonRpcTraceFailedEvent;
  mReason: string;
  mTime: TDateTime;
  mLine: string;
begin
  mTime := Now;
  mLine := FormatDateTime('yyyy"-"mm"-"dd hh":"nn":"ss"."zzz', mTime) + ' ' + AMarker + ' ' + AText;
  mData := TEncoding.UTF8.GetBytes(mLine + sLineBreak);
  mReport := nil;
  mReason := '';
  FLock.Enter;
  try
    Remember(mTime, mLine);
    if not FFailed then
      try
        FTrace.WriteBuffer(mData, Length(mData));
      except
        // Ein defekter Mitschnitt darf das Protokoll nicht stören; ab jetzt wird nicht mehr geschrieben.
        on E: Exception do
        begin
          FFailed := True;
          mReason := E.ClassName + ': ' + E.Message;
          mReport := FOnFailed;
          FOnFailed := nil;
        end;
      end;
  finally
    FLock.Leave;
  end;
  // Außerhalb der Sperre: Die Meldung kann über diesen Transport zurückkommen (window/logMessage),
  // und der Logger hält eigene Sperren.
  if Assigned(mReport) then
  begin
    // Ein Meldefehler hält das Protokoll nicht an.
    TReporting.Quietly(
      procedure
      begin
        mReport(mReason);
      end);
  end;
end;

function TJsonRpcTracingTransport.ReadMessage: TJSONObject;
begin
  try
    Result := FInner.ReadMessage;
  except
    on EJsonRpcTransportClosed do
      raise;
    on E: Exception do
    begin
      WriteTrace(cIncomingMarker, Format('!! %s: %s', [E.ClassName, E.Message]));
      raise;
    end;
  end;
  WriteTrace(cIncomingMarker, Result.ToJSON);
end;

procedure TJsonRpcTracingTransport.WriteMessage(const AMessage: TJSONObject);
begin
  WriteTrace(cOutgoingMarker, AMessage.ToJSON);
  FInner.WriteMessage(AMessage);
end;

function TJsonRpcTracingTransport.RecentLines(AMinutes: Integer; ANow: TDateTime): TArray<string>;
var
  mLine: TRecentLine;
  mSince: TDateTime;
  mLines: TList<string>;
begin
  if AMinutes > cRecentMinutes then
  begin
    AMinutes := cRecentMinutes;
  end;
  mSince := ANow - AMinutes / MinsPerDay;
  mLines := TList<string>.Create;
  try
    FLock.Enter;
    try
      for mLine in FRecent do
      begin
        if mLine.Time >= mSince then
        begin
          mLines.Add(mLine.Text);
        end;
      end;
    finally
      FLock.Leave;
    end;
    Result := mLines.ToArray;
  finally
    mLines.Free;
  end;
end;

end.
