unit Atlas.IDE.Editor.Completion.Internals.XmlDocTags.Tests;

// XMLDoc-Tags in ///-Kommentaren (#435).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasXmlDocTagsTests = class
  public
    [Test]
    procedure RecognizesTagContext;
    [Test]
    procedure OffersParamsOfFollowingMethod;
    [Test]
    procedure SuggestsOnlyBehindOpenedTag;
    [Test]
    procedure SuggestsNothingOutsideText;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Completion.Contract,
  Atlas.IDE.Editor.Completion.Internals.XmlDocTags;

{ TAtlasXmlDocTagsTests }

procedure TAtlasXmlDocTagsTests.RecognizesTagContext;
begin
  Assert.IsTrue(TAtlasXmlDocTags.IsTagContext('  /// <'));
  Assert.IsTrue(TAtlasXmlDocTags.IsTagContext('  /// Text <su'));
  Assert.IsFalse(TAtlasXmlDocTags.IsTagContext('  // <'), 'nur ///');
  Assert.IsFalse(TAtlasXmlDocTags.IsTagContext('  /// Text'));
  Assert.IsFalse(TAtlasXmlDocTags.IsTagContext('  if A < B'));
end;

procedure TAtlasXmlDocTagsTests.OffersParamsOfFollowingMethod;
const
  cText = 'type'#13#10 +
    '  TFoo = class'#13#10 +
    '    /// <'#13#10 +
    '    /// weiter'#13#10 +
    '    function CalcDiscount(const Customer: TCustomer;'#13#10 +
    '      Rate, Extra: Double): Currency;'#13#10 +
    '  end;';
var
  mDeclaration, mNames: string;
  mItem: TAtlasCompletionItem;
begin
  mDeclaration := TAtlasXmlDocTags.FollowingDeclaration(cText, 2);
  Assert.AreEqual('function CalcDiscount(const Customer: TCustomer; Rate, Extra: Double): Currency;', mDeclaration);
  Assert.AreEqual('Customer,Rate,Extra', String.Join(',', TAtlasXmlDocTags.ParamNames(mDeclaration)));
  mNames := '';
  for mItem in TAtlasXmlDocTags.TagItems(mDeclaration) do
  begin
    mNames := mNames + mItem.Name + '|';
  end;
  Assert.IsTrue(mNames.StartsWith('summary|param name="Customer"|param name="Rate"|param name="Extra"|returns|'),
    mNames);
  Assert.AreEqual('summary>$0</summary>', TAtlasXmlDocTags.TagItems(mDeclaration)[0].InsertText);
  // Prozedur: kein returns.
  Assert.AreNotEqual('returns', String.Join('|', [TAtlasXmlDocTags.TagItems('procedure Add(A: Integer);')[2].Name]));
end;

procedure TAtlasXmlDocTagsTests.SuggestsOnlyBehindOpenedTag;
const
  cText = '/// <su'#13#10'procedure Add(Value: Integer);';
var
  mItems: TAtlasCompletionItems;
begin
  mItems := TAtlasXmlDocTags.Suggest(cText, 0, 7);
  Assert.IsTrue(Length(mItems) > 2);
  Assert.AreEqual('summary', mItems[0].Name);
  Assert.AreEqual('param name="Value"', mItems[1].Name, 'aus der folgenden Deklaration');
  Assert.AreEqual(0, Integer(Length(TAtlasXmlDocTags.Suggest(cText, 0, 4))), 'Cursor vor dem Tag');
  Assert.AreEqual(0, Integer(Length(TAtlasXmlDocTags.Suggest(cText, 1, 5))), 'kein Kommentar');
end;

procedure TAtlasXmlDocTagsTests.SuggestsNothingOutsideText;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasXmlDocTags.Suggest('/// <', -1, 5))));
  Assert.AreEqual(0, Integer(Length(TAtlasXmlDocTags.Suggest('/// <', 1, 5))));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasXmlDocTagsTests);

end.
