unit Atlas.Common.Semantics.References.Tests;

// Tests für die Referenzsuche (#29).

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.References;

type
  [TestFixture]
  TReferencesTests = class
  private
    FIndex: ISymbolIndex;
    FResolver: TNameResolver;
    function FindAt(const AMarker: string; ADeclaration: Boolean): TArray<TReferenceLocation>;
    function Describe(const ALocations: TArray<TReferenceLocation>): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure FindsUsesAcrossUnits;
    [Test]
    procedure WithoutDeclaration;
    [Test]
    procedure IncludesFormReferences;
    [Test]
    procedure ReadsDfmEventsAndObjects;
    [Test]
    procedure NothingOutsideIdentifiers;
    /// <summary>Viele Vorkommen in einer Datei, Ergebnis vollständig und in Reihenfolge.</summary>
    [Test]
    procedure FindManyOccurrencesSameResult;
    /// <summary>Find pinnt Fremdbäume über dem Baum des Aufrufers und löst nur diese; danach
    /// ist der Baum des Aufrufers weiter gepinnt, ohne Aufrufer-Pin ist nichts mehr gepinnt.</summary>
    [Test]
    procedure FindResolverStaysPinnedAfterForeignTree;
    /// <summary>Jede Stelle trägt ihre Art (#2994): Aufrufe einer Methode, Typverweise, und beim Feld
    /// Schreiben, Lesen und die Übergabe an einen var-Parameter über die aufgelöste Signatur.</summary>
    [Test]
    procedure EachLocationCarriesAccess;
    /// <summary>Genau zwei Überladungen in einem Interface: Jede hat nur ihre eigene Deklaration und ihre
    /// Aufrufe; Umbenennen, das dieselben Stellen nimmt, lässt die andere stehen.</summary>
    [Test]
    procedure TwoInterfaceOverloadsStaySeparate;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Parser,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Dfm.FormModel,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Index.Accesses,
  Atlas.Tests.SourceText;

const
  cWerkzeugFile = 'C:\P\Werkzeug.pas';
  cWerkzeugDfm = 'C:\P\Werkzeug.dfm';
  cHauptFile = 'C:\P\Haupt.pas';

  cUnitWerkzeug =
    'unit Werkzeug;'#10 +                            // 0
    'interface'#10 +                                 // 1
    'type'#10 +                                      // 2
    '  TRechner = class'#10 +                        // 3
    '    function Summe(A, B: Integer): Integer;'#10 + // 4
    '  end;'#10 +                                    // 5
    'implementation'#10 +                            // 6
    '{$R *.dfm}'#10 +                                // 7
    'function TRechner.Summe(A, B: Integer): Integer;'#10 + // 8
    'begin'#10 +                                     // 9
    '  Result := A + B;'#10 +                        // 10
    'end;'#10 +                                      // 11
    'end.';

  cFormWerkzeug =
    'object Rechner: TRechner'#10 +
    '  OnSumme = Summe'#10 +
    '  object Summe: TButton'#10 +
    '    Caption = ''Summe'''#10 +
    '  end'#10 +
    'end';

  cUnitHaupt =
    'unit Haupt;'#10 +                               // 0
    'interface'#10 +                                 // 1
    'uses Werkzeug;'#10 +                            // 2
    'implementation'#10 +                            // 3
    'procedure Lauf;'#10 +                           // 4
    'var'#10 +                                       // 5
    '  R: TRechner;'#10 +                            // 6
    'begin'#10 +                                     // 7
    '  R.Summe(1, 2);'#10 +                          // 8
    '  R.Summe(R.Summe(3, 4), 5);'#10 +              // 9
    'end;'#10 +                                      // 10
    'end.';

{ TReferencesTests }

function TReferencesTests.FindAt(const AMarker: string; ADeclaration: Boolean): TArray<TReferenceLocation>;
var
  mTree: TSyntaxTree;
