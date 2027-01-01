/// <summary>Was die MCP-Werkzeuge vom Arbeitsbereich brauchen: Einstellungen, Dateien, Index und Abfragen.</summary>
/// <remarks>
/// Was die MCP-Werkzeuge vom Arbeitsbereich des Servers brauchen: Einstellungen, Projektdateien, Namensräume,
/// Index, Nachladen von Units, Symbole je Datei, Code-Abfragen und den Stand des Index. Der Host verbindet es mit der
/// Arbeitsbereichsgruppe (Adapters.Mcp.Workspace); die MCP-Werkzeuge kennen nur diese Unit.</remarks>
unit Mcp.Contract.Workspace;

interface

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Projects.Contract.UnitLookup,
  Atlas.Common.Query.Contract,
  Atlas.Common.Documents.Contract;

type
  IMcpWorkspace = interface
    ['{D6FE62E6-E657-42F7-87E0-3CDE1844D1BF}']
    /// <summary>Wirksame Einstellungen des Hauptprojekts.</summary>
    function Settings: TServerSettings;
    /// <summary>Wirksame Einstellungen des Projekts der Gruppe, zu dem AFileName gehört, sonst des Hauptprojekts.
    /// </summary>
    function SettingsOf(const AFileName: string): TServerSettings;
    /// <summary>atlas.json des Hauptprojekts; '' ohne Datei.</summary>
    function SettingsFile: string;
    /// <summary>Globale Einstellungsdatei (%APPDATA%\Atlas\settings.json); ohne APPDATA TAppData.Roaming.</summary>
    function GlobalSettingsFile: string;
    /// <summary>Namensräume des Hauptprojekts (Unit-Präfixe).</summary>
    function Namespaces: TArray<string>;
    /// <summary>Quelldateien des Hauptprojekts.</summary>
    function ProjectFiles: TArray<string>;
    /// <summary>Quelldateien aller Projekte der Gruppe.</summary>
    function AllFiles: TArray<string>;
    /// <summary>Projekte geladen und Index fertig? Sonst der Grund in AReason.</summary>
    function Ready(out AReason: string): Boolean;
    /// <summary>Wartet, bis der Index aller Projekte seit dem Laden einmal fertig war; False nach ATimeoutMs.</summary>
    function WaitForIndex(ATimeoutMs: Cardinal): Boolean;
    /// <summary>Name des Programms, das den Server gestartet hat (Anmeldung am Index-Cache); '' ohne.</summary>
    function Client: string;
    /// <summary>Sitzung dieses Prozesses (#2616): mit Client die Herkunft der Aufträge an die IDE; '' ohne.
    /// </summary>
    function Session: string;
    /// <summary>Symbolindex aller Projekte der Gruppe.</summary>
    function Index: ISymbolIndex;
    /// <summary>Unit-Suche des Hauptprojekts in der Reihenfolge des Compilers (#2624); nil, solange das Projekt noch
    /// nicht geladen ist.</summary>
    function UnitLookup: IUnitLookup;
    /// <summary>Lädt AUnitName über die Suchpfade des ersten Projekts nach, das sie findet.</summary>
    function EnsureUnit(const AUnitName: string): Boolean;
    /// <summary>EnsureUnit als Methodenreferenz für Dienste, die nachladen.</summary>
    function UnitLoader: TEnsureUnitFunc;
    /// <summary>Defines des Projekts, zu dem AFileName gehört (#1112); leer, solange keines geladen ist.</summary>
    function DefinesOf(const AFileName: string): TArray<string>;
    /// <summary>Include-Pfade des Hauptprojekts; Werkzeuge dürfen auch dort lesen (#99).</summary>
    function IncludePaths: TArray<string>;
    /// <summary>Symbole und Include-Dateien zu AFileName (#860).</summary>
    function CheckSource(const AFileName: string): TPascalSource;
    /// <summary>Code-Abfragen über alle Projekte der Gruppe (#1351).</summary>
    function Queries: ICodeQueries;
    /// <summary>Codepages je Ordner (format.encoding) für Dateien ohne BOM; nil = UTF-8.</summary>
    function Encodings: IFileEncodings;
    /// <summary>Stand des Namensindex der Bibliothek (#4020) für das Hauptprojekt; der Editor baut ihn auf.</summary>
    function LibraryNames: TLibraryNameStage;
  end;

implementation

end.
