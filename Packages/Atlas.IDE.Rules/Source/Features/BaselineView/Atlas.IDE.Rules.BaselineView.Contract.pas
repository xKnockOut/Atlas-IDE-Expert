/// <summary>Verträge für die Ansicht „Baseline“ (#2606) im Modul Prüfregeln; nur Typen, kein Code und kein
/// VCL.</summary>
/// <remarks>
/// Der Server bewertet die Baseline des Projekts (AtlasServer --baseline-report): Einträge je Regel, Datei und
/// Routine, davon automatisch behebbar und welche zu keinem Treffer mehr passen. Das Modul liest die Antwort als
/// TAtlasBaselineReport, macht daraus über IAtlasBaselineView die Zeilen der Tabelle, die Schätzung des Aufwands, den
/// Text für Aufgaben und den Verlauf und reicht beides dem Fenster. Das Fenster zeigt nur an: Texte kommen aus
/// IAtlasBaselineView, was ein Klick auslöst, führt die Shell über TAtlasBaselineViewActions aus.</remarks>
unit Atlas.IDE.Rules.BaselineView.Contract;

interface

uses
  System.SysUtils;

type
{$SCOPEDENUMS ON}
  /// <summary>Wie viel Arbeit ein Eintrag macht, nach dem, was --fix tun würde: keine Korrektur, Korrektur mit Auswahl
  /// (mehrere Möglichkeiten oder zu unsicher für --fix), sichere Korrektur.</summary>
  TAtlasBaselineEffort = (None, Choice, Safe);

  /// <summary>Ebene einer Zeile der Tabelle: Regel, darunter Dateien, darunter Routinen.</summary>
  TAtlasBaselineRowKind = (Rule, SourceFile, Routine);
{$SCOPEDENUMS OFF}

  /// <summary>Einträge einer Regel in einer Routine einer Datei (eine Gruppe des Berichts).</summary>
  TAtlasBaselineGroup = record
    Path: string;
    Routine: string;
    /// <summary>Zeile ab 1 des ersten Treffers; 0, wenn der Eintrag zu keinem Treffer mehr passt.</summary>
    Line: Integer;
    Count: Integer;
    /// <summary>Davon automatisch behebbar, so wie --fix ohne Baseline sie behebt.</summary>
    Fixable: Integer;
    /// <summary>Davon mit irgendeiner Korrektur (also auch die, die --fix nicht allein macht).</summary>
    WithFix: Integer;
    /// <summary>Kein Treffer mehr: Code geändert, Regel abgeschaltet oder Datei weg.</summary>
    Absent: Boolean;
  end;

  TAtlasBaselineRule = record
    Rule: string;
    Entries: Integer;
    Fixable: Integer;
    WithFix: Integer;
    /// <summary>Einträge ohne Treffer (gehören zu Entries).</summary>
    Absent: Integer;
    Files: Integer;
    Groups: TArray<TAtlasBaselineGroup>;
  end;

  TAtlasBaselineReport = record
    Entries: Integer;
    Fixable: Integer;
    Absent: Integer;
    /// <summary>Compilermeldungen (#530), nicht Teil des Berichts.</summary>
    Compiler: Integer;
    Files: Integer;
    Rules: TArray<TAtlasBaselineRule>;
  end;

  /// <summary>Größe der Baseline einer Regel in einem Messpunkt des Projektverlaufs.</summary>
  TAtlasBaselineRuleSize = record
    Rule: string;
    Count: Integer;
  end;

  /// <summary>Ein Messpunkt des Projektverlaufs: Zeit (lokal, als Text), Build und Größe der Baseline. Rules ist leer
  /// bei älteren Punkten, die nur die Gesamtzahl kennen.</summary>
  TAtlasBaselineHistoryPoint = record
    When: string;
    Build: Integer;
    Total: Integer;
    Rules: TArray<TAtlasBaselineRuleSize>;
  end;

  /// <summary>Summen der Ansicht für Kopfzeile und Knöpfe.</summary>
  TAtlasBaselineTotals = record
    Entries: Integer;
    Rules: Integer;
    Files: Integer;
    Fixable: Integer;
    Absent: Integer;
    Compiler: Integer;
  end;

  /// <summary>Eine sichtbare Zeile der Tabelle mit den fertigen Texten der Spalten.</summary>
  TAtlasBaselineRow = record
    Kind: TAtlasBaselineRowKind;
    /// <summary>Einrückung: 0 Regel, 1 Datei, 2 Routine.</summary>
    Level: Integer;
    Rule: string;
    /// <summary>Pfad wie in der Baseline (relativ zum Projekt); leer in der Zeile einer Regel.</summary>
    Path: string;
    Routine: string;
    /// <summary>Zeile des ersten Treffers ab 1 (Datei: der erste ihrer Routinen); 0 = es gibt keinen Treffer.</summary>
    Line: Integer;
    Expandable: Boolean;
    Expanded: Boolean;
    Name: string;
    Entries: string;
    Fixable: string;
    Files: string;
    Effort: string;
  end;

  /// <summary>Was das Fenster von der Auswertung zeigt (umgesetzt von TAtlasBaselineViewModel in
  /// Internals.Report); das Fenster liest nur.</summary>
  IAtlasBaselineView = interface
    ['{2D6A9B41-7C03-4E58-9A1F-B5E83D70C246}']
    /// <summary>Summen über die ganze Baseline.</summary>
    function Totals: TAtlasBaselineTotals;
    /// <summary>Zeile über der Tabelle: Einträge, Regeln, Dateien, davon automatisch behebbar.</summary>
    function Summary: string;
    /// <summary>Anzahl der sichtbaren Zeilen der Tabelle.</summary>
    function RowCount: Integer;
    /// <summary>Sichtbare Zeile AIndex der Tabelle.</summary>
    function Row(AIndex: Integer): TAtlasBaselineRow;
    /// <summary>Zeile auf- oder zuklappen; nichts bei einer Zeile ohne Untergeordnetes.</summary>
    procedure Toggle(AIndex: Integer);
    /// <summary>Alle Zeilen aufklappen.</summary>
    procedure ExpandAll;
    /// <summary>Alle Zeilen zuklappen.</summary>
    procedure CollapseAll;
    /// <summary>Einzelheiten der Zeile für das Feld unter der Tabelle: die Schätzung in Zahlen.</summary>
    function Detail(AIndex: Integer): string;
    /// <summary>Zeilen des Verlaufs der Regel ARule ('' = Gesamtzahl).</summary>
    function History(const ARule: string): TArray<string>;
    /// <summary>Text für Aufgaben (Markdown) je Regel und Package für die Regeln ARules (leer = alle).</summary>
    function Tasks(const ARules: TArray<string>): string;
  end;

  /// <summary>Was ein Klick im Fenster auslöst; die Shell des Moduls setzt es, Tests setzen eigene.</summary>
  TAtlasBaselineViewActions = record
    /// <summary>Neu auswerten.</summary>
    Refresh: TProc;
    /// <summary>Alles automatisch Behebbare der Regeln beheben (leer = aller Regeln): Vorschau der Sammelkorrektur,
    /// danach die Baseline um genau diese Einträge verkleinern.</summary>
    FixAll: TProc<TArray<string>>;
    /// <summary>Einträge ohne Treffer aus der Baseline entfernen.</summary>
    Prune: TProc;
    /// <summary>Baseline anlegen (Ansicht ohne Baseline).</summary>
    CreateBaseline: TProc;
    /// <summary>Projekt wählen, dessen Baseline die Ansicht zeigt (Projektgruppe).</summary>
    SelectProject: TProc<string>;
    /// <summary>Datei öffnen und zur Zeile ab 1 springen; AFile ist der Pfad wie in der Baseline.</summary>
    Open: TProc<string, Integer>;
    /// <summary>Text in die Zwischenablage legen.</summary>
    CopyText: TProc<string>;
  end;

  /// <summary>Was das Fenster zeigt. View ist nil, wenn es keine Auswertung gibt (keine Baseline, kein Projekt,
  /// Fehler): dann steht Message im Fenster, und mit CanCreate bietet es „Baseline anlegen“ an.</summary>
  TAtlasBaselineSession = record
    View: IAtlasBaselineView;
    Message: string;
    CanCreate: Boolean;
    /// <summary>Projektdatei, deren Baseline gezeigt wird.</summary>
    Project: string;
    /// <summary>Projekte der Gruppe zur Wahl; höchstens eines: keine Auswahl.</summary>
    Projects: TArray<string>;
    /// <summary>Beschriftung je Projekt für die Auswahl, in derselben Reihenfolge.</summary>
    ProjectLabels: TArray<string>;
    Actions: TAtlasBaselineViewActions;
  end;

  /// <summary>Fenster zeigen (bei Bedarf anlegen) und füllen; die Shell des Moduls verbindet es mit dem Fenster.
  /// </summary>
  TAtlasBaselineViewShow = reference to procedure(const ASession: TAtlasBaselineSession);

  /// <summary>Die Baseline des Projekts AProject beim Server bewerten (dauert, wenn das Projekt groß ist); AAnswer ist
  /// der JSON-Text, das Ergebnis die Fehlermeldung oder ''.</summary>
  TAtlasBaselineViewFetch = reference to function(const AProject: string; out AAnswer: string): string;
  /// <summary>Eine Änderung der Baseline von AProject über den Server (Bereinigen, Anlegen); Fehlermeldung oder ''.
  /// </summary>
  TAtlasBaselineViewChange = reference to function(const AProject: string): string;
  /// <summary>Sammelkorrektur der Regeln ARules in den Dateien AFiles (vollständige Pfade) mit den Treffern der
  /// Baseline; ADone läuft nach der Vorschau mit den Dateien, die wirklich geändert wurden (leer: nichts geändert).
  /// False = nicht gestartet.</summary>
  TAtlasBaselineViewFix = reference to function(const ARules, AFiles: TArray<string>;
    const ADone: TProc<TArray<string>>): Boolean;

  /// <summary>Was der Läufer braucht; die Shell des Moduls setzt es.</summary>
  TAtlasBaselineViewServices = record
    /// <summary>ruleChecks.baselineView.</summary>
    Enabled: TFunc<Boolean>;
    /// <summary>Projektdatei des aktiven Projekts; '' ohne.</summary>
    ActiveProject: TFunc<string>;
    /// <summary>Projekte der Projektgruppe (nur das aktive: keine Auswahl).</summary>
    Projects: TFunc<TArray<string>>;
    /// <summary>Gibt es zu AProject eine Baseline-Datei?</summary>
    HasBaseline: TFunc<string, Boolean>;
    Fetch: TAtlasBaselineViewFetch;
    Prune: TAtlasBaselineViewChange;
    /// <summary>Baseline anlegen (--update-baseline).</summary>
    Make: TAtlasBaselineViewChange;
    Fix: TAtlasBaselineViewFix;
    /// <summary>Geänderte Dateien im Editor speichern (vollständige Pfade), damit der Server den neuen Stand liest.
    /// </summary>
    Save: TProc<TArray<string>>;
    /// <summary>Messpunkte des Projektverlaufs mit der Größe der Baseline von AProject, älteste zuerst.</summary>
    History: TFunc<string, TArray<TAtlasBaselineHistoryPoint>>;
    /// <summary>Vollständiger Pfad zu einem Pfad der Baseline von AProject.</summary>
    Resolve: TFunc<string, string, string>;
    Open: TProc<string, Integer>;
    CopyText: TProc<string>;
    Message: TProc<string>;
    Show: TAtlasBaselineViewShow;
  end;

  /// <summary>Läufer der Ansicht „Baseline“: lässt den Server bewerten und führt die Aktionen des Fensters aus.
  /// </summary>
  IAtlasBaselineViewRunner = interface
    ['{54601EF4-ECFD-435D-8C89-9E373E1D1030}']
    /// <summary>Die Funktion ist eingeschaltet, und die nötigen Dienste sind gesetzt.</summary>
    function CanRun(const AServices: TAtlasBaselineViewServices): Boolean;
    /// <summary>Das Fenster für das aktive Projekt zeigen und auswerten.</summary>
    procedure Open(const AServices: TAtlasBaselineViewServices);
  end;

implementation

end.
