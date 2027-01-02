/// <summary>Eingabemaske „Signatur ändern“ ohne VCL: neue Parameterliste, Vorschau, Prüfung und Argument für den
/// Server.</summary>
/// <remarks>
/// Eingabemaske „Signatur ändern“ (#100) ohne VCL: Zeilen der neuen
/// Parameterliste mit ihrer Herkunft in der alten, Hinzufügen, Entfernen,
/// Verschieben und Umbenennen, die Vorschau der neuen Signatur, die Prüfung
/// vor dem Absenden und das JSON für atlas.server.changeSignature. Die
/// Prüfung ist dieselbe wie im Server (Atlas.Common.Pascal.SignatureChanges),
/// damit der Dialog Fehler schon vor dem Absenden zeigt; sie liefert die Art
/// des Fehlers, den Text wählt die Oberfläche in ihrer Sprache.</remarks>
unit Atlas.IDE.Editor.Refactoring.Internals.ChangeSignature;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Text.TestSeam,
  Atlas.IDE.Editor.Refactoring.Contract.Signature;

type
  TAtlasSignatureModel = class(TInterfacedObject, IAtlasSignatureModel)
  private
    FName: string;
    FContainer: string;
    FKind: string;
    FResultType: string;
    FOriginal: TArray<TAtlasSignatureRow>;
    FRows: TArray<TAtlasSignatureRow>;
    FOverload: Boolean;
    FOverloadPossible: Boolean;
    FVirtualOverload: Boolean;
    FBoundEvent: string;
    FEventFixed: Boolean;
    FMembers: Integer;
    FWarnings: TArray<string>;
    /// <inheritdoc/>
    function GetName: string;
    /// <inheritdoc/>
    function GetRow(AIndex: Integer): TAtlasSignatureRow;
    /// <inheritdoc/>
    function GetCount: Integer;
    /// <inheritdoc/>
    function GetUseOverload: Boolean;
    /// <inheritdoc/>
    procedure SetUseOverload(AValue: Boolean);
    /// <inheritdoc/>
    function GetOverloadPossible: Boolean;
    /// <inheritdoc/>
    function GetVirtualOverload: Boolean;
    /// <inheritdoc/>
    procedure SetVirtualOverload(AValue: Boolean);
  public
    /// <summary>Aus der Antwort von atlas.server.changeSignature.prepare.</summary>
    constructor Create(const APrepared: TJSONObject);
    /// <inheritdoc/>
    function Add(AIndex: Integer; const AName, ATypeName, AModifier, AValue: string): Integer;
    /// <inheritdoc/>
    function NewName(const APrefix: string): string;
    /// <inheritdoc/>
    procedure Remove(AIndex: Integer);
    /// <inheritdoc/>
    function MoveRow(AIndex, ADelta: Integer): Boolean;
    /// <inheritdoc/>
    procedure Rename(AIndex: Integer; const AName: string);
    /// <inheritdoc/>
    procedure Change(AIndex: Integer; const ATypeName, AModifier, AValue: string);
    /// <inheritdoc/>
    function Preview: string;
    /// <summary>Erster Fehler (Namen, Typen, Werte, Standardwerte, fester Ereignistyp); AName: betroffener
    /// Parameter.</summary>
    function Validate(out AName: string): TAtlasSignatureProblem; overload;
    /// <inheritdoc/>
    function Validate: TAtlasSignatureProblem; overload;
    /// <inheritdoc/>
    function Changed: Boolean;
    /// <inheritdoc/>
    function Notes: string;
    /// <summary>Werden Parameter hinzugefügt?</summary>
    [TestSeam]
    function AddsParameters: Boolean;
    /// <summary>Argument für atlas.server.changeSignature. Der Aufrufer übernimmt das Objekt.</summary>
    function RequestJson: TJSONObject;
    /// <summary>Ereignistyp, an den eine Formulardatei die Methode bindet; '' ohne.</summary>
    [TestSeam]
    property BoundEvent: string read FBoundEvent;
    /// <summary>Ereignistyp aus einer Bibliothek: nur Umbenennen.</summary>
    [TestSeam]
    property EventFixed: Boolean read FEventFixed;
    /// <summary>Zahl der Deklarationen und Rümpfe, die sich mitändern (Vorfahren, Nachfahren, Interfaces).</summary>
    [TestSeam]
    property Members: Integer read FMembers;
    /// <summary>Warnungen des Servers zur Routine.</summary>
    [TestSeam]
    property Warnings: TArray<string> read FWarnings;
  end;

