unit Lsp.Internals.Completion.Flow.Tests;

// Tests der Vervollständigung mit dem Verlauf der Routine (#3248): freigegeben, Result, im Konstruktor angelegte
// Felder, Owner, zuletzt verwendet, nil-Zweig (Lsp.Internals.Completion.Flow, Lsp.Internals.Completion.TypeFit).

interface

uses
  DUnitX.TestFramework,
  Lsp.Adapters.Completion.TestSupport;

type
  [TestFixture]
  TLspCompletionFlowTests = class(TLspCompletionTestCase)
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>#3249: Nach Free, FreeAndNil und := nil steht der Wert hinter den übrigen passenden und trägt
    /// „freigegeben“; eine neue Zuweisung hebt das auf.</summary>
    [Test]
    procedure ReleasedValueGoesLast;
    /// <summary>#3250: Bei "Result := " steht die angelegte lokale Variable vor einer anderen passenden.</summary>
    [Test]
    procedure ResultPrefersCreatedLocal;
    /// <summary>#3251: Im Konstruktor angelegtes Feld gilt in anderen Methoden als belegt, nicht im Destruktor,
    /// nicht nach FreeAndNil und nicht für ein anderes Feld.</summary>
    [Test]
    procedure ConstructorFieldCountsAsAssigned;
    /// <summary>#3253: Unter den passenden zuerst die zuletzt verwendeten.</summary>
    [Test]
    procedure RecentValuesFirst;
    /// <summary>#3255: Im Zweig "if X = nil then X := " bzw. "if not Assigned(X) then" gilt X nicht als belegt.
    /// </summary>
    [Test]
    procedure NilGuardPutsCreateFirst;
    /// <summary>#3252: Klammer hinter .Create nur, wenn der Konstruktor Parameter hat.</summary>
    [Test]
    procedure CreateParametersFollowConstructor;
    /// <summary>#3252: Bei "TButton.Create(" in einer Methode einer Komponente Self vorn, nil als eigener Eintrag.
    /// </summary>
    [Test]
    procedure OwnerOffersSelfAndNil;
    /// <summary>#3254: Tippen von "try" in der Zeile nach "X := TK.Create;" bietet try…finally mit Free an; nicht
    /// bei Result.</summary>
    [Test]
    procedure TypedTryOffersGuard;
    /// <summary>JSON schreibt data.released, data.recentUse und data.createdHere.</summary>
    [Test]
    procedure FlowMarksInJson;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Completion.Request,
  Atlas.Common.Completion.Contract,
  Lsp.Internals.Completion.Lists,
  Lsp.Internals.Completion.Postfix,
  Lsp.Internals.Completion.Guard,
  Lsp.Internals.CompletionJson;

const
  cFlowBasis =
    'unit Basis;'#13#10'interface'#13#10'type'#13#10 +
    '  TListe = class abstract'#13#10'  end;'#13#10 +
    '  TStringListe = class(TListe)'#13#10'  end;'#13#10 +
    '  TLeer = class(TListe)'#13#10'  public'#13#10'    constructor Create;'#13#10'  end;'#13#10 +
    '  TComponent = class'#13#10'  public'#13#10'    constructor Create(AOwner: TComponent); virtual;'#13#10 +
    '  end;'#13#10 +
    '  TButton = class(TComponent)'#13#10'  end;'#13#10 +
    'procedure Nimm(AListe: TListe);'#13#10 +
    'implementation'#13#10'end.';

/// <summary>Vervollständigung an AMarker (erstes Vorkommen) in Haupt (uses Basis) mit dem Quelltext ACode hinter
/// implementation; Text, Baum und Index wie im Server.</summary>
function FlowItems(const AIndex: ISymbolIndex; const AInterface, ACode, AMarker: string): TCompletionItems;
var
  mText: string;
  mTree: TSyntaxTree;
  mResolver: TNameResolver;
  mRequest: TCompletionRequest;
  mPostfix: TPostfixOptions;
begin
  AIndex.AddUnit(TIndexExtractor.ExtractText(cFlowBasis, 'C:\P\Basis.pas', nil));
  mText := 'unit Haupt;'#13#10'interface'#13#10'uses Basis;'#13#10 + AInterface + 'implementation'#13#10 + ACode +
    #13#10'end.';
  AIndex.AddUnit(TIndexExtractor.ExtractText(mText, cHauptFile, nil));
  mTree := TSyntaxTreeCache.Parse(mText);
  try
    mResolver := TNameResolver.Create(AIndex);
    try
      mRequest := TCompletionRequest.Create(mText, cHauptFile, PositionOf(mText, AMarker));
      try
        mRequest.Tree := mTree;
        mRequest.Resolver := mResolver;
        mRequest.Index := AIndex;
        mRequest.Matching := TCompletionMatching.Prefix;
        mPostfix := TPostfixOptions.Default;
        mPostfix.Enabled := False;
        Result := TCompletionLists.Collect(mRequest, mPostfix, nil);
      finally
        mRequest.Free;
      end;
    finally
      mResolver.Free;
    end;
  finally
    mTree.Free;
  end;
