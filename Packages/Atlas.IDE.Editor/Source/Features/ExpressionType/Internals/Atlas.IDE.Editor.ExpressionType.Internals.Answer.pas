/// <summary>Typ des markierten Ausdrucks, Kern ohne VCL: Argumente, Antwort, Zeilen des Tooltips und
/// Erweitern.</summary>
/// <remarks>
/// Typ des markierten Ausdrucks (#689), Kern im Plugin ohne VCL und ToolsAPI:
/// Argumente für atlas.server.expressionType, die Antwort als Datensatz, die
/// Zeilen des Tooltips und die Entscheidung, ob ein erneutes Drücken des
/// Kürzels auf den umschließenden Ausdruck erweitert.
/// - Erweitern: Steht der Tooltip noch, ist die Datei dieselbe, ihr Text
///   unverändert und die Markierung bzw. Schreibmarke dieselbe wie beim
///   Zeigen, fragt das Plugin mit dem Bereich der letzten Antwort und
///   expand = true. Sonst gilt die aktuelle Markierung.
/// - Gibt es beim Erweitern keinen größeren Ausdruck (noExpression), bleibt der
///   Tooltip, wie er ist.
/// Tooltip-Zeilen:
///   Price * Count + Shipping          (Ausdruck)
///   TPreis = Currency                 (Typ; Klick springt zur Deklaration)
///   = 48 · $30 · %0011_0000           (Wert konstanter Ausdrücke, mit hints.expressionType.radix auch
///                                      hexadezimal und binär; #2561; Gleitkomma, Text und Mengen als Text)
///   Wert einsetzen · Als Kommentar anhängen   (Aktionen, #2561; ein Klick auf eine Schreibweise kopiert sie)
///   Count: Integer wird zu Currency erweitert
///   Überladung: function Max(A, B: Double): Double;
///   Kein Typ: unbekannter Name Nichts (statt Typ)
///   Strg+Umschalt+T erneut: umschließender Ausdruck</remarks>
unit Atlas.IDE.Editor.ExpressionType.Internals.Answer;

interface

uses
  System.Generics.Collections,
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Lsp.TextChanges,
  Atlas.IDE.Editor.ExpressionType.Contract;

type
  TAtlasExpressionType = class
  public const
    cCommand = cAtlasExpressionTypeCommand;
    cErrorNoExpression = 'noExpression';
  public
    /// <summary>[uri, {start, end}, {expand, conversions, constValue}].</summary>
    class function Arguments(const AUri: string; const ARange: TLspRange; AExpand, AConversions,
      AConstValue: Boolean): string; static;
    /// <summary>Antwort lesen; False bei leerer oder fremder Antwort (dann ist AInfo.Usable False).</summary>
    class function Read(const AAnswer: TJSONValue; out AInfo: TAtlasExpressionTypeInfo): Boolean; static;
    /// <summary>Zeilen des Tooltips in der Reihenfolge der Anzeige; ARadix: Ganzzahlen auch hexadezimal und
    /// binär (#2561).</summary>
    class function Rows(const AInfo: TAtlasExpressionTypeInfo; const ATexts: TAtlasExpressionTypeTexts;
      ARadix: Boolean): TArray<TAtlasExpressionTypeRow>; static;
    /// <summary>Schreibweisen einer Ganzzahl (#2561): dezimal, hexadezimal ($45) und binär in Vierergruppen
    /// (%0100_0101). Negative Werte als Zweierkomplement in der Breite von ATypeName (Integer 32 Bit, Int64 64 Bit
    /// …); binär mehr als 32 Stellen gekürzt auf die unteren 32 mit „…“ davor.</summary>
    class function Notations(AValue: Int64; const ATypeName: string): TArray<string>; static;
    /// <summary>Breite des Typs in Bit für das Zweierkomplement; unbekannte Typen nach dem Wert (32 bzw. 64).
    /// </summary>
    class function TypeBits(const ATypeName: string; AValue: Int64): Integer; static;
    /// <summary>Kommentar hinter dem Ausdruck: „{ = 69 }“, mit „}“ im Wert „(* = … *)“.</summary>
    class function ValueComment(const AValue: string): string; static;
    /// <summary>Bereich und expand für das nächste Drücken: erweitert nur, wenn AShown noch für dieselbe Datei,
    /// denselben Text und dieselbe Markierung gilt.</summary>
    class procedure NextRequest(const AShown: TAtlasExpressionTypeShown; const AFileName, AText: string;
      const ASelection: TLspRange; out ARange: TLspRange; out AExpand: Boolean); static;
    /// <summary>Beim Erweitern ohne größeren Ausdruck bleibt der Tooltip stehen.</summary>
    class function KeepShown(AExpand: Boolean; const AInfo: TAtlasExpressionTypeInfo): Boolean; static;
    /// <summary>Teil von Zeile ALine (ab 0, Länge ALength), den ARange deckt; False ohne.</summary>
    class function SpanOnLine(const ARange: TLspRange; ALine, ALength: Integer;
      out ASpan: TAtlasExpressionTypeSpan): Boolean; static;
    /// <summary>Typ des Ausdrucks gibt es in Pascal-Quelltexten (.pas, .dpr, .dpk, .inc).</summary>
    class function Handles(const AFileName: string): Boolean; static;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Plugin.Editor.SourceFiles,
  Atlas.Text.Json,
  Atlas.Text.PathKeys;

