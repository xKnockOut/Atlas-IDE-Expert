unit Atlas.IDE.Editor.Completion.Hosting.PopupTexts.Tests;

// Texte des Vervollständigungs-Popups (TAtlasCompletionTexts): Art, Marken, Überschriften, Fußzeile, Warnleiste
// (#3140). Die Tests laufen auf Englisch und vergleichen gegen die Texte desselben Features.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasCompletionTextsTests = class
  strict private
    FSaved: TAtlasLanguage;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure KindTextGroupsKinds;
    [Test]
    procedure KindTextIsEmptyForKindsWithoutWord;
    [Test]
    procedure TagTextUsesIdAndFallsBackToText;
    [Test]
    procedure TagTextFillsVariantBranch;
    [Test]
    procedure DetailTextNamesOtherUsesSection;
    [Test]
    procedure SyntaxLeadDistinguishesUnknown;
    [Test]
    procedure SyntaxLineTextCountsFromOne;
    [Test]
    procedure InaccessibleTextIsEmptyWithoutItems;
    [Test]
    procedure InaccessibleTextNamesOneItemFully;
    [Test]
    procedure InaccessibleTextShowsFirstThreeNames;
    [Test]
    procedure HeaderTextForSpecialHeaders;
    [Test]
    procedure HeaderTextAtEndIsPlainInherited;
    [Test]
    procedure CountTextCountsItemsOfOrder;
    [Test]
    procedure CountTextWithoutHitsNamesPattern;
    [Test]
    procedure CountTextMarksLimitedList;
    [Test]
    procedure FooterLeftPrefersNotice;
    [Test]
    procedure FooterOfGuardOfferHasNoCount;
    [Test]
    procedure TipTextJoinsNameDetailAndTags;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Completion.Contract,
  Atlas.Plugin.Completion.Presentation,
  Atlas.Plugin.Completion.Ranking,
  Atlas.IDE.Editor.Completion.Hosting.Texts,
  Atlas.IDE.Editor.Completion.Hosting.PopupTexts;

function NamedItem(const AName: string): TAtlasCompletionItem;
begin
  Result := Default(TAtlasCompletionItem);
  Result.Name := AName;
end;

function ItemsOf(const ANames: array of string): TAtlasCompletionItems;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ANames));
  for mIndex := 0 to High(ANames) do
  begin
    Result[mIndex] := NamedItem(ANames[mIndex]);
  end;
end;

function ListOf(const ANames: array of string): TAtlasCompletionList;
var
  mIndex: Integer;
begin
  Result := Default(TAtlasCompletionList);
  Result.Items := ItemsOf(ANames);
  Result.RestFrom := -1;
  SetLength(Result.Order, Length(ANames));
  for mIndex := 0 to High(ANames) do
  begin
    Result.Order[mIndex] := mIndex;
  end;
end;

procedure CheckKind(AWord: TAtlasTextId; AKind: TAtlasItemKind);
begin
  Assert.AreEqual(TAtlasStrings.Text(AWord), TAtlasCompletionTexts.KindText(AKind), 'Art ' + IntToStr(Ord(AKind)));
end;

procedure CheckTag(AId: TAtlasTagId; AText: TAtlasCompletionTextId);
var
  mTag: TAtlasTag;
begin
  mTag := Default(TAtlasTag);
  mTag.Id := AId;
  Assert.AreEqual(TAtlasCompletionStrings.Text(AText), TAtlasCompletionTexts.TagText(mTag),
    'Marke ' + IntToStr(Ord(AId)));
end;

{ TAtlasCompletionTextsTests }

procedure TAtlasCompletionTextsTests.Setup;
begin
  FSaved := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.English;
end;

procedure TAtlasCompletionTextsTests.TearDown;
begin
  TAtlasStrings.Language := FSaved;
end;

