unit Atlas.Common.CommitMessage.Symbols.Tests;

// Tests der Zuordnung geänderter Dateien zu Symbolen für den Vorschlag einer Commit-Nachricht (#2587): neue,
// geänderte und entfernte Methoden, geänderte Klasse, neue Felder (nur gezählt), neue Klasse ohne ihre Mitglieder,
// neue Datei, nur Kommentar, uses, Routine im implementation-Teil, Formular, Include-Datei und andere Dateien.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.CommitMessage.Symbols;

type
  [TestFixture]
  TCommitSymbolsTests = class
  private
    function MapUnit(const AOld, ANew: string): TCommitUnit;
    function Describe(const AUnit: TCommitUnit): string;
    /// <summary>Prüft, dass sich von AOld nach cOld nichts geändert hat.</summary>
    procedure CheckNothing(const AOld: string);
  public
    [Test]
    procedure NewMethodIsAddedOnce;
    [Test]
    procedure ChangedMethodBody;
    /// <summary>Große Unit, je eine Zeile in der ersten und der letzten Routine geändert: Nur sie zählen.</summary>
    [Test]
    procedure LargeUnitNamesOnlyChangedRoutines;
    [Test]
    procedure RemovedMethod;
    [Test]
    procedure CommentOnlyCountsNothing;
    [Test]
    procedure BlankLinesCountNothing;
    [Test]
    procedure ChangedClassHeader;
    [Test]
    procedure NewFieldIsMember;
    [Test]
    procedure NewClassWithoutItsMembers;
    [Test]
    procedure NewFileListsItsSymbols;
    [Test]
    procedure UsesChangeIsWholeUnit;
    [Test]
    procedure ChangedRoutineInImplementation;
    [Test]
    procedure FormNamesItsClass;
    [Test]
    procedure IncludeFileIsWholeFile;
    [Test]
    procedure OtherFilesAreNotMapped;
    /// <summary>Gelöschte Unit: ihre Typen und Routinen als entfernt, Name aus dem alten Stand.</summary>
    [Test]
    procedure RemovedFileListsItsSymbols;
    /// <summary>Gelöschte Unit ohne Symbole, gelöschtes Formular und gelöschte Include-Datei.</summary>
    [Test]
    procedure RemovedFilesWithoutPascalSymbols;
    /// <summary>Eine lokale Routine steht für die Methode, in der sie liegt.</summary>
    [Test]
    procedure ChangedLocalRoutineNamesItsMethod;
    /// <summary>Eine neue Methode mit lokaler Routine ist neu, nicht auch geändert.</summary>
    [Test]
    procedure NewMethodWithLocalRoutineIsOnlyAdded;
    /// <summary>Eine auskommentierte Anweisung ändert ihre Methode.</summary>
    [Test]
    procedure CommentedOutLineCounts;
    /// <summary>Eine durch einen Kommentar ersetzte Anweisung ändert ihre Methode.</summary>
    [Test]
    procedure CodeReplacedByCommentCounts;
    /// <summary>Eine entfernte Leerzeile zählt nicht.</summary>
    [Test]
    procedure RemovedBlankLineCountsNothing;
    /// <summary>Eine entfernte Kommentarzeile zählt nicht.</summary>
    [Test]
    procedure RemovedCommentLineCountsNothing;
    /// <summary>Auch zwischen zwei Routinen zählt eine entfernte Leerzeile nicht.</summary>
    [Test]
    procedure RemovedBlankLineBetweenRoutinesCountsNothing;
    /// <summary>Neue Dateien ohne Symbole gelten als Ganzes und als neu.</summary>
    [Test]
    procedure NewFileWithoutSymbolsIsWholeUnit;
  end;

implementation

uses
  System.SysUtils;

const
  cHead =
    'unit Kasse.Drucken;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TBelegDrucker = class'#10 +
    '  public'#10 +
    '    procedure Drucke;'#10 +
    '    procedure Alt;'#10 +
    '  end;'#10 +
    'implementation'#10;
  cDrucke =
    'procedure TBelegDrucker.Drucke;'#10 +
    'begin'#10 +
    '  Writeln(1);'#10 +
    'end;'#10;
  cAlt =
    'procedure TBelegDrucker.Alt;'#10 +
    'begin'#10 +
    '  Writeln(2);'#10 +
    'end;'#10;
  cOld = cHead + cDrucke + cAlt + 'end.'#10;
  /// <summary>Alt mit einer lokalen Routine.</summary>
  cLocal =
    'procedure TBelegDrucker.Alt;'#10 +
    '  procedure Zeile;'#10 +
    '  begin'#10 +
    '    Writeln(3);'#10 +
    '  end;'#10 +
    'begin'#10 +
    '  Zeile;'#10 +
    'end;'#10;

