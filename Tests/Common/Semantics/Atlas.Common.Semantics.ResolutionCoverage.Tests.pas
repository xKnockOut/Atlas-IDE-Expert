unit Atlas.Common.Semantics.ResolutionCoverage.Tests;

// Tests der Auflösungsgüte je Unit (#3958, TResolutionCensus und TResolutionCoverageAnalysis): Zahl der
// Verwendungen, eindeutig aufgelöst, unsicher, unaufgelöst, Gründe je Verwendung wie bei find_references.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.ResolutionCoverage;

type
  [TestFixture]
  TResolutionCensusTests = class
  private
    FIndex: ISymbolIndex;
    FResolver: TNameResolver;
    function CountOf(const AText, AFileName: string): TUnitResolution;
    function HitAt(const AText, AFileName, AMarker: string): TResolutionHit;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Alles auflösbar: jede Verwendung ist eindeutig, nichts unsicher oder unaufgelöst.</summary>
    [Test]
    procedure ResolvedUsagesAreSure;
    [Test]
    procedure WithMemberIsUnresolvedByWith;
    [Test]
    procedure VariantMemberHasUnknownType;
    [Test]
    procedure AmbiguousOverloadIsUncertain;
    [Test]
    procedure InactiveBranchIsUncertain;
    [Test]
    procedure MissingUnitIsNamed;
    [Test]
    procedure MemberOfTypeParameterIsGeneric;
    [Test]
    procedure UnknownNameWithoutMissingUnit;
    /// <summary>Summe der Gründe = unsicher + unaufgelöst; eindeutig + unsicher + unaufgelöst = Verwendungen.
    /// </summary>
    [Test]
    procedure ReasonsAddUpToUncertainAndUnresolved;
    /// <summary>Deklarationen, Schlüsselwörter, Self und Result sind keine Verwendung.</summary>
    [Test]
    procedure DeclarationsAreNoUsages;
    [Test]
    procedure TopReasonsAreTheMostFrequent;
    /// <summary>Was find_references für Zeige und Speichern als erschlossen meldet, ist hier nicht eindeutig, mit
    /// demselben Grund.</summary>
    [Test]
    procedure AgreesWithFindReferences;
    /// <summary>Feldnamen einer Record-Konstante sind Felder des Record-Typs (#3984); ein Feldname, den der Record
    /// nicht hat, bleibt unaufgelöst, auch wenn es eine gleichnamige Konstante gibt.</summary>
    [Test]
    procedure RecordConstantFieldsAreSure;
  end;

  [TestFixture]
  TResolutionCoverageAnalysisTests = class
  private
    FIndex: ISymbolIndex;
    function ReadText(const AFileName: string; out AText: string): Boolean;
    function Options: TResolutionCoverageOptions;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Schlechteste Unit zuerst; die Projektsumme ist die Summe der Units.</summary>
    [Test]
    procedure WorstUnitsFirstAndTotalsAddUp;
    [Test]
    procedure UnitFilterKeepsOneUnit;
    [Test]
    procedure LibraryUnitsOnlyWithScope;
    [Test]
    procedure UnreadableFileIsSkipped;
    /// <summary>Nach dem Abbruch kommt keine weitere Unit dran, und die Unit, während der er kam, zählt nicht.
    /// </summary>
    [Test]
    procedure CancelStopsBeforeNextUnit;
    /// <summary>2000 Units mit je zehn Verwendungen: ein Durchlauf, jede Unit einmal gelesen und geparst.</summary>
    [Test]
    [Category('Benchmark')]
    procedure TwoThousandUnitsStayFast;
  end;

implementation

uses
  Atlas.Common.Pascal.Contract,
  System.Diagnostics,
  System.Generics.Collections,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Parser,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Index.Coverage,
  Atlas.Common.Semantics.ReferenceConfidence,
  Atlas.Common.Semantics.References,
  Atlas.Tests.SourceText,
  Atlas.Common.Semantics.References.Settings;