end;

/// <summary>Rumpf von "procedure Teste" mit lokalen L, A, B, C: TListe.</summary>
function Teste(const ABody: string): string;
begin
  Result := 'procedure Teste;'#13#10'var'#13#10'  L, A, B, C: TListe;'#13#10'begin'#13#10'  ' + ABody + #13#10 +
    'end;';
end;

/// <summary>Eintrag AName aus AItems (der erste); ohne ihn schlägt der Test fehl.</summary>
function ItemNamed(const AItems: TCompletionItems; const AName: string): TCompletionItem;
begin
  if not FindItem(AItems, AName, Result) then
  begin
    Assert.Fail('Eintrag fehlt: ' + AName);
  end;
end;

procedure TLspCompletionFlowTests.ReleasedValueGoesLast;
var
  mItems: TCompletionItems;
begin
  mItems := FlowItems(FIndex, '', Teste('A := TStringListe.Create; B := TStringListe.Create; A.Free; L := '),
    'Free; L := ');
  Assert.IsTrue(ItemNamed(mItems, 'A').Released, 'Free');
  Assert.IsTrue(ItemNamed(mItems, 'A').FitsLoosely, 'Free: lose');
  Assert.IsFalse(ItemNamed(mItems, 'B').Released, 'B');
  Assert.IsTrue(ItemPos(mItems, 'B') < ItemPos(mItems, 'A'), 'B vor A');
  mItems := FlowItems(FIndex, '', Teste('A := TStringListe.Create; FreeAndNil(A); L := '), '(A); L := ');
  Assert.IsTrue(ItemNamed(mItems, 'A').Released, 'FreeAndNil');
  mItems := FlowItems(FIndex, '', Teste('A := TStringListe.Create; A := nil; L := '), 'nil; L := ');
  Assert.IsTrue(ItemNamed(mItems, 'A').Released, ':= nil');
  mItems := FlowItems(FIndex, '', Teste('A.Free; A := TStringListe.Create; L := '), 'Create; L := ');
  Assert.IsFalse(ItemNamed(mItems, 'A').Released, 'neu angelegt');
end;

procedure TLspCompletionFlowTests.ResultPrefersCreatedLocal;
const
  cCode = 'function Baue(P: TListe): TListe;'#13#10'var'#13#10'  A, B: TListe;'#13#10'begin'#13#10 +
    '  A := TStringListe.Create;'#13#10'  B := P;'#13#10'  Result := '#13#10'end;';
var
  mItems: TCompletionItems;
begin
  mItems := FlowItems(FIndex, '', cCode, 'Result := ');
  Assert.IsTrue(ItemNamed(mItems, 'A').CreatedHere, 'angelegt');
  Assert.IsFalse(ItemNamed(mItems, 'B').CreatedHere, 'zugewiesen');
  Assert.IsTrue(ItemPos(mItems, 'A') < ItemPos(mItems, 'B'), 'A vor B');
  // Anderes Ziel als Result: keine Markierung.
  mItems := FlowItems(FIndex, '', Teste('A := TStringListe.Create; L := '), 'Create; L := ');
  Assert.IsFalse(ItemNamed(mItems, 'A').CreatedHere, 'nicht Result');
end;

procedure TLspCompletionFlowTests.ConstructorFieldCountsAsAssigned;
const
  cInterface = 'type'#13#10'  TK = class'#13#10'    FList: TListe;'#13#10'    FAndere: TListe;'#13#10 +
    '    constructor Create;'#13#10'    destructor Destroy; override;'#13#10'    procedure Run;'#13#10 +
    '    procedure Leere;'#13#10'    procedure Andere;'#13#10'  end;'#13#10;
  cCode = 'constructor TK.Create;'#13#10'begin'#13#10'  FList := TStringListe.Create;'#13#10'end;'#13#10 +
    'destructor TK.Destroy;'#13#10'begin'#13#10'  FList.Free;'#13#10'  FList := '#13#10'end;'#13#10 +
    'procedure TK.Run;'#13#10'begin'#13#10'  Self.FList := '#13#10'end;'#13#10 +
    'procedure TK.Leere;'#13#10'begin'#13#10'  FreeAndNil(FList);'#13#10'  FList := '#13#10'end;'#13#10 +
    'procedure TK.Andere;'#13#10'begin'#13#10'  FAndere := '#13#10'end;';
