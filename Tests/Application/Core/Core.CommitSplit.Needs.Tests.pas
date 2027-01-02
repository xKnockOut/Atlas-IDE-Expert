unit Core.CommitSplit.Needs.Tests;

// Tests der Abhängigkeiten zwischen vorgeschlagenen Commits (#2589): welcher Commit einen Bezeichner verwendet, den ein
// anderer erst einführt.

interface

uses
  DUnitX.TestFramework,
  Core.BreakingChange.Blocks,
  Core.CommitSplit.Needs;

type
  [TestFixture]
  TCommitSplitNeedsTests = class
  public
    /// <summary>Neue Konstante, Routine, Klasse und Variable gelten als eingeführt.</summary>
    [Test]
    procedure NewDeclarationIsNeeded;
    /// <summary>Eine Zuweisung führt nichts ein.</summary>
    [Test]
    procedure AssignmentIntroducesNothing;
    /// <summary>Was es vor den Änderungen schon gab, fehlt keinem Commit.</summary>
    [Test]
    procedure KnownNameIsNotNeeded;
    /// <summary>Umlaute gehören zum Namen wie im Lexer, ohne Rücksicht auf Groß- und Kleinschreibung (#4304).
    /// </summary>
    [Test]
    procedure NameWithUmlautIsNeeded;
    /// <summary>Wer den Bezeichner selbst einführt, braucht keinen anderen Commit.</summary>
    [Test]
    procedure OwnDeclarationNeedsNoOther;
    /// <summary>Eine neue Unit zählt als eingeführt, die Verwendung steht in uses.</summary>
    [Test]
    procedure NewUnitIsNeededByUses;
    /// <summary>Kommentare und Strings verwenden nichts.</summary>
    [Test]
    procedure CommentsAndStringsDoNotCount;
    /// <summary>Jeder Bezeichner einmal je Gruppe, höchstens cMaxNames.</summary>
    [Test]
    procedure EachNameOnceAndLimited;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Tests.ChangedFile;

/// <summary>Abhängigkeiten, wenn jede Datei ein eigener Commit ist.</summary>
function NeedsOf(const AFiles: TArray<TBreakingChangeFile>): TArray<TArray<TCommitSplitNeed>>;
var
  mGroups: TArray<TArray<Integer>>;
  mBlocks: TArray<TBreakingChangeBlock>;
  mIndex: Integer;
begin
  mBlocks := TBreakingChangeBlocks.Split(AFiles);
  SetLength(mGroups, Length(AFiles));
  for mIndex := 0 to High(mBlocks) do
  begin
    mGroups[mBlocks[mIndex].FileIndex] := mGroups[mBlocks[mIndex].FileIndex] + [mIndex];
  end;
  Result := TCommitSplitNeeds.Between(AFiles, mBlocks, mGroups);
end;

/// <summary>Unit B, die in Zeile 3 jetzt AUse enthält.</summary>
function UseOf(const AUse: string): TBreakingChangeFile;
begin
  Result := Changed('B.pas', 'unit B;|interface|x|end.', 'unit B;|interface|' + AUse + '|end.');
end;

{ TCommitSplitNeedsTests }

procedure TCommitSplitNeedsTests.NewDeclarationIsNeeded;
const
  cLines: array[0..7] of string = ('cNeu = 5;', 'procedure cNeu;', 'class function TX.cNeu: Integer;', 'cNeu = class',
    '  cNeu: Integer;', '  A, cNeu: Integer;', '  TArt = (Eins, cNeu);', '  cNeu: array[0..1] of Byte = (1, 2);');
var
  mLine: string;
  mNeeds: TArray<TArray<TCommitSplitNeed>>;
begin
  for mLine in cLines do
  begin
    mNeeds := NeedsOf([UseOf('Sleep(CNEU);'), Changed('A.pas', 'unit A;|interface|end.',
      'unit A;|interface|' + mLine + '|end.')]);
    Assert.AreEqual(1, Integer(Length(mNeeds[0])), mLine);
    Assert.AreEqual('cNeu', mNeeds[0][0].Name, mLine);
    Assert.AreEqual(1, mNeeds[0][0].Group, mLine);
    Assert.AreEqual(0, Integer(Length(mNeeds[1])), mLine);
  end;
end;

procedure TCommitSplitNeedsTests.AssignmentIntroducesNothing;
begin
  Assert.AreEqual(0, Integer(Length(NeedsOf([UseOf('Sleep(X);'), Changed('A.pas', 'unit A;|end.',
    'unit A;|  X := 5;|end.')])[0])));
end;

procedure TCommitSplitNeedsTests.NameWithUmlautIsNeeded;
var
  mLine: string;
  mNeeds: TArray<TArray<TCommitSplitNeed>>;
begin
  for mLine in ['procedure PrüfeKunde;', 'procedure TKasse.Übertrag;', '  Überschuss: Integer;'] do
  begin
    mNeeds := NeedsOf([UseOf('PRÜFEKUNDE; X.übertrag; Y := überschuss;'), Changed('A.pas', 'unit A;|interface|end.',
      'unit A;|interface|' + mLine + '|end.')]);
    Assert.AreEqual(1, Integer(Length(mNeeds[0])), mLine);
  end;
end;

procedure TCommitSplitNeedsTests.KnownNameIsNotNeeded;
begin
  Assert.AreEqual(0, Integer(Length(NeedsOf([UseOf('Sleep(cAlt);'), Changed('A.pas',
    'unit A;|const cAlt = 1;|end.', 'unit A;|const cAlt = 2;|end.')])[0])));
end;

procedure TCommitSplitNeedsTests.OwnDeclarationNeedsNoOther;
begin
  Assert.AreEqual(0, Integer(Length(NeedsOf([UseOf('procedure Neu; begin Neu; end;'), Changed('A.pas',
    'unit A;|end.', 'unit A;|procedure Neu;|end.')])[0])));
end;

procedure TCommitSplitNeedsTests.NewUnitIsNeededByUses;
var
  mNeeds: TArray<TArray<TCommitSplitNeed>>;
begin
  mNeeds := NeedsOf([UseOf('uses Kasse.Neu;'), Changed('Src/Kasse.Neu.pas', '', 'unit Kasse.Neu;|interface|end.')]);
  Assert.AreEqual(1, Integer(Length(mNeeds[0])));
  Assert.AreEqual('Kasse.Neu', mNeeds[0][0].Name);
end;

procedure TCommitSplitNeedsTests.CommentsAndStringsDoNotCount;
begin
  Assert.AreEqual(0, Integer(Length(NeedsOf([UseOf('// cNeu {cNeu} ''cNeu'''), Changed('A.pas',
    'unit A;|end.', 'unit A;|const cNeu = 1;|end.')])[0])));
end;

procedure TCommitSplitNeedsTests.EachNameOnceAndLimited;
var
  mUse, mNew: string;
  mIndex: Integer;
begin
  mUse := '';
  mNew := '';
  for mIndex := 1 to TCommitSplitNeeds.cMaxNames + 3 do
  begin
    mUse := mUse + Format('Sleep(cNeu%0:d, cNeu%0:d);', [mIndex]);
    mNew := mNew + Format('|  cNeu%d = 1;', [mIndex]);
  end;
  Assert.AreEqual(TCommitSplitNeeds.cMaxNames, Integer(Length(NeedsOf([UseOf(mUse), Changed('A.pas', 'unit A;|end.',
    'unit A;' + mNew + '|end.')])[0])));
end;

initialization
  TDUnitX.RegisterTestFixture(TCommitSplitNeedsTests);

end.