const
  cBasisFile = 'C:\P\Basis.pas';
  cSauberFile = 'C:\P\Sauber.pas';
  cGemischtFile = 'C:\P\Gemischt.pas';
  cGenerischFile = 'C:\P\Generisch.pas';
  cBibFile = 'C:\Lib\Bib.pas';

  cUnitBasis =
    'unit Basis;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TKunde = class'#10 +
    '    Name: string;'#10 +
    '    procedure Speichern;'#10 +
    '  end;'#10 +
    'procedure Zeige(A: Integer); overload;'#10 +
    'procedure Zeige(const A: string); overload;'#10 +
    'implementation'#10 +
    'procedure TKunde.Speichern;'#10 +
    'begin'#10 +
    'end;'#10 +
    'procedure Zeige(A: Integer);'#10 +
    'begin'#10 +
    'end;'#10 +
    'procedure Zeige(const A: string);'#10 +
    'begin'#10 +
    'end;'#10 +
    'end.';

  cUnitSauber =
    'unit Sauber;'#10 +
    'interface'#10 +
    'uses Basis;'#10 +
    'implementation'#10 +
    'procedure Lauf(K: TKunde);'#10 +
    'begin'#10 +
    '  K.Speichern;'#10 +
    '  K.Name := ''x'';'#10 +
    'end;'#10 +
    'end.';

  cUnitGemischt =
    'unit Gemischt;'#10 +
    'interface'#10 +
    'uses Basis, Fehlt;'#10 +
    'implementation'#10 +
    'procedure Lauf(K: TKunde; V: Variant; U: TUnbekannt);'#10 +
    'begin'#10 +
    '  with U do'#10 +
    '    Wert := 1;'#10 +
    '  V.Machwas;'#10 +
    '  U.Tu;'#10 +
    '  Zeige(U);'#10 +
    '  {$IFDEF NIE}'#10 +
    '  K.Speichern;'#10 +
    '  {$ENDIF}'#10 +
    'end;'#10 +
    'end.';

  cUnitGenerisch =
    'unit Generisch;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TBox<T> = class'#10 +
    '    procedure Zeige(A: T);'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'procedure TBox<T>.Zeige(A: T);'#10 +
    'begin'#10 +
    '  A.Foo;'#10 +
    '  Unbekannt;'#10 +
    'end;'#10 +
    'end.';

  cUnitBib =
    'unit Bib;'#10 +
    'interface'#10 +
    'implementation'#10 +
    'procedure Hilfe;'#10 +
    'begin'#10 +
    '  Weg;'#10 +
    'end;'#10 +
    'end.';

function NewIndex: ISymbolIndex;
var
  mBib: TUnitIndex;
begin
  Result := TSymbolIndex.Create;
  Result.AddUnit(TIndexExtractor.ExtractText(cUnitBasis, cBasisFile, nil));
  Result.AddUnit(TIndexExtractor.ExtractText(cUnitSauber, cSauberFile, nil));
  Result.AddUnit(TIndexExtractor.ExtractText(cUnitGemischt, cGemischtFile, nil));
  Result.AddUnit(TIndexExtractor.ExtractText(cUnitGenerisch, cGenerischFile, nil));
  mBib := TIndexExtractor.ExtractText(cUnitBib, cBibFile, nil);
  mBib.Library_ := True;
  Result.AddUnit(mBib);
end;

{ TResolutionCensusTests }

procedure TResolutionCensusTests.Setup;
begin
  FIndex := NewIndex;
  FResolver := TNameResolver.Create(FIndex);
end;

procedure TResolutionCensusTests.TearDown;
begin
  FResolver.Free;
  FIndex := nil;
end;

function TResolutionCensusTests.CountOf(const AText, AFileName: string): TUnitResolution;
var
  mTree: TSyntaxTree;
begin
  mTree := TPascalParser.Parse(AText);
  try
    Result := TResolutionCensus.Count(FResolver, FIndex, TResolutionSource.Create(mTree, AFileName,
      TReferenceClassifier.InactiveOf(AText, TPascalSource.Default),
      TResolutionCensus.HasMissingUses(FIndex, AFileName, nil)));
  finally
    mTree.Free;
  end;
end;

function TResolutionCensusTests.HitAt(const AText, AFileName, AMarker: string): TResolutionHit;
var
  mTree: TSyntaxTree;
begin
  mTree := TPascalParser.Parse(AText);
  try
    Result := TResolutionCensus.Classify(FResolver, FIndex, TResolutionSource.Create(mTree, AFileName,
      TReferenceClassifier.InactiveOf(AText, TPascalSource.Default),
      TResolutionCensus.HasMissingUses(FIndex, AFileName, nil)),
      mTree.IdentifierAt(TTestSource.PositionOf(AText, AMarker)));
  finally
    mTree.Free;
  end;
end;

procedure TResolutionCensusTests.ResolvedUsagesAreSure;
var
  mCount: TUnitResolution;