begin
  Assert.IsTrue(ItemNamed(FlowItems(FIndex, cInterface, cCode, 'Self.FList := '), 'TStringListe').FitsLate,
    'andere Methode');
  Assert.IsFalse(ItemNamed(FlowItems(FIndex, cInterface, cCode, 'Free;'#13#10'  FList := '), 'TStringListe')
    .FitsLate, 'Destruktor');
  Assert.IsFalse(ItemNamed(FlowItems(FIndex, cInterface, cCode, '(FList);'#13#10'  FList := '), 'TStringListe')
    .FitsLate, 'FreeAndNil');
  Assert.IsFalse(ItemNamed(FlowItems(FIndex, cInterface, cCode, 'FAndere := '), 'TStringListe').FitsLate,
    'anderes Feld');
end;

procedure TLspCompletionFlowTests.RecentValuesFirst;
var
  mItems: TCompletionItems;
begin
  mItems := FlowItems(FIndex, '', Teste('Nimm(A); Nimm(C); Nimm(B); L := '), 'Nimm(B); L := ');
  Assert.AreEqual(1, ItemNamed(mItems, 'B').RecentUse, 'B');
  Assert.AreEqual(2, ItemNamed(mItems, 'C').RecentUse, 'C');
  Assert.AreEqual(3, ItemNamed(mItems, 'A').RecentUse, 'A');
  Assert.IsTrue(ItemPos(mItems, 'B') < ItemPos(mItems, 'C'), 'B vor C');
  Assert.IsTrue(ItemPos(mItems, 'C') < ItemPos(mItems, 'A'), 'C vor A');
  Assert.IsTrue(ItemPos(mItems, 'A') < ItemPos(mItems, 'TStringListe'), 'Werte vor Typen');
end;

procedure TLspCompletionFlowTests.NilGuardPutsCreateFirst;
begin
  Assert.IsTrue(ItemNamed(FlowItems(FIndex, '', Teste('L := TStringListe.Create; L := '), 'Create; L := '),
    'TStringListe').FitsLate, 'ohne Prüfung');
  Assert.IsFalse(ItemNamed(FlowItems(FIndex, '', Teste('L := TStringListe.Create; if L = nil then L := '),
    'then L := '), 'TStringListe').FitsLate, '= nil');
  Assert.IsFalse(ItemNamed(FlowItems(FIndex, '',
    Teste('L := TStringListe.Create; if not Assigned(L) then begin L := '), 'begin L := '), 'TStringListe').FitsLate,
    'not Assigned');
end;

procedure TLspCompletionFlowTests.CreateParametersFollowConstructor;
const
  cCode = 'procedure Teste;'#13#10'var'#13#10'  L: TListe;'#13#10'  K: TComponent;'#13#10'begin'#13#10 +
    '  L := TLe'#13#10'  K := TBu'#13#10'end;';
var
  mItem: TCompletionItem;
begin
  mItem := ItemNamed(FlowItems(FIndex, '', cCode, 'L := TLe'), 'TLeer');
  Assert.AreEqual('TLeer.Create', mItem.InsertText);
  Assert.IsFalse(mItem.HasParameters, 'ohne Parameter');
  mItem := ItemNamed(FlowItems(FIndex, '', cCode, 'K := TBu'), 'TButton');
  Assert.AreEqual('TButton.Create', mItem.InsertText);
  Assert.IsTrue(mItem.HasParameters, 'geerbter Konstruktor mit Owner');
end;

procedure TLspCompletionFlowTests.OwnerOffersSelfAndNil;
const
  cInterface = 'type'#13#10'  TForm1 = class(TComponent)'#13#10'    FKnopf: TButton;'#13#10 +
    '    procedure Baue;'#13#10'  end;'#13#10;
  cCode = 'procedure TForm1.Baue;'#13#10'var'#13#10'  Fremd: TComponent;'#13#10'begin'#13#10 +
    '  FKnopf := TButton.Create('#13#10'end;';
var
  mItems: TCompletionItems;
begin
  mItems := FlowItems(FIndex, cInterface, cCode, 'TButton.Create(');
  Assert.IsTrue(ItemNamed(mItems, 'Self').Fits, 'Self passt');
  Assert.AreEqual(0, ItemPos(mItems, 'Self'), 'Self vorn: ' + ItemNames(mItems));
  Assert.IsTrue(ItemPos(mItems, 'nil') > 0, 'nil als Eintrag');
  Assert.IsTrue(ItemPos(mItems, 'Self') < ItemPos(mItems, 'Fremd'), 'Self vor anderen Komponenten');
end;

/// <summary>Absicherung beim Tippen von "try" an AMarker in Haupt mit ACode hinter implementation.</summary>
function TryItems(const AIndex: ISymbolIndex; const ACode, AMarker: string): TCompletionItems;
var
  mText: string;
  mTree: TSyntaxTree;
  mResolver: TNameResolver;
  mRequest: TCompletionRequest;
begin
  AIndex.AddUnit(TIndexExtractor.ExtractText(cFlowBasis, 'C:\P\Basis.pas', nil));
  mText := 'unit Haupt;'#13#10'interface'#13#10'uses Basis;'#13#10'implementation'#13#10 + ACode + #13#10'end.';
  mTree := TSyntaxTreeCache.Parse(mText);
  try
    mResolver := TNameResolver.Create(AIndex);
    try
      mRequest := TCompletionRequest.Create(mText, cHauptFile, PositionOf(mText, AMarker));
      try
        mRequest.Tree := mTree;
        mRequest.Resolver := mResolver;
        mRequest.Index := AIndex;
        TCompletionGuard.TypedTryItems(mRequest, Result);
      finally
        mRequest.Free;
      end;
    finally
      mResolver.Free;
    end;
  finally
    mTree.Free;
  end;
end;

procedure TLspCompletionFlowTests.TypedTryOffersGuard;
var
  mItems: TCompletionItems;
  mItem: TCompletionItem;
begin
  mItems := TryItems(FIndex, Teste('A := TStringListe.Create;'#13#10'  tr'), '  tr');
  Assert.AreEqual(1, Integer(Length(mItems.Items)), 'Vorlage');
  mItem := mItems.Items[0];
  Assert.AreEqual('try', mItem.FilterText);
  Assert.IsTrue(mItem.HasTextEdit);
  Assert.IsTrue(Pos('A.Free;', mItem.TextEdit.NewText) > 0, mItem.TextEdit.NewText);
  Assert.IsTrue(Pos('try', mItem.TextEdit.NewText) > 0, mItem.TextEdit.NewText);
  Assert.AreEqual(mItem.TextEdit.Range.StartPos.Line + 1, mItem.TextEdit.Range.EndPos.Line, 'Zeile mit try ersetzt');
  Assert.AreEqual(4, mItem.TextEdit.Range.EndPos.Character, 'bis zum Zeilenende');
  // Result wird zurückgegeben: try…except mit Result.Free und raise, kein finally.
  mItems := TryItems(FIndex, 'function Baue: TListe;'#13#10'begin'#13#10'  Result := TStringListe.Create;' +
    #13#10'  tr'#13#10'end;', '  tr');
  Assert.AreEqual(1, Integer(Length(mItems.Items)), 'Result');
  mItem := mItems.Items[0];
  Assert.AreEqual(#13#10'  try'#13#10'    $0'#13#10'  except'#13#10'    Result.Free;'#13#10'    raise;'#13#10 +
    '  end;', mItem.TextEdit.NewText);
  Assert.AreEqual('newLine', mItem.Guard);
  // In einer Prozedur gibt es kein Result: keine Vorlage.
  mItems := TryItems(FIndex, 'procedure Baue;'#13#10'begin'#13#10'  Result := TStringListe.Create;' +
    #13#10'  tr'#13#10'end;', '  tr');
  Assert.AreEqual(0, Integer(Length(mItems.Items)), 'Prozedur');
  // Anderes Wort: keine Vorlage.
  mItems := TryItems(FIndex, Teste('A := TStringListe.Create;'#13#10'  Ab'), '  Ab');
  Assert.AreEqual(0, Integer(Length(mItems.Items)), 'kein try');
end;

procedure TLspCompletionFlowTests.FlowMarksInJson;
var
  mItem: TCompletionItem;
  mJson: TJSONArray;
  mData: TJSONObject;
begin
  mItem := Default(TCompletionItem);
  mItem.Name := 'A';
  mItem.Released := True;
  mItem.RecentUse := 2;
  mItem.CreatedHere := True;
  mJson := CompletionItemsToJson([mItem], 0);
  try
    mData := (mJson.Items[0] as TJSONObject).GetValue('data') as TJSONObject;
    Assert.IsTrue(mData.GetValue<Boolean>('released'));
    Assert.AreEqual(2, mData.GetValue<Integer>('recentUse'));
    Assert.IsTrue(mData.GetValue<Boolean>('createdHere'));
  finally
    mJson.Free;
  end;
end;

{ TLspCompletionFlowTests }

procedure TLspCompletionFlowTests.Setup;
begin
  Prepare;
end;

procedure TLspCompletionFlowTests.TearDown;
begin
  Release;
end;

initialization
  TDUnitX.RegisterTestFixture(TLspCompletionFlowTests);

end.
