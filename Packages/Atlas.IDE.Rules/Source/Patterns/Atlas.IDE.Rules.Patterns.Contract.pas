/// <summary>Verträge für „Muster in Unterdrückungen“ im Modul Prüfregeln; nur Typen.</summary>
/// <remarks>
/// Verträge für „Muster in Unterdrückungen“ (#2614) im Modul Prüfregeln; nur Typen, kein Code und kein VCL. Der Server
/// gruppiert die Stellen, an denen eine Regel unterdrückt oder in die Baseline gelegt wurde (AtlasServer
/// --suppression-patterns); das Modul liest die Antwort als TAtlasPatternResult und reicht sie dem Dialog. Der Dialog
/// zeigt nur an: Texte kommen über IAtlasPatternText, „Übernehmen“, Zwischenablage und „Muster als Fehlalarm melden“
/// führt die Shell über TAtlasPatternActions aus.</remarks>
unit Atlas.IDE.Rules.Patterns.Contract;

interface

uses
  System.SysUtils;

type
{$SCOPEDENUMS ON}
  /// <summary>Was der Server je Gruppe vorschlägt.</summary>
  TAtlasPatternSuggestion = (None, Option, Exclude, NewOption, ReportFalseAlarm);
{$SCOPEDENUMS OFF}

  TAtlasPatternExample = record
    Path: string;
    /// <summary>Zeile ab 1; -1 bei einer Unterdrückung für die ganze Datei.</summary>
    Line: Integer;
  end;

  TAtlasPatternGroup = record
    Rule: string;
    /// <summary>Merkmale, nach denen gruppiert wurde (shape=result|access=file-read), unabhängig von der Sprache.
    /// </summary>
    Key: string;
    Title: string;
    Count: Integer;
    Suppressions: Integer;
    Baselined: Integer;
    Examples: TArray<TAtlasPatternExample>;
    Suggestion: TAtlasPatternSuggestion;
    /// <summary>Option, die der Vorschlag meint (allowed, exclude, bei NewOption der Vorschlag für den Namen).
    /// </summary>
    Option: string;
    /// <summary>Was in die Option kommt (Zahlen, Pfadmuster); leer bei NewOption und ReportFalseAlarm.</summary>
    Values: TArray<string>;
    /// <summary>Die Regel hat die Option schon: „Übernehmen“ ist möglich.</summary>
    Applicable: Boolean;
    /// <summary>Vorgabe der Option im Regelkatalog als JSON-Text; '' = keine.</summary>
    DefaultJson: string;
    /// <summary>Der Vorschlag als Satz, wie ihn der Server in seiner Sprache schreibt.</summary>
    SuggestionText: string;
  end;

  TAtlasRulePatterns = record
    Rule: string;
    Total: Integer;
    Suppressions: Integer;
    Baselined: Integer;
    /// <summary>Fälle ohne gemeinsames Muster.</summary>
    Rest: Integer;
    Groups: TArray<TAtlasPatternGroup>;
  end;

  TAtlasPatternResult = record
    Rules: TArray<TAtlasRulePatterns>;
    Files: Integer;
    /// <summary>Kleinste Gruppe im Bericht.</summary>
    MinSize: Integer;
  end;

  /// <summary>Die Texte zu den Gruppen für den Dialog (IAtlasPatternText über TAtlasPatternReport); der Dialog zeigt
  /// sie nur an und reicht den Issue-Text weiter.</summary>
  IAtlasPatternText = interface
    ['{7B1E4C0A-52A4-4F0F-A5D6-3C8B2E9D6F13}']
    /// <summary>Zeile über der Liste: wie viele Regeln mit Mustern in wie vielen Dateien.</summary>
    function Summary(const AResult: TAtlasPatternResult): string;
    /// <summary>Eine Zeile der Liste: Regel, Fälle, Beschreibung der Gruppe.</summary>
    function GroupLine(const AGroup: TAtlasPatternGroup): string;
    /// <summary>Einzelheiten der Gruppe für das Feld rechts: Merkmale, Vorschlag und Beispielstellen.</summary>
    function Detail(const AGroup: TAtlasPatternGroup): string;
    /// <summary>Text für ein Issue (Markdown) ohne Pfade der Beispielstellen.</summary>
    function IssueText(const AGroup: TAtlasPatternGroup): string;
  end;

  /// <summary>„Übernehmen“: den Vorschlag in atlas.json des Projekts schreiben; die Meldung für die Statuszeile (was
  /// geschrieben wurde oder warum nicht).</summary>
  TAtlasPatternApply = reference to function(const AGroup: TAtlasPatternGroup): string;

  /// <summary>Was der Dialog mit dem Rechner tut; die Shell des Moduls setzt es, Tests setzen eigene.</summary>
  TAtlasPatternActions = record
    Apply: TAtlasPatternApply;
    /// <summary>Text in die Zwischenablage legen.</summary>
    CopyText: TProc<string>;
    /// <summary>„Muster als Fehlalarm melden“: den Dialog aus #2604 mit der Beschreibung der Gruppe öffnen.</summary>
    ReportFalseAlarm: TProc<TAtlasPatternGroup>;
  end;

  /// <summary>Was der Dialog zeigt.</summary>
  TAtlasPatternSession = record
    Found: TAtlasPatternResult;
    Text: IAtlasPatternText;
  end;

  /// <summary>Dialog zeigen; die Shell des Moduls ergänzt die Aktionen.</summary>
  TAtlasPatternShow = reference to procedure(const ASession: TAtlasPatternSession);

implementation

end.
