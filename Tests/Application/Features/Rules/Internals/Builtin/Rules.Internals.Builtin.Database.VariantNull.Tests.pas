unit Rules.Internals.Builtin.Database.VariantNull.Tests;

// Tests der Regel variant-null-to-scalar (#3398): Beispiele aus dem Issue, jede Quelle und jeder Zieltyp, Ziele
// (Zuweisung, Feld, Result, var X: T := …, Argument), die Gegenbeispiele (Prüfung davor, VarToStr, Variant-Ziel,
// Required in der Formulardatei, eigenes Value, try mit except, NullStrictConvert), Lauf ohne Index, die Option
// sources, die Korrektur samt Sammelkorrektur und die Anmeldung.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TVariantNullToScalarTests = class
  public
    [Test]
    procedure IssueExample;
    [Test]
    procedure EveryTargetType;
    [Test]
    procedure EverySource;
    [Test]
    procedure TargetKinds;
    [Test]
    procedure GuardsAreSilent;
    [Test]
    procedure OtherFieldIsNoGuard;
    [Test]
    procedure ConversionsAndVariantTargetsAreSilent;
    [Test]
    procedure RequiredFieldInFormIsSilent;
    [Test]
    procedure OwnValueIsSilent;
    [Test]
    procedure TryWithExceptIsSilent;
    [Test]
    procedure NullStrictConvertOffAllowsStrings;
    [Test]
    procedure WithoutIndex;
    [Test]
    procedure SourcesOption;
    [Test]
    procedure RuleCanBeSwitchedOff;
    [Test]
    procedure FixChangesToAsProperty;
    [Test]
    procedure BulkFixNeedsMediumConfidence;
    [Test]
    procedure RuleIsRegistered;
    /// <summary>Fields und Params als Liste eigener Records haben ein Value vom Typ string, kein Variant.</summary>
    [Test]
    procedure OwnListNamedFieldsIsSilent;
  end;

implementation

uses
  System.SysUtils,
  Rules.Internals.Builtin,
  Rules.Internals.Builtin.Database.VariantNull,
  Atlas.Common.Documents.TextChanges,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Findings.BulkFix,
  Atlas.Common.Findings.Contract,
  Atlas.Tests.RtlStubs,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Severity.Contract;

