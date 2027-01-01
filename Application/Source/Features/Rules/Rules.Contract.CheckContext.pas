/// <summary>Umfeld einer Prüfung im Editor: Regeln, Einstellungen, Projekt und Dienste einer Datei.</summary>
/// <remarks>
/// Der Host baut das Umfeld je Datei und setzt dafür IRuleContextSource um, die Anbieter von Rules prüfen damit. Den Lauf der
/// Regeln darüber gibt IRuleChecks nach außen; im Feature steht er in Rules.Internals.CheckContext.</remarks>
unit Rules.Contract.CheckContext;

interface

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Checks.Contract,
  Atlas.Common.Projects.Contract.Group,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Findings.Contract.Baseline,
  Atlas.Common.Findings.Contract.Memo,
  Rules.Contract;

type
  /// <summary>Was die Prüfregeln für ein Dokument brauchen.</summary>
  TRuleCheckContext = record
    Rules: TArray<IRule>;
    Settings: TServerSettings;
    /// <summary>Pfad relativ zum Ordner der Konfiguration, '' wenn unbekannt.</summary>
    RelativePath: string;
    /// <summary>Bekannte Treffer, die ausgeblendet werden (#97); nil = keine Baseline.</summary>
    Baseline: IRuleBaseline;
    /// <summary>Index, Nachladen, Unit-Suche, Packages, Projekte der Gruppe und Namenskonvention (#1112);
    /// derselbe Weg wie bei MCP und Linter.</summary>
    Services: TCheckServices;
    /// <summary>Formulardatei neben der Unit (#123); '' ohne.</summary>
    FormText: string;
    /// <summary>Pfad der Formulardatei (#309); '' ohne.</summary>
    FormFile: string;
    /// <summary>Liest die Formulardatei für Project; nil = wie TCheckProject.ReadForm.</summary>
    ReadForm: TProjectReadText;
    /// <summary>Dateien neben der Unit, z. B. .dcr (#114); nil = keine.</summary>
    ReadFile: TRuleFileReader;
    /// <summary>Gibt es eine Datei neben der Unit (#1379)? nil = unbekannt.</summary>
    FileExists: TRuleFileExists;
    /// <summary>Gibt es einen Ordner relativ zur Unit oder absolut (#3127)? nil = unbekannt.</summary>
    FolderExists: TRuleFileExists;
    /// <summary>.pas-Dateien eines Ordners samt Unterordnern (#3124); nil = unbekannt.</summary>
    ListUnits: TRuleListUnits;
    /// <summary>Absoluter Pfad der Datei (#46).</summary>
    FileName: string;
    /// <summary>Anwendungsart des Projekts der Datei (#926); Unknown ohne Projekt.</summary>
    Application: TApplicationKind;
    /// <summary>Name des Projekts ohne Endung (#943); '' ohne Projekt.</summary>
    ProjectName: string;
    /// <summary>Automatisch erzeugte Formulare in der Reihenfolge der .dpr (#956); nil ohne Projekt.</summary>
    AutoCreateForms: TArray<string>;
    /// <summary>Pfad der .dpr zu AutoCreateForms (#1055); '' ohne Projekt.</summary>
    ProjectMainSource: string;
    /// <summary>Abbruch zwischen den Prüfregeln; nil = nie. Setzt Compute.</summary>
    Cancelled: TRuleCancelled;
    /// <summary>Prüfung für den Editor (TRuleContext.Live, #896); die Komposition setzt es.</summary>
    Live: Boolean;
    /// <summary>Zuletzt gerechnete Treffer je Datei und Text: Die Diagnose legt ab, die Code-Aktion liest
    /// (2.0-stable); nil = keine.</summary>
    Memo: IRuleFindingsMemo;
    /// <summary>Befund-Cache des Hosts (#3957): SharedFindings übernimmt daraus, was noch gilt, und rechnet sonst alle
    /// oder nur die betroffenen Regeln; nil = immer alle.</summary>
    Store: IFindingsStore;
    /// <summary>Zwischenstand vor den Regeln, die andere Dateien lesen (TRuleEngine.Run); nil = keiner. Nur der
    /// eigene Lauf meldet ihn, nicht das Warten auf einen fremden im Memo.</summary>
    Interim: TRuleInterim;
    /// <summary>Projekt der Datei AFileName und Dienste dieses Umfelds für eine Prüfung wie bei --check.</summary>
    function Project(const AFileName: string): TCheckProject;
  end;

  /// <summary>Regeln und Einstellungen für AUri; False = keine Regeln prüfen. Hintergrund-Thread.</summary>
  TRuleContextProvider = reference to function(const AUri: string; out AContext: TRuleCheckContext): Boolean;

  /// <summary>Text der Datei (geöffnet vor Platte) und Umfeld der Prüfregeln zu AUri; False ohne Text.</summary>
  TRuleOwnershipInput = reference to function(const AUri: string; out AText: string;
    out ARules: TRuleCheckContext): Boolean;

  /// <summary>Umfeld der Prüfregeln je Datei; setzt der Host um. Threadsicher.</summary>
  IRuleContextSource = interface
    ['{C7E20B95-4D1F-4A83-B6F0-58A9D3127E4C}']
    /// <summary>Umfeld der Datei AUri für --check, MCP und die Prüfungen auf Anfrage.</summary>
    function RuleContextFor(const AUri: string; out AContext: TRuleCheckContext): Boolean;
    /// <summary>Wie RuleContextFor für die Prüfung im Editor: ohne Regeln, solange ruleChecks.enabled aus ist; ein
    /// Wechsel steht im Log.</summary>
    function LiveRuleContextFor(const AUri: string; out AContext: TRuleCheckContext): Boolean;
    /// <summary>Einstellungen, Index oder andere Dateien haben sich geändert: Gemerkte Treffer gelten auch bei gleichem
    /// Text nicht mehr.</summary>
    procedure Expire;
  end;

implementation

{ TRuleCheckContext }

function TRuleCheckContext.Project(const AFileName: string): TCheckProject;
begin
  Result := Default(TCheckProject);
  Result.Application := Application;
  Result.Name := ProjectName;
  Result.AutoCreateForms := AutoCreateForms;
  Result.ProjectMainSource := ProjectMainSource;
  Result.FileName := AFileName;
  Result.Services := Services;
  Result.ReadForm := ReadForm;
end;

end.
