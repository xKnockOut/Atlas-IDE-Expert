unit Atlas.Tests.FixedLibraries;

// Dienst der Bibliotheken eines Projekts (ICheckLibraries, #3614, #3615, #3616) mit festen Antworten für die Tests der
// Regeln sbom-component-incomplete, license-not-allowed, license-review und component-known-vulnerability.

interface

uses
  Atlas.Common.Checks.Contract,
  Atlas.Common.Sbom.Contract;

type
  TFixedLibraries = class(TInterfacedObject, ICheckLibraries)
  private
    FLibraries: TArray<TCheckLibrary>;
    FChecks: TArray<TSbomComponentCheck>;
  public
    constructor Create(const ALibraries: TArray<TCheckLibrary>);
    /// <summary>Die festen Bibliotheken, deren Version oder Lizenz fehlt.</summary>
    function Incomplete(const AMainSource: string): TArray<TCheckLibrary>;
    /// <summary>Alle festen Bibliotheken.</summary>
    function Used(const AMainSource: string): TArray<TCheckLibrary>;
    /// <summary>Die festen Ergebnisse des Abgleichs (WithChecks).</summary>
    function Vulnerable(const AMainSource: string): TArray<TSbomComponentCheck>;
    function Fingerprint: string;
    /// <summary>Dienst ohne Bibliotheken, dessen Abgleich AChecks ergibt.</summary>
    class function WithChecks(const AChecks: TArray<TSbomComponentCheck>): ICheckLibraries; static;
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

function TFixedLibraries.Vulnerable(const AMainSource: string): TArray<TSbomComponentCheck>;
begin
  Result := FChecks;
end;

class function TFixedLibraries.WithChecks(const AChecks: TArray<TSbomComponentCheck>): ICheckLibraries;
var
  mLibraries: TFixedLibraries;
begin
  mLibraries := TFixedLibraries.Create(nil);
  mLibraries.FChecks := AChecks;
  Result := mLibraries;
end;

function TFixedLibraries.Fingerprint: string;
begin
  Result := 'fest';
end;

end.
