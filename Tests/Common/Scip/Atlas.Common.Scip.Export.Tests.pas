unit Atlas.Common.Scip.Export.Tests;

// Tests von TScipExport (#3959): Vorkommen je Dokument über die Namensauflösung, gleich wie find_references
// (Deklaration, Verwendungen, schreibende Zugriffe); Überladungen mit verschiedenen, stabilen Symbolnamen;
// Hover-Text und Vorfahr als Beziehung; Bibliothekssymbole als externe Symbole ohne Quelltext; Parameter lokal.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Scip.Contract,
  Atlas.Common.Scip.Export;

type
  [TestFixture]
  TScipExportTests = class
  private
    FIndex: ISymbolIndex;
    FResolver: TNameResolver;
    FExport: TScipExport;
    /// <summary>Dokument der Projekt-Unit AUnitName.</summary>
    function DocumentOf(const AUnitName: string): TScipDocument;
    /// <summary>Symbolname am Vorkommen in AUnitName, das an AMarker beginnt.</summary>
    function SymbolAt(const AUnitName, AMarker: string): string;
    /// <summary>Stellen von ASymbol in beiden Dokumenten als sortierte Liste Datei:Zeile:Spalte; mit ARoles nur
    /// Vorkommen mit diesen Rollen.</summary>
    function Places(const ASymbol: string; ARoles: Integer): string;
    /// <summary>Stellen aus find_references für das Symbol an AMarker in Haupt, sortiert; AWrites: nur schreibende.
    /// </summary>
    function ReferencePlaces(const AFileName, AText, AMarker: string; AWrites: Boolean): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Methode: Deklaration und Verwendungen wie find_references mit Deklaration; die Deklaration trägt
    /// die Rolle Definition.</summary>
    [Test]
    procedure MethodMatchesFindReferences;
    /// <summary>Feld: schreibende Zugriffe wie find_references mit access write.</summary>
    [Test]
    procedure WritesMatchFindReferences;
    /// <summary>Überladungen: verschiedene Namen, zwei Läufe gleich.</summary>
    [Test]
    procedure OverloadsAreDistinctAndStable;
    /// <summary>Genau zwei Überladungen in einem Interface: Jede Deklaration definiert ihr eigenes Symbol, jeder
    /// Aufruf zeigt auf seines.</summary>
    [Test]
    procedure TwoInterfaceOverloadsHaveTheirOwnPlaces;
    /// <summary>Symbolinformation: Signatur und Doku-Kommentar als Hover, Vorfahr als Implementierung.</summary>
    [Test]
    procedure SymbolsCarryHoverAndAncestor;
    /// <summary>Typ aus einer Bibliotheks-Unit: externes Symbol ohne Doku, kein Dokument.</summary>
    [Test]
    procedure LibrarySymbolsAreExternal;
    /// <summary>Parameter: lokales Symbol im eigenen Dokument mit Symbolinformation (Name), Kopf als Definition.
    /// </summary>
    [Test]
    procedure ParametersAreLocal;
    /// <summary>Je Symbol eine Symbolinformation: Der Rumpf einer Methode (ohne overload) bekommt keinen eigenen
    /// Namen neben der Deklaration (scip lint: repeated SymbolInformation).</summary>
    [Test]
    procedure SymbolsAreUnique;
    /// <summary>Units des Projekts, die kein Dokument werden (nicht in Files), liefern externe Symbole wie
    /// Bibliotheken (scip lint: Vorkommen ohne Symbolinformation).</summary>
    [Test]
    procedure UnitsOutsideTheExportAreExternal;
    /// <summary>Der Unit-Name im Kopf ist kein lokales Symbol, sondern die Definition der Unit.</summary>
    [Test]
    procedure UnitNameIsNoLocal;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Pascal.Parser,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.References,
  Atlas.Tests.Scip,
  Atlas.Tests.SourceText;

