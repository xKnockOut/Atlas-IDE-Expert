unit Core.Linter.FindingsKeys.Tests;

// Tests der Schlüssel des Befund-Caches (#3957, Teil 2) auf einem Index im Speicher: Basis ← Mitte (interface) ←
// Oben (implementation), Basis ← Neben (implementation) ← Unten, dazu Fremd ohne uses. Eine Änderung nur im
// implementation-Teil von Basis lässt die Schlüssel der anderen Units gleich; eine Änderung im interface-Teil ändert
// die Schlüssel ihrer Hülle (Mitte, Oben über Mittes interface-uses, Neben), nicht die von Unten und Fremd.
// Formular- und Include-Dateien zählen wie der interface-Teil; Units außerhalb des Index folgen dem Projekt.
// Der Stand der Deklarationen ("(deklarationen)") folgt nicht den Rümpfen: interface-Teil, uses, Symbole des
// implementation-Teils ohne ihre Zeilen, was der Index aus Rümpfen ableitet, Formular- und Include-Dateien.
// Bibliotheks-Units (Teil 5) zählen mit ihrem ganzen Inhalt, aber nur bei den Units, die sie über uses erreichen, und
// im Stand des Projekts; ob eine unbenutzte schon im Index steht, ändert nichts.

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
    /// <summary>Bibliotheks-Unit AName mit den uses AInterfaceUses und dem Inhalt '1'.</summary>
    procedure AddLibrary(const AName, AInterfaceUses: string);
    /// <summary>Setzt den Inhalt der Unit AName im Index, ohne ihren Text.</summary>
    procedure SetHash(const AName, AHash: string);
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
    /// <summary>Lädt der Server während der Prüfung eine unbenutzte Bibliotheks-Unit nach, ändern deren Routinen mit
    /// noreturn keinen Schlüssel: Sonst prüfte der nächste Lauf alles neu.</summary>
    [Test]
    procedure NoReturnOfUnusedLibraryDoesNotCount;
    /// <summary>Eine verwendete Bibliotheks-Unit mit einer Routine gleichen Namens ohne noreturn zählt für alle.
    /// </summary>
    [Test]
    procedure NoReturnFollowsUsedLibrary;
    [Test]
    procedure IncludeOfHullUnitCounts;
    /// <summary>Ist eine verwendete Unit auf der Platte neuer als im Index, rechnen die Regeln noch mit ihrer alten
    /// Fassung: Dieser Stand hat eigene Schlüssel und gilt nicht mehr, sobald der Index nachgezogen hat.</summary>
    [Test]
    procedure UsedUnitNewerThanIndexHasOwnKeys;
    /// <summary>Dasselbe für eine Include-Datei, die neuer ist als die Fassung, mit der der Index entstand.</summary>
    [Test]
    procedure IncludeNewerThanIndexHasOwnKeys;
    /// <summary>Nach einem Checkout hat die Include-Datei einen neuen Zeitstempel und denselben Inhalt; liest der Index
    /// sie neu ein, gelten die alten Schlüssel weiter.</summary>
    [Test]
    procedure SameIncludeWithNewTimeKeepsKeys;
    [Test]
    procedure FileOutsideIndexFollowsProject;
    [Test]
    procedure ProjectKeyFollowsProjectUnits;
    [Test]
    procedure LibraryChangeReachesItsUsers;
    [Test]
    procedure LibraryOfImplementationCountsForItsUnit;
    [Test]
    procedure UnusedLibraryUnitDoesNotCount;
    [Test]
    procedure LibraryCycleEnds;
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
    /// <summary>Text und Index passen nur zusammen, wenn der Index genau diesen Inhalt kennt; Dateien, die er nicht
    /// kennt, sind immer gedeckt.</summary>
    [Test]
    procedure CoversOnlyTheIndexedText;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Cache;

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
  FUnits := nil;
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
      FUnits[mIndex].Hash := TIndexCache.HashOf(AText);
    end;
  end;
end;

function TLinterFindingsKeysTests.NewKeys: TLinterFindingsKeys;
var
  mTexts, mStamps: TDictionary<string, string>;
  mFiles: TLinterFileStates;
