/// <summary>Ablauf je Halt für Anzeigen im Editor, die Werte des Halts auswerten, ohne IDE prüfbar.</summary>
/// <remarks>
/// Ablauf je Halt für Anzeigen im Editor, die Werte des Halts auswerten (Werte im Editor #508, „Warum bin ich
/// hier?“ #1878), ohne IDE prüfbar (#1967): Phase, Nachfragen bis Aufrufstapel und Editor da sind, nur die jüngste
/// Antwort des Servers und ob derselbe Halt noch besteht. Next entscheidet, was ein Takt der Anzeige tut
/// (TAtlasIdeDebugStopView).</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.StopProgress;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.StopProgress;

{$SCOPEDENUMS ON}

type
  TAtlasStopPhase = Atlas.IDE.Debugger.Debug.Contract.StopProgress.TAtlasStopPhase;

  TAtlasStopLocation = Atlas.IDE.Debugger.Debug.Contract.StopProgress.TAtlasStopLocation;

  TAtlasStopTick = Atlas.IDE.Debugger.Debug.Contract.StopProgress.TAtlasStopTick;

  TAtlasStopProgress = Atlas.IDE.Debugger.Debug.Contract.StopProgress.TAtlasStopProgress;

  /// <summary>Logik zu TAtlasStopProgress (der Record steht im Vertrag).</summary>
  TAtlasStopProgressHelper = record helper for TAtlasStopProgress
    /// <summary>Neuer Halt AStop: zuerst Datei und Zeile lesen.</summary>
    procedure Restart(AStop: Integer);
    /// <summary>Laufende Anfragen verwerfen, nichts mehr tun.</summary>
    procedure Discard;
    /// <summary>Nummer der nächsten Anfrage.</summary>
    function NextRequest: Integer;
    /// <summary>Ausführungspunkt: Ohne Stapel (AStackGone) oder ohne Quelltext (AWithoutSource) gibt Atlas auf;
    /// fehlt der Editor der Datei (oder der Stapel kommt verzögert), fragt Atlas höchstens AMaxRetries-mal nach.
    /// Ready setzt die Phase auf Request, GiveUp auf Idle.</summary>
    function Locate(AStackGone, AWithoutSource, AHasBuffer: Boolean; AMaxRetries: Integer): TAtlasStopLocation;
    /// <summary>Antwort ARequest ist die jüngste.</summary>
    function IsNewest(ARequest: Integer): Boolean;
    /// <summary>Antwort ARequest ist die jüngste, und Atlas wartet auf sie.</summary>
    function Accepts(ARequest: Integer): Boolean;
    /// <summary>Besteht derselbe Halt noch (AStopCount der Session, angehaltener Thread da)?</summary>
    function StillAt(AStopCount: Integer; AHasThread: Boolean): Boolean;
    /// <summary>Schritt des nächsten Takts. In der Phase Location liest Atlas den Ausführungspunkt nur, solange
    /// derselbe Halt besteht (AStillAtStop); sonst geht die Phase auf Idle.</summary>
    function Next(AStillAtStop: Boolean): TAtlasStopTick;
  end;

implementation

{ TAtlasStopProgress }

{ TAtlasStopProgressHelper }

procedure TAtlasStopProgressHelper.Restart(AStop: Integer);
begin
  Stop := AStop;
  Retries := 0;
  Phase := TAtlasStopPhase.Location;
end;

procedure TAtlasStopProgressHelper.Discard;
begin
  Inc(Request);
  Phase := TAtlasStopPhase.Idle;
end;

function TAtlasStopProgressHelper.NextRequest: Integer;
begin
  Inc(Request);
  Result := Request;
end;

function TAtlasStopProgressHelper.Locate(AStackGone, AWithoutSource, AHasBuffer: Boolean;
  AMaxRetries: Integer): TAtlasStopLocation;
begin
  if AStackGone or AWithoutSource then
  begin
    Result := TAtlasStopLocation.GiveUp;
  end
  else if AHasBuffer then
  begin
    Result := TAtlasStopLocation.Ready;
    Phase := TAtlasStopPhase.Request;
    Exit;
  end
  else
  begin
    Inc(Retries);
    if Retries <= AMaxRetries then
    begin
      Exit(TAtlasStopLocation.Retry);
    end;
    Result := TAtlasStopLocation.GiveUp;
  end;
  Phase := TAtlasStopPhase.Idle;
end;

function TAtlasStopProgressHelper.IsNewest(ARequest: Integer): Boolean;
begin
  Result := ARequest = Request;
end;

function TAtlasStopProgressHelper.Accepts(ARequest: Integer): Boolean;
begin
  Result := IsNewest(ARequest) and (Phase = TAtlasStopPhase.Request);
end;

function TAtlasStopProgressHelper.StillAt(AStopCount: Integer; AHasThread: Boolean): Boolean;
begin
  Result := (AStopCount = Stop) and AHasThread;
end;

function TAtlasStopProgressHelper.Next(AStillAtStop: Boolean): TAtlasStopTick;
begin
  case Phase of
    TAtlasStopPhase.Location:
      begin
        if AStillAtStop then
        begin
          Exit(TAtlasStopTick.Locate);
        end;
        Phase := TAtlasStopPhase.Idle;
        Result := TAtlasStopTick.Pause;
      end;
    TAtlasStopPhase.Evaluate:
      Result := TAtlasStopTick.Evaluate;
  else
    Result := TAtlasStopTick.Pause;
  end;
end;

end.
