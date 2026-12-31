/// <summary>Logik der Atlas-Abfrage (#1351) für Fenster und Shell hinter IAtlasQueryModel.</summary>
/// <remarks>Reicht die Aufrufe an die Klassen in Atlas.IDE.Search.Query.Internals.Model weiter.</remarks>
unit Atlas.IDE.Search.Query.Providers.Model;

interface

uses
  Atlas.Plugin.Lsp.Contract,
  Atlas.IDE.Search.Query.Contract;

type
  /// <summary>IAtlasQueryModel über die Klassen aus Internals; erzeugt die Shell.</summary>
  TAtlasQueryModel = class(TInterfacedObject, IAtlasQueryModel)
  public
    /// <inheritdoc/>
    function ParseAnswer(const AJson: string; out AAnswer: TAtlasQueryAnswer): Boolean;
    /// <inheritdoc/>
    procedure SortAnswer(var AAnswer: TAtlasQueryAnswer; AColumn: Integer; ADescending: Boolean);
    /// <inheritdoc/>
    function VisibleLines(const AAnswer: TAtlasQueryAnswer; const AExpanded: TArray<Integer>):
      TArray<TAtlasQueryLine>;
    /// <inheritdoc/>
    function AnswerCsv(const AAnswer: TAtlasQueryAnswer): string;
    /// <inheritdoc/>
    function ParseCatalog(const AJson: string; out ACatalog: TAtlasQueryCatalog): Boolean;
    /// <inheritdoc/>
    function Suggest(const ACatalog: TAtlasQueryCatalog; const AText: string; ACursor: Integer;
      out AStart: Integer): TArray<TAtlasQuerySuggestion>;
    /// <inheritdoc/>
    function SymbolPredicate(const AText: string; ACursor: Integer; out AStart: Integer;
      out APrefix, APredicate: string): Boolean;
    /// <inheritdoc/>
    function SymbolNames(const APredicate: string; const ASymbols: TArray<TAtlasSymbol>): TArray<string>;
    /// <inheritdoc/>
    function ValidName(const AName: string): Boolean;
    /// <inheritdoc/>
    function WithQuery(const AExisting: string; const AQuery: TAtlasSavedQuery;
      const ASeverity, AMessage: string): string;
    /// <inheritdoc/>
    function QueryParams(const AUri, AQuery: string; ALimit: Integer): string;
    /// <inheritdoc/>
    function CatalogParams(const AUri: string): string;
  end;

implementation

uses
  Atlas.IDE.Search.Query.Internals.Model;

{ TAtlasQueryModel }

function TAtlasQueryModel.ParseAnswer(const AJson: string; out AAnswer: TAtlasQueryAnswer): Boolean;
begin
  Result := TAtlasQueryAnswer.Parse(AJson, AAnswer);
end;

procedure TAtlasQueryModel.SortAnswer(var AAnswer: TAtlasQueryAnswer; AColumn: Integer; ADescending: Boolean);
begin
  AAnswer.Sort(AColumn, ADescending);
end;

function TAtlasQueryModel.VisibleLines(const AAnswer: TAtlasQueryAnswer; const AExpanded: TArray<Integer>):
  TArray<TAtlasQueryLine>;
begin
  Result := AAnswer.Lines(AExpanded);
end;

function TAtlasQueryModel.AnswerCsv(const AAnswer: TAtlasQueryAnswer): string;
begin
  Result := AAnswer.Csv;
end;

function TAtlasQueryModel.ParseCatalog(const AJson: string; out ACatalog: TAtlasQueryCatalog): Boolean;
begin
  Result := TAtlasQueryCatalog.Parse(AJson, ACatalog);
end;

function TAtlasQueryModel.Suggest(const ACatalog: TAtlasQueryCatalog; const AText: string; ACursor: Integer;
  out AStart: Integer): TArray<TAtlasQuerySuggestion>;
begin
  Result := TAtlasQueryCompletion.Suggest(ACatalog, AText, ACursor, AStart);
end;

function TAtlasQueryModel.SymbolPredicate(const AText: string; ACursor: Integer; out AStart: Integer;
  out APrefix, APredicate: string): Boolean;
begin
  Result := TAtlasQueryCompletion.SymbolPredicate(AText, ACursor, AStart, APrefix, APredicate);
end;

function TAtlasQueryModel.SymbolNames(const APredicate: string; const ASymbols: TArray<TAtlasSymbol>): TArray<string>;
begin
  Result := TAtlasQueryCompletion.SymbolNames(APredicate, ASymbols);
end;

function TAtlasQueryModel.ValidName(const AName: string): Boolean;
begin
  Result := TAtlasSavedQueries.ValidName(AName);
end;

function TAtlasQueryModel.WithQuery(const AExisting: string; const AQuery: TAtlasSavedQuery;
  const ASeverity, AMessage: string): string;
begin
  Result := TAtlasSavedQueries.WithQuery(AExisting, AQuery, ASeverity, AMessage);
end;

function TAtlasQueryModel.QueryParams(const AUri, AQuery: string; ALimit: Integer): string;
begin
  Result := TAtlasQueryRequest.Params(AUri, AQuery, ALimit);
end;

function TAtlasQueryModel.CatalogParams(const AUri: string): string;
begin
  Result := TAtlasQueryRequest.CatalogParams(AUri);
end;

end.
