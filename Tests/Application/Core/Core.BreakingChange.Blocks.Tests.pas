/// <summary>Tests von Core.BreakingChange.Blocks: Blöcke, Kopplung und Vorauswahl (#4003).</summary>
unit Core.BreakingChange.Blocks.Tests;

// Tests der Blöcke von find_breaking_change (#4003): Zerlegung einer Unit in Änderungsblöcke, Formulardateien als ganze
// Datei, Zurücknehmen einzelner Blöcke in der Arbeitskopie, Kopplung von Deklaration und Implementierung, neuer Methode
// und Aufruf sowie uses-Eintrag und den übrigen Blöcken der Unit, und die Vorauswahl über die erreichbaren Dateien.

interface

uses
  DUnitX.TestFramework,
  Core.BreakingChange.Blocks;

type
  /// <summary>Tests zum Zerlegen, Koppeln und Zusammensetzen der Änderungsblöcke.</summary>
  [TestFixture]
  TBreakingChangeBlocksTests = class
  public
    /// <summary>Zwei getrennte Änderungen in einer Unit ergeben zwei Blöcke mit ihren Zeilen.</summary>
    [Test]
    procedure SplitsUnitIntoHunks;
    /// <summary>Eine neue Methode beginnt mit ihrem Kopf, nicht mit dem end der Methode davor.</summary>
    [Test]
    procedure NewMethodStartsWithItsHeading;
    /// <summary>Eine Formulardatei ist ein einziger Block, auch bei getrennten Änderungen.</summary>
    [Test]
    procedure FormFileIsOneBlock;
    /// <summary>Nur die nicht behaltenen Blöcke werden auf den alten Stand zurückgenommen.</summary>
    [Test]
    procedure ComposeRevertsOnlyBlocksNotKept;
    /// <summary>Alle Blöcke behalten ergibt den neuen Text, keinen den alten; auch für neue Dateien.</summary>
    [Test]
    procedure ComposeGivesNewOrOldText;
    /// <summary>Deklaration im interface und Implementierung gehören zusammen, ein anderer Block nicht.</summary>
    [Test]
    procedure CouplesDeclarationAndImplementation;
    /// <summary>Eine neue Routine und ihr Aufruf in einer anderen Unit gehören zusammen.</summary>
    [Test]
    procedure CouplesNewRoutineWithItsCall;
    /// <summary>Ein geänderter uses-Eintrag gehört zu den übrigen Blöcken seiner Unit, nicht zu anderen Units.</summary>
    [Test]
    procedure CouplesUsesChangeWithBlocksOfItsUnit;
    /// <summary>Kennt der Symbolindex die neue Unit, gehört ihr uses-Eintrag nur zu Blöcken, die einen ihrer Namen
    /// nennen.</summary>
    [Test]
    procedure CouplesUsesChangeByNamesOfTheUnit;
    /// <summary>Eine Unit, die der Symbolindex nicht kennt, koppelt alle Blöcke der Datei.</summary>
    [Test]
    procedure UnknownUnitCouplesWholeFile;
    /// <summary>Umsortierte uses-Einträge ziehen keinen anderen Block mit.</summary>
    [Test]
    procedure ReorderedUsesStayAlone;
    /// <summary>Feld, lokale Variable und Konstante gehören zu den Blöcken, die sie verwenden.</summary>
    [Test]
    procedure CouplesFieldsVariablesAndConstants;
    /// <summary>Eine Zuweisung deklariert nichts, auch mit Abstand vor dem Gleichheitszeichen.</summary>
    [Test]
    procedure AssignmentDeclaresNothing;
    /// <summary>Lokale Variablen, Parameter und Marken einer case-Anweisung koppeln nicht über Dateien.</summary>
    [Test]
    procedure LocalNamesCoupleOnlyInTheirFile;
    /// <summary>Konstruktoren koppeln nur mit Blöcken, die auch ihren Typ nennen; jede Klasse hat ein Create.
    /// </summary>
    [Test]
    procedure ConstructorsCoupleThroughTheirType;
    /// <summary>Namen in Kommentaren und Strings koppeln nicht.</summary>
    [Test]
    procedure IgnoresNamesInCommentsAndStrings;
    /// <summary>Vorauswahl: nur Gruppen mit einem Block in einer erreichbaren Datei.</summary>
    [Test]
    procedure PreselectsGroupsInReachableFiles;
    /// <summary>Whole: auch eine Unit ist dann ein einziger Block.</summary>
    [Test]
    procedure WholeUnitIsOneBlock;
    /// <summary>Neue Unit, ihr Eintrag im Programm und ihr DCCReference in der Projektdatei gehören zusammen; eine
    /// andere neue Unit nicht.</summary>
    [Test]
    procedure CouplesNewUnitWithItsReferences;
  end;

