/// <summary>KI-Protokoll zwischen Protokoll und Fenster: Einträge, Zahlen und der Zugang des Fensters.</summary>
/// <remarks>
/// KI-Protokoll (#2049) zwischen Protokoll und Fenster: Einträge, Zahlen, Gründe gegen das Zurücknehmen und der
/// geänderte Zeilenblock als Datensätze, dazu der Zugang, über den das Fenster „Atlas-KI-Protokoll“ liest und handelt
/// (Atlas.IDE.Assistants.Access.Internals.LogActions). Den Assistenten eines Eintrags nennen Client und
/// Session.</remarks>
unit Atlas.IDE.Assistants.Access.Contract.Log;

interface

{$SCOPEDENUMS ON}

type
  /// <summary>Geänderter Zeilenblock einer Änderung (bilden, zurücknehmen und anzeigen: TAtlasEditChanges).
  /// </summary>
  TAtlasEditChange = record
  public const
    /// <summary>So viele unveränderte Zeilen davor und danach gehören zur Umgebung.</summary>
    cContextLines = 2;
    /// <summary>Über so viele Zeichen (alter und neuer Block zusammen) werden die Texte nicht behalten.</summary>
    cMaxKeptChars = 200000;
  public
    /// <summary>Erste geänderte Zeile im Text nachher, ab 1.</summary>
    FirstLine: Integer;
    /// <summary>Zeilen des Blocks vorher (−) und nachher (+).</summary>
    Removed: Integer;
    Added: Integer;
    /// <summary>Alter und neuer Block samt Zeilenenden; leer, wenn Kept = False.</summary>
    OldText: string;
    NewText: string;
    /// <summary>Unveränderte Zeilen vor und nach dem Block (im Text vorher und nachher gleich).</summary>
    Before: string;
    After: string;
    /// <summary>Die Umgebung reicht bis zum Anfang bzw. Ende der Datei.</summary>
    AtStart: Boolean;
    AtEnd: Boolean;
    /// <summary>Die Texte des Blocks sind behalten (nicht zu groß).</summary>
    Kept: Boolean;
    /// <summary>Nichts geändert.</summary>
    function IsEmpty: Boolean;
    /// <summary>Letzte geänderte Zeile im Text nachher (bei einer reinen Löschung die Zeile davor, mindestens
    /// FirstLine).</summary>
    function LastLine: Integer;
  end;

  TAtlasAssistantsLogKind = (Edited, Refused, Held, Discarded, Build, Question, Reverted);

  /// <summary>Warum sich ein Eintrag nicht zurücknehmen lässt.</summary>
  TAtlasLogRevertBlock = (None, NoChange, AlreadyReverted, TooLarge, ChangedSince);

  TAtlasAssistantsLogEntry = record
    Id: Integer;
    /// <summary>Ortszeit.</summary>
    Time: TDateTime;
    Kind: TAtlasAssistantsLogKind;
    /// <summary>clientInfo.name des MCP-Clients; '' unbekannt.</summary>
    Client: string;
    /// <summary>Kennung des MCP-Prozesses (#2616); '' unbekannt.</summary>
    Session: string;
    /// <summary>Nummer des Assistenten in TAtlasAssistantSessions (Farbe); -1 unbekannt oder ohne Sessions.
    /// </summary>
    Assistant: Integer;
    /// <summary>Datei (Änderungen) bzw. Projekt (Build); '' bei Fragen.</summary>
    FileName: string;
    /// <summary>Methode an der Stelle aus der Gliederung; '' unbekannt.</summary>
    Method: string;
    /// <summary>Geänderter Zeilenblock (Edited, Held, Discarded, Reverted).</summary>
    Change: TAtlasEditChange;
    HasChange: Boolean;
    /// <summary>Ergebnis in Worten: Grund, Build-Ergebnis, Frage und Antwort.</summary>
    Detail: string;
    /// <summary>Edited: im Fenster zurückgenommen.</summary>
    Reverted: Boolean;
  end;

  /// <summary>Zahlen für die Kopfzeile.</summary>
  TAtlasAssistantsLogCounts = record
    Edits: Integer;
    Builds: Integer;
    Refused: Integer;
    Held: Integer;
    Questions: Integer;
    Discarded: Integer;
    Reverted: Integer;
  end;

  /// <summary>Qualifizierter Name der Methode an ALine (ab 1) in AFileName; '' unbekannt.</summary>
  TAtlasLogMethodAt = reference to function(const AFileName: string; ALine: Integer): string;

  IAtlasAssistantsLogAccess = interface
    ['{A8617E87-0B55-49B7-9F83-8549E65ABF4F}']
    /// <summary>Zählt jede Änderung des Protokolls.</summary>
    function Version: Integer;
    /// <summary>Einträge des Protokolls, älteste zuerst.</summary>
    function Entries: TArray<TAtlasAssistantsLogEntry>;
    /// <summary>Anzahl der Einträge je Art.</summary>
    function Counts: TAtlasAssistantsLogCounts;
    /// <summary>Zeit des ersten Eintrags seit dem letzten Leeren; 0 ohne.</summary>
    function Since: TDateTime;
    /// <summary>Zeilen des Unterschieds von AEntry.</summary>
    function EntryDiffLines(const AEntry: TAtlasAssistantsLogEntry): TArray<string>;
    /// <summary>Zeilen für den Unterschied aller Änderungen dieser Sitzung.</summary>
    function SessionDiffLines: TArray<string>;
    /// <summary>Protokoll leeren.</summary>
    procedure Clear;
    /// <summary>Lässt sich AEntry gegen den Text, den die IDE kennt, zurücknehmen? None, wenn ja.</summary>
    function RevertBlock(const AEntry: TAtlasAssistantsLogEntry): TAtlasLogRevertBlock;
    /// <summary>„Zurücknehmen“ für AEntry im Editorpuffer; False mit ABlock, wenn es nicht ging (None: Fehler beim
    /// Anwenden, steht in der Meldungsansicht).</summary>
    function Revert(const AEntry: TAtlasAssistantsLogEntry; out ABlock: TAtlasLogRevertBlock): Boolean;
  end;

implementation

uses
  System.Math;

{ TAtlasEditChange }

function TAtlasEditChange.IsEmpty: Boolean;
begin
  Result := (Removed = 0) and (Added = 0);
end;

function TAtlasEditChange.LastLine: Integer;
begin
  Result := Max(FirstLine, FirstLine + Added - 1);
end;

end.
