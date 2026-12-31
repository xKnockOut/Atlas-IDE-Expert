/// <summary>Verträge zwischen Melder und Dialog für „Fehlalarm melden …“; nur Typen.</summary>
/// <remarks>
/// Verträge zwischen dem Melder (Adapter) und dem Dialog für „Fehlalarm melden …“ (#2604); nur Typen, kein Code und
/// kein VCL. Der Melder holt den Fall vom Server und reicht ihn dem Dialog; der Dialog baut ihn auf Wunsch neu
/// (Namen ersetzen an/aus) und führt Zwischenablage, Datei und Browser über TAtlasFalseAlarmActions aus.</remarks>
unit Atlas.IDE.Rules.FalseAlarm.Contract;

interface

uses
  System.SysUtils;

type
  /// <summary>Antwort von atlas.server.minimalCase.</summary>
  TAtlasFalseAlarmCase = record
    /// <summary>Der Fall; ohne Treffer (FiresStill False) der unveränderte Text der Unit.</summary>
    Text: string;
    /// <summary>Die Regel schlägt im Fall an.</summary>
    FiresStill: Boolean;
    /// <summary>Der Fall ist kleiner als die Unit.</summary>
    Reduced: Boolean;
    Checks: Integer;
    OriginalLines: Integer;
    Lines: Integer;
    /// <summary>Zeile des Befunds im Fall (ab 0).</summary>
    FindingLine: Integer;
    FindingMessage: string;
    /// <summary>Routine des Befunds in der ungekürzten Unit (ein Name des Projekts).</summary>
    Routine: string;
  end;

  /// <summary>Was in das Issue kommt.</summary>
  TAtlasFalseAlarmDraft = record
    Rule: string;
    Found: TAtlasFalseAlarmCase;
    /// <summary>Namen des Projekts, Zeichenketten und Kommentare wurden ersetzt.</summary>
    NamesReplaced: Boolean;
    /// <summary>„Warum ist das ein Fehlalarm?“ vom Nutzer.</summary>
    Reason: string;
    /// <summary>Atlas-Version; '' = keine Zeile.</summary>
    Version: string;
    /// <summary>Gemeldet wird ein Muster in Unterdrückungen (#2614), kein einzelner Fall.</summary>
    Pattern: Boolean;
  end;

  /// <summary>Die Texte zum Fall (Zeile im Dialog, Issue-Text, Dateiname, Adresse der Issue-Seite); der Melder gibt sie
  /// dem Dialog mit, der sie nur anzeigt und weiterreicht.</summary>
  IAtlasFalseAlarmText = interface
    ['{4C0E5F5B-6A57-4E3B-9B43-0D8F1C2E7A19}']
    /// <summary>Im Fall schlägt die Regel an: Er lässt sich als Minimalfall anbieten.</summary>
    function HasCase(const AFound: TAtlasFalseAlarmCase): Boolean;
    /// <summary>Zeile über dem Fall im Dialog: Regel, Größe, Prüfungen.</summary>
    function Summary(const ARule: string; const AFound: TAtlasFalseAlarmCase): string;
    /// <summary>Text des Issues mit Fall (Markdown).</summary>
    function Body(const ADraft: TAtlasFalseAlarmDraft): string;
    /// <summary>Vorschlag für den Dateinamen beim Speichern (ohne Ordner).</summary>
    function FileName(const ARule: string): string;
    /// <summary>Adresse der Issue-Seite ABaseUrl mit title und body; die Kurzfassung, wenn die volle zu lang ist.
    /// </summary>
    function IssueUrl(const ABaseUrl: string; const ADraft: TAtlasFalseAlarmDraft): string;
  end;

  /// <summary>Antwort auf eine Anfrage nach einem Fall (Hauptthread, nur solange das Modul angemeldet ist);
  /// ASucceeded False: kein Server oder keine lesbare Antwort, AFound ist dann leer.</summary>
  TAtlasFalseAlarmDone = reference to procedure(const AFound: TAtlasFalseAlarmCase; ASucceeded: Boolean);

  /// <summary>Den Fall zum selben Befund noch einmal bauen, mit oder ohne ersetzte Namen.</summary>
  TAtlasFalseAlarmRebuild = reference to procedure(ANeutralize: Boolean; const ADone: TAtlasFalseAlarmDone);

  /// <summary>Was der Dialog zeigt.</summary>
  TAtlasFalseAlarmSession = record
    Rule: string;
    /// <summary>Atlas-Version für den Issue-Text.</summary>
    Version: string;
    /// <summary>Seite für neue Issues (welcomePage.help.reportUrl).</summary>
    ReportUrl: string;
    Found: TAtlasFalseAlarmCase;
    /// <summary>Texte zum Fall (Zeile, Issue-Text, Dateiname, Adresse).</summary>
    Text: IAtlasFalseAlarmText;
    /// <summary>Der Fall wurde mit ersetzten Namen gebaut.</summary>
    NamesReplaced: Boolean;
    /// <summary>nil = „Namen ersetzen“ lässt sich nicht umschalten.</summary>
    Rebuild: TAtlasFalseAlarmRebuild;
    /// <summary>Gemeldet wird ein Muster in Unterdrückungen (#2614): kein Fall und keine Namen zu ersetzen, nur der
    /// Grund.</summary>
    Pattern: Boolean;
    /// <summary>Vorbelegung von „Warum ist das ein Fehlalarm?“.</summary>
    Reason: string;
  end;

  /// <summary>Was der Dialog mit dem Rechner tut; die Shell des Moduls setzt es, Tests setzen eigene.</summary>
  TAtlasFalseAlarmActions = record
    /// <summary>Text in die Zwischenablage legen.</summary>
    CopyText: TProc<string>;
    /// <summary>Text als Datei speichern (Vorschlag für den Namen, Text); der Pfad der Datei, '' = nichts gespeichert.
    /// </summary>
    SaveText: TFunc<string, string, string>;
    /// <summary>Webadresse im Browser öffnen.</summary>
    OpenUrl: TProc<string>;
  end;

  /// <summary>Dialog zeigen; die Shell des Moduls ergänzt die Aktionen.</summary>
  TAtlasFalseAlarmShow = reference to procedure(const ASession: TAtlasFalseAlarmSession);

implementation

end.
