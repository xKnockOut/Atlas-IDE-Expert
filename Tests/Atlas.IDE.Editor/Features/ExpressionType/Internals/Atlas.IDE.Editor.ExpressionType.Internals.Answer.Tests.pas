unit Atlas.IDE.Editor.ExpressionType.Internals.Answer.Tests;

// Typ des markierten Ausdrucks (#689), Kern im Plugin: Argumente, Lesen der
// Antwort, Zeilen des Tooltips, Erweitern bei erneutem Drücken und der Teil
// einer Zeile für die Hervorhebung.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Editor.ExpressionType.Contract,
  Atlas.IDE.Editor.ExpressionType.Internals.Answer;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasExpressionTypeTests = class
  private
    function Texts: TAtlasExpressionTypeTexts;
  public
    [Test]
    procedure ArgumentsCarryRangeAndSwitches;
    [Test]
    procedure ReadsFullAnswer;
    [Test]
    procedure ReadsErrorAndRejectsForeignAnswers;
    [Test]
    procedure RowsForTypeValueConversionsAndOverload;
    [Test]
    procedure RowsForErrors;
    [Test]
    procedure ExpandsOnlyOnUnchangedState;
    [Test]
    procedure SpanCoversExpressionLines;
    [Test]
    procedure HandlesPascalSources;
    [Test]
    procedure NotationsDecimalHexBinary;
    [Test]
    procedure NotationsTwoComplementByTypeWidth;
    [Test]
    procedure ReadsValueText;
    [Test]
    procedure RowsWithRadixAndActions;
    [Test]
    procedure RowsForValueTextWithoutRadix;
    [Test]
    procedure CommentAvoidsClosingBrace;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Plugin.Lsp.TextChanges;

const
  cAnswer =
    '{"range": {"start": {"line": 11, "character": 11}, "end": {"line": 11, "character": 24}},' +
    ' "expression": "Price * Count", "type": "TPreis", "base": "Currency",' +
    ' "location": {"file": "C:\\P\\Preise.pas", "line": 3, "character": 2},' +
    ' "conversions": [{"expression": "Count", "from": "Integer", "to": "Currency", "kind": "widen"},' +
    ' {"expression": "V", "from": "Variant", "to": "string", "kind": "convert"}],' +
    ' "overload": "function Max(A, B: Double): Double;", "value": 48}';

function Parse(const AJson: string): TAtlasExpressionTypeInfo;
var
  mValue: TJSONValue;
begin
  mValue := TJSONObject.ParseJSONValue(AJson);
  try
    Assert.IsTrue(TAtlasExpressionType.Read(mValue, Result), AJson);
  finally
    mValue.Free;
  end;
end;

function RowsText(const ARows: TArray<TAtlasExpressionTypeRow>): string;
var
  mRow: TAtlasExpressionTypeRow;
begin
  Result := '';
  for mRow in ARows do
  begin
    Result := Result + mRow.Text + '|';
  end;
end;

/// <summary>Zeilen wie im Tooltip: Join hängt mit „ · “ an, sonst neue Zeile „|“.</summary>
function LinesText(const ARows: TArray<TAtlasExpressionTypeRow>): string;
var
  mRow: TAtlasExpressionTypeRow;
begin
  Result := '';
  for mRow in ARows do
  begin
    if mRow.Join then
    begin
      Result := Result + ' · ' + mRow.Text;
    end
    else
    begin
      Result := Result + '|' + mRow.Text;
    end;
  end;
end;

function IntegerInfo(AValue: Int64; const ATypeName: string): TAtlasExpressionTypeInfo;
begin
  Result := Default(TAtlasExpressionTypeInfo);
  Result.Expression := 'A';
  Result.TypeName := ATypeName;
  Result.HasValue := True;
  Result.Value := AValue;
end;

{ TAtlasExpressionTypeTests }

function TAtlasExpressionTypeTests.Texts: TAtlasExpressionTypeTexts;
begin
  Result := Default(TAtlasExpressionTypeTexts);
  Result.Value := '= %s';
  Result.Widen := '%s: %s widen %s';
  Result.Convert := '%s: %s convert %s';
  Result.Overload := 'overload %s';
  Result.NoExpression := 'no expression';
  Result.UnknownName := 'unknown name %s';
  Result.OperatorMismatch := '%s: %s and %s';
  Result.OperatorUnary := '%s: %s';
  Result.NoResult := 'no result %s';
  Result.Unknown := 'unknown %s';
  Result.Expand := 'again';
end;

