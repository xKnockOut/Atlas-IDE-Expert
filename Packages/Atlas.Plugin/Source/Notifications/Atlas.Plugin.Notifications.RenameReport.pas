/// <summary>Wohin der Ausgang eines Umbenennens gemeldet wird: Meldungsansicht, Benachrichtigungszentrale und
/// atlas.log.</summary>
/// <remarks>
/// Wohin der Ausgang eines Umbenennens gemeldet wird (#3433): Symbol umbenennen, Unit umbenennen und Code-Aktionen
/// mit Vorschau. Die Zeile in der Meldungsansicht allein bleibt unbemerkt, wenn die Ansicht geschlossen oder verdeckt
/// ist: Fehler und „nichts geändert“ kommen zusätzlich in die Benachrichtigungszentrale (Quelle "rename") mit
/// „Meldungen öffnen“. Jeder Ausgang steht mit Kennung in atlas.log (ohne Namen, #1478).
/// </remarks>
unit Atlas.Plugin.Notifications.RenameReport;

interface

{$SCOPEDENUMS ON}

uses
  System.SysUtils;

type
  /// <summary>Ausgang eines Umbenennens.</summary>
  TAtlasRenameOutcome = (
    /// <summary>Abgebrochen im Dialog oder in der Vorschau.</summary>
    Cancelled,
    /// <summary>Kein Server.</summary>
    NoServer,
    /// <summary>Kein Symbol am Cursor bzw. der Server ändert nichts.</summary>
    Nothing,
    /// <summary>Neuer Name leer oder gleich dem alten.</summary>
    Unchanged,
    /// <summary>Der Server meldet einen Fehler.</summary>
    ServerFailed,
    /// <summary>Übernehmen der Änderungen gescheitert.</summary>
    ApplyFailed,
    /// <summary>Umbenannt bzw. übernommen.</summary>
    Done);

  /// <summary>Art der Benachrichtigung: keine, Hinweis oder Warnung.</summary>
  TAtlasRenameNotice = (None, Info, Warning);

  TAtlasRenameReport = class
  public
    /// <summary>Zeile in der Meldungsansicht (alles außer Abbrechen).</summary>
    class function Listed(AOutcome: TAtlasRenameOutcome): Boolean; static;
    /// <summary>Benachrichtigung: Warnung bei Fehlern, Hinweis bei „nichts geändert“, sonst keine.</summary>
    class function Notice(AOutcome: TAtlasRenameOutcome): TAtlasRenameNotice; static;
    /// <summary>Kennung für atlas.log, z. B. "rename: no-server".</summary>
    class function LogId(AOutcome: TAtlasRenameOutcome): string; static;
    /// <summary>Ausgang melden: AText als Zeile über AMessage (außer bei Abbrechen), Fehler und „nichts geändert“
    /// zusätzlich als Benachrichtigung mit dem Titel ATitle und, wenn AOpenMessages gesetzt ist, dem Knopf
    /// „Meldungen öffnen“; die Kennung in atlas.log.</summary>
    class procedure Report(AOutcome: TAtlasRenameOutcome; const ATitle, AText: string; const AMessage: TProc<string>;
      const AOpenMessages: TProc); static;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Notifications.Contract,
  Atlas.Plugin.Notifications.Center,
  Atlas.Plugin.Notifications.Sources,
  Atlas.Plugin.Notifications.Strings;

{ TAtlasRenameReport }

class function TAtlasRenameReport.Listed(AOutcome: TAtlasRenameOutcome): Boolean;
begin
  Result := AOutcome <> TAtlasRenameOutcome.Cancelled;
end;

class function TAtlasRenameReport.Notice(AOutcome: TAtlasRenameOutcome): TAtlasRenameNotice;
begin
  case AOutcome of
    TAtlasRenameOutcome.NoServer, TAtlasRenameOutcome.ServerFailed, TAtlasRenameOutcome.ApplyFailed:
      Result := TAtlasRenameNotice.Warning;
    TAtlasRenameOutcome.Nothing, TAtlasRenameOutcome.Unchanged:
      Result := TAtlasRenameNotice.Info;
  else
    Result := TAtlasRenameNotice.None;
  end;
end;

class function TAtlasRenameReport.LogId(AOutcome: TAtlasRenameOutcome): string;
const
  cIds: array[TAtlasRenameOutcome] of string = ('cancelled', 'no-server', 'empty-edit', 'unchanged',
    'server-failed', 'apply-failed', 'done');
begin
  Result := 'rename: ' + cIds[AOutcome];
end;

class procedure TAtlasRenameReport.Report(AOutcome: TAtlasRenameOutcome; const ATitle, AText: string;
  const AMessage: TProc<string>; const AOpenMessages: TProc);
var
  mSeverity: TAtlasNotificationSeverity;
  mActions: TArray<TAtlasNotificationAction>;
begin
  TAtlasGuard.Log(LogId(AOutcome));
  if Listed(AOutcome) and (AText <> '') and Assigned(AMessage) then
  begin
    AMessage(AText);
  end;
  case Notice(AOutcome) of
    TAtlasRenameNotice.Info:
      mSeverity := TAtlasNotificationSeverity.Info;
    TAtlasRenameNotice.Warning:
      mSeverity := TAtlasNotificationSeverity.Warning;
  else
    Exit;
  end;
  mActions := nil;
  if Assigned(AOpenMessages) then
  begin
    SetLength(mActions, 1);
    mActions[0] := TAtlasNotificationCenter.Action(
      TAtlasNotificationsStrings.Text(TAtlasNotificationsTextId.NotificationsOpenMessages), AOpenMessages);
  end;
  TAtlasNotificationCenter.Default.Notify(TAtlasNotificationSources.cRename, mSeverity, ATitle, AText, mActions);
end;

end.