implementation

uses
  System.SysUtils;

/// <summary>Datei mit Pfad, altem und neuem Text.</summary>
function FileOf(const APath: string; const AOld, ANew: TArray<string>): TBreakingChangeFile;
begin
  Result := Default(TBreakingChangeFile);
  Result.Path := APath;
  Result.OldLines := AOld;
  Result.NewLines := ANew;
end;

/// <summary>Gruppen als Text, etwa "0+1|2".</summary>
function GroupsText(const AGroups: TArray<TArray<Integer>>): string;
var
  mGroup: TArray<Integer>;
  mIndex: Integer;
begin
  Result := '';
  for mGroup in AGroups do
  begin
    if Result <> '' then
    begin
      Result := Result + '|';
    end;
    for mIndex := 0 to High(mGroup) do
    begin
      if mIndex > 0 then
      begin
        Result := Result + '+';
      end;
      Result := Result + IntToStr(mGroup[mIndex]);
    end;
  end;
end;

/// <summary>Gruppen der Blöcke von AFiles ohne Symbolindex.</summary>
function Coupled(const AFiles: TArray<TBreakingChangeFile>): string;
begin
  Result := GroupsText(TBreakingChangeBlocks.Couple(AFiles, TBreakingChangeBlocks.Split(AFiles), nil));
end;

/// <summary>Klasse TKasse mit einem neuen Konstruktor und eine Unit, die neu ACall aufruft.</summary>
function CashClass(const ACall: string): TArray<TBreakingChangeFile>;
begin
  Result := [FileOf('A.pas', ['unit A;', 'interface', 'type', 'TKasse = class', 'end;', 'implementation', 'end.'],
    ['unit A;', 'interface', 'type', 'TKasse = class', 'constructor Create;', 'end;', 'implementation', 'end.']),
    FileOf('B.pas', ['unit B;', 'end.'], ['unit B;', 'x := ' + ACall + ';', 'end.'])];
end;

/// <summary>Unit mit zwei getrennten Änderungen (Zeile 2 und Zeile 6).</summary>
function TwoChanges: TBreakingChangeFile;
begin
  Result := FileOf('A.pas', ['unit A;', 'a := 1;', 'x', 'x', 'x', 'b := 2;', 'end.'],
    ['unit A;', 'a := 10;', 'x', 'x', 'x', 'b := 20;', 'c := 3;', 'end.']);
end;

procedure TBreakingChangeBlocksTests.SplitsUnitIntoHunks;
var
  mBlocks: TArray<TBreakingChangeBlock>;
begin
  mBlocks := TBreakingChangeBlocks.Split([TwoChanges]);
  Assert.AreEqual(2, Integer(Length(mBlocks)));
  Assert.AreEqual(0, mBlocks[0].FileIndex);
  Assert.AreEqual(1, mBlocks[0].OldStart);
  Assert.AreEqual(1, mBlocks[0].OldCount);
  Assert.AreEqual(5, mBlocks[1].OldStart);
  Assert.AreEqual(1, mBlocks[1].OldCount);
  Assert.AreEqual(5, mBlocks[1].NewStart);
  Assert.AreEqual(2, mBlocks[1].NewCount);
end;

procedure TBreakingChangeBlocksTests.NewMethodStartsWithItsHeading;
var
  mFile: TBreakingChangeFile;
  mBlocks: TArray<TBreakingChangeBlock>;