procedure TAtlasExpressionTypeTests.ArgumentsCarryRangeAndSwitches;
var
  mValue: TJSONValue;
  mList: TJSONArray;
  mOptions: TJSONObject;
begin
  mValue := TJSONObject.ParseJSONValue(TAtlasExpressionType.Arguments('file:///C:/P/A.pas',
    TLspRange.Create(4, 2, 4, 9), True, False, True));
  try
    Assert.IsTrue(mValue is TJSONArray);
    mList := TJSONArray(mValue);
    Assert.AreEqual(3, Integer(mList.Count));
    Assert.AreEqual('file:///C:/P/A.pas', mList.Items[0].Value);
    Assert.AreEqual('9', ((mList.Items[1] as TJSONObject).GetValue('end') as TJSONObject).GetValue('character').Value);
    mOptions := mList.Items[2] as TJSONObject;
    Assert.AreEqual('true', mOptions.GetValue('expand').ToJSON);
    Assert.AreEqual('false', mOptions.GetValue('conversions').ToJSON);
    Assert.AreEqual('true', mOptions.GetValue('constValue').ToJSON);
  finally
    mValue.Free;
  end;
end;

procedure TAtlasExpressionTypeTests.ReadsFullAnswer;
var
  mInfo: TAtlasExpressionTypeInfo;
begin
  mInfo := Parse(cAnswer);
  Assert.AreEqual(11, mInfo.Range.StartPos.Line);
  Assert.AreEqual(24, mInfo.Range.EndPos.Character);
  Assert.AreEqual('Price * Count', mInfo.Expression);
  Assert.AreEqual('TPreis', mInfo.TypeName);
  Assert.AreEqual('Currency', mInfo.BaseName);
  Assert.IsTrue(mInfo.HasLocation);
  Assert.AreEqual('C:\P\Preise.pas', mInfo.FileName);
  Assert.AreEqual(3, mInfo.Line);
  Assert.AreEqual(2, mInfo.Character);
  Assert.AreEqual(2, Integer(Length(mInfo.Conversions)));
  Assert.IsFalse(mInfo.Conversions[0].Convert);
  Assert.IsTrue(mInfo.Conversions[1].Convert);
  Assert.AreEqual('Variant', mInfo.Conversions[1].FromType);
  Assert.AreEqual('function Max(A, B: Double): Double;', mInfo.Overload);
  Assert.IsTrue(mInfo.HasValue);
  Assert.AreEqual(Int64(48), mInfo.Value);
  Assert.AreEqual('', mInfo.Error);
end;

procedure TAtlasExpressionTypeTests.ReadsErrorAndRejectsForeignAnswers;
var
  mInfo: TAtlasExpressionTypeInfo;
  mValue: TJSONValue;
begin
  mInfo := Parse('{"expression": "Count + Nichts", "type": "", "base": "", "conversions": [],' +
    ' "overload": "", "error": {"kind": "unknownName", "detail": "Nichts"}}');
  Assert.AreEqual('unknownName', mInfo.Error);
  Assert.AreEqual('Nichts', mInfo.ErrorDetail);
  Assert.IsFalse(mInfo.HasValue);
  Assert.IsFalse(mInfo.HasLocation);
  // Weder Typ noch Fehler bzw. kein Objekt: nicht verwertbar.
  mValue := TJSONObject.ParseJSONValue('{"expression": "X"}');
  try
    Assert.IsFalse(TAtlasExpressionType.Read(mValue, mInfo));
    Assert.IsFalse(mInfo.Usable);
  finally
    mValue.Free;
  end;
  mValue := TJSONObject.ParseJSONValue('[1]');
  try
    Assert.IsFalse(TAtlasExpressionType.Read(mValue, mInfo));
  finally
    mValue.Free;
  end;
  Assert.IsFalse(TAtlasExpressionType.Read(nil, mInfo));
end;

procedure TAtlasExpressionTypeTests.RowsForTypeValueConversionsAndOverload;
var
  mRows: TArray<TAtlasExpressionTypeRow>;
  mInfo: TAtlasExpressionTypeInfo;
  mPlain: TAtlasExpressionTypeTexts;
