unit Lsp.Internals.KeywordHighlights.Tests;

// Tests für die Hervorhebung zusammengehöriger Schlüsselwörter (#307).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TKeywordHighlightsTests = class
  public
    [Test]
    procedure NestedBeginEndPairsInnermost;
    [Test]
    procedure TryFinallyEnd;
    /// <summary>record als Einschränkung eines Typparameters beginnt keinen Block (#4612).</summary>
    [Test]
    procedure RecordConstraintOpensNoBlock;
    [Test]
    procedure RoutineKeywordWithBeginAndEnd;
    [Test]
    procedure DirectiveElse;
    [Test]
    procedure ExitPointsSkipNestedRoutines;
    [Test]
    procedure ExitPointsSwitchedOff;
    [Test]
    procedure UnfinishedBlockKeepsKeyword;
    [Test]
    procedure IdentifierIsNotKeyword;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Parser,
  Lsp.Internals.KeywordHighlights,
  Lsp.Internals.Highlight.Settings;

/// <summary>Bereiche als "Zeile:Spalte" (0-basiert), durch Leerzeichen getrennt.</summary>
function Run(const ASource: string; ALine, ACharacter: Integer; const ASettings: THighlightSettings;
  out AFound: Boolean): string;
var
  mTree: TSyntaxTree;
  mPosition: TTextPosition;
  mRanges: TArray<TTextRange>;
  mRange: TTextRange;
begin
  Result := '';
  mTree := TPascalParser.Parse(ASource);
  try
    mPosition.Line := ALine;
    mPosition.Character := ACharacter;
    AFound := TKeywordHighlights.Find(mTree, mPosition, ASettings, mRanges);
    for mRange in mRanges do
    begin
      if Result <> '' then
      begin
        Result := Result + ' ';
      end;
      Result := Result + Format('%d:%d', [mRange.StartPos.Line, mRange.StartPos.Character]);
    end;
  finally
    mTree.Free;
  end;
end;

function Highlight(const ASource: string; ALine, ACharacter: Integer): string;
var
  mFound: Boolean;
begin
  Result := Run(ASource, ALine, ACharacter, THighlightSettings.Default, mFound);
  Assert.IsTrue(mFound);
end;

const
  cNested =
    'unit U;'#10'implementation'#10'procedure P;'#10'begin'#10 +
    '  if A then'#10'  begin'#10'    B;'#10'  end;'#10'end;'#10'end.';

{ TKeywordHighlightsTests }

procedure TKeywordHighlightsTests.NestedBeginEndPairsInnermost;
begin
  // inneres begin (Zeile 5) gehört zum end in Zeile 7
  Assert.AreEqual('5:2 7:2', Highlight(cNested, 5, 3));
  Assert.AreEqual('5:2 7:2', Highlight(cNested, 7, 2));
end;

procedure TKeywordHighlightsTests.TryFinallyEnd;
const
  cSource =
    'unit U;'#10'implementation'#10'procedure P;'#10'begin'#10 +
    '  try'#10'    A;'#10'  finally'#10'    B;'#10'  end;'#10'end;'#10'end.';
begin
  Assert.AreEqual('4:2 6:2 8:2', Highlight(cSource, 6, 4));
end;

procedure TKeywordHighlightsTests.RoutineKeywordWithBeginAndEnd;
begin
  Assert.AreEqual('2:0 3:0 8:0', Highlight(cNested, 2, 2));
end;

procedure TKeywordHighlightsTests.DirectiveElse;
const
  cSource =
    'unit U;'#10'implementation'#10'{$IFDEF X}'#10'const A = 1;'#10'{$ELSE}'#10'const A = 2;'#10 +
    '{$ENDIF}'#10'end.';
begin
  Assert.AreEqual('2:0 4:0 6:0', Highlight(cSource, 4, 3));
end;

procedure TKeywordHighlightsTests.ExitPointsSkipNestedRoutines;
const
  cSource =
    'unit U;'#10'implementation'#10'procedure P;'#10 +
    '  procedure Q;'#10'  begin'#10'    Exit;'#10'  end;'#10 +
    'begin'#10'  if A then'#10'    Exit;'#10'  raise E.Create;'#10'end;'#10'end.';
begin
  // Exit in P: eigenes Exit und raise von P, nicht das Exit in Q; das end nicht, weil nach dem raise kein Weg
  // dort herausfällt (#698).
  Assert.AreEqual('9:4 10:2', Highlight(cSource, 9, 5));
  // Routinenname im Kopf zeigt dasselbe
  Assert.AreEqual('9:4 10:2', Highlight(cSource, 2, 10));
end;

procedure TKeywordHighlightsTests.ExitPointsSwitchedOff;
const
  cSource = 'unit U;'#10'implementation'#10'procedure P;'#10'begin'#10'  Exit;'#10'end;'#10'end.';
var
  mSettings: THighlightSettings;
  mFound: Boolean;
begin
  mSettings := THighlightSettings.Default;
  mSettings.ExitPoints := False;
  Assert.AreEqual('', Run(cSource, 4, 3, mSettings, mFound));
  Assert.IsTrue(mFound);
end;

procedure TKeywordHighlightsTests.UnfinishedBlockKeepsKeyword;
const
  cSource = 'unit U;'#10'implementation'#10'procedure P;'#10'begin'#10'  try'#10'    A;'#10;
begin
  Assert.AreEqual('4:2', Highlight(cSource, 4, 3));
end;

procedure TKeywordHighlightsTests.IdentifierIsNotKeyword;
var
  mFound: Boolean;
begin
  Run(cNested, 6, 4, THighlightSettings.Default, mFound);
  Assert.IsFalse(mFound);
end;

procedure TKeywordHighlightsTests.RecordConstraintOpensNoBlock;
const
  cSource =
    'unit U;'#10'interface'#10'type'#10'  TA<T: record> = class'#10'    F: T;'#10'  end;'#10 +
    '  TB<T: record; K> = record'#10'    F: T;'#10'  end;'#10 +
    '  TC = class'#10'    procedure P<T: record>(A: T);'#10'  end;'#10'implementation'#10'end.';
begin
  Assert.AreEqual('9:7 11:2', Highlight(cSource, 11, 2), 'generische Methode in der Klasse');
  Assert.AreEqual('9:7 11:2', Highlight(cSource, 9, 8), 'vom class aus');
  Assert.AreEqual('3:18 5:2', Highlight(cSource, 5, 2));
  Assert.AreEqual('6:21 8:2', Highlight(cSource, 8, 2));
  Assert.AreEqual('3:8', Highlight(cSource, 3, 9), 'record der Einschränkung ohne Partner');
end;

initialization
  TDUnitX.RegisterTestFixture(TKeywordHighlightsTests);

end.
