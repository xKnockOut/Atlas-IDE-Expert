/// <summary>Unit-Suche des Plugins mit ihren Befehlen.</summary>
/// <remarks>
/// Host-Rolle Shell: verdrahtet die Unit-Suche des Sprachservers (#777) mit ihrer Quelle
/// (Adapters.Lsp.UnitSearch).</remarks>
unit Shell.Composition.UnitSearch;

interface

uses
  Lsp.Adapters.Commands,
  Lsp.Adapters.UnitSearch,
  Adapters.Lsp.UnitSearch;

type
  /// <summary>Unit-Suche des Plugins mit ihren Befehlen.</summary>
  TShellUnitSearch = class
  private
    FUnitSearch: TUnitSearch;
  public
    /// <summary>Unit-Suche mit den Diensten AServices.</summary>
    constructor Create(const AServices: TUnitSearchSourceServices);
    destructor Destroy; override;
    /// <summary>Units suchen, Vorschau und uses ergänzen.</summary>
    procedure RegisterCommands(ACommands: TLspCommands);
  end;

implementation

uses
  System.SysUtils;

{ TShellUnitSearch }

constructor TShellUnitSearch.Create(const AServices: TUnitSearchSourceServices);
begin
  inherited Create;
  FUnitSearch := TUnitSearch.Create(TUnitSearchSourceAdapter.Create(AServices));
end;

destructor TShellUnitSearch.Destroy;
begin
  FreeAndNil(FUnitSearch);
  inherited Destroy;
end;

procedure TShellUnitSearch.RegisterCommands(ACommands: TLspCommands);
begin
  FUnitSearch.RegisterCommands(ACommands);
end;

end.