begin
  mRows := TAtlasExpressionType.Rows(Parse(cAnswer), Texts, False);
  Assert.AreEqual('Price * Count|TPreis = Currency|= 48|Count: Integer widen Currency|V: Variant convert string|' +
    'overload function Max(A, B: Double): Double;|again|', RowsText(mRows));
  Assert.AreEqual<TAtlasExpressionTypeRowKind>(TAtlasExpressionTypeRowKind.TypeName, mRows[1].Kind);
  Assert.IsTrue(mRows[1].Link, 'mit Fundort anklickbar');
  Assert.IsFalse(mRows[0].Link);
  Assert.AreEqual<TAtlasExpressionTypeRowKind>(TAtlasExpressionTypeRowKind.Hint, mRows[High(mRows)].Kind);
  // Ohne Fundort, ohne Alias und ohne Erweitern-Text.
  mInfo := Default(TAtlasExpressionTypeInfo);
  mInfo.Expression := 'I';
  mInfo.TypeName := 'Integer';
  mInfo.BaseName := 'Integer';
  mPlain := Texts;
  mPlain.Expand := '';
  mRows := TAtlasExpressionType.Rows(mInfo, mPlain, False);
  Assert.AreEqual('I|Integer|', RowsText(mRows));
  Assert.IsFalse(mRows[1].Link);
end;

procedure TAtlasExpressionTypeTests.RowsForErrors;
var
  mInfo: TAtlasExpressionTypeInfo;
begin
  mInfo := Default(TAtlasExpressionTypeInfo);
  mInfo.Expression := 'Count + Nichts';
  mInfo.Error := 'unknownName';
  mInfo.ErrorDetail := 'Nichts';
  Assert.AreEqual('Count + Nichts|unknown name Nichts|again|', RowsText(TAtlasExpressionType.Rows(mInfo, Texts, False)));
  mInfo.Error := 'operator';
  mInfo.ErrorDetail := '-|string|Integer';
  Assert.AreEqual('Count + Nichts|-: string and Integer|again|', RowsText(TAtlasExpressionType.Rows(mInfo, Texts, False)));
  mInfo.ErrorDetail := 'not||Double';
  Assert.AreEqual('Count + Nichts|not: Double|again|', RowsText(TAtlasExpressionType.Rows(mInfo, Texts, False)));
  mInfo.ErrorDetail := '';
  Assert.AreEqual('Count + Nichts|unknown Count + Nichts|again|', RowsText(TAtlasExpressionType.Rows(mInfo, Texts, False)),
    'ohne Detail der Ausdruck');
  mInfo.Error := 'noResult';
  mInfo.ErrorDetail := 'Free';
  Assert.AreEqual('Count + Nichts|no result Free|again|', RowsText(TAtlasExpressionType.Rows(mInfo, Texts, False)));
  mInfo.Error := 'somethingNew';
  Assert.AreEqual('Count + Nichts|unknown Free|again|', RowsText(TAtlasExpressionType.Rows(mInfo, Texts, False)));
  mInfo := Default(TAtlasExpressionTypeInfo);
  mInfo.Error := 'noExpression';
  Assert.AreEqual('no expression|', RowsText(TAtlasExpressionType.Rows(mInfo, Texts, False)), 'ohne Erweitern-Zeile');
end;

procedure TAtlasExpressionTypeTests.ExpandsOnlyOnUnchangedState;
var
  mShown: TAtlasExpressionTypeShown;
  mRange: TLspRange;
  mExpand: Boolean;
  mInfo: TAtlasExpressionTypeInfo;
begin
  mShown := Default(TAtlasExpressionTypeShown);
  mShown.Active := True;
  mShown.FileName := 'C:\P\A.pas';
  mShown.Text := 'Text';
  mShown.Selection := TLspRange.Create(4, 6, 4, 6);
  mShown.Range := TLspRange.Create(4, 5, 4, 10);
  TAtlasExpressionType.NextRequest(mShown, 'c:\p\a.pas', 'Text', TLspRange.Create(4, 6, 4, 6), mRange, mExpand);
  Assert.IsTrue(mExpand);
  Assert.IsTrue(mRange.Same(mShown.Range), 'vom gezeigten Ausdruck aus');
  // Schreibmarke bewegt, Text geändert, andere Datei, Tooltip zu: von vorn.
  TAtlasExpressionType.NextRequest(mShown, 'C:\P\A.pas', 'Text', TLspRange.Create(4, 7, 4, 7), mRange, mExpand);
  Assert.IsFalse(mExpand);
  Assert.AreEqual(7, mRange.StartPos.Character);
  TAtlasExpressionType.NextRequest(mShown, 'C:\P\A.pas', 'Text!', TLspRange.Create(4, 6, 4, 6), mRange, mExpand);
  Assert.IsFalse(mExpand);
  TAtlasExpressionType.NextRequest(mShown, 'C:\P\B.pas', 'Text', TLspRange.Create(4, 6, 4, 6), mRange, mExpand);
  Assert.IsFalse(mExpand);
  mShown.Active := False;
  TAtlasExpressionType.NextRequest(mShown, 'C:\P\A.pas', 'Text', TLspRange.Create(4, 6, 4, 6), mRange, mExpand);
  Assert.IsFalse(mExpand);
  // Kein größerer Ausdruck beim Erweitern: Tooltip bleibt; ohne Erweitern wird der Fehler gezeigt.
  mInfo := Default(TAtlasExpressionTypeInfo);
  mInfo.Error := 'noExpression';
  Assert.IsTrue(TAtlasExpressionType.KeepShown(True, mInfo));
  Assert.IsFalse(TAtlasExpressionType.KeepShown(False, mInfo));
  mInfo.Error := 'unknownName';
  Assert.IsFalse(TAtlasExpressionType.KeepShown(True, mInfo));