begin
  mCount := CountOf(cUnitSauber, cSauberFile);
  Assert.IsTrue(mCount.Usages >= 6, IntToStr(mCount.Usages));
  Assert.AreEqual(mCount.Usages, mCount.Sure);
  Assert.AreEqual(0, mCount.Uncertain);
  Assert.AreEqual(0, mCount.Unresolved);
  Assert.AreEqual(Double(1), mCount.Share, 0.0001);
end;

procedure TResolutionCensusTests.WithMemberIsUnresolvedByWith;
var
  mHit: TResolutionHit;
begin
  mHit := HitAt(cUnitGemischt, cGemischtFile, 'Wert');
  Assert.AreEqual(Ord(TResolutionLevel.Unresolved), Ord(mHit.Level));
  Assert.AreEqual(Ord(TResolutionReason.WithStatement), Ord(mHit.Reason));
  Assert.AreEqual(1, CountOf(cUnitGemischt, cGemischtFile).Reasons[TResolutionReason.WithStatement]);
end;

procedure TResolutionCensusTests.VariantMemberHasUnknownType;
var
  mHit: TResolutionHit;
begin
  mHit := HitAt(cUnitGemischt, cGemischtFile, 'Machwas');
  Assert.AreEqual(Ord(TResolutionLevel.Unresolved), Ord(mHit.Level));
  Assert.AreEqual(Ord(TResolutionReason.UnknownType), Ord(mHit.Reason));
  Assert.AreEqual(1, CountOf(cUnitGemischt, cGemischtFile).Reasons[TResolutionReason.UnknownType]);
end;

procedure TResolutionCensusTests.AmbiguousOverloadIsUncertain;
var
  mHit: TResolutionHit;
begin
  mHit := HitAt(cUnitGemischt, cGemischtFile, 'Zeige(U)');
  Assert.AreEqual(Ord(TResolutionLevel.Uncertain), Ord(mHit.Level));
  Assert.AreEqual(Ord(TResolutionReason.Ambiguous), Ord(mHit.Reason));
  Assert.AreEqual(1, CountOf(cUnitGemischt, cGemischtFile).Reasons[TResolutionReason.Ambiguous]);
end;

procedure TResolutionCensusTests.InactiveBranchIsUncertain;
var
  mHit: TResolutionHit;
begin
  mHit := HitAt(cUnitGemischt, cGemischtFile, 'K.Speichern');
  Assert.AreEqual(Ord(TResolutionReason.InactiveBranch), Ord(mHit.Reason));
  Assert.AreEqual(Ord(TResolutionLevel.Uncertain), Ord(mHit.Level), 'K löst auch im Zweig auf');
  Assert.AreEqual(2, CountOf(cUnitGemischt, cGemischtFile).Reasons[TResolutionReason.InactiveBranch]);
end;

procedure TResolutionCensusTests.MissingUnitIsNamed;
var
  mHit: TResolutionHit;
begin
  mHit := HitAt(cUnitGemischt, cGemischtFile, 'Fehlt');
  Assert.AreEqual(Ord(TResolutionLevel.Unresolved), Ord(mHit.Level));
  Assert.AreEqual(Ord(TResolutionReason.MissingUnit), Ord(mHit.Reason));
  mHit := HitAt(cUnitGemischt, cGemischtFile, 'TUnbekannt');
  Assert.AreEqual(Ord(TResolutionReason.MissingUnit), Ord(mHit.Reason));
  // Mitglied einer Variablen, deren Typ aus der fehlenden Unit stammt.
  mHit := HitAt(cUnitGemischt, cGemischtFile, 'Tu;');
  Assert.AreEqual(Ord(TResolutionLevel.Unresolved), Ord(mHit.Level));
  Assert.AreEqual(Ord(TResolutionReason.MissingUnit), Ord(mHit.Reason));
end;

procedure TResolutionCensusTests.MemberOfTypeParameterIsGeneric;
var
  mHit: TResolutionHit;
begin
  mHit := HitAt(cUnitGenerisch, cGenerischFile, 'Foo');
  Assert.AreEqual(Ord(TResolutionLevel.Unresolved), Ord(mHit.Level));
  Assert.AreEqual(Ord(TResolutionReason.Generic), Ord(mHit.Reason));
end;

procedure TResolutionCensusTests.UnknownNameWithoutMissingUnit;
var
  mHit: TResolutionHit;
