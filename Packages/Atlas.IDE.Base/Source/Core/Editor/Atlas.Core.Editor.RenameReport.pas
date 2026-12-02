unit Atlas.Core.Editor.RenameReport;

// Wohin der Ausgang eines Umbenennens gemeldet wird (#3433), ohne VCL und Open Tools API. Die Zeile in der
// Meldungsansicht allein bleibt unbemerkt, wenn die Ansicht geschlossen oder verdeckt ist: Fehler und „nichts
// geändert“ kommen zusätzlich in die Benachrichtigungszentrale. Jeder Ausgang hat eine Kennung für atlas.log
// (ohne Namen, #1478).

interface

{$SCOPEDENUMS ON}

type
  /// <summary>Ausgang eines Umbenennens (Symbol, Unit, Code-Aktion mit Vorschau).</summary>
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
    /// <summary>Umbenannt.</summary>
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
  end;

implementation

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

end.