end;

procedure TAtlasExpressionTypeTests.SpanCoversExpressionLines;
var
  mSpan: TAtlasExpressionTypeSpan;
  mRange: TLspRange;
begin
  mRange := TLspRange.Create(2, 4, 4, 3);
  Assert.IsFalse(TAtlasExpressionType.SpanOnLine(mRange, 1, 20, mSpan));
  Assert.IsTrue(TAtlasExpressionType.SpanOnLine(mRange, 2, 20, mSpan));
  Assert.AreEqual(4, mSpan.Start);
  Assert.AreEqual(20, mSpan.Stop);
  Assert.IsTrue(TAtlasExpressionType.SpanOnLine(mRange, 3, 12, mSpan));
  Assert.AreEqual(0, mSpan.Start);
  Assert.AreEqual(12, mSpan.Stop);
  Assert.IsTrue(TAtlasExpressionType.SpanOnLine(mRange, 4, 12, mSpan));
  Assert.AreEqual(3, mSpan.Stop);
  Assert.IsFalse(TAtlasExpressionType.SpanOnLine(mRange, 5, 12, mSpan));
  // Leerer Bereich (Cursor) und Zeile kürzer als der Anfang.
  Assert.IsFalse(TAtlasExpressionType.SpanOnLine(TLspRange.Create(2, 4, 2, 4), 2, 20, mSpan));
  Assert.IsFalse(TAtlasExpressionType.SpanOnLine(TLspRange.Create(2, 30, 2, 34), 2, 20, mSpan));
end;

procedure TAtlasExpressionTypeTests.HandlesPascalSources;
begin
  Assert.IsTrue(TAtlasExpressionType.Handles('Main.pas'));
  Assert.IsTrue(TAtlasExpressionType.Handles('defines.INC'));
  Assert.IsFalse(TAtlasExpressionType.Handles('Main.dfm'));
end;

procedure TAtlasExpressionTypeTests.NotationsDecimalHexBinary;
var
  mNotations: TArray<string>;
begin
  mNotations := TAtlasExpressionType.Notations(69, 'Integer');
  Assert.AreEqual(3, Integer(Length(mNotations)));
  Assert.AreEqual('69', mNotations[0]);
  Assert.AreEqual('$45', mNotations[1]);
  Assert.AreEqual('%0100_0101', mNotations[2]);
  mNotations := TAtlasExpressionType.Notations(0, 'Integer');
  Assert.AreEqual('$00', mNotations[1]);
  Assert.AreEqual('%0000_0000', mNotations[2]);
  mNotations := TAtlasExpressionType.Notations(4096, 'Word');
  Assert.AreEqual('$1000', mNotations[1]);
  Assert.AreEqual('%0001_0000_0000_0000', mNotations[2]);
  // Mehr als 32 Binärstellen: die unteren 32 mit „…“.
  mNotations := TAtlasExpressionType.Notations(Int64($123456789A), 'Int64');
  Assert.AreEqual('$123456789A', mNotations[1]);
  Assert.AreEqual('%…0011_0100_0101_0110_0111_1000_1001_1010', mNotations[2]);
end;