procedure TAtlasCompletionTextsTests.KindTextGroupsKinds;
begin
  CheckKind(TAtlasTextId.KindMethod, TAtlasItemKind.Method);
  CheckKind(TAtlasTextId.KindMethod, TAtlasItemKind.Function_);
  CheckKind(TAtlasTextId.KindMethod, TAtlasItemKind.Procedure_);
  CheckKind(TAtlasTextId.KindConstructor, TAtlasItemKind.Constructor_);
  CheckKind(TAtlasTextId.KindConstructor, TAtlasItemKind.Destructor_);
  CheckKind(TAtlasTextId.KindProperty, TAtlasItemKind.Property_);
  CheckKind(TAtlasTextId.KindProperty, TAtlasItemKind.Event);
  CheckKind(TAtlasTextId.KindField, TAtlasItemKind.Field);
  CheckKind(TAtlasTextId.KindVariable, TAtlasItemKind.Variable);
  CheckKind(TAtlasTextId.KindVariable, TAtlasItemKind.Parameter);
  CheckKind(TAtlasTextId.KindConstant, TAtlasItemKind.Constant);
  CheckKind(TAtlasTextId.KindType, TAtlasItemKind.Type_);
  CheckKind(TAtlasTextId.KindClass, TAtlasItemKind.Class_);
  CheckKind(TAtlasTextId.KindInterface, TAtlasItemKind.Interface_);
  CheckKind(TAtlasTextId.KindRecord, TAtlasItemKind.Record_);
  CheckKind(TAtlasTextId.KindEnum, TAtlasItemKind.Enum);
  CheckKind(TAtlasTextId.KindEnumMember, TAtlasItemKind.EnumMember);
end;

procedure TAtlasCompletionTextsTests.KindTextIsEmptyForKindsWithoutWord;
begin
  Assert.AreEqual('', TAtlasCompletionTexts.KindText(TAtlasItemKind.Unknown), 'unbekannt');
  Assert.AreEqual('', TAtlasCompletionTexts.KindText(TAtlasItemKind.Keyword), 'Schlüsselwort');
  Assert.AreEqual('', TAtlasCompletionTexts.KindText(TAtlasItemKind.Snippet), 'Vorlage');
end;

procedure TAtlasCompletionTextsTests.TagTextUsesIdAndFallsBackToText;
var
  mTag: TAtlasTag;
begin
  CheckTag(TAtlasTagId.Recent, TAtlasCompletionTextId.TagRecent);
  CheckTag(TAtlasTagId.Frequent, TAtlasCompletionTextId.TagFrequent);
  CheckTag(TAtlasTagId.Cycle, TAtlasCompletionTextId.UsesCycleTag);
  CheckTag(TAtlasTagId.SameParams, TAtlasCompletionTextId.InheritedSameTag);
  CheckTag(TAtlasTagId.Overload, TAtlasCompletionTextId.InheritedOverloadTag);
  CheckTag(TAtlasTagId.Active, TAtlasCompletionTextId.SameNameActiveTag);
  mTag := Default(TAtlasTag);
  mTag.Id := TAtlasTagId.Plain;
  mTag.Text := 'eigener Text';
  Assert.AreEqual('eigener Text', TAtlasCompletionTexts.TagText(mTag), 'Marke ohne Id trägt ihren Text');
end;

procedure TAtlasCompletionTextsTests.TagTextFillsVariantBranch;
var
  mTag: TAtlasTag;
begin
  mTag := Default(TAtlasTag);
  mTag.Id := TAtlasTagId.VariantBranch;
  mTag.Arg := '1 › 0';
  Assert.AreEqual(TAtlasCompletionStrings.Fmt(TAtlasCompletionTextId.TagVariantBranch, ['1 › 0']),
    TAtlasCompletionTexts.TagText(mTag));
  Assert.IsTrue(TAtlasCompletionTexts.TagText(mTag).Contains('1 › 0'), 'Zweigmarke steht im Text');
end;

procedure TAtlasCompletionTextsTests.DetailTextNamesOtherUsesSection;
var
  mItem: TAtlasCompletionItem;
begin
  mItem := NamedItem('System.SysUtils');
  mItem.UsesElsewhere := 'interface';
  Assert.AreEqual(TAtlasCompletionStrings.Text(TAtlasCompletionTextId.UsesInInterface),
    TAtlasCompletionTexts.DetailText(mItem), 'interface');
  mItem.UsesElsewhere := 'implementation';
  Assert.AreEqual(TAtlasCompletionStrings.Text(TAtlasCompletionTextId.UsesInImplementation),
    TAtlasCompletionTexts.DetailText(mItem), 'implementation');
  mItem.UsesElsewhere := '';
  Assert.AreEqual(TAtlasItemPresentation.Detail(mItem), TAtlasCompletionTexts.DetailText(mItem), 'sonst die Angabe');
end;

