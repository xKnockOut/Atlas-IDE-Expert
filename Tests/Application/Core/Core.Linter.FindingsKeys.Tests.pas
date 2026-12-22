unit Core.Linter.FindingsKeys.Tests;

// Tests der Schlüssel des Befund-Caches (#3957, Teil 2) auf einem Index im Speicher: Basis ← Mitte (interface) ←
// Oben (implementation), Basis ← Neben (implementation) ← Unten, dazu Fremd ohne uses. Eine Änderung nur im
// implementation-Teil von Basis lässt die Schlüssel der anderen Units gleich; eine Änderung im interface-Teil ändert
// die Schlüssel ihrer Hülle (Mitte, Oben über Mittes interface-uses, Neben), nicht die von Unten und Fremd.
// Formular- und Include-Dateien zählen wie der interface-Teil; Units außerhalb des Index folgen dem Projekt.
// Der Stand der Deklarationen ("(deklarationen)") folgt nicht den Rümpfen: interface-Teil, uses, Symbole des
// implementation-Teils ohne ihre Zeilen, was der Index aus Rümpfen ableitet, Formular- und Include-Dateien.

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Core.Linter.FindingsKeys;

type
  [TestFixture]
  TLinterFindingsKeysTests = class
  private
    FTexts: TDictionary<string, string>;
    FStamps: TDictionary<string, string>;
    FUnits: TArray<TUnitIndex>;
    procedure AddUnit(const AName, AInterfaceUses, AImplementationUses: string);
    function NewKeys: TLinterFindingsKeys;
    /// <summary>Schlüssel aller Units nach Name: "Name=Schlüssel" je Zeile.</summary>
    function AllKeys: TDictionary<string, string>;
    /// <summary>Namen der Units, deren Schlüssel sich gegenüber ABefore geändert hat, sortiert und mit Komma.</summary>
    function Changed(ABefore: TDictionary<string, string>): string;
    procedure SetText(const AName, AText: string);
    /// <summary>Gibt der Unit AUnit (Stelle in FUnits) die Routine AName mit ADirectives, ohne ihren Text zu ändern.
    /// </summary>
    procedure AddRoutine(AUnit: Integer; const AName: string; const ADirectives: TArray<string>);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SameInputsGiveSameKeys;
    [Test]
    procedure ImplementationChangeKeepsOtherKeys;
    [Test]
    procedure InterfaceChangeChangesHull;
    [Test]
    procedure FormOfHullUnitCounts;
    [Test]
    procedure OwnFormCounts;
    /// <summary>component-palette-icon liest die Ressourcendateien aus {$R …} der Unit: neben der Unit mit ihrem
    /// Namen („*“) oder mit eigenem Namen. Andere Units und das Projekt sehen sie nicht.</summary>
    [Test]
    procedure OwnResourceFilesCount;
    /// <summary>Auch eine .rc neben der genannten .res und die .res zu einem Namen ohne Endung zählen.</summary>
    [Test]
    procedure ResourceSourceBesideResourceCounts;
    /// <summary>Eine Ressource mit vollem Pfad zählt an ihrer Stelle, nicht neben der Unit.</summary>
    [Test]
    procedure AbsoluteResourcePathCounts;
    /// <summary>Routinen mit noreturn ändern den Kontrollfluss jeder Unit, die ihren Namen ruft: Sie zählen für alle.
    /// </summary>
    [Test]
    procedure NoReturnRoutinesCountEverywhere;
    [Test]
    procedure IncludeOfHullUnitCounts;
    [Test]
    procedure FileOutsideIndexFollowsProject;
    [Test]
    procedure ProjectKeyFollowsProjectUnits;
    [Test]
    procedure LibraryKeyFollowsLibraryUnits;
    [Test]
    procedure DeclarationsFollowImplementationUses;
    [Test]
    procedure DeclarationsFollowImplementationSymbols;
    [Test]
    procedure MovedImplementationSymbolKeepsDeclarations;
    [Test]
    procedure DeclarationsFollowOwnershipOfRoutines;
    [Test]
    procedure UnitKeyShowsOwnPartAndHull;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Atlas.Common.Documents.Contract;

function FileOf(const AName: string): string;
begin
  Result := '/projekt/' + AName + '.pas';
end;