procedure TAtlasExpressionTypeTests.NotationsTwoComplementByTypeWidth;
begin
  Assert.AreEqual('$FFFFFFFF', TAtlasExpressionType.Notations(-1, 'Integer')[1]);
  Assert.AreEqual('%1111_1111_1111_1111_1111_1111_1111_1111', TAtlasExpressionType.Notations(-1, 'Integer')[2]);
  Assert.AreEqual('$FF', TAtlasExpressionType.Notations(-1, 'ShortInt')[1]);
  Assert.AreEqual('$FFFE', TAtlasExpressionType.Notations(-2, 'SmallInt')[1]);
  Assert.AreEqual('$FFFFFFFFFFFFFFFF', TAtlasExpressionType.Notations(-1, 'Int64')[1]);
  Assert.AreEqual('%…1111_1111_1111_1111_1111_1111_1111_1111', TAtlasExpressionType.Notations(-1, 'Int64')[2]);
  Assert.AreEqual('-1', TAtlasExpressionType.Notations(-1, 'Int64')[0]);
  // Unbekannter Typ: nach dem Wert.
  Assert.AreEqual(32, TAtlasExpressionType.TypeBits('TFlags', -5));
  Assert.AreEqual(64, TAtlasExpressionType.TypeBits('TFlags', -5000000000));
  Assert.AreEqual(8, TAtlasExpressionType.TypeBits('byte', 1), 'Groß-/Kleinschreibung egal');
end;

procedure TAtlasExpressionTypeTests.ReadsValueText;
var
  mInfo: TAtlasExpressionTypeInfo;
begin
  mInfo := Parse('{"expression": "cPrefix + ''x''", "type": "string", "valueText": "''abx''"}');
  Assert.IsFalse(mInfo.HasValue);
  Assert.AreEqual('''abx''', mInfo.ValueText);
  Assert.IsTrue(mInfo.HasAnyValue);
  Assert.IsFalse(Parse('{"expression": "A", "type": "Integer"}').HasAnyValue);
end;

procedure TAtlasExpressionTypeTests.RowsWithRadixAndActions;
var
  mTexts: TAtlasExpressionTypeTexts;
  mRows: TArray<TAtlasExpressionTypeRow>;
begin
  mTexts := Texts;
  mTexts.Expand := '';
  mTexts.InsertValue := 'insert';
  mTexts.AppendComment := 'comment';
  mRows := TAtlasExpressionType.Rows(IntegerInfo(69, 'Integer'), mTexts, True);
  Assert.AreEqual('|A|Integer|= 69 · $45 · %0100_0101|insert · comment', LinesText(mRows));
  Assert.AreEqual<TAtlasExpressionTypeAction>(TAtlasExpressionTypeAction.Copy, mRows[2].Action);
  Assert.AreEqual('69', mRows[2].Payload);
  Assert.AreEqual('$45', mRows[3].Payload);
  Assert.IsTrue(mRows[4].Clickable);
  Assert.AreEqual<TAtlasExpressionTypeAction>(TAtlasExpressionTypeAction.Insert, mRows[5].Action);
  Assert.AreEqual('69', mRows[5].Payload);
  Assert.AreEqual<TAtlasExpressionTypeAction>(TAtlasExpressionTypeAction.Comment, mRows[6].Action);
  Assert.AreEqual('{ = 69 }', mRows[6].Payload);
  Assert.IsFalse(mRows[1].Clickable, 'Typ ohne Fundort');
  // Ohne Radix nur dezimal; ohne Aktionstexte keine Aktionszeile.
  Assert.AreEqual('|A|Integer|= 69|again', LinesText(TAtlasExpressionType.Rows(IntegerInfo(69, 'Integer'), Texts,
    False)));
end;

procedure TAtlasExpressionTypeTests.RowsForValueTextWithoutRadix;
var
  mTexts: TAtlasExpressionTypeTexts;
  mInfo: TAtlasExpressionTypeInfo;
begin
  mTexts := Texts;
  mTexts.Expand := '';
  mTexts.InsertValue := 'insert';
  mInfo := Default(TAtlasExpressionTypeInfo);
  mInfo.Expression := 'cTimeout / 1000';
  mInfo.TypeName := 'Extended';
  mInfo.ValueText := '1.5';
  // Radix gilt nur für Ganzzahlen.
  Assert.AreEqual('|cTimeout / 1000|Extended|= 1.5|insert', LinesText(TAtlasExpressionType.Rows(mInfo, mTexts,
    True)));
end;

procedure TAtlasExpressionTypeTests.CommentAvoidsClosingBrace;
begin
  Assert.AreEqual('{ = 69 }', TAtlasExpressionType.ValueComment('69'));
  Assert.AreEqual('(* = ''a}'' *)', TAtlasExpressionType.ValueComment('''a}'''));
  // Beide Endezeichen im Wert (#4609): Der Kommentar endet erst hinter dem Wert.
  Assert.AreEqual('(* = ''a}* )b'' *)', TAtlasExpressionType.ValueComment('''a}*)b'''));
  Assert.AreEqual('{ = ''*)'' }', TAtlasExpressionType.ValueComment('''*)'''));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasExpressionTypeTests);

end.
