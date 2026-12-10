unit Atlas.IDE.Build.ExeSize.Hosting.Texts.Tests;

// Texte: Fenster „Größe der exe“ (#559). Jede Id in beiden Sprachen, gleiche Platzhalter; die Sprache folgt Base.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasExeSizeTextsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure PlaceholdersFormat;
    [Test]
    procedure EveryOriginHasAText;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Build.ExeSize.Hosting.Texts;

{ TAtlasExeSizeTextsTests }

procedure TAtlasExeSizeTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasExeSizeTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasExeSizeTextId) to High(TAtlasExeSizeTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasExeSizeStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasExeSizeStrings.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasExeSizeTextsTests.PlaceholdersFormat;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('3.0 MB in 120 units for App.dproj (Release, Win32).',
      TAtlasExeSizeStrings.Fmt(TAtlasExeSizeTextId.Summary, ['3.0 MB', 120, 'App.dproj', 'Release', 'Win32']));
    Assert.AreEqual('Exe size: 3.0 MB, biggest growth: Vcl.Forms +1.0 MB (command "Exe size").',
      TAtlasExeSizeStrings.Fmt(TAtlasExeSizeTextId.AfterBuild, ['3.0 MB', 'Vcl.Forms', '+1.0 MB']));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasExeSizeTextsTests.EveryOriginHasAText;
begin
  Assert.AreNotEqual(TAtlasExeSizeStrings.Origin('project'), TAtlasExeSizeStrings.Origin('library'));
  Assert.AreNotEqual(TAtlasExeSizeStrings.Origin('library'), TAtlasExeSizeStrings.Origin('installation'));
  Assert.AreEqual(TAtlasExeSizeStrings.Origin('whatever'), TAtlasExeSizeStrings.Origin('unknown'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasExeSizeTextsTests);

end.