const
  cRoot = 'C:\P\';
  cBasisFile = 'C:\Lib\Basis.pas';
  cWerkzeugFile = 'C:\P\Werkzeug.pas';
  cHauptFile = 'C:\P\Haupt.pas';

  cUnitBasis =
    'unit Basis;'#10 +
    'interface'#10 +
    'type'#10 +
    '  /// <summary>Zahl der Bibliothek.</summary>'#10 +
    '  TZahl = Integer;'#10 +
    'implementation'#10 +
    'end.';

  cUnitWerkzeug =
    'unit Werkzeug;'#10 +                                // 0
    'interface'#10 +                                     // 1
    'uses Basis;'#10 +                                   // 2
    'type'#10 +                                          // 3
    '  TGrund = class'#10 +                              // 4
    '  end;'#10 +                                        // 5
    '  TRechner = class(TGrund)'#10 +                    // 6
    '  public'#10 +                                      // 7
    '    FStand: TZahl;'#10 +                            // 8
    '  public'#10 +                                      // 9
    '    /// <summary>Addiert zwei Zahlen.</summary>'#10 + // 10
    '    function Summe(A, B: TZahl): TZahl; overload;'#10 + // 11
    '    function Summe(A: TZahl): TZahl; overload;'#10 + // 12
    '  end;'#10 +                                        // 13
    'implementation'#10 +                                // 14
    'function TRechner.Summe(A, B: TZahl): TZahl;'#10 +  // 15
    'begin'#10 +                                         // 16
    '  FStand := A;'#10 +                                // 17
    '  Result := A + B + FStand;'#10 +                   // 18
    'end;'#10 +                                          // 19
    'function TRechner.Summe(A: TZahl): TZahl;'#10 +     // 20
    'begin'#10 +                                         // 21
    '  Result := Summe(A, 0);'#10 +                      // 22
    'end;'#10 +                                          // 23
    'end.';

  cUnitHaupt =
    'unit Haupt;'#10 +                                   // 0
    'interface'#10 +                                     // 1
    'uses Werkzeug;'#10 +                                // 2
    'implementation'#10 +                                // 3
    'procedure Lauf;'#10 +                               // 4
    'var'#10 +                                           // 5
    '  R: TRechner;'#10 +                                // 6
    'begin'#10 +                                         // 7
    '  R.Summe(1, 2);'#10 +                              // 8
    '  R.Summe(R.Summe(3), 4);'#10 +                     // 9
    '  R.FStand := 5;'#10 +                              // 10
    'end;'#10 +                                          // 11
    'end.';

/// <summary>Text der Testdateien; False bei anderen.</summary>
function ReadTestText(const AFileName: string; out AText: string): Boolean;
begin
  Result := True;
  if SameText(AFileName, cWerkzeugFile) then
  begin
    AText := cUnitWerkzeug;
  end
  else if SameText(AFileName, cHauptFile) then
  begin
    AText := cUnitHaupt;
  end
  else if SameText(AFileName, cBasisFile) then
  begin
    AText := cUnitBasis;
  end
  else
  begin
    Result := False;
  end;
end;

/// <summary>Symbolinformation zu ASymbol in ADocument; leer, wenn es keine gibt.</summary>
function InformationOf(const ADocument: TScipDocument; const ASymbol: string): TScipSymbolInformation;
var
  mInfo: TScipSymbolInformation;
begin
  for mInfo in ADocument.Symbols do
  begin
    if mInfo.Symbol = ASymbol then
    begin
      Exit(mInfo);
    end;
  end;
  Result := Default(TScipSymbolInformation);
end;

/// <summary>Sortierte, durch Leerzeichen getrennte Liste.</summary>
function Sorted(AList: TStringList): string;
begin
  AList.Sort;
  Result := Trim(StringReplace(AList.Text, sLineBreak, ' ', [rfReplaceAll]));
end;

procedure TScipExportTests.Setup;
var
  mLibrary: TUnitIndex;
  mSource: TScipExportSource;
begin
  FIndex := TSymbolIndex.Create;
  mLibrary := TIndexExtractor.ExtractText(cUnitBasis, cBasisFile, nil);
  mLibrary.Library_ := True;
  FIndex.AddUnit(mLibrary);
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnitWerkzeug, cWerkzeugFile, nil));
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnitHaupt, cHauptFile, nil));
  FResolver := TNameResolver.Create(FIndex);
  mSource := Default(TScipExportSource);
  mSource.Index := FIndex;
  mSource.ReadText := ReadTestText;
  mSource.Root := cRoot;
  mSource.Files := [cWerkzeugFile, cHauptFile];
  FExport := TScipExport.Create(mSource);
