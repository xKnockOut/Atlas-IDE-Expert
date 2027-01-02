/// <summary>Tests von Lsp.Internals.Hover.Info: Darstellungen eines Hovers.</summary>
unit Lsp.Internals.Hover.Info.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests des Records THoverInfo.</summary>
  [TestFixture]
  THoverInfoTests = class
  public
    /// <summary>#4616: Die Zeile mit dem Wert folgt der Sprache, als Markdown und als Klartext.</summary>
    [Test]
    procedure ValueFollowsTheLanguage;
  end;

implementation

uses
  Atlas.Common.Localization.Texts,
  Lsp.Internals.Hover.Info;

procedure THoverInfoTests.ValueFollowsTheLanguage;
var
  mInfo: THoverInfo;
  mLanguage: TTextLanguage;
begin
  mInfo := Default(THoverInfo);
  mInfo.Declaration := 'const cAntwort = 42;';
  mInfo.Value := '42';
  mLanguage := TAtlasLocale.Language;
  try
    TAtlasLocale.Use(TTextLanguage.German);
    Assert.IsTrue(Pos('Wert: `42`', mInfo.ToMarkdown) > 0, mInfo.ToMarkdown);
    Assert.IsTrue(Pos('Wert: 42', mInfo.ToPlainText) > 0, mInfo.ToPlainText);
    TAtlasLocale.Use(TTextLanguage.English);
    Assert.IsTrue(Pos('Value: `42`', mInfo.ToMarkdown) > 0, mInfo.ToMarkdown);
    Assert.IsTrue(Pos('Value: 42', mInfo.ToPlainText) > 0, mInfo.ToPlainText);
  finally
    TAtlasLocale.Use(mLanguage);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(THoverInfoTests);

end.
