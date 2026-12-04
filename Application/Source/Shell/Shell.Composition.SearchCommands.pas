unit Shell.Composition.SearchCommands;

// Internals-Rolle Shell: Befehle der Atlas-Suche im Plugin, die Wissen des Servers brauchen: Werte in allen
// Schreibweisen (#2607, atlas.server.findValue) und Suche nach Bedeutung (#2294, atlas.server.searchMeaning). Die
// Komposition reicht Index, Quelltext und die eigenen Synonyme herein.

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Lsp.Commands,
  Lsp.ValueSearch,
  Lsp.MeaningSearch;

type
  /// <summary>Was die Befehle der Suche von der Komposition brauchen.</summary>
  TShellSearchServices = record
    Index: ISymbolIndex;
    ReadText: TDocumentReadText;
    /// <summary>navigation.meaningSynonyms für eine Datei (#2294).</summary>
    MeaningSynonyms: TLspMeaningSynonyms;
  end;

  TShellSearchCommands = class
  private
    FValues: TLspValueSearch;
    FMeaning: TLspMeaningSearch;
  public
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
end;

destructor TShellSearchCommands.Destroy;
begin
  FreeAndNil(FValues);
  FreeAndNil(FMeaning);
  inherited;
end;

procedure TShellSearchCommands.RegisterCommands(ACommands: TLspCommands);
var
  mValues: TLspValueSearch;
  mMeaning: TLspMeaningSearch;
begin
  mValues := FValues;
  mMeaning := FMeaning;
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
end;

end.