begin
  mFile := FileOf('A.pas', ['procedure A;', 'begin', '  x;', 'end;', '', 'procedure B;', 'begin', '  y;', 'end;'],
    ['procedure A;', 'begin', '  x;', 'end;', '', 'procedure N;', 'begin', '  n;', 'end;', '', 'procedure B;', 'begin',
    '  y;', 'end;']);
  mBlocks := TBreakingChangeBlocks.Split([mFile]);
  Assert.AreEqual(1, Integer(Length(mBlocks)));
  Assert.AreEqual(string.Join('|', mFile.NewLines), string.Join('|', TBreakingChangeBlocks.Compose(mFile, 0, mBlocks,
    [True])));
  Assert.AreEqual(string.Join('|', mFile.OldLines), string.Join('|', TBreakingChangeBlocks.Compose(mFile, 0, mBlocks,
    [False])));
  Assert.AreEqual(5, mBlocks[0].NewCount);
  Assert.AreEqual('procedure N;', mFile.NewLines[mBlocks[0].NewStart]);
end;

procedure TBreakingChangeBlocksTests.FormFileIsOneBlock;
var
  mBlocks: TArray<TBreakingChangeBlock>;
  mForm: TBreakingChangeFile;
begin
  mForm := TwoChanges;
  mForm.Path := 'Sub\Main.dfm';
  mBlocks := TBreakingChangeBlocks.Split([TwoChanges, mForm]);
  Assert.AreEqual(3, Integer(Length(mBlocks)));
  Assert.AreEqual(1, mBlocks[2].FileIndex);
  Assert.AreEqual(0, mBlocks[2].OldStart);
  Assert.AreEqual(7, mBlocks[2].OldCount);
  Assert.AreEqual(8, mBlocks[2].NewCount);
end;

procedure TBreakingChangeBlocksTests.ComposeRevertsOnlyBlocksNotKept;
var
  mFile: TBreakingChangeFile;
  mBlocks: TArray<TBreakingChangeBlock>;
begin
  mFile := TwoChanges;
  mBlocks := TBreakingChangeBlocks.Split([mFile]);
  Assert.AreEqual('unit A;|a := 1;|x|x|x|b := 20;|c := 3;|end.',
    string.Join('|', TBreakingChangeBlocks.Compose(mFile, 0, mBlocks, [False, True])));
  Assert.AreEqual('unit A;|a := 10;|x|x|x|b := 2;|end.',
    string.Join('|', TBreakingChangeBlocks.Compose(mFile, 0, mBlocks, [True, False])));
end;

procedure TBreakingChangeBlocksTests.ComposeGivesNewOrOldText;
var
  mFile: TBreakingChangeFile;
  mAdded: TBreakingChangeFile;
  mBlocks: TArray<TBreakingChangeBlock>;
begin
  mFile := TwoChanges;
  mAdded := FileOf('B.pas', [], ['unit B;', 'end.']);
  mBlocks := TBreakingChangeBlocks.Split([mFile, mAdded]);
  Assert.AreEqual(string.Join('|', mFile.NewLines),
    string.Join('|', TBreakingChangeBlocks.Compose(mFile, 0, mBlocks, [True, True, True])));
  Assert.AreEqual(string.Join('|', mFile.OldLines),
    string.Join('|', TBreakingChangeBlocks.Compose(mFile, 0, mBlocks, [False, False, False])));
  Assert.AreEqual('unit B;|end.', string.Join('|', TBreakingChangeBlocks.Compose(mAdded, 1, mBlocks,
    [False, False, True])));
  Assert.AreEqual(0, Integer(Length(TBreakingChangeBlocks.Compose(mAdded, 1, mBlocks, [True, True, False]))));
end;

procedure TBreakingChangeBlocksTests.CouplesDeclarationAndImplementation;
var
  mFiles: TArray<TBreakingChangeFile>;
begin
  mFiles := [FileOf('A.pas',
    ['unit A;', 'interface', 'procedure Old;', 'implementation', 'x', 'x', 'x', 'y := 1;', 'x', 'x', 'x', 'end.'],
    ['unit A;', 'interface', 'procedure Old;', 'procedure Foo;', 'implementation', 'x', 'x', 'x', 'y := 2;', 'x', 'x',
      'x', 'procedure Foo;', 'begin', 'end;', 'end.'])];
  Assert.AreEqual('0+2|1', GroupsText(TBreakingChangeBlocks.Couple(mFiles,
    TBreakingChangeBlocks.Split(mFiles), nil)));
