/// <summary>Lauf eines Befehls über mehrere Issues (#3804), ohne Fenster.</summary>
/// <remarks>
/// Ein Schreibzugriff je Issue, der Reihe nach: Nur so gehört jedes Ergebnis zu
/// seinem Issue. Läuft im Arbeiter-Thread des Aufrufers; der stellt vorher die
/// Rückfrage und reicht Fortschritt und Abbruch als Methodenreferenzen herein.
/// - Eine Ablehnung (keine Rechte, unbekannter Wert) hält die übrigen nicht auf.
/// - Ist der Tracker nicht erreichbar, hört der Lauf auf, sonst wäre bald alles
///   abgelehnt oder unklar. Welches von beidem gilt, sagt der Anbieter.
/// - Auch ein ungültiges Token (401) und ein überschrittenes Abfragelimit (429,
///   bei GitHub auch 403) treffen jedes weitere Issue und beenden den Lauf.
/// - Was nicht begonnen wurde, bleibt Open; kein Issue fehlt im Ergebnis.
/// - Ohne gültige Prüfung geschieht nichts: Nur sie hält Befehle auf, die
///   Issues löschen oder bei GitHub ein Label aus einem Tippfehler anlegen.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.BulkRun;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.BulkCommands;

type
  /// <summary>Wendet einen Befehl auf eine Liste von Issues an.</summary>
  TAtlasBulkRun = class
  public const
    /// <summary>Höchstens so viele Issues ändert ein Aufruf von Run.</summary>
    cMaxIssues = cAtlasBulkMaxIssues;
  public
    /// <summary>Beendet AResult den Lauf, weil es jedes weitere Issue genauso träfe?</summary>
    class function EndsRun(const AResult: TAtlasTrackerWriteResult): Boolean; static;
    /// <summary>Wendet den geprüften Befehl ACheck auf die ersten cMaxIssues Issues von AKeys an und liefert je
    /// Kennung ein Ergebnis in derselben Reihenfolge; gilt der Befehl nicht, bleiben alle offen. ACall.TimeoutMs gilt
    /// je Issue. AStep (darf nil sein) läuft im Thread des Aufrufers nach jedem Issue mit dessen Stelle ab 0;
    /// ACancelled (darf nil sein) wird vor jedem Issue gefragt.</summary>
    class function Run(const ACommands: IAtlasTrackerBulkCommands; const ACall: TAtlasTrackerCall;
      const AKeys: TArray<string>; const ACheck: TAtlasCommandCheck; const AStep: TProc<Integer, TAtlasBulkItem>;
      const ACancelled: TFunc<Boolean>): TArray<TAtlasBulkItem>; static;
  end;

implementation

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Tracker.Issues.Contract.Ci;

const
  /// <summary>HTTP-Status 429: Das Abfragelimit ist überschritten.</summary>
  cTooManyRequests = 429;
  /// <summary>HTTP-Status 502: Ein Zwischenserver bekam vom Tracker keine brauchbare Antwort.</summary>
  cBadGateway = 502;
  /// <summary>HTTP-Status 504: Ein Zwischenserver bekam vom Tracker rechtzeitig keine Antwort. Dazwischen liegt 503:
  /// Der Tracker ist überlastet oder wird gewartet.</summary>
  cGatewayTimeout = 504;
  /// <summary>Daran erkennt man das Abfragelimit in GitHubs Text zu 403.</summary>
  cRateLimitText = 'rate limit';
  /// <summary>Protokollzeile zu einer Ausnahme beim Schreiben; nur die Klasse, die Meldung kann Namen aus dem
  /// Projekt enthalten.</summary>
  cLogFailed = 'Issues: Befehl auf mehrere Issues an einem Issue gescheitert (%s)';

/// <summary>Ist der Tracker gerade nicht erreichbar?</summary>
function IsUnreachable(const AResult: TAtlasTrackerWriteResult): Boolean;
begin
  Result := (AResult.Error in [TAtlasCiFetchError.Network, TAtlasCiFetchError.Timeout,
    TAtlasCiFetchError.Cancelled]) or ((AResult.Status >= cBadGateway) and (AResult.Status <= cGatewayTimeout));
end;

/// <summary>Wendet ACommand auf AItem an und trägt das Ergebnis ein. Bei einer Ausnahme des Anbieters ist offen, ob
/// schon etwas gesendet war.</summary>
procedure RunItem(const ACommands: IAtlasTrackerBulkCommands; const ACall: TAtlasTrackerCall; const ACommand: string;
  var AItem: TAtlasBulkItem);
begin
  try
    AItem := ACommands.RunCommand(ACall, AItem.Key, ACommand);
  except
    on E: Exception do
    begin
      TAtlasGuard.Log(Format(cLogFailed, [E.ClassName], TFormatSettings.Invariant));
      AItem := TAtlasBulkItem.Sent(AItem.Key, TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Network, 0, ''));
    end;
  end;
end;

{ TAtlasBulkRun }

class function TAtlasBulkRun.EndsRun(const AResult: TAtlasTrackerWriteResult): Boolean;
begin
  Result := (AResult.Error <> TAtlasCiFetchError.None) and (IsUnreachable(AResult) or
    (AResult.Status = TAtlasHttpStatus.cUnauthorized) or (AResult.Status = cTooManyRequests) or
    ((AResult.Status = TAtlasHttpStatus.cForbidden) and AResult.Message.ToLowerInvariant.Contains(cRateLimitText)));
end;

class function TAtlasBulkRun.Run(const ACommands: IAtlasTrackerBulkCommands; const ACall: TAtlasTrackerCall;
  const AKeys: TArray<string>; const ACheck: TAtlasCommandCheck; const AStep: TProc<Integer, TAtlasBulkItem>;
  const ACancelled: TFunc<Boolean>): TArray<TAtlasBulkItem>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AKeys));
  for mIndex := 0 to High(AKeys) do
  begin
    Result[mIndex] := TAtlasBulkItem.Create(AKeys[mIndex]);
  end;
  if not ACheck.Valid then
  begin
    Exit;
  end;
  for mIndex := 0 to High(Result) do
  begin
    if (mIndex = cMaxIssues) or (Assigned(ACancelled) and ACancelled()) then
    begin
      Break;
    end;
    RunItem(ACommands, ACall, ACheck.Answer.Text, Result[mIndex]);
    if Assigned(AStep) then
    begin
      AStep(mIndex, Result[mIndex]);
    end;
    if EndsRun(Result[mIndex].Result) then
    begin
      Break;
    end;
  end;
end;

end.
