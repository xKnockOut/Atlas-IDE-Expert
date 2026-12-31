unit Atlas.IDE.Debugger.Debug.Internals.ExceptionAncestors.Tests;

// Tests für die Vorfahren einer Exception-Klasse laut Server (#838): Reihenfolge, Grenze, ohne Server bzw. Klasse
// und der Zwischenspeicher. Der Server ist eine Fälschung mit fester Vererbung.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Lsp.Contract,
  Atlas.IDE.Debugger.Debug.Contract.Exceptions,
  Atlas.IDE.Debugger.Debug.Internals.ExceptionAncestors;

type
  /// <summary>Gefälschter Server: Jede Klasse in Chain erbt von der nächsten.</summary>
  TAtlasClassQueryFake = class(TInterfacedObject, IAtlasExceptionClassQuery)
  public
    Chain: TArray<string>;
    /// <summary>Endlose Vererbung (jede Klasse erbt von sich).</summary>
    Endless: Boolean;
    /// <summary>LSP SymbolKind der Einträge.</summary>
    Kind: Integer;
    TimeoutMs: Cardinal;
    /// <summary>Einträge der Klasse nach AName.</summary>
    function After(const AName: string): TArray<TAtlasHierarchyItem>;
    function Symbols(const AClass: string; ATimeoutMs: Cardinal): TArray<TAtlasSymbol>;
    function Entries(const ASymbol: TAtlasSymbol): TArray<TAtlasHierarchyItem>;
    function Supertypes(const AItem: TAtlasHierarchyItem): TArray<TAtlasHierarchyItem>;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasExceptionAncestorsTests = class
  private
    FAncestors: TAtlasExceptionAncestors;
    FFake: TAtlasClassQueryFake;
    FQuery: IAtlasExceptionClassQuery;
    /// <summary>Gefragte Vorfahren von AClass, durch Komma getrennt.</summary>
    function Asked(const AClass: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure NearestFirst;
    [Test]
    procedure WithoutServerOrClassEmpty;
    [Test]
    procedure StopsAtTheLimit;
    [Test]
    procedure RemembersUntilClear;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasClassQueryFake }

function TAtlasClassQueryFake.Symbols(const AClass: string; ATimeoutMs: Cardinal): TArray<TAtlasSymbol>;
var
  mName: string;
  mSymbol: TAtlasSymbol;
begin
  Result := nil;
  TimeoutMs := ATimeoutMs;
  for mName in Chain do
  begin
    mSymbol := Default(TAtlasSymbol);
    mSymbol.Name := mName;
    mSymbol.Kind := Kind;
    Result := Result + [mSymbol];
  end;
end;

function TAtlasClassQueryFake.Entries(const ASymbol: TAtlasSymbol): TArray<TAtlasHierarchyItem>;
var
  mItem: TAtlasHierarchyItem;
begin
  mItem := Default(TAtlasHierarchyItem);
  mItem.Name := ASymbol.Name;
  mItem.Kind := Kind;
  Result := [mItem];
end;

function TAtlasClassQueryFake.After(const AName: string): TArray<TAtlasHierarchyItem>;
var
  mIndex: Integer;
  mItem: TAtlasHierarchyItem;
begin
  Result := nil;
  for mIndex := 0 to High(Chain) - 1 do
  begin
    if Chain[mIndex] = AName then
    begin
      // Zuerst ein Interface: Atlas nimmt die erste Klasse.
      mItem := Default(TAtlasHierarchyItem);
      mItem.Name := 'IEtwas';
      Result := [mItem];
      mItem.Name := Chain[mIndex + 1];
      mItem.Kind := Kind;
      Result := Result + [mItem];
    end;
  end;
end;

function TAtlasClassQueryFake.Supertypes(const AItem: TAtlasHierarchyItem): TArray<TAtlasHierarchyItem>;
begin
  Result := After(AItem.Name);
  if Endless then
  begin
    Result := [AItem];
  end;
end;

{ TAtlasExceptionAncestorsTests }

function TAtlasExceptionAncestorsTests.Asked(const AClass: string): string;
begin
  Result := string.Join(',', FAncestors.Ask(AClass, FQuery));
end;

procedure TAtlasExceptionAncestorsTests.Setup;
begin
  FAncestors := TAtlasExceptionAncestors.Create;
  FFake := TAtlasClassQueryFake.Create;
  FQuery := FFake;
  FFake.Kind := TAtlasExceptionAncestors.cSymbolClass;
  FFake.Chain := ['EKunde', 'EBasis', 'Exception', 'TObject'];
end;

procedure TAtlasExceptionAncestorsTests.TearDown;
begin
  FQuery := nil;
  FFake := nil;
  FreeAndNil(FAncestors);
end;

procedure TAtlasExceptionAncestorsTests.NearestFirst;
begin
  Assert.AreEqual('EBasis,Exception,TObject', Asked('ekunde'));
  Assert.AreEqual('Exception,TObject', Asked('EBasis'));
  Assert.AreEqual(1000, Integer(FFake.TimeoutMs));
end;

procedure TAtlasExceptionAncestorsTests.WithoutServerOrClassEmpty;
begin
  Assert.AreEqual('', Asked('EFremd'));
  Assert.AreEqual(0, Integer(Length(FAncestors.Ask('EKunde', nil))));
  // Ein Symbol gleichen Namens, das keine Klasse ist.
  FFake.Kind := TAtlasExceptionAncestors.cSymbolClass + 1;
  Assert.AreEqual('', Asked('EKunde'));
end;

procedure TAtlasExceptionAncestorsTests.StopsAtTheLimit;
begin
  FFake.Endless := True;
  Assert.AreEqual(16, Integer(Length(FAncestors.Ask('EKunde', FQuery))));
end;

procedure TAtlasExceptionAncestorsTests.RemembersUntilClear;
var
  mList: TArray<string>;
begin
  Assert.IsFalse(FAncestors.TryGet('EKunde', mList));
  Asked('EKunde');
  Asked('EFremd');
  Assert.IsTrue(FAncestors.TryGet('EKUNDE', mList));
  Assert.AreEqual('EBasis,Exception,TObject', string.Join(',', mList));
  Assert.IsTrue(FAncestors.TryGet('EFremd', mList), 'Auch ein leeres Ergebnis ist gemerkt');
  Assert.AreEqual(0, Integer(Length(mList)));
  FAncestors.Clear;
  Assert.IsFalse(FAncestors.TryGet('EKunde', mList));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasExceptionAncestorsTests);

end.
