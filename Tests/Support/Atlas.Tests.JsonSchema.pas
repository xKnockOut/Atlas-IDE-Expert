unit Atlas.Tests.JsonSchema;

// Prüft JSON gegen ein JSON-Schema (Draft 7) für Tests (#3613): die Stückliste gegen das offizielle Schema von
// CycloneDX 1.6 (bom-1.6.schema.json mit spdx.schema.json und jsf-0.82.schema.json). Unterstützt wird, was diese
// Schemas brauchen: $ref (lokal und auf eine andere Schemadatei), type, enum, const, pattern, minLength,
// maxLength, minimum, maximum, minItems, maxItems, uniqueItems, items, additionalItems, required, properties,
// additionalProperties, dependencies, allOf, anyOf, oneOf, not und if/then/else. format wird nicht geprüft.

interface

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.Generics.Collections;

type
  TJsonSchemaValidator = class
  private
    FSchemas: TObjectDictionary<string, TJSONObject>;
    FErrors: TStrings;
    function Resolve(const ARef: string; ACurrent: TJSONObject; out ASchema: TJSONValue; out ADocument:
      TJSONObject): Boolean;
    function Fail(const APath, AMessage: string): Boolean;
    function CheckType(ASchema: TJSONObject; AInstance: TJSONValue; const APath: string): Boolean;
    function CheckValue(ASchema: TJSONObject; AInstance: TJSONValue; const APath: string): Boolean;
    function CheckText(ASchema: TJSONObject; const AText, APath: string): Boolean;
    function CheckArray(ASchema: TJSONObject; AInstance: TJSONArray; const APath: string; ADocument: TJSONObject):
      Boolean;
    function CheckRequired(ASchema, AInstance: TJSONObject; const APath: string): Boolean;
    function CheckProperties(ASchema, AInstance: TJSONObject; const APath: string; ADocument: TJSONObject): Boolean;
    function CheckDependencies(ASchema, AInstance: TJSONObject; const APath: string; ADocument: TJSONObject): Boolean;
    function CheckObject(ASchema, AInstance: TJSONObject; const APath: string; ADocument: TJSONObject): Boolean;
    function CountMatches(AAlternatives: TJSONArray; AInstance: TJSONValue; const APath: string;
      ADocument: TJSONObject): Integer;
    function CheckAlternatives(ASchema: TJSONObject; AInstance: TJSONValue; const APath: string;
      ADocument: TJSONObject): Boolean;
    function CheckCondition(ASchema: TJSONObject; AInstance: TJSONValue; const APath: string;
      ADocument: TJSONObject): Boolean;
    function CheckCombinations(ASchema: TJSONObject; AInstance: TJSONValue; const APath: string;
      ADocument: TJSONObject): Boolean;
    function Matches(ASchema, AInstance: TJSONValue; const APath: string; ADocument: TJSONObject): Boolean;
    function Check(ASchema, AInstance: TJSONValue; const APath: string; ADocument: TJSONObject): Boolean;
  public
    constructor Create;
    destructor Destroy; override;
    /// <summary>Meldet ein Schema unter dem Dateinamen an, mit dem andere Schemas darauf verweisen.</summary>
    procedure AddSchema(const AFileName, AText: string);
    /// <summary>True, wenn AInstance das Schema AFileName erfüllt; sonst stehen die Abweichungen in AErrors.
    /// </summary>
    function Validate(const AFileName: string; AInstance: TJSONValue; AErrors: TStrings): Boolean;
  end;

implementation

uses
  System.RegularExpressions,
  Atlas.Text.Json;

function IsNumber(AValue: TJSONValue): Boolean;
begin
  Result := AValue is TJSONNumber;
end;

function IsText(AValue: TJSONValue): Boolean;
begin
  Result := (AValue is TJSONString) and not (AValue is TJSONNumber);
end;

function IsInteger(AValue: TJSONValue): Boolean;
var
  mValue: Double;
begin
  Result := IsNumber(AValue);
  if Result then
  begin
    mValue := TJSONNumber(AValue).AsDouble;
    Result := Frac(mValue) = 0;
  end;
end;

function SameJson(ALeft, ARight: TJSONValue): Boolean;
begin
  Result := (ALeft <> nil) and (ARight <> nil) and (ALeft.ToJSON = ARight.ToJSON);
