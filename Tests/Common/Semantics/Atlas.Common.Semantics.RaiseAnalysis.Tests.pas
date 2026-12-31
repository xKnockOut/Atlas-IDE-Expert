unit Atlas.Common.Semantics.RaiseAnalysis.Tests;

// „Kann auslösen“ (#2598): Tiefe, Abfangen, Weiterreichen, Rekursion, XMLDoc, RTL-Tabelle, Grenzen.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.RaisedExceptions,
  Atlas.Common.Semantics.RaiseAnalysis;

type
  [TestFixture]
  TRaiseAnalysisTests = class
  private
    FIndex: ISymbolIndex;
    FResolver: TNameResolver;
    function SourceOf(ADepth: Integer): TRaiseSource;
    function RoutineNamed(const AName: string): TResolvedSymbol;
    function RaisesOf(const AName: string): TRaisedExceptions; overload;
    function RaisesOf(const AName: string; const ASource: TRaiseSource): TRaisedExceptions; overload;
    function Classes(const ARaises: TRaisedExceptions): string;
    function ItemOf(const ARaises: TRaisedExceptions; const AClassName: string): TRaisedException;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure RaiseInBodyHasLocation;
    [Test]
    procedure CallerTwoLevelsUpShowsPath;
    [Test]
    procedure HandledExceptionsAreLeftOut;
    [Test]
    procedure RaiseInHandlerPassesOn;
    [Test]
    procedure DepthLimitsLevels;
    [Test]
    procedure RecursionEndsOnce;
    [Test]
    procedure VirtualCallsAndPointersAreCounted;
    /// <summary>Virtuelle Aufrufe zählen nur; die Umsetzungen dafür zu suchen, kostet in großen Units Sekunden.
    /// </summary>
    [Test]
    procedure VirtualCallsSearchNoImplementations;
    [Test]
    procedure PointerCallWithoutParensIsCounted;
    /// <summary>Überladungen und gleichnamige lokale Routinen: Es zählt der eigene Rumpf.</summary>
    [Test]
    procedure OverloadsAndNestedNamesakesAreDistinct;
    [Test]
    procedure XmlDocOfCalleeCounts;
    [Test]
    procedure RoutineLimitTruncates;
    [Test]
    procedure CacheKeepsBodies;
    [Test]
    [Category('Benchmark')]
    procedure LongCallChainStaysWithinLimits;
    [Test]
    procedure RethrownBeforeGeneralHandler;
  end;

implementation

uses
  System.SysUtils,
  System.Diagnostics,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Tests.SourceText,
  Atlas.Tests.SymbolIndex;

