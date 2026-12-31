unit Lsp.Internals.CompilerMessages.Tests;

// Sprache der Antwort auf Befehle zu Compilermeldungen: aus dem Argument language, sonst die des Servers.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TCompilerMessageLanguageTests = class
  public
    [Test]
    procedure LanguageFromArgument;
    /// <summary>Ohne Angabe und bei unbekannter Sprache gilt die des Servers.</summary>
    [Test]
    procedure OtherwiseLanguageOfServer;
  end;

implementation

uses
  System.JSON,
  Atlas.Common.Localization.Texts,
  Lsp.Internals.CompilerMessages;

/// <summary>Sprache zu den Argumenten AJson.</summary>
function LanguageOf(const AJson: string): TTextLanguage;
var
  mArguments: TJSONObject;
begin
  mArguments := TJSONObject.ParseJSONValue(AJson) as TJSONObject;
  try
    Result := TCompilerMessageLanguage.LanguageOf(mArguments);
  finally
    mArguments.Free;
  end;
end;

{ TCompilerMessageLanguageTests }

procedure TCompilerMessageLanguageTests.LanguageFromArgument;
begin
  Assert.IsTrue(LanguageOf('{"language": "de"}') = TTextLanguage.German, 'de');
  Assert.IsTrue(LanguageOf('{"language": " EN "}') = TTextLanguage.English, 'EN');
end;

procedure TCompilerMessageLanguageTests.OtherwiseLanguageOfServer;
begin
  Assert.IsTrue(LanguageOf('{}') = TAtlasLocale.Language, 'ohne');
  Assert.IsTrue(LanguageOf('{"language": "fr"}') = TAtlasLocale.Language, 'fr');
end;

initialization
  TDUnitX.RegisterTestFixture(TCompilerMessageLanguageTests);

end.
