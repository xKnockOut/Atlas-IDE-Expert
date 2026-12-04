unit Shell.Composition.SearchCommands;

// Internals-Rolle Shell: Befehle der Atlas-Suche im Plugin, die Wissen des Servers brauchen: Werte in allen
// Schreibweisen (#2607, atlas.server.findValue). Die Komposition reicht Index und Quelltext herein.

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Lsp.Commands,
  Lsp.ValueSearch;

type
  /// <summary>Was die Befehle der Suche von der Komposition brauchen.</summary>
  TShellSearchServices = record
    Index: ISymbolIndex;
    ReadText: TDocumentReadText;
  end;

  TShellSearchCommands = class
  private
    FValues: TLspValueSearch;
  public
    constructor Create(const AServices: TShellSearchServices);
    destructor Destroy; override;
    /// <summary>Lesende Befehle, nebenläufig: Die Suchleiste fragt bei jedem Tastendruck.</summary>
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
end;

destructor TShellSearchCommands.Destroy;
begin
  FreeAndNil(FValues);
  inherited;
end;

procedure TShellSearchCommands.RegisterCommands(ACommands: TLspCommands);
var
  mValues: TLspValueSearch;
begin
  mValues := FValues;
  ACommands.RegisterConcurrent(TLspValueSearch.cCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := mValues.Execute(AArguments);
    end);
end;

end.
