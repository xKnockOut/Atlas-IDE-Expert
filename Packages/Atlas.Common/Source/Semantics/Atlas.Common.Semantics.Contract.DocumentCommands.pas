/// <summary>Contract des Framework-Features Semantics: was die Befehle an einem Dokument vom Server brauchen.</summary>
/// <remarks>Features nehmen die Dienste in ihre eigenen Contracts auf; die Basis der Befehle steht in
/// Atlas.Common.Semantics.DocumentCommands.</remarks>
unit Atlas.Common.Semantics.Contract.DocumentCommands;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Projects.Contract;

type
  /// <summary>Liste von Namen, z. B. Dateien des Projekts oder Namensräume.</summary>
  TDocumentNamesFunc = reference to function: TArray<string>;
  /// <summary>Projekt einer Datei; False ohne.</summary>
  TDocumentProjectFunc = reference to function(const AFileName: string; out AProject: TProjectInfo): Boolean;

  /// <summary>Was die Befehle vom Server brauchen.</summary>
  TDocumentCommandServices = record
    Logger: ILogger;
    Documents: IDocumentStore;
    Index: ISymbolIndex;
    /// <summary>Lädt eine Unit in den Index, wenn sie fehlt.</summary>
    EnsureUnit: TEnsureUnitFunc;
    /// <summary>Namensräume des Projekts.</summary>
    Namespaces: TDocumentNamesFunc;
    /// <summary>Geöffnete Dokumente vor der Platte.</summary>
    ReadText: TDocumentReadText;
    /// <summary>Quelle der Symbole je Datei (Projekt); nil = Vordefinitionen.</summary>
    SourceOf: TPascalSourceFunc;
    /// <summary>Projekt des Arbeitsbereichs einer Datei.</summary>
    ProjectFor: TDocumentProjectFunc;
  end;

implementation

end.