implementation

uses
  System.Generics.Collections,
  System.StrUtils,
  Atlas.Text.Names,
  Atlas.IDE.Editor.Refactoring.Internals.Texts;

function IsName(const AName: string): Boolean;
begin
  Result := IsValidIdent(AName) and not TTextNames.IsReservedWord(AName);
end;

{ TAtlasSignatureModel }

constructor TAtlasSignatureModel.Create(const APrepared: TJSONObject);
var
  mItems: TJSONArray;
  mItem: TJSONValue;
  mRow: TAtlasSignatureRow;
  mIndex: Integer;
begin
  inherited Create;
  FOverloadPossible := True;
  FOverload := True;
  if APrepared = nil then
  begin
    Exit;
  end;
  FName := APrepared.GetValue<string>('name', '');
  FContainer := APrepared.GetValue<string>('container', '');
  FKind := APrepared.GetValue<string>('kind', 'procedure');
  FResultType := APrepared.GetValue<string>('resultType', '');
  FOverloadPossible := APrepared.GetValue<Boolean>('overloadPossible', True);
  FOverload := SameText(APrepared.GetValue<string>('newParameter', 'overload'), 'overload') and FOverloadPossible;
  FVirtualOverload := APrepared.GetValue<Boolean>('virtualOverload', False);
  FBoundEvent := APrepared.GetValue<string>('boundEvent', '');
  FEventFixed := APrepared.GetValue<Boolean>('eventFixed', False);
  FMembers := APrepared.GetValue<Integer>('members', 1);
  mItems := APrepared.GetValue('parameters') as TJSONArray;
  mIndex := 0;
  if mItems <> nil then
  begin
    for mItem in mItems do
    begin
      if not (mItem is TJSONObject) then
      begin
        Continue;
      end;
      mRow := Default(TAtlasSignatureRow);
      mRow.Origin := mIndex;
      mRow.Name := TJSONObject(mItem).GetValue<string>('name', '');
      mRow.TypeName := TJSONObject(mItem).GetValue<string>('type', '');
      mRow.Modifier := TJSONObject(mItem).GetValue<string>('modifier', '');
      mRow.DefaultValue := TJSONObject(mItem).GetValue<string>('default', '');
      FOriginal := FOriginal + [mRow];
      Inc(mIndex);
    end;
  end;
  FRows := Copy(FOriginal);
  mItems := APrepared.GetValue('warnings') as TJSONArray;
  if mItems <> nil then
  begin
    for mItem in mItems do
    begin
      FWarnings := FWarnings + [mItem.Value];
    end;
  end;
end;

function TAtlasSignatureModel.GetName: string;
begin
  Result := FName;
end;

function TAtlasSignatureModel.GetUseOverload: Boolean;
begin
  Result := FOverload;
end;

procedure TAtlasSignatureModel.SetUseOverload(AValue: Boolean);
begin
  FOverload := AValue;
end;

function TAtlasSignatureModel.GetOverloadPossible: Boolean;
begin
  Result := FOverloadPossible;
end;

function TAtlasSignatureModel.GetVirtualOverload: Boolean;
begin
  Result := FVirtualOverload;
end;

procedure TAtlasSignatureModel.SetVirtualOverload(AValue: Boolean);
begin
  FVirtualOverload := AValue;
end;

function TAtlasSignatureModel.Notes: string;
var
  mWarning: string;
begin
  Result := '';
  if FEventFixed then
  begin
    Result := TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.SigEventFixed, [FBoundEvent]);
  end;
  for mWarning in FWarnings do
  begin
    if Result <> '' then
    begin
      Result := Result + sLineBreak;
    end;
    Result := Result + TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.SigWarning, [mWarning]);
  end;
end;

function TAtlasSignatureModel.GetRow(AIndex: Integer): TAtlasSignatureRow;
begin
  Result := FRows[AIndex];
end;

function TAtlasSignatureModel.GetCount: Integer;
begin
  Result := Length(FRows);