function UnitText(const AName, AInterfaceUses, AImplementationUses, ADeclaration, ABody: string): string;
begin
  Result := 'unit ' + AName + ';'#13#10'interface'#13#10;
  if AInterfaceUses <> '' then
  begin
    Result := Result + 'uses ' + AInterfaceUses + ';'#13#10;
  end;
  Result := Result + ADeclaration + #13#10'implementation'#13#10;
  if AImplementationUses <> '' then
  begin
    Result := Result + 'uses ' + AImplementationUses + ';'#13#10;
  end;
  Result := Result + ABody + #13#10'end.'#13#10;
end;

function NamesOf(const AList: string): TArray<string>;
begin
  Result := nil;
  if AList <> '' then
  begin
    Result := AList.Split([',']);
  end;
end;

{ TLinterFindingsKeysTests }

procedure TLinterFindingsKeysTests.Setup;
begin
  FTexts := TDictionary<string, string>.Create;
  FStamps := TDictionary<string, string>.Create;
  FUnits := nil;
  AddUnit('Basis', '', '');
  AddUnit('Mitte', 'Basis', '');
  AddUnit('Oben', '', 'Mitte');
  AddUnit('Neben', '', 'Basis');
  AddUnit('Unten', 'Neben', '');
  AddUnit('Fremd', '', '');
end;

procedure TLinterFindingsKeysTests.TearDown;
begin
  FStamps.Free;
  FTexts.Free;
end;

procedure TLinterFindingsKeysTests.AddUnit(const AName, AInterfaceUses, AImplementationUses: string);
var
  mUnit: TUnitIndex;
