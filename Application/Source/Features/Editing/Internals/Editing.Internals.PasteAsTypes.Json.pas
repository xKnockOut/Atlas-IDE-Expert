/// <summary>Einfügen als Delphi-Typen aus JSON: je Objekt ein Record oder eine Klasse, Typen aus den Werten.</summary>
/// <remarks>
/// Einfügen als Delphi-Typen (#2558), JSON → Typen: je Objekt ein Record (oder eine Klasse), Felder in
/// Pascal-Schreibweise, Typen aus den Werten, Arrays als TArray&lt;T&gt;, verschachtelte Objekte als eigene Typen vor
/// dem
/// Verwender. Objekte gleichen Aufbaus (dieselben Felder mit denselben Typen) werden ein Typ; die Objekte eines Arrays
/// werden zu einem Typ mit allen Feldern zusammengelegt.
/// - Werte: Zahl ohne Punkt bis High(Integer) Integer, darüber Int64, sonst Double; true/false Boolean; Text string,
///   ISO-Datum string mit Kommentar; nur null ergibt eine Kommentarzeile statt eines geratenen Typs; unvereinbare
///   Werte string mit Kommentar.
/// - Namen: Wurzel aus den Optionen (TRoot); verschachtelte Typen T + erstes Wort der Wurzel + Feldname in der Einzahl
///   (TPullRequest.labels → TPullLabel).</remarks>
unit Editing.Internals.PasteAsTypes.Json;

interface

uses
  System.JSON,
  Editing.Internals.PasteAsTypes.Code;

type
  TPasteAsJson = record
  public
    /// <summary>Typen für AValue (Objekt oder Array von Objekten); False für anderes.</summary>
    class function Convert(const AValue: TJSONValue; const AOptions: TPasteAsOptions; out ACode: string): Boolean;
      static;
  end;

implementation

uses
  System.SysUtils;

type
  TJsonFieldType = record
    Scalar: TPasteAsScalar;
    /// <summary>Index des Objekttyps, -1 für einfache Werte.</summary>
    TypeIndex: Integer;
    /// <summary>Tiefe der Arrays (TArray&lt;TArray&lt;T&gt;&gt; = 2).</summary>
    Depth: Integer;
    /// <summary>Nur leere Arrays gesehen.</summary>
    EmptyArray: Boolean;
  end;

  TJsonField = record
    Name: string;
    FieldType: TJsonFieldType;
  end;

  TJsonType = record
    Name: string;
    Fields: TArray<TJsonField>;
    Signature: string;
  end;

  /// <summary>Werte nach Art getrennt.</summary>
  TJsonValueGroups = record
    Objects: TArray<TJSONObject>;
    Elements: TArray<TJSONValue>;
    Arrays: Integer;
    Scalar: TPasteAsScalar;
    Scalars: Integer;
  end;

  TJsonTypeBuilder = class
  private
    FOptions: TPasteAsOptions;
    FStem: string;
    FTypes: TArray<TJsonType>;
    function TypeNameFor(const AKey: string): string;
    function UniqueName(const AName: string): string;
    function TypeOfValues(const AValues: TArray<TJSONValue>; const AKey: string): TJsonFieldType;
    function FieldTypeText(const AType: TJsonFieldType): string;
    function Comment(const AType: TJsonFieldType): string;
    procedure EmitRecord(const AType: TJsonType; var ACode: string);
    procedure EmitClass(const AType: TJsonType; var ACode: string);
  public
    constructor Create(const AOptions: TPasteAsOptions);
    /// <summary>Typ für AObjects (zusammengelegt) mit dem Namen AName; Index in FTypes.</summary>
    function AddObjectType(const AObjects: TArray<TJSONObject>; const AName: string): Integer;
    function Emit: string;
  end;

{ TJsonTypeBuilder }

constructor TJsonTypeBuilder.Create(const AOptions: TPasteAsOptions);
begin
  inherited Create;
  FOptions := AOptions;
  FStem := TPasteAsCode.Stem(AOptions.RootName);
end;

function TJsonTypeBuilder.TypeNameFor(const AKey: string): string;
var
  mName: string;
