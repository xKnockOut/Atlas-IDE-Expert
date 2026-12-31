/// <summary>Betroffene Tests aus der Sitzung des laufenden Servers für das Feature Testing.</summary>
/// <remarks>
/// Erfüllt IAtlasTestsAffectedQuery (#1353, #1775) über atlas/affectedTests der Sitzung von Base. Die Shell legt je
/// Abfrage einen Adapter an, solange ein Server läuft. Beide Fragen blockieren und gehören in den Arbeiter-Thread;
/// Fehler des Servers kommen als Exception.</remarks>
unit Atlas.IDE.Tests.Adapters.AffectedTests;

interface

uses
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Tests.Testing.Contract.Host;

type
  /// <summary>Betroffene Tests über eine laufende Sitzung.</summary>
  TAtlasTestsAffectedTests = class(TInterfacedObject, IAtlasTestsAffectedQuery)
  private
    FSession: TLspSession;
  public
    /// <summary>Adapter über die laufende Sitzung ASession; sie gehört Base.</summary>
    constructor Create(ASession: TLspSession);
    /// <inheritdoc/>
    function OfWorkspace(const AFileName: string): TAtlasAffectedTests;
    /// <inheritdoc/>
    function OfFiles(const AFiles: TArray<string>): TAtlasAffectedTests;
  end;

implementation

{ TAtlasTestsAffectedTests }

constructor TAtlasTestsAffectedTests.Create(ASession: TLspSession);
begin
  inherited Create;
  FSession := ASession;
end;

function TAtlasTestsAffectedTests.OfWorkspace(const AFileName: string): TAtlasAffectedTests;
begin
  Result := FSession.AffectedTests(AFileName, '');
end;

function TAtlasTestsAffectedTests.OfFiles(const AFiles: TArray<string>): TAtlasAffectedTests;
begin
  Result := FSession.AffectedTestsOf(AFiles);
end;

end.