begin
  mTexts := FTexts;
  mStamps := FStamps;
  mFiles.Stamp :=
    function(const AFileName: string): string
    begin
      if not mStamps.TryGetValue(AFileName, Result) then
      begin
        Result := '';
      end;
    end;
  // Der Index vergleicht Zeitstempel; hier ist es dieselbe Zahl.
  mFiles.IndexStamp :=
    function(const AFileName: string): Int64
    var
      mStamp: string;
    begin
      Result := -1;
      if mStamps.TryGetValue(AFileName, mStamp) then
      begin
        Result := StrToInt64(mStamp);
      end;
    end;
  Result := TLinterFindingsKeys.Create(FUnits, nil,
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := mTexts.TryGetValue(AFileName, AText);
    end, mFiles);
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

procedure TLinterFindingsKeysTests.NoReturnOfUnusedLibraryDoesNotCount;
var
  mBefore: TDictionary<string, string>;
begin
  mBefore := AllKeys;
  AddLibrary('RtlSpaeter', '');
  AddRoutine(High(FUnits), 'ErrorAt', TArray<string>.Create('noreturn'));
  Assert.AreEqual('', Changed(mBefore));
end;

procedure TLinterFindingsKeysTests.NoReturnFollowsUsedLibrary;
var
  mBefore: TDictionary<string, string>;
begin
  AddRoutine(High(FUnits), 'Abbruch', TArray<string>.Create('noreturn'));
  AddLibrary('RtlBenutzt', '');
  FUnits[0].ImplementationUses := ['RtlBenutzt'];
  mBefore := AllKeys;
  AddRoutine(High(FUnits), 'Abbruch', nil);
  Assert.AreEqual('Basis,Fremd,Mitte,Neben,Oben,Unten', Changed(mBefore));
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

procedure TLinterFindingsKeysTests.UsedUnitNewerThanIndexHasOwnKeys;
var
  mStale: TDictionary<string, string>;
  mText: string;
begin
  mText := UnitText('Basis', '', '', 'procedure Run(A: Integer);', 'procedure Run(A: Integer);'#13#10'begin'#13#10'end;');
  // Gespeichert, aber noch nicht im Index.
  FTexts.AddOrSetValue(FileOf('Basis'), mText);
  mStale := AllKeys;
  SetText('Basis', mText);
  Assert.AreEqual('(deklarationen),(projekt),Mitte,Neben,Oben', Changed(mStale));
end;

procedure TLinterFindingsKeysTests.IncludeNewerThanIndexHasOwnKeys;
var
  mStale: TDictionary<string, string>;
begin
  FUnits[0].Includes := ['/projekt/Basis.inc'];
  FUnits[0].IncludeStamps := [1];
  FStamps.AddOrSetValue('/projekt/Basis.inc', '2');
  mStale := AllKeys;
  FUnits[0].IncludeStamps := [2];
  Assert.AreEqual('(deklarationen),(projekt),Basis,Mitte,Neben,Oben', Changed(mStale));
end;

procedure TLinterFindingsKeysTests.SameIncludeWithNewTimeKeepsKeys;
var
  mBefore, mAfter: string;

  // AFileTime als Parameter: Eine Variable der äußeren Routine kann eine anonyme Methode hier nicht einfangen (E2555).
  function KeyAt(AIndexTime, AFileTime: Int64): string;
  var
    mFiles: TLinterFileStates;
    mKeys: TLinterFindingsKeys;
  begin
    FUnits[0].IncludeStamps := [AIndexTime];
    mFiles.Stamp :=
      function(const AFileName: string): string
      begin
        Result := 'Inhalt';
      end;
    mFiles.IndexStamp :=
      function(const AFileName: string): Int64
      begin
        Result := AFileTime;
      end;
    mKeys := TLinterFindingsKeys.Create(FUnits, nil,
      function(const AFileName: string; out AText: string): Boolean
      begin
        AText := '';
        Result := False;
      end, mFiles);
    try
      Result := mKeys.ProjectKey + mKeys.UnitKey(FileOf('Basis'), '');
    finally
      mKeys.Free;
    end;
  end;

begin
  FUnits[0].Includes := ['/projekt/Basis.inc'];
  mBefore := KeyAt(100, 100);
  Assert.AreNotEqual(mBefore, KeyAt(100, 200), 'der Index kennt noch die alte Fassung');
  mAfter := KeyAt(200, 200);
  Assert.AreEqual(mBefore, mAfter);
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
  // Nur der Index kennt den neuen Inhalt: Was die Unit deklariert, ist damit offen.
  FUnits[High(FUnits)].Hash := 'anders';
  Assert.AreEqual('(deklarationen),(projekt)', Changed(mBefore));
end;

procedure TLinterFindingsKeysTests.AddLibrary(const AName, AInterfaceUses: string);
begin
  AddUnit(AName, AInterfaceUses, '');
  FUnits[High(FUnits)].Library_ := True;
  FUnits[High(FUnits)].Hash := '1';
end;

procedure TLinterFindingsKeysTests.SetHash(const AName, AHash: string);
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FUnits) do
  begin
    if FUnits[mIndex].UnitName = AName then
    begin
      FUnits[mIndex].Hash := AHash;
    end;
  end;
