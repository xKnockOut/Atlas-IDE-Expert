unit Rules.Internals.Builtin.Flow.OutParamRead.Tests;

// Tests der Teilunit out-param-read: Lesen vor dem Setzen, verwaltete Typen, Übergabe eines Teils, Korrektur.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TFlowOutParamReadTests = class
  public
    [Test]
    procedure ReadBeforeSetIsReported;
    [Test]
    procedure ManagedTypeSaysEmpty;
    [Test]
    procedure SetBeforeReadIsSilent;
    [Test]
    procedure PassedPartIsSilent;
    [Test]
    procedure InheritedPassesParameters;
    [Test]
    procedure SecondNameIsChecked;
    [Test]
    procedure RecordMethodCallIsSilent;
    [Test]
    procedure FixReplacesDeclarationAndImplementation;
    /// <summary>#4622: geerbte Methode eines object und Methode eines Record-Felds belegen den Parameter.</summary>
    [Test]
    procedure InheritedAndFieldMethodsAreSilent;
  end;

implementation

uses
  System.SysUtils,
  Rules.Internals.Builtin.Flow.OutParamRead,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Findings.Contract;

/// <summary>Unit mit "procedure P(out AParams)", deklariert im interface, und dem Rumpf ABody.</summary>
function Routine(const AParams, ABody: string): string;
begin
  Result := 'unit U;'#10'interface'#10'procedure P(out ' + AParams + ');'#10'implementation'#10 +
    'procedure Lies(var A: TPoint);'#10'begin'#10'end;'#10'procedure P(out ' + AParams + ');'#10'begin'#10 +
    ABody + #10'end;'#10'end.';
end;

{ TFlowOutParamReadTests }

procedure TFlowOutParamReadTests.ReadBeforeSetIsReported;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TOutParamReadRule.Create, Routine('N: Integer', '  N := N + 1;'));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(cOutParamReadRuleId, mFindings[0].RuleId);
  Assert.AreEqual('out-Parameter N wird gelesen, bevor er gesetzt ist; sein Wert ist hier undefiniert.',
    mFindings[0].Message);
end;

procedure TFlowOutParamReadTests.ManagedTypeSaysEmpty;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TOutParamReadRule.Create, Routine('S: string', '  S := S + ''x'';'));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('out-Parameter S wird gelesen, bevor er gesetzt ist; bei string ist er hier immer leer.',
    mFindings[0].Message);
end;