end;

procedure TBreakingChangeBlocksTests.CouplesNewRoutineWithItsCall;
var
  mFiles: TArray<TBreakingChangeFile>;
begin
  mFiles := [
    FileOf('A.pas', ['unit A;', 'end.'], ['unit A;', 'function Bar(AValue: Integer): Integer;', 'end.']),
    FileOf('B.pas', ['unit B;', 'x', 'x', 'x', 'z := 1;', 'end.'], ['unit B;', 'q := Bar(1);', 'x', 'x', 'x',
      'z := 2;', 'end.'])];
  Assert.AreEqual('0+1|2', GroupsText(TBreakingChangeBlocks.Couple(mFiles,
    TBreakingChangeBlocks.Split(mFiles), nil)));
end;

procedure TBreakingChangeBlocksTests.CouplesUsesChangeWithBlocksOfItsUnit;
var
  mFiles: TArray<TBreakingChangeFile>;
begin
  mFiles := [
    FileOf('A.pas', ['unit A;', 'uses', '  Old;', 'x', 'x', 'x', 'w := 1;', 'end.'],
      ['unit A;', 'uses', '  Old,', '  Fresh;', 'x', 'x', 'x', 'w := Make;', 'end.']),
    FileOf('B.pas', ['unit B;', 'z := 1;', 'end.'], ['unit B;', 'z := 2;', 'end.'])];
  Assert.AreEqual('0+1|2', GroupsText(TBreakingChangeBlocks.Couple(mFiles,
    TBreakingChangeBlocks.Split(mFiles), nil)));
end;

/// <summary>Unit mit einem Block in der uses-Klausel und zwei weiteren, von denen nur der erste Make nennt.</summary>
function UsesChange(const ANewUses: TArray<string>): TArray<TBreakingChangeFile>;
begin
  Result := [FileOf('A.pas', ['unit A;', 'uses', '  Old,', '  Other;', 'x', 'x', 'x', 'w := 1;', 'x', 'x', 'x',
    'v := 1;', 'end.'], TArray<string>.Create('unit A;', 'uses') + ANewUses +
    TArray<string>.Create('x', 'x', 'x', 'w := Make;', 'x', 'x', 'x', 'v := 2;', 'end.'))];
end;

/// <summary>Symbolindex mit der Unit Fresh, die Make deklariert, und den leeren Units Old und Other.</summary>
function KnownUnits: TBreakingChangeExports;
begin
  Result :=
    function(const AUnitName: string): TArray<string>
    begin
      Result := nil;
      if AUnitName = 'fresh' then
      begin
        Result := ['Make', 'TFresh'];
      end;
    end;
end;

/// <summary>Gruppen der Änderung AFiles mit dem Symbolindex KnownUnits.</summary>
function GroupsWithIndex(const AFiles: TArray<TBreakingChangeFile>): string;
begin
  Result := GroupsText(TBreakingChangeBlocks.Couple(AFiles, TBreakingChangeBlocks.Split(AFiles), KnownUnits()));
end;

procedure TBreakingChangeBlocksTests.CouplesUsesChangeByNamesOfTheUnit;
begin
  Assert.AreEqual('0+1|2', GroupsWithIndex(UsesChange(['  Old,', '  Fresh,', '  Other;'])));
end;

procedure TBreakingChangeBlocksTests.UnknownUnitCouplesWholeFile;
begin
  Assert.AreEqual('0+1+2', GroupsWithIndex(UsesChange(['  Old,', '  Strange,', '  Other;'])));
end;

procedure TBreakingChangeBlocksTests.ReorderedUsesStayAlone;
begin
  Assert.AreEqual('0|1|2', GroupsWithIndex(UsesChange(['  Other,', '  Old;'])));
end;

