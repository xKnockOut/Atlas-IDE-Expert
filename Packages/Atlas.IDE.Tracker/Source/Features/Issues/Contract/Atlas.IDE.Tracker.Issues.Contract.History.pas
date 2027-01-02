/// <summary>Vertrag des Reiters „Verlauf“: Änderungen eines Issues lesen und zeigen.</summary>
/// <remarks>
/// Reiter „Verlauf“ im Fenster „Atlas-Issue“ (#2451): Änderungen an Feldern, Verknüpfungen, Anhängen und Sprint sowie
/// Kommentare, neueste zuerst und seitenweise. Anbieter setzen IAtlasTrackerHistory um; gefragt wird mit Supports. Die
/// Ansicht bekommt fertige Zeilen.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.History;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>Art einer Änderung.</summary>
  TAtlasIssueActivityKind = (
    /// <summary>Feld des Projekts (Field nennt es).</summary>
    Field,
    /// <summary>Label (GitHub).</summary>
    LabelName,
    /// <summary>Zuständig (GitHub).</summary>
    Assignee,
    /// <summary>Meilenstein (GitHub).</summary>
    Milestone,
    /// <summary>Geschlossen (Added: Grund, falls bekannt).</summary>
    Closed,
    /// <summary>Wieder geöffnet.</summary>
    Reopened,
    /// <summary>Verknüpfung (Field: Beziehung, Werte: Kennungen).</summary>
    Link,
    /// <summary>Erwähnt von einem anderen Issue bzw. Pull Request (GitHub).</summary>
    Mention,
    /// <summary>Anhang.</summary>
    Attachment,
    /// <summary>Sprint.</summary>
    Sprint,
    /// <summary>Titel.</summary>
    Summary,
    /// <summary>Beschreibung.</summary>
    Description,
    /// <summary>Kommentar (Added: Text; nur Removed: gelöscht).</summary>
    Comment);
{$SCOPEDENUMS OFF}

  /// <summary>Eine Änderung.</summary>
  TAtlasIssueActivity = record
    Kind: TAtlasIssueActivityKind;
    /// <summary>Name des Felds bzw. der Beziehung wie beim Tracker; '' sonst.</summary>
    Field: string;
    /// <summary>Zeitpunkt (UTC).</summary>
    Time: TDateTime;
    /// <summary>Wer geändert hat; Login '' unbekannt.</summary>
    Author: TAtlasTrackerUser;
    /// <summary>Neue und entfernte Werte als Text, je Wert gekürzt.</summary>
    Added: TArray<string>;
    Removed: TArray<string>;
  end;

  /// <summary>Eine Seite des Verlaufs, neueste zuerst.</summary>
  TAtlasIssueActivityPage = record
    Items: TArray<TAtlasIssueActivity>;
    /// <summary>Stelle für die nächste, ältere Seite; '' am Ende.</summary>
    Cursor: string;
    /// <summary>Der Tracker hat mehr geliefert, als Atlas liest: Es fehlen Einträge.</summary>
    Truncated: Boolean;
  end;

  /// <summary>Verlauf eines Issues lesen (#2451); optional am Anbieter. Im Hintergrund, höchstens ACall.TimeoutMs.
  /// </summary>
  IAtlasTrackerHistory = interface
    ['{8D3F5C20-71BE-4A96-8C4D-E02B6F9A7D51}']
    /// <summary>Seite des Verlaufs von AKey ab ACursor ('' = neueste).</summary>
    function ReadHistory(const ACall: TAtlasTrackerCall; const AKey, ACursor: string;
      out APage: TAtlasIssueActivityPage): TAtlasTrackerWriteResult;
  end;

  /// <summary>Eine Zeile im Reiter „Verlauf“.</summary>
  TAtlasIssueActivityRow = record
    /// <summary>Zeitpunkt (UTC); die Ansicht zeigt ihn relativ, im Tooltip genau.</summary>
    Time: TDateTime;
    /// <summary>Person, die geändert hat.</summary>
    Author: TAtlasTrackerUser;
    /// <summary>Was geändert wurde, z. B. der Name des Felds oder „Anhang“.</summary>
    What: string;
    /// <summary>Alter Wert, durchgestrichen; '' ohne.</summary>
    Before: string;
    /// <summary>Neuer Wert; '' ohne.</summary>
    After: string;
  end;

  /// <summary>Gezeigter Verlauf.</summary>
  TAtlasIssueHistoryShown = record
    Rows: TArray<TAtlasIssueActivityRow>;
    /// <summary>Filter „nur Felder“ gewählt.</summary>
    OnlyFields: Boolean;
    /// <summary>„Ältere …“ anbieten.</summary>
    HasOlder: Boolean;
    /// <summary>Ältere werden gerade geladen.</summary>
    Loading: Boolean;
    /// <summary>Jetzt (UTC) für relative Zeiten.</summary>
    Now: TDateTime;
    /// <summary>Hinweis unter der Liste (Fehler, abgeschnitten); '' ohne.</summary>
    Note: string;
  end;

  /// <summary>Wünsche des Reiters; nil = nichts.</summary>
  TAtlasIssueHistoryEvents = record
    /// <summary>Filter gewechselt: True = nur Felder.</summary>
    Filter: TProc<Boolean>;
    /// <summary>„Ältere …“ angeklickt.</summary>
    Older: TProc;
  end;

  /// <summary>Inhalt des Reiters „Verlauf“.</summary>
  IAtlasIssueHistoryView = interface
    ['{F27C61B9-0E4A-4D38-95A3-6B18D7C052EF}']
    /// <summary>Verlauf wird geladen: Zeile statt Liste.</summary>
    procedure ShowLoading;
    /// <summary>Nur einen Hinweis zeigen (Fehler, kein Verlauf); '' = leer.</summary>
    procedure ShowNote(const AText: string);
    /// <summary>Verlauf zeigen; beim Nachladen älterer Einträge bleibt der Bildlauf stehen. Ohne Zeilen steht
    /// währenddessen „wird geladen“ da, und der Filter bleibt bedienbar.</summary>
    procedure ShowHistory(const AShown: TAtlasIssueHistoryShown);
    /// <summary>Lesezugriff für Events.</summary>
    function GetEvents: TAtlasIssueHistoryEvents;
    /// <summary>Schreibzugriff für Events.</summary>
    procedure SetEvents(const AEvents: TAtlasIssueHistoryEvents);
    /// <summary>Wünsche des Reiters.</summary>
    property Events: TAtlasIssueHistoryEvents read GetEvents write SetEvents;
  end;

implementation

end.