procedure TFlowOutParamReadTests.SetBeforeReadIsSilent;
begin
  TRuleAssert.Silent(TOutParamReadRule.Create, Routine('N: Integer', '  N := 1;'#10'  N := N + 1;'));
end;

procedure TFlowOutParamReadTests.PassedPartIsSilent;
begin
  TRuleAssert.Silent(TOutParamReadRule.Create, Routine('R: TRect', '  Lies(R.TopLeft);'#10 +
    '  R.Left := R.Right;'));
end;

procedure TFlowOutParamReadTests.InheritedPassesParameters;
const
  cUnit = 'unit U;'#10'interface'#10'type'#10'  TB = class'#10 +
    '    procedure Up(var A: Integer; out F: Integer); virtual;'#10'  end;'#10'  TC = class(TB)'#10 +
    '    procedure Up(var A: Integer; out F: Integer); override;'#10'  end;'#10'implementation'#10 +
    'procedure TB.Up(var A: Integer; out F: Integer);'#10'begin'#10'  F := A;'#10'end;'#10 +
    'procedure TC.Up(var A: Integer; out F: Integer);'#10'begin'#10'%s'#10'end;'#10'end.';
begin
  // inherited; ohne Argumente reicht F an den Vorfahren weiter, der ihn setzt.
  TRuleAssert.Silent(TOutParamReadRule.Create, Format(cUnit, ['  inherited;'#10'  if F = 1 then'#10'    A := 2;']));
  // Vor dem inherited ist F noch undefiniert; inherited Up(A, F) prüft die Signatur wie jeder Aufruf.
  TRuleAssert.Reports(TOutParamReadRule.Create, Format(cUnit, ['  if F = 1 then'#10'    A := 2;'#10'  inherited;']));
end;

procedure TFlowOutParamReadTests.SecondNameIsChecked;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TOutParamReadRule.Create, Routine('A, B: Integer',
    '  A := 1;'#10'  B := B + A;'));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('out-Parameter B wird gelesen, bevor er gesetzt ist; sein Wert ist hier undefiniert.',
    mFindings[0].Message);
end;

/// <summary>Unit mit dem Typ ATypeDecl (Methode Init, Feld Anzahl) und "procedure P(out D: TDok)".</summary>
function DokRoutine(const AKind, ABody: string): string;
begin
  Result := 'unit U;'#10'interface'#10'type'#10'  TDok = ' + AKind + #10'    Anzahl: Integer;'#10 +
    '    procedure Init;'#10'  end;'#10'procedure P(out D: TDok);'#10'implementation'#10 +
    'procedure TDok.Init;'#10'begin'#10'  Anzahl := 0;'#10'end;'#10'procedure P(out D: TDok);'#10'begin'#10 +
    ABody + #10'end;'#10'end.';
end;

procedure TFlowOutParamReadTests.RecordMethodCallIsSilent;
begin
  // Eine Methode des Records bekommt ihn als var-Self und legt ihn an (Result.InitFast, Dest.Init(…)).
  TRuleAssert.Silent(TOutParamReadRule.Create, DokRoutine('record', '  D.Init;'#10'  D.Anzahl := D.Anzahl + 1;'));
  TRuleAssert.Silent(TOutParamReadRule.Create, DokRoutine('object', '  D.Init;'));
  // Bei einer Klasse liest D.Init die undefinierte Referenz; ein Feld des Records lesen bleibt gemeldet.
  TRuleAssert.Reports(TOutParamReadRule.Create, DokRoutine('class', '  D.Init;'), 1);
  TRuleAssert.Reports(TOutParamReadRule.Create, DokRoutine('record', '  if D.Anzahl > 0 then'#10'    Exit;'), 1);
end;

procedure TFlowOutParamReadTests.FixReplacesDeclarationAndImplementation;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TOutParamReadRule.Create, Routine('N: Integer', '  N := N + 1;'));
  Assert.AreEqual(1, Integer(Length(mFindings[0].Fixes)));
  Assert.AreEqual(2, Integer(Length(mFindings[0].Fixes[0].Edits)));
  Assert.AreEqual('var', mFindings[0].Fixes[0].Edits[0].NewText);
  Assert.AreEqual(2, mFindings[0].Fixes[0].Edits[0].Range.StartPos.Line);
end;

procedure TFlowOutParamReadTests.InheritedAndFieldMethodsAreSilent;
const
  cUnit = 'unit U;'#10'interface'#10'type'#10'  TBasis = object'#10'    Anzahl: Integer;'#10'    procedure Init;'#10 +
    '  end;'#10'  TEsc = object(TBasis)'#10'    procedure Weiter;'#10'  end;'#10'  TKopf = record'#10 +
    '    Nummer: Integer;'#10'    procedure Init;'#10'  end;'#10'  TDok = record'#10'    Kopf: TKopf;'#10'  end;'#10 +
    'implementation'#10'procedure P(out E: TEsc; out D: TDok);'#10'begin'#10'%s'#10'end;'#10'end.';
begin
  TRuleAssert.Silent(TOutParamReadRule.Create, Format(cUnit, ['  E.Init;'#10'  E.Anzahl := E.Anzahl + 1;']));
  TRuleAssert.Silent(TOutParamReadRule.Create, Format(cUnit, ['  D.Kopf.Init;']));
  // Ein Feld lesen belegt nichts.
  TRuleAssert.Reports(TOutParamReadRule.Create, Format(cUnit, ['  if E.Anzahl > 0 then'#10'    Exit;']), 1);
  TRuleAssert.Reports(TOutParamReadRule.Create, Format(cUnit, ['  if D.Kopf.Nummer > 0 then'#10'    Exit;']), 1);
end;

initialization
  TDUnitX.RegisterTestFixture(TFlowOutParamReadTests);

end.