const
  cRtlFile = 'C:\RTL\System.SysUtils.pas';
  cMainFile = 'C:\P\Lader.pas';
  cRtl =
    'unit System.SysUtils;'#10 +
    'interface'#10 +
    'type'#10 +
    '  Exception = class(TObject)'#10 +
    '  end;'#10 +
    '  EConvertError = class(Exception)'#10 +
    '  end;'#10 +
    'function StrToInt(const S: string): Integer;'#10 +
    'implementation'#10 +
    'function StrToInt(const S: string): Integer;'#10 +
    'begin'#10 +
    '  Result := 0;'#10 +
    'end;'#10 +
    'end.';
  cMain =
    'unit Lader;'#10 +
    'interface'#10 +
    'uses System.SysUtils;'#10 +
    'type'#10 +
    '  EBasis = class(Exception)'#10 +
    '  end;'#10 +
    '  EKonfig = class(EBasis)'#10 +
    '  end;'#10 +
    '  EDatei = class(EBasis)'#10 +
    '  end;'#10 +
    '  TLader = class'#10 +
    '  private'#10 +
    '    FZeiger: TProcedure;'#10 +
    '  public'#10 +
    '    procedure Lesen;'#10 +
    '    procedure Pruefen;'#10 +
    '    function Laden: Integer;'#10 +
    '    procedure Sicher;'#10 +
    '    procedure Weiter;'#10 +
    '    procedure Schlucken;'#10 +
    '    procedure Sieben;'#10 +
    '    procedure Rekursiv;'#10 +
    '    procedure Virt; virtual;'#10 +
    '    procedure Offen;'#10 +
    '    procedure Zeiger;'#10 +
    '    procedure Wirf(A: Integer); overload;'#10 +
    '    procedure Wirf(const A: string); overload;'#10 +
    '    procedure RuftText;'#10 +
    '    procedure InnenA;'#10 +
    '    procedure InnenB;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'procedure TLader.Lesen;'#10 +
    'begin'#10 +
    '  raise EDatei.Create(''Datei'');'#10 +
    'end;'#10 +
    'procedure TLader.Pruefen;'#10 +
    'begin'#10 +
    '  if FZeiger = nil then'#10 +
    '    raise EKonfig.CreateFmt(''%d'', [1]);'#10 +
    '  Lesen;'#10 +
    'end;'#10 +
    'function TLader.Laden: Integer;'#10 +
    'begin'#10 +
    '  Pruefen;'#10 +
    '  Result := StrToInt(''1'');'#10 +
    'end;'#10 +
    'procedure TLader.Sicher;'#10 +
    'begin'#10 +
    '  try'#10 +
    '    Pruefen;'#10 +
    '  except'#10 +
    '    on E: EDatei do'#10 +
    '      Exit;'#10 +
    '  end;'#10 +
    'end;'#10 +
    'procedure TLader.Weiter;'#10 +
    'begin'#10 +
    '  try'#10 +
    '    Lesen;'#10 +
    '  except'#10 +
    '    on E: EBasis do'#10 +
    '      raise;'#10 +
    '  end;'#10 +
    'end;'#10 +
    'procedure TLader.Schlucken;'#10 +
    'begin'#10 +
    '  try'#10 +
    '    Pruefen;'#10 +
    '  except'#10 +
    '  end;'#10 +
    'end;'#10 +
    'procedure TLader.Sieben;'#10 +
    'begin'#10 +
    '  try'#10 +
    '    Pruefen;'#10 +
    '  except'#10 +
    '    on E: EDatei do'#10 +
    '      raise;'#10 +
    '    on E: Exception do'#10 +
    '      Exit;'#10 +
    '  end;'#10 +
    'end;'#10 +
    'procedure TLader.Rekursiv;'#10 +
    'begin'#10 +
    '  Rekursiv;'#10 +
    '  raise EBasis.Create(''Rekursion'');'#10 +
    'end;'#10 +
    'procedure TLader.Virt;'#10 +
    'begin'#10 +
    '  raise EKonfig.Create(''Virt'');'#10 +
    'end;'#10 +
    'procedure TLader.Offen;'#10 +
    'begin'#10 +
    '  Virt;'#10 +
    '  FZeiger();'#10 +
    'end;'#10 +
    'procedure TLader.Zeiger;'#10 +
    'begin'#10 +
    '  FZeiger;'#10 +
    'end;'#10 +
    'procedure TLader.Wirf(A: Integer);'#10 +
    'begin'#10 +
    '  raise EDatei.Create(''Zahl'');'#10 +
    'end;'#10 +
    'procedure TLader.Wirf(const A: string);'#10 +
    'begin'#10 +
    '  raise EKonfig.Create(''Text'');'#10 +
    'end;'#10 +
    'procedure TLader.RuftText;'#10 +
    'begin'#10 +
    '  Wirf(''a'');'#10 +
    'end;'#10 +
    'procedure TLader.InnenA;'#10 +
    '  procedure Innen;'#10 +
    '  begin'#10 +
    '    raise EDatei.Create(''A'');'#10 +
    '  end;'#10 +
    'begin'#10 +
    '  Innen;'#10 +
    'end;'#10 +
    'procedure TLader.InnenB;'#10 +
    '  procedure Innen;'#10 +
    '  begin'#10 +
    '    raise EKonfig.Create(''B'');'#10 +
    '  end;'#10 +
    'begin'#10 +
    '  Innen;'#10 +
    'end;'#10 +
    'end.';

function ReadSource(const AFileName: string; out AText: string): Boolean;
begin
  AText := '';
  Result := True;
  if SameText(AFileName, cMainFile) then
  begin
    AText := cMain;
  end
  else if SameText(AFileName, cRtlFile) then
  begin
    AText := cRtl;
  end
  else
  begin
    Result := False;
  end;
