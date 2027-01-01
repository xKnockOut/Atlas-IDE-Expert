/// <summary>Was eine Prüfung einer Datei vom Host bekommt: Projekt, Dienste des Arbeitsbereichs und Typen der laufenden
/// IDE (Contract der Prüfregeln).</summary>
/// <remarks>
/// Was eine Prüfung einer Datei vom Host bekommt: Projekt der Datei, Dienste des Arbeitsbereichs (Symbolindex,
/// Unit-Suche, Projekte der Gruppe, Abfragen) und die Typen der laufenden IDE. Der Arbeitsbereich füllt sie, die
/// Prüfregeln lesen sie; so kennt der Host die Regeln nicht und die Regeln nicht den Arbeitsbereich. Was die Regeln
/// für Korrekturen von Refactorings brauchen, steht in Atlas.Common.Checks.Contract.Refactorings. Dazu die Ablage der
/// Befunde über Läufe hinweg (IFindingsStore, #3957), die der Host den Prüfregeln stellt.</remarks>
unit Atlas.Common.Checks.Contract;

interface

uses
  Atlas.Common.Pascal.Contract,
  System.SysUtils,
  Atlas.Common.Index.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Licenses.Contract,
  Atlas.Common.Query.Contract,
  Atlas.Common.Sbom.Contract,
  Atlas.Common.Projects.Contract.Group,
  Atlas.Common.Projects.Contract.UnitLookup,
  Atlas.Common.Checks.Contract.Refactorings;

