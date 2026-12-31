/// <summary>Antwort des Servers auf textDocument/signatureHelp als TAtlasSignatureHelp.</summary>
/// <remarks>
/// Platzhalter (#451): "format" der Antwort kommt nach TAtlasSignatureHelp.Format.
/// Erlaubte Werte (#2584): data.values je Signatur kommt nach TAtlasSignature.Values, gültig für activeParameter.
/// </remarks>
unit Atlas.IDE.Editor.Signature.Internals.ServerAnswer;

interface

uses
  System.JSON,
  Atlas.IDE.Editor.Signature.Contract;

type
  TAtlasSignatureServerAnswer = class
  public
    /// <summary>Liest AResponse; ohne Objekt (auch nil) leer mit ActiveSignature und ActiveParameter = -1.</summary>
    class function Read(AResponse: TJSONValue): TAtlasSignatureHelp; static;
  end;

implementation

uses
  System.Generics.Collections;

function DocumentationText(AValue: TJSONValue): string;
begin
  // string oder MarkupContent.
  if AValue is TJSONString then
  begin
    Result := TJSONString(AValue).Value;
  end
  else if AValue is TJSONObject then
  begin
    Result := TJSONObject(AValue).GetValue<string>('value', '');
  end
  else
  begin
    Result := '';
  end;
end;

function RangeFromLsp(AValue: TJSONValue; out ARange: TAtlasFormatRange): Boolean;
begin
  ARange := Default(TAtlasFormatRange);
  Result := (AValue is TJSONObject) and TJSONObject(AValue).TryGetValue<Integer>('start.line', ARange.StartLine) and
    TJSONObject(AValue).TryGetValue<Integer>('start.character', ARange.StartCharacter) and
    TJSONObject(AValue).TryGetValue<Integer>('end.line', ARange.EndLine) and
    TJSONObject(AValue).TryGetValue<Integer>('end.character', ARange.EndCharacter);
end;

function PlaceholderFromLsp(AItem: TJSONObject): TAtlasFormatPlaceholder;
var
  mTypeText: string;
begin
  Result := Default(TAtlasFormatPlaceholder);
  Result.Text := AItem.GetValue<string>('text', '');
  mTypeText := AItem.GetValue<string>('type', '');
  if mTypeText <> '' then
  begin
    Result.TypeChar := mTypeText[1];
  end;
  Result.Valid := AItem.GetValue<Boolean>('valid', False);
  Result.Argument := AItem.GetValue<Integer>('argument', -1);
  Result.WidthArgument := AItem.GetValue<Integer>('width', -1);
  Result.PrecisionArgument := AItem.GetValue<Integer>('precision', -1);
  Result.HasRange := RangeFromLsp(AItem.GetValue('range'), Result.Range);
end;

function PlaceholdersFromLsp(AItems: TJSONValue): TArray<TAtlasFormatPlaceholder>;
var
  mItem: TJSONValue;
begin
  Result := nil;
  if AItems is TJSONArray then
  begin
    for mItem in TJSONArray(AItems) do
    begin
      if mItem is TJSONObject then
      begin
        Result := Result + [PlaceholderFromLsp(TJSONObject(mItem))];
      end;
    end;
  end;
end;

function ArgumentsFromLsp(AItems: TJSONValue): TArray<TAtlasFormatRange>;
var
  mItem: TJSONValue;
  mRange: TAtlasFormatRange;
begin
  Result := nil;
  if AItems is TJSONArray then
  begin
    for mItem in TJSONArray(AItems) do
    begin
      if not RangeFromLsp(mItem, mRange) then
      begin
        mRange := Default(TAtlasFormatRange);
      end;
      Result := Result + [mRange];
    end;
  end;
end;

function ProblemKindOf(const AKind: string): TAtlasFormatProblem;
begin
  if AKind = 'invalid' then
  begin
    Result := TAtlasFormatProblem.Invalid;
  end
  else if AKind = 'tooManyArguments' then
  begin
    Result := TAtlasFormatProblem.TooManyArguments;
  end
  else if AKind = 'typeConflict' then
  begin
    Result := TAtlasFormatProblem.TypeConflict;
  end
  else
  begin
    Result := TAtlasFormatProblem.None;
  end;
end;

/// <summary>Objekt "format" der Antwort (#451); Found = False ohne.</summary>
function FormatFromLsp(AValue: TJSONValue): TAtlasSignatureFormat;
var
  mObject, mProblem: TJSONObject;
begin
  Result := Default(TAtlasSignatureFormat);
  Result.ActiveArgument := -1;
  Result.ProblemPlaceholder := -1;
  Result.ProblemArgument := -1;
  if not (AValue is TJSONObject) then
  begin
    Exit;
  end;
  mObject := TJSONObject(AValue);
  Result.Found := True;
  Result.ListParameter := mObject.GetValue<Integer>('listParameter', -1);
  Result.ArgumentCount := mObject.GetValue<Integer>('argumentCount', -1);
  Result.ActiveArgument := mObject.GetValue<Integer>('activeArgument', -1);
  Result.Placeholders := PlaceholdersFromLsp(mObject.GetValue('placeholders'));
  Result.Arguments := ArgumentsFromLsp(mObject.GetValue('arguments'));
  if mObject.GetValue('problem') is TJSONObject then
  begin
    mProblem := TJSONObject(mObject.GetValue('problem'));
    Result.Problem := ProblemKindOf(mProblem.GetValue<string>('kind', ''));
    Result.ProblemPlaceholder := mProblem.GetValue<Integer>('placeholder', -1);
    Result.ProblemArgument := mProblem.GetValue<Integer>('argument', -1);
    Result.ProblemKind := mProblem.GetValue<string>('argumentKind', '');
  end;