const
  cLibUnits: array[0..2] of string = (
    'unit System;'#10'interface'#10'type'#10'  TObject = class'#10'  end;'#10'implementation'#10'end.',
    'unit System.Classes;'#10'interface'#10'type'#10'  TPersistent = class(TObject)'#10'  end;'#10 +
    '  TComponent = class(TPersistent)'#10'  end;'#10'implementation'#10'end.',
    'unit Data.DB;'#10'interface'#10'uses System.Classes;'#10'type'#10'  TField = class(TComponent)'#10'  public'#10 +
    '    Value: Variant;'#10'    IsNull: Boolean;'#10'    AsInteger: Integer;'#10'  end;'#10 +
    '  TParam = class(TObject)'#10'  public'#10'    Value: Variant;'#10'    IsNull: Boolean;'#10'  end;'#10 +
    '  TParams = class(TObject)'#10'  public'#10'    function ParamByName(const AName: string): TParam;'#10 +
    '    property Items[AIndex: Integer]: TParam read GetItem; default;'#10'  end;'#10 +
    '  TFields = class(TObject)'#10'  public'#10 +
    '    property Fields[AIndex: Integer]: TField read GetField; default;'#10'  end;'#10 +
    '  TDataSet = class(TComponent)'#10'  public'#10'    Fields: TFields;'#10'    Params: TParams;'#10 +
    '    function FieldByName(const AName: string): TField;'#10'    function FindField(const AName: string): TField;'#10 +
    '    function ParamByName(const AName: string): TParam;'#10 +
    '    function Lookup(const AKeyFields: string; const AKeyValues: Variant; const AResultFields: string): Variant;'#10 +
    '    property FieldValues[const AName: string]: Variant read GetFieldValue; default;'#10'  end;'#10 +
    '  TQuery = class(TDataSet)'#10'  end;'#10'implementation'#10'end.');

/// <summary>Unit mit den Routinen Take (Integer), TakeVariant, TakeBoth (Integer und Variant) und der Methode Probe;
/// AVars sind ihre lokalen Deklarationen, ABody ihre Anweisungen, AExtra steht vor Probe in der Unit.</summary>
function Fall(const AVars, ABody: string; const AExtra: string = ''): string;
var
  mVar: string;
begin
  mVar := '';
  if AVars <> '' then
  begin
    mVar := 'var'#10 + AVars;
  end;
  Result := 'unit Fall;'#10'interface'#10'uses System.Classes, Data.DB;'#10'type'#10 +
    '  TMyEdit = class(TObject)'#10'  public'#10'    Value: Integer;'#10'  end;'#10 +
    '  TFoo = class(TObject)'#10'  private'#10'    FAlter: Integer;'#10'  public'#10 +
    '    procedure Probe(AQuery: TQuery; AEdit: TMyEdit);'#10'    function Get(AQuery: TQuery): Integer;'#10 +
    '  end;'#10'procedure Take(AValue: Integer);'#10'procedure TakeVariant(const AValue: Variant);'#10 +
    'procedure TakeBoth(AValue: Integer); overload;'#10'procedure TakeBoth(const AValue: Variant); overload;'#10 +
    'implementation'#10 + AExtra + 'procedure Take(AValue: Integer);'#10'begin'#10'end;'#10 +
    'procedure TakeVariant(const AValue: Variant);'#10'begin'#10'end;'#10 +
    'procedure TakeBoth(AValue: Integer);'#10'begin'#10'end;'#10'procedure TakeBoth(const AValue: Variant);'#10 +
    'begin'#10'end;'#10'function TFoo.Get(AQuery: TQuery): Integer;'#10'begin'#10 +
    '  Result := AQuery.FieldByName(''A'').Value;'#10'end;'#10 +
    'procedure TFoo.Probe(AQuery: TQuery; AEdit: TMyEdit);'#10 + mVar + 'begin'#10 + ABody + 'end;'#10'end.';
end;

/// <summary>Bibliothek und die Unit ASource, wie der Index eines geöffneten Projekts.</summary>
function ProjectIndex(const ASource: string): ISymbolIndex;
begin
  Result := TRtlStubs.FromUnits(cLibUnits);
  Result.AddUnit(TIndexExtractor.ExtractText(ASource, 'C:\Proj\Fall.pas', nil));
end;

function Findings(const ASource: string; const AConfig: string = ''): TArray<TRuleFinding>;
begin
  Result := TRuleAssert.IndexFindings(TVariantNullToScalarRule.Create, ASource, ProjectIndex(ASource), AConfig,
    'Fall.pas');
end;

function Messages(const AFound: TArray<TRuleFinding>): string;
begin
  Result := TRuleAssert.NumberedMessages(AFound, ' | ', 0);
end;

/// <summary>Prüft, dass ABody (mit den lokalen Deklarationen AVars) genau AExpected Treffer außerhalb von Get
/// liefert; die Meldung nennt den Quelltext und die Treffer. Get liefert immer einen Treffer.</summary>
procedure Expect(AExpected: Integer; const ABody: string; const AVars: string = '');
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := Findings(Fall(AVars, ABody));
  Assert.AreEqual(AExpected + 1, Integer(Length(mFound)), ABody + ' => ' + Messages(mFound));
end;

{ TVariantNullToScalarTests }

procedure TVariantNullToScalarTests.IssueExample;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := Findings(Fall('  mAlter: Integer;'#10, '  mAlter := AQuery.FieldByName(''Alter'').Value;'#10));
  Assert.AreEqual(2, Integer(Length(mFound)), Messages(mFound));
  Assert.AreEqual('variant-null-to-scalar', mFound[1].RuleId);
  Assert.AreEqual(Ord(TRuleConfidence.Medium), Ord(mFound[1].Confidence));
  Assert.IsTrue(Pos('AQuery.FieldByName(''Alter'').Value kann Null sein', mFound[1].Message) > 0, mFound[1].Message);
  Assert.IsTrue(Pos('EVariantTypeCastError', mFound[1].Message) > 0, mFound[1].Message);
  Assert.IsTrue(Pos('.AsInteger', mFound[1].Message) > 0, mFound[1].Message);
  Assert.IsTrue(Pos('die Bedeutung ändert sich', mFound[1].Message) > 0, mFound[1].Message);
end;

procedure TVariantNullToScalarTests.EveryTargetType;
const
  cTypes: array[0..12] of string = ('Integer', 'Int64', 'Double', 'Single', 'Currency', 'TDateTime', 'Boolean',
    'string', 'SmallInt', 'Word', 'Cardinal', 'Extended', 'TDate');
  cProperty: array[0..12] of string = ('AsInteger', 'AsLargeInt', 'AsFloat', 'AsFloat', 'AsCurrency', 'AsDateTime',
    'AsBoolean', 'AsString', 'AsInteger', 'AsInteger', '', 'AsFloat', 'AsDateTime');
var
  mIndex: Integer;
  mFound: TArray<TRuleFinding>;
begin
  for mIndex := 0 to High(cTypes) do
  begin
    mFound := Findings(Fall('  mWert: ' + cTypes[mIndex] + ';'#10, '  mWert := AQuery.FieldByName(''X'').Value;'#10));
    Assert.AreEqual(2, Integer(Length(mFound)), cTypes[mIndex] + ': ' + Messages(mFound));
    if cProperty[mIndex] = '' then
    begin
      Assert.AreEqual(0, Integer(Length(mFound[1].Fixes)), cTypes[mIndex]);
    end
    else
    begin
      Assert.AreEqual(1, Integer(Length(mFound[1].Fixes)), cTypes[mIndex]);
      Assert.AreEqual(cProperty[mIndex], mFound[1].Fixes[0].Edits[0].NewText, cTypes[mIndex]);
    end;
  end;
  // Kein skalares Ziel: Variant, OleVariant, Objekt.
  Expect(0, '  mWert := AQuery.FieldByName(''X'').Value;'#10, '  mWert: Variant;'#10);
  Expect(0, '  mWert := AQuery.FieldByName(''X'').Value;'#10, '  mWert: OleVariant;'#10);
  Expect(0, '  mWert := AQuery.FieldByName(''X'').Value;'#10, '  mWert: TObject;'#10);
end;

procedure TVariantNullToScalarTests.EverySource;
const
  cVars = '  mWert: Integer;'#10;
begin
  Expect(1, '  mWert := AQuery.FieldByName(''X'').Value;'#10, cVars);
  Expect(1, '  mWert := AQuery.FindField(''X'').Value;'#10, cVars);
  Expect(1, '  mWert := AQuery.ParamByName(''X'').Value;'#10, cVars);
  Expect(1, '  mWert := AQuery.Params[0].Value;'#10, cVars);
  Expect(1, '  mWert := AQuery.Params.ParamByName(''X'').Value;'#10, cVars);
  Expect(1, '  mWert := AQuery.Fields[0].Value;'#10, cVars);
  Expect(1, '  mWert := AQuery.FieldValues[''X''];'#10, cVars);
  Expect(1, '  mWert := AQuery.Lookup(''K'', 1, ''X'');'#10, cVars);
  // Nur Value hat eine Korrektur.
  Assert.AreEqual(0, Integer(Length(Findings(Fall(cVars, '  mWert := AQuery.FieldValues[''X''];'#10))[1].Fixes)));
  Assert.AreEqual(0, Integer(Length(Findings(Fall(cVars, '  mWert := AQuery.Lookup(''K'', 1, ''X'');'#10))[1].Fixes)));
end;

procedure TVariantNullToScalarTests.TargetKinds;
begin
  Expect(1, '  FAlter := AQuery.FieldByName(''X'').Value;'#10);
  Expect(1, '  var mWert: Integer := AQuery.FieldByName(''X'').Value;'#10);
  Expect(0, '  var mWert := AQuery.FieldByName(''X'').Value;'#10);
  Expect(1, '  mWert := (AQuery.FieldByName(''X'').Value);'#10, '  mWert: Integer;'#10);
  Expect(1, '  Take(AQuery.FieldByName(''X'').Value);'#10);
  Expect(0, '  TakeVariant(AQuery.FieldByName(''X'').Value);'#10);
  Expect(0, '  TakeBoth(AQuery.FieldByName(''X'').Value);'#10);
  Expect(0, '  Unknown(AQuery.FieldByName(''X'').Value);'#10);
end;

procedure TVariantNullToScalarTests.GuardsAreSilent;
const
  cVars = '  mWert: Integer;'#10;
  cSet = '  mWert := AQuery.FieldByName(''Alter'').Value;'#10;
begin
  Expect(0, '  if not AQuery.FieldByName(''Alter'').IsNull then'#10 + '  ' + cSet, cVars);
  Expect(0, '  if VarIsNull(AQuery.FieldByName(''Alter'').Value) then'#10'    Exit;'#10 + cSet, cVars);
  Expect(0, '  if VarIsClear(AQuery.FieldByName(''Alter'').Value) then'#10'    Exit;'#10 + cSet, cVars);
  Expect(0, '  if VarIsEmpty(AQuery.FieldByName(''Alter'').Value) then'#10'    Exit;'#10 + cSet, cVars);
  Expect(0, '  if AQuery.FieldByName(''Alter'').Value = Null then'#10'    Exit;'#10 + cSet, cVars);
  Expect(0, '  if AQuery.FieldByName(''Alter'').Value <> Null then'#10'  ' + cSet, cVars);
  Expect(0, '  if AQuery.FieldByName(''Alter'').Value <> Unassigned then'#10'  ' + cSet, cVars);
  Expect(0, '  if not AQuery.FieldValues[''Alter''].IsNull then'#10'  mWert := AQuery.FieldValues[''Alter''];'#10, cVars);
  Expect(0, '  if not VarIsNull(AQuery.FieldValues[''Alter'']) then'#10'  mWert := AQuery.FieldValues[''Alter''];'#10,
    cVars);
end;

procedure TVariantNullToScalarTests.OtherFieldIsNoGuard;
begin
  Expect(1, '  if not AQuery.FieldByName(''Name'').IsNull then'#10'    mWert := AQuery.FieldByName(''Alter'').Value;'#10,
    '  mWert: Integer;'#10);
  // Die Prüfung steht erst danach.
  Expect(1, '  mWert := AQuery.FieldByName(''Alter'').Value;'#10'  if AQuery.FieldByName(''Alter'').IsNull then'#10 +
    '    Exit;'#10, '  mWert: Integer;'#10);
end;

procedure TVariantNullToScalarTests.ConversionsAndVariantTargetsAreSilent;
begin
  Expect(0, '  mText := VarToStr(AQuery.FieldByName(''Name'').Value);'#10, '  mText: string;'#10);
  Expect(0, '  mText := VarToStrDef(AQuery.FieldByName(''Name'').Value, '''');'#10, '  mText: string;'#10);
  Expect(0, '  mWert := VarToIntDef(AQuery.FieldByName(''X'').Value, 0);'#10, '  mWert: Integer;'#10);
  Expect(0, '  mWert := AQuery.FieldByName(''X'').Value + 1;'#10, '  mWert: Integer;'#10);
  Expect(0, '  mWert := Integer(AQuery.FieldByName(''X'').Value);'#10, '  mWert: Integer;'#10);
  Expect(0, '  mWert := AQuery.FieldByName(''X'').AsInteger;'#10, '  mWert: Integer;'#10);
  Expect(0, '  mWert := AQuery.FieldByName(''X'').Value;'#10, '  mWert: Variant;'#10);
  Expect(0, '  if AQuery.FieldByName(''X'').Value = 1 then'#10'    Exit;'#10);
end;

procedure TVariantNullToScalarTests.RequiredFieldInFormIsSilent;
const
  cForm = 'object Form1: TFoo'#13#10'  object qryAlterField: TIntegerField'#13#10'    FieldName = ''Alter'''#13#10 +
    '    Required = True'#13#10'  end'#13#10'  object qryNameField: TStringField'#13#10'    FieldName = ''Name'''#13#10 +
    '  end'#13#10'end'#13#10;
var
  mSource: string;
  mFound: TArray<TRuleFinding>;
begin
  mSource := Fall('  mAlter: Integer;'#10'  mName: string;'#10, '  mAlter := AQuery.FieldByName(''Alter'').Value;'#10 +
    '  mName := AQuery.FieldByName(''Name'').Value;'#10 + '  mAlter := AQuery.FieldValues[''alter''];'#10);
  mFound := TRuleAssert.FormFindings(TVariantNullToScalarRule.Create, mSource, cForm);
  // Get meldet FieldByName('A'), Name ist nicht Required; Alter (auch klein geschrieben, auch FieldValues) schon.
  Assert.AreEqual(2, Integer(Length(mFound)), Messages(mFound));
  Assert.IsTrue(Pos('''Name''', Messages(mFound)) > 0, Messages(mFound));
  Assert.IsTrue(Pos('''A''', Messages(mFound)) > 0, Messages(mFound));
  Assert.AreEqual(4, Integer(Length(TRuleAssert.Findings(TVariantNullToScalarRule.Create, mSource, '', 'Fall.pas'))));
end;

procedure TVariantNullToScalarTests.OwnValueIsSilent;
begin
  // TMyEdit.Value ist keine Datenbankquelle, mit und ohne Index.
  Expect(0, '  mWert := AEdit.Value;'#10, '  mWert: Integer;'#10);
  // Ohne Index bleibt nur der Treffer in Get (FieldByName).
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TVariantNullToScalarRule.Create,
    Fall('  mWert: Integer;'#10, '  mWert := AEdit.Value;'#10), '', 'Fall.pas'))));
end;

procedure TVariantNullToScalarTests.TryWithExceptIsSilent;
begin
  Expect(0, '  try'#10'    mWert := AQuery.FieldByName(''X'').Value;'#10'  except'#10'    mWert := 0;'#10'  end;'#10,
    '  mWert: Integer;'#10);
  Expect(1, '  try'#10'    Exit;'#10'  except'#10'    mWert := AQuery.FieldByName(''X'').Value;'#10'  end;'#10,
    '  mWert: Integer;'#10);
end;

procedure TVariantNullToScalarTests.NullStrictConvertOffAllowsStrings;
var
  mSource: string;
begin
  mSource := Fall('  mText: string;'#10'  mWert: Integer;'#10, '  mText := AQuery.FieldByName(''X'').Value;'#10 +
    '  mWert := AQuery.FieldByName(''Y'').Value;'#10);
  Assert.AreEqual(3, Integer(Length(Findings(mSource))), Messages(Findings(mSource)));
  mSource := Fall('  mText: string;'#10'  mWert: Integer;'#10, '  NullStrictConvert := False;'#10 +
    '  mText := AQuery.FieldByName(''X'').Value;'#10'  mWert := AQuery.FieldByName(''Y'').Value;'#10);
  Assert.AreEqual(2, Integer(Length(Findings(mSource))), Messages(Findings(mSource)));
end;

procedure TVariantNullToScalarTests.WithoutIndex;
var
  mSource: string;
  mFound: TArray<TRuleFinding>;
begin
  // Ohne Bibliothek im Index erkennt die Regel die Quelle an der Form: FieldByName(…).Value, Fields[…].Value,
  // Params[…].Value, einer Variablen vom Typ …Field/…Param und FieldValues.
  mSource := 'unit U;'#10'interface'#10'implementation'#10'procedure Run(AQuery: TFDQuery; AField: TStringField);'#10 +
    'var'#10'  mAlter: Integer;'#10'  mName: string;'#10'begin'#10 +
    '  mAlter := AQuery.FieldByName(''A'').Value;'#10'  mAlter := AQuery.Fields[0].Value;'#10 +
    '  mAlter := AQuery.Params[0].Value;'#10'  mName := AField.Value;'#10'  mAlter := AQuery.FieldValues[''A''];'#10 +
    '  mAlter := AEdit.Value;'#10'end;'#10'end.';
  mFound := TRuleAssert.Findings(TVariantNullToScalarRule.Create, mSource, '', 'U.pas');
  Assert.AreEqual(5, Integer(Length(mFound)), Messages(mFound));
end;

procedure TVariantNullToScalarTests.SourcesOption;
const
  cBody = '  mWert := AQuery.FieldByName(''X'').Value;'#10'  mWert := AQuery.ParamByName(''X'').Value;'#10 +
    '  mWert := AQuery.FieldValues[''X''];'#10;
var
  mSource: string;
begin
  mSource := Fall('  mWert: Integer;'#10, cBody);
  Assert.AreEqual(4, Integer(Length(Findings(mSource))), 'Vorgabe');
  Assert.AreEqual(1, Integer(Length(Findings(mSource, '{"rules": {"variant-null-to-scalar": {"sources": ' +
    '["TParam.Value"]}}}'))), 'nur TParam.Value');
  Assert.AreEqual(1, Integer(Length(Findings(mSource, '{"rules": {"variant-null-to-scalar": {"sources": ' +
    '["TDataSet.FieldValues"]}}}'))));
  Assert.AreEqual(0, Integer(Length(Findings(mSource, '{"rules": {"variant-null-to-scalar": {"sources": []}}}'))));
end;

procedure TVariantNullToScalarTests.RuleCanBeSwitchedOff;
var
  mSource: string;
begin
  mSource := Fall('  mWert: Integer;'#10, '  mWert := AQuery.FieldByName(''X'').Value;'#10);
  Assert.AreEqual(0, Integer(Length(Findings(mSource, '{"rules": {"variant-null-to-scalar": "off"}}'))));
  Assert.AreEqual(0, Integer(Length(Findings(mSource, '{"rules": {"variant-null-to-scalar": {"exclude": ' +
    '["Fall.pas"]}}}'))));
end;

procedure TVariantNullToScalarTests.FixChangesToAsProperty;
var
  mSource, mFixed: string;
  mFound: TArray<TRuleFinding>;
begin
  mSource := Fall('  mAlter: Integer;'#10, '  mAlter := AQuery.FieldByName(''Alter'').Value;'#10);
  mFound := Findings(mSource);
  Assert.AreEqual(1, Integer(Length(mFound[1].Fixes)));
  Assert.IsTrue(mFound[1].Fixes[0].Safe, 'sicher');
  Assert.IsTrue(Pos('.AsInteger', mFound[1].Fixes[0].Title) > 0, mFound[1].Fixes[0].Title);
  mFixed := TTextChanges.Apply(mSource, mFound[1].Fixes[0].Edits);
  Assert.IsTrue(Pos('  mAlter := AQuery.FieldByName(''Alter'').AsInteger;'#10, mFixed) > 0, mFixed);
  // Danach bleibt nur Get.
  Assert.AreEqual(1, Integer(Length(Findings(mFixed))), Messages(Findings(mFixed)));
end;

procedure TVariantNullToScalarTests.BulkFixNeedsMediumConfidence;
var
  mFound: TArray<TRuleFinding>;
  mFix: TRuleFix;
  mSkip: TBulkFixSkip;
begin
  mFound := Findings(Fall('  mAlter: Integer;'#10, '  mAlter := AQuery.FieldByName(''Alter'').Value;'#10));
  // fix.minConfidence steht auf high: die Konfidenz mittel genügt erst, wenn der Benutzer sie senkt (medium).
  Assert.IsFalse(TBulkFix.SafeFixOf(mFound[1], TBulkFixOptions.Create(['variant-null-to-scalar'],
    TRuleConfidence.High, ['variant-null-to-scalar']), mFix, mSkip));
  Assert.AreEqual(Ord(TBulkFixSkip.Confidence), Ord(mSkip));
  Assert.IsTrue(TBulkFix.SafeFixOf(mFound[1], TBulkFixOptions.Create(['variant-null-to-scalar'],
    TRuleConfidence.Medium, ['variant-null-to-scalar']), mFix, mSkip));
  Assert.AreEqual('AsInteger', mFix.Edits[0].NewText);
end;

procedure TVariantNullToScalarTests.RuleIsRegistered;
begin
  Assert.IsTrue(TRuleAssert.IsBuiltin('variant-null-to-scalar'));
end;

procedure TVariantNullToScalarTests.OwnListNamedFieldsIsSilent;
const
  cSource = 'unit Fall;'#10'interface'#10'type'#10'  TState = record'#10'    Value: string;'#10'  end;'#10 +
    '  TTab = class'#10'  public'#10'    Fields: %s;'#10'    Params: %s;'#10'  end;'#10 +
    'function Lies(T: TTab; I: Integer): string;'#10'implementation'#10 +
    'function Lies(T: TTab; I: Integer): string;'#10'begin'#10'  Result := T.Fields[I].Value;'#10 +
    '  Result := T.Params[I].Value;'#10'end;'#10'end.';
begin
  Assert.AreEqual('', TRuleAssert.LineMessages(TRuleAssert.Findings(TVariantNullToScalarRule.Create,
    Format(cSource, ['TArray<TState>', 'array of TState']))));
  Assert.AreEqual(2, Integer(Length(TRuleAssert.Findings(TVariantNullToScalarRule.Create,
    Format(cSource, ['TFields', 'TArray<TParam>'])))), 'Felder und Parameter einer Datenmenge');
end;

initialization
  TDUnitX.RegisterTestFixture(TVariantNullToScalarTests);

end.