const
  /// <summary>Höchstens so viele Binärstellen; darüber die unteren mit „…“ davor.</summary>
  cMaxBinaryDigits = 32;
  cBitsPerNibble = 4;
  cByteBits = 8;
  cWordBits = 16;
  cLongBits = 32;
  cInt64Bits = 64;

function PositionJson(const APosition: TLspTextPosition): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('line', TJSONNumber.Create(APosition.Line));
  Result.AddPair('character', TJSONNumber.Create(APosition.Character));
end;

/// <summary>Detail des Servers "Operator|links|rechts" bzw. "Operator||Operand"; sonst der Text, wie er ist.
/// </summary>
function OperatorText(const ADetail: string; const ATexts: TAtlasExpressionTypeTexts): string;
const
  cParts = 3;
var
  mParts: TArray<string>;
begin
  mParts := ADetail.Split(['|']);
  if (Length(mParts) = cParts) and (mParts[1] = '') then
  begin
    Result := Format(ATexts.OperatorUnary, [mParts[0], mParts[2]]);
  end
  else if Length(mParts) = cParts then
  begin
    Result := Format(ATexts.OperatorMismatch, [mParts[0], mParts[1], mParts[2]]);
  end
  else
  begin
    Result := Format(ATexts.Unknown, [ADetail]);
  end;
end;

function Row(AKind: TAtlasExpressionTypeRowKind; const AText: string; ALink: Boolean): TAtlasExpressionTypeRow;
begin
  Result := Default(TAtlasExpressionTypeRow);
  Result.Kind := AKind;
  Result.Text := AText;
  Result.Link := ALink;
end;

/// <summary>Anklickbare Zeile mit Aktion; AJoin: in der Zeile davor.</summary>
function ActionRow(AKind: TAtlasExpressionTypeRowKind; const AText: string; AAction: TAtlasExpressionTypeAction;
  const APayload: string; AJoin: Boolean): TAtlasExpressionTypeRow;
begin
  Result := Row(AKind, AText, False);
  Result.Action := AAction;
  Result.Payload := APayload;
  Result.Join := AJoin;
end;

procedure ReadLocation(const AAnswer: TJSONObject; var AInfo: TAtlasExpressionTypeInfo);
var
  mLocation: TJSONObject;
  mNumber: Integer;
begin
  if AAnswer.GetValue('location') is TJSONObject then
  begin
    mLocation := TJSONObject(AAnswer.GetValue('location'));
    AInfo.FileName := TJsonRead.Text(mLocation, 'file');
    if mLocation.TryGetValue<Integer>('line', mNumber) then
    begin
      AInfo.Line := mNumber;
    end;
    if mLocation.TryGetValue<Integer>('character', mNumber) then
    begin
      AInfo.Character := mNumber;
    end;
  end;