end;

procedure TScipExportTests.TearDown;
begin
  FExport.Free;
  FResolver.Free;
  FIndex := nil;
end;

function TScipExportTests.DocumentOf(const AUnitName: string): TScipDocument;
var
  mUnit: TUnitIndex;
begin
  Assert.IsTrue(FIndex.FindUnit(AUnitName, mUnit), AUnitName);
  Assert.IsTrue(FExport.Document(FResolver, mUnit, Result), AUnitName);
end;

function TScipExportTests.SymbolAt(const AUnitName, AMarker: string): string;
var
  mText: string;
  mPosition: TTextPosition;
  mOccurrence: TScipOccurrence;
begin
  Assert.IsTrue(ReadTestText(cRoot + AUnitName + '.pas', mText));
  mPosition := TTestSource.PositionOf(mText, AMarker);
  for mOccurrence in DocumentOf(AUnitName).Occurrences do
  begin
    if mOccurrence.Range.StartPos = mPosition then
    begin
      Exit(mOccurrence.Symbol);
    end;
  end;
  Result := '';
end;

function TScipExportTests.Places(const ASymbol: string; ARoles: Integer): string;
var
  mList: TStringList;
  mDocument: TScipDocument;
  mOccurrence: TScipOccurrence;
  mUnitName: string;
begin
  mList := TStringList.Create;
  try
    for mUnitName in ['Werkzeug', 'Haupt'] do
    begin
      mDocument := DocumentOf(mUnitName);
      for mOccurrence in mDocument.Occurrences do
      begin
        if (mOccurrence.Symbol = ASymbol) and (mOccurrence.Roles and ARoles = ARoles) then
        begin
          mList.Add(Format('%s:%d:%d', [mDocument.RelativePath, mOccurrence.Range.StartPos.Line,
            mOccurrence.Range.StartPos.Character]));
        end;
      end;
    end;
    Result := Sorted(mList);
  finally
    mList.Free;
  end;
end;

function TScipExportTests.ReferencePlaces(const AFileName, AText, AMarker: string; AWrites: Boolean): string;
var
  mTree: TSyntaxTree;
  mList: TStringList;
  mLocation: TReferenceLocation;
begin
  mList := TStringList.Create;
  mTree := TPascalParser.Parse(AText);
  try
    for mLocation in TReferences.Find(FResolver, FIndex, mTree, TReferenceSearch.Create(AFileName,
      TTestSource.PositionOf(AText, AMarker), True, [cWerkzeugFile, cHauptFile], ReadTestText)) do
    begin
      if not AWrites or (mLocation.Access = TIndexAccess.Write) then
      begin
        mList.Add(Format('%s:%d:%d', [ExtractFileName(mLocation.FileName), mLocation.Range.StartPos.Line,
          mLocation.Range.StartPos.Character]));
      end;
    end;
    Result := Sorted(mList);
  finally
    mTree.Free;
    mList.Free;
  end;
end;

procedure TScipExportTests.MethodMatchesFindReferences;
var
  mSymbol: string;
begin
  mSymbol := SymbolAt('Haupt', 'Summe(1');
  Assert.AreEqual('atlas delphi . . Werkzeug/TRechner#Summe(TZahl-TZahl).', mSymbol);
  Assert.AreEqual(ReferencePlaces(cHauptFile, cUnitHaupt, 'Summe(1', False), Places(mSymbol, 0));
  Assert.AreEqual('Werkzeug.pas:11:13', Places(mSymbol, cScipRoleDefinition));
end;

procedure TScipExportTests.WritesMatchFindReferences;
var
  mSymbol: string;