end;

{ TRaiseAnalysisTests }

procedure TRaiseAnalysisTests.Setup;
var
  mRtl: TUnitIndex;
begin
  FIndex := TSymbolIndex.Create;
  mRtl := TIndexExtractor.ExtractText(cRtl, cRtlFile, nil);
  mRtl.Library_ := True;
  FIndex.AddUnit(mRtl);
  FIndex.AddUnit(TIndexExtractor.ExtractText(cMain, cMainFile, nil));
  FResolver := TNameResolver.Create(FIndex);
end;

procedure TRaiseAnalysisTests.TearDown;
begin
  FResolver.Free;
  FIndex := nil;
end;

function TRaiseAnalysisTests.SourceOf(ADepth: Integer): TRaiseSource;
begin
  Result := TRaiseSource.Create(FResolver, FIndex, ReadSource, nil, nil, ADepth);
end;

function TRaiseAnalysisTests.RoutineNamed(const AName: string): TResolvedSymbol;
var
  mLocation: TSymbolLocation;
  mUnit: TUnitIndex;
begin
  for mLocation in FIndex.FindSymbols(AName) do
  begin
    if (mLocation.Symbol.Kind in [TIndexSymbolKind.Method, TIndexSymbolKind.Routine]) and
      FIndex.FindUnit(mLocation.UnitName, mUnit) then
    begin
      Exit(TResolvedSymbol.FromIndex(mUnit, mLocation.Symbol));
    end;
  end;
  Assert.Fail('Routine fehlt: ' + AName);
  Result := TResolvedSymbol.Empty;
end;

function TRaiseAnalysisTests.RaisesOf(const AName: string; const ASource: TRaiseSource): TRaisedExceptions;
begin
  Result := TRaiseAnalysis.Collect(ASource, RoutineNamed(AName));
end;

function TRaiseAnalysisTests.RaisesOf(const AName: string): TRaisedExceptions;
begin
  Result := RaisesOf(AName, SourceOf(TRaiseAnalysis.cDefaultDepth));
end;

function TRaiseAnalysisTests.Classes(const ARaises: TRaisedExceptions): string;
var
  mItem: TRaisedException;
begin
  Result := '';
  for mItem in ARaises.Items do
  begin
    Result := Result + mItem.ClassName + ' ';
  end;
  Result := Trim(Result);
end;

function TRaiseAnalysisTests.ItemOf(const ARaises: TRaisedExceptions; const AClassName: string): TRaisedException;
var
  mItem: TRaisedException;
begin
  for mItem in ARaises.Items do
  begin
    if mItem.ClassName = AClassName then
    begin
      Exit(mItem);
    end;
  end;
  Assert.Fail('Klasse fehlt: ' + AClassName);
  Result := Default(TRaisedException);
end;

procedure TRaiseAnalysisTests.RaiseInBodyHasLocation;
var
  mRaises: TRaisedExceptions;
  mItem: TRaisedException;
begin
  mRaises := RaisesOf('Lesen');
  Assert.AreEqual('EDatei', Classes(mRaises));
  mItem := mRaises.Items[0];
  Assert.AreEqual<TRaiseOrigin>(TRaiseOrigin.Statement, mItem.Origin);
  Assert.AreEqual(0, Integer(Length(mItem.Path)));
  Assert.AreEqual(cMainFile, mItem.FileName);
  Assert.AreEqual(TTestSource.LineOf(cMain, 'raise EDatei'), mItem.Line);
  Assert.IsTrue(mRaises.IsComplete);
end;

procedure TRaiseAnalysisTests.CallerTwoLevelsUpShowsPath;
var
  mRaises: TRaisedExceptions;
  mItem: TRaisedException;