begin
  mName := TPasteAsCode.PascalName(TPasteAsCode.Singular(AKey));
  if not mName.StartsWith(FStem) then
  begin
    mName := FStem + mName;
  end;
  Result := 'T' + mName;
end;

function TJsonTypeBuilder.UniqueName(const AName: string): string;
var
  mNumber: Integer;
  mType: TJsonType;
  mTaken: Boolean;
begin
  Result := AName;
  mNumber := 1;
  repeat
    mTaken := False;
    for mType in FTypes do
    begin
      mTaken := mTaken or SameText(mType.Name, Result);
    end;
    if mTaken then
    begin
      Inc(mNumber);
      Result := AName + IntToStr(mNumber);
    end;
  until not mTaken;
end;

/// <summary>Werte nach Objekten, Array-Elementen und einfachen Werten getrennt; null zählt nicht.</summary>
function Grouped(const AValues: TArray<TJSONValue>): TJsonValueGroups;
var
  mValue: TJSONValue;
  mItem: TJSONValue;
begin
  Result := Default(TJsonValueGroups);
  for mValue in AValues do
  begin
    if mValue is TJSONObject then
    begin
      Result.Objects := Result.Objects + [TJSONObject(mValue)];
    end
    else if mValue is TJSONArray then
    begin
      Inc(Result.Arrays);
      for mItem in TJSONArray(mValue) do
      begin
        Result.Elements := Result.Elements + [mItem];
      end;
    end
    // Zahl vor String prüfen: TJSONNumber erbt (außer ab Delphi 13) von TJSONString.
    else if mValue is TJSONNumber then
    begin
      Inc(Result.Scalars);
      Result.Scalar := TPasteAsCode.Merge(Result.Scalar, TPasteAsCode.ScalarOfNumber(mValue.Value));
    end
    else if mValue is TJSONString then
    begin
      Inc(Result.Scalars);
      if TPasteAsCode.IsIsoDate(mValue.Value) then
      begin
        Result.Scalar := TPasteAsCode.Merge(Result.Scalar, TPasteAsScalar.Date);
      end
      else
      begin
        Result.Scalar := TPasteAsCode.Merge(Result.Scalar, TPasteAsScalar.Str);
      end;
    end
    else if mValue is TJSONBool then
    begin
      Inc(Result.Scalars);
      Result.Scalar := TPasteAsCode.Merge(Result.Scalar, TPasteAsScalar.Bool);
    end;
  end;
end;

function TJsonTypeBuilder.TypeOfValues(const AValues: TArray<TJSONValue>; const AKey: string): TJsonFieldType;
var
  mGroups: TJsonValueGroups;
  mKinds: Integer;
begin
  Result := Default(TJsonFieldType);
  Result.TypeIndex := -1;
  mGroups := Grouped(AValues);
  mKinds := Ord(Length(mGroups.Objects) > 0) + Ord(mGroups.Arrays > 0) + Ord(mGroups.Scalars > 0);
  if mKinds > 1 then
  begin
    Result.Scalar := TPasteAsScalar.Mixed;
  end
  else if Length(mGroups.Objects) > 0 then
  begin
    Result.TypeIndex := AddObjectType(mGroups.Objects, TypeNameFor(AKey));
  end
  else if mGroups.Arrays > 0 then
  begin
    Result := TypeOfValues(mGroups.Elements, TPasteAsCode.Singular(AKey));
    Result.EmptyArray := Length(mGroups.Elements) = 0;
    Inc(Result.Depth);
  end
  else
  begin
    Result.Scalar := mGroups.Scalar;
  end;
end;

/// <summary>Schlüssel aller Objekte in der Reihenfolge ihres ersten Auftretens.</summary>
function KeysOf(const AObjects: TArray<TJSONObject>): TArray<string>;
var
  mObject: TJSONObject;
  mPair: TJSONPair;
  mKey: string;
  mKnown: Boolean;
begin
  Result := nil;
  for mObject in AObjects do
  begin
    for mPair in mObject do
    begin
      mKnown := False;
      for mKey in Result do
      begin
        mKnown := mKnown or (mKey = mPair.JsonString.Value);
      end;
      if not mKnown then
      begin
        Result := Result + [mPair.JsonString.Value];
      end;
    end;
  end;
