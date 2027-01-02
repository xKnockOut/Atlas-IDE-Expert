/// <summary>Adapter: erfüllt IAtlasIssueQueries für das Modul Willkommensseite über den Tracker.</summary>
/// <remarks>
/// Abfragen für eigene Kacheln der Willkommensseite (#3807), Rolle Adapters: TAtlasIssueQueriesAdapter erfüllt
/// IAtlasIssueQueries aus Atlas.IDE.Base.Foundation.IssueQueries (Willkommensseite und Tracker kennen sich nicht) und
/// reicht an IAtlasTrackerIssueQueries (Atlas.IDE.Tracker.Issues.Contract.IssueQueries) weiter. Anlegen nur in der
/// Shell des Moduls. Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Adapters.IssueQueries;

interface

uses
  Atlas.IDE.Base.Foundation.IssueQueries,
  Atlas.IDE.Tracker.Issues.Contract.IssueQueries;

type
  /// <summary>Vertrag von Base auf den Vertrag des Features Issues.</summary>
  TAtlasIssueQueriesAdapter = class(TInterfacedObject, IAtlasIssueQueries)
  private
    /// <summary>Logik des Features.</summary>
    FQueries: IAtlasTrackerIssueQueries;
  public
    /// <summary>Adapter, der an AQueries weiterreicht.</summary>
    constructor Create(const AQueries: IAtlasTrackerIssueQueries);
    /// <inheritdoc/>
    function Connections: TArray<TAtlasIssueQueryConnection>;
    /// <inheritdoc/>
    function Queries(const AConnection: string): TArray<TAtlasIssueQueryRef>;
    /// <inheritdoc/>
    function LoadSaved(const AConnection: string; const ADone: TAtlasIssueQueryListDone): Integer;
    /// <inheritdoc/>
    function Load(const ARequest: TAtlasIssueQueryRequest; const ADone: TAtlasIssueQueryDone): Integer;
    /// <inheritdoc/>
    procedure Cancel(ARun: Integer);
    /// <inheritdoc/>
    procedure Open(const ARequest: TAtlasIssueQueryRequest; const AKey: string);
    /// <inheritdoc/>
    function Fingerprint(const ARequest: TAtlasIssueQueryRequest): string;
    /// <inheritdoc/>
    function AccessNumber: Integer;
  end;

implementation

{ TAtlasIssueQueriesAdapter }

constructor TAtlasIssueQueriesAdapter.Create(const AQueries: IAtlasTrackerIssueQueries);
begin
  inherited Create;
  FQueries := AQueries;
end;

function TAtlasIssueQueriesAdapter.Connections: TArray<TAtlasIssueQueryConnection>;
begin
  Result := FQueries.Connections;
end;

function TAtlasIssueQueriesAdapter.Queries(const AConnection: string): TArray<TAtlasIssueQueryRef>;
begin
  Result := FQueries.Queries(AConnection);
end;

function TAtlasIssueQueriesAdapter.LoadSaved(const AConnection: string; const ADone: TAtlasIssueQueryListDone):
  Integer;
begin
  Result := FQueries.LoadSaved(AConnection, ADone);
end;

function TAtlasIssueQueriesAdapter.Load(const ARequest: TAtlasIssueQueryRequest; const ADone: TAtlasIssueQueryDone):
  Integer;
begin
  Result := FQueries.Load(ARequest, ADone);
end;

procedure TAtlasIssueQueriesAdapter.Cancel(ARun: Integer);
begin
  FQueries.Cancel(ARun);
end;

procedure TAtlasIssueQueriesAdapter.Open(const ARequest: TAtlasIssueQueryRequest; const AKey: string);
begin
  FQueries.Open(ARequest, AKey);
end;

function TAtlasIssueQueriesAdapter.Fingerprint(const ARequest: TAtlasIssueQueryRequest): string;
begin
  Result := FQueries.Fingerprint(ARequest);
end;

function TAtlasIssueQueriesAdapter.AccessNumber: Integer;
begin
  Result := FQueries.AccessNumber;
end;

end.
