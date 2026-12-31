unit Rules.Internals.Builtin.Testing.WillRaise.Tests;

// Tests der Regel dunitx-willraise-any (#2407): WillRaise mit einem Argument, mit nil und WillRaiseAny mit
// Korrektur über die Raise-Analyse (eine Klasse sicher, mehrere als Alternativen, keine bei mehr als einem Aufruf),
// stille Fälle (Klasse angegeben, WillRaiseDescendant, Unit ohne DUnitX.TestFramework) und die Anmeldung.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TDUnitXWillRaiseAnyTests = class
  public
    [Test]
    procedure OneArgumentWithFix;
    [Test]
    procedure NilClassWithFix;
    [Test]
    procedure WillRaiseAnyWithFix;
    [Test]
    procedure SeveralClassesAreAlternatives;
    [Test]
    procedure NoFixWithoutSingleCall;
    [Test]
    procedure SilentCases;
    [Test]
    procedure RuleIsRegistered;
  end;

implementation

uses
  System.SysUtils,
  Rules.Contract,
  Rules.Internals.Builtin,
  Rules.Internals.Builtin.Testing.WillRaise,
  Atlas.Common.Documents.TextChanges,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Findings.Contract;

const
  cHelpers =
    'type'#10 +
    '  EFall = class(Exception);'#10 +
    '  EAndere = class(Exception);'#10 +
    'procedure Wirf;'#10'begin'#10'  raise EFall.Create(''x'');'#10'end;'#10 +
    'procedure WirfEins(AWert: Integer);'#10'begin'#10'  if AWert = 0 then'#10'    raise EFall.Create(''x'');'#10 +
    '  raise EAndere.Create(''y'');'#10'end;'#10 +
    'procedure Ruhig;'#10'begin'#10'end;'#10;

/// <summary>Testunit mit AUses und den Anweisungen AStatements in der Testmethode.</summary>
function TestUnit(const AUses, AStatements: string): string;
begin
  Result := 'unit Fall;'#10'interface'#10'uses'#10'  ' + AUses + ';'#10'type'#10'  [TestFixture]'#10 +
    '  TFallTests = class'#10'  public'#10'    [Test]'#10'    procedure Pruefe;'#10'  end;'#10'implementation'#10 +
    cHelpers + 'procedure TFallTests.Pruefe;'#10'begin'#10 + AStatements + 'end;'#10'end.';
end;