begin
  mSymbol := SymbolAt('Haupt', 'FStand :=');
  Assert.AreEqual('atlas delphi . . Werkzeug/TRechner#FStand.', mSymbol);
  Assert.AreEqual(ReferencePlaces(cHauptFile, cUnitHaupt, 'FStand :=', True),
    Places(mSymbol, cScipRoleWriteAccess));
  Assert.AreEqual('Haupt.pas:10:4 Werkzeug.pas:17:2', Places(mSymbol, cScipRoleWriteAccess));
  Assert.AreEqual(ReferencePlaces(cHauptFile, cUnitHaupt, 'FStand :=', False), Places(mSymbol, 0));
end;

procedure TScipExportTests.OverloadsAreDistinctAndStable;
var
  mTwo, mOne: string;
  mFirst, mSecond: TScipDocument;
  mIndex: Integer;
begin
  mTwo := SymbolAt('Haupt', 'Summe(1');
  mOne := SymbolAt('Haupt', 'Summe(3');
  Assert.AreEqual('atlas delphi . . Werkzeug/TRechner#Summe(TZahl).', mOne);
  Assert.AreNotEqual(mTwo, mOne);
  mFirst := DocumentOf('Werkzeug');
  mSecond := DocumentOf('Werkzeug');
  Assert.AreEqual(Length(mFirst.Occurrences), Length(mSecond.Occurrences));
  for mIndex := 0 to High(mFirst.Occurrences) do
  begin
    Assert.AreEqual(mFirst.Occurrences[mIndex].Symbol, mSecond.Occurrences[mIndex].Symbol);
  end;
end;

procedure TScipExportTests.TwoInterfaceOverloadsHaveTheirOwnPlaces;
var
  mProject: TScipTestProject;