begin
  mUnit := Default(TUnitIndex);
  mUnit.UnitName := AName;
  mUnit.FileName := FileOf(AName);
  mUnit.InterfaceUses := NamesOf(AInterfaceUses);
  mUnit.ImplementationUses := NamesOf(AImplementationUses);
  FUnits := FUnits + [mUnit];
  SetText(AName, UnitText(AName, AInterfaceUses, AImplementationUses, 'procedure Run;',
    'procedure Run;'#13#10'begin'#13#10'end;'));
end;

procedure TLinterFindingsKeysTests.SetText(const AName, AText: string);
var
  mIndex: Integer;
begin
  FTexts.AddOrSetValue(FileOf(AName), AText);
  for mIndex := 0 to High(FUnits) do
  begin
    if FUnits[mIndex].UnitName = AName then
    begin
      // Wie der Index: Hash des Inhalts.
      FUnits[mIndex].Hash := AText;
    end;
  end;
end;

function TLinterFindingsKeysTests.NewKeys: TLinterFindingsKeys;
var
  mTexts, mStamps: TDictionary<string, string>;
begin
  mTexts := FTexts;
  mStamps := FStamps;
  Result := TLinterFindingsKeys.Create(FUnits, nil,
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := mTexts.TryGetValue(AFileName, AText);
    end,
    function(const AFileName: string): string
    begin
      if not mStamps.TryGetValue(AFileName, Result) then
      begin
        Result := '';
      end;
    end);
end;

function TLinterFindingsKeysTests.AllKeys: TDictionary<string, string>;
var
  mKeys: TLinterFindingsKeys;
  mUnit: TUnitIndex;
begin
  Result := TDictionary<string, string>.Create;
  mKeys := NewKeys;
  try
    for mUnit in FUnits do
    begin
      if not mUnit.Library_ then
      begin
        Result.Add(mUnit.UnitName, mKeys.UnitKey(mUnit.FileName, FTexts[mUnit.FileName]));
      end;
    end;
    Result.Add('(projekt)', mKeys.ProjectKey);
    Result.Add('(deklarationen)', mKeys.DeclarationsKey);
    Result.Add('(bibliothek)', mKeys.LibraryKey);
  finally
    mKeys.Free;
  end;
end;

function TLinterFindingsKeysTests.Changed(ABefore: TDictionary<string, string>): string;
var
  mAfter: TDictionary<string, string>;
  mNames: TStringList;
  mPair: TPair<string, string>;
begin
  mAfter := AllKeys;
  mNames := TStringList.Create;
  try
    for mPair in ABefore do
    begin
      if mAfter[mPair.Key] <> mPair.Value then
      begin
        mNames.Add(mPair.Key);
      end;
    end;
    mNames.Sort;
    mNames.Delimiter := ',';
    mNames.StrictDelimiter := True;
    Result := mNames.DelimitedText;
  finally
    mNames.Free;
    mAfter.Free;
    ABefore.Free;
  end;
end;

procedure TLinterFindingsKeysTests.SameInputsGiveSameKeys;
begin
  Assert.AreEqual('', Changed(AllKeys));
end;

procedure TLinterFindingsKeysTests.ImplementationChangeKeepsOtherKeys;
var
  mBefore: TDictionary<string, string>;
begin
  mBefore := AllKeys;
  SetText('Basis', UnitText('Basis', '', '', 'procedure Run;', 'procedure Run;'#13#10'begin'#13#10'  Writeln;'#13#10 +
    'end;'));
  Assert.AreEqual('(projekt),Basis', Changed(mBefore));
end;

procedure TLinterFindingsKeysTests.InterfaceChangeChangesHull;
var
  mBefore: TDictionary<string, string>;
begin
  mBefore := AllKeys;
  SetText('Basis', UnitText('Basis', '', '', 'procedure Run(A: Integer);',
    'procedure Run(A: Integer);'#13#10'begin'#13#10'end;'));
  // Oben sieht Basis über Mittes interface-uses, Unten sieht Neben, aber nicht dessen implementation-uses.
  Assert.AreEqual('(deklarationen),(projekt),Basis,Mitte,Neben,Oben', Changed(mBefore));
end;

procedure TLinterFindingsKeysTests.FormOfHullUnitCounts;
var
  mBefore: TDictionary<string, string>;
begin
  // Ein geerbtes Formular liest die Formulardatei des Vorfahren mit.
  FStamps.AddOrSetValue('/projekt/Basis.dfm', '1');
  mBefore := AllKeys;
  FStamps.AddOrSetValue('/projekt/Basis.dfm', '2');
  Assert.AreEqual('(deklarationen),(projekt),Basis,Mitte,Neben,Oben', Changed(mBefore));
end;

procedure TLinterFindingsKeysTests.OwnFormCounts;
var
  mBefore: TDictionary<string, string>;
begin
  mBefore := AllKeys;
  FStamps.AddOrSetValue('/projekt/Fremd.fmx', '1');
  Assert.AreEqual('(deklarationen),(projekt),Fremd', Changed(mBefore));
end;

procedure TLinterFindingsKeysTests.OwnResourceFilesCount;
var
  mBefore: TDictionary<string, string>;
begin
  SetText('Basis', UnitText('Basis', '', '', '{$R *.dcr}'#13#10'{$RESOURCE ''Bilder\Symbole.res'' ''Symbole.rc''}', ''));
  FStamps.AddOrSetValue('/projekt/Basis.dcr', '1');
  mBefore := AllKeys;
  FStamps.AddOrSetValue('/projekt/Basis.dcr', '2');
  Assert.AreEqual('Basis', Changed(mBefore));
  mBefore := AllKeys;
  FStamps.AddOrSetValue('/projekt/Bilder/Symbole.res', '1');
  Assert.AreEqual('Basis', Changed(mBefore));
  mBefore := AllKeys;
  FStamps.AddOrSetValue('/projekt/Fremd.dcr', '1');
  Assert.AreEqual('', Changed(mBefore), 'ohne {$R} liest niemand die Datei');
end;

procedure TLinterFindingsKeysTests.ResourceSourceBesideResourceCounts;
var
  mBefore: TDictionary<string, string>;
begin
  // compiler-directive-invalid meldet eine fehlende .res nicht, wenn daneben eine .rc liegt.
  SetText('Basis', UnitText('Basis', '', '', '{$R Symbole.res}'#13#10'{$R Bilder}', ''));
  mBefore := AllKeys;
  FStamps.AddOrSetValue('/projekt/Symbole.rc', '1');
  Assert.AreEqual('Basis', Changed(mBefore));
  mBefore := AllKeys;
  FStamps.AddOrSetValue('/projekt/Bilder.res', '1');
  Assert.AreEqual('Basis', Changed(mBefore), 'ohne Endung sucht der Compiler die .res');
end;

procedure TLinterFindingsKeysTests.AddRoutine(AUnit: Integer; const AName: string; const ADirectives: TArray<string>);
var
  mRoutine: TIndexSymbol;
begin
  mRoutine := Default(TIndexSymbol);
  mRoutine.Kind := TIndexSymbolKind.Routine;
  mRoutine.Name := AName;
  mRoutine.Directives := ADirectives;
  FUnits[AUnit].Symbols := FUnits[AUnit].Symbols + [mRoutine];
end;

procedure TLinterFindingsKeysTests.NoReturnRoutinesCountEverywhere;
const
  cAll = '(deklarationen),Basis,Fremd,Mitte,Neben,Oben,Unten';
var
  mBefore: TDictionary<string, string>;
begin
  mBefore := AllKeys;
  AddRoutine(High(FUnits), 'Abbruch', TArray<string>.Create('noreturn'));
  Assert.AreEqual(cAll, Changed(mBefore), 'neu in Fremd');
  mBefore := AllKeys;
  AddRoutine(0, 'abbruch', nil);
  Assert.AreEqual(cAll, Changed(mBefore), 'gleicher Name ohne noreturn in Basis');
  mBefore := AllKeys;
  AddRoutine(0, 'Anders', nil);
  Assert.AreEqual('(deklarationen)', Changed(mBefore));
end;

procedure TLinterFindingsKeysTests.AbsoluteResourcePathCounts;
var
  mBefore: TDictionary<string, string>;
begin
  SetText('Basis', UnitText('Basis', '', '', '{$R /ablage/Symbole.res}', ''));
  mBefore := AllKeys;
  FStamps.AddOrSetValue('/ablage/Symbole.res', '1');
  Assert.AreEqual('Basis', Changed(mBefore));
end;

procedure TLinterFindingsKeysTests.IncludeOfHullUnitCounts;
var
  mBefore: TDictionary<string, string>;
begin
  FUnits[0].Includes := ['/projekt/Basis.inc'];
  FStamps.AddOrSetValue('/projekt/Basis.inc', '1');
  mBefore := AllKeys;
  FStamps.AddOrSetValue('/projekt/Basis.inc', '2');
  Assert.AreEqual('(deklarationen),(projekt),Basis,Mitte,Neben,Oben', Changed(mBefore));
end;

procedure TLinterFindingsKeysTests.FileOutsideIndexFollowsProject;
var
  mKeys: TLinterFindingsKeys;
  mBefore: string;
begin
  mKeys := NewKeys;
  try
    mBefore := mKeys.UnitKey('/projekt/Lose.pas', 'unit Lose;');
  finally
    mKeys.Free;
  end;
  SetText('Fremd', UnitText('Fremd', '', '', 'procedure Run;', 'procedure Run;'#13#10'begin'#13#10'  Halt;'#13#10 +
    'end;'));
  mKeys := NewKeys;
  try
    Assert.AreNotEqual(mBefore, mKeys.UnitKey('/projekt/Lose.pas', 'unit Lose;'));
  finally
    mKeys.Free;
  end;
end;

procedure TLinterFindingsKeysTests.ProjectKeyFollowsProjectUnits;
var
  mBefore: TDictionary<string, string>;
begin
  mBefore := AllKeys;
  FUnits[High(FUnits)].Hash := 'anders';
  Assert.AreEqual('(projekt)', Changed(mBefore));
end;

procedure TLinterFindingsKeysTests.LibraryKeyFollowsLibraryUnits;
var
  mBefore: TDictionary<string, string>;
  mLibrary: TUnitIndex;
begin
  mLibrary := Default(TUnitIndex);
  mLibrary.UnitName := 'System.SysUtils';
  mLibrary.FileName := '/rtl/System.SysUtils.pas';
  mLibrary.Hash := 'rtl-1';
  mLibrary.Library_ := True;
  FUnits := FUnits + [mLibrary];
  mBefore := AllKeys;
  FUnits[High(FUnits)].Hash := 'rtl-2';
  Assert.AreEqual('(bibliothek)', Changed(mBefore), 'Bibliotheks-Units stehen im Laufschlüssel');
end;

procedure TLinterFindingsKeysTests.DeclarationsFollowImplementationUses;
var
  mBefore: TDictionary<string, string>;
begin
  // unused-uses, uses-cycle und unused-unit lesen den Uses-Graphen aller Units.
  mBefore := AllKeys;
  FUnits[High(FUnits)].ImplementationUses := ['Unten'];
  FUnits[High(FUnits)].Hash := 'anders';
  Assert.AreEqual('(deklarationen),(projekt),Fremd', Changed(mBefore), 'Fremd sieht jetzt Unten');
end;

function ImplementationSymbol(const AName: string; ALine: Integer): TIndexSymbol;
begin
  Result := Default(TIndexSymbol);
  Result.Name := AName;
  Result.Kind := TIndexSymbolKind.Routine;
  Result.Range := TTextRange.Create(ALine, 0, ALine + 3, 4);
  Result.SelectionRange := TTextRange.Create(ALine, 10, ALine, 10 + Length(AName));
  Result.Signature := 'procedure ' + AName + ';';
end;

procedure TLinterFindingsKeysTests.DeclarationsFollowImplementationSymbols;
var
  mBefore: TDictionary<string, string>;
begin
  FUnits[High(FUnits)].Symbols := [ImplementationSymbol('Helfer', 5)];
  mBefore := AllKeys;
  FUnits[High(FUnits)].Symbols := [ImplementationSymbol('Helfer', 5), ImplementationSymbol('Zweiter', 9)];
  Assert.AreEqual('(deklarationen)', Changed(mBefore));
end;

procedure TLinterFindingsKeysTests.MovedImplementationSymbolKeepsDeclarations;
var
  mBefore: TDictionary<string, string>;
begin
  // Eine Zeile mehr in einem Rumpf verschiebt alles darunter; andere Units sehen davon nichts.
  FUnits[High(FUnits)].Symbols := [ImplementationSymbol('Helfer', 5)];
  mBefore := AllKeys;
  FUnits[High(FUnits)].Symbols := [ImplementationSymbol('Helfer', 6)];
  Assert.AreEqual('', Changed(mBefore));
end;

procedure TLinterFindingsKeysTests.DeclarationsFollowOwnershipOfRoutines;
var
  mBefore: TDictionary<string, string>;
  mSymbol: TIndexSymbol;
begin
  // Aus dem Rumpf abgeleitet, aber an der Deklaration im interface-Teil: Aufrufer in anderen Units lesen es.
  mSymbol := ImplementationSymbol('Nimm', 3);
  mSymbol.InInterface := True;
  FUnits[High(FUnits)].Symbols := [mSymbol];
  mBefore := AllKeys;
  mSymbol.ParamOwnership := 'frei';
  FUnits[High(FUnits)].Symbols := [mSymbol];
  Assert.AreEqual('(deklarationen)', Changed(mBefore));
end;

procedure TLinterFindingsKeysTests.UnitKeyShowsOwnPartAndHull;
var
  mKeys: TLinterFindingsKeys;
  mBefore, mAfter: string;
begin
  mKeys := NewKeys;
  try
    mBefore := mKeys.UnitKey(FileOf('Mitte'), FTexts[FileOf('Mitte')]);
    mAfter := mKeys.UnitKey(FileOf('Mitte'), 'unit Mitte;');
    Assert.AreNotEqual(TLinterFindingsKeys.OwnPart(mBefore), TLinterFindingsKeys.OwnPart(mAfter), 'eigener Text');
    Assert.AreEqual(Copy(mBefore, Length(TLinterFindingsKeys.OwnPart(mBefore)) + 1, MaxInt),
      Copy(mAfter, Length(TLinterFindingsKeys.OwnPart(mAfter)) + 1, MaxInt), 'Hülle gleich');
  finally
    mKeys.Free;
  end;
  SetText('Basis', UnitText('Basis', '', '', 'procedure Run(A: Integer);', ''));
  mKeys := NewKeys;
  try
    mAfter := mKeys.UnitKey(FileOf('Mitte'), FTexts[FileOf('Mitte')]);
    Assert.AreEqual(TLinterFindingsKeys.OwnPart(mBefore), TLinterFindingsKeys.OwnPart(mAfter), 'eigener Teil gleich');
    Assert.AreNotEqual(mBefore, mAfter, 'Hülle geändert');
  finally
    mKeys.Free;
  end;
end;

end.