procedure TAtlasCompletionTextsTests.SyntaxLeadDistinguishesUnknown;
begin
  Assert.AreEqual(TAtlasCompletionStrings.Text(TAtlasCompletionTextId.SyntaxUnknown),
    TAtlasCompletionTexts.SyntaxLead(TAtlasSyntaxTrust.Unknown));
  Assert.AreEqual(TAtlasCompletionStrings.Text(TAtlasCompletionTextId.SyntaxLimited),
    TAtlasCompletionTexts.SyntaxLead(TAtlasSyntaxTrust.Limited));
  Assert.AreEqual(TAtlasCompletionStrings.Text(TAtlasCompletionTextId.SyntaxLimited),
    TAtlasCompletionTexts.SyntaxLead(TAtlasSyntaxTrust.Sure));
  Assert.AreNotEqual(TAtlasCompletionTexts.SyntaxLead(TAtlasSyntaxTrust.Unknown),
    TAtlasCompletionTexts.SyntaxLead(TAtlasSyntaxTrust.Limited));
end;

procedure TAtlasCompletionTextsTests.SyntaxLineTextCountsFromOne;
begin
  Assert.AreEqual(TAtlasCompletionStrings.Fmt(TAtlasCompletionTextId.SyntaxLine, [1]),
    TAtlasCompletionTexts.SyntaxLineText(0), 'Zeile 0 heißt 1');
  Assert.AreEqual(TAtlasCompletionStrings.Fmt(TAtlasCompletionTextId.SyntaxLine, [13]),
    TAtlasCompletionTexts.SyntaxLineText(12));
end;

procedure TAtlasCompletionTextsTests.InaccessibleTextIsEmptyWithoutItems;
begin
  Assert.AreEqual('', TAtlasCompletionTexts.InaccessibleText(nil));
end;

procedure TAtlasCompletionTextsTests.InaccessibleTextNamesOneItemFully;
var
  mItems: TAtlasCompletionItems;
begin
  mItems := ItemsOf(['FSecret']);
  mItems[0].Inaccessible := 'private';
  mItems[0].DeclaringClass := 'TVault';
  Assert.AreEqual(TAtlasCompletionStrings.Fmt(TAtlasCompletionTextId.InaccessibleOne,
    ['FSecret', 'private', 'TVault']), TAtlasCompletionTexts.InaccessibleText(mItems));
end;

procedure TAtlasCompletionTextsTests.InaccessibleTextShowsFirstThreeNames;
begin
  Assert.AreEqual(TAtlasCompletionStrings.Fmt(TAtlasCompletionTextId.InaccessibleMany, [2, 'A, B']),
    TAtlasCompletionTexts.InaccessibleText(ItemsOf(['A', 'B'])), 'zwei: beide Namen');
  Assert.AreEqual(TAtlasCompletionStrings.Fmt(TAtlasCompletionTextId.InaccessibleMany, [3, 'A, B, C']),
    TAtlasCompletionTexts.InaccessibleText(ItemsOf(['A', 'B', 'C'])), 'drei: ohne Auslassung');
  Assert.AreEqual(TAtlasCompletionStrings.Fmt(TAtlasCompletionTextId.InaccessibleMany, [5, 'A, B, C …']),
    TAtlasCompletionTexts.InaccessibleText(ItemsOf(['A', 'B', 'C', 'D', 'E'])), 'fünf: drei Namen und Auslassung');
end;

procedure TAtlasCompletionTextsTests.HeaderTextForSpecialHeaders;
var
  mItems: TAtlasCompletionItems;
begin
  mItems := ItemsOf(['A']);
  Assert.AreEqual(TAtlasCompletionStrings.Text(TAtlasCompletionTextId.DidYouMean),
    TAtlasCompletionTexts.HeaderText(mItems, [TAtlasRanking.cTypoHeader, 0], 0), 'Tippfehler');
  Assert.AreEqual(TAtlasCompletionStrings.Text(TAtlasCompletionTextId.CompletionRestHeader),
    TAtlasCompletionTexts.HeaderText(mItems, [TAtlasRanking.cRestHeader, 0], 0), 'Rest');
end;

procedure TAtlasCompletionTextsTests.HeaderTextAtEndIsPlainInherited;
var
  mOrder: TArray<Integer>;
