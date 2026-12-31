/// <summary>Vertrag von „Issue anlegen“ zwischen Steuerung, Logik und IDE, ohne VCL: Vorschlag, Listen, Entwurf,
/// Ergebnis, Dialog.</summary>
/// <remarks>
/// „Issue anlegen …“ (#1268, #2137) zwischen Steuerung (Atlas.IDE.Tracker.Issues.Internals.IdeNewIssue), Logik
/// (Atlas.IDE.Tracker.Issues.Internals.NewIssue, …NewIssueGitHub, …IssueForms) und IDE, ohne VCL: Vorschlag aus dem
/// Editor,
/// Listen des Trackers, Entwurf, Ergebnis, Vorbelegung des Dialogs, Regeln des Dialogs, der Dialog selbst und der
/// Editor (in der IDE aus Atlas.IDE.Tracker.Issues.Hosting.NewIssueDialog bzw. …Hosting.NewIssuePlace, ohne
/// Fenster still).</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.NewIssue;

interface

uses
  System.SysUtils,
  Atlas.Plugin.IssueDrafts.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Attach,
  Atlas.IDE.Tracker.Issues.Contract.IssueForms,
  Atlas.IDE.Tracker.Issues.Contract.NewIssueHints;

type
{$SCOPEDENUMS ON}
  /// <summary>Art eines Issue-Felds; die Felder anderer Arten zeigt der Dialog nicht.</summary>
  TAtlasIssueFieldKind = (Text, Number, Date, SingleSelect);
{$SCOPEDENUMS OFF}

  /// <summary>Offener Meilenstein eines Repositorys.</summary>
  TAtlasGitHubMilestone = record
    Number: Integer;
    Title: string;
    /// <summary>Fällig (UTC); 0 = ohne.</summary>
    DueOn: TDateTime;
    /// <summary>Offene Issues samt Pull Requests.</summary>
    OpenCount: Integer;
    /// <summary>Geschlossene Issues samt Pull Requests.</summary>
    ClosedCount: Integer;
    /// <summary>Seite im Browser; '' ohne.</summary>
    Page: string;
    /// <summary>Meilenstein mit Nummer und Titel, sonst leer.</summary>
    class function Create(ANumber: Integer; const ATitle: string): TAtlasGitHubMilestone; static;
  end;

  /// <summary>Ein Issue-Feld des Repositorys bzw. der Organisation.</summary>
  TAtlasGitHubIssueField = record
    Id: Int64;
    Name: string;
    Kind: TAtlasIssueFieldKind;
    /// <summary>Optionen (SingleSelect).</summary>
    Options: TArray<string>;
  end;

  /// <summary>Wert eines Issue-Felds für das Anlegen.</summary>
  TAtlasGitHubFieldValue = record
    FieldId: Int64;
    Kind: TAtlasIssueFieldKind;
    Value: string;
    /// <summary>Wert AValue für das Issue-Feld AField.</summary>
    class function Create(const AField: TAtlasGitHubIssueField; const AValue: string): TAtlasGitHubFieldValue;
      static;
  end;

  /// <summary>Was der Dialog für GitHub zusätzlich anbietet; leer bei YouTrack.</summary>
  TAtlasGitHubIssueMeta = record
    Forms: TArray<TAtlasIssueForm>;
    /// <summary>„Leeres Issue“ erlaubt (config.yml).</summary>
    BlankAllowed: Boolean;
    Milestones: TArray<TAtlasGitHubMilestone>;
    IssueTypes: TArray<string>;
    Fields: TArray<TAtlasGitHubIssueField>;
    /// <summary>Leere Angaben; ein leeres Issue ohne Vorlage ist erlaubt.</summary>
    class function Empty: TAtlasGitHubIssueMeta; static;
  end;

  /// <summary>GitHub-Angaben eines Entwurfs über Titel, Beschreibung und Labels hinaus.</summary>
  TAtlasGitHubDraft = record
    /// <summary>Labels und Zuständige der Vorlage (kommen zu denen des Dialogs).</summary>
    Labels: TArray<string>;
    Assignees: TArray<string>;
    /// <summary>Nummer des Meilensteins; 0 = keiner.</summary>
    Milestone: Integer;
    /// <summary>Issue-Typ; '' = keiner.</summary>
    IssueType: string;
    /// <summary>Projekte „owner/nummer“ der Vorlage.</summary>
    Projects: TArray<string>;
    FieldValues: TArray<TAtlasGitHubFieldValue>;
    /// <summary>Leerer Entwurf ohne Labels und Zuständige.</summary>
    class function Empty: TAtlasGitHubDraft; static;
  end;

  /// <summary>Was GitHub beim Anlegen nicht übernommen hat.</summary>
  TAtlasGitHubDropped = record
    Milestone: Boolean;
    IssueType: Boolean;
    /// <summary>Projekte, in die das Issue nicht kam.</summary>
    Projects: TArray<string>;
    /// <summary>Fehlt dem Issue etwas (Meilenstein, Typ oder Projekt)?</summary>
    function Any: Boolean;
    /// <summary>Nichts fehlt.</summary>
    class function Empty: TAtlasGitHubDropped; static;
  end;

