unit Atlas.IDE.Help.UnitDocs.Internals.Profile.Tests;

// Abschnitt „Doku“ des Reiters „Atlas“ (#2654): Zeilen aus atlas/docPage mit Art, Hinweis ohne Kurzdoku, Zeile
// 0-basiert, Zusammenfassung „n von m dokumentiert“; Hinweise, wenn die Unit fehlt oder keine Antwort kam.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Help')]
  TAtlasHelpDocsProfileTests = class
  public
    [Test]
    procedure ItemsFromPage;
    [Test]
    procedure ParamsNameTheUnit;
    [Test]
    procedure UnknownUnitANote;
    [Test]
    procedure WithoutAnswerANote;
  end;

implementation

uses
  Atlas.Plugin.Localization.Language,
  Atlas.IDE.Base.Foundation.UnitProfile,
  Atlas.IDE.Help.UnitDocs.Internals.Profile;

const
  cPage = '{"kind":"unit","name":"Demo.Main","file":"Demo.Main.pas","types":[' +
    '{"name":"TFoo","kind":"class","line":12,"summary":"Ein Foo."},' +
    '{"name":"TBar","kind":"record","line":30}],' +
    '"routines":[{"name":"Run","kind":"procedure","line":55,"signature":"procedure Run"}]}';

{ TAtlasHelpDocsProfileTests }

procedure TAtlasHelpDocsProfileTests.ItemsFromPage;
var
  mSaved: TAtlasLanguage;
  mBlock: TAtlasUnitProfileBlock;
begin
  mSaved := TAtlasTextLanguage.Current;
  try
    TAtlasTextLanguage.Current := TAtlasLanguage.English;
    mBlock := TAtlasHelpDocsProfile.Block(cPage, True);
    Assert.AreEqual('Docs', mBlock.Title);
    Assert.AreEqual('1 of 3 documented', mBlock.Summary);
    Assert.AreEqual(3, Integer(Length(mBlock.Items)));
    Assert.AreEqual('TFoo', mBlock.Items[0].Text);
    Assert.AreEqual('class', mBlock.Items[0].Detail);
    Assert.AreEqual(11, mBlock.Items[0].Line);
    Assert.AreEqual<TAtlasUnitProfileMark>(TAtlasUnitProfileMark.None, mBlock.Items[0].Mark);
    Assert.AreEqual('record · undocumented', mBlock.Items[1].Detail);
    Assert.AreEqual<TAtlasUnitProfileMark>(TAtlasUnitProfileMark.Hint, mBlock.Items[1].Mark);
    Assert.AreEqual('Run', mBlock.Items[2].Text);
    Assert.AreEqual(54, mBlock.Items[2].Line);
    Assert.AreEqual('', mBlock.Items[2].FileName);
  finally
    TAtlasTextLanguage.Current := mSaved;
  end;
end;

procedure TAtlasHelpDocsProfileTests.ParamsNameTheUnit;
begin
  Assert.AreEqual('{"unit":"Demo.Main"}', TAtlasHelpDocsProfile.Params('Demo.Main.pas'));
end;

procedure TAtlasHelpDocsProfileTests.UnknownUnitANote;
var
  mSaved: TAtlasLanguage;
  mBlock: TAtlasUnitProfileBlock;
begin
  mSaved := TAtlasTextLanguage.Current;
  try
    TAtlasTextLanguage.Current := TAtlasLanguage.German;
    mBlock := TAtlasHelpDocsProfile.Block('null', True);
    Assert.AreEqual('Die Unit steht nicht in der Doku des Servers.', mBlock.Summary);
    Assert.AreEqual(0, Integer(Length(mBlock.Items)));
  finally
    TAtlasTextLanguage.Current := mSaved;
  end;
end;

procedure TAtlasHelpDocsProfileTests.WithoutAnswerANote;
var
  mBlock: TAtlasUnitProfileBlock;
begin
  mBlock := TAtlasHelpDocsProfile.Block('', False);
  Assert.AreNotEqual('', mBlock.Summary);
  Assert.AreEqual(0, Integer(Length(mBlock.Items)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasHelpDocsProfileTests);

end.