begin
  mOrder := TArray<Integer>.Create(0, -1);
  Assert.AreEqual(TAtlasCompletionStrings.Text(TAtlasCompletionTextId.InheritedPlain),
    TAtlasCompletionTexts.HeaderText(ItemsOf(['A']), mOrder, 1), 'Überschrift ohne folgenden Eintrag');
end;

procedure TAtlasCompletionTextsTests.CountTextCountsItemsOfOrder;
var
  mList: TAtlasCompletionList;
begin
  mList := ListOf(['A', 'B', 'C']);
  mList.Order := TArray<Integer>.Create(0, 2);
  Assert.AreEqual(TAtlasCompletionStrings.Fmt(TAtlasCompletionTextId.CountOf, [2, 3]),
    TAtlasCompletionTexts.CountText(mList), 'gezeigt von gesamt');
end;

procedure TAtlasCompletionTextsTests.CountTextWithoutHitsNamesPattern;
var
  mList: TAtlasCompletionList;
begin
  mList := ListOf(['A']);
  mList.Pattern := 'xyz';
  mList.RestFrom := 0;
  Assert.AreEqual(TAtlasCompletionStrings.Fmt(TAtlasCompletionTextId.NoMatchesFor, ['xyz']),
    TAtlasCompletionTexts.CountText(mList));
end;

procedure TAtlasCompletionTextsTests.CountTextMarksLimitedList;
var
  mList: TAtlasCompletionList;
  mPlain: string;
begin
  mList := ListOf(['A', 'B']);
  mPlain := TAtlasCompletionTexts.CountText(mList);
  mList.Limited := True;
  Assert.AreEqual(TAtlasCompletionStrings.Text(TAtlasCompletionTextId.CompletionLimited) + ' · ' + mPlain,
    TAtlasCompletionTexts.CountText(mList));
end;

procedure TAtlasCompletionTextsTests.FooterLeftPrefersNotice;
var
  mList: TAtlasCompletionList;
begin
  mList := ListOf(['A']);
  mList.Notice := 'Favoriten voll';
  Assert.AreEqual('Favoriten voll', TAtlasCompletionTexts.FooterLeftText(mList), 'Hinweis zuerst');
  mList.Notice := '';
  mList.Inaccessible := ItemsOf(['FSecret']);
  Assert.AreEqual(TAtlasCompletionTexts.InaccessibleText(mList.Inaccessible),
    TAtlasCompletionTexts.FooterLeftText(mList), 'dann nicht sichtbare Treffer');
  mList.Notice := 'Favoriten voll';
  Assert.AreEqual('Favoriten voll', TAtlasCompletionTexts.Footer(mList).Left, 'Footer nimmt denselben Text links');
end;

procedure TAtlasCompletionTextsTests.FooterOfGuardOfferHasNoCount;
var
  mList: TAtlasCompletionList;
  mFooter: TAtlasCompletionFooter;
begin
  mList := ListOf(['try-finally']);
  mList.Items[0].Guard := True;
  mFooter := TAtlasCompletionTexts.Footer(mList);
  Assert.AreEqual(TAtlasCompletionStrings.Text(TAtlasCompletionTextId.GuardFooterKeys), mFooter.Left);
  Assert.AreEqual('', mFooter.Right, 'keine Zählung beim Absichern');
end;

procedure TAtlasCompletionTextsTests.TipTextJoinsNameDetailAndTags;
var
  mItem: TAtlasCompletionItem;
  mTags: TAtlasTags;
  mDetail: string;
begin
  mItem := NamedItem('Add');
  mItem.UsesElsewhere := 'interface';
  mDetail := TAtlasCompletionTexts.DetailText(mItem);
  SetLength(mTags, 2);
  mTags[0] := Default(TAtlasTag);
  mTags[0].Id := TAtlasTagId.Recent;
  mTags[1] := Default(TAtlasTag);
  mTags[1].Text := 'x';
  Assert.AreEqual('Add   ' + mDetail + '   [' + TAtlasCompletionTexts.TagText(mTags[0]) + ']   [x]',
    TAtlasCompletionTexts.TipText(mItem, mTags));
  Assert.AreEqual('Add   ' + mDetail, TAtlasCompletionTexts.TipText(mItem, nil), 'ohne Marken');
  mItem.UsesElsewhere := '';
  Assert.AreEqual('Add', TAtlasCompletionTexts.TipText(mItem, nil), 'ohne Detail und Marken nur der Name');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCompletionTextsTests);

end.