{ TCommitSymbolsTests }

function TCommitSymbolsTests.MapUnit(const AOld, ANew: string): TCommitUnit;
var
  mFile: TCommitFile;
begin
  mFile := TCommitFile.Changed('C:\Kasse\Kasse.Drucken.pas', AOld, ANew);
  Assert.IsTrue(TCommitSymbols.TryOf(mFile, Result));
end;

function TCommitSymbolsTests.Describe(const AUnit: TCommitUnit): string;
const
  cStates: array[TCommitSymbolState] of string = ('+', '*', '-');
var
  mSymbol: TCommitSymbol;
begin
  Result := '';
  for mSymbol in AUnit.Symbols do
  begin
    Result := Result + cStates[mSymbol.State] + mSymbol.Name;
    if mSymbol.Member then
    begin
      Result := Result + '(m)';
    end;
    Result := Result + ' ';
  end;
  Result := Trim(Result);
end;

procedure TCommitSymbolsTests.CheckNothing(const AOld: string);
var
  mUnit: TCommitUnit;
begin
  mUnit := MapUnit(AOld, cOld);
  Assert.AreEqual('', Describe(mUnit));
  Assert.IsFalse(mUnit.WholeUnit);
end;

procedure TCommitSymbolsTests.NewMethodIsAddedOnce;
var
  mNew: string;
