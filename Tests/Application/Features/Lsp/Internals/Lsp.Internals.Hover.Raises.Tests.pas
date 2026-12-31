unit Lsp.Internals.Hover.Raises.Tests;

// Darstellung von „Kann auslösen“ im Hover (#2598): Weg, Fundstelle, Grenzen, Markdown und atlas.raises.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Semantics.RaisedExceptions;

type
  [TestFixture]
  THoverRaisesTests = class
  public
    [Test]
    procedure MarkdownShowsPathPlaceAndLimits;
    [Test]
    procedure MarkdownCutsLongLists;
    [Test]
    procedure JsonCarriesItemsAndLimits;
    [Test]
    procedure EmptyGivesNothing;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.Localization.Texts,
  Atlas.Tests.RaisedSamples,
  Lsp.Internals.Hover.Raises;

procedure THoverRaisesTests.MarkdownShowsPathPlaceAndLimits;
var
  mLanguage: TTextLanguage;
  mText: string;
begin
  mLanguage := TAtlasLocale.Language;
  TAtlasLocale.Use(TTextLanguage.English);
  try
    mText := THoverRaises.ToMarkdown(TRaisedSamples.Load);
  finally
    TAtlasLocale.Use(mLanguage);
  end;
  Assert.AreEqual('**Can raise (up to depth 3)**'#10 +
    '- `EFOpenError` · TFileStream.Create ← ReadText ← Load (RTL)'#10 +
    '- `EAtlasConfig` · Parser.pas:412'#10#10 +
    '*incomplete: 2 virtual calls not followed*', mText);
end;

procedure THoverRaisesTests.MarkdownCutsLongLists;
var
  mRaises: TRaisedExceptions;
  mIndex: Integer;
  mLanguage: TTextLanguage;
  mText: string;
begin
  mRaises := Default(TRaisedExceptions);
  mRaises.Target := 'Run';
  mRaises.Depth := 1;
  for mIndex := 1 to THoverRaises.cMarkdownLines + 3 do
  begin
    mRaises.Items := mRaises.Items + [TRaisedSamples.Item('E' + IntToStr(mIndex), TRaiseOrigin.Statement, nil, '', -1)];
  end;
  mLanguage := TAtlasLocale.Language;
  TAtlasLocale.Use(TTextLanguage.English);
  try
    mText := THoverRaises.ToMarkdown(mRaises);
  finally
    TAtlasLocale.Use(mLanguage);
  end;
  Assert.IsTrue(mText.EndsWith('- and 3 more'), mText);
  Assert.IsFalse(mText.Contains('`E13`'));
  Assert.IsTrue(mText.Contains('- `E12`'#10));
end;

procedure THoverRaisesTests.JsonCarriesItemsAndLimits;
var
  mJson: TJSONObject;
  mItem: TJSONObject;
begin
  mJson := THoverRaises.ToJson(TRaisedSamples.Load);
  try
    Assert.AreEqual(3, mJson.GetValue<Integer>('depth'));
    Assert.AreEqual(2, mJson.GetValue<Integer>('virtualCalls'));
    Assert.IsNull(mJson.FindValue('methodPointers'));
    mItem := mJson.GetValue<TJSONArray>('items').Items[0] as TJSONObject;
    Assert.AreEqual('EFOpenError', mItem.GetValue<string>('class'));
    Assert.AreEqual('library', mItem.GetValue<string>('origin'));
    Assert.AreEqual(2, Integer(mItem.GetValue<TJSONArray>('path').Count));
    Assert.AreEqual(20, mItem.GetValue<Integer>('line'));
    mItem := mJson.GetValue<TJSONArray>('items').Items[1] as TJSONObject;
    Assert.AreEqual('raise', mItem.GetValue<string>('origin'));
    Assert.IsNull(mItem.FindValue('path'));
  finally
    mJson.Free;
  end;
end;

procedure THoverRaisesTests.EmptyGivesNothing;
var
  mRaises: TRaisedExceptions;
begin
  mRaises := Default(TRaisedExceptions);
  Assert.AreEqual('', THoverRaises.ToMarkdown(mRaises));
  Assert.IsNull(THoverRaises.ToJson(mRaises));
end;

end.
