/// <summary>Vertrag der Regel-Vorschau „Folgen prüfen“: Ergebnis des Probelaufs, Lauf, Wahl und Dienste.</summary>
/// <remarks>
/// Vertrag der Regel-Vorschau „Folgen prüfen“ im Regel-Editor (#2602): was ein Probelauf einer Regel ergibt
/// (Zähler, Stellen), IAtlasRulePreviewRun, über die der Dialog (Atlas.IDE.Rules.RulePreview.Hosting.Dialog) den Lauf
/// startet, abbricht und liest, die Wahl am Ende und die Dienste, die die Shell des Moduls hereinreicht. Der Lauf
/// selbst (Atlas.IDE.Rules.RulePreview.Internals.Run) rechnet die Scheiben des Servers zusammen.</remarks>
unit Atlas.IDE.Rules.RulePreview.Contract;

interface

uses
  System.SysUtils;

{$SCOPEDENUMS ON}

type
  /// <summary>Anfrage im Hintergrund an den laufenden Server; ADone läuft im Hauptthread und nur, solange der Scope
  /// des Moduls offen ist ('' = keine Antwort). False = nicht gestartet.</summary>
  TAtlasRulePreviewAsk = reference to function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
    const ADone: TProc<string>): Boolean;

  /// <summary>Eine der ersten Stellen des Probelaufs; Zeile und Spalte ab 0 wie im Server.</summary>
  TAtlasRulePreviewSample = record
    FileName: string;
    Line: Integer;
    Character: Integer;
    Message: string;
  end;

  /// <summary>Treffer und Dateien mit Treffern.</summary>
  TAtlasRulePreviewCounts = record
    Findings: Integer;
    Files: Integer;
  end;

  /// <summary>Waiting: noch nicht gestartet. Running: Scheiben laufen. Done: alle Dateien geprüft. Cancelled:
  /// abgebrochen. Failed: Server ohne Antwort oder unlesbar. NoProject: ohne Projekt lässt sich nichts prüfen.
  /// </summary>
  TAtlasRulePreviewState = (Waiting, Running, Done, Cancelled, Failed, NoProject);

  /// <summary>Stand des Probelaufs; während des Laufs die Summen der bisherigen Scheiben.</summary>
  TAtlasRulePreviewResult = record
    State: TAtlasRulePreviewState;
    /// <summary>Meldung bei Failed.</summary>
    Error: string;
    /// <summary>Dateien des Arbeitsbereichs.</summary>
    Total: Integer;
    /// <summary>Davon geprüft (ohne die nicht lesbaren).</summary>
    Checked: Integer;
    /// <summary>Treffer unter den bisherigen Einstellungen.</summary>
    Before: TAtlasRulePreviewCounts;
    /// <summary>Treffer mit der Einstellung der Vorschau, wie sie die Prüfung zählt, ohne die Baseline abzuziehen.
    /// </summary>
    After: TAtlasRulePreviewCounts;
    /// <summary>Davon sicher korrigierbar (wie die Sammelkorrektur).</summary>
    Fixable: Integer;
    /// <summary>Davon in Testunits.</summary>
    InTests: Integer;
    /// <summary>Davon in der Baseline; die Prüfung meldet sie nicht.</summary>
    InBaseline: Integer;
    /// <summary>Die ersten Stellen, höchstens drei.</summary>
    Samples: TArray<TAtlasRulePreviewSample>;
  end;

  /// <summary>Was der Dialog am Ende wählt.</summary>
  TAtlasRulePreviewChoice = (Cancel, Enable, EnableWithBaseline);

  /// <summary>Probelauf einer Regel: Der Dialog startet ihn, liest den Stand und hört auf OnChanged (Hauptthread).
  /// </summary>
  IAtlasRulePreviewRun = interface
    ['{7C1D4E92-3B58-4A06-9F2E-5D8A61B0C347}']
    /// <summary>Kennung der geprüften Regel.</summary>
    function GetRule: string;
    /// <summary>Ergebnis im letzten Stand des Laufs.</summary>
    function GetOutcome: TAtlasRulePreviewResult;
    /// <summary>Hörer auf Änderungen des Laufs.</summary>
    function GetOnChanged: TProc;
    /// <summary>Hörer auf Änderungen des Laufs setzen; nil meldet ab.</summary>
    procedure SetOnChanged(const AValue: TProc);
    /// <summary>Erste Scheibe anfragen; ohne Projekt gleich NoProject. Nur einmal wirksam.</summary>
    procedure Start;
    /// <summary>Abbrechen: Es folgt keine weitere Scheibe, eine späte Antwort bleibt ohne Wirkung.</summary>
    procedure Cancel;
    /// <summary>Zu einer der Stellen springen.</summary>
    procedure Open(const ASample: TAtlasRulePreviewSample);
    /// <summary>Kennung der geprüften Regel.</summary>
    property Rule: string read GetRule;
    /// <summary>Stand des Laufs.</summary>
    property Outcome: TAtlasRulePreviewResult read GetOutcome;
    /// <summary>Hörer auf Änderungen des Laufs.</summary>
    property OnChanged: TProc read GetOnChanged write SetOnChanged;
  end;

  /// <summary>Dialog zeigen (modal); der Aufrufer hat den Lauf noch nicht gestartet, der Dialog tut es beim Öffnen.
  /// </summary>
  TAtlasRulePreviewShow = reference to function(const ARun: IAtlasRulePreviewRun): TAtlasRulePreviewChoice;
  /// <summary>Zu einer Stelle im Editor springen.</summary>
  TAtlasRulePreviewOpen = reference to procedure(const ASample: TAtlasRulePreviewSample);

  /// <summary>Was die Regel-Vorschau von Base und dem Dialog braucht; die Shell des Moduls setzt es.</summary>
  TAtlasRulePreviewServices = record
    Ask: TAtlasRulePreviewAsk;
    /// <summary>Zeile für die Meldungsansicht.</summary>
    Message: TProc<string>;
    /// <summary>Projektdatei des aktiven Projekts; '' ohne.</summary>
    ProjectFile: TFunc<string>;
    Show: TAtlasRulePreviewShow;
    Open: TAtlasRulePreviewOpen;
  end;

  /// <summary>Probeläufe einer Regel (#2602, #2609).</summary>
  IAtlasRulePreviews = interface
    ['{D91C5A3E-7F42-4B68-A5E0-2C8D6B4F1973}']
    /// <summary>Neuer Lauf, noch nicht gestartet. ARule: Regel, AProjectFile: Projekt ('' = keins), AEntryJson:
    /// Eintrag der Regel wie unter "rules" als JSON-Text ('' = Eintrag entfernt). AOpen darf nil sein.</summary>
    function NewRun(const ARule, AProjectFile, AEntryJson: string; const AAsk: TAtlasRulePreviewAsk;
      const AOpen: TAtlasRulePreviewOpen): IAtlasRulePreviewRun;
    /// <summary>ARule mit dem Eintrag AEntryJson ('' = Eintrag entfernt) prüfen und im Dialog zeigen; AEnable
    /// schaltet die Regel im Regel-Editor ein.</summary>
    procedure Review(const AServices: TAtlasRulePreviewServices; const ARule, AEntryJson: string;
      const AEnable: TProc);
  end;

implementation

end.
