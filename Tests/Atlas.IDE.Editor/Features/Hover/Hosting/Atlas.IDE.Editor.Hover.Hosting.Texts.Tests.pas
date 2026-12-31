unit Atlas.IDE.Editor.Hover.Hosting.Texts.Tests;

// Texte des Features Hover: jede Id in beiden Sprachen, gleiche Platzhalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasHoverStringsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
    [Test]
    procedure FactTextsCarryTheirOwnId;
    [Test]
    procedure FmtFillsPlaceholders;
    /// <summary>Art des Servers als Wort der Oberfläche; unbekannte Arten bleiben leer.</summary>
    [Test]
    procedure KindCaptionNamesServerKinds;
    /// <summary>Stichproben je Gruppe: Kopf, Probleme, published-Mitglieder und Zusatzabschnitte.</summary>
    [Test]
    procedure CurrentFillsEveryGroup;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Editor.Hover.Hosting.Texts;

{ TAtlasHoverStringsTests }

procedure TAtlasHoverStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasHoverTextId;
  mGerman: string;
  mCount: Integer;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  mCount := 0;
  try
    for mId := Low(TAtlasHoverTextId) to High(TAtlasHoverTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasHoverStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasHoverStrings.Text(mId), Ord(mId));
      Inc(mCount);
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.AreEqual(Ord(High(TAtlasHoverTextId)) + 1, mCount, 'jede Id geprüft');
end;