begin
  mHit := HitAt(cUnitGenerisch, cGenerischFile, 'Unbekannt;');
  Assert.AreEqual(Ord(TResolutionLevel.Unresolved), Ord(mHit.Level));
  Assert.AreEqual(Ord(TResolutionReason.UnknownName), Ord(mHit.Reason));
end;

procedure TResolutionCensusTests.ReasonsAddUpToUncertainAndUnresolved;
var
  mCount: TUnitResolution;
  mReason: TResolutionReason;
  mSum: Integer;
begin
  mCount := CountOf(cUnitGemischt, cGemischtFile);
  mSum := 0;
  for mReason := Low(TResolutionReason) to High(TResolutionReason) do
  begin
    Inc(mSum, mCount.Reasons[mReason]);
  end;
  Assert.AreEqual(mCount.Uncertain + mCount.Unresolved, mSum);
  Assert.AreEqual(mCount.Usages, mCount.Sure + mCount.Uncertain + mCount.Unresolved);
  Assert.IsTrue(mCount.Uncertain >= 3, IntToStr(mCount.Uncertain));
end;

procedure TResolutionCensusTests.DeclarationsAreNoUsages;
var
  mTree: TSyntaxTree;
  mSource: TResolutionSource;
begin
  mTree := TPascalParser.Parse(cUnitBasis);
  try
    mSource := TResolutionSource.Create(mTree, cBasisFile, nil, False);
    Assert.IsFalse(TResolutionCensus.IsUsage(FResolver, mSource,
      mTree.IdentifierAt(TTestSource.PositionOf(cUnitBasis, 'TKunde = class'))), 'Deklaration');
    Assert.IsTrue(TResolutionCensus.IsUsage(FResolver, mSource,
      mTree.IdentifierAt(TTestSource.PositionOf(cUnitBasis, 'Integer); overload'))), 'Typverweis');
  finally
    mTree.Free;
  end;
end;

procedure TResolutionCensusTests.TopReasonsAreTheMostFrequent;
var
  mCount: TUnitResolution;
  mTop: TArray<TResolutionReason>;
begin
  mCount := Default(TUnitResolution);
  mCount.Reasons[TResolutionReason.Ambiguous] := 2;
  mCount.Reasons[TResolutionReason.WithStatement] := 5;
  mCount.Reasons[TResolutionReason.Generic] := 1;
  mTop := mCount.TopReasons(2);
  Assert.AreEqual(2, Integer(Length(mTop)));
  Assert.AreEqual(Ord(TResolutionReason.WithStatement), Ord(mTop[0]));
  Assert.AreEqual(Ord(TResolutionReason.Ambiguous), Ord(mTop[1]));
  Assert.AreEqual(0, Integer(Length(Default(TUnitResolution).TopReasons(2))));
end;

function ReadSample(const AFileName: string; out AText: string): Boolean;
begin
  Result := True;
  if SameText(AFileName, cBasisFile) then
  begin
    AText := cUnitBasis;
  end
  else if SameText(AFileName, cGemischtFile) then
  begin
    AText := cUnitGemischt;
  end
  else
  begin
    Result := False;
  end;
end;

/// <summary>Grund, den find_references für das Symbol an AMarker in Basis in Gemischt nennt.</summary>
function ReferenceReasonIn(AResolver: TNameResolver; const AIndex: ISymbolIndex; const AMarker: string): string;
var
  mTree: TSyntaxTree;
  mSettings: TReferenceSettings;
  mLocation: TReferenceLocation;
begin
  Result := '';
  mSettings := TReferenceSettings.Default;
  mSettings.Inferred := True;
  mTree := TPascalParser.Parse(cUnitBasis);
  try
    for mLocation in TReferences.Find(AResolver, AIndex, mTree, TReferenceSearch.Create(cBasisFile,
      TTestSource.PositionOf(cUnitBasis, AMarker), False, [cBasisFile, cGemischtFile], ReadSample), mSettings,
      nil) do
    begin
      if SameText(mLocation.FileName, cGemischtFile) then
      begin
        Result := mLocation.Confidence.ReasonName;
      end;
    end;
  finally
    mTree.Free;
  end;
end;

