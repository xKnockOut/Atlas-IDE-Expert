unit Atlas.IDE.Build.Matrix.Hosting.Texts.Tests;

// Texte: Alle Kombinationen bauen (#553). Jede Id in beiden Sprachen, gleiche Platzhalter; die Sprache folgt Base.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasMatrixTextsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
    [Test]
    procedure EveryStateHasAWord;
    [Test]
    procedure DurationReadsAsSecondsAndMinutes;
    [Test]
    procedure InfoHasNoSeverityWord;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.Framework.MatrixRows.Matrix,
  Atlas.IDE.Build.Matrix.Hosting.Texts;

procedure TAtlasMatrixTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasMatrixTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasMatrixTextId) to High(TAtlasMatrixTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasMatrixStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasMatrixStrings.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasMatrixTextsTests.FollowsLanguageOfBase;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    Assert.AreEqual('Alle Kombinationen bauen', TAtlasMatrixStrings.Text(TAtlasMatrixTextId.Title));
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('Build all combinations', TAtlasMatrixStrings.Text(TAtlasMatrixTextId.Title));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasMatrixTextsTests.EveryStateHasAWord;
var
  mState: TAtlasMatrixState;
begin
  for mState := Low(TAtlasMatrixState) to High(TAtlasMatrixState) do
  begin
    Assert.AreNotEqual('', TAtlasMatrixStrings.StateText(mState), IntToStr(Ord(mState)));
  end;
end;

procedure TAtlasMatrixTextsTests.DurationReadsAsSecondsAndMinutes;
begin
  Assert.AreEqual('', TAtlasMatrixStrings.DurationText(0));
  Assert.IsTrue(TAtlasMatrixStrings.DurationText(12300).EndsWith(' s'));
  Assert.IsTrue(TAtlasMatrixStrings.DurationText(65000).EndsWith(' min'));
  Assert.IsTrue(TAtlasMatrixStrings.DurationText(65000).StartsWith('1:05'), TAtlasMatrixStrings.DurationText(65000));
end;

procedure TAtlasMatrixTextsTests.InfoHasNoSeverityWord;
begin
  Assert.AreEqual('', TAtlasMatrixStrings.SeverityText(TAtlasCompilerSeverity.Info));
  Assert.AreNotEqual('', TAtlasMatrixStrings.SeverityText(TAtlasCompilerSeverity.Fatal));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasMatrixTextsTests);

end.
