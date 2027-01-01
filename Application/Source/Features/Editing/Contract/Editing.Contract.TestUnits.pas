/// <summary>Testunits (#274, #189, #1226, #1873, #2173) für den Host.</summary>
/// <remarks>Testprogramm, Gegenstück, Code-Aktionen und die Antworten der Befehle. Erzeugt in Editing.Composition; die
/// Befehle meldet Editing.Adapters.TestUnitCommands an.</remarks>
unit Editing.Contract.TestUnits;

interface

uses
  Atlas.Common.Pascal.Contract,
  System.JSON,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Logging.Contract,
  Editing.Contract;

type
  /// <summary>Arbeitsbereich einer Datei, wie ihn die Testunits brauchen.</summary>
  TEditingTestWorkspace = record
    /// <summary>Wurzel des Arbeitsbereichs.</summary>
    Root: string;
    Settings: TServerSettings;
    /// <summary>Hauptdateien (.dpr) aller geladenen Projekte, in der Reihenfolge der Projekte.</summary>
    MainSources: TArray<string>;
  end;

  /// <summary>Arbeitsbereich zur Datei AFileName; False ohne.</summary>
  TEditingTestWorkspaceFunc = reference to function(const AFileName: string;
    out AWorkspace: TEditingTestWorkspace): Boolean;

  /// <summary>Was die Testunits vom Host brauchen.</summary>
  TEditingTestUnitServices = record
    Logger: ILogger;
    Documents: IDocumentStore;
    Index: ISymbolIndex;
    /// <summary>Geöffnete Dokumente vor der Platte; nach Pfad.</summary>
    ReadText: TDocumentReadText;
    /// <summary>Symbole, Includes und Declared je Datei aus ihrem Projekt; nil = Vordefinitionen.</summary>
    SourceOf: TPascalSourceFunc;
    WorkspaceOf: TEditingTestWorkspaceFunc;
  end;

  /// <summary>Testprogramm eines Arbeitsbereichs.</summary>
  TEditingTestProgram = record
    /// <summary>Datei (.dpr); '' wenn keins gefunden.</summary>
    FileName: string;
    /// <summary>Namensmuster der Testunits (testUnits.pattern).</summary>
    Pattern: string;
  end;

  /// <summary>Wie IEditingTestUnits.TestProgram, für Teile, die nur das brauchen.</summary>
  TEditingTestProgramFunc = reference to function(const AUri: string; out AProgram: TEditingTestProgram): Boolean;

  /// <summary>Testunits des Servers, threadsicher.</summary>
  IEditingTestUnits = interface
    ['{7A6E3D91-2C4B-45F8-B0A7-E15D82F93C46}']
    /// <summary>Testprogramm des Arbeitsbereichs von AUri; False ohne Arbeitsbereich.</summary>
    function TestProgram(const AUri: string; out AProgram: TEditingTestProgram): Boolean;
    /// <summary>Testunit zur Unit AUri mit Text AText für /test (#295); False mit ATarget.Reason.</summary>
    function SlashTarget(const AUri, AText: string; out ATarget: TSlashTestUnit): Boolean;
    /// <summary>Code-Aktionen in Zeile ALine (ab 0) von AUri. Der Aufrufer übernimmt die Objekte.</summary>
    function Actions(const AUri: string; ALine: Integer): TArray<TJSONObject>;
    /// <summary>Antwort auf atlas.server.testUnit; der Aufrufer übernimmt sie, ebenso bei den folgenden.</summary>
    function Counterpart(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Antwort auf atlas.server.testFromDebugStop (#1873).</summary>
    function TestFromDebugStop(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Antwort auf atlas.server.boundaryTests (#2173).</summary>
    function BoundaryTests(const AArguments: TJSONArray): TJSONValue;
  end;

implementation

end.
