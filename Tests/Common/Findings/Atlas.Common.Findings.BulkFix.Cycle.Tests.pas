unit Atlas.Common.Findings.BulkFix.Cycle.Tests;

// Tests der Kreis-Erkennung der Sammelkorrektur (#2612): Heben zwei Korrekturen einander auf, kehrt ein Durchgang zu
// einem früheren Text zurück; die Datei bleibt dann unverändert, und die Zusammenfassung nennt die Regeln.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TBulkFixCycleTests = class
  public
    [Test]
    procedure TwoRulesUndoingEachOtherAreACycle;
    [Test]
    procedure CycleLaterOnNamesOnlyTheRulesInTheLoop;
    [Test]
    procedure OneRuleToggling;
    [Test]
    procedure FixesWithoutReturnAreNoCycle;
    [Test]
    procedure SummaryNamesCycleAndFile;
    [Test]
    procedure SummaryCountsFilesOfCycles;
    [Test]
    procedure CycleFileCountsNoFixes;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Findings.BulkFix,
  Atlas.Common.Findings.BulkFix.TestSupport;

type
  /// <summary>Korrektur einer Regel: ist der ganze Text AFrom, wird er ATo.</summary>
  TSwap = record
    Rule: string;
    From: string;
    Target: string;
  end;

function Swap(const ARule, AFrom, ATarget: string): TSwap;
begin
  Result.Rule := ARule;
  Result.From := AFrom;
  Result.Target := ATarget;
end;

function SwapFinding(const ASwap: TSwap): TRuleFinding;
begin
  Result := Default(TRuleFinding);
  Result.RuleId := ASwap.Rule;
  Result.Range := TTextRange.Create(0, 0, 0, Length(ASwap.From));
  Result.Confidence := TRuleConfidence.High;
  Result.Fixes := TArray<TRuleFix>.Create(TRuleFix.Create('Ersetzen',
    TArray<TTextEdit>.Create(TTextEdit.Create(Result.Range, ASwap.Target)), True));
end;

/// <summary>Prüfer, der den Text nach den Tauschen der Regeln meldet.</summary>
function SwapCheck(const ASwaps: TArray<TSwap>): TBulkFixCheck;
begin
  Result :=
    function(const AText: string; const ALines: TBulkFixLineMap): TArray<TRuleFinding>
    var
      mSwap: TSwap;
    begin
      Result := nil;
      for mSwap in ASwaps do
      begin
        if AText = mSwap.From then
        begin
          Result := Result + [SwapFinding(mSwap)];
        end;
      end;
    end;
end;

function AllRules: TBulkFixOptions;
begin
  Result := TBulkFixOptions.Create(TArray<string>.Create(TBulkFixOptions.cAll), TRuleConfidence.High,
    TArray<string>.Create('a-rule', 'b-rule', 'c-rule'));
end;

function Run(const AText: string; const ASwaps: TArray<TSwap>): TBulkFixFile;
begin
  Result := TBulkFix.Run('U.pas', AText, AllRules, SwapCheck(ASwaps), NoErrors());
end;

procedure TBulkFixCycleTests.TwoRulesUndoingEachOtherAreACycle;
var
  mResult: TBulkFixFile;
begin
  mResult := Run('foo', TArray<TSwap>.Create(Swap('a-rule', 'foo', 'bar'), Swap('b-rule', 'bar', 'foo')));
  Assert.AreEqual('a-rule ' + #$2194 + ' b-rule', mResult.Cycle);
  Assert.AreEqual('foo', mResult.NewText);
  Assert.IsFalse(mResult.Changed);
  Assert.AreEqual(2, mResult.Passes);
  Assert.IsFalse(mResult.Rejected);
end;

procedure TBulkFixCycleTests.CycleLaterOnNamesOnlyTheRulesInTheLoop;
var
  mResult: TBulkFixFile;
begin
  // foo -> bar (a), bar -> baz (b), baz -> bar (c): Der dritte Durchgang kehrt zu "bar" zurück.
  mResult := Run('foo', TArray<TSwap>.Create(Swap('a-rule', 'foo', 'bar'), Swap('b-rule', 'bar', 'baz'),
    Swap('c-rule', 'baz', 'bar')));
  Assert.AreEqual('b-rule ' + #$2194 + ' c-rule', mResult.Cycle);
  Assert.AreEqual('foo', mResult.NewText);
  Assert.AreEqual(3, mResult.Passes);
end;

procedure TBulkFixCycleTests.OneRuleToggling;
var
  mResult: TBulkFixFile;
begin
  mResult := Run('foo', TArray<TSwap>.Create(Swap('a-rule', 'foo', 'bar'), Swap('a-rule', 'bar', 'foo')));
  Assert.AreEqual('a-rule', mResult.Cycle);
  Assert.IsFalse(mResult.Changed);
end;

procedure TBulkFixCycleTests.FixesWithoutReturnAreNoCycle;
var
  mResult: TBulkFixFile;
begin
  mResult := Run('foo', TArray<TSwap>.Create(Swap('a-rule', 'foo', 'bar'), Swap('b-rule', 'bar', 'baz')));
  Assert.AreEqual('', mResult.Cycle);
  Assert.AreEqual('baz', mResult.NewText);
  Assert.AreEqual(2, mResult.FixCount);
end;

/// <summary>Datei, deren Korrekturen kreisen.</summary>
function CycleFile(const AName: string): TBulkFixFile;
begin
  Result := TBulkFix.Run(AName, 'foo', AllRules, SwapCheck(TArray<TSwap>.Create(Swap('a-rule', 'foo', 'bar'),
    Swap('b-rule', 'bar', 'foo'))), NoErrors());
end;

procedure TBulkFixCycleTests.SummaryNamesCycleAndFile;
var
  mText: string;
begin
  mText := TBulkFix.Summary(TArray<TBulkFixFile>.Create(CycleFile('Kunden.pas')), True, '|');
  Assert.IsTrue(mText.EndsWith('|Kreis in 1 Datei: a-rule ' + #$2194 + ' b-rule (Kunden.pas), nicht korrigiert'), mText);
end;

procedure TBulkFixCycleTests.SummaryCountsFilesOfCycles;
var
  mText: string;
begin
  mText := TBulkFix.Summary(TArray<TBulkFixFile>.Create(CycleFile('Kunden.pas'), CycleFile('Lager.pas')), False,
    '|');
  Assert.IsTrue(mText.EndsWith('|Kreis in 2 Dateien: a-rule ' + #$2194 + ' b-rule (Kunden.pas), a-rule ' + #$2194 +
    ' b-rule (Lager.pas), nicht korrigiert'), mText);
  Assert.StartsWith('0 Korrekturen in 0 Dateien geschrieben', mText);
end;

procedure TBulkFixCycleTests.CycleFileCountsNoFixes;
var
  mFile: TBulkFixFile;
begin
  mFile := CycleFile('Kunden.pas');
  Assert.AreEqual(0, mFile.FixCount);
  Assert.IsTrue(mFile.Others = nil);
end;

end.
