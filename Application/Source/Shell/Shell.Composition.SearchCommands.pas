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
  Lsp.Commands,
  Lsp.ValueSearch,
  Lsp.MeaningSearch,
  Lsp.OutputSearch,
  Lsp.ConstantValue,
  Lsp.LoadedLibraries,
  Lsp.CoChange,
  Lsp.HistorySearch;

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
    FValues: TLspValueSearch;
    FMeaning: TLspMeaningSearch;
    FOutput: TLspOutputSearch;
    FConstant: TLspConstantValue;
    FLibraries: TLspLoadedLibraries;
    /// <summary>Befehl atlas.server.coChange.</summary>
    FCoChange: TLspCoChange;
    FHistory: TLspHistorySearch;
    /// <summary>Befehle der Suche im Verlauf (#2289): git läuft im Arbeitsthread, der Editor wartet nicht.</summary>
    procedure RegisterHistory(ACommands: TLspCommands);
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
  System.JSON;

{ TShellSearchCommands }

constructor TShellSearchCommands.Create(const AServices: TShellSearchServices);
begin
  inherited Create;
  FValues := TLspValueSearch.Create(AServices.Index, AServices.ReadText);
  FMeaning := TLspMeaningSearch.Create(AServices.Index, AServices.ReadText, AServices.MeaningSynonyms);
  FOutput := TLspOutputSearch.Create(AServices.Index, AServices.ReadText, AServices.Indexing);
  FConstant := TLspConstantValue.Create(AServices.Index);
  FLibraries := TLspLoadedLibraries.Create(AServices.ReadText, AServices.RequiredFiles);
  FCoChange := TLspCoChange.Create(AServices.CoChange);
  FHistory := TLspHistorySearch.Create(AServices.HistorySource, AServices.RequestTimeout);
end;

destructor TShellSearchCommands.Destroy;
begin
  FreeAndNil(FValues);
  FreeAndNil(FMeaning);
  FreeAndNil(FOutput);
  FreeAndNil(FConstant);
  FreeAndNil(FLibraries);
  FreeAndNil(FCoChange);
  FreeAndNil(FHistory);
  inherited;
end;

procedure TShellSearchCommands.RegisterHistory(ACommands: TLspCommands);
var
  mHistory: TLspHistorySearch;
begin
  mHistory := FHistory;
  ACommands.RegisterConcurrent(TLspHistorySearch.cCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := mHistory.Execute(AArguments);
    end);
  ACommands.RegisterConcurrent(TLspHistorySearch.cChangeCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := mHistory.Change(AArguments);
    end);
end;

procedure TShellSearchCommands.RegisterCommands(ACommands: TLspCommands);
var
  mValues: TLspValueSearch;
  mMeaning: TLspMeaningSearch;
  mOutput: TLspOutputSearch;
  mConstant: TLspConstantValue;
  mLibraries: TLspLoadedLibraries;
  mCoChange: TLspCoChange;
begin
  mValues := FValues;
  mMeaning := FMeaning;
  mOutput := FOutput;
  mConstant := FConstant;
  mLibraries := FLibraries;
  mCoChange := FCoChange;
  ACommands.RegisterConcurrent(TLspValueSearch.cCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := mValues.Execute(AArguments);
    end);
  ACommands.RegisterConcurrent(TLspMeaningSearch.cCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := mMeaning.Execute(AArguments);
    end);
  ACommands.RegisterConcurrent(TLspOutputSearch.cCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := mOutput.Execute(AArguments);
    end);
  ACommands.RegisterConcurrent(TLspConstantValue.cCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := mConstant.Execute(AArguments);
    end);
  ACommands.RegisterConcurrent(TLspLoadedLibraries.cCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := mLibraries.Execute(AArguments);
    end);
  ACommands.RegisterConcurrent(TLspCoChange.cCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := mCoChange.Execute(AArguments);
    end);
  RegisterHistory(ACommands);
end;

end.