end;

function Member(AObject: TJSONObject; const AName: string): TJSONValue;
begin
  Result := TJsonRead.Value(AObject, AName);
end;

{ TJsonSchemaValidator }

constructor TJsonSchemaValidator.Create;
begin
  inherited Create;
  FSchemas := TObjectDictionary<string, TJSONObject>.Create([doOwnsValues]);
end;

destructor TJsonSchemaValidator.Destroy;
begin
  FSchemas.Free;
  inherited;
end;

procedure TJsonSchemaValidator.AddSchema(const AFileName, AText: string);
begin
  FSchemas.AddOrSetValue(LowerCase(AFileName), TJSONObject.ParseJSONValue(AText) as TJSONObject);
end;

function TJsonSchemaValidator.Fail(const APath, AMessage: string): Boolean;
begin
  Result := False;
  if FErrors <> nil then
  begin
    FErrors.Add(APath + ': ' + AMessage);
  end;
end;

function TJsonSchemaValidator.Resolve(const ARef: string; ACurrent: TJSONObject; out ASchema: TJSONValue;
  out ADocument: TJSONObject): Boolean;
var
  mHash: Integer;
  mFile, mPointer, mPart: string;
  mValue: TJSONValue;
begin
  ADocument := ACurrent;
  mHash := Pos('#', ARef);
  if mHash > 0 then
  begin
    mFile := Copy(ARef, 1, mHash - 1);
    mPointer := Copy(ARef, mHash + 1, MaxInt);
  end
  else
  begin
    mFile := ARef;
    mPointer := '';
  end;
  if mFile <> '' then
  begin
    Result := FSchemas.TryGetValue(LowerCase(ExtractFileName(mFile.Replace('/', '\'))), ADocument);
    if not Result then
    begin
      Exit;
    end;
  end;
  mValue := ADocument;
  for mPart in mPointer.Split(['/']) do
  begin
    if mPart = '' then
    begin
      Continue;
    end;
    if mValue is TJSONObject then
    begin
      mValue := TJSONObject(mValue).GetValue(mPart.Replace('~1', '/').Replace('~0', '~'));
    end
    else
    begin
      mValue := nil;
    end;
  end;
  ASchema := mValue;
  Result := mValue <> nil;
end;

function TJsonSchemaValidator.CheckType(ASchema: TJSONObject; AInstance: TJSONValue; const APath: string): Boolean;
var
  mType: TJSONValue;
  mItem: TJSONValue;

  function Fits(const AName: string): Boolean;
  begin
    Result := ((AName = 'string') and IsText(AInstance)) or ((AName = 'number') and IsNumber(AInstance)) or
      ((AName = 'integer') and IsInteger(AInstance)) or ((AName = 'boolean') and (AInstance is TJSONBool)) or
      ((AName = 'object') and (AInstance is TJSONObject)) or ((AName = 'array') and (AInstance is TJSONArray)) or
      ((AName = 'null') and (AInstance is TJSONNull));
  end;

begin
  mType := Member(ASchema, 'type');
  Result := True;
  if mType = nil then
  begin
    Exit;
  end;
  if mType is TJSONArray then
  begin
    Result := False;
    for mItem in TJSONArray(mType) do
    begin
      Result := Result or Fits(mItem.Value);
    end;
  end
  else
  begin
    Result := Fits(mType.Value);
  end;
  if not Result then
  begin
    Fail(APath, 'Typ ' + mType.ToJSON + ' erwartet, gefunden: ' + Copy(AInstance.ToJSON, 1, 60));
  end;
end;

function TJsonSchemaValidator.CheckText(ASchema: TJSONObject; const AText, APath: string): Boolean;
var
  mValue: TJSONValue;
begin
  Result := True;
  mValue := Member(ASchema, 'minLength');
  if (mValue <> nil) and (Length(AText) < StrToInt(mValue.Value)) then
  begin
    Result := Fail(APath, 'zu kurz: ' + AText);
  end;
  mValue := Member(ASchema, 'maxLength');
  if (mValue <> nil) and (Length(AText) > StrToInt(mValue.Value)) then
  begin
    Result := Fail(APath, 'zu lang: ' + AText);
  end;
  mValue := Member(ASchema, 'pattern');
  if (mValue <> nil) and not TRegEx.IsMatch(AText, mValue.Value) then
  begin
    Result := Fail(APath, 'passt nicht zu ' + mValue.Value + ': ' + AText);
  end;
end;

function TJsonSchemaValidator.CheckValue(ASchema: TJSONObject; AInstance: TJSONValue; const APath: string): Boolean;
var
  mValue, mItem: TJSONValue;
  mFound: Boolean;
  mNumber: Double;
begin
  Result := True;
  mValue := Member(ASchema, 'const');
  if (mValue <> nil) and not SameJson(mValue, AInstance) then
  begin
    Result := Fail(APath, 'erwartet ' + mValue.ToJSON);
  end;
  mValue := Member(ASchema, 'enum');
  if mValue is TJSONArray then
  begin
    mFound := False;
    for mItem in TJSONArray(mValue) do
    begin
      mFound := mFound or SameJson(mItem, AInstance);
    end;
    if not mFound then
    begin
      Result := Fail(APath, 'nicht in der Aufzählung: ' + Copy(AInstance.ToJSON, 1, 60));
    end;
  end;
  if IsText(AInstance) then
  begin
    Result := CheckText(ASchema, AInstance.Value, APath) and Result;
  end;
  if IsNumber(AInstance) then
  begin
    mNumber := TJSONNumber(AInstance).AsDouble;
    mValue := Member(ASchema, 'minimum');
    if (mValue <> nil) and (mNumber < TJSONNumber(mValue).AsDouble) then
    begin
      Result := Fail(APath, 'kleiner als das Minimum');
    end;
    mValue := Member(ASchema, 'maximum');
    if (mValue <> nil) and (mNumber > TJSONNumber(mValue).AsDouble) then
    begin
      Result := Fail(APath, 'größer als das Maximum');
    end;
  end;
end;

function TJsonSchemaValidator.CheckArray(ASchema: TJSONObject; AInstance: TJSONArray; const APath: string;
  ADocument: TJSONObject): Boolean;
var
  mValue, mItems: TJSONValue;
  mIndex, mOther: Integer;
begin
  Result := True;
  mValue := Member(ASchema, 'minItems');
  if (mValue <> nil) and (AInstance.Count < StrToInt(mValue.Value)) then
  begin
    Result := Fail(APath, 'zu wenige Einträge');
  end;
  mValue := Member(ASchema, 'maxItems');
  if (mValue <> nil) and (AInstance.Count > StrToInt(mValue.Value)) then
  begin
    Result := Fail(APath, 'zu viele Einträge');
  end;
  mValue := Member(ASchema, 'uniqueItems');
  if (mValue is TJSONBool) and TJSONBool(mValue).AsBoolean then
  begin
    for mIndex := 0 to AInstance.Count - 1 do
    begin
      for mOther := mIndex + 1 to AInstance.Count - 1 do
      begin
        if SameJson(AInstance.Items[mIndex], AInstance.Items[mOther]) then
        begin
          Result := Fail(APath, 'doppelter Eintrag: ' + Copy(AInstance.Items[mIndex].ToJSON, 1, 60));
        end;
      end;
    end;
  end;
  mItems := Member(ASchema, 'items');
  if mItems = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to AInstance.Count - 1 do
  begin
    if mItems is TJSONArray then
    begin
      if mIndex < TJSONArray(mItems).Count then
      begin
        Result := Check(TJSONArray(mItems).Items[mIndex], AInstance.Items[mIndex], Format('%s[%d]', [APath, mIndex]),
          ADocument) and Result;
      end
      else if Member(ASchema, 'additionalItems') <> nil then
      begin
        Result := Check(Member(ASchema, 'additionalItems'), AInstance.Items[mIndex],
          Format('%s[%d]', [APath, mIndex]), ADocument) and Result;
      end;
    end
    else
    begin
      Result := Check(mItems, AInstance.Items[mIndex], Format('%s[%d]', [APath, mIndex]), ADocument) and Result;
    end;
  end;
end;

function TJsonSchemaValidator.CheckRequired(ASchema, AInstance: TJSONObject; const APath: string): Boolean;
var
  mValue, mItem: TJSONValue;
begin
  Result := True;
  mValue := Member(ASchema, 'required');
  if mValue is TJSONArray then
  begin
    for mItem in TJSONArray(mValue) do
    begin
      if AInstance.GetValue(mItem.Value) = nil then
      begin
        Result := Fail(APath, 'Pflichtfeld fehlt: ' + mItem.Value);
      end;
    end;
  end;
end;

function TJsonSchemaValidator.CheckProperties(ASchema, AInstance: TJSONObject; const APath: string;
  ADocument: TJSONObject): Boolean;
var
  mProperties, mAdditional: TJSONValue;
  mPair: TJSONPair;
  mName: string;
begin
  Result := True;
  mProperties := Member(ASchema, 'properties');
  mAdditional := Member(ASchema, 'additionalProperties');
  for mPair in AInstance do
  begin
    mName := mPair.JsonString.Value;
    if (mProperties is TJSONObject) and (TJSONObject(mProperties).GetValue(mName) <> nil) then
    begin
      Result := Check(TJSONObject(mProperties).GetValue(mName), mPair.JsonValue, APath + '.' + mName, ADocument) and
        Result;
    end
    else if mAdditional is TJSONBool then
    begin
      if not TJSONBool(mAdditional).AsBoolean then
      begin
        Result := Fail(APath, 'unbekanntes Feld: ' + mName);
      end;
    end
    else if mAdditional is TJSONObject then
    begin
      Result := Check(mAdditional, mPair.JsonValue, APath + '.' + mName, ADocument) and Result;
    end;
  end;
end;

function TJsonSchemaValidator.CheckDependencies(ASchema, AInstance: TJSONObject; const APath: string;
  ADocument: TJSONObject): Boolean;
var
  mDependency, mItem: TJSONValue;
  mPair: TJSONPair;
begin
  Result := True;
  mDependency := Member(ASchema, 'dependencies');
  if not (mDependency is TJSONObject) then
  begin
    Exit;
  end;
  for mPair in TJSONObject(mDependency) do
  begin
    if AInstance.GetValue(mPair.JsonString.Value) = nil then
    begin
      Continue;
    end;
    if mPair.JsonValue is TJSONArray then
    begin
      for mItem in TJSONArray(mPair.JsonValue) do
      begin
        if AInstance.GetValue(mItem.Value) = nil then
        begin
          Result := Fail(APath, mPair.JsonString.Value + ' verlangt ' + mItem.Value);
        end;
      end;
    end
    else
    begin
      Result := Check(mPair.JsonValue, AInstance, APath, ADocument) and Result;
    end;
  end;
end;

function TJsonSchemaValidator.CheckObject(ASchema, AInstance: TJSONObject; const APath: string;
  ADocument: TJSONObject): Boolean;
begin
  Result := CheckRequired(ASchema, AInstance, APath);
  Result := CheckProperties(ASchema, AInstance, APath, ADocument) and Result;
  Result := CheckDependencies(ASchema, AInstance, APath, ADocument) and Result;
end;

function TJsonSchemaValidator.Matches(ASchema, AInstance: TJSONValue; const APath: string;
  ADocument: TJSONObject): Boolean;
var
  mSaved: TStrings;
begin
  mSaved := FErrors;
  FErrors := nil;
  try
    Result := Check(ASchema, AInstance, APath, ADocument);
  finally
    FErrors := mSaved;
  end;
end;

function TJsonSchemaValidator.CountMatches(AAlternatives: TJSONArray; AInstance: TJSONValue; const APath: string;
  ADocument: TJSONObject): Integer;
var
  mItem: TJSONValue;
begin
  Result := 0;
  for mItem in AAlternatives do
  begin
    if Matches(mItem, AInstance, APath, ADocument) then
    begin
      Inc(Result);
    end;
  end;
end;

function TJsonSchemaValidator.CheckAlternatives(ASchema: TJSONObject; AInstance: TJSONValue; const APath: string;
  ADocument: TJSONObject): Boolean;
var
  mValue: TJSONValue;
  mCount: Integer;
begin
  Result := True;
  mValue := Member(ASchema, 'anyOf');
  if mValue is TJSONArray then
  begin
    if CountMatches(TJSONArray(mValue), AInstance, APath, ADocument) = 0 then
    begin
      Result := Fail(APath, 'erfüllt keine Alternative von anyOf: ' + Copy(AInstance.ToJSON, 1, 80));
    end;
  end;
  mValue := Member(ASchema, 'oneOf');
  if mValue is TJSONArray then
  begin
    mCount := CountMatches(TJSONArray(mValue), AInstance, APath, ADocument);
    if mCount <> 1 then
    begin
      Result := Fail(APath, Format('erfüllt %d Alternativen von oneOf: %s', [mCount, Copy(AInstance.ToJSON, 1, 80)]));
    end;
  end;
end;

function TJsonSchemaValidator.CheckCondition(ASchema: TJSONObject; AInstance: TJSONValue; const APath: string;
  ADocument: TJSONObject): Boolean;
var
  mValue: TJSONValue;
begin
  Result := True;
  mValue := Member(ASchema, 'not');
  if (mValue <> nil) and Matches(mValue, AInstance, APath, ADocument) then
  begin
    Result := Fail(APath, 'erfüllt not');
  end;
  mValue := Member(ASchema, 'if');
  if mValue = nil then
  begin
    Exit;
  end;
  if Matches(mValue, AInstance, APath, ADocument) then
  begin
    if Member(ASchema, 'then') <> nil then
    begin
      Result := Check(Member(ASchema, 'then'), AInstance, APath, ADocument) and Result;
    end;
  end
  else if Member(ASchema, 'else') <> nil then
  begin
    Result := Check(Member(ASchema, 'else'), AInstance, APath, ADocument) and Result;
  end;
end;

function TJsonSchemaValidator.CheckCombinations(ASchema: TJSONObject; AInstance: TJSONValue; const APath: string;
  ADocument: TJSONObject): Boolean;
var
  mValue, mItem: TJSONValue;
begin
  Result := True;
  mValue := Member(ASchema, 'allOf');
  if mValue is TJSONArray then
  begin
    for mItem in TJSONArray(mValue) do
    begin
      Result := Check(mItem, AInstance, APath, ADocument) and Result;
    end;
  end;
  Result := CheckAlternatives(ASchema, AInstance, APath, ADocument) and Result;
  Result := CheckCondition(ASchema, AInstance, APath, ADocument) and Result;
end;

function TJsonSchemaValidator.Check(ASchema, AInstance: TJSONValue; const APath: string;
  ADocument: TJSONObject): Boolean;
var
  mObject: TJSONObject;
  mTarget: TJSONValue;
  mDocument: TJSONObject;
  mRef: TJSONValue;
begin
  if ASchema is TJSONBool then
  begin
    Result := TJSONBool(ASchema).AsBoolean;
    if not Result then
    begin
      Fail(APath, 'nicht erlaubt');
    end;
    Exit;
  end;
  if not (ASchema is TJSONObject) then
  begin
    Exit(True);
  end;
  mObject := TJSONObject(ASchema);
  mRef := Member(mObject, '$ref');
  if mRef <> nil then
  begin
    if not Resolve(mRef.Value, ADocument, mTarget, mDocument) then
    begin
      Exit(Fail(APath, 'Verweis nicht aufzulösen: ' + mRef.Value));
    end;
    Exit(Check(mTarget, AInstance, APath, mDocument));
  end;
  Result := CheckType(mObject, AInstance, APath);
  Result := CheckValue(mObject, AInstance, APath) and Result;
  if AInstance is TJSONArray then
  begin
    Result := CheckArray(mObject, TJSONArray(AInstance), APath, ADocument) and Result;
  end;
  if AInstance is TJSONObject then
  begin
    Result := CheckObject(mObject, TJSONObject(AInstance), APath, ADocument) and Result;
  end;
  Result := CheckCombinations(mObject, AInstance, APath, ADocument) and Result;
end;

function TJsonSchemaValidator.Validate(const AFileName: string; AInstance: TJSONValue; AErrors: TStrings): Boolean;
var
  mSchema: TJSONObject;
begin
  FErrors := AErrors;
  if not FSchemas.TryGetValue(LowerCase(AFileName), mSchema) then
  begin
    Exit(Fail('$', 'Schema nicht angemeldet: ' + AFileName));
  end;
  Result := Check(mSchema, AInstance, '$', mSchema);
end;

end.