begin
  mTree := TPascalParser.Parse(cUnitHaupt);
  try
    Result := TReferences.Find(FResolver, FIndex, mTree,
      TReferenceSearch.Create(cHauptFile, TTestSource.PositionOf(cUnitHaupt, AMarker),
      ADeclaration, [cWerkzeugFile, cHauptFile],
      function(const AFileName: string; out AText: string): Boolean
      begin
        Result := True;
        if SameText(AFileName, cWerkzeugFile) then
        begin
          AText := cUnitWerkzeug;
        end
        else if SameText(AFileName, cWerkzeugDfm) then
        begin
          AText := cFormWerkzeug;
        end
        else
        begin
          Result := False;
        end;
      end));
  finally
    mTree.Free;
  end;
end;

function TReferencesTests.Describe(const ALocations: TArray<TReferenceLocation>): string;
var
  mLocation: TReferenceLocation;
begin
  Result := '';
  for mLocation in ALocations do
  begin
    Result := Result + Format('%s:%d:%d ', [ExtractFileName(mLocation.FileName), mLocation.Range.StartPos.Line,
      mLocation.Range.StartPos.Character]);
  end;
  Result := Trim(Result);
end;

procedure TReferencesTests.Setup;
begin
  FIndex := TSymbolIndex.Create;
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnitWerkzeug, cWerkzeugFile, nil));
  FResolver := TNameResolver.Create(FIndex);
end;

procedure TReferencesTests.TearDown;
begin
  FResolver.Free;
  FIndex := nil;
end;

procedure TReferencesTests.FindsUsesAcrossUnits;
begin
  Assert.AreEqual('Haupt.pas:8:4 Haupt.pas:9:4 Haupt.pas:9:12 Werkzeug.pas:4:13 Werkzeug.pas:8:18 ' +
    'Werkzeug.dfm:1:12 Werkzeug.dfm:2:9', Describe(FindAt('Summe(1', True)));
end;

procedure TReferencesTests.WithoutDeclaration;
begin
  Assert.AreEqual('Haupt.pas:8:4 Haupt.pas:9:4 Haupt.pas:9:12 Werkzeug.pas:8:18 Werkzeug.dfm:1:12 Werkzeug.dfm:2:9',
    Describe(FindAt('Summe(1', False)));
end;

procedure TReferencesTests.IncludesFormReferences;
begin
  // Der Typname kommt in der .dfm als Klasse im Kopf vor (object Rechner: TRechner), nicht als Objektname; der
  // Kopf zählt mit, damit Umbenennen ihn ändert.
  Assert.AreEqual('Haupt.pas:6:5 Werkzeug.pas:3:2 Werkzeug.pas:8:9 Werkzeug.dfm:0:16',
    Describe(FindAt('TRechner;', True)));
end;

procedure TReferencesTests.ReadsDfmEventsAndObjects;
var
  mRanges: TArray<TTextRange>;
  mModel: TFormModel;
