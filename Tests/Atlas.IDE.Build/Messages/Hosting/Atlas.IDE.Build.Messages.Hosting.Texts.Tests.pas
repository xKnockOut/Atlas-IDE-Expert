unit Atlas.IDE.Build.Messages.Hosting.Texts.Tests;

// Texte: Fenster „Compilermeldungen“ (#518). Jede Id in beiden Sprachen, gleiche Platzhalter; die Sprache folgt Base,
// auch die Texte, die der Kern in die Zeilen setzt, und das Dezimalzeichen der Dauer.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasMessagesTextsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
    /// <summary>Texte mit Platzhaltern (%s, %d) bleiben nach Format lesbar.</summary>
    [Test]
    procedure PlaceholdersFormat;
    [Test]
    procedure LabelsFollowTheLanguage;
    [Test]
    procedure DecimalSeparatorFollowsTheLanguage;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Build.Messages.Contract,
  Atlas.IDE.Build.Messages.Hosting.Texts;

{ TAtlasMessagesTextsTests }

procedure TAtlasMessagesTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasMessagesTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasMessagesTextId) to High(TAtlasMessagesTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasMessagesStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasMessagesStrings.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasMessagesTextsTests.FollowsLanguageOfBase;
var
  mId: TAtlasMessagesTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Moduls.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasMessagesTextId) to High(TAtlasMessagesTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasMessagesStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasMessagesStrings.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasMessagesTextsTests.PlaceholdersFormat;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('Compiler messages: App', TAtlasMessagesStrings.Fmt(TAtlasMessagesTextId.Title, ['App']));
    Assert.AreEqual('History of the last 20 builds', TAtlasMessagesStrings.Fmt(TAtlasMessagesTextId.HistoryLabel,
      [20]));
    Assert.AreEqual('3 of 10 messages, 2 new, 1 fixed since the build of 2026-12-09 10:00:00.',
      TAtlasMessagesStrings.Fmt(TAtlasMessagesTextId.SummaryCompared, [3, 10, 2, 1, '2026-12-09 10:00:00']));
    Assert.AreEqual('Probably a follow-up error of line 12 (E2029).',
      TAtlasMessagesStrings.Fmt(TAtlasMessagesTextId.HoverFollowUp, [12, 'E2029']));
    Assert.AreEqual('Probably a follow-up error of B.pas, line 3 (E2003).',
      TAtlasMessagesStrings.Fmt(TAtlasMessagesTextId.HoverFollowUpIn, ['B.pas', 3, 'E2003']));
    Assert.AreEqual('4 of them probable follow-up errors.',
      TAtlasMessagesStrings.Fmt(TAtlasMessagesTextId.SummaryFollowUps, [4]));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasMessagesTextsTests.LabelsFollowTheLanguage;
var
  mSaved: TAtlasLanguage;
  mLabels: TAtlasMessagesLabels;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    mLabels := TAtlasMessagesStrings.Labels;
    Assert.AreEqual('neu', mLabels.StateNew);
    Assert.AreEqual('Behoben seit dem vorigen Build', mLabels.FixedGroup);
    Assert.AreEqual('Folgefehler', mLabels.StateFollowUp);
    TAtlasStrings.Language := TAtlasLanguage.English;
    mLabels := TAtlasMessagesStrings.Labels;
    Assert.AreEqual('new', mLabels.StateNew);
    Assert.AreEqual('Fixed since the previous build', mLabels.FixedGroup);
    Assert.AreEqual('follow-up', mLabels.StateFollowUp);
    Assert.AreEqual('%s (%d)', mLabels.GroupCaption);
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasMessagesTextsTests.DecimalSeparatorFollowsTheLanguage;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    Assert.AreEqual(',', string(TAtlasMessagesStrings.Decimal));
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('.', string(TAtlasMessagesStrings.Decimal));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasMessagesTextsTests);

end.