{$SCOPEDENUMS ON}
  /// <summary>Ergebnis von „Anlegen“.</summary>
  TAtlasNewIssueOutcome = (Created, NoToken, NotConfigured, Rejected, ProjectUnknown, Invalid, Unreadable,
    ServerError, Unreachable);
{$SCOPEDENUMS OFF}

  /// <summary>Stelle im Editor, aus der der Vorschlag entsteht.</summary>
  TAtlasNewIssueContext = record
    /// <summary>Datei; in die Beschreibung kommt nur der Name ohne Pfad.</summary>
    FileName: string;
    /// <summary>Zeile des Cursors ab 1.</summary>
    Line: Integer;
    /// <summary>"TKlasse.Methode" um den Cursor; '' außerhalb.</summary>
    Method: string;
    Branch: string;
    /// <summary>Vollständiger Hash bzw. SVN-Revision; in die Beschreibung kommen 7 Zeichen.</summary>
    Commit: string;
    /// <summary>Ausgewählter Text; '' ohne Auswahl.</summary>
    Selection: string;
    /// <summary>Erste Zeile der Auswahl ab 1 (für die Fundstelle); 0 = Line.</summary>
    SelectionLine: Integer;
    /// <summary>Alle Zeilen der Datei (für ±5 Zeilen um den Cursor ohne Auswahl).</summary>
    Lines: TArray<string>;
    /// <summary>Leerer Vorschlag ohne Zeilen.</summary>
    class function Empty: TAtlasNewIssueContext; static;
  end;

  /// <summary>Ein Befund der Atlas-Prüfung, wie er in die Beschreibung geht.</summary>
  TAtlasNewIssueFinding = record
    /// <summary>Regelkennung bzw. Meldungsnummer des Compilers.</summary>
    Rule: string;
    Message: string;
    /// <summary>"Unit1.pas:12:5".</summary>
    Location: string;
    /// <summary>Betroffene Zeile; '' wenn unbekannt.</summary>
    LineText: string;
    /// <summary>Befund mit Regel, Meldung, Ort und Zeile.</summary>
    class function Create(const ARule, AMessage, ALocation, ALineText: string): TAtlasNewIssueFinding; static;
  end;

  /// <summary>Auswahllisten des Trackers für Typ, Priorität und Zuständig.</summary>
  TAtlasNewIssueFields = record
    /// <summary>YouTrack: Namen der Felder im Projekt ("Type", "Typ", …); '' = gibt es nicht. GitHub: ''.</summary>
    TypeField: string;
    PriorityField: string;
    AssigneeField: string;
    Types: TArray<string>;
    Priorities: TArray<string>;
    /// <summary>Anmeldenamen.</summary>
    Assignees: TArray<string>;
    /// <summary>Eigener Anmeldename; '' unbekannt.</summary>
    Me: string;
    /// <summary>GitHub (#2137): Vorlagen, Meilensteine, Issue-Typen und Issue-Felder; leer bei YouTrack.</summary>
    GitHub: TAtlasGitHubIssueMeta;
    /// <summary>Leere Listen des Trackers.</summary>
    class function Empty: TAtlasNewIssueFields; static;
  end;

  /// <summary>Was gesendet wird, wie im Dialog bearbeitet.</summary>
  TAtlasNewIssueDraft = record
    Title: string;
    Description: string;
    /// <summary>'' = nicht setzen.</summary>
    IssueType: string;
    Priority: string;
    Assignee: string;
    /// <summary>„mir zuweisen“: Zuständig ist der angemeldete Benutzer (ersetzt Assignee).</summary>
    AssignToMe: Boolean;
    /// <summary>Feldnamen aus TAtlasNewIssueFields (YouTrack); '' = übliche Namen.</summary>
    TypeField: string;
    PriorityField: string;
    AssigneeField: string;
    /// <summary>GitHub (#2137): Labels und Zuständige der Vorlage, Meilenstein, Issue-Typ, Projekte, Felder.
    /// </summary>
    GitHub: TAtlasGitHubDraft;
    /// <summary>Leerer Entwurf ohne GitHub-Angaben.</summary>
    class function Empty: TAtlasNewIssueDraft; static;
  end;

  TAtlasNewIssueResult = record
    Outcome: TAtlasNewIssueOutcome;
    /// <summary>"ATL-130" bzw. "#130".</summary>
    Key: string;
    Number: Integer;
    /// <summary>Seite des Issues für den Browser; '' ohne.</summary>
    Page: string;
    HttpStatus: Integer;
    /// <summary>Meldung des Trackers bei 400/422 (gekürzt); '' ohne.</summary>
    TrackerMessage: string;
    /// <summary>GitHub (#2137): was das angelegte Issue nicht trägt (Meilenstein, Typ, Projekte).</summary>
    Dropped: TAtlasGitHubDropped;
    /// <summary>Ergebnis AOutcome; nichts fehlt.</summary>
    class function Create(AOutcome: TAtlasNewIssueOutcome): TAtlasNewIssueResult; static;
  end;

  /// <summary>Ein Issue, das zum Entwurf passen könnte (#2643, #3805).</summary>
  TAtlasNewIssueSimilar = record
    /// <summary>Kennung wie im Tracker: "#812", "ATL-123".</summary>
    Key: string;
    Title: string;
    /// <summary>Zustand wie im Tracker; '' unbekannt.</summary>
    State: string;
    /// <summary>Laut Tracker erledigt; steht hinter den offenen.</summary>
    Resolved: Boolean;
    /// <summary>Angelegt (UTC); 0 = unbekannt.</summary>
    Created: TDateTime;
    /// <summary>"#812 Zugriffsverletzung beim Schließen (open)"; ohne Zustand keine Klammer.</summary>
    function Text: string;
    /// <summary>Sieht in der Liste genauso aus wie AOther?</summary>
    function SameAs(const AOther: TAtlasNewIssueSimilar): Boolean;
  end;

  /// <summary>Was gerade im Dialog steht, für die Suche nach ähnlichen Issues (#3805).</summary>
  TAtlasNewIssueSimilarInput = record
    /// <summary>Gewählter Tracker mit dem Projekt aus dem Dialog.</summary>
    Target: TAtlasTrackerTarget;
    Title: string;
    /// <summary>Beschreibung bzw. Text des Formulars, Zeilen mit #10.</summary>
    Description: string;
    /// <summary>Titel ohne das Präfix der Vorlage; danach wird gesucht.</summary>
    OwnTitle: string;
    /// <summary>Beschreibung ohne Text und Vorbelegung der Vorlage; danach wird ohne brauchbaren Titel gesucht.
    /// </summary>
    OwnText: string;
  end;

  TAtlasNewIssueSimilarDone = reference to procedure(const AIssues: TArray<TAtlasNewIssueSimilar>);

  /// <summary>Ähnliche Issues zum Entwurf (#3805): suchen, zeigen, kommentieren. Nur im Hauptthread.</summary>
  IAtlasNewIssueSimilar = interface
    ['{6085CBCD-B36F-4B87-81F4-46C690375E6B}']
    /// <summary>Dialog geöffnet. AQuery gilt, solange ATitle im Titel steht ('' = ohne). AShow bekommt jede neue Liste,
    /// leer = ausblenden; nie aus Open heraus.</summary>
    procedure Open(const ATitle, AQuery: string; const AShow: TAtlasNewIssueSimilarDone);
    /// <summary>Eingabe geändert; sucht verzögert.</summary>
    procedure Changed(const AInput: TAtlasNewIssueSimilarInput);
    /// <summary>Kann der Kommentar-Editor bei ATarget senden?</summary>
    function CanComment(const ATarget: TAtlasTrackerTarget): Boolean;
    /// <summary>Issue AKey in der Vorschau (#1264); mit ABrowser oder ohne issues.preview im Browser.</summary>
    procedure ShowIssue(const ATarget: TAtlasTrackerTarget; const AKey: string; ABrowser: Boolean);
    /// <summary>Kommentar-Editor (#1278) zu AKey mit dem Entwurf AInput; erst nach dem Schließen des Dialogs rufen.
    /// </summary>
    procedure CommentInstead(const AKey: string; const AInput: TAtlasNewIssueSimilarInput);
    /// <summary>Dialog zu: abbrechen, nichts mehr melden.</summary>
    procedure Close;
  end;

  /// <summary>Wohin die Kennung nach dem Anlegen kommt: Datei und Zeile wie beim Öffnen des Dialogs.</summary>
  TAtlasNewIssuePlace = record
    Valid: Boolean;
    FileName: string;
    /// <summary>Zeile ab 1.</summary>
    Line: Integer;
    /// <summary>Text der Zeile beim Öffnen; hat er sich geändert, schreibt Atlas nichts.</summary>
    LineText: string;
    /// <summary>Kein Ort: Atlas ändert den Code nicht (aus Befunden, aus einem Absturzfall).</summary>
    class function None: TAtlasNewIssuePlace; static;
  end;

  /// <summary>Was im Dialog eingetragen ist.</summary>
  TAtlasNewIssueInput = record
    /// <summary>Titel, wie er dasteht.</summary>
    Title: string;
    /// <summary>Beschreibung ohne Codeausschnitt.</summary>
    Description: string;
    /// <summary>Codeausschnitt.</summary>
    Code: string;
    /// <summary>Häkchen „Codeausschnitt mitsenden“.</summary>
    IncludeCode: Boolean;
    /// <summary>Text der Klappliste „Typ“.</summary>
    IssueType: string;
    /// <summary>Text der Klappliste „Priorität“.</summary>
    Priority: string;
    /// <summary>Text der Klappliste „Zuständig“.</summary>
    Assignee: string;
    /// <summary>Häkchen „mir zuweisen“.</summary>
    AssignToMe: Boolean;
    /// <summary>Eintrag der Klappliste „Meilenstein“; 0 = keiner.</summary>
    Milestone: Integer;
    /// <summary>Werte der Issue-Felder.</summary>
    FieldValues: TArray<TAtlasGitHubFieldValue>;
    /// <summary>Ist eine Vorlage gewählt?</summary>
    HasForm: Boolean;
    /// <summary>Gewählte Vorlage; leer beim leeren Issue.</summary>
    Form: TAtlasIssueForm;
    /// <summary>Antworten im Formular der Vorlage.</summary>
    Answers: TAtlasIssueFormAnswers;
  end;

  /// <summary>Was der Dialog von der Logik braucht: Vorlagen (#2137), Entwurf, Werte der Issue-Felder und
  /// Texte zum Ergebnis.</summary>
  IAtlasNewIssueRules = interface
    ['{8E5D2A71-C3F4-4B96-A107-5D9E3C6B2F48}']
    /// <summary>Titel mit dem Präfix der Vorlage AForm vor ASuggested.</summary>
    function TitleOf(const AForm: TAtlasIssueForm; const ASuggested: string): string;
    /// <summary>Vorbelegung der Felder von AForm aus AMappings und AFacts.</summary>
    function Prefill(const AForm: TAtlasIssueForm; const AMappings: TAtlasIssueFormMappings;
      const AFacts: TAtlasIssueFormFacts): TAtlasIssueFormAnswers;
    /// <summary>Beschriftungen der leeren Pflichtfelder.</summary>
    function Missing(const AForm: TAtlasIssueForm; const AAnswers: TAtlasIssueFormAnswers): TArray<string>;
    /// <summary>Was „Anlegen“ sendet: bei einem Formular dessen Felder als Beschreibung; mit Issue-Typen in AFields ist
    /// „Typ“ der Typ statt eines Labels.</summary>
    function Draft(const AInput: TAtlasNewIssueInput; const AFields: TAtlasNewIssueFields): TAtlasNewIssueDraft;
    /// <summary>Adresse für „Im Browser fortsetzen“; '' ohne GitHub-Tracker ATarget. Labels, Zuständige und Projekte
    /// einer Vorlage setzt GitHub selbst.</summary>
    function BrowserUrl(const AInput: TAtlasNewIssueInput; const AFields: TAtlasNewIssueFields;
      const ATarget: TAtlasTrackerTarget): string;
    /// <summary>Eingabe für die Suche nach ähnlichen Issues in ATarget (#3805); Eigenes ohne die Texte der Vorlage und
    /// ohne Version und IDE aus AFacts.</summary>
    function SimilarInput(const AInput: TAtlasNewIssueInput; const AFields: TAtlasNewIssueFields;
      const ATarget: TAtlasTrackerTarget; const AMappings: TAtlasIssueFormMappings;
      const AFacts: TAtlasIssueFormFacts): TAtlasNewIssueSimilarInput;
    /// <summary>Passt AValue zur Art des Issue-Felds AField?</summary>
    function ValidValue(const AField: TAtlasGitHubIssueField; const AValue: string): Boolean;
    /// <summary>Text zum Ergebnis; AProject für „Projekt unbekannt“, AServer für „kein Token“.</summary>
    function ResultText(const AResult: TAtlasNewIssueResult; const AProject, AServer: string): string;
    /// <summary>Der Typ für Fehler aus ATypes (#2643); '' ohne.</summary>
    function BugType(const ATypes: TArray<string>): string;
    /// <summary>Index der Vorlage für Fehler in AForms (#2643); -1 ohne.</summary>
    function BugForm(const AForms: TArray<TAtlasIssueForm>): Integer;
  end;

  /// <summary>Ein Eintrag der Klappliste „Tracker“.</summary>
  TAtlasNewIssueTracker = record
    /// <summary>"YouTrack Firma", "GitHub · github.com".</summary>
    Caption: string;
    /// <summary>Anbieter, Adresse, Projekt und Sprache.</summary>
    Target: TAtlasTrackerTarget;
    /// <summary>Tracker mit Beschriftung ACaption und Ziel ATarget.</summary>
    class function Create(const ACaption: string; const ATarget: TAtlasTrackerTarget): TAtlasNewIssueTracker;
      static;
  end;

  /// <summary>Vorbelegung des Dialogs.</summary>
  TAtlasNewIssueSetup = record
    Trackers: TArray<TAtlasNewIssueTracker>;
    /// <summary>Vorgewählter Eintrag in Trackers (Zuordnung bzw. .atlas).</summary>
    TrackerIndex: Integer;
    Title: string;
    /// <summary>Beschreibung ohne Codeausschnitt.</summary>
    Description: string;
    Code: string;
    /// <summary>Häkchen „Codeausschnitt mitsenden“ (issues.create.includeCode).</summary>
    IncludeCode: Boolean;
    /// <summary>„gleich beginnen“ möglich (Bereich „Meine Issues“ an).</summary>
    CanStart: Boolean;
    /// <summary>Version des Plugins und der IDE für die Vorbelegung einer Vorlage (#2137); Code ergänzt der Dialog
    /// aus Code, ein leerer Befund ist die Beschreibung.</summary>
    Facts: TAtlasIssueFormFacts;
    /// <summary>Issue zu einem Fehler (#2643): Typ und Vorlage für Fehler vorwählen.</summary>
    Bug: Boolean;
    /// <summary>Ähnliche Issues (#3805); nil = keine Suche, kein Kasten (issues.create.duplicates aus).</summary>
    Similar: IAtlasNewIssueSimilar;
    /// <summary>Suchtext zu einem Fehler-Entwurf (#2643), solange der vorgeschlagene Titel steht; '' = keiner.
    /// </summary>
    SimilarQuery: string;
    /// <summary>Feld-Id → Platzhalter (issues.github.templateFields, .atlas tracker.templateFields).</summary>
    Mappings: TAtlasIssueFormMappings;
    /// <summary>Adresse im Browser öffnen („Im Browser fortsetzen“); nil = Knopf fehlt.</summary>
    OnBrowse: TProc<string>;
    /// <summary>Vorlagen, Beschreibung und Texte zum Ergebnis; nie nil, wenn der Dialog öffnet.</summary>
    Rules: IAtlasNewIssueRules;
    /// <summary>Hinweise zu einem Fehlerbericht (#2646); nil = keine Zeilen „Hinweise“ (issues.create.bugCheck aus).
    /// </summary>
    HintRules: IAtlasNewIssueHintRules;
    /// <summary>Versionen, Wurzeln und Namen für HintRules.</summary>
    HintFacts: TAtlasNewIssueHintFacts;
    /// <summary>Grund, warum im Projekt von ATarget kein Issue entstehen darf (#2437); '' = erlaubt bzw. unbekannt.
    /// Die Frage liest fehlende Rechte im Hintergrund nach, bei GitHub je Repository: nicht je Taste fragen. nil = nie
    /// gesperrt.</summary>
    LockOf: TFunc<TAtlasTrackerTarget, string>;
    /// <summary>Nimmt entgegen, was nach jedem Lesen der Rechte laufen soll (#2437); mit nil endet das. nil = die
    /// Rechte ändern sich nicht, solange der Dialog offen ist.</summary>
    Watch: TProc<TProc>;
    /// <summary>Leere Vorbelegung ohne Tracker; Code mitnehmen ist an.</summary>
    class function Empty: TAtlasNewIssueSetup; static;
  end;

  TAtlasNewIssueFieldsDone = reference to procedure(const AFields: TAtlasNewIssueFields; ALoaded: Boolean);
  /// <summary>Listen des Trackers im Hintergrund laden; ADone im Hauptthread.</summary>
  TAtlasNewIssueLoadEvent = reference to procedure(const ATarget: TAtlasTrackerTarget;
    const ADone: TAtlasNewIssueFieldsDone);
  TAtlasNewIssueSendDone = reference to procedure(const AResult: TAtlasNewIssueResult);
  /// <summary>Issue im Hintergrund anlegen; ADone im Hauptthread.</summary>
  TAtlasNewIssueSendEvent = reference to procedure(const ATarget: TAtlasTrackerTarget;
    const ADraft: TAtlasNewIssueDraft; const ADone: TAtlasNewIssueSendDone);

  /// <summary>Dialog „Issue anlegen“; ohne Fenster die stille Fassung (abgebrochen).</summary>
  IAtlasNewIssueDialogs = interface
    ['{2B7F4C90-61DA-4E35-9C8B-A4E07D13F562}']
    /// <summary>Modal; True mit dem angelegten Issue in AResult, AStartNow für „gleich beginnen“.</summary>
    function Execute(const ASetup: TAtlasNewIssueSetup; const AOnLoad: TAtlasNewIssueLoadEvent;
      const AOnSend: TAtlasNewIssueSendEvent; out AResult: TAtlasNewIssueResult; out AStartNow: Boolean): Boolean;
  end;

  /// <summary>Editor der IDE für „Issue anlegen“: Vorschlag und Ort lesen, Kennung schreiben; ohne IDE still (kein
  /// Editor, nichts geschrieben).</summary>
  IAtlasNewIssueEditor = interface
    ['{C6094E1B-7A28-4F53-B2D6-0E8F15A9C347}']
    /// <summary>Ort und Vorschlag aus der aktiven Editoransicht; False ohne Editor.</summary>
    function Capture(out APlace: TAtlasNewIssuePlace; out AContext: TAtlasNewIssueContext): Boolean;
    /// <summary>Zeile von APlace in der aktiven Ansicht, wenn dort noch dieselbe Datei offen ist; False sonst.
    /// </summary>
    function LineAt(const APlace: TAtlasNewIssuePlace; out ALine: string): Boolean;
    /// <summary>Zeile von APlace durch ANew ersetzen (ein Rückgängig-Schritt); False ohne Editor oder
    /// schreibgeschützt.</summary>
    function WriteLine(const APlace: TAtlasNewIssuePlace; const ANew: string): Boolean;
  end;

  /// <summary>„Issue anlegen“ von außen (Base über Atlas.IDE.Tracker.Adapters.NewIssue, bekannte Fehler des
  /// Debuggers); ohne Start bzw. mit issues.create aus wirkungslos. Hauptthread.</summary>
  IAtlasNewIssueEntry = interface
    ['{5F3B0E92-D814-4A67-91C5-7B2E6A04D8F1}']
    /// <summary>issues.create an und gestartet.</summary>
    function Enabled: Boolean;
    /// <summary>Aus Befunden; mehrere ergeben ein Issue mit Liste.</summary>
    procedure FromFindings(const AFindings: TArray<TAtlasNewIssueFinding>);
    /// <summary>Aus einem Absturzfall (#1355): ATitle und ADescription vorgeschlagen, AFiles nach dem Anlegen
    /// zum Anhängen vorgewählt.</summary>
    procedure FromCrash(const ATitle, ADescription: string; const AFiles: TArray<TAtlasAttachFile>);
    /// <summary>Wie Enabled, dazu issues.create.fromCrash (#2643).</summary>
    function BugsEnabled: Boolean;
    /// <summary>Entwurf zu einer Exception, einem Absturz- oder Leckbericht (#2643): Stapel, Umgebung und Schritte
    /// vorbelegt, Typ „Fehler“ vorgewählt, ähnliche Issues kommen nach. Ohne BugsEnabled wirkungslos.</summary>
    procedure FromBug(const ASource: TAtlasIssueDraftSource);
  end;

