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
    procedure HeaderTextNamesUnknownName;
    [Test]
    procedure HeaderTextNamesSenderOnlyAtTop;
    [Test]
    procedure HeaderTextForInaccessibleMembers;
    [Test]
    procedure HeaderTextForTypeGuards;
    [Test]
    procedure HeaderTextForTypeArgument;
    [Test]
    procedure HeaderTextForUsesGroups;
    [Test]
    procedure HeaderTextForMarkedGroups;
    [Test]
    procedure HeaderTextForExpectedType;
    [Test]
    procedure HeaderTextAfterFormIsOtherGroup;
    [Test]
    procedure FooterLeftNamesHiddenEntries;
    [Test]
    procedure FooterLeftNamesTargetOnlyWithCondition;
    [Test]
    procedure CountTextInSetModeCountsChecked;
    [Test]
    procedure CountTextSplitsHitsAndRest;
    [Test]
    procedure CountTextCountsFittingWithoutActions;
    [Test]
    procedure CountTextWithOnlyTyposNamesPattern;
    [Test]
    procedure FooterNamesSetDataSourceAndHiddenKinds;
    [Test]
    procedure TipTextJoinsNameDetailAndTags;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Completion.Contract,
  Atlas.Plugin.Completion.Presentation,
  Atlas.IDE.Editor.Framework.CompletionList.Ranking,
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

function HeaderOf(const AItem: TAtlasCompletionItem): string;
var
  mItems: TAtlasCompletionItems;
begin
  // Gruppenüberschrift über genau einem Eintrag, nicht am Anfang der Liste (kein Sender-Kopf).
  SetLength(mItems, 2);
  mItems[0] := NamedItem('Before');
  mItems[1] := AItem;
  Result := TAtlasCompletionTexts.HeaderText(mItems, TArray<Integer>.Create(0, -1, 1), 1);
end;

function Text(AId: TAtlasCompletionTextId): string;
begin
  Result := TAtlasCompletionStrings.Text(AId);
end;

procedure TAtlasCompletionTextsTests.HeaderTextNamesUnknownName;
var
  mItems: TAtlasCompletionItems;
begin
  mItems := ItemsOf(['TotalCount']);
  mItems[0].Unknown := 'TotalCount';
  Assert.AreEqual(TAtlasCompletionStrings.Fmt(TAtlasCompletionTextId.UnknownHeader, ['TotalCount']),
    TAtlasCompletionTexts.HeaderText(mItems, TArray<Integer>.Create(TAtlasRanking.cUnknownHeader, 0), 0));
end;

procedure TAtlasCompletionTextsTests.HeaderTextNamesSenderOnlyAtTop;
var
  mItems: TAtlasCompletionItems;
begin
  mItems := ItemsOf(['Caption', 'Enabled']);
  mItems[0].Sender := 'TButton';
  mItems[0].SenderOf := 'btnSave, btnLoad';
  mItems[1].Sender := 'TButton';
  Assert.AreEqual(TAtlasCompletionStrings.Fmt(TAtlasCompletionTextId.SenderHeader, ['TButton', 'btnSave, btnLoad']),
    TAtlasCompletionTexts.HeaderText(mItems, TArray<Integer>.Create(-1, 0, -1, 1), 0), 'oben über der Liste');
  Assert.AreEqual(Text(TAtlasCompletionTextId.InheritedPlain),
    TAtlasCompletionTexts.HeaderText(mItems, TArray<Integer>.Create(-1, 0, -1, 1), 2), 'weiter unten nicht');
end;

procedure TAtlasCompletionTextsTests.HeaderTextForInaccessibleMembers;
var
  mItem: TAtlasCompletionItem;
begin
  mItem := NamedItem('FSecret');
  mItem.Inaccessible := 'private';
  mItem.DeclaringClass := 'TVault';
  Assert.AreEqual(Text(TAtlasCompletionTextId.InaccessibleHeader), HeaderOf(mItem));
end;

procedure TAtlasCompletionTextsTests.HeaderTextForTypeGuards;
var
  mItem: TAtlasCompletionItem;
begin
  mItem := NamedItem('GetValue');
  mItem.Narrowed := 'TJSONObject';
  mItem.NarrowedName := 'mLocation';
  mItem.NarrowedLine := 147;
  mItem.DescendantOf := 'TJSONValue';
  Assert.AreEqual(TAtlasCompletionStrings.Fmt(TAtlasCompletionTextId.NarrowedHeader,
    ['mLocation', 'TJSONObject', 147]), HeaderOf(mItem), 'Typprüfung vor Nachfahren');
  mItem.Narrowed := '';
  Assert.AreEqual(TAtlasCompletionStrings.Fmt(TAtlasCompletionTextId.DescendantsHeader, ['TJSONValue']),
    HeaderOf(mItem), 'Nachfahren');
  mItem.ContainsVia := 'Items';
  mItem.ExpectedType := 'TStrings';
  Assert.AreEqual(TAtlasCompletionStrings.Fmt(TAtlasCompletionTextId.ContainsType, ['TStrings']), HeaderOf(mItem),
    'über ein Mitglied gehört der Eintrag nicht zur Typprüfung');