end;

function ReadConversion(const AItem: TJSONObject): TAtlasExpressionConversion;
begin
  Result := Default(TAtlasExpressionConversion);
  Result.Expression := TJsonRead.Text(AItem, 'expression');
  Result.FromType := TJsonRead.Text(AItem, 'from');
  Result.ToType := TJsonRead.Text(AItem, 'to');
  Result.Convert := TJsonRead.Text(AItem, 'kind') = 'convert';
end;

function ReadConversions(const AValue: TJSONValue): TArray<TAtlasExpressionConversion>;
var
  mElement: TJSONValue;
begin
  Result := nil;
  if AValue is TJSONArray then
  begin
    for mElement in TJSONArray(AValue) do
    begin
      if mElement is TJSONObject then
      begin
        Result := Result + [ReadConversion(TJSONObject(mElement))];
      end;
    end;
  end;
end;

procedure ReadValueAndError(const AAnswer: TJSONObject; var AInfo: TAtlasExpressionTypeInfo);
var
  mError: TJSONObject;
  mValue: Int64;
begin
  if (AAnswer.GetValue('value') is TJSONNumber) and AAnswer.TryGetValue<Int64>('value', mValue) then
  begin
    AInfo.HasValue := True;
    AInfo.Value := mValue;
  end;
  AInfo.ValueText := TJsonRead.Text(AAnswer, 'valueText');
  if AAnswer.GetValue('error') is TJSONObject then
  begin
    mError := TJSONObject(AAnswer.GetValue('error'));
    AInfo.Error := TJsonRead.Text(mError, 'kind');
    AInfo.ErrorDetail := TJsonRead.Text(mError, 'detail');
  end;
end;

/// <summary>Text der Fehlerzeile nach der Art des Fehlers.</summary>
function ErrorText(const AInfo: TAtlasExpressionTypeInfo; const ATexts: TAtlasExpressionTypeTexts): string;
var
  mDetail: string;
begin
  mDetail := AInfo.ErrorDetail;
  if mDetail = '' then
  begin
    mDetail := AInfo.Expression;
  end;
  if AInfo.Error = TAtlasExpressionType.cErrorNoExpression then
  begin
    Result := ATexts.NoExpression;
  end
  else if AInfo.Error = 'unknownName' then
  begin
    Result := Format(ATexts.UnknownName, [mDetail]);
  end
  else if AInfo.Error = 'operator' then
  begin
    Result := OperatorText(mDetail, ATexts);
  end
  else if AInfo.Error = 'noResult' then
  begin
    Result := Format(ATexts.NoResult, [mDetail]);
  end
  else
  begin
    Result := Format(ATexts.Unknown, [mDetail]);
  end;
end;

function ConversionText(const AConversion: TAtlasExpressionConversion; const ATexts: TAtlasExpressionTypeTexts):
  string;
begin
  if AConversion.Convert then
  begin
    Result := Format(ATexts.Convert, [AConversion.Expression, AConversion.FromType, AConversion.ToType]);
  end
  else
  begin
    Result := Format(ATexts.Widen, [AConversion.Expression, AConversion.FromType, AConversion.ToType]);
  end;
end;

/// <summary>Typname für die Breite: der Grundtyp eines Alias, sonst der Typ.</summary>
function WidthTypeName(const AInfo: TAtlasExpressionTypeInfo): string;
begin
  Result := AInfo.BaseName;
  if Result = '' then
  begin
    Result := AInfo.TypeName;
  end;
end;

/// <summary>Text, den „Wert einsetzen“ einsetzt: die Ganzzahl dezimal, sonst der Wert als Text.</summary>
function PlainValue(const AInfo: TAtlasExpressionTypeInfo): string;
begin
  if AInfo.HasValue then
  begin
    Result := IntToStr(AInfo.Value);
  end
  else
  begin
    Result := AInfo.ValueText;
  end;