end;

/// <summary>ABase, wenn noch kein Feld in AFields so heißt, sonst mit der ersten freien Zahl ab 2: "user_id" und
/// "userId" ergeben UserId und UserId2 (#4591).</summary>
function FreeFieldName(const AFields: TArray<TJsonField>; const ABase: string): string;
var
  mField: TJsonField;
  mNumber: Integer;
  mTaken: Boolean;
begin
  Result := ABase;
  mNumber := 1;
  repeat
    mTaken := False;
    for mField in AFields do
    begin
      mTaken := mTaken or SameText(mField.Name, Result);
    end;
    if mTaken then
    begin
      Inc(mNumber);
      Result := ABase + IntToStr(mNumber);
    end;
  until not mTaken;
end;

function TJsonTypeBuilder.AddObjectType(const AObjects: TArray<TJSONObject>; const AName: string): Integer;
var
  mType: TJsonType;
  mKey: string;
  mValues: TArray<TJSONValue>;
  mObject: TJSONObject;
  mValue: TJSONValue;
  mField: TJsonField;
  mIndex: Integer;
begin
  mType := Default(TJsonType);
  for mKey in KeysOf(AObjects) do
  begin
    mValues := nil;
    for mObject in AObjects do
    begin
      mValue := mObject.GetValue(mKey);
      if mValue <> nil then
      begin
        mValues := mValues + [mValue];
      end;
    end;
    mField.Name := FreeFieldName(mType.Fields, TPasteAsCode.FieldName(mKey));
    mField.FieldType := TypeOfValues(mValues, mKey);
    mType.Fields := mType.Fields + [mField];
    mType.Signature := mType.Signature + mField.Name + ':' + FieldTypeText(mField.FieldType) + ';';
  end;
  // Gleicher Aufbau: derselbe Typ.
  for mIndex := 0 to High(FTypes) do
  begin
    if FTypes[mIndex].Signature = mType.Signature then
    begin
      Exit(mIndex);
    end;
  end;
  mType.Name := UniqueName(AName);
  FTypes := FTypes + [mType];
  Result := High(FTypes);
end;

function TJsonTypeBuilder.FieldTypeText(const AType: TJsonFieldType): string;
var
  mLevel: Integer;
begin
  if AType.TypeIndex >= 0 then
  begin
    Result := FTypes[AType.TypeIndex].Name;
  end
  else
  begin
    Result := TPasteAsCode.TypeText(AType.Scalar);
  end;
  for mLevel := 1 to AType.Depth do
  begin
    Result := 'TArray<' + Result + '>';
  end;
end;

function TJsonTypeBuilder.Comment(const AType: TJsonFieldType): string;
begin
  Result := '';
  if AType.EmptyArray then
  begin
    Result := ' // empty array in the sample';
  end
  else if AType.Scalar = TPasteAsScalar.Date then
  begin
    Result := ' // ISO 8601 date';
  end
  else if AType.Scalar = TPasteAsScalar.Mixed then
  begin
    Result := ' // mixed values in the sample';
  end;
end;

/// <summary>Nur null gesehen: kein Typ, nur eine Kommentarzeile.</summary>
function OnlyNull(const AType: TJsonFieldType): Boolean;
begin
  Result := (AType.TypeIndex < 0) and (AType.Scalar = TPasteAsScalar.Unknown) and (AType.Depth = 0);
end;

procedure TJsonTypeBuilder.EmitRecord(const AType: TJsonType; var ACode: string);
var
  mField: TJsonField;
  mInner, mBreak: string;
begin
  mBreak := FOptions.LineBreak;
  mInner := TPasteAsCode.Indent(FOptions, 2);
  ACode := ACode + TPasteAsCode.Indent(FOptions, 1) + AType.Name + ' = record' + mBreak;
  for mField in AType.Fields do
  begin
    if OnlyNull(mField.FieldType) then
    begin
      ACode := ACode + mInner + '// ' + mField.Name + ': unknown type, only null in the sample' + mBreak;
    end
    else
    begin
      ACode := ACode + mInner + mField.Name + ': ' + FieldTypeText(mField.FieldType) + ';' +
        Comment(mField.FieldType) + mBreak;
    end;
  end;
  ACode := ACode + TPasteAsCode.Indent(FOptions, 1) + 'end;' + mBreak;