begin
  mModel := TFormModel.Create(cFormWerkzeug);
  try
    mRanges := mModel.Occurrences('summe');
  finally
    mModel.Free;
  end;
  Assert.AreEqual<NativeInt>(2, Length(mRanges));
  Assert.AreEqual(1, mRanges[0].StartPos.Line);
  Assert.AreEqual(12, mRanges[0].StartPos.Character);
  Assert.AreEqual(17, mRanges[0].EndPos.Character);
  Assert.AreEqual(2, mRanges[1].StartPos.Line);
  Assert.AreEqual(9, mRanges[1].StartPos.Character);
  // Strings und Eigenschaften ohne "On" zählen nicht.
  mModel := TFormModel.Create('object F: TF'#10'  Caption = Summe'#10'  Tag = Summe'#10'end');
  try
    Assert.AreEqual<NativeInt>(0, Length(mModel.Occurrences('Summe')));
  finally
    mModel.Free;
  end;
end;

procedure TReferencesTests.NothingOutsideIdentifiers;
begin
  Assert.AreEqual('', Describe(FindAt('begin', True)));
end;

procedure TReferencesTests.FindManyOccurrencesSameResult;
const
  cCount = 200;
var
  mText: string;
  mTree: TSyntaxTree;
  mFound: TArray<TReferenceLocation>;
  mIndex: Integer;
begin
  mText := 'unit Haupt;'#10'interface'#10'uses Werkzeug;'#10'implementation'#10'procedure Lauf;'#10'var'#10 +
    '  R: TRechner;'#10'begin'#10;
  for mIndex := 1 to cCount do
  begin
    mText := mText + '  R.Summe(1, 2);'#10;
  end;
  mText := mText + 'end;'#10'end.';
  mTree := TPascalParser.Parse(mText);
  try
    mFound := TReferences.Find(FResolver, FIndex, mTree,
      TReferenceSearch.Create(cHauptFile, TTextPosition.Create(8, 4), False,
      [cWerkzeugFile, cHauptFile, cWerkzeugFile],
      function(const AFileName: string; out AText: string): Boolean
      begin
        Result := SameText(AFileName, cWerkzeugFile);
        if Result then
        begin
          AText := cUnitWerkzeug;
        end;
      end));
  finally
    mTree.Free;
  end;
  // 200 Aufrufe und der Rumpf in Werkzeug.pas; die Deklaration fehlt (ADeclaration = False), doppelt
  // genannte Dateien zählen einmal.
  Assert.AreEqual(cCount + 1, Integer(Length(mFound)));
  for mIndex := 0 to cCount - 1 do
  begin
    Assert.AreEqual(cHauptFile, mFound[mIndex].FileName);
    Assert.AreEqual(8 + mIndex, mFound[mIndex].Range.StartPos.Line);
    Assert.AreEqual(4, mFound[mIndex].Range.StartPos.Character);
  end;
  Assert.AreEqual(cWerkzeugFile, mFound[cCount].FileName);
  Assert.AreEqual(8, mFound[cCount].Range.StartPos.Line);
end;

procedure TReferencesTests.FindResolverStaysPinnedAfterForeignTree;
var
  mTree: TSyntaxTree;
  mPinned, mAgain: TUnitIndex;
  mFound: TArray<TReferenceLocation>;
begin
  mTree := TPascalParser.Parse(cUnitHaupt);
  try
    FResolver.PinTree(mTree, cHauptFile);
    try
      mPinned := FResolver.ExtractedUnit(mTree, cHauptFile);
      mFound := TReferences.Find(FResolver, FIndex, mTree,
        TReferenceSearch.Create(cHauptFile, TTestSource.PositionOf(cUnitHaupt, 'Summe(1'), False,
        [cWerkzeugFile, cHauptFile],
        function(const AFileName: string; out AText: string): Boolean
        begin
          Result := SameText(AFileName, cWerkzeugFile);
          if Result then
          begin
            AText := cUnitWerkzeug;
          end;
        end));
      Assert.AreEqual('Haupt.pas:8:4 Haupt.pas:9:4 Haupt.pas:9:12 Werkzeug.pas:8:18', Describe(mFound));
      mAgain := FResolver.ExtractedUnit(mTree, cHauptFile);
      Assert.AreEqual<Pointer>(Pointer(mAgain.Symbols), Pointer(mPinned.Symbols));
    finally
      FResolver.UnpinTree;
    end;
    // Ohne Pin des Aufrufers bleibt nach Find nichts gepinnt.
    mFound := TReferences.Find(FResolver, FIndex, mTree,
      TReferenceSearch.Create(cHauptFile, TTestSource.PositionOf(cUnitHaupt, 'Summe(1'), True,
      [cHauptFile], nil));
    Assert.AreEqual(3, Integer(Length(mFound)));
  finally
    mTree.Free;
  end;
end;

/// <summary>Stellen in AFound als "Zeile:Spalte=Art", nur aus AFileName.</summary>
function DescribeAccess(const AFound: TArray<TReferenceLocation>; const AFileName: string): string;
var
  mLocation: TReferenceLocation;
begin
  Result := '';
  for mLocation in AFound do
  begin
    if SameText(mLocation.FileName, AFileName) then
    begin
      Result := Result + Format('%d:%d=%s ', [mLocation.Range.StartPos.Line, mLocation.Range.StartPos.Character,
        TIndexAccesses.Name(mLocation.Access)]);
    end;
  end;
  Result := Trim(Result);
end;

procedure TReferencesTests.EachLocationCarriesAccess;
const
  cZaehlerFile = 'C:\P\Zaehler.pas';
  cUnitZaehler =
    'unit Zaehler;'#10 +                               // 0
    'interface'#10 +                                   // 1
    'type'#10 +                                        // 2
    '  TZaehler = class'#10 +                          // 3
    '    FWert: Integer;'#10 +                         // 4
    '    procedure Erhoehe(var AWert: Integer);'#10 +  // 5
    '    procedure Lauf;'#10 +                         // 6
    '  end;'#10 +                                      // 7
    'implementation'#10 +                              // 8
    'procedure TZaehler.Erhoehe(var AWert: Integer);'#10 + // 9
    'begin'#10 +                                       // 10
    '  Inc(AWert);'#10 +                               // 11
    'end;'#10 +                                        // 12
    'procedure TZaehler.Lauf;'#10 +                    // 13
    'begin'#10 +                                       // 14
    '  FWert := 1;'#10 +                               // 15
    '  Self.Erhoehe(FWert);'#10 +                      // 16
    '  if FWert > 0 then'#10 +                         // 17
    '    Inc(FWert);'#10 +                             // 18
    'end;'#10 +                                        // 19
    'end.';
var
  mTree: TSyntaxTree;
  mFound: TArray<TReferenceLocation>;
  mReadText: TReferenceReadText;
begin
  mReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := SameText(AFileName, cWerkzeugFile);
      if Result then
      begin
        AText := cUnitWerkzeug;
      end;
    end;
  // Aufrufe der Methode; die Köpfe sind keine Zugriffe.
  Assert.AreEqual('8:4=call 9:4=call 9:12=call', DescribeAccess(FindAt('Summe(1', False), cHauptFile));
  // Der Typ als Typangabe der Variablen.
  Assert.AreEqual('6:5=type', DescribeAccess(FindAt('TRechner;', False), cHauptFile));
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnitZaehler, cZaehlerFile, nil));
  mTree := TSyntaxTreeCache.Parse(cUnitZaehler);
  try
    mFound := TReferences.Find(FResolver, FIndex, mTree,
      TReferenceSearch.Create(cZaehlerFile, TTextPosition.Create(15, 2), False, [cZaehlerFile], mReadText));
  finally
    mTree.Free;
  end;
  // Self.Erhoehe kennt nur die Namensauflösung: var-Parameter, also Adresse.
  Assert.AreEqual('15:2=write 16:15=address 17:5=read 18:8=write', DescribeAccess(mFound, cZaehlerFile));
