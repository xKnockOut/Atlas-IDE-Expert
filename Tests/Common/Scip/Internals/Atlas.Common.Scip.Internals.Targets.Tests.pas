unit Atlas.Common.Scip.Internals.Targets.Tests;

// Tests von TScipTargets und TScipPaths (#3959): Symbolname je Stelle, Rumpf in anderer Schreibweise, Ziele in
// Include-Dateien über die einbindende Unit, externe Symbole unabhängig von der Reihenfolge, relative Pfade.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.Definitions,
  Atlas.Common.Scip.Internals.Targets;

type
  [TestFixture]
  TScipTargetsTests = class
  private
    FIndex: ISymbolIndex;
    FTargets: TScipTargets;
    FUnit: TUnitIndex;
    /// <summary>Nimmt AText als AFileName in den Index auf.</summary>
    function AddUnit(const AFileName, AText: string): TUnitIndex;
    /// <summary>Ziel an Zeile ALine und Spalte ACharacter in AFileName aus AUnitName.</summary>
    function TargetAt(const AFileName, AUnitName: string; ALine, ACharacter: Integer): TDefinitionTarget;
    /// <summary>Namen der externen Symbole mit Art, jedes mit | dahinter.</summary>
    function Externals: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Rumpf mit anderer Groß-/Kleinschreibung heißt wie die Deklaration.</summary>
    [Test]
    procedure BodyIsSpelledLikeDeclaration;
    /// <summary>Von Deklaration und Rumpf ist nur die Deklaration eine, auch in einer Klasse des
    /// implementation-Abschnitts und bei einer freien Routine ohne eigene Deklaration.</summary>
    [Test]
    procedure BodyIsNoDeclaration;
    /// <summary>Ziel in einer fremden Unit und in deren Include-Datei; unbekannte Stelle: kein Ziel.</summary>
    [Test]
    procedure FindsTargetsOfOtherUnits;
    /// <summary>Gleichnamige Units bekommen als Dokument den Pfad als Paketnamen, die ohne Dokument und eindeutige
    /// nicht; ein Ziel in einer Include-Datei gehört zu der, die UnitChoice wählt.</summary>
    [Test]
    procedure SameNamedUnitsHaveTheirOwnPackage;
    /// <summary>Datei außerhalb der Wurzel: gezählt, kein Dokument, ihre Unit extern.</summary>
    [Test]
    procedure FilesOutsideTheRootAreExternal;
    /// <summary>Unit ohne Dokument ist extern, in jeder Schreibweise dieselbe.</summary>
    [Test]
    procedure WrittenUnitsHaveOneSpelling;
    /// <summary>Unit, die der Index als Bibliothek führt und die zugleich ein Dokument wird: nicht extern, egal ob ihr
    /// Dokument oder das der Unit, die sie verwendet, zuerst entsteht.</summary>
    [Test]
    procedure LibraryUnitWithDocumentIsNotExternal;
    /// <summary>Unit mit Dokument ist nicht extern und heißt wie in ihrem Kopf.</summary>
    [Test]
    procedure DocumentUnitsAreSpelledLikeTheirHeader;
    /// <summary>Pfade: unter der Wurzel relativ mit Schrägstrichen, sonst ganz.</summary>
    [Test]
    procedure PathsAreRelativeToRoot;
    /// <summary>Pfade der Dokumente und Include-Dateien und der Paketname gleichnamiger Units kommen in der
    /// Schreibweise der Platte; außerhalb der Wurzel wird nicht gefragt.</summary>
    [Test]
    procedure PathsAreSpelledLikeOnDisk;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Scip.Contract;

const
  cHauptFile = 'C:\P\Haupt.pas';
  cAndereFile = 'C:\Lib\Andere.pas';
  cIncludeFile = 'C:\Lib\Teil.inc';

/// <summary>Liefert den Inhalt von cIncludeFile.</summary>
function ReadInclude(const AName, AFromFile: string; out AFileName, AText: string): Boolean;
begin
  AFileName := cIncludeFile;
  AText := 'cTeil = 1;'#10;
  Result := True;
end;