begin
  mRaises := RaisesOf('Laden');
  Assert.AreEqual('EConvertError EKonfig EDatei', Classes(mRaises));
  Assert.AreEqual('TLader.Lesen ← TLader.Pruefen ← Laden', mRaises.PathText(ItemOf(mRaises, 'EDatei')));
  Assert.AreEqual('TLader.Pruefen ← Laden', mRaises.PathText(ItemOf(mRaises, 'EKonfig')));
  mItem := ItemOf(mRaises, 'EConvertError');
  Assert.AreEqual<TRaiseOrigin>(TRaiseOrigin.Library_, mItem.Origin);
  Assert.AreEqual('System.SysUtils', mItem.UnitName);
  Assert.AreEqual(TTestSource.LineOf(cMain, 'StrToInt(''1'')'), mItem.Line);
end;

procedure TRaiseAnalysisTests.HandledExceptionsAreLeftOut;
var
  mRaises: TRaisedExceptions;
begin
  mRaises := RaisesOf('Sicher');
  Assert.AreEqual('EKonfig', Classes(mRaises));
  mRaises := RaisesOf('Schlucken');
  Assert.IsTrue(mRaises.IsEmpty);
  Assert.IsTrue(mRaises.IsEmpty);
end;

procedure TRaiseAnalysisTests.RaiseInHandlerPassesOn;
begin
  Assert.AreEqual('EDatei', Classes(RaisesOf('Weiter')));
end;

procedure TRaiseAnalysisTests.DepthLimitsLevels;
begin
  Assert.AreEqual('EConvertError', Classes(RaisesOf('Laden', SourceOf(1))));
  Assert.AreEqual('EConvertError EKonfig', Classes(RaisesOf('Laden', SourceOf(2))));
  Assert.AreEqual(TRaiseAnalysis.cMaxDepth, SourceOf(99).Depth);
  Assert.AreEqual(TRaiseAnalysis.cMinDepth, SourceOf(0).Depth);
end;

procedure TRaiseAnalysisTests.RecursionEndsOnce;
var
  mRaises: TRaisedExceptions;
begin
  mRaises := RaisesOf('Rekursiv');
  Assert.AreEqual('EBasis', Classes(mRaises));
  Assert.IsFalse(mRaises.Truncated);
end;

procedure TRaiseAnalysisTests.VirtualCallsAndPointersAreCounted;
var
  mRaises: TRaisedExceptions;
begin
  mRaises := RaisesOf('Offen');
  Assert.AreEqual('', Classes(mRaises));
  Assert.AreEqual(1, mRaises.Virtuals);
  Assert.AreEqual(1, mRaises.Pointers);
  Assert.IsFalse(mRaises.IsEmpty);
  Assert.IsFalse(mRaises.IsEmpty);
end;

procedure TRaiseAnalysisTests.VirtualCallsSearchNoImplementations;
var
  mCounting: TCountingIndex;
  mUnit: TUnitIndex;
begin
  mCounting := TCountingIndex.Create;
  FResolver.Free;
  FIndex := mCounting;
  FResolver := TNameResolver.Create(FIndex);
  mUnit := TIndexExtractor.ExtractText(cRtl, cRtlFile, nil);
  mUnit.Library_ := True;
  FIndex.AddUnit(mUnit);
  FIndex.AddUnit(TIndexExtractor.ExtractText(cMain, cMainFile, nil));
  Assert.AreEqual(1, RaisesOf('Offen').Virtuals);
  Assert.AreEqual(0, mCounting.Searches);
end;

procedure TRaiseAnalysisTests.PointerCallWithoutParensIsCounted;
begin
  Assert.AreEqual(1, RaisesOf('Zeiger').Pointers);
end;

procedure TRaiseAnalysisTests.OverloadsAndNestedNamesakesAreDistinct;
begin
  Assert.AreEqual('EKonfig', Classes(RaisesOf('RuftText')));
  Assert.AreEqual('EKonfig', Classes(RaisesOf('InnenB')));
end;

procedure TRaiseAnalysisTests.XmlDocOfCalleeCounts;
var
  mSource: TRaiseSource;
  mItem: TRaisedException;
begin
  mSource := SourceOf(TRaiseAnalysis.cDefaultDepth);
  mSource.Docs :=
    function(const ASymbol: TResolvedSymbol): TArray<string>
    begin
      Result := nil;
      if SameText(ASymbol.Name, 'Pruefen') then
      begin
        Result := TArray<string>.Create('EDoku');
      end;
    end;
  mItem := ItemOf(RaisesOf('Laden', mSource), 'EDoku');
  Assert.AreEqual<TRaiseOrigin>(TRaiseOrigin.XmlDoc, mItem.Origin);
  Assert.AreEqual(TTestSource.LineOf(cMain, '  Pruefen;'), mItem.Line);
