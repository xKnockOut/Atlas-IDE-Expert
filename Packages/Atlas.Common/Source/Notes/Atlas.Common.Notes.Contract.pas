/// <summary>Persönliche Notizen und Lesezeichen des Plugins, wie der Server sie liest (get_notes, #3335).</summary>
/// <remarks>
/// Framework-Feature Notes: Der Server liest die Ablage des Plugins nur, er schreibt sie nie. Notizen (#545) liegen je
/// Projekt im Notizbuch unter %LOCALAPPDATA%\Atlas\Notes, Lesezeichen (#622, #1104) neben der Projektdatei
/// (.atlas-bookmarks.json lokal, atlas-bookmarks.json für das Team). Beide merken sich ihre Zeile mit Methode und
/// Zeilentext (Atlas.Text.Anchors.Method) und werden vor der Ausgabe gegen den Text auf der Platte neu verankert.
/// </remarks>
unit Atlas.Common.Notes.Contract;

interface

uses
  Atlas.Text.Anchors.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>Persönliche Notiz (#545) oder Lesezeichen (#622, #1104).</summary>
  TCodeMarkKind = (
    Note,
    Bookmark);
{$SCOPEDENUMS OFF}

  /// <summary>Arten, die get_notes liefern soll.</summary>
  TCodeMarkKinds = set of TCodeMarkKind;

  /// <summary>Eine Notiz oder ein Lesezeichen an einer Codezeile.</summary>
  TCodeMark = record
    Kind: TCodeMarkKind;
    /// <summary>Kennung aus der Ablage (GUID ohne Klammern).</summary>
    Id: string;
    /// <summary>Absoluter Pfad der Datei.</summary>
    FileName: string;
    /// <summary>Text der Notiz (Zeilen mit #10 getrennt) bzw. Name des Lesezeichens ('' bei schnellen ohne Namen).
    /// </summary>
    Text: string;
    /// <summary>Zeile (0-basiert), Zeilentext mit Nachbarn und Methode.</summary>
    Anchor: TAtlasMethodAnchor;
    /// <summary>Angelegt (UTC); 0 ohne Angabe.</summary>
    Created: TDateTime;
    /// <summary>Notiz verwaist bzw. Lesezeichen nicht gefunden; Anchor.Line ist dann die letzte bekannte Zeile.
    /// </summary>
    Orphaned: Boolean;
    /// <summary>Lesezeichen aus der Datei für das Team (eingecheckt, nicht privat).</summary>
    Shared: Boolean;
    /// <summary>Symbol um die Zeile aus dem Index (TFoo.Bar), bei Orphaned die Methode aus dem Anker; '' ohne.
    /// </summary>
    Symbol: string;
    /// <summary>Zeile, 0-basiert.</summary>
    function Line: Integer;
  end;

  /// <summary>Notizen eines Projekts aus seinem Notizbuch.</summary>
  TCodeMarkBook = record
    /// <summary>Pfad der Projektdatei, zu der das Notizbuch gehört.</summary>
    Project: string;
    Marks: TArray<TCodeMark>;
  end;

  /// <summary>Auswahl für get_notes; leere Texte filtern nicht.</summary>
  TCodeMarkFilter = record
    /// <summary>Nur Dateien dieser Unit (Name ohne .pas, Groß-/Kleinschreibung egal).</summary>
    UnitName: string;
    /// <summary>Nur diese Datei (absoluter Pfad).</summary>
    FileName: string;
    /// <summary>Nur innerhalb dieses Symbols: gleicher Name, ein Mitglied davon oder der einfache Name einer Methode.
    /// </summary>
    Symbol: string;
    Kinds: TCodeMarkKinds;
    /// <summary>Verwaiste Notizen und nicht gefundene Lesezeichen mitliefern.</summary>
    IncludeOrphaned: Boolean;
  end;

  /// <summary>Was get_notes gefunden hat, für klare Sätze statt leerer Listen.</summary>
  TCodeMarkSources = record
    /// <summary>mcp.notes: Notizen gehen hinaus.</summary>
    NotesEnabled: Boolean;
    /// <summary>Mindestens ein Notizbuch zu einem Projekt unter der Wurzel.</summary>
    NoteBookFound: Boolean;
    /// <summary>Mindestens eine Lesezeichen-Datei neben einer Projektdatei.</summary>
    BookmarkFileFound: Boolean;
  end;

implementation

{ TCodeMark }

function TCodeMark.Line: Integer;
begin
  Result := Anchor.Anchor.Line;
end;

end.
