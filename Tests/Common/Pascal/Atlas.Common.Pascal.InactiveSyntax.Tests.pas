unit Atlas.Common.Pascal.InactiveSyntax.Tests;

// Tests für Syntaxfehler in inaktiven Zweigen (#564): Fixtures mit abgeschalteten Zweigen unter Symbolen eines
// Debug-Laufs unter Win32, ohne IDE.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TInactiveSyntaxTests = class
  public
    /// <summary>Symbole der Bedingungstexte: einfache und verschachtelte Symbole, Defined(), keine bei Vergleichen,
    /// Zahlen und Wahrheitswerten.</summary>
    [Test]
    procedure SymbolsOfReadsConditionTexts;
    /// <summary>Abnahme: Ein fehlendes ';' in {$IFDEF RELEASE} wird im Debug-Lauf gemeldet, mit Symbol RELEASE.
    /// </summary>
    [Test]
    procedure MissingSemicolonInReleaseBranchIsReported;
    /// <summary>Der Zweig {$ELSE} von {$IFDEF DEBUG} gilt ohne das Symbol.</summary>
    [Test]
    procedure ElseBranchNeedsTheSymbolRemoved;
    /// <summary>Abnahme: {$IFDEF NEVER} mit Unsinn erzeugt nichts; ohne die Ignorierliste wird er gemeldet.</summary>
    [Test]
    procedure IgnoredSymbolsAreSkipped;
    /// <summary>Zweige für fremde Compiler ({$IFDEF FPC}) bleiben still.</summary>
    [Test]
    procedure FpcBranchIsSkipped;
    /// <summary>Abnahme: Über Zweige verteiltes begin/end und Zweigpaare, die nur zusammen vollständig sind, melden
    /// nichts.</summary>
    [Test]
    procedure BeginAndEndSplitOverBranchesHasNoFalseAlarm;
    /// <summary>Fehler im aktiven Code und gültige inaktive Zweige melden nichts.</summary>
    [Test]
    procedure ActiveErrorsAndValidBranchesAreSilent;
    /// <summary>Bedingungen, die kein Symbol einschaltet ({$IF False}, {$IF CompilerVersion >= 99}), bleiben still.
    /// </summary>
    [Test]
    procedure BranchesWithoutSymbolAreSkipped;
    /// <summary>Je Zweig wird nur der erste Fehler gemeldet.</summary>
    [Test]
    procedure OnlyTheFirstErrorPerBranchIsReported;
    /// <summary>Höchstens acht Symbole je Datei werden durchgespielt, in der Reihenfolge des Auftretens.</summary>
    [Test]
    procedure NoMoreThanEightSymbolsArePlayedThrough;
    /// <summary>Ohne bedingte Direktive gibt es nichts zu prüfen.</summary>
    [Test]
    procedure TextWithoutConditionalsIsSilent;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.Preprocessor,
  Atlas.Common.Pascal.InactiveSyntax;

const
  cHead = 'unit U;'#10'interface'#10'implementation'#10'procedure P;'#10'var'#10'  A: Integer;'#10;
  cTail = 'end;'#10'end.'#10;

/// <summary>Optionen eines Debug-Laufs unter Win32.</summary>
function DebugOptions: TPreprocessorOptions;
begin
  Result := TPascalPreprocessor.EditorOptions(TPascalPreprocessor.PredefinedSymbols('Win32', 37.0) +
    TArray<string>.Create('DEBUG'));
end;

/// <summary>Procedure P mit ABody als Rumpf.</summary>
function UnitWith(const ABody: string): string;
begin
  Result := cHead + 'begin'#10 + ABody + cTail;
end;

function Found(const ASource: string): TArray<TInactiveSyntaxIssue>;
begin
  Result := TInactiveBranchSyntax.Find(ASource, DebugOptions, TArray<string>.Create('NEVER', 'FPC'));
end;

/// <summary>Anzahl der Meldungen für den Rumpf ABody.</summary>
function CountIn(const ABody: string): Integer;
begin
  Result := Length(Found(UnitWith(ABody)));
end;

{ TInactiveSyntaxTests }

procedure TInactiveSyntaxTests.SymbolsOfReadsConditionTexts;
begin
  Assert.AreEqual('DEBUG', string.Join(',', TInactiveBranchSyntax.SymbolsOf('DEBUG')));
  Assert.AreEqual('WIN64', string.Join(',', TInactiveBranchSyntax.SymbolsOf('not WIN64')));
  Assert.AreEqual('DEBUG,WIN64', string.Join(',', TInactiveBranchSyntax.SymbolsOf('DEBUG und WIN64')));
  Assert.AreEqual('A,B', string.Join(',', TInactiveBranchSyntax.SymbolsOf('Defined(A) and not defined(b)')));
  Assert.AreEqual('', string.Join(',', TInactiveBranchSyntax.SymbolsOf('CompilerVersion >= 30')));
  Assert.AreEqual('', string.Join(',', TInactiveBranchSyntax.SymbolsOf('False')));
  Assert.AreEqual('', string.Join(',', TInactiveBranchSyntax.SymbolsOf('0')));
  Assert.AreEqual('', string.Join(',', TInactiveBranchSyntax.SymbolsOf('')));
end;