end;

procedure TReferencesTests.TwoInterfaceOverloadsStaySeparate;
const
  cLagerFile = 'C:\P\Lager.pas';
  cUnitLager =
    'unit Lager;'#10 +                                  // 0
    'interface'#10 +                                    // 1
    'type'#10 +                                         // 2
    '  IStore = interface'#10 +                         // 3
    '    procedure Save(const AName: string); overload;'#10 + // 4
    '    procedure Save(AId: Integer); overload;'#10 +  // 5
    '  end;'#10 +                                       // 6
    'implementation'#10 +                               // 7
    'procedure Lauf(AStore: IStore);'#10 +              // 8
    'begin'#10 +                                        // 9
    '  AStore.Save(''a'');'#10 +                        // 10
    '  AStore.Save(1);'#10 +                            // 11
    'end;'#10 +                                         // 12
    'end.';
var
  mTree: TSyntaxTree;
  mReadText: TReferenceReadText;

  /// <summary>Zeilen der Verwendungen samt Deklaration zum Namen an AMarker.</summary>
  function LinesOf(const AMarker: string): string;
  var
    mLocation: TReferenceLocation;
  begin
    Result := '';
    for mLocation in TReferences.Find(FResolver, FIndex, mTree, TReferenceSearch.Create(cLagerFile,
      TTestSource.PositionOf(cUnitLager, AMarker), True, [cLagerFile], mReadText)) do
    begin
      Result := Result + IntToStr(mLocation.Range.StartPos.Line) + ' ';
    end;
  end;

begin
  mReadText := nil;
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnitLager, cLagerFile, nil));
  mTree := TSyntaxTreeCache.Parse(cUnitLager);
  try
    Assert.AreEqual('4 10 ', LinesOf('Save(const'));
    Assert.AreEqual('5 11 ', LinesOf('Save(AId'));
    Assert.AreEqual('4 10 ', LinesOf('Save(''a'));
    Assert.AreEqual('5 11 ', LinesOf('Save(1'));
  finally
    mTree.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TReferencesTests);

end.
