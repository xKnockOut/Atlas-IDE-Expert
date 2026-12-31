unit Atlas.IDE.Editor.Outline.Hosting.StructurePlan.Tests;

// Atlas-Gliederung in der Strukturansicht der IDE (#2655): Abbildung der Gliederung samt uses und Regionen auf
// Strukturknoten, Befundzahlen je Routine, Auswahl nach Zeile und die Entscheidung nach outline.structureView.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasStructurePlanTests = class
  public
    [Test]
    procedure MapsOutlineUsesAndRegions;
    [Test]
    procedure CountsFindingsPerRoutine;
    [Test]
    procedure FindingsOffLeavesCountsEmpty;
    [Test]
    procedure SelectsInnermostItemByLine;
    [Test]
    procedure ModeDecidesWhetherAtlasProvides;
    /// <summary>Kommentare über mehrere Zeilen, Zeilenkommentare und Dateinamen hinter in sind keine Units.</summary>
    [Test]
    procedure UsesUnitsSkipCommentsAndStrings;
    /// <summary>Ein uses ohne Semikolon (beim Tippen) reicht bis ans Dateiende und zeigt die Units bis dahin.</summary>
    [Test]
    procedure UnfinishedUsesRunsToEnd;
    /// <summary>Ein nicht geschlossener Kommentar reicht bis ans Dateiende; dahinter stehen keine Units.</summary>
    [Test]
    procedure UnclosedCommentEndsUnits;
    /// <summary>Konstanten und Variablen stehen als sonstige Einträge im Baum, nicht als Mitglieder.</summary>
    [Test]
    procedure ConstantsAndVariablesAreOther;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Contract,
  Atlas.IDE.Editor.Outline.Hosting.StructurePlan,
  Atlas.Plugin.Outline.TestSupport;

const
  cCode =
    'unit U;'#13#10 +                                     // 0
    'interface'#13#10 +                                   // 1
    'uses'#13#10 +                                        // 2
    '  System.SysUtils, {$IFDEF X}Foo,{$ENDIF}'#13#10 +   // 3
    '  Bar in ''Bar.pas'';'#13#10 +                       // 4
    'type'#13#10 +                                        // 5
    '  TParser = class'#13#10 +                           // 6
    '  private'#13#10 +                                   // 7
    '    FTokens: Integer;'#13#10 +                       // 8
    '  public'#13#10 +                                    // 9
    '    procedure Parse;'#13#10 +                        // 10
    '  end;'#13#10 +                                      // 11
    'implementation'#13#10 +                              // 12
    '{$REGION ''Hilfsroutinen''}'#13#10 +                 // 13
    'procedure Helper;'#13#10 +                           // 14
    'begin'#13#10 +                                       // 15
    'end;'#13#10 +                                        // 16
    '{$ENDREGION}'#13#10 +                                // 17
    'procedure TParser.Parse;'#13#10 +                    // 18
    'begin'#13#10 +                                       // 19
    '  Helper;'#13#10 +                                   // 20
    'end;'#13#10 +                                        // 21
    'end.';

