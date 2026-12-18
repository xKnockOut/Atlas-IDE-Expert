unit Core.BreakingChange.Blocks.Tests;

// Tests der Blöcke von find_breaking_change (#4003): Zerlegung einer Unit in Änderungsblöcke, Formulardateien als ganze
// Datei, Zurücknehmen einzelner Blöcke in der Arbeitskopie, Kopplung von Deklaration und Implementierung, neuer Methode
// und Aufruf sowie uses-Eintrag und den übrigen Blöcken der Unit, und die Vorauswahl über die erreichbaren Dateien.

interface

uses
  DUnitX.TestFramework,
  Core.BreakingChange.Blocks;

type
  [TestFixture]
  TBreakingChangeBlocksTests = class
  public
    /// <summary>Zwei getrennte Änderungen in einer Unit ergeben zwei Blöcke mit ihren Zeilen.</summary>
    [Test]
    procedure SplitsUnitIntoHunks;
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
    /// <summary>Namen in Kommentaren und Strings koppeln nicht.</summary>
    [Test]
    procedure IgnoresNamesInCommentsAndStrings;
    /// <summary>Vorauswahl: nur Gruppen mit einem Block in einer erreichbaren Datei.</summary>
    [Test]
    procedure PreselectsGroupsInReachableFiles;
  end;

implementation

uses
  System.SysUtils;

/// <summary>Datei mit Pfad, altem und neuem Text.</summary>
function FileOf(const APath: string; const AOld, ANew: TArray<string>): TBreakingChangeFile;
begin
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
    TBreakingChangeBlocks.Split(mFiles))));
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
    TBreakingChangeBlocks.Split(mFiles))));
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
    TBreakingChangeBlocks.Split(mFiles))));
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
    TBreakingChangeBlocks.Split(mFiles))));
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
  mGroups := TBreakingChangeBlocks.Couple(mFiles, mBlocks);
  Assert.AreEqual('0|1|2', GroupsText(mGroups));
  mPicked := TBreakingChangeBlocks.Preselect(mFiles, mBlocks, mGroups, ['sub/b.pas']);
  Assert.AreEqual(1, Integer(Length(mPicked)));
  Assert.AreEqual(2, mPicked[0]);
end;

initialization
  TDUnitX.RegisterTestFixture(TBreakingChangeBlocksTests);

end.