/// <summary>Index mit System und System.SysUtils (Exception), den die Raise-Analyse für die Klassen braucht.</summary>
function RtlIndex: ISymbolIndex;
var
  mIndex: TSymbolIndex;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText('unit System;'#10'interface'#10'type'#10'  TObject = class'#10 +
    '  end;'#10'implementation'#10'end.', 'C:\BDS\source\System.pas', nil));
  mIndex.AddUnit(TIndexExtractor.ExtractText('unit System.SysUtils;'#10'interface'#10'type'#10 +
    '  Exception = class(TObject)'#10'  public'#10'    constructor Create(const AMessage: string);'#10'  end;'#10 +
    'implementation'#10'end.', 'C:\BDS\source\System.SysUtils.pas', nil));
  Result := mIndex;
end;

function Findings(const ASource: string): TArray<TRuleFinding>;
begin
  Result := TRuleAssert.IndexFindings(TDUnitXWillRaiseAnyRule.Create, ASource, RtlIndex, '', 'Fall.pas');
end;

function Count(const ASource: string): Integer;
begin
  Result := Length(Findings(ASource));
end;

const
  cUses = 'System.SysUtils, DUnitX.TestFramework';

{ TDUnitXWillRaiseAnyTests }

procedure TDUnitXWillRaiseAnyTests.OneArgumentWithFix;
var
  mSource, mFixed: string;
  mFound: TArray<TRuleFinding>;
begin
  mSource := TestUnit(cUses, '  Assert.WillRaise(procedure'#10'    begin'#10'      Wirf;'#10'    end);'#10);
  mFound := Findings(mSource);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.IsTrue(Pos('Assert.WillRaise ohne Ausnahmeklasse', mFound[0].Message) = 1, mFound[0].Message);
  Assert.AreEqual(1, Integer(Length(mFound[0].Fixes)));
  Assert.IsTrue(mFound[0].Fixes[0].Safe);
  mFixed := TTextChanges.Apply(mSource, mFound[0].Fixes[0].Edits);
  Assert.AreEqual(StringReplace(mSource, '    end);', '    end, EFall);', []), mFixed);
  Assert.AreEqual(0, Count(mFixed));
  mFound := nil;
end;

procedure TDUnitXWillRaiseAnyTests.NilClassWithFix;
var
  mSource, mFixed: string;
  mFound: TArray<TRuleFinding>;
begin
  mSource := TestUnit(cUses, '  Assert.WillRaise(procedure'#10'    begin'#10'      Wirf;'#10'    end, nil);'#10);
  mFound := Findings(mSource);
  Assert.AreEqual(1, Integer(Length(mFound)));
  mFixed := TTextChanges.Apply(mSource, mFound[0].Fixes[0].Edits);
  Assert.AreEqual(StringReplace(mSource, '    end, nil);', '    end, EFall);', []), mFixed);
  mFound := nil;
end;

procedure TDUnitXWillRaiseAnyTests.WillRaiseAnyWithFix;
var
  mSource, mFixed: string;
  mFound: TArray<TRuleFinding>;
begin
  mSource := TestUnit(cUses, '  Assert.WillRaiseAny(procedure'#10'    begin'#10'      Wirf;'#10'    end);'#10);
  mFound := Findings(mSource);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.IsTrue(Pos('Assert.WillRaiseAny ist bei jeder Ausnahme grün', mFound[0].Message) = 1, mFound[0].Message);
  mFixed := TTextChanges.Apply(mSource, mFound[0].Fixes[0].Edits);
  Assert.AreEqual(StringReplace(StringReplace(mSource, 'WillRaiseAny', 'WillRaise', []), '    end);',
    '    end, EFall);', []), mFixed);
  mFound := nil;
end;

procedure TDUnitXWillRaiseAnyTests.SeveralClassesAreAlternatives;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := Findings(TestUnit(cUses, '  Assert.WillRaise(procedure'#10'    begin'#10'      WirfEins(1);'#10'    end);'#10));
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(2, Integer(Length(mFound[0].Fixes)));
  Assert.IsFalse(mFound[0].Fixes[0].Safe);
  Assert.IsTrue(mFound[0].Fixes[0].Alternative);
  mFound := nil;
end;

procedure TDUnitXWillRaiseAnyTests.NoFixWithoutSingleCall;
var
  mFound: TArray<TRuleFinding>;
begin
  // Zwei Aufrufe, ein Aufruf einer Routine ohne raise und ein unbekannter Aufruf: gemeldet, aber ohne Korrektur.
  mFound := Findings(TestUnit(cUses, '  Assert.WillRaise(procedure'#10'    begin'#10'      Ruhig;'#10'      Wirf;'#10 +
    '    end);'#10));
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(0, Integer(Length(mFound[0].Fixes)));
  mFound := Findings(TestUnit(cUses, '  Assert.WillRaise(procedure'#10'    begin'#10'      Ruhig;'#10'    end);'#10));
  Assert.AreEqual(0, Integer(Length(mFound[0].Fixes)));
  mFound := Findings(TestUnit(cUses, '  Assert.WillRaise(procedure'#10'    begin'#10'      Unbekannt;'#10'    end);'#10));
  Assert.AreEqual(0, Integer(Length(mFound[0].Fixes)));
  mFound := nil;
end;

procedure TDUnitXWillRaiseAnyTests.SilentCases;
begin
  Assert.AreEqual(0, Count(TestUnit(cUses, '  Assert.WillRaise(procedure'#10'    begin'#10'      Wirf;'#10 +
    '    end, EFall);'#10)));
  Assert.AreEqual(0, Count(TestUnit(cUses, '  Assert.WillRaiseDescendant(procedure'#10'    begin'#10'      Wirf;'#10 +
    '    end, Exception);'#10)));
  // Ohne DUnitX.TestFramework ist Assert etwas anderes.
  Assert.AreEqual(0, Count(TestUnit('System.SysUtils', '  Assert.WillRaise(procedure'#10'    begin'#10'      Wirf;'#10 +
    '    end);'#10)));
end;

procedure TDUnitXWillRaiseAnyTests.RuleIsRegistered;
var
  mRule: IRule;
  mFound: Boolean;
begin
  mFound := False;
  for mRule in BuiltinRules do
  begin
    mFound := mFound or (mRule.Descriptor.Id = cDUnitXWillRaiseAnyRuleId);
  end;
  Assert.IsTrue(mFound);
end;

initialization
  TDUnitX.RegisterTestFixture(TDUnitXWillRaiseAnyTests);

end.