end;

procedure TAtlasCompletionTextsTests.HeaderTextForTypeArgument;
var
  mItem: TAtlasCompletionItem;
begin
  mItem := NamedItem('TObject');
  mItem.TypeParam := 'T';
  mItem.Constraint := 'class';
  mItem.ConstraintHint := 'classes only';
  Assert.AreEqual(TAtlasStrings.TypeArgHeading('T', 'class', 'classes only'), HeaderOf(mItem));
end;

procedure TAtlasCompletionTextsTests.HeaderTextForUsesGroups;
var
  mItem: TAtlasCompletionItem;
begin
  mItem := NamedItem('System.SysUtils');
  mItem.UsesGroup := 'project';
  Assert.AreEqual(Text(TAtlasCompletionTextId.UsesGroupProject), HeaderOf(mItem), 'Projekt');
  mItem.UsesGroup := 'rtl';
  Assert.AreEqual(Text(TAtlasCompletionTextId.UsesGroupRtl), HeaderOf(mItem), 'RTL');
  mItem.UsesGroup := 'library';
  Assert.AreEqual(Text(TAtlasCompletionTextId.UsesGroupLibrary), HeaderOf(mItem), 'Bibliothek');
  mItem.UsesGroup := 'unknown';
  Assert.AreEqual(Text(TAtlasCompletionTextId.InheritedPlain), HeaderOf(mItem), 'unbekannte Gruppe');
end;

procedure TAtlasCompletionTextsTests.HeaderTextForMarkedGroups;
var
  mItem: TAtlasCompletionItem;
begin
  mItem := NamedItem('btnSave');
  mItem.Form := 'frmMain';
  mItem.Assign := True;
  mItem.SetOf := 'TOptions';
  Assert.AreEqual(TAtlasCompletionStrings.Fmt(TAtlasCompletionTextId.FormHeader, ['frmMain']), HeaderOf(mItem),
    'Formular zuerst');
  mItem.Form := '';
  Assert.AreEqual(TAtlasCompletionStrings.Fmt(TAtlasCompletionTextId.AssignHeader, ['TOptions']), HeaderOf(mItem),
    'alle Felder zuweisen');
  mItem.Assign := False;
  mItem.Batch := True;
  mItem.SetOf := 'IExporter, IFlush';
  Assert.AreEqual(TAtlasCompletionStrings.Fmt(TAtlasCompletionTextId.BatchHeader, ['IExporter, IFlush']),
    HeaderOf(mItem), 'Interface implementieren');
  mItem := NamedItem('EConvertError');
  mItem.ExceptionGroup := 'try';
  Assert.AreEqual(Text(TAtlasCompletionTextId.ExceptionGroupTry), HeaderOf(mItem), 'aus dem try-Block');
  mItem.ExceptionGroup := 'general';
  Assert.AreEqual(Text(TAtlasCompletionTextId.ExceptionGroupGeneral), HeaderOf(mItem), 'allgemein');
end;

procedure TAtlasCompletionTextsTests.HeaderTextForExpectedType;
var
  mItem: TAtlasCompletionItem;
begin
  mItem := NamedItem('akLeft');
  mItem.SetOf := 'TAnchorKind';
  mItem.ExpectedType := 'TAnchors';
  Assert.AreEqual(TAtlasCompletionStrings.Fmt(TAtlasCompletionTextId.SetHeader, ['TAnchors', 'TAnchorKind']),
    HeaderOf(mItem), 'Menge mit Typname');
  mItem.ExpectedType := 'set of TAnchorKind';
  Assert.AreEqual(TAtlasCompletionStrings.Fmt(TAtlasCompletionTextId.SetHeaderPlain, ['TAnchorKind']),
    HeaderOf(mItem), 'Menge ohne Typname');
  mItem := NamedItem('Lines');
  mItem.ExpectedType := 'TStrings';
  mItem.Fits := True;
  Assert.AreEqual(TAtlasCompletionStrings.Fmt(TAtlasCompletionTextId.FitsType, ['TStrings']), HeaderOf(mItem),
    'passt');
  mItem.Fits := False;
  Assert.AreEqual(Text(TAtlasCompletionTextId.OtherGroup), HeaderOf(mItem), 'passt nicht');
  mItem.ExpectedType := '';
  mItem.DeclaringClass := 'TControl';
  Assert.AreEqual(TAtlasCompletionStrings.Fmt(TAtlasCompletionTextId.InheritedFrom, ['TControl']), HeaderOf(mItem),
    'ohne erwarteten Typ die Klasse');
