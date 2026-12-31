/// <summary>Die Registry als Quelle der Spurensuche, nur Windows: Schlüssel als Einträge mit Prüfsumme der
/// Werte.</summary>
/// <remarks>
/// Die Registry als Quelle der Spurensuche (#2625), nur Windows: Jeder Schlüssel unter einer Wurzel
/// („HKCU\Software“) ist ein Eintrag; sein Stempel ist die Prüfsumme aller Werte (Name, Typ, Inhalt), so fällt ein
/// geänderter Wert auf, ein neuer oder gelöschter Schlüssel als eigener Eintrag. Erlaubte Orte (Allowed) werden samt
/// ihren Unterschlüsseln nicht gelesen. „Spuren entfernen“ löscht nur Schlüssel, die der Lauf neu angelegt hat und die
/// mindestens eine Ebene unter der Wurzel liegen („HKCU\Software“ selbst nie). Gelesen wird in der Sicht des
/// IDE-Prozesses (HKLM\Software ist für eine 32-Bit-IDE die 32-Bit-Sicht).</remarks>
unit Atlas.IDE.Tests.Testing.Providers.TraceRegistry;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tests.Testing.Contract.Traces;

type
  TAtlasTraceRegistry = class(TInterfacedObject, IAtlasTraceSource)
  public
    /// <inheritdoc/>
    function Handles(const ARoot: string): Boolean;
    /// <inheritdoc/>
    procedure Collect(const ARoot: string; const ACollector: IAtlasTraceCollector);
    /// <inheritdoc/>
    function Remove(const AEntry: TAtlasTraceEntry): Boolean;
  end;

implementation

uses
  Winapi.Windows,
  System.Classes,
  System.Math,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.Win.Registry,
  Atlas.IDE.Tests.Testing.Internals.Traces;

const
  cSeparator = '\';
  cLineBreak = #10;
  cFieldSeparator = '|';
  /// <summary>Von einem binären Wert zählen höchstens so viele Bytes in den Stempel.</summary>
  cMaxBinary = 4096;
  cHexDigits = 2;

type
  TRootName = record
    Name: string;
    Key: HKEY;
  end;

const
  cRoots: array[0..7] of TRootName = (
    (Name: 'HKCU'; Key: HKEY_CURRENT_USER),
    (Name: 'HKEY_CURRENT_USER'; Key: HKEY_CURRENT_USER),
    (Name: 'HKLM'; Key: HKEY_LOCAL_MACHINE),
    (Name: 'HKEY_LOCAL_MACHINE'; Key: HKEY_LOCAL_MACHINE),
    (Name: 'HKCR'; Key: HKEY_CLASSES_ROOT),
    (Name: 'HKEY_CLASSES_ROOT'; Key: HKEY_CLASSES_ROOT),
    (Name: 'HKU'; Key: HKEY_USERS),
    (Name: 'HKEY_USERS'; Key: HKEY_USERS));

/// <summary>APath („HKCU\Software\Demo“) in Wurzel (AKey), ihren Namen (AName) und den Rest (ASub); False, wenn es
/// keine bekannte Wurzel oder keinen Rest gibt.</summary>
function SplitPath(const APath: string; out AKey: HKEY; out AName, ASub: string): Boolean;
var
  mPos: Integer;
  mRoot: TRootName;
begin
  Result := False;
  AKey := 0;
  AName := '';
  ASub := '';
  mPos := Pos(cSeparator, APath);
  if mPos = 0 then
  begin
    Exit;
  end;
  AName := Copy(APath, 1, mPos - 1);
  ASub := ExcludeTrailingPathDelimiter(Copy(APath, mPos + 1, MaxInt));
  for mRoot in cRoots do
  begin
    if SameText(mRoot.Name, AName) then
    begin
      AKey := mRoot.Key;
      Result := ASub <> '';
    end;
  end;
end;

/// <summary>Namen der Werte bzw. Unterschlüssel des offenen Schlüssels, nach Namen sortiert.</summary>
function NamesOf(AReg: TRegistry; AValues: Boolean): TArray<string>;
var
  mList: TStringList;
  mIndex: Integer;
begin
  mList := TStringList.Create;
  try
    if AValues then
    begin
      AReg.GetValueNames(mList);
    end
    else
    begin
      AReg.GetKeyNames(mList);
    end;
    SetLength(Result, mList.Count);
    for mIndex := 0 to mList.Count - 1 do
    begin
      Result[mIndex] := mList[mIndex];
    end;
  finally
    mList.Free;
  end;
  TArray.Sort<string>(Result, TComparer<string>.Construct(
    function(const ALeft, ARight: string): Integer
    begin
      Result := CompareStr(AnsiLowerCase(ALeft), AnsiLowerCase(ARight));
    end));
end;

