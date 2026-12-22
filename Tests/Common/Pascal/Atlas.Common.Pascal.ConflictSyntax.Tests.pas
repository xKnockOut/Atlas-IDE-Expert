unit Atlas.Common.Pascal.ConflictSyntax.Tests;

// Tests für das Lesen von Units mit ungelösten Merge-Konflikten (#1892): Der Parser liest die eigene Fassung und
// meldet je Block genau einen Fehler statt der Folgefehler an den Marken.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TConflictSyntaxTests = class
  public
    /// <summary>Ohne Konflikt bleibt der Text, und es gibt weder Bereiche noch Meldungen.</summary>
    [Test]
    procedure CleanTextStaysAsItIs;
    /// <summary>Der Baum enthält die eigene, nicht die andere Fassung.</summary>
    [Test]
    procedure ParserReadsOwnVersion;
    /// <summary>Je Block eine Meldung über den ganzen Block; der Baum gilt als vollständig.</summary>
    [Test]
    procedure ReportsOneDiagnosticPerBlock;
    /// <summary>Fehler in der eigenen Fassung des Blocks sind Folgefehler und entfallen.</summary>
    [Test]
    procedure ErrorsInsideBlockAreQuiet;
    /// <summary>Fehler außerhalb des Blocks bleiben.</summary>
    [Test]
    procedure ErrorsOutsideBlockRemain;
    /// <summary>Eine Direktive nur in der anderen Fassung schaltet keine Zweige.</summary>
    [Test]
    procedure DirectivesOfOtherVersionDoNotCount;
    /// <summary>ActiveDiagnostics liest dieselbe Fassung wie ParseActive.</summary>
    [Test]
    procedure ActiveDiagnosticsReadOwnVersion;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Parser,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Pascal.ConflictSyntax;

/// <summary>Unit, deren implementation-Teil ABody enthält.</summary>
function UnitWith(const ABody: string): string;
begin
  Result := 'unit A;'#10#10'interface'#10#10'implementation'#10#10 + ABody + #10'end.'#10;
end;

/// <summary>Konfliktblock aus eigener Fassung AMine und anderer Fassung ATheirs.</summary>
function Conflict(const AMine, ATheirs: string): string;
begin
  Result := '<<<<<<< .mine'#10 + AMine + #10'======='#10 + ATheirs + #10'>>>>>>> .r12'#10;
end;

/// <summary>Namen aller Routinen des Baums, mit Komma getrennt.</summary>
function Routines(ATree: TSyntaxTree): string;
var
  mNode: TSyntaxNode;
begin
  Result := '';
  for mNode in TSyntaxNode.PreOrder(ATree.Root) do
  begin
    if mNode.Kind = TSyntaxKind.RoutineDecl then
    begin
      Result := Result + mNode.Name + ',';
    end;
  end;
end;

{ TConflictSyntaxTests }

procedure TConflictSyntaxTests.CleanTextStaysAsItIs;
var
  mRead: TConflictSyntax;
  mTree: TSyntaxTree;
begin
  mRead := TConflictSyntax.Read(UnitWith(''));
  Assert.AreEqual(UnitWith(''), mRead.Text);
  Assert.AreEqual(0, Integer(Length(mRead.Ranges)));
  Assert.AreEqual(0, Integer(Length(mRead.Diagnostics)));
  mTree := TPascalParser.Parse(UnitWith(''));
  try
    Assert.AreEqual(0, Integer(Length(mTree.ConflictRanges)));
  finally
    mTree.Free;
  end;
end;

procedure TConflictSyntaxTests.ParserReadsOwnVersion;
var
  mTree: TSyntaxTree;
begin
  mTree := TPascalParser.Parse(UnitWith(Conflict('procedure Mine; begin end;', 'procedure Theirs; begin end;')));
  try
    Assert.AreEqual('Mine,', Routines(mTree));
  finally
    mTree.Free;
  end;
end;

procedure TConflictSyntaxTests.ReportsOneDiagnosticPerBlock;
var
  mTree: TSyntaxTree;
  mRanges: TArray<TTextRange>;
begin
  mTree := TPascalParser.Parse(UnitWith(Conflict('procedure Mine; begin end;', 'procedure Theirs; begin end;') +
    Conflict('var A: Integer;', 'var B: Integer;')));
  try
    Assert.AreEqual(2, Integer(Length(mTree.Diagnostics)));
    Assert.IsTrue(mTree.Diagnostics[0].Conflict);
    Assert.IsTrue(mTree.Diagnostics[0].TreeIntact);
    Assert.Contains(mTree.Diagnostics[0].Message, '.mine');
    mRanges := mTree.ConflictRanges;
    Assert.AreEqual(2, Integer(Length(mRanges)));
    Assert.IsTrue(mRanges[0] = TTextRange.Create(6, 0, 10, Length('>>>>>>> .r12')));
    Assert.IsTrue(mRanges[1] = TTextRange.Create(11, 0, 15, Length('>>>>>>> .r12')));
  finally
    mTree.Free;
  end;
end;

procedure TConflictSyntaxTests.ErrorsInsideBlockAreQuiet;
var
  mTree: TSyntaxTree;
begin
  mTree := TPascalParser.Parse(UnitWith('procedure P;'#10'begin'#10 + Conflict('  X := ;', '  X := 1;') + 'end;'));
  try
    Assert.AreEqual(1, Integer(Length(mTree.Diagnostics)));
    Assert.IsTrue(mTree.Diagnostics[0].Conflict);
  finally
    mTree.Free;
  end;
end;

procedure TConflictSyntaxTests.ErrorsOutsideBlockRemain;
var
  mTree: TSyntaxTree;
begin
  mTree := TPascalParser.Parse(UnitWith('procedure P;'#10'begin'#10 + Conflict('  X := 2;', '  X := 1;') +
    '  Y := ;'#10'end;'));
  try
    Assert.AreEqual(2, Integer(Length(mTree.Diagnostics)));
    Assert.IsTrue(mTree.Diagnostics[0].Conflict);
    Assert.IsFalse(mTree.Diagnostics[1].Conflict);
    Assert.AreEqual(13, mTree.Diagnostics[1].StartPos.Line);
  finally
    mTree.Free;
  end;
end;

procedure TConflictSyntaxTests.DirectivesOfOtherVersionDoNotCount;
var
  mTree: TSyntaxTree;
begin
  mTree := TPascalParser.ParseActive(UnitWith(Conflict('procedure Mine; begin end;', '{$IFDEF UNKNOWN}') +
    '{$IFDEF KNOWN}procedure Known; begin end;{$ENDIF}'#10'procedure Last; begin end;'), ['KNOWN']);
  try
    Assert.AreEqual('Mine,Known,Last,', Routines(mTree));
    Assert.AreEqual(1, Integer(Length(mTree.Diagnostics)));
  finally
    mTree.Free;
  end;
end;

procedure TConflictSyntaxTests.ActiveDiagnosticsReadOwnVersion;
var
  mDiagnostics: TArray<TSyntaxDiagnostic>;
begin
  Assert.IsTrue(TPascalParser.ActiveDiagnostics(UnitWith(Conflict('procedure Mine; begin end;', 'procedure (') +
    '{$IFDEF OTHER}procedure ({$ENDIF}'), TArray<string>.Create('KNOWN'), mDiagnostics));
  Assert.AreEqual(1, Integer(Length(mDiagnostics)));
  Assert.IsTrue(mDiagnostics[0].Conflict);
end;

end.