begin
  mNew := StringReplace(cHead, '    procedure Alt;'#10, '    procedure Alt;'#10'    procedure Erneut;'#10, []) +
    cDrucke + cAlt +
    'procedure TBelegDrucker.Erneut;'#10'begin'#10'  Drucke;'#10'end;'#10 + 'end.'#10;
  Assert.AreEqual('+TBelegDrucker.Erneut', Describe(MapUnit(cOld, mNew)));
end;

procedure TCommitSymbolsTests.ChangedMethodBody;
begin
  Assert.AreEqual('*TBelegDrucker.Drucke',
    Describe(MapUnit(cOld, StringReplace(cOld, 'Writeln(1)', 'Writeln(10)', []))));
end;

procedure TCommitSymbolsTests.LargeUnitNamesOnlyChangedRoutines;
const
  cCount = 450;
  cHeadLines = 3;
var
  mLines: TArray<string>;
  mIndex: Integer;
  mOld, mNew: string;
begin
  mLines := nil;
  SetLength(mLines, cHeadLines + cCount + 1);
  mLines[0] := 'unit Kasse.Drucken;';
  mLines[1] := 'interface';
  mLines[2] := 'implementation';
  for mIndex := 1 to cCount do
  begin
    mLines[cHeadLines + mIndex - 1] := Format('procedure P%0:d;'#10'var'#10'  I: Integer;'#10'begin'#10 +
      '  I := %0:d;'#10'  Writeln(I);'#10'end;'#10, [mIndex]);
  end;
  mLines[High(mLines)] := 'end.'#10;
  mOld := string.Join(#10, mLines);
  mNew := mOld.Replace('I := 1;', 'I := 1001;').Replace(Format('I := %d;', [cCount]), 'I := 1450;');
  Assert.AreEqual('*P1 *P450', Describe(MapUnit(mOld, mNew)));
end;

procedure TCommitSymbolsTests.RemovedMethod;
var
  mNew: string;
begin
  mNew := StringReplace(cHead, '    procedure Alt;'#10, '', []) + cDrucke + 'end.'#10;
  Assert.AreEqual('-TBelegDrucker.Alt', Describe(MapUnit(cOld, mNew)));
end;

procedure TCommitSymbolsTests.CommentOnlyCountsNothing;
var
  mUnit: TCommitUnit;
begin
  mUnit := MapUnit(cOld, StringReplace(cOld, 'Writeln(1);', 'Writeln(1); // Kopie', []));
  Assert.AreEqual('', Describe(mUnit));
  Assert.IsFalse(mUnit.WholeUnit);
end;

procedure TCommitSymbolsTests.BlankLinesCountNothing;
var
  mUnit: TCommitUnit;
begin
  mUnit := MapUnit(cOld, StringReplace(cOld, cAlt, #10#10 + cAlt, []));
  Assert.AreEqual('', Describe(mUnit));
  Assert.IsFalse(mUnit.WholeUnit);
end;

procedure TCommitSymbolsTests.ChangedClassHeader;
begin
  Assert.AreEqual('*TBelegDrucker',
    Describe(MapUnit(cOld, StringReplace(cOld, '= class'#10, '= class(TObject)'#10, []))));
end;

procedure TCommitSymbolsTests.NewFieldIsMember;
begin
  Assert.AreEqual('+TBelegDrucker.FKopien(m)',
    Describe(MapUnit(cOld, StringReplace(cOld, '  public'#10, '    FKopien: Integer;'#10'  public'#10, []))));
end;

procedure TCommitSymbolsTests.NewClassWithoutItsMembers;
var
  mNew: string;
begin
  mNew := StringReplace(cOld, '  end;'#10'implementation',
    '  end;'#10'  TBelegListe = class'#10'    FAuswahl: Integer;'#10'    procedure Waehle;'#10'  end;'#10 +
    'implementation', []);
  mNew := StringReplace(mNew, 'end.', 'procedure TBelegListe.Waehle;'#10'begin'#10'end;'#10'end.', []);
  Assert.AreEqual('+TBelegListe', Describe(MapUnit(cOld, mNew)));
end;

procedure TCommitSymbolsTests.NewFileListsItsSymbols;
var
  mUnit: TCommitUnit;
begin
  Assert.IsTrue(TCommitSymbols.TryOf(TCommitFile.Added('C:\Kasse\Kasse.Drucken.pas', cOld), mUnit));
  Assert.AreEqual('Kasse.Drucken', mUnit.UnitName);
  Assert.AreEqual('+TBelegDrucker', Describe(mUnit));
end;

procedure TCommitSymbolsTests.UsesChangeIsWholeUnit;
var
  mUnit: TCommitUnit;
begin
  mUnit := MapUnit(cOld, StringReplace(cOld, 'implementation'#10, 'implementation'#10'uses'#10'  SysUtils;'#10, []));
  Assert.AreEqual('', Describe(mUnit));
  Assert.IsTrue(mUnit.WholeUnit);
end;

procedure TCommitSymbolsTests.ChangedRoutineInImplementation;
var
  mOld: string;
begin
  mOld := StringReplace(cOld, 'end.', 'procedure Hilfe;'#10'begin'#10'  Writeln(3);'#10'end;'#10'end.', []);
  Assert.AreEqual('*Hilfe', Describe(MapUnit(mOld, StringReplace(mOld, 'Writeln(3)', 'Writeln(4)', []))));
end;

procedure TCommitSymbolsTests.FormNamesItsClass;
var
  mUnit: TCommitUnit;
begin
  Assert.IsTrue(TCommitSymbols.TryOf(TCommitFile.Changed('C:\Kasse\Kasse.Main.dfm',
    'object MainForm: TMainForm'#10'  Caption = ''A'''#10'end'#10,
    'object MainForm: TMainForm'#10'  Caption = ''B'''#10'end'#10), mUnit));
  Assert.AreEqual('Kasse.Main', mUnit.UnitName);
  Assert.IsTrue(mUnit.Form);
  Assert.AreEqual('*TMainForm', Describe(mUnit));
end;

procedure TCommitSymbolsTests.IncludeFileIsWholeFile;
var
  mUnit: TCommitUnit;
begin
  Assert.IsTrue(TCommitSymbols.TryOf(TCommitFile.Changed('C:\Kasse\Kasse.Defs.inc', '{$DEFINE A}'#10,
    '{$DEFINE B}'#10), mUnit));
  Assert.AreEqual('Kasse.Defs.inc', mUnit.UnitName);
  Assert.IsTrue(mUnit.WholeUnit);
  Assert.AreEqual('', Describe(mUnit));
end;

procedure TCommitSymbolsTests.OtherFilesAreNotMapped;
var
  mUnit: TCommitUnit;
begin
  Assert.IsFalse(TCommitSymbols.TryOf(TCommitFile.Changed('C:\Kasse\README.md', 'a', 'b'), mUnit));
end;

procedure TCommitSymbolsTests.RemovedFileListsItsSymbols;
var
  mUnit: TCommitUnit;
begin
  Assert.IsTrue(TCommitSymbols.TryOf(TCommitFile.Removed('C:\Kasse\Alt.pas', cOld), mUnit));
  Assert.AreEqual('-TBelegDrucker', Describe(mUnit));
  Assert.AreEqual('Kasse.Drucken', mUnit.UnitName, 'Name aus dem alten Stand');
  Assert.IsTrue(mUnit.Removed);
  Assert.IsFalse(mUnit.WholeUnit);
end;

procedure TCommitSymbolsTests.RemovedFilesWithoutPascalSymbols;
var
  mUnit: TCommitUnit;
begin
  Assert.IsTrue(TCommitSymbols.TryOf(TCommitFile.Removed('C:\Kasse\Kasse.Leer.pas',
    'unit Kasse.Leer;'#10'interface'#10'implementation'#10'end.'#10), mUnit));
  Assert.AreEqual('', Describe(mUnit));
  Assert.IsTrue(mUnit.WholeUnit and mUnit.Removed, 'Unit ohne Symbole');
  Assert.IsTrue(TCommitSymbols.TryOf(TCommitFile.Removed('C:\Kasse\Kasse.Drucken.dfm',
    'object BelegForm: TBelegForm'#10'end'#10), mUnit));
  Assert.AreEqual('-TBelegForm', Describe(mUnit));
  Assert.IsTrue(mUnit.Form and mUnit.Removed, 'Formular');
  Assert.IsTrue(TCommitSymbols.TryOf(TCommitFile.Removed('C:\Kasse\Defs.inc', '{$DEFINE X}'), mUnit));
  Assert.IsTrue(mUnit.WholeUnit and mUnit.Removed, 'Include-Datei');
end;

procedure TCommitSymbolsTests.ChangedLocalRoutineNamesItsMethod;
var
  mOld: string;
begin
  mOld := cHead + cDrucke + cLocal + 'end.'#10;
  Assert.AreEqual('*TBelegDrucker.Alt', Describe(MapUnit(mOld, mOld.Replace('(3)', '(4)'))));
end;

procedure TCommitSymbolsTests.NewMethodWithLocalRoutineIsOnlyAdded;
var
  mUnit: TCommitUnit;
begin
  mUnit := MapUnit(cHead.Replace('    procedure Alt;'#10, '') + cDrucke + 'end.'#10,
    cHead + cDrucke + cLocal + 'end.'#10);
  Assert.AreEqual('+TBelegDrucker.Alt', Describe(mUnit));
  Assert.IsFalse(mUnit.WholeUnit);
end;

procedure TCommitSymbolsTests.CommentedOutLineCounts;
begin
  Assert.AreEqual('*TBelegDrucker.Drucke', Describe(MapUnit(cOld, cOld.Replace('Writeln(1);', '// Writeln(1);'))));
end;

procedure TCommitSymbolsTests.CodeReplacedByCommentCounts;
begin
  Assert.AreEqual('*TBelegDrucker.Drucke', Describe(MapUnit(cOld.Replace('  Writeln(1);'#10,
    '  Vorher;'#10'  Writeln(1);'#10), cOld.Replace('  Writeln(1);', '  // offen'))));
end;

procedure TCommitSymbolsTests.RemovedBlankLineCountsNothing;
begin
  CheckNothing(cOld.Replace('  Writeln(1);'#10, '  Writeln(1);'#10#10));
end;

procedure TCommitSymbolsTests.RemovedCommentLineCountsNothing;
begin
  CheckNothing(cOld.Replace('  Writeln(1);'#10, '  Writeln(1);'#10'  // Kopie'#10));
end;

procedure TCommitSymbolsTests.RemovedBlankLineBetweenRoutinesCountsNothing;
begin
  CheckNothing(cOld.Replace(cAlt, #10#10 + cAlt).Replace(#10#10#10, #10#10));
end;

procedure TCommitSymbolsTests.NewFileWithoutSymbolsIsWholeUnit;
var
  mUnit: TCommitUnit;
begin
  Assert.IsTrue(TCommitSymbols.TryOf(TCommitFile.Added('C:\Kasse\Kasse.dpk', 'package Kasse;'#10'end.'), mUnit));
  Assert.IsTrue(mUnit.WholeUnit);
  Assert.IsTrue(mUnit.Added);
  Assert.IsTrue(TCommitSymbols.TryOf(TCommitFile.Added('C:\Kasse\Kasse.Drucken.pas', cOld), mUnit));
  Assert.IsFalse(mUnit.WholeUnit);
end;

initialization
  TDUnitX.RegisterTestFixture(TCommitSymbolsTests);

end.