procedure TResolutionCensusTests.AgreesWithFindReferences;
begin
  Assert.AreEqual('ambiguous', ReferenceReasonIn(FResolver, FIndex, 'Zeige(A: Integer); overload'));
  Assert.AreEqual(Ord(TResolutionReason.Ambiguous), Ord(HitAt(cUnitGemischt, cGemischtFile, 'Zeige(U)').Reason));
  Assert.AreEqual('inactiveBranch', ReferenceReasonIn(FResolver, FIndex, 'Speichern;'));
  Assert.AreEqual(Ord(TResolutionReason.InactiveBranch),
    Ord(HitAt(cUnitGemischt, cGemischtFile, 'Speichern').Reason));
end;

procedure TResolutionCensusTests.RecordConstantFieldsAreSure;
const
  cUnitTexte =
    'unit Texte;'#10'interface'#10'type'#10 +
    '  TText = record'#10'    De, En: string;'#10'  end;'#10 +
    '  TArt = (Eins, Zwei);'#10 +
    'const'#10 +
    '  Zahl = 1;'#10 +
    '  cTexte: array[TArt] of TText = ((De: ''a''; En: ''b''), (De: ''c''; Zahl: ''d''));'#10 +
    'implementation'#10'end.';
var
  mHit: TResolutionHit;
begin
  mHit := HitAt(cUnitTexte, 'C:\P\Texte.pas', 'En: ''b''');
  Assert.AreEqual(Ord(TResolutionLevel.Sure), Ord(mHit.Level));
  mHit := HitAt(cUnitTexte, 'C:\P\Texte.pas', 'Zahl: ''d''');
  Assert.AreEqual(Ord(TResolutionLevel.Unresolved), Ord(mHit.Level));
  Assert.AreEqual(Ord(TResolutionReason.UnknownName), Ord(mHit.Reason));
end;

{ TResolutionCoverageAnalysisTests }

procedure TResolutionCoverageAnalysisTests.Setup;
begin
  FIndex := NewIndex;
end;

procedure TResolutionCoverageAnalysisTests.TearDown;
begin
  FIndex := nil;
end;

function TResolutionCoverageAnalysisTests.ReadText(const AFileName: string; out AText: string): Boolean;
const
  cFiles: array[0..4] of string = (cBasisFile, cSauberFile, cGemischtFile, cGenerischFile, cBibFile);
  cTexts: array[0..4] of string = (cUnitBasis, cUnitSauber, cUnitGemischt, cUnitGenerisch, cUnitBib);
var
  mIndex: Integer;
begin
  for mIndex := Low(cFiles) to High(cFiles) do
  begin
    if SameText(AFileName, cFiles[mIndex]) then
    begin
      AText := cTexts[mIndex];
      Exit(True);
    end;
  end;
  Result := False;
end;

function TResolutionCoverageAnalysisTests.Options: TResolutionCoverageOptions;
begin
  Result := TResolutionCoverageOptions.Default;
  Result.ReadText := ReadText;
end;

procedure TResolutionCoverageAnalysisTests.WorstUnitsFirstAndTotalsAddUp;
var
  mResult: TResolutionCoverage;
  mItem: TUnitResolution;
  mUsages, mSure: Integer;
begin
  mResult := TResolutionCoverageAnalysis.Analyze(FIndex, Options);
  Assert.AreEqual(4, Integer(Length(mResult.Units)));
  Assert.AreEqual('Gemischt', mResult.Units[0].UnitName);
  mUsages := 0;
  mSure := 0;
  for mItem in mResult.Units do
  begin
    Inc(mUsages, mItem.Usages);
    Inc(mSure, mItem.Sure);
  end;
  Assert.AreEqual(mUsages, mResult.Total.Usages);
  Assert.AreEqual(mSure, mResult.Total.Sure);
  Assert.IsTrue(mResult.Units[0].Share <= mResult.Units[1].Share);
  Assert.IsTrue(mResult.Units[1].Share <= mResult.Units[2].Share);
end;

procedure TResolutionCoverageAnalysisTests.UnitFilterKeepsOneUnit;
var
  mOptions: TResolutionCoverageOptions;
  mResult: TResolutionCoverage;
begin
  mOptions := Options;
  mOptions.UnitFilter := cSauberFile;
  mResult := TResolutionCoverageAnalysis.Analyze(FIndex, mOptions);
  Assert.AreEqual(1, Integer(Length(mResult.Units)));
  Assert.AreEqual('Sauber', mResult.Units[0].UnitName);
  Assert.AreEqual(mResult.Units[0].Usages, mResult.Total.Usages);
end;

procedure TResolutionCoverageAnalysisTests.LibraryUnitsOnlyWithScope;
var
  mOptions: TResolutionCoverageOptions;
  mResult: TResolutionCoverage;
