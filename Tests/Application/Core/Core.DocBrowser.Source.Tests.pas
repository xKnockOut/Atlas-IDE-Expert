unit Core.DocBrowser.Source.Tests;

// Quelle des Doku-Browsers: Felder der Anfrage, Projekte und Sichtbarkeit.

interface

uses
  DUnitX.TestFramework,
  Core.DocBrowser.TestSupport;

type
  [TestFixture]
  TCoreDocSourceTests = class
  private
    FBench: TDocBrowserBench;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Fehlende Felder und fehlende Parameter geben ''.</summary>
    [Test]
    procedure FieldReadsTextOrEmpty;
    /// <summary>Ohne Arbeitsbereiche und ohne Projekt gibt es keine Projekte.</summary>
    [Test]
    procedure NoProjectsWithoutWorkspaces;
    /// <summary>Ohne Parameter gelten die Vorgaben; das Modell kennt die Projektdatei.</summary>
    [Test]
    procedure BrowserWithoutParams;
    /// <summary>Ohne Liste der Projektdateien gibt es ein leeres Modell statt einer Zugriffsverletzung.</summary>
    [Test]
    procedure BrowserWithoutProjectFiles;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.DocBrowser.Model,
  Core.DocBrowser.Source;

{ TCoreDocSourceTests }

procedure TCoreDocSourceTests.Setup;
begin
  FBench := TDocBrowserBench.Create;
end;

procedure TCoreDocSourceTests.TearDown;
begin
  FreeAndNil(FBench);
end;

procedure TCoreDocSourceTests.FieldReadsTextOrEmpty;
var
  mParams: TJSONValue;
begin
  mParams := TJSONObject.ParseJSONValue('{"unit":"Farben","textDocument":{"uri":"file:///x"}}');
  try
    Assert.AreEqual('Farben', TCoreDocSource.Field(mParams, 'unit'));
    Assert.AreEqual('file:///x', TCoreDocSource.Field(mParams, 'textDocument.uri'));
    Assert.AreEqual('', TCoreDocSource.Field(mParams, 'path'));
  finally
    mParams.Free;
  end;
  Assert.AreEqual('', TCoreDocSource.Field(nil, 'unit'));
end;

procedure TCoreDocSourceTests.NoProjectsWithoutWorkspaces;
begin
  Assert.AreEqual(0, Integer(Length(FBench.Source.ProjectList)));
  FBench.Source.Workspaces := nil;
  Assert.AreEqual(0, Integer(Length(FBench.Source.ProjectList)));
end;

procedure TCoreDocSourceTests.BrowserWithoutParams;
var
  mBrowser: TDocBrowser;
  mPage: TJSONObject;
begin
  mBrowser := FBench.Source.Browser(nil, nil);
  try
    mPage := mBrowser.SymbolPage('Farben', 'TFarbe');
    try
      Assert.IsFalse(Pos('Geheim', mPage.ToJSON([])) > 0, 'private Mitglieder nur auf Wunsch');
    finally
      mPage.Free;
    end;
  finally
    mBrowser.Free;
  end;
end;

procedure TCoreDocSourceTests.BrowserWithoutProjectFiles;
var
  mBrowser: TDocBrowser;
begin
  FBench.Source.ProjectFiles := nil;
  mBrowser := FBench.Source.Browser(nil, nil);
  try
    Assert.IsNotNull(mBrowser);
  finally
    mBrowser.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TCoreDocSourceTests);

end.