end;

procedure TAtlasCompletionTextsTests.HeaderTextAfterFormIsOtherGroup;
var
  mItems: TAtlasCompletionItems;
  mOrder: TArray<Integer>;
begin
  mItems := ItemsOf(['btnSave', 'Caption']);
  mItems[1].DeclaringClass := 'TForm';
  mOrder := TArray<Integer>.Create(0, -1, 1);
  Assert.AreEqual(TAtlasCompletionStrings.Fmt(TAtlasCompletionTextId.InheritedFrom, ['TForm']),
    TAtlasCompletionTexts.HeaderText(mItems, mOrder, 1), 'ohne Formular davor');
  mItems[0].Form := 'frmMain';
  Assert.AreEqual(Text(TAtlasCompletionTextId.OtherGroup), TAtlasCompletionTexts.HeaderText(mItems, mOrder, 1),
    'nach dem Formular');
  mItems[0].Form := '';
  mItems[0].Narrowed := 'TJSONObject';
  Assert.AreEqual(Text(TAtlasCompletionTextId.OtherGroup), TAtlasCompletionTexts.HeaderText(mItems, mOrder, 1),
    'nach der Typprüfung');
  mItems[0].Narrowed := '';
  mItems[0].DescendantOf := 'TJSONValue';
  Assert.AreEqual(Text(TAtlasCompletionTextId.OtherGroup), TAtlasCompletionTexts.HeaderText(mItems, mOrder, 1),
    'nach den Nachfahren');
  mOrder := TArray<Integer>.Create(-1, -1, 1);
  Assert.AreEqual(TAtlasCompletionStrings.Fmt(TAtlasCompletionTextId.InheritedFrom, ['TForm']),
    TAtlasCompletionTexts.HeaderText(mItems, mOrder, 1), 'Überschrift davor zählt nicht');
  Assert.AreEqual(TAtlasCompletionStrings.Fmt(TAtlasCompletionTextId.InheritedFrom, ['TForm']),
    TAtlasCompletionTexts.HeaderText(mItems, TArray<Integer>.Create(-1, 1), 0), 'ganz oben ohne Vorgänger');
end;

procedure TAtlasCompletionTextsTests.FooterLeftNamesHiddenEntries;
var
  mList: TAtlasCompletionList;
begin
  mList := ListOf(['Create', 'Destroy', 'Free']);
  mList.Items[1].SameNameHidden := TArray<string>.Create('FMX.Types');
  mList.Items[2].SameNameHidden := TArray<string>.Create('fmx.types');
  Assert.AreEqual(TAtlasCompletionStrings.Fmt(TAtlasCompletionTextId.SameNameHiddenFooter, ['FMX.Types']),
    TAtlasCompletionTexts.FooterLeftText(mList), 'eine gleichnamige Variante');
  mList.Items[2].InheritedAbstract := TArray<string>.Create('Execute');
  Assert.AreEqual(TAtlasStrings.InheritedAbstract(TArray<string>.Create('Execute')),
    TAtlasCompletionTexts.FooterLeftText(mList), 'abstrakte Vorfahrmethoden vor gleichnamigen');
  mList.Items[0].UsesHidden := TArray<string>.Create('System.SysUtils');
  Assert.AreEqual(TAtlasStrings.UsesHidden(TArray<string>.Create('System.SysUtils')),
    TAtlasCompletionTexts.FooterLeftText(mList), 'eingebundene Units zuerst');
end;

procedure TAtlasCompletionTextsTests.FooterLeftNamesTargetOnlyWithCondition;
var
  mList: TAtlasCompletionList;
begin
  mList := ListOf(['Win32Only', 'Common']);
  mList.Target := 'Win64';
  Assert.AreEqual(Text(TAtlasCompletionTextId.FooterKeys), TAtlasCompletionTexts.FooterLeftText(mList),
    'Ziel ohne Bedingung: Tasten');
  mList.Items[0].Condition := 'MSWINDOWS';
  mList.Order := TArray<Integer>.Create(-1, 1);
  Assert.AreEqual(Text(TAtlasCompletionTextId.FooterKeys), TAtlasCompletionTexts.FooterLeftText(mList),
    'Bedingung nur an einem nicht gezeigten Eintrag');
  mList.Order := TArray<Integer>.Create(-1, 1, 0);
  Assert.AreEqual(TAtlasCompletionStrings.Fmt(TAtlasCompletionTextId.TargetFooter, ['Win64']),
    TAtlasCompletionTexts.FooterLeftText(mList), 'Ziel mit Bedingung');
  mList.Target := '';
  Assert.AreEqual(Text(TAtlasCompletionTextId.FooterKeys), TAtlasCompletionTexts.FooterLeftText(mList),
    'Bedingung ohne Ziel: Tasten');
