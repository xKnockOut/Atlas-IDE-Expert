/// <summary>Version (YouTrack) bzw. Meilenstein (GitHub) eines Tracker-Projekts mit Datum und Zahlen.</summary>
/// <remarks>
/// Was Kachel und Dialoge von einer Version zeigen (offen, erledigt, blockiert). Unbekannte Zahlen sind cUnknown,
/// nie 0.
/// Lesen, Verschieben und Veröffentlichen steht in Atlas.IDE.Tracker.Issues.Internals.VersionsAccess.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.Versions;

interface

type
{$SCOPEDENUMS ON}
  /// <summary>Version (YouTrack) oder Meilenstein (GitHub); bestimmt die Texte.</summary>
  TAtlasTrackerVersionKind = (Version, Milestone);
{$SCOPEDENUMS OFF}

  /// <summary>Zahlen einer Version. Blocked ist Teil von Open.</summary>
  TAtlasTrackerVersionCounts = record
  public const
    /// <summary>Anzahl nicht bekannt.</summary>
    cUnknown = -1;
  public
    /// <summary>Offene Issues samt blockierten.</summary>
    Open: Integer;
    /// <summary>Erledigte Issues.</summary>
    Done: Integer;
    /// <summary>Offene Issues, die von einem offenen Issue abhängen.</summary>
    Blocked: Integer;
    /// <summary>Nur ein Teil der offenen Issues gelesen: „mindestens Blocked“.</summary>
    BlockedAtLeast: Boolean;
    /// <summary>Alles unbekannt.</summary>
    class function Unknown: TAtlasTrackerVersionCounts; static;
    /// <summary>Open und Done bekannt?</summary>
    function Known: Boolean;
    /// <summary>Open + Done; 0, wenn unbekannt.</summary>
    function Total: Integer;
  end;

  /// <summary>Eine Version bzw. ein Meilenstein.</summary>
  TAtlasTrackerVersion = record
    /// <summary>YouTrack: Id des Werts; GitHub: Nummer des Meilensteins.</summary>
    Id: string;
    /// <summary>Name der Version bzw. Titel des Meilensteins.</summary>
    Name: string;
    /// <summary>Tag des Releases ohne Uhrzeit; 0 = ohne.</summary>
    ReleaseDate: TDateTime;
    /// <summary>Als veröffentlicht markiert bzw. geschlossen.</summary>
    Released: Boolean;
    /// <summary>Im Tracker archiviert (nur YouTrack).</summary>
    Archived: Boolean;
    /// <summary>Reihenfolge im Tracker (YouTrack ordinal, GitHub Nummer).</summary>
    Ordinal: Integer;
    /// <summary>Seite im Browser; '' ohne.</summary>
    Page: string;
    /// <summary>Zahlen; unbekannt, solange nicht gezählt wurde.</summary>
    Counts: TAtlasTrackerVersionCounts;
  end;

implementation

{ TAtlasTrackerVersionCounts }

class function TAtlasTrackerVersionCounts.Unknown: TAtlasTrackerVersionCounts;
begin
  Result.Open := cUnknown;
  Result.Done := cUnknown;
  Result.Blocked := cUnknown;
  Result.BlockedAtLeast := False;
end;

function TAtlasTrackerVersionCounts.Known: Boolean;
begin
  Result := (Open >= 0) and (Done >= 0);
end;

function TAtlasTrackerVersionCounts.Total: Integer;
begin
  Result := 0;
  if Known then
  begin
    Result := Open + Done;
  end;
end;

end.
