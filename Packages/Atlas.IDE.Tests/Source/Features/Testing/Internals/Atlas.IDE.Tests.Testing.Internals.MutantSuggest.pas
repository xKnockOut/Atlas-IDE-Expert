/// <summary>Testvorschlag zu einer überlebenden Mutante ohne IDE und VCL: Mutante wählen, Anfrage bauen, Antwort
/// lesen.</summary>
/// <remarks>
/// Testvorschlag zu einer überlebenden Mutante (#2406) ohne IDE und VCL:
/// - Die Mutante wählen: Aus den Marken der Rinne (TAtlasMutationResults.MarksOf) die erste, die in der Zeile
///   überlebt hat; sonst die erste ohne Abdeckung (kein Test erreicht die Routine).
/// - Anfrage an atlas.server.mutantCases [uri, mutante] bauen: Operator, Original, Ersatz und Zeile (ab 0) der Stelle.
/// - Antwort lesen: dieselbe Form wie bei den Grenzfällen (#2173) mit Fällen, die die Mutante entlarven, dazu
///   mutant (Stelle vor und nach der Änderung), kind (values oder scaffold) und hint (Erklärung beim Gerüst). Der
///   Vorschlag trägt den Titel des Fensters und den Hinweis; Vorschau und Anlegen übernimmt der Ablauf der Grenzfälle
///   (Atlas.IDE.Tests.Testing.Internals.BoundaryCasesCommand).</remarks>
unit Atlas.IDE.Tests.Testing.Internals.MutantSuggest;

interface

uses
  Atlas.IDE.Tests.Testing.Contract.BoundaryCases,
  Atlas.IDE.Tests.Testing.Internals.MutationResults;

type
  TAtlasMutantSuggest = class
  public const
    cCommand = 'atlas.server.mutantCases';
    /// <summary>Wert von kind, wenn kein Wert bestimmbar war.</summary>
    cKindScaffold = 'scaffold';
  public
    /// <summary>Mutante der Zeile ALine (ab 0) aus den Marken AMarks: die erste überlebende, sonst die erste ohne
    /// Abdeckung; False ohne.</summary>
    class function Pick(const AMarks: TArray<TAtlasMutationLineMark>; ALine: Integer;
      out AOutcome: TAtlasMutationOutcome): Boolean; static;
    /// <summary>Argumente der Anfrage: [uri, {operator, original, replacement, line}].</summary>
    class function RequestJson(const AUri: string; const AOutcome: TAtlasMutationOutcome; ALine: Integer): string;
      static;
    /// <summary>Vorschlag aus der Antwort mit Titel und Hinweis; False bei null (die Mutante gibt es nicht mehr)
    /// oder unlesbar.</summary>
    class function Parse(const AJson: string; out ASuggestion: TAtlasBoundarySuggestion): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.IDE.Tests.Testing.Internals.BoundaryCases,
  Atlas.IDE.Tests.Testing.Internals.MutantSuggestTexts;

{ TAtlasMutantSuggest }

class function TAtlasMutantSuggest.Pick(const AMarks: TArray<TAtlasMutationLineMark>; ALine: Integer;
  out AOutcome: TAtlasMutationOutcome): Boolean;
var
  mMark: TAtlasMutationLineMark;
  mOutcome: TAtlasMutationOutcome;
  mUncovered: Boolean;
begin
  AOutcome := Default(TAtlasMutationOutcome);
  Result := False;
  mUncovered := False;
  for mMark in AMarks do
  begin
    if mMark.Line <> ALine then
    begin
      Continue;
    end;
    for mOutcome in mMark.Outcomes do
    begin
      if mOutcome.Status = TAtlasMutationStatus.Survived then
      begin
        AOutcome := mOutcome;
        Exit(True);
      end;
      if (mOutcome.Status = TAtlasMutationStatus.NoCoverage) and not mUncovered then
      begin
        AOutcome := mOutcome;
        mUncovered := True;
        Result := True;
      end;
    end;
  end;
end;

class function TAtlasMutantSuggest.RequestJson(const AUri: string; const AOutcome: TAtlasMutationOutcome;
  ALine: Integer): string;
var
  mArguments: TJSONArray;
  mMutant: TJSONObject;
begin
  mArguments := TJSONArray.Create;
  try
    mArguments.Add(AUri);
    mMutant := TJSONObject.Create;
    mMutant.AddPair('operator', AOutcome.OperatorId);
    mMutant.AddPair('original', AOutcome.Original);
    mMutant.AddPair('replacement', AOutcome.Replacement);
    mMutant.AddPair('line', TJSONNumber.Create(ALine));
    mArguments.AddElement(mMutant);
    Result := mArguments.ToJSON;
  finally
    mArguments.Free;
  end;
end;

class function TAtlasMutantSuggest.Parse(const AJson: string; out ASuggestion: TAtlasBoundarySuggestion): Boolean;
var
  mValue: TJSONValue;
begin
  Result := TAtlasBoundaryCases.Parse(AJson, ASuggestion);
  if not Result then
  begin
    Exit;
  end;
  mValue := TJSONObject.ParseJSONValue(AJson);
  try
    if mValue is TJSONObject then
    begin
      ASuggestion.Title := TAtlasMutantSuggestStrings.Fmt(TAtlasMutantSuggestTextId.DialogTitle,
        [TJsonRead.Text(TJSONObject(mValue), 'mutant')]);
    end;
  finally
    mValue.Free;
  end;
end;

end.
