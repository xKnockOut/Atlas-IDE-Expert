unit Lsp.Adapters.DocumentHighlights.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Tests.LspRequests,
  Lsp.Adapters.DocumentHighlights;

type
  [TestFixture]
  TLspDocumentHighlightsTests = class
  private
    FIndex: ISymbolIndex;
    FResolver: TNameResolver;
    function Describe(const AMarker: string): string; overload;
    function Describe(const AMarker: string; AOccurrence: Integer): string; overload;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure MarksReadsWritesAndDeclaration;
    [Test]
    procedure SeparatesScopes;
    [Test]
    procedure MarksMethodDeclarationAndImplementation;
    [Test]
    procedure NothingOutsideIdentifiers;
    /// <summary>Mit vom Aufrufer gepinntem Baum dasselbe Ergebnis; der Pin bleibt danach.</summary>
    [Test]
    procedure HighlightsWithPinnedResolver;
  end;

  /// <summary>textDocument/documentHighlight über den Dispatcher.</summary>
  [TestFixture]
  TLspDocumentHighlightsRequestTests = class
  private
    FBench: TLspRequestBench;
    FHighlights: TLspDocumentHighlights;
    /// <summary>Vorkommen zum ersten AMarker in cSource als "Zeile:Spalte/Art"; Art wie im LSP: 1 Text, 2 Lesen,
    /// 3 Schreiben.</summary>
    function Found(const AMarker: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure IdentifierWithLspKinds;
    /// <summary>Auf einem Schlüsselwort dessen Block; ausgeschaltet in den Einstellungen der Datei nichts.</summary>
    [Test]
    procedure KeywordPairFollowsSettings;
    /// <summary>uses Forms gilt erst mit dem Namespace des Projekts als dieselbe Unit.</summary>
    [Test]
    procedure NamespacesCompleteUnitNames;
    [Test]
    procedure UnknownDocumentIsNull;
    [Test]
    procedure MissingFieldsAreInvalidParams;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.JSON,
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.Uris,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Parser,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Tests.SourceText,
  Atlas.Common.Configuration.TestSupport,
  Atlas.Common.Configuration.Contract,
  Lsp.Internals.Highlight.Settings,
  Lsp.Internals.SymbolHighlights;

const
  cHauptFile = 'C:\P\Haupt.pas';

  cSource =
    'unit Haupt;'#10 +                  // 0
    'interface'#10 +                    // 1
    'type'#10 +                         // 2
    '  TFoo = class'#10 +               // 3
    '    procedure Bar;'#10 +           // 4
    '  end;'#10 +                       // 5
    'implementation'#10 +               // 6
    'var Wert: Integer;'#10 +           // 7
    'procedure TFoo.Bar;'#10 +          // 8
    'var'#10 +                          // 9
    '  Zahl: Integer;'#10 +             // 10
    'begin'#10 +                        // 11
    '  Zahl := Wert;'#10 +              // 12
    '  Wert := Zahl + 1;'#10 +          // 13
    '  Bar;'#10 +                       // 14
    'end;'#10 +                         // 15
    'procedure Andere;'#10 +            // 16
    'var'#10 +                          // 17
    '  Zahl: Integer;'#10 +             // 18
    'begin'#10 +                        // 19
    '  Zahl := 2;'#10 +                 // 20
    'end;'#10 +                         // 21
    'end.';

{ TLspDocumentHighlightsTests }

// "Zeile:Spalte/Art" je Vorkommen, z. B. "7:4/T 12:10/R"; Art T, R oder W.
function TLspDocumentHighlightsTests.Describe(const AMarker: string): string;
begin
  Result := Describe(AMarker, 1);
end;

function TLspDocumentHighlightsTests.Describe(const AMarker: string; AOccurrence: Integer): string;
const
  cKinds: array[THighlightKind] of string = ('T', 'R', 'W');
var
  mTree: TSyntaxTree;
  mHighlight: TDocumentHighlight;
begin
  Result := '';
  mTree := TPascalParser.Parse(cSource);
  try
    for mHighlight in TSymbolHighlights.Highlights(FResolver, FIndex, mTree, 'C:\P\Haupt.pas',
      TTestSource.PositionOf(cSource, AMarker, AOccurrence)) do
    begin
      if Result <> '' then
      begin
        Result := Result + ' ';
      end;
      Result := Result + Format('%d:%d/%s', [mHighlight.Range.StartPos.Line, mHighlight.Range.StartPos.Character,
        cKinds[mHighlight.Kind]]);
    end;
  finally
    mTree.Free;
  end;
end;

procedure TLspDocumentHighlightsTests.Setup;
begin
  FIndex := TSymbolIndex.Create;
  FResolver := TNameResolver.Create(FIndex);
end;

procedure TLspDocumentHighlightsTests.TearDown;
begin
  FResolver.Free;
  FIndex := nil;
end;

procedure TLspDocumentHighlightsTests.MarksReadsWritesAndDeclaration;
begin
  Assert.AreEqual('7:4/T 12:10/R 13:2/W', Describe('Wert;'));
end;

procedure TLspDocumentHighlightsTests.SeparatesScopes;
begin
  Assert.AreEqual('10:2/T 12:2/W 13:10/R', Describe('Zahl := Wert'));
  Assert.AreEqual('18:2/T 20:2/W', Describe('Zahl := 2'));
end;

procedure TLspDocumentHighlightsTests.MarksMethodDeclarationAndImplementation;
begin
  Assert.AreEqual('4:14/T 8:15/R 14:2/R', Describe('Bar;', 3));
end;

procedure TLspDocumentHighlightsTests.NothingOutsideIdentifiers;
begin
  Assert.AreEqual('', Describe('begin'));
end;

procedure TLspDocumentHighlightsTests.HighlightsWithPinnedResolver;
var
  mTree: TSyntaxTree;
  mPinned: TUnitIndex;
  mFound: TArray<TDocumentHighlight>;
begin
  mTree := TPascalParser.Parse(cSource);
  try
    FResolver.PinTree(mTree, 'C:\P\Haupt.pas');
    try
      mPinned := FResolver.ExtractedUnit(mTree, 'C:\P\Haupt.pas');
      mFound := TSymbolHighlights.Highlights(FResolver, FIndex, mTree, 'C:\P\Haupt.pas',
        TTestSource.PositionOf(cSource, 'Wert;', 1));
      Assert.AreEqual(3, Integer(Length(mFound)));
      Assert.AreEqual(7, mFound[0].Range.StartPos.Line);
      Assert.AreEqual<THighlightKind>(THighlightKind.Text, mFound[0].Kind);
      Assert.AreEqual(12, mFound[1].Range.StartPos.Line);
      Assert.AreEqual<THighlightKind>(THighlightKind.Read, mFound[1].Kind);
      Assert.AreEqual(13, mFound[2].Range.StartPos.Line);
      Assert.AreEqual<THighlightKind>(THighlightKind.Write, mFound[2].Kind);
      Assert.AreEqual<Pointer>(Pointer(FResolver.ExtractedUnit(mTree, 'C:\P\Haupt.pas').Symbols),
        Pointer(mPinned.Symbols));
    finally
      FResolver.UnpinTree;
    end;
  finally
    mTree.Free;
  end;
  // Ohne äußeren Pin unverändert.
  Assert.AreEqual('7:4/T 12:10/R 13:2/W', Describe('Wert;'));
end;

{ TLspDocumentHighlightsRequestTests }

function TLspDocumentHighlightsRequestTests.Found(const AMarker: string): string;
var
  mResponse: TJSONObject;
  mItem: TJSONValue;
  mParts: TArray<string>;
begin
  mResponse := FBench.Ask(TLspDocumentHighlights.cMethod,
    TLspRequestBench.Place(cHauptFile, TTestSource.PositionOf(cSource, AMarker), ''));
  try
    mParts := nil;
    for mItem in mResponse.GetValue<TJSONArray>('result') do
    begin
      mParts := mParts + [Format('%d:%d/%d', [mItem.GetValue<Integer>('range.start.line'),
        mItem.GetValue<Integer>('range.start.character'), mItem.GetValue<Integer>('kind')])];
    end;
    Result := string.Join(' ', mParts);
  finally
    mResponse.Free;
  end;
end;

procedure TLspDocumentHighlightsRequestTests.Setup;
begin
  FBench := TLspRequestBench.Create;
  FBench.OpenUnit(cHauptFile, cSource);
  FHighlights := TLspDocumentHighlights.Create(FBench.Store, nil, FBench.Index);
  FHighlights.Attach(FBench.Dispatcher);
end;

procedure TLspDocumentHighlightsRequestTests.TearDown;
begin
  FBench.Free;
  FHighlights.Free;
end;

procedure TLspDocumentHighlightsRequestTests.IdentifierWithLspKinds;
begin
  Assert.AreEqual('7:4/1 12:10/2 13:2/3', Found('Wert;'));
end;

procedure TLspDocumentHighlightsRequestTests.KeywordPairFollowsSettings;
var
  mAskedUri: string;
begin
  Assert.AreEqual('11:0/1 15:0/1', Found('begin'));
  FHighlights.SettingsFor :=
    function(const AUri: string): TServerSettings
    begin
      mAskedUri := AUri;
      Result := SettingsOf('{"highlight": {"blockPairs": false}}');
    end;
  Assert.AreEqual('', Found('begin'));
  Assert.AreEqual(TDocumentUris.FromPath(cHauptFile), mAskedUri);
end;

procedure TLspDocumentHighlightsRequestTests.NamespacesCompleteUnitNames;
const
  cNutzerFile = 'C:\P\Nutzer.pas';
  cNutzer = 'unit Nutzer;'#10'interface'#10'uses Forms;'#10'implementation'#10'end.';
var
  mParams: string;
begin
  FBench.AddUnit('C:\L\Vcl.Forms.pas', 'unit Vcl.Forms;'#10'interface'#10'implementation'#10'end.');
  FBench.OpenUnit(cNutzerFile, cNutzer);
  mParams := TLspRequestBench.Place(cNutzerFile, TTestSource.PositionOf(cNutzer, 'Forms'), '');
  Assert.AreEqual('[]', FBench.ResultOf(TLspDocumentHighlights.cMethod, mParams));
  FHighlights.Namespaces := ['Vcl'];
  Assert.AreEqual('[{"range":{"start":{"line":2,"character":5},"end":{"line":2,"character":10}},"kind":2}]',
    FBench.ResultOf(TLspDocumentHighlights.cMethod, mParams));
end;

procedure TLspDocumentHighlightsRequestTests.UnknownDocumentIsNull;
begin
  Assert.AreEqual('null', FBench.ResultOf(TLspDocumentHighlights.cMethod,
    TLspRequestBench.Place('C:\P\Fehlt.pas', TTextPosition.Create(0, 0), '')));
end;

procedure TLspDocumentHighlightsRequestTests.MissingFieldsAreInvalidParams;
begin
  Assert.AreEqual(TLspRequestBench.ErrorText(TJsonRpcErrorCode.cInvalidParams),
    FBench.ResultOf(TLspDocumentHighlights.cMethod, '{"position":{"line":0,"character":0}}'));
end;

initialization
  TDUnitX.RegisterTestFixture(TLspDocumentHighlightsTests);
  TDUnitX.RegisterTestFixture(TLspDocumentHighlightsRequestTests);

end.
