/// <summary>Stellt die Rechnungen von „Muster fortsetzen“ als IAtlasPatternContinuationRules bereit.</summary>
/// <remarks>
/// Stellt die Rechnungen von Atlas.IDE.Editor.Typing.Internals.PatternContinuation als IAtlasPatternContinuationRules
/// für den Editorteil bereit (#671); die Composition reicht sie beim Anmelden an
/// Atlas.IDE.Editor.Typing.Hosting.PatternContinuation.</remarks>
unit Atlas.IDE.Editor.Typing.Providers.PatternContinuation;

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.Typing.Contract.PatternContinuation;

type
  TAtlasPatternContinuationRules = class(TInterfacedObject, IAtlasPatternContinuationRules)
  public
    /// <inheritdoc/>
    function Suggest(const ALines: TArray<string>; ALine, AMinLines: Integer; const AEnums: TAtlasEnumLookup;
      const AExists: TAtlasNameExists; out ASuggestion: TAtlasPatternSuggestion): Boolean;
    /// <inheritdoc/>
    function LocalEnumValues(const AText, AMember: string): TArray<string>;
    /// <inheritdoc/>
    function ContainsWord(const AText, AName: string): Boolean;
    /// <inheritdoc/>
    function EnumArguments(const AUri: string; ALine, ACharacter: Integer): string;
    /// <summary>Neue Instanz als Vertrag.</summary>
    class function New: IAtlasPatternContinuationRules; static;
  end;

implementation

uses
  Atlas.IDE.Editor.Typing.Internals.PatternContinuation;

{ TAtlasPatternContinuationRules }

class function TAtlasPatternContinuationRules.New: IAtlasPatternContinuationRules;
begin
  Result := TAtlasPatternContinuationRules.Create;
end;

function TAtlasPatternContinuationRules.Suggest(const ALines: TArray<string>; ALine, AMinLines: Integer;
  const AEnums: TAtlasEnumLookup; const AExists: TAtlasNameExists; out ASuggestion: TAtlasPatternSuggestion): Boolean;
begin
  Result := TAtlasPatternContinuation.Suggest(ALines, ALine, AMinLines, AEnums, AExists, ASuggestion);
end;

function TAtlasPatternContinuationRules.LocalEnumValues(const AText, AMember: string): TArray<string>;
begin
  Result := TAtlasPatternContinuation.LocalEnumValues(AText, AMember);
end;

function TAtlasPatternContinuationRules.ContainsWord(const AText, AName: string): Boolean;
begin
  Result := TAtlasPatternContinuation.ContainsWord(AText, AName);
end;

function TAtlasPatternContinuationRules.EnumArguments(const AUri: string; ALine, ACharacter: Integer): string;
begin
  Result := TAtlasPatternContinuation.EnumArguments(AUri, ALine, ACharacter);
end;

end.