type
{$SCOPEDENUMS ON}
  /// <summary>Was eine Regel außer der geprüften Unit liest (#3957); jede Stufe schließt die vorigen ein.</summary>
  TRuleReach = (
    /// <summary>Nur die Unit, ihre Formulardatei und den sichtbaren Teil ihrer uses-Hülle.</summary>
    Hull,
    /// <summary>Was die Units des Projekts deklarieren, und Projekt-, Formular- und Include-Dateien.</summary>
    Declarations,
    /// <summary>Auch die Rümpfe anderer Units.</summary>
    Bodies);

  /// <summary>Was ein Eintrag im Cache für eine Datei taugt; jede Stufe schließt die vorigen ein.</summary>
  TFindingsCacheHit = (
    /// <summary>Ganz prüfen.</summary>
    None,
    /// <summary>Die unit-lokalen Befunde gelten, die projektweiten Regeln rechnen neu.</summary>
    UnitOnly,
    /// <summary>Nur die Regeln, die fremde Rümpfe lesen, rechnen neu.</summary>
    BodiesOnly,
    /// <summary>Alle Befunde gelten.</summary>
    Complete);
{$SCOPEDENUMS OFF}

  /// <summary>Reichweite der Regel mit der Kennung ARuleId.</summary>
  TRuleReachOf = reference to function(const ARuleId: string): TRuleReach;

  /// <summary>Prüft eine Datei: bei None mit allen Regeln, sonst nur mit denen, die bei AHit neu rechnen, und liefert
  /// nur deren Befunde.</summary>
  TFindingsRun = reference to function(AHit: TFindingsCacheHit): TArray<TRuleFinding>;

  /// <summary>Ablage der Befunde über Läufe hinweg (Befund-Cache, #3957), vom Host gestellt. Die Prüfregeln wissen, wie
  /// sie eine Datei ganz oder nur mit einem Teil der Regeln prüfen (TFindingsRun), der Host, was noch gilt.</summary>
  IFindingsStore = interface
    ['{3D8B61F4-5A27-4C9E-B1D0-7E42A96C38F5}']
    /// <summary>Befunde der Datei AFileName (absolut) mit dem Inhalt AText: aus der Ablage, solange sie gelten, sonst
    /// mit ARun gerechnet und aufgenommen. Ausnahmen aus ARun gehen durch. Threadsicher.</summary>
    function Obtain(const AFileName, AText: string; const ARun: TFindingsRun): TArray<TRuleFinding>;
  end;

  /// <summary>Typen, die die laufende IDE aus ihren geladenen Packages kennt (RTTI der BPLs, über
  /// RegisterComponents angemeldete Komponenten), auch ohne Quelltext. unresolved-type und unresolved-identifier
  /// schweigen für einen solchen Typ, wenn seine Unit im uses steht. nil = ohne IDE (Linter, MCP).</summary>
  ICheckIdeTypes = interface
    ['{5B0E7C42-91D3-4F6A-8E27-C4A1D96B3F05}']
    /// <summary>Units, in denen die IDE einen Typ ATypeName (ohne Unit-Präfix, ohne Groß-/Kleinschreibung)
    /// kennt; nil = unbekannt.</summary>
    function UnitsOf(const ATypeName: string): TArray<string>;
  end;

  /// <summary>Gedächtnis der Prüfregeln über Prüfläufe hinweg (TCheckMemory in Atlas.Common.Checks.Memory): Eine
  /// Regel legt je Schlüssel (Regel und Datei) eine Antwort mit dem Fingerabdruck dessen ab, wovon sie abhängt, und
  /// nimmt sie bei der nächsten Prüfung mit demselben Fingerabdruck wieder. Threadsicher.</summary>
  ICheckMemory = interface
    ['{6E2A9C13-4B7D-4F08-A1E5-93C0D7B28F64}']
    /// <summary>Nimmt den Wert zu AKey heraus, wenn er mit AFingerprint abgelegt wurde; der Aufrufer besitzt ihn
    /// dann. Sonst nil; ein Wert mit anderem Fingerabdruck wird verworfen.</summary>
    function Take(const AKey, AFingerprint: string): TObject;
    /// <summary>Legt AValue zu AKey mit AFingerprint ab und übernimmt den Besitz; ein vorhandener Wert wird
    /// freigegeben. Ohne Fingerabdruck ('') wird AValue gleich freigegeben.</summary>
    procedure Keep(const AKey, AFingerprint: string; AValue: TObject);
    /// <summary>True, wenn sich auch Antworten zu einer einzelnen geprüften Datei lohnen, weil der Host sie wieder prüft
    /// (Editor). False in einem Lauf, der jede Datei einmal prüft (--check): Dort lohnt nur, was mehrere Dateien
    /// brauchen, und die Regel spart sich den Fingerabdruck.</summary>
    function ChecksFilesAgain: Boolean;
    /// <summary>Der gemeinsame Wert zu AKey; beim ersten Mal legt ACreate ihn an. Er bleibt im Gedächtnis, gehört ihm
    /// bis zum Ende und wird nie verdrängt: Alle Prüfungen nutzen ihn gleichzeitig, er muss also threadsicher sein
    /// und seine Größe selbst begrenzen.</summary>
    function Shared(const AKey: string; const ACreate: TFunc<TObject>): TObject;
  end;

  /// <summary>Eine Bibliothek eines Projekts aus der Stückliste (#3614, #3615), mit Version, Lizenz und der Stufe,
  /// die sbom.licenses der Lizenz gibt.</summary>
  TCheckLibrary = record
    /// <summary>Name der Komponente in der Stückliste, meist der Ordnername.</summary>
    Name: string;
    /// <summary>Wurzelordner der Bibliothek (absolut).</summary>
    Folder: string;
    /// <summary>Zahl der Units der Bibliothek, die das Projekt verwendet.</summary>
    UnitCount: Integer;
    /// <summary>Erkannte oder eingetragene Version; '' = fehlt.</summary>
    Version: string;
    /// <summary>Erkannte oder eingetragene Lizenz (SPDX-Ausdruck); '' = fehlt.</summary>
    License: string;
    /// <summary>Datei, aus der die Lizenz erkannt wurde (COPYING); '' = nicht erkannt.</summary>
    LicenseFile: string;
    /// <summary>Stufe der Lizenz nach sbom.licenses.deny und .review (#3615), mit der Kennung und dem Muster, die sie
    /// bestimmen; Allowed ohne Lizenz.</summary>
    Verdict: TLicenseVerdict;
  end;

  /// <summary>Die Bibliotheken eines Projekts (#3614): unvollständige, verwendete und solche mit Schwachstellen, vom
  /// Host aus derselben Stückliste wie
  /// --sbom gerechnet; jeder Aufruf kann Dateien lesen und Git befragen.</summary>
  ICheckLibraries = interface
    ['{7A3C5E19-2B84-4D60-9F1A-C5E28B0D7436}']
    /// <summary>Bibliotheken des Projekts mit Hauptquelltext AMainSource (.dpr/.dpk), denen Version oder Lizenz
    /// fehlt; nil, wenn alle vollständig sind oder die Stückliste sich nicht bilden lässt.</summary>
    function Incomplete(const AMainSource: string): TArray<TCheckLibrary>;
    /// <summary>Alle Bibliotheken des Projekts mit Hauptquelltext oder Projektdatei AMainSource (#3615), je mit der
    /// Stufe ihrer Lizenz; nil, wenn die Stückliste sich nicht bilden lässt. Das Bilden kostet (Lizenzdateien,
    /// Git): wer es je Datei braucht, hebt das Ergebnis auf (UsesDerived).</summary>
    function Used(const AMainSource: string): TArray<TCheckLibrary>;
    /// <summary>Komponenten des Projekts mit Hauptquelltext AMainSource, zu denen OSV.dev Schwachstellen kennt oder
    /// deren Fassung keine Updates mehr bekommt (#3616); nil ohne Treffer und mit sbom.vulnerabilities off. Kann über
    /// das Netz fragen: nicht unter einer Sperre aufrufen.</summary>
    function Vulnerable(const AMainSource: string): TArray<TSbomComponentCheck>;
    /// <summary>Stand der Einstellungen, von denen die Antworten abhängen (sbom.components, sbom.licenses): Ändert er
    /// sich, ist ein aufgehobenes Ergebnis veraltet.</summary>
    function Fingerprint: string;
  end;

  /// <summary>Dienste des Projekts für die Prüfung (#1112): Symbolindex, Nachladen von Units, Unit-Suche,
  /// Packages, Projekte der Gruppe und Namenskonvention. Ein Weg für LSP-Server, MCP und Linter: Der
  /// Arbeitsbereich liefert sie (TCoreWorkspace.CheckServices), TRuleContext.UseServices trägt sie in den
  /// Regelkontext ein.
  /// Default = ohne Index; Regeln, die ihn brauchen, schweigen dann.</summary>
  TCheckServices = record
    /// <summary>Symbolindex für Typen aus anderen Units und der RTL (#125); nil = keiner.</summary>
    Index: ISymbolIndex;
    /// <summary>Units bedarfsweise nachladen (Namensauflösung, #178); nil = nur der vorhandene Index.</summary>
    EnsureUnit: TEnsureUnitFunc;
    /// <summary>Namespaces des Projekts für Unit-Namen ohne Präfix; leer ohne Projekt.</summary>
    Namespaces: TArray<string>;
    /// <summary>Unit-Suche wie beim Compiler (#1016); nil = unbekannt.</summary>
    Units: IUnitLookup;
    /// <summary>Inhalt der Packages aus requires (#46); nil = unbekannt.</summary>
    PackageProvides: TPackageProvides;
    /// <summary>requires eines Packages (für die Kette der requires); nil = nur die direkten.</summary>
    PackageRequires: TPackageRequires;
    /// <summary>Antworten zum Index über alle Units des Arbeitsbereichs; nil = je Unit neu.</summary>
    NameFacts: IIndexNameFacts;
    /// <summary>Projekte der Gruppe für projektweite Regeln (#1102); nil = unbekannt.</summary>
    ProjectFiles: IProjectGroupFiles;
    /// <summary>Präfixe der Projektdatei .atlas (#1111); leer = unbekannt.</summary>
    Naming: TProjectNaming;
    /// <summary>Warnungen der .dproj als "Bezeichner=Wert" (#1378); leer = ohne Projekt.</summary>
    ProjectWarnings: TArray<string>;
    /// <summary>Code-Abfragen des Arbeitsbereichs (#1351); nil = keine.</summary>
    Queries: ICodeQueries;
    /// <summary>Typen der laufenden IDE ohne Quelltext; nil = ohne IDE.</summary>
    IdeTypes: ICheckIdeTypes;
    /// <summary>Refactorings für Korrekturen, vom Host über Adapter; je Eintrag nil = nicht verfügbar.</summary>
    Refactorings: TCheckRefactorings;
    /// <summary>Gedächtnis der Regeln über Prüfläufe hinweg; nil = jede Prüfung rechnet neu.</summary>
    Memory: ICheckMemory;
    /// <summary>Bibliotheken des Projekts, z. B. für sbom-component-incomplete (#3614); nil = unbekannt.
    /// </summary>
    Libraries: ICheckLibraries;
    /// <summary>Symbole, Includes und Declared je Datei aus ihrem Projekt; nil = Vordefinitionen.</summary>
    SourceOf: TPascalSourceFunc;
  end;

  /// <summary>Projekt einer geprüften Datei (#943); Default = unbekannt.</summary>
  TCheckProject = record
    Application: TApplicationKind;
    /// <summary>Name ohne Endung, z. B. Atlas.IDE.Expert.</summary>
    Name: string;
    /// <summary>Automatisch erzeugte Formulare in der Reihenfolge der .dpr (#956).</summary>
    AutoCreateForms: TArray<string>;
    /// <summary>Absoluter Pfad der geprüften Datei (#1054); '' = unbekannt. Damit sehen die Regeln die
    /// Formulardatei daneben (FormText) und lesen Dateien neben der Unit (ReadFile) wie im Server.</summary>
    FileName: string;
    /// <summary>Pfad der .dpr zu AutoCreateForms (#1055); '' = unbekannt.</summary>
    ProjectMainSource: string;
    /// <summary>Index und weitere Dienste des Projekts (#1112); Default = ohne Index.</summary>
    Services: TCheckServices;
    /// <summary>Liest die Formulardatei neben der geprüften Datei, etwa aus dem Editor (#2585); nil = von der
    /// Platte ohne Codepage des Arbeitsbereichs.</summary>
    ReadForm: TProjectReadText;
  end;

  /// <summary>Projekt und Dienste (Index, #1112) je Datei, etwa aus den Arbeitsbereichen des MCP-Servers.</summary>
  TCheckProjectFunc = reference to function(const AFileName: string): TCheckProject;

implementation

end.
