unit Atlas.IDE.Editor.Signature.Hosting.FormatText.Tests;

// Tests der Zeile der Platzhalter im Parameter-Hint (#451) in beiden Sprachen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasSignatureFormatTextTests = class
  public
    [Test]
    procedure Lines;
    [Test]
    procedure KindMapsTypeLetters;
    [Test]
    procedure WidthPrecisionUnusedAndInvalidLines;
    [Test]
    procedure ConflictNamesLiteralKind;
  end;

implementation

uses
  Atlas.IDE.Editor.Signature.Contract,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Editor.Signature.Hosting.FormatText;

procedure TAtlasSignatureFormatTextTests.Lines;
var
  mSaved: TAtlasLanguage;
  mLine: TAtlasFormatLine;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    // Akzeptanz #451: Platzhalter 2 als ganzzahlig.
    mLine := Default(TAtlasFormatLine);
    mLine.Kind := TAtlasFormatLineKind.Placeholder;
    mLine.Placeholder := 1;
    mLine.Count := 2;
    mLine.TypeChar := 'd';
    Assert.AreEqual('Platzhalter 2 von 2 erwartet ganzzahlig', TAtlasSignatureFormatText.Line(mLine));
    mLine.Kind := TAtlasFormatLineKind.Problem;
    mLine.Problem := TAtlasFormatProblem.TooManyArguments;
    mLine.Argument := 2;
    Assert.AreEqual('Mehr Argumente als Platzhalter: Argument 3 wird nicht ausgegeben.',
      TAtlasSignatureFormatText.Line(mLine));
    mLine.Problem := TAtlasFormatProblem.TypeConflict;
    mLine.Argument := 1;
    mLine.PlaceholderText := '%d';
    mLine.ProblemKind := 'string';
    Assert.AreEqual('Platzhalter 2 (%d) erwartet ganzzahlig, Argument 2 ist ein String: EConvertError zur Laufzeit.',
      TAtlasSignatureFormatText.Line(mLine));
    TAtlasStrings.Language := TAtlasLanguage.English;
    mLine.Kind := TAtlasFormatLineKind.Placeholder;
    mLine.TypeChar := 's';
    Assert.AreEqual('Placeholder 2 of 2 expects string', TAtlasSignatureFormatText.Line(mLine));
    Assert.AreEqual('', TAtlasSignatureFormatText.Line(Default(TAtlasFormatLine)));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasSignatureFormatTextTests.KindMapsTypeLetters;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual(TAtlasStrings.Text(TAtlasTextId.FormatKindInteger), TAtlasSignatureFormatText.Kind('d'));
    Assert.AreEqual(TAtlasStrings.Text(TAtlasTextId.FormatKindInteger), TAtlasSignatureFormatText.Kind('?'),
      'Unbekanntes gilt als ganzzahlig');
    Assert.AreEqual(TAtlasStrings.Text(TAtlasTextId.FormatKindUnsigned), TAtlasSignatureFormatText.Kind('u'));
    Assert.AreEqual(TAtlasStrings.Text(TAtlasTextId.FormatKindHex), TAtlasSignatureFormatText.Kind('x'));
    Assert.AreEqual(TAtlasStrings.Text(TAtlasTextId.FormatKindFloat), TAtlasSignatureFormatText.Kind('e'));
    Assert.AreEqual(TAtlasStrings.Text(TAtlasTextId.FormatKindFloat), TAtlasSignatureFormatText.Kind('f'));
    Assert.AreEqual(TAtlasStrings.Text(TAtlasTextId.FormatKindFloat), TAtlasSignatureFormatText.Kind('g'));
    Assert.AreEqual(TAtlasStrings.Text(TAtlasTextId.FormatKindFloat), TAtlasSignatureFormatText.Kind('n'));
    Assert.AreEqual(TAtlasStrings.Text(TAtlasTextId.FormatKindMoney), TAtlasSignatureFormatText.Kind('m'));
    Assert.AreEqual(TAtlasStrings.Text(TAtlasTextId.FormatKindString), TAtlasSignatureFormatText.Kind('s'));
    Assert.AreEqual(TAtlasStrings.Text(TAtlasTextId.FormatKindPointer), TAtlasSignatureFormatText.Kind('p'));
    Assert.AreNotEqual(TAtlasSignatureFormatText.Kind('x'), TAtlasSignatureFormatText.Kind('u'),
      'Arten unterscheiden sich');
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasSignatureFormatTextTests.WidthPrecisionUnusedAndInvalidLines;
var
  mSaved: TAtlasLanguage;
  mLine: TAtlasFormatLine;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.English;
    mLine := Default(TAtlasFormatLine);
    mLine.Placeholder := 1;
    mLine.Count := 3;
    mLine.PlaceholderText := '*';
    mLine.Kind := TAtlasFormatLineKind.Width;
    Assert.AreEqual(TAtlasStrings.Fmt(TAtlasTextId.FormatWidth, [2, 3, '*']), TAtlasSignatureFormatText.Line(mLine));
    mLine.Kind := TAtlasFormatLineKind.Precision;
    Assert.AreEqual(TAtlasStrings.Fmt(TAtlasTextId.FormatPrecision, [2, 3, '*']),
      TAtlasSignatureFormatText.Line(mLine));
    mLine.Kind := TAtlasFormatLineKind.Unused;
    mLine.Argument := 4;
    Assert.AreEqual(TAtlasStrings.Fmt(TAtlasTextId.FormatUnused, [5, 3]), TAtlasSignatureFormatText.Line(mLine));
    mLine.Kind := TAtlasFormatLineKind.Problem;
    mLine.Problem := TAtlasFormatProblem.Invalid;
    mLine.PlaceholderText := '%q';
    Assert.AreEqual(TAtlasStrings.Fmt(TAtlasTextId.FormatInvalid, ['%q']), TAtlasSignatureFormatText.Line(mLine));
    mLine.Problem := Default(TAtlasFormatProblem);
    mLine.Kind := TAtlasFormatLineKind.Placeholder;
    Assert.AreNotEqual('', TAtlasSignatureFormatText.Line(mLine), 'Platzhalterzeile hat Text');
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasSignatureFormatTextTests.ConflictNamesLiteralKind;
var
  mSaved: TAtlasLanguage;
  mLine: TAtlasFormatLine;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.English;
    mLine := Default(TAtlasFormatLine);
    mLine.Kind := TAtlasFormatLineKind.Problem;
    mLine.Problem := TAtlasFormatProblem.TypeConflict;
    mLine.Placeholder := 0;
    mLine.Argument := 1;
    mLine.TypeChar := 'd';
    mLine.PlaceholderText := '%d';
    mLine.ProblemKind := 'char';
    Assert.AreEqual(TAtlasStrings.Fmt(TAtlasTextId.FormatConflict, [1, '%d', TAtlasSignatureFormatText.Kind('d'), 2,
      TAtlasStrings.Text(TAtlasTextId.FormatLiteralChar)]), TAtlasSignatureFormatText.Line(mLine), 'char');
    mLine.ProblemKind := 'integer';
    Assert.AreEqual(TAtlasStrings.Fmt(TAtlasTextId.FormatConflict, [1, '%d', TAtlasSignatureFormatText.Kind('d'), 2,
      TAtlasStrings.Text(TAtlasTextId.FormatLiteralInteger)]), TAtlasSignatureFormatText.Line(mLine), 'integer');
    mLine.ProblemKind := 'float';
    Assert.AreEqual(TAtlasStrings.Fmt(TAtlasTextId.FormatConflict, [1, '%d', TAtlasSignatureFormatText.Kind('d'), 2,
      TAtlasStrings.Text(TAtlasTextId.FormatLiteralFloat)]), TAtlasSignatureFormatText.Line(mLine), 'float');
    mLine.ProblemKind := 'boolean';
    Assert.AreEqual(TAtlasStrings.Fmt(TAtlasTextId.FormatConflict, [1, '%d', TAtlasSignatureFormatText.Kind('d'), 2,
      TAtlasStrings.Text(TAtlasTextId.FormatLiteralBoolean)]), TAtlasSignatureFormatText.Line(mLine), 'boolean');
    mLine.ProblemKind := 'nil';
    Assert.AreEqual(TAtlasStrings.Fmt(TAtlasTextId.FormatConflict, [1, '%d', TAtlasSignatureFormatText.Kind('d'), 2,
      TAtlasStrings.Text(TAtlasTextId.FormatLiteralOther)]), TAtlasSignatureFormatText.Line(mLine), 'sonst');
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSignatureFormatTextTests);

end.
