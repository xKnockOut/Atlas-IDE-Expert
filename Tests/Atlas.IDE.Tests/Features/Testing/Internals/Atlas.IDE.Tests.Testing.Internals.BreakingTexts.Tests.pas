/// <summary>Tests von Testing.Internals.BreakingTexts: jeder Text in beiden Sprachen (#3932, #4003).</summary>
unit Atlas.IDE.Tests.Testing.Internals.BreakingTexts.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests von TAtlasBreakingStrings.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasBreakingStringsTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FSaved: Integer;
  public
    /// <summary>Deutsche Texte.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Stellt die Sprache wieder her.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Jede Kennung hat in beiden Sprachen einen Text mit denselben Platzhaltern.</summary>
    [Test]
    procedure EveryTextExistsInBothLanguages;
    /// <summary>Fmt setzt die Werte in der eingestellten Sprache ein.</summary>
    [Test]
    procedure FormatsInCurrentLanguage;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Tests.Testing.Internals.BreakingTexts;

procedure TAtlasBreakingStringsTests.Setup;
begin
  FSaved := Ord(TAtlasStrings.Language);
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasBreakingStringsTests.TearDown;
begin
  TAtlasStrings.Language := TAtlasLanguage(FSaved);
end;

procedure TAtlasBreakingStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasBreakingTextId;
  mGerman: string;
begin
  for mId := Low(TAtlasBreakingTextId) to High(TAtlasBreakingTextId) do
  begin
    TAtlasStrings.Language := TAtlasLanguage.German;
    mGerman := TAtlasBreakingStrings.Text(mId);
    TAtlasStrings.Language := TAtlasLanguage.English;
    AssertTextPair(mGerman, TAtlasBreakingStrings.Text(mId), Ord(mId));
  end;
end;

procedure TAtlasBreakingStringsTests.FormatsInCurrentLanguage;
begin
  Assert.AreEqual('Tests: Schritt 2 von etwa 5 …', TAtlasBreakingStrings.Fmt(TAtlasBreakingTextId.StepLine, [2, 5]));
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('Tests: Step 2 of about 5 …', TAtlasBreakingStrings.Fmt(TAtlasBreakingTextId.StepLine, [2, 5]));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBreakingStringsTests);

end.
