unit Lsp.TestProfile.Tests;

// Tests des Steckbriefs eines Tests (#2627, statisch): Testmethode an der Stelle finden, Aufrufen vorwärts bis zur
// Tiefe folgen, Testunits und Unbekanntes ausblenden, Zyklen, Grenzen und die Antwort als JSON.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Lsp.TestProfile;

type
  [TestFixture]
  TTestProfileTests = class
  private
    FIndex: ISymbolIndex;
    FResolver: TNameResolver;
    function Determine(const AMarker: string; ADepth: Integer; AMaxMethods: Integer = 0): TTestProfileResult;
    function MethodsOf(const AResult: TTestProfileResult; const AUnitName: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure TestCallingOneMethodShowsItsUnit;
    [Test]
    procedure DeeperLevelsNeedDepth;
    [Test]
    procedure TestUnitsAreHiddenButFollowed;
    [Test]
    procedure UnknownCalleesAreLeftOut;
    [Test]
    procedure EachMethodCountsOnceOnItsSmallestLevel;
    [Test]
    procedure RecursionEnds;
    [Test]
    procedure OutsideRoutineIsNotFound;
    [Test]
    procedure PositionInsideTheBodyFindsTheTest;
    [Test]
    procedure UnitsComeSortedByName;
    [Test]
    procedure MaxMethodsIsALimit;
    [Test]
    procedure DepthIsNoLimit;
    [Test]
    procedure JsonCarriesUnitsMethodsAndLimits;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Semantics.Impact;

const
  cBasisFile = 'C:\P\Basis.pas';
  cAndereFile = 'C:\P\Andere.pas';
  cTestFile = 'C:\P\Basis.Tests.pas';
  cProgramFile = 'C:\P\Tests.dpr';

  cUnitBasis =
    'unit Basis;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TBaseline = class'#10 +
    '  private'#10 +
    '    function Normalize(const AText: string): string;'#10 +
    '  public'#10 +
    '    constructor Create;'#10 +
    '    function Match(const AText: string): Boolean;'#10 +
    '  end;'#10 +
    'procedure Pruefe;'#10 +
    'procedure Kreis;'#10 +
    'implementation'#10 +
    'uses Andere;'#10 +
    #10 +
    'procedure Intern;'#10 +
    'begin'#10 +
    '  Leer;'#10 +
    'end;'#10 +
    #10 +
    'constructor TBaseline.Create;'#10 +
    'begin'#10 +
    'end;'#10 +
    #10 +
    'function TBaseline.Normalize(const AText: string): string;'#10 +
    'begin'#10 +
    '  Result := AText;'#10 +
    'end;'#10 +
    #10 +
    'function TBaseline.Match(const AText: string): Boolean;'#10 +
    'begin'#10 +
    '  Result := Normalize(AText) <> '''';'#10 +
    'end;'#10 +
    #10 +
    'procedure Pruefe;'#10 +
    'begin'#10 +
    '  Intern;'#10 +
    '  Intern;'#10 +
    'end;'#10 +
    #10 +
    'procedure Kreis;'#10 +
    'begin'#10 +
    '  Kreis;'#10 +
    '  Pruefe;'#10 +
    'end;'#10 +
    'end.';

  cUnitAndere =
    'unit Andere;'#10 +
    'interface'#10 +
    'procedure Leer;'#10 +
    'implementation'#10 +
    'procedure Leer;'#10 +
    'begin'#10 +
    'end;'#10 +
    'end.';

  cUnitTests =
    'unit Basis.Tests;'#10 +
    'interface'#10 +
    'uses DUnitX.TestFramework, Basis;'#10 +
    'type'#10 +
    '  [TestFixture]'#10 +
    '  TBaselineTests = class'#10 +
    '  public'#10 +
    '    [Test]'#10 +
    '    procedure OneCall;'#10 +
    '    [Test]'#10 +
    '    procedure ViaHelper;'#10 +
    '    [Test]'#10 +
    '    procedure Twice;'#10 +
    '    [Test]'#10 +
    '    procedure Cycle;'#10 +
    '    [Test]'#10 +
    '    procedure Nothing;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'procedure Helfer;'#10 +
    'begin'#10 +
    '  Pruefe;'#10 +
    'end;'#10 +
    #10 +
    'procedure TBaselineTests.OneCall;'#10 +
    'var'#10 +
    '  mBaseline: TBaseline;'#10 +
    'begin'#10 +
    '  mBaseline := TBaseline.Create;'#10 +
    '  Assert.IsTrue(mBaseline.Match(''a''));'#10 +
    'end;'#10 +
    #10 +
    'procedure TBaselineTests.ViaHelper;'#10 +
    'begin'#10 +
    '  Helfer;'#10 +
    'end;'#10 +
    #10 +
    'procedure TBaselineTests.Twice;'#10 +
    'begin'#10 +
    '  Pruefe;'#10 +
    '  Pruefe;'#10 +
    'end;'#10 +
    #10 +
    'procedure TBaselineTests.Cycle;'#10 +
    'begin'#10 +
    '  Kreis;'#10 +
    'end;'#10 +
    #10 +
    'procedure TBaselineTests.Nothing;'#10 +
    'begin'#10 +
    '  Assert.IsTrue(True);'#10 +
    'end;'#10 +
    'end.';

  cProgramTests =
    'program Tests;'#10 +
    'uses'#10 +
    '  DUnitX.TestFramework,'#10 +
    '  Basis.Tests in ''Basis.Tests.pas'';'#10 +
    'begin'#10 +
    'end.';

function TextOf(const AFileName: string): string;
begin
  Result := '';
  if SameText(AFileName, cBasisFile) then
  begin
    Result := cUnitBasis;
  end
  else if SameText(AFileName, cAndereFile) then
  begin
    Result := cUnitAndere;
  end
  else if SameText(AFileName, cTestFile) then
  begin
    Result := cUnitTests;
  end;
end;

function ReadFile(const AFileName: string; out AText: string): Boolean;
begin
  AText := TextOf(AFileName);
  Result := AText <> '';
end;

/// <summary>0-basierte Zeile, in der AMarker zuerst in AText vorkommt.</summary>
function LineOf(const AText, AMarker: string): Integer;
var
  mIndex, mScan: Integer;
begin
  mIndex := Pos(AMarker, AText);
  if mIndex = 0 then
  begin
    Assert.Fail(Format('"%s" nicht gefunden', [AMarker]));
  end;
  Result := 0;
  for mScan := 1 to mIndex - 1 do
  begin
    if AText[mScan] = #10 then
    begin
      Inc(Result);
    end;
  end;
end;

{ TTestProfileTests }

procedure TTestProfileTests.Setup;
begin
  FIndex := TSymbolIndex.Create;
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnitBasis, cBasisFile, nil, nil, True));
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnitAndere, cAndereFile, nil, nil, True));
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnitTests, cTestFile, nil, nil, True));
  FResolver := TNameResolver.Create(FIndex);
end;

procedure TTestProfileTests.TearDown;
begin
  FResolver.Free;
  FResolver := nil;
  FIndex := nil;
end;

function TTestProfileTests.Determine(const AMarker: string; ADepth: Integer; AMaxMethods: Integer): TTestProfileResult;
var
  mRequest: TTestProfileRequest;
begin
  mRequest := Default(TTestProfileRequest);
  mRequest.Depth := ADepth;
  mRequest.MaxMethods := AMaxMethods;
  mRequest.Tests := TImpactTestScope.FromProgram('{unit}.Tests', cProgramTests);
  mRequest.ReadText :=
    function(const AName: string; out AContent: string): Boolean
    begin
      Result := ReadFile(AName, AContent);
    end;
  // Die Stelle steht auf dem Namen der Testmethode im Rumpf: eine Zeile unter dem Kopf.
  Result := TTestProfile.Determine(FResolver, FIndex, cTestFile, cUnitTests,
    LineOf(cUnitTests, AMarker) + 1, 0, mRequest, nil);
end;

function TTestProfileTests.MethodsOf(const AResult: TTestProfileResult; const AUnitName: string): string;
var
  mUnit: TTestProfileUnit;
  mMethod: TTestProfileMethod;
begin
  Result := '';
  for mUnit in AResult.Units do
  begin
    if mUnit.UnitName = AUnitName then
    begin
      for mMethod in mUnit.Methods do
      begin
        Result := Result + mMethod.Name + ' ';
      end;
    end;
  end;
  Result := Trim(Result);
end;

procedure TTestProfileTests.TestCallingOneMethodShowsItsUnit;
var
  mFound: TTestProfileResult;
begin
  mFound := Determine('procedure TBaselineTests.OneCall;', 1);
  Assert.IsTrue(mFound.Found);
  Assert.AreEqual('Basis.Tests.TBaselineTests.OneCall', mFound.TestName);
  Assert.AreEqual(1, Integer(Length(mFound.Units)));
  Assert.AreEqual('Basis', mFound.Units[0].UnitName);
  Assert.AreEqual('TBaseline.Create TBaseline.Match', MethodsOf(mFound, 'Basis'));
  Assert.AreEqual(1, mFound.Units[0].Methods[0].Level);
end;

procedure TTestProfileTests.DeeperLevelsNeedDepth;
var
  mFound: TTestProfileResult;
begin
  mFound := Determine('procedure TBaselineTests.Twice;', 1);
  Assert.AreEqual('Pruefe', MethodsOf(mFound, 'Basis'));
  Assert.AreEqual('', MethodsOf(mFound, 'Andere'));
  mFound := Determine('procedure TBaselineTests.Twice;', 2);
  Assert.AreEqual('Pruefe Intern', MethodsOf(mFound, 'Basis'));
  Assert.AreEqual('', MethodsOf(mFound, 'Andere'));
  mFound := Determine('procedure TBaselineTests.Twice;', 3);
  Assert.AreEqual('Leer', MethodsOf(mFound, 'Andere'));
  // Units nach Namen: Andere steht vor Basis.
  Assert.AreEqual(3, mFound.Units[0].Methods[0].Level, 'Leer liegt auf Ebene 3');
end;

procedure TTestProfileTests.TestUnitsAreHiddenButFollowed;
var
  mFound: TTestProfileResult;
begin
  // Helfer steht in der Testunit: er zählt nicht, was er aufruft aber schon.
  mFound := Determine('procedure TBaselineTests.ViaHelper;', 2);
  Assert.AreEqual(1, Integer(Length(mFound.Units)));
  Assert.AreEqual('Basis', mFound.Units[0].UnitName);
  Assert.AreEqual('Pruefe', MethodsOf(mFound, 'Basis'));
  Assert.AreEqual(2, mFound.Units[0].Methods[0].Level);
  Assert.AreEqual('', MethodsOf(mFound, 'Basis.Tests'));
end;

procedure TTestProfileTests.UnknownCalleesAreLeftOut;
var
  mFound: TTestProfileResult;
begin
  // Assert.IsTrue liegt nicht im Index (DUnitX): ein Test, der nur prüft, berührt nichts.
  mFound := Determine('procedure TBaselineTests.Nothing;', 3);
  Assert.IsTrue(mFound.Found);
  Assert.AreEqual(0, Integer(Length(mFound.Units)));
  Assert.AreEqual(0, mFound.MethodCount);
end;

procedure TTestProfileTests.EachMethodCountsOnceOnItsSmallestLevel;
var
  mFound: TTestProfileResult;
begin
  mFound := Determine('procedure TBaselineTests.Twice;', 2);
  Assert.AreEqual(2, mFound.MethodCount);
  Assert.AreEqual(1, mFound.Units[0].Methods[0].Level);
  Assert.AreEqual(2, mFound.Units[0].Methods[1].Level);
end;

procedure TTestProfileTests.RecursionEnds;
var
  mFound: TTestProfileResult;
begin
  mFound := Determine('procedure TBaselineTests.Cycle;', 5);
  Assert.AreEqual('Kreis Pruefe Intern', MethodsOf(mFound, 'Basis'));
  Assert.IsTrue(mFound.Limits = []);
end;

procedure TTestProfileTests.OutsideRoutineIsNotFound;
var
  mRequest: TTestProfileRequest;
  mFound: TTestProfileResult;
begin
  mRequest := Default(TTestProfileRequest);
  mRequest.Depth := 1;
  mFound := TTestProfile.Determine(FResolver, FIndex, cTestFile, cUnitTests, 0, 0, mRequest, nil);
  Assert.IsFalse(mFound.Found);
  Assert.AreEqual(0, Integer(Length(mFound.Units)));
end;

procedure TTestProfileTests.PositionInsideTheBodyFindsTheTest;
var
  mRequest: TTestProfileRequest;
  mFound: TTestProfileResult;
begin
  mRequest := Default(TTestProfileRequest);
  mRequest.Depth := 1;
  mRequest.Tests := TImpactTestScope.FromProgram('{unit}.Tests', cProgramTests);
  mRequest.ReadText :=
    function(const AName: string; out AContent: string): Boolean
    begin
      Result := ReadFile(AName, AContent);
    end;
  // Mitten im Rumpf von Twice (Zeile des ersten Pruefe).
  mFound := TTestProfile.Determine(FResolver, FIndex, cTestFile, cUnitTests,
    LineOf(cUnitTests, 'procedure TBaselineTests.Twice;') + 2, 3, mRequest, nil);
  Assert.IsTrue(mFound.Found);
  Assert.AreEqual('Basis.Tests.TBaselineTests.Twice', mFound.TestName);
  Assert.AreEqual('Pruefe', MethodsOf(mFound, 'Basis'));
end;

procedure TTestProfileTests.UnitsComeSortedByName;
var
  mFound: TTestProfileResult;
begin
  mFound := Determine('procedure TBaselineTests.Twice;', 3);
  Assert.AreEqual(2, Integer(Length(mFound.Units)));
  Assert.AreEqual('Andere', mFound.Units[0].UnitName);
  Assert.AreEqual('Basis', mFound.Units[1].UnitName);
end;

procedure TTestProfileTests.MaxMethodsIsALimit;
var
  mFound: TTestProfileResult;
begin
  mFound := Determine('procedure TBaselineTests.Cycle;', 5, 1);
  Assert.IsTrue(TImpactLimit.Count in mFound.Limits);
  Assert.IsTrue(mFound.MethodCount >= 1);
end;

procedure TTestProfileTests.DepthIsNoLimit;
var
  mFound: TTestProfileResult;
begin
  mFound := Determine('procedure TBaselineTests.Twice;', 1);
  Assert.IsTrue(mFound.Limits = []);
end;

procedure TTestProfileTests.JsonCarriesUnitsMethodsAndLimits;
var
  mFound: TTestProfileResult;
  mJson: TJSONObject;
  mUnits, mMethods, mLimits: TJSONArray;
begin
  mFound := Determine('procedure TBaselineTests.OneCall;', 1, 1);
  mJson := TTestProfile.ToJson(mFound);
  try
    Assert.AreEqual(1, (mJson.GetValue('format') as TJSONNumber).AsInt);
    Assert.IsTrue((mJson.GetValue('found') as TJSONBool).AsBoolean);
    Assert.AreEqual('Basis.Tests.TBaselineTests.OneCall', mJson.GetValue('test').Value);
    Assert.AreEqual(1, (mJson.GetValue('depth') as TJSONNumber).AsInt);
    Assert.AreEqual(1, (mJson.GetValue('methods') as TJSONNumber).AsInt);
    mUnits := mJson.GetValue('units') as TJSONArray;
    Assert.AreEqual(1, mUnits.Count);
    Assert.AreEqual('Basis', (mUnits.Items[0] as TJSONObject).GetValue('unit').Value);
    Assert.IsTrue((mUnits.Items[0] as TJSONObject).GetValue('uri').Value.StartsWith('file:///'));
    mMethods := (mUnits.Items[0] as TJSONObject).GetValue('methods') as TJSONArray;
    Assert.AreEqual('TBaseline.Create', (mMethods.Items[0] as TJSONObject).GetValue('name').Value);
    Assert.AreEqual(1, ((mMethods.Items[0] as TJSONObject).GetValue('level') as TJSONNumber).AsInt);
    mLimits := mJson.GetValue('limits') as TJSONArray;
    Assert.AreEqual(1, mLimits.Count, 'MaxMethods = 1 ist erreicht');
    Assert.AreEqual('count', mLimits.Items[0].Value);
  finally
    mJson.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TTestProfileTests);

end.
