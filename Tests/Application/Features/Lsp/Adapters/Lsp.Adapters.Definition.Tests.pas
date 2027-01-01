unit Lsp.Adapters.Definition.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.LspRequests,
  Lsp.Adapters.Definition;

type
  [TestFixture]
  TLspDefinitionTests = class
  public
    [Test]
    procedure WritesLocations;
    /// <summary>Ersatz-Units der IDE (atlas-ide:…) gibt es nicht als Datei: kein Sprungziel.</summary>
    [Test]
    procedure SkipsIdeUnits;
  end;

  /// <summary>Die drei Anfragen über den Dispatcher.</summary>
  [TestFixture]
  TLspDefinitionRequestTests = class
  private
    FBench: TLspRequestBench;
    FDefinition: TLspDefinition;
    /// <summary>Sprungziele von AMethod am AOccurrence-ten Vorkommen von AMarker in Haupt.pas.</summary>
    function Targets(const AMethod, AMarker: string; AOccurrence: Integer): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Am Aufruf führt definition zum Rumpf, declaration zur Klasse; am Rumpf führt definition zurück.
    /// </summary>
    [Test]
    procedure DefinitionAndDeclarationDiffer;
    [Test]
    procedure TypeDefinitionLeadsToClass;
    /// <summary>uses Forms findet Vcl.Forms erst mit dem Namespace des Projekts.</summary>
    [Test]
    procedure NamespacesCompleteUnitNames;
    /// <summary>In der Formulardatei führt eine Komponente zu ihrem Feld; ohne ReadText gibt es kein Ziel.</summary>
    [Test]
    procedure FormFileLeadsToUnit;
    [Test]
    procedure UnknownDocumentIsNull;
    [Test]
    procedure MissingFieldsAreInvalidParams;
  end;

implementation

uses
  System.Generics.Collections, // Inline TJSONArray.GetValue (H2443)
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.Uris,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Semantics.Definitions,
  Atlas.Tests.SourceText,
  Lsp.Internals.DefinitionLinks;

const
  cHauptFile = 'C:\P\Haupt.pas';
  cFormFile = 'C:\P\Haupt.dfm';

  cUnitHaupt =
    'unit Haupt;'#10 +                    // 0
    'interface'#10 +                      // 1
    'uses Forms;'#10 +                    // 2
    'type'#10 +                           // 3
    '  THauptForm = class(TForm)'#10 +    // 4
    '    Knopf: TKnopf;'#10 +             // 5
    '    procedure Lade;'#10 +            // 6
    '  end;'#10 +                         // 7
    'implementation'#10 +                 // 8
    'var'#10 +                            // 9
    '  GForm: THauptForm;'#10 +           // 10
    'procedure THauptForm.Lade;'#10 +     // 11
    'begin'#10 +                          // 12
    'end;'#10 +                           // 13
    'procedure Starte;'#10 +              // 14
    'begin'#10 +                          // 15
    '  GForm.Lade;'#10 +                  // 16
    'end;'#10 +                           // 17
    'end.';

  cForm =
    'object HauptForm: THauptForm'#10 +
    '  object Knopf: TKnopf'#10 +
    '  end'#10 +
    'end'#10;

{ TLspDefinitionTests }

procedure TLspDefinitionTests.WritesLocations;
var
  mTarget: TDefinitionTarget;
  mJson: TJSONArray;
  mLocation: TJSONValue;
  mUri: string;
  mLine, mCharacter: Integer;
begin
  mTarget.FileName := 'C:\P\Werkzeug.pas';
  mTarget.Range := TTextRange.Create(TTextPosition.Create(4, 0), TTextPosition.Create(6, 4));
  mTarget.SelectionRange := TTextRange.Create(TTextPosition.Create(4, 10), TTextPosition.Create(4, 16));
  mJson := TDefinitionLinks.ToJson([mTarget]);
  try
    Assert.AreEqual(1, Integer(mJson.Count));
    // Werte erst in typisierte Variablen lesen: GetValue<T> direkt als
    // Argument von Assert.AreEqual übersetzt dcc64 (Delphi 13) nicht.
    mLocation := mJson.Items[0];
    mUri := mLocation.GetValue<string>('uri');
    mLine := mLocation.GetValue<Integer>('range.start.line');
    mCharacter := mLocation.GetValue<Integer>('range.start.character');
    Assert.AreEqual(TDocumentUris.FromPath('C:\P\Werkzeug.pas'), mUri);
    Assert.AreEqual(4, mLine);
    Assert.AreEqual(10, mCharacter);
  finally
    mJson.Free;
  end;
end;

procedure TLspDefinitionTests.SkipsIdeUnits;
var
  mReal, mIde: TDefinitionTarget;
  mJson: TJSONArray;
  mUri: string;