implementation

uses
  System.DateUtils;

{ TAtlasGitHubMilestone }

class function TAtlasGitHubMilestone.Create(ANumber: Integer; const ATitle: string): TAtlasGitHubMilestone;
begin
  Result := Default(TAtlasGitHubMilestone);
  Result.Number := ANumber;
  Result.Title := ATitle;
end;

{ TAtlasGitHubFieldValue }

class function TAtlasGitHubFieldValue.Create(const AField: TAtlasGitHubIssueField;
  const AValue: string): TAtlasGitHubFieldValue;
begin
  Result.FieldId := AField.Id;
  Result.Kind := AField.Kind;
  Result.Value := AValue;
end;

{ TAtlasGitHubIssueMeta }

class function TAtlasGitHubIssueMeta.Empty: TAtlasGitHubIssueMeta;
begin
  Result := Default(TAtlasGitHubIssueMeta);
  Result.Forms := nil;
  Result.BlankAllowed := True;
  Result.Milestones := nil;
  Result.IssueTypes := nil;
  Result.Fields := nil;
end;

{ TAtlasGitHubDraft }

class function TAtlasGitHubDraft.Empty: TAtlasGitHubDraft;
begin
  Result := Default(TAtlasGitHubDraft);
  Result.Labels := nil;
  Result.Assignees := nil;
  Result.Projects := nil;
  Result.FieldValues := nil;