procedure TInactiveSyntaxTests.MissingSemicolonInReleaseBranchIsReported;
var
  mIssues: TArray<TInactiveSyntaxIssue>;
begin
  mIssues := Found(UnitWith('  A := 1;'#10'{$IFDEF RELEASE}'#10'  A := 2'#10'  A := 3;'#10'{$ENDIF}'#10));
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.AreEqual('RELEASE', mIssues[0].Symbol);
  Assert.IsFalse(mIssues[0].Without);
  Assert.AreNotEqual('', mIssues[0].Message);
  // Der Fehler liegt im Zweig (Zeilen 9 bis 11, ab 0 gezählt).
  Assert.IsTrue((mIssues[0].Range.StartPos.Line >= 9) and (mIssues[0].Range.StartPos.Line <= 11));
end;

procedure TInactiveSyntaxTests.ElseBranchNeedsTheSymbolRemoved;
var
  mIssues: TArray<TInactiveSyntaxIssue>;
begin
  mIssues := Found(UnitWith('{$IFDEF DEBUG}'#10'  A := 1;'#10'{$ELSE}'#10'  A := 2'#10'  A := 3;'#10'{$ENDIF}'#10));
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.AreEqual('DEBUG', mIssues[0].Symbol);
  Assert.IsTrue(mIssues[0].Without);
end;

procedure TInactiveSyntaxTests.IgnoredSymbolsAreSkipped;
const
  cSource = '{$IFDEF NEVER}'#10'  A := := 2'#10'{$ENDIF}'#10;
begin
  Assert.AreEqual(0, CountIn(cSource));
  Assert.AreEqual(1, Integer(Length(TInactiveBranchSyntax.Find(UnitWith(cSource), DebugOptions, nil))));
end;

procedure TInactiveSyntaxTests.FpcBranchIsSkipped;
begin
  Assert.AreEqual(0, CountIn('{$IFDEF FPC}'#10'  A := := 2'#10'{$ELSE}'#10'  A := 1;'#10'{$ENDIF}'#10));
  Assert.AreEqual(0, CountIn('{$IFNDEF FPC}'#10'  A := 1;'#10'{$ELSE}'#10'  A := := 2'#10'{$ENDIF}'#10));
end;

procedure TInactiveSyntaxTests.BeginAndEndSplitOverBranchesHasNoFalseAlarm;
const
  cSplit = 'unit U;'#10'interface'#10'implementation'#10'procedure P;'#10'var'#10'  A: Integer;'#10 +
    '{$IFDEF RELEASE}'#10'begin'#10'  A := 1;'#10'{$ELSE}'#10'begin'#10'  A := 2;'#10'{$ENDIF}'#10 +
    '  A := 3;'#10'end;'#10'end.'#10;
  cPair = 'unit U;'#10'interface'#10'implementation'#10'procedure P;'#10'var'#10'  A: Integer;'#10 +
    'begin'#10'{$IFDEF RELEASE}'#10'  if A = 1 then'#10'  begin'#10'{$ENDIF}'#10'  A := 3;'#10 +
    '{$IFDEF RELEASE}'#10'  end;'#10'{$ENDIF}'#10'end;'#10'end.'#10;
begin
  Assert.AreEqual(0, Integer(Length(Found(cSplit))));
  Assert.AreEqual(0, Integer(Length(Found(cPair))));
end;

procedure TInactiveSyntaxTests.ActiveErrorsAndValidBranchesAreSilent;
begin
  // Der Fehler steht im aktiven Zweig, der inaktive ist gültig.
  Assert.AreEqual(0, CountIn('{$IFDEF DEBUG}'#10'  A := := 2'#10'{$ELSE}'#10'  A := 1;'#10'{$ENDIF}'#10));
  Assert.AreEqual(0, CountIn('{$IFDEF RELEASE}'#10'  A := 1;'#10'{$ENDIF}'#10));
end;

procedure TInactiveSyntaxTests.BranchesWithoutSymbolAreSkipped;
begin
  Assert.AreEqual(0, CountIn('{$IF False}'#10'  A := := 2'#10'{$ENDIF}'#10));
  Assert.AreEqual(0, CountIn('{$IF CompilerVersion >= 99}'#10'  A := := 2'#10'{$ENDIF}'#10));
end;

procedure TInactiveSyntaxTests.OnlyTheFirstErrorPerBranchIsReported;
var
  mIssues: TArray<TInactiveSyntaxIssue>;
begin
  mIssues := Found(UnitWith('{$IFDEF RELEASE}'#10'  A := := 2;'#10'  A := := 3;'#10'{$ENDIF}'#10));
  Assert.AreEqual(1, Integer(Length(mIssues)));
end;

procedure TInactiveSyntaxTests.NoMoreThanEightSymbolsArePlayedThrough;
var
  mBody: string;
  mIndex: Integer;
begin
  mBody := '';
  for mIndex := 1 to 10 do
  begin
    mBody := mBody + Format('{$IFDEF S%d}'#10'  A := := %d'#10'{$ENDIF}'#10, [mIndex, mIndex]);
  end;
  Assert.AreEqual(8, CountIn(mBody));
end;

procedure TInactiveSyntaxTests.TextWithoutConditionalsIsSilent;
begin
  Assert.AreEqual(0, CountIn('  A := := 2'#10));
end;

end.
