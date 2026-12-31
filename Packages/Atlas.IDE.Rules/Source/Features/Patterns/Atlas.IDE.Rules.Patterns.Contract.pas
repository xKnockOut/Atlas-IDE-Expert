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
  System.SysUtils,
  System.Generics.Collections;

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
    /// <summary>Vorbelegung von „Warum ist das ein Fehlalarm?“ beim Melden der Gruppe.</summary>
    function ReasonText(const AGroup: TAtlasPatternGroup): string;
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

  /// <summary>Die Auswertung beim Server holen (dauert, wenn das Projekt groß ist); AAnswer ist der JSON-Text, das
  /// Ergebnis die Fehlermeldung oder ''.</summary>
  TAtlasPatternFetch = reference to function(out AAnswer: string): string;

  /// <summary>Was der Läufer braucht; die Shell des Moduls setzt es.</summary>
  TAtlasPatternServices = record
    Fetch: TAtlasPatternFetch;
    Message: TProc<string>;
    Show: TAtlasPatternShow;
    /// <summary>ruleChecks.suppressionPatterns.</summary>
    Enabled: TFunc<Boolean>;
  end;

  /// <summary>Wert an einem Pfad der Projektdatei schreiben (APath wie "rules.no-with", AJson als JSON-Text); False,
  /// wenn die Datei fehlt oder nicht zu schreiben ist.</summary>
  TAtlasPatternSettingsWrite = reference to function(const APath, AJson: string): Boolean;

  /// <summary>Die neuen "rules" (JSON-Text), nachdem Option AOption der Regel AId den Wert AValueJson hat.</summary>
  TAtlasPatternSetOption = reference to function(const ARulesJson, AId, AOption, AValueJson: string): string;

  /// <summary>Die neuen "rules" (JSON-Text), nachdem die Regel AId die Pfadausnahmen AExclude hat.</summary>
  TAtlasPatternSetExclude = reference to function(const ARulesJson, AId: string;
    const AExclude: TArray<string>): string;

  /// <summary>Änderungen von "rules" zwischen AOldJson und ANewJson je Regel als Pfad und JSON-Text.</summary>
  TAtlasPatternChanges = reference to function(const AOldJson, ANewJson: string): TArray<TPair<string, string>>;

  /// <summary>Was „Übernehmen“ braucht; die Shell des Moduls setzt es.</summary>
  TAtlasPatternApplyServices = record
    /// <summary>atlas.json des aktiven Projekts ('' ohne Projekt) und der Wert von "rules" darin ('' ohne).</summary>
    ProjectFile: TFunc<string>;
    ProjectRules: TFunc<string>;
    WriteProject: TAtlasPatternSettingsWrite;
    /// <summary>Handgriffe an der Regeltabelle: Option setzen, Ausnahmen setzen, Änderungen je Regel.</summary>
    SetOption: TAtlasPatternSetOption;
    SetExclude: TAtlasPatternSetExclude;
    Changes: TAtlasPatternChanges;
  end;

  /// <summary>Läufer von „Muster erkennen …“: Server auswerten lassen und den Dialog zeigen.</summary>
  IAtlasPatternRunner = interface
    ['{DEF40E7C-2FA0-4A7D-94DB-F7697441F836}']
    /// <summary>Die Funktion ist eingeschaltet, und die nötigen Dienste sind gesetzt.</summary>
    function CanRun(const AServices: TAtlasPatternServices): Boolean;
    /// <summary>Auswerten und den Dialog zeigen; ohne Gruppen zeigt der Dialog, dass keine gefunden wurden.</summary>
    procedure Run(const AServices: TAtlasPatternServices);
  end;

  /// <summary>„Übernehmen“: den Vorschlag einer Gruppe in atlas.json des Projekts schreiben.</summary>
  IAtlasPatternApplier = interface
    ['{D6E7C108-A167-46EC-B9C2-19B5D462F413}']
    /// <summary>Den Vorschlag der Gruppe schreiben; die Meldung für die Statuszeile.</summary>
    function Apply(const AServices: TAtlasPatternApplyServices; const AGroup: TAtlasPatternGroup): string;
    /// <summary>Die Aktion für den Dialog: Apply mit diesen Diensten.</summary>
    function Action(const AServices: TAtlasPatternApplyServices): TAtlasPatternApply;
  end;

implementation

end.