end;

{ TAtlasGitHubDropped }

function TAtlasGitHubDropped.Any: Boolean;
begin
  Result := Milestone or IssueType or (Length(Projects) > 0);
end;

class function TAtlasGitHubDropped.Empty: TAtlasGitHubDropped;
begin
  Result := Default(TAtlasGitHubDropped);
  Result.Projects := nil;
end;

{ TAtlasNewIssueContext }

class function TAtlasNewIssueContext.Empty: TAtlasNewIssueContext;
begin
  Result := Default(TAtlasNewIssueContext);
  Result.Lines := nil;
end;

{ TAtlasNewIssueFinding }

class function TAtlasNewIssueFinding.Create(const ARule, AMessage, ALocation,
  ALineText: string): TAtlasNewIssueFinding;
begin
  Result.Rule := ARule;
  Result.Message := AMessage;
  Result.Location := ALocation;
  Result.LineText := ALineText;
end;

{ TAtlasNewIssueFields }

class function TAtlasNewIssueFields.Empty: TAtlasNewIssueFields;
begin
  Result := Default(TAtlasNewIssueFields);
  Result.Types := nil;
  Result.Priorities := nil;
  Result.Assignees := nil;
  Result.GitHub := TAtlasGitHubIssueMeta.Empty;
end;

