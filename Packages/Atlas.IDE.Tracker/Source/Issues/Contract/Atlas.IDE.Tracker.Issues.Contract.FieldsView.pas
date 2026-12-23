/// <summary>Vertrag der Feldleiste im Fenster „Atlas-Issue“: Zeilen, Auswahl und Ereignisse.</summary>
/// <remarks>
/// Feldleiste im Reiter „Details“ (#2434): Die Steuerung gibt fertige Zeilen und eine fertige Auswahl hinein, die
/// Ansicht zeigt sie und meldet Klick, Suche und Antwort. Was ein Feld bedeutet und wie es geschrieben wird, weiß sie
/// nicht.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.FieldsView;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract;

type
  /// <summary>Eine Zeile der Leiste: Name des Felds und sein Wert.</summary>
  TAtlasIssueFieldRow = record
    /// <summary>ID des Felds, kommt in den Ereignissen zurück.</summary>
    Id: string;
    /// <summary>Name des Felds.</summary>
    Caption: string;
    /// <summary>Wert zum Anzeigen; beim leeren Feld der Text dafür.</summary>
    Text: string;
    /// <summary>Farbe des Werts (#rrggbb); '' ohne.</summary>
    Color: string;
    /// <summary>Person des Werts für Bild bzw. Initialen; Login leer = keine oder mehrere.</summary>
    Person: TAtlasTrackerUser;
    /// <summary>Kein Wert gesetzt: Text gedämpft und kursiv.</summary>
    IsEmpty: Boolean;
    /// <summary>Nur lesen: Schloss statt Pfeil, kein Klick.</summary>
    Locked: Boolean;
    /// <summary>Wird gerade geschrieben.</summary>
    Busy: Boolean;
    /// <summary>Tooltip: voller Wert bzw. Grund der Sperre.</summary>
    Hint: string;
    /// <summary>Meldung des Trackers unter dem Feld; '' ohne.</summary>
    Problem: string;
  end;

{$SCOPEDENUMS ON}
  /// <summary>Womit ein Feld bearbeitet wird: ein Wert, mehrere mit Häkchen, eine Zeile, mehrere Zeilen.</summary>
  TAtlasIssueFieldEditor = (Single, Multi, Line, Memo);
{$SCOPEDENUMS OFF}

  /// <summary>Ein Eintrag der Auswahl.</summary>
  TAtlasIssueFieldItem = record
    /// <summary>Kennung des Eintrags in der Antwort; '' = „Leer“.</summary>
    Id: string;
    Caption: string;
    /// <summary>Gedämpft dahinter, z. B. Anmeldename oder Board; '' ohne.</summary>
    Detail: string;
    /// <summary>Farbe (#rrggbb); '' ohne.</summary>
    Color: string;
    /// <summary>Person zum Eintrag für Bild bzw. Initialen; Login leer = keine (auch „Leer“).</summary>
    Person: TAtlasTrackerUser;
    /// <summary>Gewählt.</summary>
    Checked: Boolean;
  end;

  /// <summary>Auswahl bzw. Eingabe zu einem Feld.</summary>
  TAtlasIssueFieldPrompt = record
    FieldId: string;
    /// <summary>Name des Felds.</summary>
    Caption: string;
    Editor: TAtlasIssueFieldEditor;
    /// <summary>Zeile über der Liste („Erlaubte Übergänge“); '' ohne.</summary>
    Heading: string;
    Items: TArray<TAtlasIssueFieldItem>;
    /// <summary>Die Werte werden noch geladen.</summary>
    Loading: Boolean;
    /// <summary>Zeile unter der Liste: Fehler, „keine Werte“; '' ohne.</summary>
    Note: string;
    /// <summary>Hinweis im Suchfeld; '' = ohne Suchfeld.</summary>
    SearchHint: string;
    /// <summary>Die Suche fragt den Tracker (Events.Search), statt die Einträge zu filtern.</summary>
    Remote: Boolean;
    /// <summary>Remote: Kennung des ersten Treffers der letzten Suche; '' ohne Treffer und solange sie läuft.</summary>
    Hit: string;
    /// <summary>Line, Memo: Text beim Öffnen.</summary>
    Text: string;
    /// <summary>Line, Memo: Hinweis zur Schreibweise.</summary>
    InputHint: string;
    /// <summary>Beschriftung für „mit Kommentar“ (auch Strg+Klick); '' = nicht angeboten.</summary>
    CommentCaption: string;
  end;

  /// <summary>Antwort auf eine Auswahl bzw. Eingabe.</summary>
  TAtlasIssueFieldAnswer = record
    FieldId: string;
    /// <summary>Kennungen der gewählten Einträge; „Leer“ als einzelner Eintrag ''.</summary>
    Ids: TArray<string>;
    /// <summary>Line, Memo: eingegebener Text.</summary>
    Text: string;
    /// <summary>Vorher nach einem Kommentar fragen.</summary>
    WithComment: Boolean;
  end;

  /// <summary>Wünsche der Leiste an die Steuerung; nil = nichts.</summary>
  TAtlasIssueFieldsEvents = record
    /// <summary>Feld (ID) angeklickt: Die Steuerung antwortet mit ShowPrompt.</summary>
    Open: TProc<string>;
    /// <summary>Text im Suchfeld einer Auswahl mit Remote, nach einer kurzen Pause beim Tippen.</summary>
    Search: TProc<string>;
    /// <summary>Prüft eine Eingabe (Feld, Text) vor dem Schreiben: '' = in Ordnung, sonst der Grund.</summary>
    Check: TFunc<string, string, string>;
    /// <summary>Gewählt bzw. eingegeben; die Auswahl ist schon geschlossen.</summary>
    Answer: TProc<TAtlasIssueFieldAnswer>;
  end;

  /// <summary>Feldleiste im Reiter „Details“.</summary>
  IAtlasIssueFieldsView = interface
    ['{C1A94E37-68D5-4F02-B7E8-3D5A90F62B14}']
    /// <summary>Zeilen zeigen; eine offene Auswahl bleibt offen.</summary>
    procedure ShowRows(const ARows: TArray<TAtlasIssueFieldRow>);
    /// <summary>Statt der Zeilen einen Hinweis zeigen (lädt, Fehler); '' = Leiste leeren.</summary>
    procedure ShowNote(const AText: string);
    /// <summary>Auswahl zu APrompt.FieldId öffnen; ist sie schon offen, Einträge und Hinweis auffrischen.</summary>
    procedure ShowPrompt(const APrompt: TAtlasIssueFieldPrompt);
    /// <summary>Offene Auswahl ohne Antwort schließen.</summary>
    procedure ClosePrompt;
    /// <summary>Lesezugriff für Events.</summary>
    function GetEvents: TAtlasIssueFieldsEvents;
    /// <summary>Schreibzugriff für Events.</summary>
    procedure SetEvents(const AEvents: TAtlasIssueFieldsEvents);
    /// <summary>Wünsche der Leiste.</summary>
    property Events: TAtlasIssueFieldsEvents read GetEvents write SetEvents;
  end;

implementation

end.