/// <summary>Gruppen einer Unit mit der neuen Zeile ADeclaration und einem Block, der FNeu nennt, sowie einem dritten
/// ohne den Namen.</summary>
function GroupsOfDeclaration(const ADeclaration: string): string;
var
  mFiles: TArray<TBreakingChangeFile>;
begin
  mFiles := [FileOf('A.pas', ['unit A;', 'x', 'x', 'x', 'w := 1;', 'x', 'x', 'x', 'v := 1;', 'end.'],
    ['unit A;', ADeclaration, 'x', 'x', 'x', 'w := FNeu + 1;', 'x', 'x', 'x', 'v := 2;', 'end.'])];
  Result := GroupsText(TBreakingChangeBlocks.Couple(mFiles, TBreakingChangeBlocks.Split(mFiles), nil));
end;

procedure TBreakingChangeBlocksTests.CouplesFieldsVariablesAndConstants;
begin
  Assert.AreEqual('0+1|2', GroupsOfDeclaration('    FNeu: Integer;'));
  Assert.AreEqual('0+1|2', GroupsOfDeclaration('  mErster, FNeu: string;'));
  Assert.AreEqual('0+1|2', GroupsOfDeclaration('var FNeu: Integer;'));
  Assert.AreEqual('0+1|2', GroupsOfDeclaration('  FNeu = 3;'));
  Assert.AreEqual('0+1|2', GroupsOfDeclaration('const FNeu: Integer = 3;'));
end;

procedure TBreakingChangeBlocksTests.AssignmentDeclaresNothing;
begin
  Assert.AreEqual('0|1|2', GroupsOfDeclaration('  FNeu := 3;'));
  Assert.AreEqual('0|1|2', GroupsOfDeclaration('  Run(FNeu);'));
end;

/// <summary>Gruppen einer Unit mit der neuen Zeile ANew, mit AInside im implementation-Teil, sonst in einer
/// Parameterliste des interface-Teils bzw. danach, und einer zweiten Unit mit der neuen Zeile AUse.</summary>
function GroupsAcrossFiles(const ANew: string; AInside: Boolean; const AUse: string): string;
var
  mFiles: TArray<TBreakingChangeFile>;
  mUnit: TArray<string>;
begin
  mUnit := ['unit A;', 'interface', 'procedure Lesen(AZahl: Integer;'];
  if AInside then
  begin
    mFiles := [FileOf('A.pas', mUnit + ['  AText: string);', 'implementation', 'var', 'end.'],
      mUnit + ['  AText: string);', 'implementation', 'var', ANew, 'end.'])];
  end
  else
  begin
    mFiles := [FileOf('A.pas', mUnit + ['implementation', 'end.'], mUnit + [ANew, 'implementation', 'end.'])];
  end;
  mFiles := mFiles + [FileOf('B.pas', ['unit B;', 'end.'], ['unit B;', AUse, 'end.'])];
  Result := Coupled(mFiles);
end;

procedure TBreakingChangeBlocksTests.LocalNamesCoupleOnlyInTheirFile;
begin
  Assert.AreEqual('0|1', GroupsAcrossFiles('  mIndex: Integer;', True, '  Inc(mIndex);'), 'lokale Variable');
  Assert.AreEqual('0|1', GroupsAcrossFiles('procedure Helfer;', True, '  Helfer;'), 'Routine nur dieser Unit');
  Assert.AreEqual('0|1', GroupsAcrossFiles('  AName: string);', False, '  Show(AName);'), 'Parameter');
  Assert.AreEqual('0|1', GroupsAcrossFiles('  0: Exit;', False, '  x := 0;'), 'case-Marke');
  Assert.AreEqual('0+1', GroupsAcrossFiles('procedure TKasse.Buche;', True, '  Buche;'), 'Methode');
  Assert.AreEqual('0+1', GroupsAcrossFiles('procedure Buche;', False, '  Buche;'), 'Routine im interface-Teil');
  // In derselben Datei zählt auch der lokale Name.
  Assert.AreEqual('0+1', Coupled([FileOf('A.pas', ['implementation', 'x', 'x', 'x', 'end.'],
    ['implementation', 'mZahl: Integer;', 'x', 'x', 'x', 'Inc(mZahl);', 'end.'])]));
end;