{ TAtlasNewIssueDraft }

class function TAtlasNewIssueDraft.Empty: TAtlasNewIssueDraft;
begin
  Result := Default(TAtlasNewIssueDraft);
  Result.GitHub := TAtlasGitHubDraft.Empty;
end;

{ TAtlasNewIssueResult }

class function TAtlasNewIssueResult.Create(AOutcome: TAtlasNewIssueOutcome): TAtlasNewIssueResult;
begin
  Result := Default(TAtlasNewIssueResult);
  Result.Outcome := AOutcome;
  Result.Dropped := TAtlasGitHubDropped.Empty;
end;

{ TAtlasNewIssueSimilar }

function TAtlasNewIssueSimilar.Text: string;
begin
  Result := Trim(Key + ' ' + Title);
  if State <> '' then
  begin
    Result := Result + ' (' + State + ')';
  end;
end;

function TAtlasNewIssueSimilar.SameAs(const AOther: TAtlasNewIssueSimilar): Boolean;
begin
  Result := (Key = AOther.Key) and (Title = AOther.Title) and (State = AOther.State) and
    (Resolved = AOther.Resolved) and SameDateTime(Created, AOther.Created);
end;

{ TAtlasNewIssueTracker }

class function TAtlasNewIssueTracker.Create(const ACaption: string;
  const ATarget: TAtlasTrackerTarget): TAtlasNewIssueTracker;
begin
  Result.Caption := ACaption;
  Result.Target := ATarget;
end;

{ TAtlasNewIssueSetup }

class function TAtlasNewIssueSetup.Empty: TAtlasNewIssueSetup;
begin
  Result := Default(TAtlasNewIssueSetup);
  Result.Trackers := nil;
  Result.IncludeCode := True;
  Result.Mappings := nil;
  Result.OnBrowse := nil;
  Result.Similar := nil;
  Result.Rules := nil;
end;

{ TAtlasNewIssuePlace }

class function TAtlasNewIssuePlace.None: TAtlasNewIssuePlace;
begin
  Result := Default(TAtlasNewIssuePlace);
end;

end.
