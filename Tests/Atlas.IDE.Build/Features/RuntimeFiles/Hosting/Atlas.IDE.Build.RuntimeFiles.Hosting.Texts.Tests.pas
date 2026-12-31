unit Atlas.IDE.Build.RuntimeFiles.Hosting.Texts.Tests;

// Texte: Fenster „Laufzeitdateien“ (#573). Jede Id in beiden Sprachen, gleiche Platzhalter; die Sprache folgt Base.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasRuntimeFilesTextsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure PlaceholdersFormat;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Build.RuntimeFiles.Hosting.Texts;

{ TAtlasRuntimeFilesTextsTests }

procedure TAtlasRuntimeFilesTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasRuntimeFilesTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasRuntimeFilesTextId) to High(TAtlasRuntimeFilesTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasRuntimeFilesStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasRuntimeFilesStrings.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasRuntimeFilesTextsTests.PlaceholdersFormat;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('3 files for App.dproj (Release, Win32).',
      TAtlasRuntimeFilesStrings.Fmt(TAtlasRuntimeFilesTextId.Summary, [3, 'App.dproj', 'Release', 'Win32']));
    Assert.AreEqual('Runtime files: 1 not found, 2 only in the Delphi installation (command "Determine runtime ' +
      'files").', TAtlasRuntimeFilesStrings.Fmt(TAtlasRuntimeFilesTextId.AfterRelease, [1, 2]));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasRuntimeFilesTextsTests);

end.