end;

/// <summary>Wertzeile (#2561): „= 69“, mit ARadix dahinter „$45“ und „%0100_0101“; jede Schreibweise kopiert sich
/// beim Klick. Darunter „Wert einsetzen · Als Kommentar anhängen“, wenn die Texte gesetzt sind.</summary>
function ValueRows(const AInfo: TAtlasExpressionTypeInfo; const ATexts: TAtlasExpressionTypeTexts;
  ARadix: Boolean): TArray<TAtlasExpressionTypeRow>;
var
  mNotations: TArray<string>;
  mIndex: Integer;
  mValue: string;
begin
  Result := nil;
  if not AInfo.HasAnyValue then
  begin
    Exit;
  end;
  mValue := PlainValue(AInfo);
  Result := TArray<TAtlasExpressionTypeRow>.Create(ActionRow(TAtlasExpressionTypeRowKind.Value,
    Format(ATexts.Value, [mValue]), TAtlasExpressionTypeAction.Copy, mValue, False));
  if ARadix and AInfo.HasValue then
  begin
    mNotations := TAtlasExpressionType.Notations(AInfo.Value, WidthTypeName(AInfo));
    for mIndex := 1 to High(mNotations) do
    begin
      Result := Result + [ActionRow(TAtlasExpressionTypeRowKind.Value, mNotations[mIndex],
        TAtlasExpressionTypeAction.Copy, mNotations[mIndex], True)];
    end;
  end;
  if ATexts.InsertValue <> '' then
  begin
    Result := Result + [ActionRow(TAtlasExpressionTypeRowKind.Action, ATexts.InsertValue,
      TAtlasExpressionTypeAction.Insert, mValue, False)];
  end;
  if ATexts.AppendComment <> '' then
  begin
    Result := Result + [ActionRow(TAtlasExpressionTypeRowKind.Action, ATexts.AppendComment,
      TAtlasExpressionTypeAction.Comment, TAtlasExpressionType.ValueComment(mValue), ATexts.InsertValue <> '')];
  end;
end;

/// <summary>Zeilen ohne Fehler: Typ (mit Basistyp), Wert, Umwandlungen, Überladung.</summary>
function TypeRows(const AInfo: TAtlasExpressionTypeInfo; const ATexts: TAtlasExpressionTypeTexts; ARadix: Boolean):
  TArray<TAtlasExpressionTypeRow>;
var
  mConversion: TAtlasExpressionConversion;
  mText: string;
begin
  mText := AInfo.TypeName;
  if (AInfo.BaseName <> '') and not SameText(AInfo.BaseName, AInfo.TypeName) then
  begin
    mText := mText + ' = ' + AInfo.BaseName;
  end;
  Result := TArray<TAtlasExpressionTypeRow>.Create(Row(TAtlasExpressionTypeRowKind.TypeName, mText,
    AInfo.HasLocation));
  Result := Result + ValueRows(AInfo, ATexts, ARadix);
  for mConversion in AInfo.Conversions do
  begin
    Result := Result + [Row(TAtlasExpressionTypeRowKind.Conversion, ConversionText(mConversion, ATexts), False)];
  end;
  if AInfo.Overload <> '' then
  begin
    Result := Result + [Row(TAtlasExpressionTypeRowKind.Overload, Format(ATexts.Overload, [AInfo.Overload]),
      False)];
  end;
end;

{ TAtlasExpressionType }

class function TAtlasExpressionType.Arguments(const AUri: string; const ARange: TLspRange; AExpand, AConversions,
  AConstValue: Boolean): string;
var
  mList: TJSONArray;
  mRange, mOptions: TJSONObject;
