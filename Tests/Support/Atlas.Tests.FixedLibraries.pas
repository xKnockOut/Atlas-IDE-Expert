unit Atlas.Tests.FixedLibraries;

// Dienst der Bibliotheken eines Projekts (ICheckLibraries, #3614, #3615) mit festen Antworten für die Tests der Regeln
// sbom-component-incomplete, license-not-allowed und license-review.

interface

uses
  Atlas.Common.Checks.Contract;

type
  TFixedLibraries = class(TInterfacedObject, ICheckLibraries)
  private
    FLibraries: TArray<TCheckLibrary>;
  public
    constructor Create(const ALibraries: TArray<TCheckLibrary>);
    /// <summary>Die festen Bibliotheken, deren Version oder Lizenz fehlt.</summary>
    function Incomplete(const AMainSource: string): TArray<TCheckLibrary>;
    /// <summary>Alle festen Bibliotheken.</summary>
    function Used(const AMainSource: string): TArray<TCheckLibrary>;
    function Fingerprint: string;
  end;

implementation

constructor TFixedLibraries.Create(const ALibraries: TArray<TCheckLibrary>);
begin
  inherited Create;
  FLibraries := ALibraries;
end;

function TFixedLibraries.Incomplete(const AMainSource: string): TArray<TCheckLibrary>;
begin
  Result := FLibraries;
end;

function TFixedLibraries.Used(const AMainSource: string): TArray<TCheckLibrary>;
begin
  Result := FLibraries;
end;

function TFixedLibraries.Fingerprint: string;
begin
  Result := 'fest';
end;

end.
