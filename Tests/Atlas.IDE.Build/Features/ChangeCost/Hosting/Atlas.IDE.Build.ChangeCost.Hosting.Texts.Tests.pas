unit Atlas.IDE.Build.ChangeCost.Hosting.Texts.Tests;

// Texte: Kosten einer Änderung (#2636). Jede Id in beiden Sprachen, gleiche Platzhalter; Compose setzt Feld und
// Tooltip aus dem Hinweis zusammen (Zahl, Zeit, nur Stufe, keine Messung, Graph im Aufbau).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasChangeCostTextsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
    [Test]
    procedure ComposeShowsSecondsWhenReliable;
    [Test]
    procedure ComposeShowsOnlyLevelWhenUnreliable;
    [Test]
    procedure ComposeWithoutMeasureNamesNoTime;
    [Test]
    procedure ComposePendingAndHidden;
    [Test]
    procedure ComposeListsMoreUnits;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Build.ChangeCost.Contract,
  Atlas.IDE.Build.ChangeCost.Providers.Tracking,
  Atlas.IDE.Build.ChangeCost.Hosting.Texts;

function Hint(AUnits: Integer): TAtlasChangeHint;
begin
  Result := Default(TAtlasChangeHint);
  Result.Visible := True;
  Result.Files := 1;
  Result.Units := AUnits;
  Result.Names := TArray<string>.Create('Base', 'Tests');
  Result.FirstUnit := 'Atlas.Base';
end;

procedure TAtlasChangeCostTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasChangeCostTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasChangeCostTextId) to High(TAtlasChangeCostTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasChangeCostStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasChangeCostStrings.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasChangeCostTextsTests.FollowsLanguageOfBase;
var
  mSaved: TAtlasLanguage;
  mGerman: string;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    mGerman := TAtlasChangeCostStrings.Text(TAtlasChangeCostTextId.LevelHigh);
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreNotEqual(mGerman, TAtlasChangeCostStrings.Text(TAtlasChangeCostTextId.LevelHigh));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasChangeCostTextsTests.ComposeShowsSecondsWhenReliable;
var
  mHint: TAtlasChangeHint;
  mText, mTooltip: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.English;
    mHint := Hint(412);
    mHint.EstimateKnown := True;
    mHint.EstimateReliable := True;
    mHint.Seconds := 70;
    mHint.Samples := 4;
    mHint.Basis := 'units';
    TAtlasChangeCostStrings.Compose(mHint, mText, mTooltip);
    Assert.AreEqual('Recompile: 412 units (~70 s)', mText);
    Assert.IsTrue(Pos('Atlas.Base', mTooltip) > 0, 'Name der Unit');
    Assert.IsTrue(Pos('Estimated 70 s, from 4 measured builds (per unit)', mTooltip) > 0, mTooltip);
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasChangeCostTextsTests.ComposeShowsOnlyLevelWhenUnreliable;
var
  mHint: TAtlasChangeHint;
  mText, mTooltip: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.English;
    mHint := Hint(412);
    mHint.EstimateKnown := True;
    mHint.Level := 'high';
    mHint.Samples := 3;
    mHint.Basis := 'units';
    TAtlasChangeCostStrings.Compose(mHint, mText, mTooltip);
    Assert.AreEqual('Recompile: 412 units (high)', mText);
    Assert.IsTrue(Pos('Effort: high', mTooltip) > 0, mTooltip);
    Assert.AreEqual(0, Pos(' s,', mTooltip), 'keine Sekunden');
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasChangeCostTextsTests.ComposeWithoutMeasureNamesNoTime;
var
  mText, mTooltip: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.English;
    TAtlasChangeCostStrings.Compose(Hint(412), mText, mTooltip);
    Assert.AreEqual('Recompile: 412 units', mText);
    Assert.IsTrue(Pos('No time estimate yet', mTooltip) > 0);
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasChangeCostTextsTests.ComposePendingAndHidden;
var
  mHint: TAtlasChangeHint;
  mText, mTooltip: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.English;
    mHint := Hint(0);
    mHint.Pending := True;
    TAtlasChangeCostStrings.Compose(mHint, mText, mTooltip);
    Assert.AreEqual('Recompile: calculating …', mText);
    Assert.IsTrue(Pos('Atlas.Base', mTooltip) > 0);
    TAtlasChangeCostStrings.Compose(Default(TAtlasChangeHint), mText, mTooltip);
    Assert.AreEqual('', mText);
    Assert.AreEqual('', mTooltip);
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasChangeCostTextsTests.ComposeListsMoreUnits;
var
  mText, mTooltip: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.English;
    TAtlasChangeCostStrings.Compose(Hint(412), mText, mTooltip);
    Assert.IsTrue(Pos('Base, Tests and 410 more', mTooltip) > 0, mTooltip);
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasChangeCostTextsTests);

end.
