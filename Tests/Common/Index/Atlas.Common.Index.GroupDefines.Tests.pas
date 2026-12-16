unit Atlas.Common.Index.GroupDefines.Tests;

// Tests der Defines einer Unit, die mehrere Projekte einer Gruppe mit verschiedenen Defines enthalten (#3983):
// Der Index liefert unabhängig von der Reihenfolge der Aufbauten denselben Symbolsatz.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Tests;

type
  [TestFixture]
  TIndexGroupDefinesTests = class
  private
    FFiles: TMemoryIndexFileSystem;
    FFileSystem: IIndexFileSystem;
    FIndex: ISymbolIndex;
    /// <summary>Baut AFiles mit ADefines in den gemeinsamen Index wie ein Projekt der Gruppe; liefert die Zahl
    /// neu gelesener Units.</summary>
    function ParsedWith(const AFiles, ADefines: TArray<string>): Integer;
    /// <summary>Baut AFiles erst mit AFirst, dann mit ASecond in einen neuen Index und liefert Defines-Schlüssel
    /// und Symbole von AFileName.</summary>
    function AfterBuilds(const AFiles, AFirst, ASecond: TArray<string>; const AFileName: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Eine Unit in zwei Projekten mit WIN32 und WIN64: Beide Reihenfolgen liefern die Fassung mit dem
    /// kleineren Defines-Schlüssel (WIN32).</summary>
    [Test]
    procedure ProjectUnitKeepsSmallestDefinesInEitherOrder;
    /// <summary>Dasselbe für eine Unit, die beide Projekte nur über uses erreichen.</summary>
    [Test]
    procedure ReachedUnitKeepsSmallestDefinesInEitherOrder;
    /// <summary>Gleiche Defines lesen nichts neu; kleinere lesen die Projektdateien neu, größere nicht.</summary>
    [Test]
    procedure RereadsOnlyForSmallerDefines;
  end;

implementation

uses
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Builder;

const
  cShared = 'unit Shared;'#10'interface'#10'uses Common;'#10 +
    '{$IFDEF WIN32}procedure Nur32;{$ENDIF}'#10'{$IFDEF WIN64}procedure Nur64;{$ENDIF}'#10 +
    'implementation'#10'end.';

/// <summary>Units unter C:\Lib.</summary>
function ResolveLib(const AUnitName: string): string;
begin
  Result := 'C:\Lib\' + AUnitName + '.pas';
end;

/// <summary>Defines-Schlüssel und Symbolnamen einer Unit, z. B. "WIN32:Nur32".</summary>
function UnitText(const AUnit: TUnitIndex): string;
var
  mSymbol: TIndexSymbol;
begin
  Result := AUnit.DefinesKey + ':';
  for mSymbol in AUnit.Symbols do
  begin
    Result := Result + mSymbol.Name + ' ';
  end;
  Result := Trim(Result);
end;

{ TIndexGroupDefinesTests }

procedure TIndexGroupDefinesTests.Setup;
begin
  FFiles := TMemoryIndexFileSystem.Create;
  FFileSystem := FFiles;
  FFiles.Put('C:\G\Shared.pas', cShared, 1);
  FFiles.Put('C:\G\App.pas', 'unit App;'#10'interface'#10'uses Shared;'#10'implementation'#10'end.', 1);
  FFiles.Put('C:\Lib\Shared.pas', cShared, 1);
  FFiles.Put('C:\Lib\Common.pas', 'unit Common;'#10'interface'#10'implementation'#10'end.', 1);
end;

procedure TIndexGroupDefinesTests.TearDown;
begin
  FIndex := nil;
  FFileSystem := nil;
end;

function TIndexGroupDefinesTests.ParsedWith(const AFiles, ADefines: TArray<string>): Integer;
var
  mBuilder: TIndexBuilder;
begin
  mBuilder := TIndexBuilder.Create(FIndex, FFileSystem, ADefines, ResolveLib);
  try
    Result := mBuilder.Build(AFiles, nil, nil, nil, nil, nil).Parsed;
  finally
    mBuilder.Free;
  end;
end;

function TIndexGroupDefinesTests.AfterBuilds(const AFiles, AFirst, ASecond: TArray<string>;
  const AFileName: string): string;
var
  mUnit: TUnitIndex;
begin
  FIndex := TSymbolIndex.Create;
  ParsedWith(AFiles, AFirst);
  ParsedWith(AFiles, ASecond);
  Assert.IsTrue(FIndex.FindFile(AFileName, mUnit), AFileName);
  Result := UnitText(mUnit);
end;

procedure TIndexGroupDefinesTests.ProjectUnitKeepsSmallestDefinesInEitherOrder;
begin
  Assert.AreEqual('WIN32:Nur32', AfterBuilds(['C:\G\Shared.pas'], ['WIN32'], ['WIN64'], 'C:\G\Shared.pas'));
  Assert.AreEqual('WIN32:Nur32', AfterBuilds(['C:\G\Shared.pas'], ['WIN64'], ['WIN32'], 'C:\G\Shared.pas'));
end;

procedure TIndexGroupDefinesTests.ReachedUnitKeepsSmallestDefinesInEitherOrder;
begin
  Assert.AreEqual('WIN32:Nur32', AfterBuilds(['C:\G\App.pas'], ['WIN32'], ['WIN64'], 'C:\Lib\Shared.pas'));
  Assert.AreEqual('WIN32:Nur32', AfterBuilds(['C:\G\App.pas'], ['WIN64'], ['WIN32'], 'C:\Lib\Shared.pas'));
end;

procedure TIndexGroupDefinesTests.RereadsOnlyForSmallerDefines;
begin
  FIndex := TSymbolIndex.Create;
  ParsedWith(['C:\G\Shared.pas'], ['WIN64']);
  Assert.AreEqual(0, ParsedWith(['C:\G\Shared.pas'], ['WIN64']), 'gleiche Defines');
  Assert.AreEqual(0, ParsedWith(['C:\G\Shared.pas'], ['WIN64', 'DEBUG']), 'größerer Schlüssel: Fassung bleibt');
  Assert.AreEqual(2, ParsedWith(['C:\G\Shared.pas'], ['WIN32']), 'kleinerer Schlüssel: Unit und erreichte Unit neu');
end;

end.