end;

function TAtlasSignatureModel.NewName(const APrefix: string): string;
var
  mNames: TArray<string>;
  mIndex: Integer;
begin
  mNames := nil;
  SetLength(mNames, Length(FRows));
  for mIndex := 0 to High(FRows) do
  begin
    mNames[mIndex] := FRows[mIndex].Name;
  end;
  mIndex := Length(FRows) + 1;
  Result := APrefix + IntToStr(mIndex);
  while MatchText(Result, mNames) do
  begin
    Inc(mIndex);
    Result := APrefix + IntToStr(mIndex);
  end;
end;

function TAtlasSignatureModel.Add(AIndex: Integer; const AName, ATypeName, AModifier, AValue: string): Integer;
var
  mRow: TAtlasSignatureRow;
begin
  mRow := Default(TAtlasSignatureRow);
  mRow.Origin := -1;
  mRow.Name := Trim(AName);
  mRow.TypeName := Trim(ATypeName);
  mRow.Modifier := LowerCase(Trim(AModifier));
  mRow.Value := Trim(AValue);
  Result := AIndex + 1;
  if Result < 0 then
  begin
    Result := 0;
  end;
  if Result > Length(FRows) then
  begin
    Result := Length(FRows);
  end;
  Insert(mRow, FRows, Result);
end;

procedure TAtlasSignatureModel.Remove(AIndex: Integer);
begin
  if (AIndex >= 0) and (AIndex <= High(FRows)) then
  begin
    Delete(FRows, AIndex, 1);
  end;
end;

function TAtlasSignatureModel.MoveRow(AIndex, ADelta: Integer): Boolean;
var
  mTarget: Integer;
  mRow: TAtlasSignatureRow;
begin
  mTarget := AIndex + ADelta;
  Result := (AIndex >= 0) and (AIndex <= High(FRows)) and (mTarget >= 0) and (mTarget <= High(FRows));
  if not Result then
  begin
    Exit;
  end;
  mRow := FRows[AIndex];
  Delete(FRows, AIndex, 1);
  Insert(mRow, FRows, mTarget);
end;

procedure TAtlasSignatureModel.Rename(AIndex: Integer; const AName: string);
begin
  if (AIndex >= 0) and (AIndex <= High(FRows)) then
  begin
    FRows[AIndex].Name := Trim(AName);
  end;
end;

procedure TAtlasSignatureModel.Change(AIndex: Integer; const ATypeName, AModifier, AValue: string);
begin
  if (AIndex < 0) or (AIndex > High(FRows)) or not FRows[AIndex].IsNew then
  begin
    Exit;
  end;
  FRows[AIndex].TypeName := Trim(ATypeName);
  FRows[AIndex].Modifier := LowerCase(Trim(AModifier));
  FRows[AIndex].Value := Trim(AValue);
end;

function TAtlasSignatureModel.Preview: string;
var
  mRow: TAtlasSignatureRow;
  mParts: TArray<string>;
  mPart: string;
begin
  mParts := nil;
  for mRow in FRows do
  begin
    mPart := mRow.Name;
    if mRow.Modifier <> '' then
    begin
      mPart := mRow.Modifier + ' ' + mPart;
    end;
    if mRow.TypeName <> '' then
    begin
      mPart := mPart + ': ' + mRow.TypeName;
    end;
    if mRow.DefaultValue <> '' then
    begin
      mPart := mPart + ' = ' + mRow.DefaultValue;
    end;
    mParts := mParts + [mPart];
  end;
  Result := FName;
  if FContainer <> '' then
  begin
    Result := FContainer + '.' + Result;
  end;
  Result := FKind + ' ' + Result;
  if Length(mParts) > 0 then
  begin
    Result := Result + '(' + string.Join('; ', mParts) + ')';
  end;
  if FResultType <> '' then
  begin
    Result := Result + ': ' + FResultType;
  end;
end;

function TAtlasSignatureModel.Validate: TAtlasSignatureProblem;
var
  mName: string;
begin
  Result := Validate(mName);
end;

function TAtlasSignatureModel.Changed: Boolean;
var
  mIndex: Integer;