begin
  mList := TJSONArray.Create;
  try
    mList.Add(AUri);
    mRange := TJSONObject.Create;
    mRange.AddPair('start', PositionJson(ARange.StartPos));
    mRange.AddPair('end', PositionJson(ARange.EndPos));
    mList.AddElement(mRange);
    mOptions := TJSONObject.Create;
    mOptions.AddPair('expand', TJSONBool.Create(AExpand));
    mOptions.AddPair('conversions', TJSONBool.Create(AConversions));
    mOptions.AddPair('constValue', TJSONBool.Create(AConstValue));
    mList.AddElement(mOptions);
    Result := mList.ToJSON;
  finally
    mList.Free;
  end;
end;

class function TAtlasExpressionType.Read(const AAnswer: TJSONValue; out AInfo: TAtlasExpressionTypeInfo): Boolean;
var
  mAnswer: TJSONObject;
begin
  AInfo := Default(TAtlasExpressionTypeInfo);
  Result := AAnswer is TJSONObject;
  if Result then
  begin
    mAnswer := TJSONObject(AAnswer);
    TLspRange.TryRead(mAnswer.GetValue('range'), AInfo.Range);
    AInfo.Expression := TJsonRead.Text(mAnswer, 'expression');
    AInfo.TypeName := TJsonRead.Text(mAnswer, 'type');
    AInfo.BaseName := TJsonRead.Text(mAnswer, 'base');
    AInfo.Overload := TJsonRead.Text(mAnswer, 'overload');
    ReadLocation(mAnswer, AInfo);
    AInfo.Conversions := ReadConversions(mAnswer.GetValue('conversions'));
    ReadValueAndError(mAnswer, AInfo);
    // Weder Typ noch Fehler: keine verwertbare Antwort.
    Result := AInfo.Usable;
  end;
end;

class function TAtlasExpressionType.Rows(const AInfo: TAtlasExpressionTypeInfo; const ATexts: TAtlasExpressionTypeTexts;
  ARadix: Boolean): TArray<TAtlasExpressionTypeRow>;
begin
  Result := nil;
  if AInfo.Expression <> '' then
  begin
    Result := Result + [Row(TAtlasExpressionTypeRowKind.Expression, AInfo.Expression, False)];
  end;
  if AInfo.Error <> '' then
  begin
    Result := Result + [Row(TAtlasExpressionTypeRowKind.Error, ErrorText(AInfo, ATexts), False)];
  end
  else
  begin
    Result := Result + TypeRows(AInfo, ATexts, ARadix);
  end;
  // Erweitern nur, wo es einen Ausdruck gibt.
  if (ATexts.Expand <> '') and (AInfo.Error <> cErrorNoExpression) then
  begin
    Result := Result + [Row(TAtlasExpressionTypeRowKind.Hint, ATexts.Expand, False)];
  end;
end;

class function TAtlasExpressionType.TypeBits(const ATypeName: string; AValue: Int64): Integer;
const
  cMinLong = -2147483648;
  cMaxLongWord = 4294967295;
begin
  if MatchText(ATypeName, ['ShortInt', 'Int8', 'Byte', 'UInt8', 'AnsiChar']) then
  begin
    Result := cByteBits;
  end
  else if MatchText(ATypeName, ['SmallInt', 'Int16', 'Word', 'UInt16', 'Char', 'WideChar']) then
  begin
    Result := cWordBits;
  end
  else if MatchText(ATypeName, ['Integer', 'LongInt', 'Int32', 'Cardinal', 'LongWord', 'UInt32', 'FixedInt',
    'FixedUInt']) then
  begin
    Result := cLongBits;
  end
  else if MatchText(ATypeName, ['Int64', 'UInt64', 'NativeInt', 'NativeUInt']) then
  begin
    Result := cInt64Bits;
  end
  else if (AValue >= cMinLong) and (AValue <= cMaxLongWord) then
  begin
    Result := cLongBits;
  end
  else
  begin
    Result := cInt64Bits;
  end;
end;