procedure TBreakingChangeBlocksTests.ConstructorsCoupleThroughTheirType;
begin
  Assert.AreEqual('0+1', GroupsAcrossFiles('constructor TKasse.Create(A: Integer);', True, 'x := TKasse.Create(1);'));
  Assert.AreEqual('0|1', GroupsAcrossFiles('constructor TKasse.Create(A: Integer);', True, 'x := TLager.Create;'));
  Assert.AreEqual('0+1', Coupled(CashClass('TKasse.Create')), 'Typ aus der Klassendeklaration');
  Assert.AreEqual('0|1', Coupled(CashClass('TLager.Create')));
end;

procedure TBreakingChangeBlocksTests.IgnoresNamesInCommentsAndStrings;
var
  mFiles: TArray<TBreakingChangeFile>;
begin
  mFiles := [
    FileOf('A.pas', ['unit A;', 'end.'], ['unit A;', 'procedure Bar;', 'end.']),
    FileOf('B.pas', ['unit B;', 'x', 'x', 'x', 'z := 1;', 'end.'], ['unit B;', 's := ''Bar''; // Bar { Bar', 'x', 'x',
      'x', 'z := 2; { Bar } y := 1;', 'end.'])];
  Assert.AreEqual('0|1|2', GroupsText(TBreakingChangeBlocks.Couple(mFiles,
    TBreakingChangeBlocks.Split(mFiles), nil)));
end;

procedure TBreakingChangeBlocksTests.PreselectsGroupsInReachableFiles;
var
  mFiles: TArray<TBreakingChangeFile>;
  mBlocks: TArray<TBreakingChangeBlock>;
  mGroups: TArray<TArray<Integer>>;
  mPicked: TArray<Integer>;
begin
  mFiles := [TwoChanges, FileOf('Sub\B.pas', ['unit B;', 'z := 1;', 'end.'], ['unit B;', 'z := 2;', 'end.'])];
  mBlocks := TBreakingChangeBlocks.Split(mFiles);
  mGroups := TBreakingChangeBlocks.Couple(mFiles, mBlocks, nil);
  Assert.AreEqual('0|1|2', GroupsText(mGroups));
  mPicked := TBreakingChangeBlocks.Preselect(mFiles, mBlocks, mGroups, ['sub/b.pas']);
  Assert.AreEqual(1, Integer(Length(mPicked)));
  Assert.AreEqual(2, mPicked[0]);
end;

procedure TBreakingChangeBlocksTests.WholeUnitIsOneBlock;
var
  mFile: TBreakingChangeFile;
  mBlocks: TArray<TBreakingChangeBlock>;
begin
  mFile := TwoChanges;
  mFile.Whole := True;
  mBlocks := TBreakingChangeBlocks.Split([mFile]);
  Assert.AreEqual(1, Integer(Length(mBlocks)));
  Assert.AreEqual(8, mBlocks[0].NewCount);
end;

procedure TBreakingChangeBlocksTests.CouplesNewUnitWithItsReferences;
const
  cProgram: array[0..3] of string = ('program P;', 'uses', '  X;', 'end.');
var
  mFiles: TArray<TBreakingChangeFile>;
begin
  mFiles := [FileOf('Core.New.pas', nil, ['unit Core.New;', 'interface', 'implementation', 'end.']),
    FileOf('P.dpr', TArray<string>.Create(cProgram[0], cProgram[1], cProgram[2], cProgram[3]),
    TArray<string>.Create(cProgram[0], cProgram[1], '  Core.New in ''Core.New.pas'',', cProgram[2], cProgram[3])),
    FileOf('P.dproj', ['<Project>', '</Project>'],
    ['<Project>', '<DCCReference Include="Source\Core.New.pas"/>', '</Project>']),
    FileOf('Core.Other.pas', nil, ['unit Core.Other;', 'interface', 'implementation', 'end.'])];
  Assert.AreEqual('0+1+2|3', GroupsText(TBreakingChangeBlocks.Couple(mFiles, TBreakingChangeBlocks.Split(mFiles),
    nil)));
end;

initialization
  TDUnitX.RegisterTestFixture(TBreakingChangeBlocksTests);

end.