end;

procedure TAtlasCompletionTextsTests.CountTextInSetModeCountsChecked;
var
  mList: TAtlasCompletionList;
begin
  mList := ListOf(['akLeft', 'akTop', 'akRight']);
  mList.Items[0].SetOf := 'TAnchorKind';
  mList.Items[1].SetOf := 'TAnchorKind';
  mList.Items[1].Checked := True;
  mList.Items[2].Checked := True;
  mList.Limited := True;
  Assert.AreEqual(TAtlasCompletionStrings.Fmt(TAtlasCompletionTextId.SetChosen, [1]),
    TAtlasCompletionTexts.CountText(mList), 'nur angehakte Werte der Menge, ohne Grenze');
end;

procedure TAtlasCompletionTextsTests.CountTextSplitsHitsAndRest;
var
  mList: TAtlasCompletionList;
begin
  mList := ListOf(['Add', 'AddObject', 'Clear', 'Delete', 'Free']);
  mList.Order := TArray<Integer>.Create(0, TAtlasRanking.cRestHeader, 1, 2, 3, 4);
  mList.RestFrom := 1;
  Assert.AreEqual(TAtlasCompletionStrings.Fmt(TAtlasCompletionTextId.CountHitsRest, [1, 4]),
    TAtlasCompletionTexts.CountText(mList), 'ein Treffer, vier im Rest');
end;

procedure TAtlasCompletionTextsTests.CountTextCountsFittingWithoutActions;
var
  mList: TAtlasCompletionList;
begin
  mList := ListOf(['Lines', 'Items', 'New', 'Caption']);
  mList.Order := TArray<Integer>.Create(-1, 0, 1, 2, -1, 3);
  mList.Items[1].Fits := True;
  mList.Items[2].Fits := True;
  mList.Items[2].IsAction := True;
  Assert.AreEqual(TAtlasCompletionStrings.Fmt(TAtlasCompletionTextId.CountFits, [1, 4]),
    TAtlasCompletionTexts.CountText(mList), 'Aktionen passen nicht, Überschriften zählen nicht');
end;

procedure TAtlasCompletionTextsTests.CountTextWithOnlyTyposNamesPattern;
var
  mList: TAtlasCompletionList;
begin
  mList := ListOf(['Caption']);
  mList.Pattern := 'Captoin';
  mList.Order := TArray<Integer>.Create(TAtlasRanking.cTypoHeader, 0);
  Assert.AreEqual(TAtlasCompletionStrings.Fmt(TAtlasCompletionTextId.NoMatchesFor, ['Captoin']),
    TAtlasCompletionTexts.CountText(mList));
end;

procedure TAtlasCompletionTextsTests.FooterNamesSetDataSourceAndHiddenKinds;
var
  mList: TAtlasCompletionList;
  mFooter: TAtlasCompletionFooter;
begin
  mList := ListOf(['CustomerId', 'Name']);
  mList.Items[1].HiddenKinds := 'records,enums';
  Assert.AreNotEqual('', TAtlasStrings.TypeArgHidden('records,enums'), 'Arten mit Text');
  Assert.AreEqual(TAtlasStrings.TypeArgHidden('records,enums'), TAtlasCompletionTexts.Footer(mList).Left,
    'ausgeblendete Arten');
  mList.Items[1].DataSource := 'qryCustomers';
  Assert.AreEqual(TAtlasCompletionStrings.Fmt(TAtlasCompletionTextId.DataSourceFooter, ['qryCustomers']),
    TAtlasCompletionTexts.Footer(mList).Left, 'Quelle vor ausgeblendeten Arten');
  mList.Items[0].SetOf := 'TFieldKind';
  mList.Items[0].Guard := True;
  mList.Items[1].Guard := True;
  mFooter := TAtlasCompletionTexts.Footer(mList);
  Assert.AreEqual(Text(TAtlasCompletionTextId.SetFooterKeys), mFooter.Left, 'Menge vor allem anderen');
  Assert.AreEqual(TAtlasCompletionStrings.Fmt(TAtlasCompletionTextId.SetChosen, [0]), mFooter.Right,
    'Menge zählt angehakte Werte');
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