function InputOf(const AProblems: TArray<TAtlasProblem>; AFindings: Boolean): TAtlasStructureInput;
begin
  Result := Default(TAtlasStructureInput);
  Result.Nodes := TOutlineTest.NodesOf(cCode);
  Result.Lines := cCode.Split([#13#10]);
  Result.Problems := AProblems;
  Result.Findings := AFindings;
end;

function Problem(ALine: Integer; ASeverity: TAtlasProblemSeverity): TAtlasProblem;
begin
  Result := Default(TAtlasProblem);
  Result.StartLine := ALine;
  Result.StartCharacter := 6;
  Result.EndLine := ALine;
  Result.EndCharacter := 8;
  Result.Severity := ASeverity;
end;

function ItemNamed(const ATree: TAtlasStructureTree; const AName: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(ATree.Items) do
  begin
    if ATree.Items[mIndex].Name = AName then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

function CaptionsOf(const ATree: TAtlasStructureTree; const AItems: TArray<Integer>): string;
var
  mItem: Integer;
begin
  Result := '';
  for mItem in AItems do
  begin
    if Result <> '' then
    begin
      Result := Result + ', ';
    end;
    Result := Result + ATree.Items[mItem].Caption;
  end;
end;

{ TAtlasStructurePlanTests }

procedure TAtlasStructurePlanTests.MapsOutlineUsesAndRegions;
var
  mTree: TAtlasStructureTree;
  mInterface, mImplementation, mRegion: Integer;
begin
  mTree := TAtlasStructurePlan.Build(InputOf(nil, True));
  Assert.AreEqual('interface, implementation', CaptionsOf(mTree, mTree.Roots));
  mInterface := mTree.Roots[0];
  mImplementation := mTree.Roots[1];
  Assert.AreEqual('uses, TParser = class', CaptionsOf(mTree, mTree.Items[mInterface].Children));
  Assert.AreEqual('System.SysUtils, Foo, Bar',
    CaptionsOf(mTree, mTree.Items[mTree.Items[mInterface].Children[0]].Children));
  Assert.AreEqual('FTokens, Parse', CaptionsOf(mTree, mTree.Items[ItemNamed(mTree, 'TParser')].Children));
  Assert.AreEqual('{$REGION ''Hilfsroutinen''}', CaptionsOf(mTree, mTree.Items[mImplementation].Children));
  mRegion := mTree.Items[mImplementation].Children[0];
  Assert.AreEqual('Helper', CaptionsOf(mTree, mTree.Items[mRegion].Children));
  Assert.IsFalse(mTree.Items[mRegion].Expanded);
  Assert.AreEqual(14, mTree.Items[ItemNamed(mTree, 'Helper')].Line);
end;

procedure TAtlasStructurePlanTests.CountsFindingsPerRoutine;
var
  mTree: TAtlasStructureTree;
  mParse: TAtlasStructureItem;
begin
  mTree := TAtlasStructurePlan.Build(InputOf([Problem(20, TAtlasProblemSeverity.Hint),
    Problem(10, TAtlasProblemSeverity.Warning), Problem(8, TAtlasProblemSeverity.Error)], True));
  mParse := mTree.Items[ItemNamed(mTree, 'Parse')];
  Assert.AreEqual(2, mParse.Findings);
  Assert.AreEqual(Integer(Ord(TAtlasProblemSeverity.Warning)), Integer(Ord(mParse.Worst)));
  Assert.AreEqual(TAtlasStructurePlan.cBadge + '2', TAtlasStructurePlan.Badge(mParse));
  Assert.AreEqual(0, mTree.Items[ItemNamed(mTree, 'Helper')].Findings);
  Assert.AreEqual(0, mTree.Items[ItemNamed(mTree, 'FTokens')].Findings);
end;

procedure TAtlasStructurePlanTests.FindingsOffLeavesCountsEmpty;
var
  mTree: TAtlasStructureTree;
begin
  mTree := TAtlasStructurePlan.Build(InputOf([Problem(20, TAtlasProblemSeverity.Error)], False));
  Assert.AreEqual(0, mTree.Items[ItemNamed(mTree, 'Parse')].Findings);
  Assert.AreEqual('', TAtlasStructurePlan.Badge(mTree.Items[ItemNamed(mTree, 'Parse')]));
end;

procedure TAtlasStructurePlanTests.SelectsInnermostItemByLine;
var
  mTree: TAtlasStructureTree;
begin
  mTree := TAtlasStructurePlan.Build(InputOf(nil, True));
  Assert.AreEqual(ItemNamed(mTree, 'Parse'), TAtlasStructurePlan.ItemAt(mTree, 20, 2));
  Assert.AreEqual(ItemNamed(mTree, 'Helper'), TAtlasStructurePlan.ItemAt(mTree, 15, 0));
  Assert.AreEqual(ItemNamed(mTree, 'FTokens'), TAtlasStructurePlan.ItemAt(mTree, 8, 6));
  Assert.AreEqual(ItemNamed(mTree, 'System.SysUtils'), TAtlasStructurePlan.ItemAt(mTree, 3, 4));
  Assert.AreEqual(-1, TAtlasStructurePlan.ItemAt(mTree, 0, 0));
end;

procedure TAtlasStructurePlanTests.ModeDecidesWhetherAtlasProvides;
const
  cWaited = TAtlasStructurePlan.cFallbackWaitMs;
begin
  Assert.AreEqual(Integer(Ord(TAtlasStructureMode.Replace)), Integer(Ord(TAtlasStructurePlan.ModeOf('replace'))));
  Assert.AreEqual(Integer(Ord(TAtlasStructureMode.Off)), Integer(Ord(TAtlasStructurePlan.ModeOf('OFF'))));
  Assert.AreEqual(Integer(Ord(TAtlasStructureMode.Fallback)), Integer(Ord(TAtlasStructurePlan.ModeOf(''))));
  Assert.IsTrue(TAtlasStructurePlan.Provide(TAtlasStructureMode.Replace, True, 5, 0));
  Assert.IsFalse(TAtlasStructurePlan.Provide(TAtlasStructureMode.Replace, False, 0, cWaited));
  Assert.IsTrue(TAtlasStructurePlan.Provide(TAtlasStructureMode.Fallback, True, 0, cWaited));
  // DelphiLSP füllt die Struktur nach dem Öffnen erst nach und nach: kurz leer reicht nicht.
  Assert.IsFalse(TAtlasStructurePlan.Provide(TAtlasStructureMode.Fallback, True, 0, 0));
  Assert.IsFalse(TAtlasStructurePlan.Provide(TAtlasStructureMode.Fallback, True, 3, cWaited));
  Assert.IsFalse(TAtlasStructurePlan.Provide(TAtlasStructureMode.Off, True, 0, cWaited));
end;

function TreeOf(const ALines: array of string): TAtlasStructureTree;
var
  mInput: TAtlasStructureInput;
  mIndex: Integer;
begin
  mInput := Default(TAtlasStructureInput);
  SetLength(mInput.Lines, Length(ALines));
  for mIndex := 0 to High(ALines) do
  begin
    mInput.Lines[mIndex] := ALines[mIndex];
  end;
  mInput.Nodes := TOutlineTest.NodesOf(string.Join(#13#10, mInput.Lines));
  Result := TAtlasStructurePlan.Build(mInput);
end;

procedure TAtlasStructurePlanTests.UsesUnitsSkipCommentsAndStrings;
var
  mTree: TAtlasStructureTree;
  mUses: Integer;
begin
  mTree := TreeOf(['unit V;', 'interface', 'uses', '  Alpha, // Beta', '  { Gamma,', '    Delta', '} Epsilon,',
    '  (* Zeta, *) &Begin in ''Eta,Theta.pas'';', 'implementation', 'end.']);
  mUses := ItemNamed(mTree, 'uses');
  Assert.IsTrue(mUses >= 0, 'uses im Baum');
  Assert.AreEqual('Alpha, Epsilon, Begin', CaptionsOf(mTree, mTree.Items[mUses].Children));
  Assert.AreEqual(6, mTree.Items[ItemNamed(mTree, 'Epsilon')].Line, 'nach dem Kommentar über drei Zeilen');
  Assert.AreEqual(7, mTree.Items[mUses].EndLine, 'uses endet am Semikolon');
end;

procedure TAtlasStructurePlanTests.UnfinishedUsesRunsToEnd;
var
  mTree: TAtlasStructureTree;
  mUses: Integer;
begin
  mTree := TreeOf(['unit W;', 'interface', 'uses', '  Alpha,', '  Beta']);
  mUses := ItemNamed(mTree, 'uses');
  Assert.IsTrue(mUses >= 0, 'uses im Baum');
  Assert.AreEqual('Alpha, Beta', CaptionsOf(mTree, mTree.Items[mUses].Children));
  Assert.AreEqual(5, mTree.Items[mUses].EndLine, 'bis hinter die letzte Zeile');
  Assert.AreEqual(0, mTree.Items[mUses].EndCharacter, 'bis hinter die letzte Zeile');
end;

procedure TAtlasStructurePlanTests.UnclosedCommentEndsUnits;
var
  mTree: TAtlasStructureTree;
begin
  mTree := TreeOf(['unit W;', 'interface', 'uses', '  Alpha, { offen', '  Beta, Gamma, Delta, Epsilon']);
  Assert.AreEqual('Alpha', CaptionsOf(mTree, mTree.Items[ItemNamed(mTree, 'uses')].Children),
    'im offenen Kommentar bis zum Dateiende keine Units');
end;

procedure TAtlasStructurePlanTests.ConstantsAndVariablesAreOther;
var
  mTree: TAtlasStructureTree;
begin
  mTree := TreeOf(['unit X;', 'interface', 'const', '  cMax = 3;', 'var', '  GCount: Integer;', 'implementation',
    'end.']);
  Assert.IsTrue(ItemNamed(mTree, 'cMax') >= 0, 'Konstante im Baum');
  Assert.AreEqual(Integer(Ord(TAtlasStructureKind.Other)), Integer(Ord(mTree.Items[ItemNamed(mTree, 'cMax')].Kind)),
    'Konstante');
  Assert.AreEqual(Integer(Ord(TAtlasStructureKind.Other)),
    Integer(Ord(mTree.Items[ItemNamed(mTree, 'GCount')].Kind)), 'Variable');
end;

end.
