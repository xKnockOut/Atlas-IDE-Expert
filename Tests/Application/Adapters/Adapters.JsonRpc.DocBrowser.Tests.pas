unit Adapters.JsonRpc.DocBrowser.Tests;

// atlas/docTree, atlas/docPage und atlas/docSearch (#2429): Projektdateien aus der Quelle, Unit und Pfad bzw.
// Suchtext aus der Anfrage, unbekannte Seite als null, fehlende Angaben als InvalidParams.

interface

uses
  DUnitX.TestFramework,
  Core.DocBrowser.TestSupport;

type
  [TestFixture]
  TDocBrowserRequestTests = class
  private
    FBench: TDocBrowserBench;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Baum über die Projektdateien der Dienste.</summary>
    [Test]
    procedure TreeCoversProjectFiles;
    /// <summary>Der Baum nennt die Projekte ("projects"), ohne Arbeitsbereich leer.</summary>
    [Test]
    procedure TreeListsProjects;
    /// <summary>Seite zu Unit und Pfad; ohne Pfad die Unit; unbekannt null.</summary>
    [Test]
    procedure PageByUnitAndPath;
    /// <summary>Seite ohne Unit bzw. Suche ohne Text: InvalidParams.</summary>
    [Test]
    procedure MissingFieldsInvalidParams;
    /// <summary>Suche mit Grenze aus der Anfrage.</summary>
    [Test]
    procedure SearchUsesLimit;
    /// <summary>"visibility": "all" zeigt auch private Mitglieder.</summary>
    [Test]
    procedure VisibilityAllShowsPrivate;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Adapters.JsonRpc.DocBrowser,
  Core.DocBrowser.Source;

/// <summary>Antwort von AMethod auf AJson als Text; 'error:N' bei EJsonRpcError.</summary>
function Answer(const ASource: TCoreDocSource; const AMethod, AJson: string): string;
var
  mParams, mResult: TJSONValue;
begin
  mParams := TJSONObject.ParseJSONValue(AJson);
  try
    try
      mResult := TDocBrowserRequest.Handle(ASource, AMethod, mParams);
      try
        Result := mResult.ToJSON([]);
      finally
        mResult.Free;
      end;
    except
      on E: EJsonRpcError do
        Result := 'error:' + IntToStr(E.Code);
    end;
  finally
    mParams.Free;
  end;
end;

{ TDocBrowserRequestTests }

procedure TDocBrowserRequestTests.Setup;
begin
  FBench := TDocBrowserBench.Create;
end;

procedure TDocBrowserRequestTests.TearDown;
begin
  FreeAndNil(FBench);
end;

procedure TDocBrowserRequestTests.TreeCoversProjectFiles;
begin
  Assert.Contains(Answer(FBench.Source, TDocBrowserRequest.cTreeMethod, '{}'),
    '"name":"Farben","file":"C:/P/Farben.pas","total":2,"documented":1');
end;

procedure TDocBrowserRequestTests.TreeListsProjects;
begin
  Assert.Contains(Answer(FBench.Source, TDocBrowserRequest.cTreeMethod, '{}'), '"projects":[]');
end;

procedure TDocBrowserRequestTests.PageByUnitAndPath;
begin
  Assert.Contains(Answer(FBench.Source, TDocBrowserRequest.cPageMethod, '{"unit":"Farben","path":"TFarbe"}'),
    'Eine Farbe.');
  Assert.Contains(Answer(FBench.Source, TDocBrowserRequest.cPageMethod, '{"unit":"Farben"}'),
    '"kind":"unit","name":"Farben"');
  Assert.AreEqual('null', Answer(FBench.Source, TDocBrowserRequest.cPageMethod, '{"unit":"Blau"}'));
end;

procedure TDocBrowserRequestTests.MissingFieldsInvalidParams;
var
  mInvalid: string;
begin
  mInvalid := 'error:' + IntToStr(TJsonRpcErrorCode.cInvalidParams);
  Assert.AreEqual(mInvalid, Answer(FBench.Source, TDocBrowserRequest.cPageMethod, '{}'));
  Assert.AreEqual(mInvalid, Answer(FBench.Source, TDocBrowserRequest.cSearchMethod, '{}'));
end;

procedure TDocBrowserRequestTests.SearchUsesLimit;
var
  mText: string;
begin
  mText := Answer(FBench.Source, TDocBrowserRequest.cSearchMethod, '{"query":"f","limit":1}');
  Assert.Contains(mText, '"name":"TFarbe"');
  Assert.Contains(mText, '"more":false');
end;

procedure TDocBrowserRequestTests.VisibilityAllShowsPrivate;
var
  mText: string;
begin
  mText := Answer(FBench.Source, TDocBrowserRequest.cPageMethod, '{"unit":"Farben","path":"TFarbe"}');
  Assert.IsFalse(Pos('Geheim', mText) > 0, mText);
  mText := Answer(FBench.Source, TDocBrowserRequest.cPageMethod,
    '{"unit":"Farben","path":"TFarbe","visibility":"all"}');
  Assert.Contains(mText, '{"name":"Geheim","kind":"procedure"');
  Assert.Contains(mText, '"visibility":"private"');
end;

initialization
  TDUnitX.RegisterTestFixture(TDocBrowserRequestTests);

end.