begin
  Result := Length(FRows) <> Length(FOriginal);
  if not Result then
  begin
    for mIndex := 0 to High(FRows) do
    begin
      if (FRows[mIndex].Origin <> mIndex) or not SameStr(FRows[mIndex].Name, FOriginal[mIndex].Name) then
      begin
        Exit(True);
      end;
    end;
  end;
end;

function TAtlasSignatureModel.AddsParameters: Boolean;
var
  mRow: TAtlasSignatureRow;
begin
  for mRow in FRows do
  begin
    if mRow.IsNew then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Name schon in einer früheren Zeile als AIndex.</summary>
function IsDuplicate(const ARows: TArray<TAtlasSignatureRow>; AIndex: Integer): Boolean;
var
  mOther: Integer;
begin
  Result := False;
  for mOther := 0 to AIndex - 1 do
  begin
    Result := Result or SameText(ARows[mOther].Name, ARows[AIndex].Name);
  end;
end;

/// <summary>Problem der Zeile AIndex; ASeenDefault merkt sich, ob ein bestehender Parameter einen Vorgabewert
/// hat (neue Parameter dürfen danach nicht ohne einen stehen).</summary>
function RowProblem(const ARows: TArray<TAtlasSignatureRow>; AIndex: Integer;
  var ASeenDefault: Boolean): TAtlasSignatureProblem;
var
  mRow: TAtlasSignatureRow;
begin
  mRow := ARows[AIndex];
  Result := TAtlasSignatureProblem.None;
  if not IsName(mRow.Name) then
  begin
    Result := TAtlasSignatureProblem.BadName;
  end
  else if IsDuplicate(ARows, AIndex) then
  begin
    Result := TAtlasSignatureProblem.Duplicate;
  end
  else if not mRow.IsNew then
  begin
    ASeenDefault := ASeenDefault or (mRow.DefaultValue <> '');
  end
  else if mRow.TypeName = '' then
  begin
    Result := TAtlasSignatureProblem.MissingType;
  end
  else if mRow.Value = '' then
  begin
    Result := TAtlasSignatureProblem.MissingValue;
  end
  else if ASeenDefault then
  begin
    Result := TAtlasSignatureProblem.AfterDefault;
  end;
end;

function TAtlasSignatureModel.Validate(out AName: string): TAtlasSignatureProblem;
var
  mIndex: Integer;
  mSeenDefault, mTypesChanged: Boolean;
begin
  Result := TAtlasSignatureProblem.None;
  AName := '';
  mSeenDefault := False;
  mTypesChanged := Length(FRows) <> Length(FOriginal);
  mIndex := 0;
  while (Result = TAtlasSignatureProblem.None) and (mIndex <= High(FRows)) do
  begin
    AName := FRows[mIndex].Name;
    mTypesChanged := mTypesChanged or (FRows[mIndex].Origin <> mIndex);
    Result := RowProblem(FRows, mIndex, mSeenDefault);
    Inc(mIndex);
  end;
  if Result = TAtlasSignatureProblem.None then
  begin
    AName := FBoundEvent;
    if mTypesChanged and FEventFixed then
    begin
      Result := TAtlasSignatureProblem.TypesFixed;
    end
    else
    begin
      AName := '';
    end;
  end;
end;

function TAtlasSignatureModel.RequestJson: TJSONObject;
var
  mItems: TJSONArray;
  mItem: TJSONObject;
  mRow: TAtlasSignatureRow;
begin
  mItems := TJSONArray.Create;
  for mRow in FRows do
  begin
    mItem := TJSONObject.Create;
    mItem.AddPair('origin', TJSONNumber.Create(mRow.Origin));
    mItem.AddPair('name', mRow.Name);
    if mRow.IsNew then
    begin
      mItem.AddPair('type', mRow.TypeName);
      mItem.AddPair('modifier', mRow.Modifier);
      mItem.AddPair('value', mRow.Value);
    end;
    mItems.AddElement(mItem);
  end;
  Result := TJSONObject.Create;
  Result.AddPair('parameters', mItems);
  if FOverload and FOverloadPossible then
  begin
    Result.AddPair('newParameter', 'overload');
  end
  else
  begin
    Result.AddPair('newParameter', 'updateCallers');
  end;
  Result.AddPair('virtualOverload', TJSONBool.Create(FVirtualOverload));
end;

end.
