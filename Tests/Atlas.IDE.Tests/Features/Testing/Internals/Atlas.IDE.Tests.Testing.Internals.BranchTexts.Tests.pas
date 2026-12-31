unit Atlas.IDE.Tests.Testing.Internals.BranchTexts.Tests;

// Texte der Zweigabdeckung (#2617): jede Id in beiden Sprachen, gleiche Platzhalter, Sprache von Base.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasBranchStringsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
    [Test]
    procedure TitleFollowsTheGlyph;
    [Test]
    procedure SideTextNamesTheSide;
  end;

implementation

uses
  Atlas.IDE.Tests.Testing.Contract.Marks,
  Atlas.IDE.Tests.Testing.Internals.Branches,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Tests.Testing.Internals.BranchTexts;

{ TAtlasBranchStringsTests }

procedure TAtlasBranchStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasBranchTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasBranchTextId) to High(TAtlasBranchTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasBranchStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasBranchStrings.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasBranchStringsTests.FollowsLanguageOfBase;
var
  mId: TAtlasBranchTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasBranchTextId) to High(TAtlasBranchTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasBranchStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasBranchStrings.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.AreEqual(Integer(Ord(High(TAtlasBranchTextId)) + 1), mDiffers, 'ein Text folgt der Sprache nicht');
end;

procedure TAtlasBranchStringsTests.TitleFollowsTheGlyph;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('Branch never reached in tests', TAtlasBranchStrings.Title(TAtlasTestBranchGlyph.Half));
    Assert.AreEqual('case branch never reached in tests', TAtlasBranchStrings.Title(TAtlasTestBranchGlyph.Hollow));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasBranchStringsTests.SideTextNamesTheSide;
var
  mGap: TAtlasBranchGap;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    mGap := Default(TAtlasBranchGap);
    mGap.Side := TAtlasBranchSide.ThenPart;
    Assert.AreEqual(TAtlasBranchStrings.Text(TAtlasBranchTextId.SideThen), TAtlasBranchStrings.SideText(mGap));
    mGap.Side := TAtlasBranchSide.ElsePart;
    Assert.AreEqual(TAtlasBranchStrings.Text(TAtlasBranchTextId.SideElse), TAtlasBranchStrings.SideText(mGap));
    mGap.Implicit := True;
    Assert.AreEqual(TAtlasBranchStrings.Text(TAtlasBranchTextId.SideElseImplicit),
      TAtlasBranchStrings.SideText(mGap));
    mGap.Side := TAtlasBranchSide.CasePart;
    Assert.AreEqual(TAtlasBranchStrings.Text(TAtlasBranchTextId.SideCase), TAtlasBranchStrings.SideText(mGap));
    mGap.Side := TAtlasBranchSide.CaseElsePart;
    Assert.AreEqual(TAtlasBranchStrings.Text(TAtlasBranchTextId.SideCaseElse), TAtlasBranchStrings.SideText(mGap));
    mGap.Side := TAtlasBranchSide.BodyPart;
    Assert.AreEqual(TAtlasBranchStrings.Text(TAtlasBranchTextId.SideBody), TAtlasBranchStrings.SideText(mGap));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBranchStringsTests);

end.
