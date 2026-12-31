/// <summary>Erwartet und erhalten eines Fehlschlags für Base und die Willkommensseite (IAtlasTestValues).</summary>
/// <remarks>
/// Erwartet und erhalten eines Fehlschlags für Base und die Willkommensseite (#1779): TAtlasTestsValues erfüllt
/// IAtlasTestValues (Atlas.IDE.Base.Foundation.Tests) für „Vergleichen“ im Befund-Hover und auf der Kachel
/// „Testergebnisse“ und übersetzt ihn zur Schnittstelle IAtlasTestsComparison des Features Testing.</remarks>
unit Atlas.IDE.Tests.Adapters.Values;

interface

uses
  Atlas.IDE.Base.Foundation.Tests,
  Atlas.IDE.Tests.Testing.Contract.Service;

type
  /// <summary>Erwartet und erhalten des letzten Laufs für „Vergleichen“.</summary>
  TAtlasTestsValues = class(TInterfacedObject, IAtlasTestValues)
  private
    FComparison: IAtlasTestsComparison;
  public
    /// <summary>Adapter über den Vergleich AComparison des letzten Laufs anlegen.</summary>
    constructor Create(const AComparison: IAtlasTestsComparison);
    /// <inheritdoc/>
    function HasValuesAt(ALine: Integer): Boolean;
    /// <inheritdoc/>
    procedure CompareAt(ALine: Integer);
    /// <inheritdoc/>
    function HasValues(const AFullName: string): Boolean;
    /// <inheritdoc/>
    procedure Compare(const AFullName: string);
  end;

implementation

{ TAtlasTestsValues }

constructor TAtlasTestsValues.Create(const AComparison: IAtlasTestsComparison);
begin
  inherited Create;
  FComparison := AComparison;
end;

function TAtlasTestsValues.HasValuesAt(ALine: Integer): Boolean;
begin
  Result := FComparison.HasValuesAt(ALine);
end;

procedure TAtlasTestsValues.CompareAt(ALine: Integer);
begin
  FComparison.CompareAt(ALine);
end;

function TAtlasTestsValues.HasValues(const AFullName: string): Boolean;
begin
  Result := FComparison.HasValues(AFullName);
end;

procedure TAtlasTestsValues.Compare(const AFullName: string);
begin
  FComparison.Compare(AFullName);
end;

end.
