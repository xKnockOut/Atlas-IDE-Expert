/// <summary>Vertrag von „Regel daraus …“: Vorschlag des Servers, Entwurf, Probelauf, Wahl und Dienste.</summary>
/// <remarks>
/// Vertrag von „Regel daraus …“ (#2609): was der Server an einer Stelle im Code als Regel vorschlägt
/// (TAtlasRuleExample), der Entwurf der Regel im Dialog (TAtlasRuleDraft), IAtlasRuleDraftRun, über die der Dialog den
/// Probelauf des Entwurfs startet, abbricht und liest, die Wahl am Ende und die Dienste, die die Shell des Moduls
/// hereinreicht. Der Probelauf selbst gehört zur Regel-Vorschau (#2602); die Shell verbindet beide.</remarks>
unit Atlas.IDE.Rules.RuleFromExample.Contract;

interface

uses
  System.SysUtils;

{$SCOPEDENUMS ON}

type
  /// <summary>Anfrage im Hintergrund an den laufenden Server; ADone läuft im Hauptthread und nur, solange der Scope
  /// des Moduls offen ist ('' = keine Antwort). False = nicht gestartet.</summary>
  TAtlasRuleExampleAsk = reference to function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
    const ADone: TProc<string>): Boolean;

  /// <summary>Was an der Stelle im Code taugt: nichts, ein Symbol (forbidden-symbol) oder eine Unit der uses-Klausel
  /// (forbidden-uses).</summary>
  TAtlasRuleExampleKind = (None, Symbol, UsedUnit);

  /// <summary>Vorschlag des Servers (atlas.server.ruleExample).</summary>
  TAtlasRuleExample = record
    Kind: TAtlasRuleExampleKind;
    /// <summary>Symbol: voll qualifizierter Name wie ihn forbidden-symbol vergleicht; UsedUnit: Name der Unit.
    /// </summary>
    Name: string;
    /// <summary>Name, wie er im Code steht.</summary>
    Written: string;
    /// <summary>routine, type, constant, field, property, enumValue; '' = jede Art.</summary>
    SymbolKind: string;
    /// <summary>Literal oder nil als erstes Argument des Aufrufs; '' ohne.</summary>
    FirstArgument: string;
    /// <summary>Zahl der Deklarationen gleichen Namens (Überladungen), mindestens 1.</summary>
    Overloads: Integer;
    DeclaringUnit: string;
  end;

  /// <summary>Entwurf der Regel, wie ihn der Dialog bearbeitet. Kind Symbol: Eintrag für forbidden-symbol (Symbols);
  /// UsedUnit: Schicht für forbidden-uses (Layers).</summary>
  TAtlasRuleDraft = record
  public const
    cSymbolRule = 'forbidden-symbol';
    cUsesRule = 'forbidden-uses';
  public
    Kind: TAtlasRuleExampleKind;
    /// <summary>Symbol: voll qualifizierter Name; UsedUnit: die verbotene Unit (mehrere mit ; getrennt).</summary>
    Name: string;
    SymbolKind: string;
    /// <summary>Nur mit diesem ersten Argument (nur Symbol).</summary>
    OnlyWithArgument: Boolean;
    FirstArgument: string;
    /// <summary>Symbol: Unit-Muster mit ; getrennt, "!" schließt aus (units); UsedUnit: genau ein Muster der Units,
    /// in denen die Schicht gilt (from).</summary>
    Units: string;
    Message: string;
    Replacement: string;
    /// <summary>error, warning oder hint.</summary>
    Severity: string;
    /// <summary>Zeilen der Liste AText (mit ; oder , getrennt), ohne Leerraum und leere Teile.</summary>
    class function SplitList(const AText: string): TArray<string>; static;
    /// <summary>Taugt der Entwurf zum Eintragen? Ein Symbol braucht einen Namen, eine Schicht Namensraum und Unit.
    /// </summary>
    function IsUsable: Boolean;
    /// <summary>Kennung der Regel zum Entwurf.</summary>
    function RuleId: string;
  end;

  /// <summary>Waiting: noch nicht gestartet. Running: Scheiben laufen. Done: alle Dateien geprüft. Cancelled:
  /// abgebrochen. Failed: Server ohne Antwort oder unlesbar. NoProject: ohne Projekt lässt sich nichts prüfen.
  /// </summary>
  TAtlasRuleDraftState = (Waiting, Running, Done, Cancelled, Failed, NoProject);

  /// <summary>Eine der ersten Stellen des Probelaufs; Zeile und Spalte ab 0.</summary>
  TAtlasRuleDraftSample = record
    FileName: string;
    Line: Integer;
    Character: Integer;
    Message: string;
  end;

  /// <summary>Stand des Probelaufs des Entwurfs; während des Laufs die Summen der bisherigen Scheiben.</summary>
  TAtlasRuleDraftHits = record
    State: TAtlasRuleDraftState;
    /// <summary>Meldung bei Failed.</summary>
    Error: string;
    /// <summary>Dateien des Arbeitsbereichs und davon geprüfte.</summary>
    Total: Integer;
    Checked: Integer;
    /// <summary>Treffer des Entwurfs allein, ohne die Baseline abzuziehen, und Dateien mit Treffern.</summary>
    Findings: Integer;
    Files: Integer;
    /// <summary>Davon in der Baseline; die Prüfung meldet sie nicht.</summary>
    InBaseline: Integer;
    /// <summary>Die ersten Stellen, höchstens drei.</summary>
    Samples: TArray<TAtlasRuleDraftSample>;
  end;

  /// <summary>Probelauf eines Entwurfs: Der Dialog startet ihn, liest den Stand und hört auf OnChanged (Hauptthread).
  /// </summary>
  IAtlasRuleDraftRun = interface
    ['{2E6A9C41-7D35-4B80-A1F2-9C4D0E7B5A18}']
    /// <summary>Treffer des Entwurfs im letzten Stand des Probelaufs.</summary>
    function GetOutcome: TAtlasRuleDraftHits;
    /// <summary>Hörer auf Änderungen des Probelaufs.</summary>
    function GetOnChanged: TProc;
    /// <summary>Hörer auf Änderungen des Probelaufs setzen; nil meldet ab.</summary>
    procedure SetOnChanged(const AValue: TProc);
    /// <summary>Erste Scheibe anfragen; ohne Projekt gleich NoProject. Nur einmal wirksam.</summary>
    procedure Start;
    /// <summary>Abbrechen: Es folgt keine weitere Scheibe, eine späte Antwort bleibt ohne Wirkung.</summary>
    procedure Cancel;
    /// <summary>Zu einer der Stellen springen.</summary>
    procedure Open(const ASample: TAtlasRuleDraftSample);
    /// <summary>Treffer des Entwurfs im letzten Stand des Probelaufs.</summary>
    property Outcome: TAtlasRuleDraftHits read GetOutcome;
    /// <summary>Hörer auf Änderungen des Probelaufs.</summary>
    property OnChanged: TProc read GetOnChanged write SetOnChanged;
  end;

  /// <summary>Neuer Probelauf für die Regel ARule mit dem Eintrag AEntryJson wie unter "rules" (Dienst der Shell).
  /// </summary>
  TAtlasRuleProbeStart = reference to function(const ARule, AEntryJson: string): IAtlasRuleDraftRun;

  /// <summary>Neuer Probelauf für den Entwurf ADraft; nil, wenn er nichts zu zählen hat (Entwurf unbrauchbar).
  /// </summary>
  TAtlasRuleDraftNewRun = reference to function(const ADraft: TAtlasRuleDraft): IAtlasRuleDraftRun;

  /// <summary>Was der Dialog am Ende wählt: Abbrechen, Eintragen oder Eintragen und den Regel-Editor bei der Regel
  /// öffnen.</summary>
  TAtlasRuleDraftChoice = (Cancel, Write, WriteAndOpen);

  /// <summary>Wohin der Eintrag geht: Datei der Einstellungen (Projekt oder, ohne Projekt, die globale).</summary>
  TAtlasRuleDraftTarget = record
    FileName: string;
    /// <summary>Die globale Datei, weil kein Projekt geöffnet ist: Der Eintrag gilt für alle Projekte.</summary>
    IsGlobal: Boolean;
  end;

  /// <summary>Dialog zeigen (modal): AExample liefert die Angaben des Vorschlags, ADraft den Entwurf (beim Schließen
  /// mit Eintragen die Eingabe), ATarget die Datei und ANewRun die Probeläufe.</summary>
  TAtlasRuleDraftShow = reference to function(const AExample: TAtlasRuleExample; var ADraft: TAtlasRuleDraft;
    const ATarget: TAtlasRuleDraftTarget; const ANewRun: TAtlasRuleDraftNewRun): TAtlasRuleDraftChoice;

  /// <summary>Stelle des Cursors im aktiven Editor (Zeile und Zeichen ab 0); False ohne Editor.</summary>
  TAtlasRuleExampleCaret = reference to function(out AFileName: string; out ALine, ACharacter: Integer): Boolean;

  /// <summary>Wert an einem Pfad einer Einstellungsdatei schreiben (APath wie "rules.forbidden-symbol", AJson als
  /// JSON-Text); Kommentare und andere Schlüssel bleiben. False, wenn die Datei fehlt oder nicht zu schreiben ist.
  /// </summary>
  TAtlasRuleExampleWrite = reference to function(const APath, AJson: string): Boolean;

  /// <summary>Was „Regel daraus …“ von Base und dem Dialog braucht; die Shell des Moduls setzt es.</summary>
  TAtlasRuleFromExampleServices = record
    Ask: TAtlasRuleExampleAsk;
    Caret: TAtlasRuleExampleCaret;
    /// <summary>Muster für den Namensraum der Unit im Editor (Demo.UI.Kunden → Demo.UI.*); '*' ohne Unit.</summary>
    ActiveNamespace: TFunc<string>;
    /// <summary>atlas.json des aktiven Projekts ('' ohne Projekt) und der Wert von "rules" darin ('' ohne).</summary>
    ProjectFile: TFunc<string>;
    ProjectRules: TFunc<string>;
    WriteProject: TAtlasRuleExampleWrite;
    /// <summary>Globale Einstellungsdatei ('' ohne) und der Wert von "rules" darin ('' ohne).</summary>
    GlobalFile: TFunc<string>;
    GlobalRules: TFunc<string>;
    WriteGlobal: TAtlasRuleExampleWrite;
    NewRun: TAtlasRuleProbeStart;
    Show: TAtlasRuleDraftShow;
    /// <summary>Regel-Editor der Datei bei der Regel öffnen.</summary>
    ShowRule: TProc<string>;
    /// <summary>Zeile in der Meldungsansicht.</summary>
    Message: TProc<string>;
  end;

  /// <summary>Ablauf von „Regel daraus …“ (#2609).</summary>
  IAtlasRuleFromExampleCommand = interface
    ['{4E8B27C5-91DA-4F36-8B02-7A5C3E1D9F64}']
    /// <summary>Server nach der Stelle des Cursors fragen, mit der Antwort den Dialog zeigen und den Entwurf, wenn
    /// gewünscht, eintragen; Hinweise gehen an AServices.Message.</summary>
    procedure Run(const AServices: TAtlasRuleFromExampleServices);
  end;

implementation

{ TAtlasRuleDraft }

class function TAtlasRuleDraft.SplitList(const AText: string): TArray<string>;
var
  mPart: string;
begin
  Result := nil;
  for mPart in AText.Split([';', ',']) do
  begin
    if Trim(mPart) <> '' then
    begin
      Result := Result + [Trim(mPart)];
    end;
  end;
end;

function TAtlasRuleDraft.IsUsable: Boolean;
begin
  case Kind of
    TAtlasRuleExampleKind.Symbol:
      Result := Trim(Name) <> '';
    TAtlasRuleExampleKind.UsedUnit:
      Result := (Length(SplitList(Name)) > 0) and (Length(SplitList(Units)) = 1) and
        not Units.Contains('!');
  else
    Result := False;
  end;
end;

function TAtlasRuleDraft.RuleId: string;
begin
  if Kind = TAtlasRuleExampleKind.UsedUnit then
  begin
    Result := cUsesRule;
  end
  else
  begin
    Result := cSymbolRule;
  end;
end;

end.