begin
  mReal.FileName := 'C:\P\Werkzeug.pas';
  mReal.Range := TTextRange.Create(TTextPosition.Create(4, 0), TTextPosition.Create(6, 4));
  mReal.SelectionRange := mReal.Range;
  mIde := mReal;
  mIde.FileName := 'atlas-ide:Vcl.Forms.pas';
  mJson := TDefinitionLinks.ToJson([mIde]);
  try
    // Ersatz-Unit der IDE allein: kein Sprungziel.
    Assert.AreEqual(0, Integer(mJson.Count));
  finally
    mJson.Free;
  end;
  mJson := TDefinitionLinks.ToJson([mIde, mReal]);
  try
    Assert.AreEqual(1, Integer(mJson.Count));
    mUri := mJson.Items[0].GetValue<string>('uri');
    Assert.AreEqual(TDocumentUris.FromPath('C:\P\Werkzeug.pas'), mUri);
  finally
    mJson.Free;
  end;
end;

{ TLspDefinitionRequestTests }

function TLspDefinitionRequestTests.Targets(const AMethod, AMarker: string; AOccurrence: Integer): string;
begin
  Result := FBench.LocationsOf(AMethod,
    TLspRequestBench.Place(cHauptFile, TTestSource.PositionOf(cUnitHaupt, AMarker, AOccurrence), ''));
end;

procedure TLspDefinitionRequestTests.Setup;
begin
  FBench := TLspRequestBench.Create;
  FBench.AddUnit('C:\L\Vcl.Forms.pas',
    'unit Vcl.Forms;'#10'interface'#10'type'#10'  TForm = class'#10'  end;'#10'implementation'#10'end.');
  FBench.OpenUnit(cHauptFile, cUnitHaupt);
  FBench.OpenText(cFormFile, cForm);
  FDefinition := TLspDefinition.Create(FBench.Store, nil, FBench.Index);
  FDefinition.Attach(FBench.Dispatcher);
end;

procedure TLspDefinitionRequestTests.TearDown;
begin
  FBench.Free;
  FDefinition.Free;
end;

procedure TLspDefinitionRequestTests.DefinitionAndDeclarationDiffer;
begin
  Assert.AreEqual('Haupt.pas 11:21', Targets(TLspDefinition.cDefinitionMethod, 'Lade', 3));
  Assert.AreEqual('Haupt.pas 6:14', Targets(TLspDefinition.cDeclarationMethod, 'Lade', 3));
  Assert.AreEqual('Haupt.pas 6:14', Targets(TLspDefinition.cDefinitionMethod, 'Lade', 2));
end;

procedure TLspDefinitionRequestTests.TypeDefinitionLeadsToClass;
begin
  Assert.AreEqual('Haupt.pas 4:2', Targets(TLspDefinition.cTypeDefinitionMethod, 'GForm', 2));
end;

procedure TLspDefinitionRequestTests.NamespacesCompleteUnitNames;
begin
  Assert.AreEqual('', Targets(TLspDefinition.cDefinitionMethod, 'Forms', 1));
  FDefinition.Namespaces := ['System', 'Vcl'];
  Assert.AreEqual('Vcl.Forms.pas 0:0', Targets(TLspDefinition.cDefinitionMethod, 'Forms', 1));
end;

procedure TLspDefinitionRequestTests.FormFileLeadsToUnit;
var
  mParams: string;
  mReader: TDocumentReadText;
begin
  mParams := TLspRequestBench.Place(cFormFile, TTestSource.PositionOf(cForm, 'Knopf'), '');
  Assert.AreEqual('null', FBench.LocationsOf(TLspDefinition.cDefinitionMethod, mParams));
  mReader := FBench.Reader();
  FDefinition.ReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := mReader(AFileName, AText);
    end;
  Assert.AreEqual('Haupt.pas 5:4', FBench.LocationsOf(TLspDefinition.cDefinitionMethod, mParams));
end;

procedure TLspDefinitionRequestTests.UnknownDocumentIsNull;
begin
  Assert.AreEqual('null', FBench.ResultOf(TLspDefinition.cDefinitionMethod,
    TLspRequestBench.Place('C:\P\Fehlt.pas', TTextPosition.Create(0, 0), '')));
end;

procedure TLspDefinitionRequestTests.MissingFieldsAreInvalidParams;
var
  mExpected: string;
begin
  mExpected := TLspRequestBench.ErrorText(TJsonRpcErrorCode.cInvalidParams);
  Assert.AreEqual(mExpected, FBench.ResultOf(TLspDefinition.cDefinitionMethod, '[]'));
  Assert.AreEqual(mExpected, FBench.ResultOf(TLspDefinition.cDefinitionMethod,
    '{"position":{"line":0,"character":0}}'));
  Assert.AreEqual(mExpected, FBench.ResultOf(TLspDefinition.cTypeDefinitionMethod,
    '{"textDocument":{"uri":"file:///c%3A/P/Haupt.pas"}}'));
end;

initialization
  TDUnitX.RegisterTestFixture(TLspDefinitionTests);
  TDUnitX.RegisterTestFixture(TLspDefinitionRequestTests);

end.
