/// <summary>Befehle der Atlas-Suche im Plugin, die Wissen des Servers brauchen.</summary>
/// <remarks>
/// Internals-Rolle Shell: Befehle der Atlas-Suche im Plugin, die Wissen des Servers brauchen: Werte in allen
/// Schreibweisen (#2607, atlas.server.findValue), Suche nach Bedeutung (#2294, atlas.server.searchMeaning) und Herkunft
/// einer Ausgabe (#2613, atlas.server.findOutputSource); dazu der Textwert einer Konstanten aus dem Index (#2642,
/// atlas.server.constantValue, die Programmversion des Release-Wächters), die Bibliotheken, die ein Projekt zur
/// Laufzeit lädt (#2659, atlas.server.loadedLibraries, die Bereitstellungsprüfung der Build-Pipeline), fehlende
/// Begleitänderungen (#3921, atlas.server.coChange, die Prüfung vor dem Compile) und die Suche im Verlauf (#2289,
/// atlas.server.searchHistory und atlas.server.historyChange). Die Komposition reicht Index, Quelltext, die eigenen
/// Synonyme, die Pflichtdateien, den Abgleich der Begleitänderungen und die Versionsverwaltung herein.</remarks>
unit Shell.Composition.SearchCommands;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.JsonRpc.Contract.Commands,
  Lsp.Adapters.Commands,
  Lsp.CoChange,
  Lsp.Contract.Search;

type
  /// <summary>Was die Befehle der Suche von der Komposition brauchen.</summary>
  TShellSearchServices = record
    Index: ISymbolIndex;
    ReadText: TDocumentReadText;
    /// <summary>navigation.meaningSynonyms für eine Datei (#2294).</summary>
    MeaningSynonyms: TLspMeaningSynonyms;
    /// <summary>Entsteht der Index eines Projekts noch? (#4002)</summary>
    Indexing: TLspOutputIndexing;
    /// <summary>deployment.required der Einstellungen zum Projekt (#2659) als JSON-Objekt-Text.</summary>
    RequiredFiles: TLspRequiredFiles;
    /// <summary>Fehlende Begleitänderungen zu einem Projekt (#3921).</summary>
    CoChange: TLspCoChangeFunc;
    /// <summary>Versionsverwaltung zu einer Datei (#2289).</summary>
    HistorySource: TLspHistorySource;
    /// <summary>requestTimeoutMs in ms, für die Suche im Verlauf.</summary>
    RequestTimeout: TLspHistoryTimeout;
  end;

  TShellSearchCommands = class
  private
    /// <summary>Befehle der Suche in der Reihenfolge ihrer Anmeldung.</summary>
    FFeatures: TArray<IServerCommandFeature>;
    /// <summary>Befehl atlas.server.coChange.</summary>
    FCoChange: TLspCoChange;
  public
    /// <summary>Suchbefehle mit den Diensten AServices.</summary>
    constructor Create(const AServices: TShellSearchServices);
    destructor Destroy; override;
    /// <summary>Lesende Befehle, nebenläufig: Die Suchleiste fragt bei jedem Tastendruck, eine Frage liest beim
    /// ersten Mal alle Projekt-Units.</summary>
    procedure RegisterCommands(ACommands: TLspCommands);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Lsp.Adapters.ValueSearch,
  Lsp.Adapters.MeaningSearch,
  Lsp.Adapters.OutputSearch,
  Lsp.Adapters.ConstantValue,
  Lsp.Adapters.LoadedLibraries,
  Lsp.Adapters.HistorySearch;

{ TShellSearchCommands }

constructor TShellSearchCommands.Create(const AServices: TShellSearchServices);
begin
  inherited Create;
  FFeatures := TArray<IServerCommandFeature>.Create(
    TLspValueSearch.Create(AServices.Index, AServices.ReadText),
    TLspMeaningSearch.Create(AServices.Index, AServices.ReadText, AServices.MeaningSynonyms),
    TLspOutputSearch.Create(AServices.Index, AServices.ReadText, AServices.Indexing),
    TLspConstantValue.Create(AServices.Index),
    TLspLoadedLibraries.Create(AServices.ReadText, AServices.RequiredFiles),
    TLspHistorySearch.Create(AServices.HistorySource, AServices.RequestTimeout));
  FCoChange := TLspCoChange.Create(AServices.CoChange);
end;

destructor TShellSearchCommands.Destroy;
begin
  FreeAndNil(FCoChange);
  inherited;
end;

procedure TShellSearchCommands.RegisterCommands(ACommands: TLspCommands);
var
  mFeature: IServerCommandFeature;
  mCoChange: TLspCoChange;
begin
  for mFeature in FFeatures do
  begin
    mFeature.RegisterCommands(ACommands);
  end;
  mCoChange := FCoChange;
  ACommands.RegisterConcurrent(TLspCoChange.cCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := mCoChange.Execute(AArguments);
    end);
end;

end.