procedure TAtlasHoverStringsTests.FollowsLanguageOfBase;
var
  mId: TAtlasHoverTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Features.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasHoverTextId) to High(TAtlasHoverTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasHoverStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasHoverStrings.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasHoverStringsTests.FactTextsCarryTheirOwnId;
var
  mFacts: TAtlasHoverFactTexts;
begin
  // Jedes Feld der Faktentexte kommt aus genau seiner Id (Vertauschen zweier Zeilen fiele sonst nicht auf).
  mFacts := TAtlasHoverFactTexts.Current;
  Assert.AreEqual(TAtlasHoverStrings.Text(TAtlasHoverTextId.FactsBindingsFrom), mFacts.BindingsFrom, 'BindingsFrom');
  Assert.AreEqual(TAtlasHoverStrings.Text(TAtlasHoverTextId.FactsWired), mFacts.Wired, 'Wired');
  Assert.AreEqual(TAtlasHoverStrings.Text(TAtlasHoverTextId.FactsNoHandler), mFacts.NoHandler, 'NoHandler');
  Assert.AreEqual(TAtlasHoverStrings.Text(TAtlasHoverTextId.FactsForm), mFacts.Form, 'Form');
  Assert.AreEqual(TAtlasHoverStrings.Text(TAtlasHoverTextId.FactsCode), mFacts.Code, 'Code');
  Assert.AreEqual(TAtlasHoverStrings.Text(TAtlasHoverTextId.FactsCleared), mFacts.Cleared, 'Cleared');
  Assert.AreEqual(TAtlasHoverStrings.Text(TAtlasHoverTextId.FactsMoreEvents), mFacts.MoreEvents, 'MoreEvents');
  Assert.AreEqual(TAtlasHoverStrings.Text(TAtlasHoverTextId.FactsEffects), mFacts.Effects, 'Effects');
  Assert.AreEqual(TAtlasHoverStrings.Text(TAtlasHoverTextId.FactsFirstSite), mFacts.FirstSite, 'FirstSite');
  Assert.AreEqual(TAtlasHoverStrings.Text(TAtlasHoverTextId.FactsRaises), mFacts.Raises, 'Raises');
  Assert.AreEqual(TAtlasHoverStrings.Text(TAtlasHoverTextId.FactsRtl), mFacts.Rtl, 'Rtl');
  Assert.AreEqual(TAtlasHoverStrings.Text(TAtlasHoverTextId.FactsIncomplete), mFacts.Incomplete, 'Incomplete');
  Assert.AreEqual(TAtlasHoverStrings.Text(TAtlasHoverTextId.FactsVirtuals), mFacts.Virtuals, 'Virtuals');
  Assert.AreEqual(TAtlasHoverStrings.Text(TAtlasHoverTextId.FactsPointers), mFacts.Pointers, 'Pointers');
  Assert.AreEqual(TAtlasHoverStrings.Text(TAtlasHoverTextId.FactsLimit), mFacts.Limit, 'Limit');
  Assert.AreEqual(TAtlasHoverStrings.Text(TAtlasHoverTextId.FactsMoreRaises), mFacts.MoreRaises, 'MoreRaises');
  Assert.AreEqual(TAtlasHoverStrings.Text(TAtlasHoverTextId.MembersHeading), mFacts.MembersHeading, 'MembersHeading');
  Assert.AreEqual(TAtlasHoverStrings.Text(TAtlasHoverTextId.MembersMethods), mFacts.MembersMethods, 'MembersMethods');
  Assert.AreEqual(TAtlasHoverStrings.Text(TAtlasHoverTextId.MembersMore), mFacts.MembersMore, 'MembersMore');
  Assert.AreEqual(TAtlasHoverStrings.Text(TAtlasHoverTextId.MembersOmitted), mFacts.MembersOmitted, 'MembersOmitted');
  Assert.AreEqual(TAtlasHoverStrings.Text(TAtlasHoverTextId.MembersImplements), mFacts.MembersImplements,
    'MembersImplements');
  Assert.AreEqual(TAtlasHoverStrings.Text(TAtlasHoverTextId.MembersAll), mFacts.MembersAll, 'MembersAll');
  Assert.AreEqual(TAtlasHoverStrings.Text(TAtlasHoverTextId.MembersPublished), mFacts.MembersPublished,
    'MembersPublished');
end;

procedure TAtlasHoverStringsTests.FmtFillsPlaceholders;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('Usages (7)', TAtlasHoverStrings.Fmt(TAtlasHoverTextId.HoverUsagesCount, [7]), 'englisch');
    TAtlasStrings.Language := TAtlasLanguage.German;
    Assert.AreEqual('Verwendungen (7)', TAtlasHoverStrings.Fmt(TAtlasHoverTextId.HoverUsagesCount, [7]), 'deutsch');
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasHoverStringsTests.KindCaptionNamesServerKinds;
begin
  Assert.AreEqual(TAtlasStrings.Text(TAtlasTextId.KindClass), TAtlasHoverStrings.KindCaption('class'));
  Assert.AreEqual(TAtlasStrings.Text(TAtlasTextId.KindClassRef), TAtlasHoverStrings.KindCaption('classref'));
  Assert.AreEqual(TAtlasStrings.Text(TAtlasTextId.KindEnumMember), TAtlasHoverStrings.KindCaption('enumMember'));
  Assert.AreEqual('', TAtlasHoverStrings.KindCaption('keyword'), 'unbekannt');
  Assert.AreEqual('', TAtlasHoverStrings.KindCaption(''), 'ohne Art');
end;

procedure TAtlasHoverStringsTests.CurrentFillsEveryGroup;
var
  mTexts: TAtlasHoverTexts;
begin
  mTexts := TAtlasHoverTexts.Current;
  Assert.AreEqual(TAtlasHoverStrings.Text(TAtlasHoverTextId.HoverPinned), mTexts.Pinned, 'Pinned');
  Assert.AreEqual(TAtlasHoverStrings.Text(TAtlasHoverTextId.HoverKeyCopy), mTexts.KeyCopy, 'KeyCopy');
  Assert.AreEqual(TAtlasHoverStrings.Text(TAtlasHoverTextId.ProblemsSourceUses), mTexts.SourceUses, 'SourceUses');
  Assert.AreEqual(TAtlasStrings.Text(TAtlasTextId.ProblemsExplainGood), mTexts.ExampleGood, 'ExampleGood');
  Assert.AreEqual(TAtlasHoverStrings.Text(TAtlasHoverTextId.PublishedVclNote), mTexts.PublishedVclNote, 'VclNote');
  Assert.AreEqual(TAtlasHoverFactTexts.Current.Wired, mTexts.Facts.Wired, 'Facts');
  // Was vom Inhalt abhängt, setzt die Ansicht (TAtlasHoverView.Texts).
  Assert.AreEqual('', mTexts.KindCaption, 'KindCaption');
  Assert.AreEqual('', mTexts.ReportFalseAlarm, 'ReportFalseAlarm');
  Assert.AreEqual('', mTexts.ShowPath, 'ShowPath');
  Assert.AreEqual(0, Integer(Length(mTexts.Confidences)), 'Confidences');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasHoverStringsTests);

end.