begin
  mProject := TScipTestProject.Create;
  try
    mProject.AddUnit('Lager', 'unit Lager;'#10'interface'#10'type'#10'  IStore = interface'#10 +
      '    procedure Save(const AName: string); overload;'#10'    procedure Save(AId: Integer); overload;'#10 +
      '  end;'#10'implementation'#10'procedure Lauf(AStore: IStore);'#10'begin'#10'  AStore.Save(1);'#10 +
      '  AStore.Save(''a'');'#10'end;'#10'end.');
    Assert.AreEqual('D Lager/IStore#Save(string).', mProject.SymbolAt('Lager', 'Save(const'));
    Assert.AreEqual('D Lager/IStore#Save(Integer).', mProject.SymbolAt('Lager', 'Save(AId'));
    Assert.AreEqual('Lager/IStore#Save(Integer).', mProject.SymbolAt('Lager', 'Save(1'));
    Assert.AreEqual('Lager/IStore#Save(string).', mProject.SymbolAt('Lager', 'Save(''a'));
  finally
    mProject.Free;
  end;
end;

procedure TScipExportTests.SymbolsCarryHoverAndAncestor;
var
  mDocument: TScipDocument;
  mSumme, mRechner: TScipSymbolInformation;
begin
  mDocument := DocumentOf('Werkzeug');
  mSumme := InformationOf(mDocument, 'atlas delphi . . Werkzeug/TRechner#Summe(TZahl-TZahl).');
  mRechner := InformationOf(mDocument, 'atlas delphi . . Werkzeug/TRechner#');
  Assert.AreEqual('Summe', mSumme.DisplayName);
  Assert.AreEqual(26, mSumme.Kind);
  Assert.AreEqual<Integer>(2, Length(mSumme.Documentation));
  Assert.StartsWith('```pascal'#10'function Summe(A, B: TZahl): TZahl', mSumme.Documentation[0]);
  Assert.AreEqual('Addiert zwei Zahlen.', mSumme.Documentation[1]);
  Assert.AreEqual<Integer>(1, Length(mRechner.Relationships));
  Assert.AreEqual('atlas delphi . . Werkzeug/TGrund#', mRechner.Relationships[0].Symbol);
  Assert.IsTrue(mRechner.Relationships[0].IsImplementation);
end;

procedure TScipExportTests.LibrarySymbolsAreExternal;
var
  mExternal: TArray<TScipSymbolInformation>;
begin
  Assert.AreEqual('atlas delphi . . Basis/TZahl#', SymbolAt('Werkzeug', 'TZahl;'));
  mExternal := FExport.ExternalSymbols;
  // Die Unit aus der uses-Liste und ihr Typ.
  Assert.AreEqual<Integer>(2, Length(mExternal));
  Assert.AreEqual('atlas delphi . . Basis/', mExternal[0].Symbol);
  Assert.AreEqual('atlas delphi . . Basis/TZahl#', mExternal[1].Symbol);
  Assert.AreEqual('TZahl', mExternal[1].DisplayName);
  Assert.AreEqual<Integer>(0, Length(mExternal[1].Documentation));
end;

procedure TScipExportTests.ParametersAreLocal;
var
  mDocument: TScipDocument;
  mOccurrence: TScipOccurrence;
  mSymbol: string;
  mDefinitions: Integer;
begin
  mSymbol := SymbolAt('Werkzeug', 'A;');
  Assert.StartsWith('local ', mSymbol);
  mDocument := DocumentOf('Werkzeug');
  Assert.AreEqual('Werkzeug.pas', mDocument.RelativePath);
  mDefinitions := 0;
  for mOccurrence in mDocument.Occurrences do
  begin
    if (mOccurrence.Symbol = mSymbol) and (mOccurrence.Roles and cScipRoleDefinition <> 0) then
    begin
      Inc(mDefinitions);
    end;
  end;
  Assert.AreEqual(1, mDefinitions);
  Assert.IsTrue(InformationOf(mDocument, mSymbol).Symbol = mSymbol, 'Symbolinformation des Parameters');
  Assert.AreEqual('A', InformationOf(mDocument, mSymbol).DisplayName);
end;

procedure TScipExportTests.SymbolsAreUnique;
var
  mDocument: TScipDocument;
  mInfo: TScipSymbolInformation;
  mSeen: string;
begin
  mDocument := DocumentOf('Werkzeug');
  mSeen := '|';
  for mInfo in mDocument.Symbols do
  begin
    Assert.IsFalse(Pos('|' + mInfo.Symbol + '|', mSeen) > 0, 'doppelt: ' + mInfo.Symbol);
    mSeen := mSeen + mInfo.Symbol + '|';
  end;
  Assert.IsFalse(Pos('Summe().', mSeen) > 0, mSeen);
  Assert.StartsWith('```pascal'#10'function Summe(A, B: TZahl)', InformationOf(mDocument,
    'atlas delphi . . Werkzeug/TRechner#Summe(TZahl-TZahl).').Documentation[0]);
end;

procedure TScipExportTests.UnitsOutsideTheExportAreExternal;
var
  mSource: TScipExportSource;
  mExport: TScipExport;
  mUnit: TUnitIndex;
  mDocument: TScipDocument;
  mInfo: TScipSymbolInformation;
  mNames: string;
begin
  mSource := Default(TScipExportSource);
  mSource.Index := FIndex;
  mSource.ReadText := ReadTestText;
  mSource.Root := cRoot;
  mSource.Files := [cHauptFile];
  mExport := TScipExport.Create(mSource);
  try
    Assert.IsTrue(FIndex.FindUnit('Haupt', mUnit));
    Assert.IsTrue(mExport.Document(FResolver, mUnit, mDocument));
    mNames := '';
    for mInfo in mExport.ExternalSymbols do
    begin
      mNames := mNames + mInfo.Symbol + '|';
    end;
  finally
    mExport.Free;
  end;
  Assert.Contains(mNames, 'atlas delphi . . Werkzeug/TRechner#|');
  Assert.Contains(mNames, 'atlas delphi . . Werkzeug/TRechner#Summe(TZahl-TZahl).|');
end;

procedure TScipExportTests.UnitNameIsNoLocal;
var
  mOccurrence: TScipOccurrence;
begin
  for mOccurrence in DocumentOf('Werkzeug').Occurrences do
  begin
    if mOccurrence.Range.StartPos.Line = 0 then
    begin
      Assert.AreEqual('atlas delphi . . Werkzeug/', mOccurrence.Symbol);
      Assert.AreEqual(cScipRoleDefinition, mOccurrence.Roles);
    end;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TScipExportTests);

end.
