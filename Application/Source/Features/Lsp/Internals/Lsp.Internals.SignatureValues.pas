/// <summary>Erlaubte Werte des aktiven Parameters im Parameter-Hint (#2584): bei Aufzählungen, Mengen darüber und
/// Boolean die Werte in Deklarationsreihenfolge samt Standardwert.</summary>
/// <remarks>
/// Erlaubte Werte des aktiven Parameters im Parameter-Hint (#2584): Ist der Parameter eine Aufzählung, eine Menge
/// darüber oder Boolean, liefert signatureHelp in data.values die Werte in Deklarationsreihenfolge (bei
/// {$SCOPEDENUMS ON} mit Typpräfix), höchstens cMaxValues, dazu den Standardwert aus der Deklaration (#441). Die
/// Werte kommen aus derselben Auflösung wie „Werte ändern“ und „case vervollständigen“ (TEnumTypes).</remarks>
unit Lsp.Internals.SignatureValues;

interface

uses
  System.JSON,
  Atlas.Common.Semantics.EnumTypes;

type
  TSignatureValues = record
  public const
    /// <summary>Höchstzahl der gelieferten Werte; der Rest zählt in More.</summary>
    cMaxValues = 64;
  public
    /// <summary>Werte wie im Quelltext einzusetzen (acCommand bzw. TAtlasContribution.acCommand).</summary>
    Values: TArray<string>;
    More: Integer;
    /// <summary>Parameter ist eine Menge: Werte gelten für den Elementtyp, eingesetzt in [].</summary>
    IsSet: Boolean;
    /// <summary>{$SCOPEDENUMS ON} an der Aufzählung.</summary>
    Scoped: Boolean;
    /// <summary>Typ des Parameters; bei {$SCOPEDENUMS ON} die Aufzählung, deren Präfix die Werte tragen.</summary>
    TypeName: string;
    /// <summary>Standardwert der Deklaration (= acCommand); '' ohne.</summary>
    DefaultValue: string;
    /// <summary>True, wenn der Parametertyp Werte hat (Aufzählung, Menge darüber oder Boolean).</summary>
    function Found: Boolean;
    /// <summary>Für data.values der Signatur; nil ohne Werte. Der Aufrufer übernimmt das Objekt.</summary>
    function ToJson: TJSONObject;
    /// <summary>Werte des Parametertyps ATypeName, wie er an AOffset sichtbar ist; Found False bei anderen Typen.
    /// </summary>
    class function Of_(const ALookup: TEnumLookup; AOffset: Integer; const ATypeName,
      ADefaultValue: string): TSignatureValues; static;
  end;

implementation

uses
  System.SysUtils;

{ TSignatureValues }

function TSignatureValues.Found: Boolean;
begin
  Result := Length(Values) > 0;
end;

function TSignatureValues.ToJson: TJSONObject;
var
  mValues: TJSONArray;
  mValue: string;
begin
  Result := nil;
  if not Found then
  begin
    Exit;
  end;
  Result := TJSONObject.Create;
  Result.AddPair('type', TypeName);
  mValues := TJSONArray.Create;
  for mValue in Values do
  begin
    mValues.Add(mValue);
  end;
  Result.AddPair('values', mValues);
  if More > 0 then
  begin
    Result.AddPair('more', TJSONNumber.Create(More));
  end;
  if IsSet then
  begin
    Result.AddPair('set', TJSONBool.Create(True));
  end;
  if Scoped then
  begin
    Result.AddPair('scoped', TJSONBool.Create(True));
  end;
  if DefaultValue <> '' then
  begin
    Result.AddPair('defaultValue', DefaultValue);
  end;
end;

class function TSignatureValues.Of_(const ALookup: TEnumLookup; AOffset: Integer; const ATypeName,
  ADefaultValue: string): TSignatureValues;
var
  mValues: TArray<string>;
  mPrefix, mValue: string;
begin
  Result := Default(TSignatureValues);
  Result.DefaultValue := ADefaultValue;
  if SameText(ATypeName, 'Boolean') then
  begin
    Result.TypeName := 'Boolean';
    Result.Values := TArray<string>.Create('False', 'True');
    Exit;
  end;
  if not TEnumTypes.EnumOfType(ALookup, AOffset, ATypeName, mValues, Result.IsSet, mPrefix) then
  begin
    Exit;
  end;
  Result.TypeName := ATypeName;
  Result.Scoped := mPrefix <> '';
  if Result.Scoped then
  begin
    Result.TypeName := Copy(mPrefix, 1, Length(mPrefix) - 1);
  end;
  for mValue in mValues do
  begin
    if Length(Result.Values) < cMaxValues then
    begin
      Result.Values := Result.Values + [mPrefix + mValue];
    end
    else
    begin
      Inc(Result.More);
    end;
  end;
end;

end.