end;

/// <summary>label des Parameters: [Start, Ende] im Signaturtext oder der Text selbst.</summary>
procedure ParameterRange(ALabel: TJSONValue; const ASignatureLabel: string;
  var AParameter: TAtlasSignatureParameter);
var
  mPosition: Integer;
begin
  if (ALabel is TJSONArray) and (TJSONArray(ALabel).Count = 2) and
    (TJSONArray(ALabel).Items[0] is TJSONNumber) and (TJSONArray(ALabel).Items[1] is TJSONNumber) then
  begin
    AParameter.Start := TJSONNumber(TJSONArray(ALabel).Items[0]).AsInt;
    AParameter.Stop := TJSONNumber(TJSONArray(ALabel).Items[1]).AsInt;
  end
  else if ALabel is TJSONString then
  begin
    mPosition := Pos(TJSONString(ALabel).Value, ASignatureLabel);
    if mPosition > 0 then
    begin
      AParameter.Start := mPosition - 1;
      AParameter.Stop := AParameter.Start + Length(TJSONString(ALabel).Value);
    end;
  end;
end;

function ParametersFromLsp(AItems: TJSONValue; const ASignatureLabel: string): TArray<TAtlasSignatureParameter>;
var
  mItem: TJSONValue;
  mParameter: TAtlasSignatureParameter;
begin
  Result := nil;
  if not (AItems is TJSONArray) then
  begin
    Exit;
  end;
  for mItem in TJSONArray(AItems) do
  begin
    if mItem is TJSONObject then
    begin
      mParameter := Default(TAtlasSignatureParameter);
      mParameter.Start := -1;
      mParameter.Stop := -1;
      ParameterRange(TJSONObject(mItem).GetValue('label'), ASignatureLabel, mParameter);
      mParameter.Documentation := DocumentationText(TJSONObject(mItem).GetValue('documentation'));
      Result := Result + [mParameter];
    end;
  end;
end;

/// <summary>data.values einer Signatur (#2584) für den aktiven Parameter AParameter der Antwort.</summary>
function ValuesFromLsp(AData: TJSONValue; AParameter: Integer): TAtlasSignatureValues;
var
  mObject: TJSONObject;
  mList: TJSONValue;
  mItem: TJSONValue;
begin
  Result := Default(TAtlasSignatureValues);
  Result.Parameter := AParameter;
  if not (AData is TJSONObject) or not (TJSONObject(AData).GetValue('values') is TJSONObject) then
  begin
    Exit;
  end;
  mObject := TJSONObject(TJSONObject(AData).GetValue('values'));
  mList := mObject.GetValue('values');
  if mList is TJSONArray then
  begin
    for mItem in TJSONArray(mList) do
    begin
      if mItem is TJSONString then
      begin
        Result.Values := Result.Values + [mItem.Value];
      end;
    end;
  end;
  Result.More := mObject.GetValue<Integer>('more', 0);
  Result.IsSet := mObject.GetValue<Boolean>('set', False);
  Result.DefaultValue := mObject.GetValue<string>('defaultValue', '');
end;

function SignatureFromLsp(AItem: TJSONObject; AActiveParameter: Integer): TAtlasSignature;
var
  mData: TJSONValue;
begin
  Result := Default(TAtlasSignature);
  Result.Label_ := AItem.GetValue<string>('label', '');
  Result.Documentation := DocumentationText(AItem.GetValue('documentation'));
  // Argumenttypen (#498): data.fits = false dämpft die Überladung.
  mData := AItem.GetValue('data');
  if (mData is TJSONObject) and (TJSONObject(mData).GetValue('fits') is TJSONBool) and
    not TJSONBool(TJSONObject(mData).GetValue('fits')).AsBoolean then
  begin
    Result.TypeMismatch := True;
  end;
  Result.Parameters := ParametersFromLsp(AItem.GetValue('parameters'), Result.Label_);
  Result.Values := ValuesFromLsp(mData, AActiveParameter);
end;

{ TAtlasSignatureServerAnswer }

class function TAtlasSignatureServerAnswer.Read(AResponse: TJSONValue): TAtlasSignatureHelp;
var
  mSignatures, mItem: TJSONValue;
begin
  Result := Default(TAtlasSignatureHelp);
  Result.ActiveSignature := -1;
  Result.ActiveParameter := -1;
  if not (AResponse is TJSONObject) then
  begin
    Exit;
  end;
  Result.ActiveSignature := TJSONObject(AResponse).GetValue<Integer>('activeSignature', -1);
  Result.ActiveParameter := TJSONObject(AResponse).GetValue<Integer>('activeParameter', -1);
  Result.Format := FormatFromLsp(TJSONObject(AResponse).GetValue('format'));
  mSignatures := TJSONObject(AResponse).GetValue('signatures');
  if mSignatures is TJSONArray then
  begin
    for mItem in TJSONArray(mSignatures) do
    begin
      if mItem is TJSONObject then
      begin
        Result.Signatures := Result.Signatures + [SignatureFromLsp(TJSONObject(mItem), Result.ActiveParameter)];
      end;
    end;
  end;
end;

end.