end;

procedure TJsonTypeBuilder.EmitClass(const AType: TJsonType; var ACode: string);
var
  mField: TJsonField;
  mInner, mBreak, mPrefix, mFieldName, mPublic: string;
begin
  mBreak := FOptions.LineBreak;
  mInner := TPasteAsCode.Indent(FOptions, 2);
  mPrefix := FOptions.Prefixes.FieldPrefix;
  if mPrefix = '' then
  begin
    mPrefix := 'F';
  end;
  ACode := ACode + TPasteAsCode.Indent(FOptions, 1) + AType.Name + ' = class' + mBreak +
    TPasteAsCode.Indent(FOptions, 1) + 'private' + mBreak;
  mPublic := '';
  for mField in AType.Fields do
  begin
    mFieldName := mPrefix + StringReplace(mField.Name, '&', '', []);
    if OnlyNull(mField.FieldType) then
    begin
      ACode := ACode + mInner + '// ' + mFieldName + ': unknown type, only null in the sample' + mBreak;
    end
    else
    begin
      ACode := ACode + mInner + mFieldName + ': ' + FieldTypeText(mField.FieldType) + ';' +
        Comment(mField.FieldType) + mBreak;
      mPublic := mPublic + mInner + 'property ' + mField.Name + ': ' + FieldTypeText(mField.FieldType) + ' read ' +
        mFieldName + ' write ' + mFieldName + ';' + mBreak;
    end;
  end;
  ACode := ACode + TPasteAsCode.Indent(FOptions, 1) + 'public' + mBreak + mPublic +
    TPasteAsCode.Indent(FOptions, 1) + 'end;' + mBreak;
end;

function TJsonTypeBuilder.Emit: string;
var
  mIndex: Integer;
begin
  Result := '';
  if not FOptions.InTypeSection then
  begin
    Result := 'type' + FOptions.LineBreak;
  end;
  for mIndex := 0 to High(FTypes) do
  begin
    if mIndex > 0 then
    begin
      Result := Result + FOptions.LineBreak;
    end;
    if FOptions.ObjectKind = TPasteAsObjectKind.ClassType then
    begin
      EmitClass(FTypes[mIndex], Result);
    end
    else
    begin
      EmitRecord(FTypes[mIndex], Result);
    end;
  end;
end;

{ TPasteAsJson }

/// <summary>Objekt allein oder alle Objekte eines Arrays; nil, wenn das Array anderes enthält.</summary>
function RootObjects(const AValue: TJSONValue): TArray<TJSONObject>;
var
  mItem: TJSONValue;
begin
  Result := nil;
  if AValue is TJSONObject then
  begin
    Result := [TJSONObject(AValue)];
  end
  else if AValue is TJSONArray then
  begin
    for mItem in TJSONArray(AValue) do
    begin
      if not (mItem is TJSONObject) then
      begin
        Exit(nil);
      end;
      Result := Result + [TJSONObject(mItem)];
    end;
  end;
end;

class function TPasteAsJson.Convert(const AValue: TJSONValue; const AOptions: TPasteAsOptions;
  out ACode: string): Boolean;
var
  mObjects: TArray<TJSONObject>;
  mBuilder: TJsonTypeBuilder;
  mOptions: TPasteAsOptions;
begin
  ACode := '';
  mObjects := RootObjects(AValue);
  Result := Length(mObjects) > 0;
  if not Result then
  begin
    Exit;
  end;
  mOptions := AOptions;
  mOptions.RootName := TPasteAsCode.RootTypeName(AOptions.RootName);
  mBuilder := TJsonTypeBuilder.Create(mOptions);
  try
    mBuilder.AddObjectType(mObjects, mOptions.RootName);
    ACode := mBuilder.Emit;
  finally
    mBuilder.Free;
  end;
end;

end.
