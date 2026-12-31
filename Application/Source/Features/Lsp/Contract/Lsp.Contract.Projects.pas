/// <summary>Vertrag der Befehle über Units eines Projekts: Uses-Graph, Namensräume, Fingerabdruck eines
/// Builds, Textleser der Projektdateien und Fundorte einer Unit.</summary>
unit Lsp.Contract.Projects;

interface

uses
  System.JSON,
  Atlas.Common.Architecture.Contract,
  Atlas.Common.JsonRpc.Contract.Commands,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Projects.Contract.UnitLookup;

type
  /// <summary>Optionen des Graphen für die Datei (Namensräume und Wurzel ihres Projekts).</summary>
  TLspUnitRelationsOptionsFunc = reference to function(const AFileName: string): TUsesGraphOptions;

  /// <summary>Namensräume des Projekts für die Namensauflösung.</summary>
  TLspDataAccessNamespacesFunc = reference to function: TArray<string>;

  /// <summary>Fingerabdruck eines Builds (#569): Befehl atlas.server.buildFingerprint; die Dateien des Stands
  /// brauchen auch die Schnappschüsse und die betroffenen Projekte der Gruppe.</summary>
  ILspBuildFingerprint = interface(IServerCommandFeature)
    ['{5D0C7F2E-91B8-4A36-8E47-C2F6A03B9D15}']
    /// <summary>Beantwortet den Befehl; der Aufrufer übernimmt das Ergebnis.</summary>
    function Execute(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Dateien des Stands zu Projekt, Konfiguration und Plattform; APending, solange der Index
    /// entsteht.</summary>
    function CurrentFiles(const AProject, AConfig, APlatform: string; out AFiles: TArray<TFingerprintFile>;
      out APending: Boolean): Boolean;
  end;

  /// <summary>Text von AFileName; False, wenn die Datei nicht lesbar ist.</summary>
  TLspProjectTextReader = reference to function(const AFileName: string; out AText: string): Boolean;

  /// <summary>Unit-Suche und Index des geladenen Projekts AProject (Pfad der .dproj; '' = aktives Projekt); False,
  /// wenn das Projekt nicht geladen ist.</summary>
  TLspUnitSourcesFind = reference to function(const AProject: string; out ALookup: IUnitLookup;
    out AIndex: ISymbolIndex): Boolean;

implementation

end.
