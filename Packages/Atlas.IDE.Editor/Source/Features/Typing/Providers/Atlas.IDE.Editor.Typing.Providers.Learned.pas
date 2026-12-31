/// <summary>Stellt die Rechnungen der gelernten Vorschläge (#1890) als IAtlasLearnedRules bereit.</summary>
/// <remarks>Gerechnet wird in Atlas.IDE.Editor.Typing.Internals.LearnedSuggestions.</remarks>
unit Atlas.IDE.Editor.Typing.Providers.Learned;

interface

uses
  System.JSON,
  Atlas.IDE.Editor.Typing.Contract.Learned;

type
  TAtlasLearnedRules = class(TInterfacedObject, IAtlasLearnedRules)
  public
    /// <inheritdoc/>
    function ListArguments(const AUri: string): string;
    /// <inheritdoc/>
    function ReadList(const AValue: TJSONValue): TArray<TAtlasLearnedPattern>;
    /// <summary>Neue Instanz als Vertrag.</summary>
    class function New: IAtlasLearnedRules; static;
  end;

implementation

uses
  Atlas.IDE.Editor.Typing.Internals.LearnedSuggestions;

{ TAtlasLearnedRules }

class function TAtlasLearnedRules.New: IAtlasLearnedRules;
begin
  Result := TAtlasLearnedRules.Create;
end;

function TAtlasLearnedRules.ListArguments(const AUri: string): string;
begin
  Result := TAtlasLearnedSuggestions.ListArguments(AUri);
end;

function TAtlasLearnedRules.ReadList(const AValue: TJSONValue): TArray<TAtlasLearnedPattern>;
begin
  Result := TAtlasLearnedSuggestions.ReadList(AValue);
end;

end.