/// <summary>Inhalt eines binären Werts als Hexziffern (die ersten cMaxBinary Bytes).</summary>
function BinaryText(AReg: TRegistry; const AName: string): string;
var
  mBytes: TBytes;
  mSize, mIndex: Integer;
begin
  Result := '';
  mSize := AReg.GetDataSize(AName);
  if mSize <= 0 then
  begin
    Exit;
  end;
  SetLength(mBytes, Min(mSize, cMaxBinary));
  AReg.ReadBinaryData(AName, mBytes[0], Length(mBytes));
  for mIndex := 0 to High(mBytes) do
  begin
    Result := Result + IntToHex(mBytes[mIndex], cHexDigits);
  end;
  Result := Result + cFieldSeparator + IntToStr(mSize);
end;

/// <summary>Inhalt des Werts AName als Text, je nach Typ.</summary>
function ValueText(AReg: TRegistry; const AName: string): string;
begin
  case AReg.GetDataType(AName) of
    rdString, rdExpandString:
      Result := AReg.ReadString(AName);
    rdInteger:
      Result := IntToStr(AReg.ReadInteger(AName));
  else
    Result := BinaryText(AReg, AName);
  end;
end;

/// <summary>Prüfsumme der Werte des offenen Schlüssels.</summary>
function ValuesStamp(AReg: TRegistry): string;
var
  mName: string;
  mText: TStringBuilder;
begin
  mText := TStringBuilder.Create;
  try
    for mName in NamesOf(AReg, True) do
    begin
      try
        mText.Append(mName).Append(cFieldSeparator).Append(Ord(AReg.GetDataType(mName))).Append(cFieldSeparator)
          .Append(ValueText(AReg, mName)).Append(cLineBreak);
      except
        on ERegistryException do
          mText.Append(mName).Append(cLineBreak);
      end;
    end;
    Result := TAtlasTraceStamp.Hash(mText.ToString);
  finally
    mText.Free;
  end;
end;

/// <summary>Schlüssel ASub lesen: Eintrag an ACollector, Unterschlüssel an APending; False, wenn der Sammler voll
/// ist. Erlaubte und nicht lesbare Schlüssel zählen nicht.</summary>
function CollectKey(AReg: TRegistry; const ARootName, ASub: string; const ACollector: IAtlasTraceCollector;
  APending: TStack<string>): Boolean;
var
  mEntry: TAtlasTraceEntry;
  mName: string;
begin
  mEntry := Default(TAtlasTraceEntry);
  mEntry.Kind := TAtlasTraceKind.Registry;
  mEntry.Path := ARootName + cSeparator + ASub;
  Result := True;
  if ACollector.Allowed(mEntry.Path) or not AReg.OpenKeyReadOnly(ASub) then
  begin
    Exit;
  end;
  try
    mEntry.Stamp := ValuesStamp(AReg);
    for mName in NamesOf(AReg, False) do
    begin
      APending.Push(ASub + cSeparator + mName);
    end;
  finally
    AReg.CloseKey;
  end;
  Result := ACollector.Add(mEntry);
end;

{ TAtlasTraceRegistry }

function TAtlasTraceRegistry.Handles(const ARoot: string): Boolean;
var
  mKey: HKEY;
  mName, mSub: string;
begin
  Result := SplitPath(ARoot, mKey, mName, mSub);
end;

procedure TAtlasTraceRegistry.Collect(const ARoot: string; const ACollector: IAtlasTraceCollector);
var
  mKey: HKEY;
  mName, mSub: string;
  mReg: TRegistry;
  mPending: TStack<string>;
  mMore: Boolean;
begin
  if not SplitPath(ARoot, mKey, mName, mSub) then
  begin
    Exit;
  end;
  mReg := TRegistry.Create(KEY_READ);
  mPending := TStack<string>.Create;
  try
    mReg.RootKey := mKey;
    mPending.Push(mSub);
    mMore := True;
    while mMore and (mPending.Count > 0) do
    begin
      mMore := CollectKey(mReg, mName, mPending.Pop, ACollector, mPending);
    end;
  finally
    mPending.Free;
    mReg.Free;
  end;
end;

function TAtlasTraceRegistry.Remove(const AEntry: TAtlasTraceEntry): Boolean;
var
  mKey: HKEY;
  mName, mSub: string;
  mReg: TRegistry;
begin
  // Nur eigene Einträge und nie eine Wurzel („HKCU\Software“): mindestens zwei Ebenen unter dem Hive.
  Result := False;
  if (AEntry.Kind <> TAtlasTraceKind.Registry) or not SplitPath(AEntry.Path, mKey, mName, mSub) or
    (Pos(cSeparator, mSub) = 0) then
  begin
    Exit;
  end;
  mReg := TRegistry.Create(KEY_READ or KEY_WRITE);
  try
    mReg.RootKey := mKey;
    Result := mReg.KeyExists(mSub) and mReg.DeleteKey(mSub);
  finally
    mReg.Free;
  end;
end;

end.