procedure TScipTargetsTests.Setup;
begin
  FIndex := TSymbolIndex.Create;
  AddUnit(cAndereFile, 'unit Andere;'#10'interface'#10'type'#10'  TAndere = class'#10'  end;'#10'const'#10 +
    '  {$I Teil.inc}'#10'implementation'#10'end.');
  FUnit := AddUnit(cHauptFile, 'unit Haupt;'#10'interface'#10'uses System.SYSUTILS, System.SysUtils;'#10'type'#10 +
    '  TWerk = class'#10'    procedure Lauf;'#10'  end;'#10'implementation'#10'procedure twerk.LAUF;'#10'begin'#10 +
    'end;'#10'end.');
  FTargets := TScipTargets.Create(FIndex, [cHauptFile], 'C:\P', nil);
end;

procedure TScipTargetsTests.TearDown;
begin
  FreeAndNil(FTargets);
  FUnit := Default(TUnitIndex);
  FIndex := nil;
end;

function TScipTargetsTests.AddUnit(const AFileName, AText: string): TUnitIndex;
begin
  Result := TIndexExtractor.ExtractText(AText, AFileName, nil, ReadInclude);
  FIndex.AddUnit(Result);
end;

function TScipTargetsTests.TargetAt(const AFileName, AUnitName: string; ALine,
  ACharacter: Integer): TDefinitionTarget;
var
  mRange: TTextRange;
begin
  mRange := TTextRange.Create(ALine, ACharacter, ALine, ACharacter + 1);
  Result := TDefinitionTarget.Create(AFileName, mRange, mRange);
  Result.UnitName := AUnitName;
end;

function TScipTargetsTests.Externals: string;
var
  mInfo: TScipSymbolInformation;
begin
  Result := '';
  for mInfo in FTargets.ExternalSymbols do
  begin
    Result := Result + Format('%s %d %s|', [mInfo.Symbol, mInfo.Kind, mInfo.DisplayName]);
  end;
  Result := StringReplace(Result, 'atlas delphi . . ', '', [rfReplaceAll]);
end;

procedure TScipTargetsTests.BodyIsSpelledLikeDeclaration;
var
  mTable: TScipUnitTargets;
  mPosition: Integer;
begin
  mTable := FTargets.TableOf(FUnit);
  Assert.AreEqual<Integer>(2, Length(FUnit.SymbolsNamed('Lauf')));
  for mPosition in FUnit.SymbolsNamed('Lauf') do
  begin
    Assert.AreEqual('atlas delphi . . Haupt/TWerk#Lauf().', mTable.Names[mPosition]);
  end;
  Assert.AreSame(mTable, FTargets.TableOf(FUnit), 'einmal je Unit');
end;

procedure TScipTargetsTests.BodyIsNoDeclaration;
var
  mTable: TScipUnitTargets;
  mUnit: TUnitIndex;
  mIndex: Integer;
  mLines: string;
begin
  mUnit := AddUnit('C:\P\Innen.pas', 'unit Innen;'#10'interface'#10'implementation'#10'type'#10'  TInnen = class'#10 +
    '    procedure Lauf;'#10'  end;'#10'procedure TInnen.Lauf;'#10'begin'#10'end;'#10'procedure Allein;'#10'begin'#10 +
    'end;'#10'procedure Spaeter; forward;'#10'procedure Spaeter;'#10'begin'#10'end;'#10'end.');
  mTable := FTargets.TableOf(mUnit);
  mLines := '';
  for mIndex := 0 to High(mUnit.Symbols) do
  begin
    if mTable.IsDeclaration(mIndex) then
    begin
      mLines := mLines + Format('%s %d|', [mUnit.Symbols[mIndex].Name,
        mUnit.Symbols[mIndex].SelectionRange.StartPos.Line]);
    end;
  end;
  Assert.AreEqual('TInnen 4|Lauf 5|Allein 10|Spaeter 13|', mLines);
end;

procedure TScipTargetsTests.FindsTargetsOfOtherUnits;
var
  mOwn: TScipUnitTargets;
  mTarget: TScipTarget;
begin
  mOwn := FTargets.TableOf(FUnit);
  Assert.IsTrue(FTargets.Find(mOwn, TargetAt(cIncludeFile, 'Andere', 0, 0), mTarget), 'Include-Datei');
  Assert.AreEqual('atlas delphi . . Andere/cTeil.', mTarget.Symbol);
  Assert.IsTrue(FTargets.Find(mOwn, TargetAt(cAndereFile, 'Andere', 3, 2), mTarget));
  Assert.AreEqual('atlas delphi . . Andere/TAndere#', mTarget.Symbol);
  Assert.IsTrue(mTarget.Kind = TIndexSymbolKind.ClassType);
  Assert.IsTrue(FTargets.Find(mOwn, TargetAt(cHauptFile, 'Haupt', 4, 2), mTarget), 'eigene Unit');
  Assert.IsFalse(FTargets.Find(mOwn, TargetAt(cHauptFile, '', 9, 0), mTarget), 'keine Deklaration');
  Assert.IsFalse(FTargets.Find(mOwn, TargetAt('C:\P\Fehlt.pas', 'Fehlt', 0, 0), mTarget), 'unbekannte Datei');
  Assert.AreEqual('Andere/TAndere# 7 TAndere|Andere/cTeil. 8 cTeil|', Externals);
end;

procedure TScipTargetsTests.SameNamedUnitsHaveTheirOwnPackage;
const
  cZweiteFile = 'C:\P\Zwei\Andere.pas';
var
  mTarget: TScipTarget;
begin
  AddUnit(cZweiteFile, 'unit Andere;'#10'interface'#10'type'#10'  TAndere = class'#10'  end;'#10'const'#10 +
    '  {$I Teil.inc}'#10'implementation'#10'end.');
  FreeAndNil(FTargets);
  FTargets := TScipTargets.Create(FIndex, [cHauptFile, cZweiteFile], 'C:\P', nil);
  FTargets.UnitChoice :=
    function(const AUnitName, AFromFile: string): string
    begin
      Result := '';
      if SameText(AUnitName, 'Andere') and SameText(AFromFile, cHauptFile) then
      begin
        Result := cZweiteFile;
      end;
    end;
  Assert.AreEqual('atlas delphi . . Haupt/', FTargets.OfUnit(cHauptFile, 'Haupt'));
  Assert.AreEqual('atlas delphi Zwei/Andere.pas . Andere/', FTargets.OfUnit(cZweiteFile, 'Andere'));
  Assert.IsTrue(FTargets.Find(FTargets.TableOf(FUnit), TargetAt(cZweiteFile, 'Andere', 3, 2), mTarget));
  Assert.AreEqual('atlas delphi Zwei/Andere.pas . Andere/TAndere#', mTarget.Symbol);
  Assert.AreEqual('', Externals);
  Assert.IsTrue(FTargets.Find(FTargets.TableOf(FUnit), TargetAt(cIncludeFile, 'Andere', 0, 0), mTarget));
  Assert.AreEqual('atlas delphi Zwei/Andere.pas . Andere/cTeil.', mTarget.Symbol);
  Assert.AreEqual('atlas delphi . . Andere/', FTargets.OfUnit(cAndereFile, 'Andere'), 'extern');
  Assert.IsTrue(FTargets.Find(FTargets.TableOf(FUnit), TargetAt(cAndereFile, 'Andere', 3, 2), mTarget));
  Assert.AreEqual('atlas delphi . . Andere/TAndere#', mTarget.Symbol, 'extern');
end;

procedure TScipTargetsTests.FilesOutsideTheRootAreExternal;
begin
  Assert.AreEqual(0, FTargets.OutsideCount);
  FreeAndNil(FTargets);
  FTargets := TScipTargets.Create(FIndex, [cHauptFile, cAndereFile], 'C:\P', nil);
  Assert.AreEqual(1, FTargets.OutsideCount);
  Assert.AreEqual('atlas delphi . . Andere/', FTargets.OfUnit(cAndereFile, 'Andere'));
  Assert.AreEqual('Andere/ 30 Andere|', Externals);
end;

procedure TScipTargetsTests.WrittenUnitsHaveOneSpelling;
begin
  Assert.AreEqual('atlas delphi . . `System.SYSUTILS`/', FTargets.OfWrittenUnit('system.sysutils'));
  Assert.AreEqual('atlas delphi . . `System.SYSUTILS`/', FTargets.OfWrittenUnit('System.SysUtils'));
  Assert.AreEqual('atlas delphi . . Andere/', FTargets.OfUnit(cAndereFile, 'Andere'));
  Assert.AreEqual('Andere/ 30 Andere|`System.SYSUTILS`/ 30 System.SYSUTILS|', Externals);
end;

procedure TScipTargetsTests.LibraryUnitWithDocumentIsNotExternal;
const
  cLibFile = 'C:\P\Lib.pas';
var
  mLibrary, mOwn: TUnitIndex;
  mTarget: TScipTarget;
  mOwnFirst: Boolean;
begin
  mOwn := AddUnit(cLibFile, 'unit Lib;'#10'interface'#10'type'#10'  TLib = class'#10'  end;'#10'implementation'#10'end.');
  mLibrary := mOwn;
  mLibrary.Library_ := True;
  FIndex.AddUnit(mLibrary);
  for mOwnFirst := False to True do
  begin
    FreeAndNil(FTargets);
    FTargets := TScipTargets.Create(FIndex, [cHauptFile, cLibFile], 'C:\P', nil);
    if mOwnFirst then
    begin
      FTargets.TableOf(mOwn);
    end;
    Assert.IsTrue(FTargets.Find(FTargets.TableOf(FUnit), TargetAt(cLibFile, 'Lib', 3, 2), mTarget));
    Assert.AreEqual('atlas delphi . . Lib/TLib#', mTarget.Symbol);
    Assert.AreEqual('', Externals, 'eigenes Dokument zuerst: ' + BoolToStr(mOwnFirst, True));
  end;
end;

procedure TScipTargetsTests.DocumentUnitsAreSpelledLikeTheirHeader;
begin
  Assert.AreEqual('atlas delphi . . Haupt/', FTargets.OfUnit(UpperCase(cHauptFile), 'HAUPT'));
  Assert.AreEqual('atlas delphi . . Haupt/', FTargets.OfWrittenUnit('haupt'));
  Assert.AreEqual('', Externals);
end;

procedure TScipTargetsTests.PathsAreRelativeToRoot;
var
  mPath: string;
begin
  Assert.IsTrue(TScipPaths.Relative('C:\P', 'c:\p\Sub\X.pas', mPath));
  Assert.AreEqual('Sub/X.pas', mPath);
  Assert.IsFalse(TScipPaths.Relative('C:\P', 'C:\P Alt\X.pas', mPath), 'Nachbarordner mit Leerzeichen');
  Assert.IsFalse(TScipPaths.Relative('C:\P', 'C:\Privat\X.pas', mPath), 'nur gleicher Anfang');
  Assert.AreEqual('C:/Privat/X.pas', mPath);
  Assert.IsFalse(TScipPaths.Relative('', 'X.pas', mPath));
  Assert.IsFalse(FTargets.IsIncludeDocument(cHauptFile, mPath), 'schon als Unit ein Dokument');
  Assert.IsTrue(FTargets.IsIncludeDocument('C:\P\Teil.inc', mPath));
end;

procedure TScipTargetsTests.PathsAreSpelledLikeOnDisk;
const
  cWrittenFile = 'C:\P\SOURCE\ANDERE.PAS';
var
  mPath: string;
begin
  AddUnit(cWrittenFile, 'unit Andere;'#10'interface'#10'implementation'#10'end.');
  FreeAndNil(FTargets);
  FTargets := TScipTargets.Create(FIndex, [cHauptFile, cWrittenFile], 'C:\P',
    function(const ARelativePath: string): string
    begin
      Result := ARelativePath.Replace('SOURCE/ANDERE.PAS', 'Source/Andere.pas').Replace('TEIL.INC', 'Teil.inc');
    end);
  Assert.IsTrue(FTargets.DocumentPath(cWrittenFile, mPath));
  Assert.AreEqual('Source/Andere.pas', mPath, False);
  Assert.IsTrue(FTargets.IsIncludeDocument('C:\P\TEIL.INC', mPath));
  Assert.AreEqual('Teil.inc', mPath, False);
  Assert.AreEqual('atlas delphi Source/Andere.pas . Andere/', FTargets.OfUnit(cWrittenFile, 'Andere'), False);
  Assert.IsFalse(FTargets.DocumentPath('C:\Lib\TEIL.INC', mPath));
  Assert.AreEqual('C:/Lib/TEIL.INC', mPath, False);
end;

initialization
  TDUnitX.RegisterTestFixture(TScipTargetsTests);

end.