begin
  mOptions := Options;
  mOptions.Scope := TIndexCoverageScope.Library_;
  mResult := TResolutionCoverageAnalysis.Analyze(FIndex, mOptions);
  Assert.AreEqual(1, Integer(Length(mResult.Units)));
  Assert.AreEqual('Bib', mResult.Units[0].UnitName);
  mOptions.Scope := TIndexCoverageScope.All;
  Assert.AreEqual(5, Integer(Length(TResolutionCoverageAnalysis.Analyze(FIndex, mOptions).Units)));
end;

procedure TResolutionCoverageAnalysisTests.UnreadableFileIsSkipped;
var
  mOptions: TResolutionCoverageOptions;
  mResult: TResolutionCoverage;
begin
  mOptions := Options;
  mOptions.ReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := not SameText(AFileName, cGemischtFile) and ReadText(AFileName, AText);
    end;
  mResult := TResolutionCoverageAnalysis.Analyze(FIndex, mOptions);
  Assert.AreEqual(3, Integer(Length(mResult.Units)));
  Assert.AreEqual(1, mResult.Unreadable);
end;

procedure TResolutionCoverageAnalysisTests.CancelStopsBeforeNextUnit;
var
  mOptions: TResolutionCoverageOptions;
  mResult: TResolutionCoverage;
  mReads: Integer;
begin
  mReads := 0;
  mOptions := Options;
  mOptions.ReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Inc(mReads);
      Result := ReadText(AFileName, AText);
    end;
  mOptions.Cancelled :=
    function: Boolean
    begin
      Result := mReads >= 1;
    end;
  mResult := TResolutionCoverageAnalysis.Analyze(FIndex, mOptions);
  Assert.IsTrue(mResult.Cancelled);
  Assert.AreEqual(1, mReads, 'nach dem Abbruch keine weitere Unit gelesen');
  Assert.AreEqual(0, Integer(Length(mResult.Units)));
  Assert.AreEqual(0, mResult.Counted);
  mOptions.Cancelled := nil;
  Assert.IsFalse(TResolutionCoverageAnalysis.Analyze(FIndex, mOptions).Cancelled);
end;

procedure TResolutionCoverageAnalysisTests.TwoThousandUnitsStayFast;
const
  cUnits = 2000;
  cMaxMilliseconds = 60000;
  // Basis, Sauber, Gemischt, Generisch aus NewIndex
  cSampleUnits = 4;
var
  mTexts: TDictionary<string, string>;
  mOptions: TResolutionCoverageOptions;
  mIndex: Integer;
  mName, mText: string;
  mWatch: TStopwatch;
  mResult: TResolutionCoverage;
  mReads: Integer;
begin
  mTexts := TDictionary<string, string>.Create;
  try
    for mIndex := 1 to cUnits do
    begin
      mName := 'Teil' + IntToStr(mIndex);
      mText := 'unit ' + mName + ';'#10'interface'#10'uses Basis;'#10'implementation'#10 +
        'procedure Lauf(K: TKunde; V: Variant);'#10'begin'#10'  K.Speichern;'#10'  K.Name := ''x'';'#10 +
        '  V.Machwas;'#10'  Zeige(1);'#10'end;'#10'end.';
      mTexts.Add('C:\P\' + mName + '.pas', mText);
      FIndex.AddUnit(TIndexExtractor.ExtractText(mText, 'C:\P\' + mName + '.pas', nil));
    end;
    mReads := 0;
    mOptions := Options;
    mOptions.ReadText :=
      function(const AFileName: string; out AText: string): Boolean
      begin
        Inc(mReads);
        Result := mTexts.TryGetValue(AFileName, AText) or ReadText(AFileName, AText);
      end;
    mWatch := TStopwatch.StartNew;
    mResult := TResolutionCoverageAnalysis.Analyze(FIndex, mOptions);
    mWatch.Stop;
    Assert.AreEqual(cUnits + cSampleUnits, Integer(Length(mResult.Units)));
    Assert.AreEqual(cUnits + cSampleUnits, mReads, 'jede Unit genau einmal gelesen');
    Assert.IsTrue(mWatch.ElapsedMilliseconds < cMaxMilliseconds, Format('%d ms', [mWatch.ElapsedMilliseconds]));
  finally
    mTexts.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TResolutionCensusTests);
  TDUnitX.RegisterTestFixture(TResolutionCoverageAnalysisTests);

end.