end;

procedure TRaiseAnalysisTests.RoutineLimitTruncates;
var
  mSource: TRaiseSource;
  mRaises: TRaisedExceptions;
begin
  mSource := SourceOf(TRaiseAnalysis.cDefaultDepth);
  mSource.MaxRoutines := 1;
  mRaises := RaisesOf('Laden', mSource);
  Assert.IsTrue(mRaises.Truncated);
  Assert.AreEqual('EConvertError', Classes(mRaises));
end;

procedure TRaiseAnalysisTests.CacheKeepsBodies;
var
  mCache: TRaiseCache;
  mSource: TRaiseSource;
begin
  mCache := TRaiseCache.Create;
  try
    mSource := TRaiseSource.Create(FResolver, FIndex, ReadSource, nil, mCache, TRaiseAnalysis.cDefaultDepth);
    Assert.AreEqual('EConvertError EKonfig EDatei', Classes(RaisesOf('Laden', mSource)));
    Assert.AreEqual(3, Integer(mCache.Count));
    Assert.AreEqual('EConvertError EKonfig EDatei', Classes(RaisesOf('Laden', mSource)));
    Assert.AreEqual(3, Integer(mCache.Count));
  finally
    mCache.Free;
  end;
end;

procedure TRaiseAnalysisTests.LongCallChainStaysWithinLimits;
const
  cCount = 400;
var
  mText: string;
  mIndex: Integer;
  mChainIndex: ISymbolIndex;
  mResolver: TNameResolver;
  mSource: TRaiseSource;
  mClock: TStopwatch;
  mUnit: TUnitIndex;
  mRaises: TRaisedExceptions;
begin
  // Jede Routine ruft die nächste zweimal auf; erst die letzte löst aus.
  mText := 'unit Kette;'#10'interface'#10'type EEnde = class(TObject) end;'#10;
  for mIndex := 0 to cCount do
  begin
    mText := mText + Format('procedure R%d;'#10, [mIndex]);
  end;
  mText := mText + 'implementation'#10;
  for mIndex := cCount downto 0 do
  begin
    if mIndex = cCount then
    begin
      mText := mText + Format('procedure R%d;'#10'begin'#10'  raise EEnde.Create;'#10'end;'#10, [mIndex]);
    end
    else
    begin
      mText := mText + Format('procedure R%d;'#10'begin'#10'  R%d;'#10'  R%d;'#10'end;'#10,
        [mIndex, mIndex + 1, mIndex + 1]);
    end;
  end;
  mText := mText + 'end.';
  mChainIndex := TSymbolIndex.Create;
  mUnit := TIndexExtractor.ExtractText(mText, 'C:\P\Kette.pas', nil);
  mChainIndex.AddUnit(mUnit);
  mResolver := TNameResolver.Create(mChainIndex);
  try
    mSource := TRaiseSource.Create(mResolver, mChainIndex,
      function(const AFileName: string; out AFileText: string): Boolean
      begin
        AFileText := mText;
        Result := True;
      end, nil, nil, TRaiseAnalysis.cMaxDepth);
    mClock := TStopwatch.StartNew;
    mRaises := TRaiseAnalysis.Collect(mSource, TResolvedSymbol.FromIndex(mUnit,
      mChainIndex.FindSymbols('R0')[0].Symbol));
    Assert.IsTrue(mClock.ElapsedMilliseconds < 3000, Format('%d ms', [mClock.ElapsedMilliseconds]));
    Assert.AreEqual('', Classes(mRaises));
    Assert.IsTrue(mRaises.IsComplete);
  finally
    mResolver.Free;
  end;
end;

procedure TRaiseAnalysisTests.RethrownBeforeGeneralHandler;
begin
  // #4597: EDatei reicht der erste Handler weiter, der allgemeine fängt nur den Rest.
  Assert.AreEqual('EDatei', Classes(RaisesOf('Sieben')));
end;

end.