end;

procedure TLinterFindingsKeysTests.LibraryChangeReachesItsUsers;
var
  mBefore: TDictionary<string, string>;
begin
  AddLibrary('RtlTief', '');
  AddLibrary('RtlOben', 'RtlTief');
  FUnits[0].InterfaceUses := ['RtlOben'];
  mBefore := AllKeys;
  // Über RtlOben im interface von Basis bis zu allen, die Basis sehen.
  SetHash('RtlTief', '2');
  Assert.AreEqual('(deklarationen),(projekt),Basis,Mitte,Neben,Oben', Changed(mBefore));
end;

procedure TLinterFindingsKeysTests.LibraryOfImplementationCountsForItsUnit;
var
  mBefore: TDictionary<string, string>;
begin
  AddLibrary('RtlRumpf', '');
  FUnits[0].ImplementationUses := ['RtlRumpf'];
  mBefore := AllKeys;
  SetHash('RtlRumpf', '2');
  Assert.AreEqual('(deklarationen),(projekt),Basis', Changed(mBefore));
end;

procedure TLinterFindingsKeysTests.UnusedLibraryUnitDoesNotCount;
var
  mBefore: TDictionary<string, string>;
begin
  // Der Server lädt die übrige Bibliothek erst, wenn die Prüfung schon läuft.
  mBefore := AllKeys;
  AddLibrary('RtlSpaeter', 'Basis');
  Assert.AreEqual('', Changed(mBefore));
end;

procedure TLinterFindingsKeysTests.LibraryCycleEnds;
var
  mBefore: TDictionary<string, string>;
begin
  // Nur bei ungültigem Quelltext oder verdeckten Units möglich; der Schlüssel muss trotzdem entstehen.
  AddLibrary('RtlHin', 'RtlHer');
  AddLibrary('RtlHer', 'RtlHin');
  FUnits[High(FUnits) - 2].InterfaceUses := ['RtlHin'];
  mBefore := AllKeys;
  SetHash('RtlHer', '2');
  Assert.AreEqual('(deklarationen),(projekt),Fremd', Changed(mBefore));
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

procedure TLinterFindingsKeysTests.CoversOnlyTheIndexedText;
var
  mKeys: TLinterFindingsKeys;
  mText: string;
begin
  mText := FTexts[FileOf('Basis')];
  SetHash('Basis', TIndexCache.HashOf(mText));
  mKeys := NewKeys;
  try
    Assert.IsTrue(mKeys.Covers(FileOf('Basis'), mText), 'gleicher Inhalt');
    Assert.IsFalse(mKeys.Covers(FileOf('Basis'), mText + ' '), 'neuer als der Index');
    Assert.IsTrue(mKeys.Covers(FileOf('Unbekannt'), 'x'), 'nicht im Index');
  finally
    mKeys.Free;
  end;
end;

end.
