/// <summary>Vertrag zwischen Modulen: eine Notiz an ein Issue weitergeben.</summary>
/// <remarks>
/// Vertrag zwischen Modulen (#3336, Modulregeln 6 und 9): eine Notiz an einer Codezeile als neues Issue oder als
/// Kommentar an ein Issue weitergeben. Der Tracker stellt dafür über seinen Scope ein IAtlasIssueHandoff bereit,
/// solange „Meine Issues“ läuft; das Modul Lesezeichen reicht die Notiz mit ihrer Stelle und löscht sie nach der
/// Rückmeldung. So kennen sich die Module nicht; fehlt der Tracker, fehlen nur diese Befehle. Texte (Titel, Stelle,
/// Branch, Commit) und Dialoge gehören dem Tracker, gesendet wird nur dort und nur auf Knopfdruck. Wer Rückmeldungen
/// angibt, ruft beim Abmelden Forget (Regel 3). Nur Typen und Interfaces, kein Code; alle Aufrufe im Hauptthread der
/// IDE.</remarks>
unit Atlas.IDE.Base.Foundation.IssueHandoff;

interface

uses
  System.SysUtils;

type
  /// <summary>Eine Notiz mit ihrer Stelle.</summary>
  TAtlasIssueHandoffNote = record
    /// <summary>Projektdatei, zu der die Notiz gehört; bestimmt Tracker und Arbeitskopie.</summary>
    Project: string;
    /// <summary>Text der Notiz, ein- oder mehrzeilig.</summary>
    Text: string;
    /// <summary>Vollständiger Pfad der Datei.</summary>
    FileName: string;
    /// <summary>Zeile, 0-basiert; -1, wenn die Stelle nicht mehr bekannt ist.</summary>
    Line: Integer;
    /// <summary>Methode um die Zeile (TKunde.Runde); '' außerhalb einer Methode.</summary>
    Method: string;
    /// <summary>Codezeile, wie sie jetzt dasteht; hat sie sich bis zum Anlegen geändert, bleibt der Code
    /// unverändert.</summary>
    LineText: string;
  end;

  /// <summary>Ein Issue zur Auswahl.</summary>
  TAtlasIssueHandoffIssue = record
    /// <summary>Kennung wie im Tracker: "#753" (GitHub), "ATL-123" (YouTrack).</summary>
    Key: string;
    /// <summary>Titel des Issues.</summary>
    Title: string;
  end;

  /// <summary>Stellt der Tracker bereit: Notizen an Issues weitergeben.</summary>
  IAtlasIssueHandoff = interface
    ['{BD7F6A65-2A1A-4D68-8100-F175B8CCF0B5}']
    /// <summary>„Issue anlegen …“ möglich: Funktion an und für AProject oder persönlich ein Tracker eingerichtet?
    /// </summary>
    function CanCreate(const AProject: string): Boolean;
    /// <summary>Kommentare möglich: Issue-Fenster an, und Atlas darf im Tracker von AProject schreiben?</summary>
    function CanComment(const AProject: string): Boolean;
    /// <summary>Dialog „Issue anlegen“ mit ANote; ACreated nur, wenn das Issue angelegt ist.</summary>
    procedure CreateIssue(const ANote: TAtlasIssueHandoffNote; const ACreated: TProc);
    /// <summary>Bekannte Issues im Tracker von AProject zur Auswahl (Meine Issues, zuletzt geöffnete), ohne Netz.
    /// </summary>
    function KnownIssues(const AProject: string): TArray<TAtlasIssueHandoffIssue>;
    /// <summary>Issue AKey im Issue-Fenster öffnen, ANote als Entwurf im Kommentarfeld; AKey leer: der Tracker fragt
    /// nach der Kennung. ASent nur, wenn der Kommentar gesendet ist.</summary>
    procedure CommentIssue(const AKey: string; const ANote: TAtlasIssueHandoffNote; const ASent: TProc);
    /// <summary>Alle Rückmeldungen vergessen (das Modul des Aufrufers meldet sich ab); Entwürfe im Fenster bleiben.
    /// </summary>
    procedure Forget;
  end;

implementation

end.