/// <summary>Zahl der Hex-Stellen einer nicht negativen Zahl, gerade und mindestens 2.</summary>
function HexDigits(AValue: UInt64): Integer;
begin
  Result := 0;
  repeat
    Inc(Result);
    AValue := AValue shr cBitsPerNibble;
  until AValue = 0;
  if Odd(Result) then
  begin
    Inc(Result);
  end;
end;

/// <summary>ADigits Binärstellen von AValue in Vierergruppen mit „_“.</summary>
function BinaryText(AValue: UInt64; ADigits: Integer): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to ADigits - 1 do
  begin
    if (mIndex > 0) and (mIndex mod cBitsPerNibble = 0) then
    begin
      Result := '_' + Result;
    end;
    Result := Char(Ord('0') + Integer((AValue shr mIndex) and 1)) + Result;
  end;
end;

class function TAtlasExpressionType.Notations(AValue: Int64; const ATypeName: string): TArray<string>;
var
  mBits, mDigits: Integer;
  mUnsigned: UInt64;
  mBinary: string;
begin
  mBits := TypeBits(ATypeName, AValue);
  // Zweierkomplement: die unteren mBits Bit des Werts.
  mUnsigned := UInt64(AValue);
  if AValue < 0 then
  begin
    if mBits < cInt64Bits then
    begin
      mUnsigned := mUnsigned and ((UInt64(1) shl mBits) - 1);
    end;
    mDigits := mBits div cBitsPerNibble;
  end
  else
  begin
    mDigits := HexDigits(mUnsigned);
  end;
  if mDigits * cBitsPerNibble > cMaxBinaryDigits then
  begin
    mBinary := '…' + BinaryText(mUnsigned, cMaxBinaryDigits);
  end
  else
  begin
    mBinary := BinaryText(mUnsigned, mDigits * cBitsPerNibble);
  end;
  Result := TArray<string>.Create(IntToStr(AValue), '$' + IntToHex(Int64(mUnsigned), mDigits), '%' + mBinary);
end;

class function TAtlasExpressionType.ValueComment(const AValue: string): string;
begin
  if Pos('}', AValue) > 0 then
  begin
    Result := '(* = ' + AValue + ' *)';
  end
  else
  begin
    Result := '{ = ' + AValue + ' }';
  end;
end;

class procedure TAtlasExpressionType.NextRequest(const AShown: TAtlasExpressionTypeShown; const AFileName,
  AText: string; const ASelection: TLspRange; out ARange: TLspRange; out AExpand: Boolean);
begin
  AExpand := AShown.Active and TPathKeys.Same(AShown.FileName, AFileName) and (AShown.Text = AText) and
    AShown.Selection.Same(ASelection);
  if AExpand then
  begin
    ARange := AShown.Range;
  end
  else
  begin
    ARange := ASelection;
  end;
end;

class function TAtlasExpressionType.KeepShown(AExpand: Boolean; const AInfo: TAtlasExpressionTypeInfo): Boolean;
begin
  Result := AExpand and (AInfo.Error = cErrorNoExpression);
end;

class function TAtlasExpressionType.SpanOnLine(const ARange: TLspRange; ALine, ALength: Integer;
  out ASpan: TAtlasExpressionTypeSpan): Boolean;
begin
  ASpan := Default(TAtlasExpressionTypeSpan);
  Result := (ALine >= ARange.StartPos.Line) and (ALine <= ARange.EndPos.Line) and not ARange.IsEmpty;
  if not Result then
  begin
    Exit;
  end;
  ASpan.Start := 0;
  if ALine = ARange.StartPos.Line then
  begin
    ASpan.Start := ARange.StartPos.Character;
  end;
  ASpan.Stop := ALength;
  if ALine = ARange.EndPos.Line then
  begin
    ASpan.Stop := ARange.EndPos.Character;
  end;
  if ASpan.Stop > ALength then
  begin
    ASpan.Stop := ALength;
  end;
  Result := ASpan.Stop > ASpan.Start;
end;

class function TAtlasExpressionType.Handles(const AFileName: string): Boolean;
begin
  Result := TAtlasSourceFiles.IsPascal(AFileName);
end;

end.
