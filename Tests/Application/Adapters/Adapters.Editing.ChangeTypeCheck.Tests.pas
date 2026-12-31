unit Adapters.Editing.ChangeTypeCheck.Tests;

// Prüfung nach „Typ ändern“: nur neue Treffer der Regeln „Compiler vorab“, ohne Regelumfeld nichts.

interface

uses
  DUnitX.TestFramework,
  Rules.Contract.CheckContext;

type
  [TestFixture]
  TChangeTypeCheckAdapterTests = class
  private
    function BuiltinContext(const AUri: string; out AContext: TRuleCheckContext): Boolean;
    function EmptyContext(const AUri: string; out AContext: TRuleCheckContext): Boolean;
  public
    /// <summary>Ein Treffer, den schon der alte Text hatte, zählt nicht; auch nicht nach verschobenen Zeilen.</summary>
    [Test]
    procedure CountsOnlyNewFindings;
    [Test]
    procedure NothingWithoutContextOrRules;
  end;

implementation

uses
  Editing.Contract.ChangeType,
  Rules.Contract.Checks,
  Rules.Providers.Checks,
  Rules.Providers.RuleSelection,
  Adapters.Editing.ChangeTypeCheck;

/// <summary>Unit, in der B einen Wert aus C bekommt; AType ist der Typ von B.</summary>
function UnitText(const AType, AHead: string): string;
begin
  Result := AHead + 'unit A;'#10'interface'#10'implementation'#10'procedure Lauf;'#10'var'#10'  B: ' + AType +
    ';'#10'  C: string;'#10'begin'#10'  C := ''x'';'#10'  B := C;'#10'end;'#10'end.';
end;

{ TChangeTypeCheckAdapterTests }

function TChangeTypeCheckAdapterTests.BuiltinContext(const AUri: string; out AContext: TRuleCheckContext): Boolean;
begin
  AContext := Default(TRuleCheckContext);
  AContext.FileName := '/p/A.pas';
  AContext.Rules := (TRuleSelection.Create as IRuleSelection).Builtin;
  Result := True;
end;

function TChangeTypeCheckAdapterTests.EmptyContext(const AUri: string; out AContext: TRuleCheckContext): Boolean;
begin
  AContext := Default(TRuleCheckContext);
  Result := True;
end;

procedure TChangeTypeCheckAdapterTests.CountsOnlyNewFindings;
var
  mCheck: IChangeTypeCheck;
begin
  mCheck := TChangeTypeCheckAdapter.Create(BuiltinContext, TRuleSelection.Create, TRuleChecks.Create);
  Assert.IsTrue(Length(mCheck.NewFindings('/p/A.pas', UnitText('string', ''), UnitText('Integer', ''))) > 0);
  Assert.AreEqual(0, Integer(Length(mCheck.NewFindings('/p/A.pas', UnitText('Integer', ''),
    UnitText('Integer', '// Kopf'#10)))));
end;

procedure TChangeTypeCheckAdapterTests.NothingWithoutContextOrRules;
var
  mCheck: IChangeTypeCheck;
begin
  mCheck := TChangeTypeCheckAdapter.Create(nil, TRuleSelection.Create, TRuleChecks.Create);
  Assert.AreEqual(0, Integer(Length(mCheck.NewFindings('/p/A.pas', UnitText('string', ''),
    UnitText('Integer', '')))));
  mCheck := TChangeTypeCheckAdapter.Create(EmptyContext, TRuleSelection.Create, TRuleChecks.Create);
  Assert.AreEqual(0, Integer(Length(mCheck.NewFindings('/p/A.pas', UnitText('string', ''),
    UnitText('Integer', '')))));
end;

initialization
  TDUnitX.RegisterTestFixture(TChangeTypeCheckAdapterTests);

end.
