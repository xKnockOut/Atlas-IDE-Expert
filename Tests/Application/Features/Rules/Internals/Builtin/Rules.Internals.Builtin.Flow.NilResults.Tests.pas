unit Rules.Internals.Builtin.Flow.NilResults.Tests;

// Tests der Regel nil-result-dereferenced (#3397): Beispiele aus dem Issue, jede Quelle der Vorgabe direkt und über
// eine Variable, die Gegenbeispiele (TryGetValue, Prüfung, GetValue<T>, eigene Methoden gleichen Namens, Free, try mit
// except, gleiche Abfrage davor), Lauf ohne Index, die Option nilSources, die Korrektur und die Anmeldung.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TNilResultDereferencedTests = class
  public
    [Test]
    procedure IssueExamples;
    [Test]
    procedure EverySourceDirect;
    [Test]
    procedure ThroughVariable;
    [Test]
    procedure ThroughCastsAndAs;
    [Test]
    procedure ChainedSources;
    [Test]
    procedure GuardsAreSilent;
    [Test]
    procedure RttiGetTypeOfClassNotReported;
    [Test]
    procedure GetTypeOfTypeInfoConstantReported;
    [Test]
    procedure FindComponentStillReported;
    [Test]
    procedure VariableGuardsAreSilent;
    [Test]
    procedure SilentCases;
    [Test]
    procedure OwnMethodsAreSilent;
    [Test]
    procedure WithoutIndex;
    [Test]
    procedure NamesInFormAreSilent;
    [Test]
    procedure SourcesOption;
    [Test]
    procedure RuleCanBeSwitchedOff;
    [Test]
    procedure FixForStringTarget;
    [Test]
    procedure NoFixForOtherTargets;
    [Test]
    procedure RuleIsRegistered;
  end;

implementation

uses
  System.SysUtils,
  Rules.Internals.Builtin,
  Rules.Internals.Builtin.Flow.NilResults,
  Atlas.Common.Documents.TextChanges,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Extractor,
  Atlas.Tests.RtlStubs,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Severity.Contract;

const
  cLibUnits: array[0..7] of string = (
    'unit System;'#10'interface'#10'type'#10'  TObject = class'#10'  end;'#10'  TClass = class of TObject;'#10'implementation'#10'end.',
    'unit System.Classes;'#10'interface'#10'type'#10'  TPersistent = class(TObject)'#10'  end;'#10 +
    '  TPersistentClass = class of TPersistent;'#10'  TComponent = class(TPersistent)'#10'  public'#10 +
    '    Name: string;'#10'    function FindComponent(const AName: string): TComponent;'#10'  end;'#10 +
    'function GetClass(const AClassName: string): TPersistentClass;'#10'implementation'#10'end.',
    'unit System.JSON;'#10'interface'#10'type'#10'  TJSONPair = class(TObject)'#10'  public'#10 +
    '    JsonValue: TJSONValue;'#10'  end;'#10'  TJSONValue = class(TObject)'#10'  public'#10 +
    '    function Value: string;'#10'    function FindValue(const APath: string): TJSONValue;'#10'  end;'#10 +
    '  TJSONObject = class(TJSONValue)'#10'  public'#10'    function GetValue(const AName: string): TJSONValue; overload;'#10 +
    '    function GetValue<T>(const AName: string): T; overload;'#10 +
    '    function Get(const AName: string): TJSONPair;'#10 +
    '    function TryGetValue<T>(const AName: string; out AValue: T): Boolean;'#10'  end;'#10'implementation'#10'end.',
    'unit Data.DB;'#10'interface'#10'uses System.Classes;'#10'type'#10'  TField = class(TComponent)'#10'  public'#10 +
    '    FieldName: string;'#10'    function AsString: string;'#10'  end;'#10 +
    '  TDataSet = class(TComponent)'#10'  public'#10'    function FindField(const AName: string): TField;'#10 +
    '    function FieldByName(const AName: string): TField;'#10'  end;'#10'implementation'#10'end.',
    'unit System.Rtti;'#10'interface'#10'type'#10'  TRttiProperty = class(TObject)'#10'  public'#10 +
    '    Name: string;'#10'  end;'#10'  TRttiType = class(TObject)'#10'  public'#10'    Name: string;'#10 +
    '    function GetProperty(const AName: string): TRttiProperty;'#10 +
    '    function GetField(const AName: string): TRttiProperty;'#10 +
    '    function GetMethod(const AName: string): TRttiProperty;'#10 +
    '    function GetIndexedProperty(const AName: string): TRttiProperty;'#10'  end;'#10 +
    '  TRttiContext = record'#10'  public'#10'    function GetType(AClass: TClass): TRttiType;'#10 +
    '    function FindType(const AName: string): TRttiType;'#10'  end;'#10'implementation'#10'end.',
    'unit Vcl.Controls;'#10'interface'#10'uses System.Classes;'#10'type'#10'  TControl = class(TComponent)'#10 +
    '  public'#10'    Caption: string;'#10'  end;'#10'  TWinControl = class(TControl)'#10'  end;'#10 +
    'function FindControl(AHandle: Integer): TWinControl;'#10'implementation'#10'end.',
    'unit Vcl.StdCtrls;'#10'interface'#10'uses Vcl.Controls;'#10'type'#10'  TButton = class(TWinControl)'#10'  end;'#10 +
    'implementation'#10'end.',
    'unit Vcl.Forms;'#10'interface'#10'uses System.Classes, Vcl.Controls;'#10'type'#10 +
    '  TForm = class(TWinControl)'#10'  end;'#10'  TScreen = class(TObject)'#10'  public'#10 +
    '    ActiveForm: TForm;'#10'  end;'#10'var'#10'  Screen: TScreen;'#10 +
    'function GetParentForm(AControl: TControl): TForm;'#10'implementation'#10'end.');
  cUses = 'uses System.Classes, System.JSON, System.Rtti, Data.DB, Vcl.Controls, Vcl.StdCtrls, Vcl.Forms;'#10;

/// <summary>Unit mit der Methode Probe, den lokalen Deklarationen AVars und den Anweisungen ABody.</summary>
function Fall(const AVars, ABody: string): string;
var
  mVar: string;
begin
  mVar := '';
  if AVars <> '' then
  begin
    mVar := 'var'#10 + AVars;
  end;
  Result := 'unit Fall;'#10'interface'#10 + cUses + 'type'#10'  TMyJson = class'#10'  public'#10 +
    '    function GetValue(const AName: string): TObject;'#10'  end;'#10 +
    '  TOwnForm = class(TForm)'#10'  public'#10'    function FindComponent(const AName: string): TComponent;'#10 +
    '    procedure Own;'#10'  end;'#10'  TFoo = class(TForm)'#10'  public'#10 +
    '    procedure Probe(AJson: TJSONObject; AData: TDataSet; AMy: TMyJson);'#10'  end;'#10'implementation'#10 +
    'function TOwnForm.FindComponent(const AName: string): TComponent;'#10'begin'#10'  Result := nil;'#10'end;'#10 +
    'procedure TOwnForm.Own;'#10'begin'#10'  TButton(FindComponent(''a'')).Caption := ''x'';'#10'end;'#10 +
    'function TMyJson.GetValue(const AName: string): TObject;'#10'begin'#10'  Result := nil;'#10'end;'#10 +
    'procedure TFoo.Probe(AJson: TJSONObject; AData: TDataSet; AMy: TMyJson);'#10 + mVar + 'begin'#10 + ABody +
    'end;'#10'end.';
end;

/// <summary>Bibliothek und die Unit ASource, wie der Index eines geöffneten Projekts.</summary>
function ProjectIndex(const ASource: string): ISymbolIndex;
begin
  Result := TRtlStubs.FromUnits(cLibUnits);
  Result.AddUnit(TIndexExtractor.ExtractText(ASource, 'C:\Proj\Fall.pas', nil));
end;

function Findings(const ASource: string; const AConfig: string = ''): TArray<TRuleFinding>;
begin
  Result := TRuleAssert.IndexFindings(TNilResultDereferencedRule.Create, ASource, ProjectIndex(ASource), AConfig,
    'Fall.pas');
end;

function Messages(const AFound: TArray<TRuleFinding>): string;
begin
  Result := TRuleAssert.NumberedMessages(AFound, ' | ', 0);
end;

/// <summary>Nullbasierte Zeilennummer der ersten Zeile von ASource, die AText enthält.</summary>
function LineOf(const ASource, AText: string): Integer;
var
  mPos: Integer;
begin
  mPos := Pos(AText, ASource);
  Result := 0;
  while mPos > 1 do
  begin
    Dec(mPos);
    if ASource[mPos] = #10 then
    begin
      Inc(Result);
    end;
  end;
end;

function Count(const ABody: string; const AVars: string = ''): Integer;
begin
  Result := Length(Findings(Fall(AVars, ABody)));
end;

/// <summary>Prüft, dass ABody (mit den lokalen Deklarationen AVars) genau AExpected Treffer liefert; die Meldung nennt
/// den Quelltext und die Treffer.</summary>
procedure Expect(AExpected: Integer; const ABody: string; const AVars: string = '');
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := Findings(Fall(AVars, ABody));
  Assert.AreEqual(AExpected, Integer(Length(mFound)), ABody + ' => ' + Messages(mFound));
end;

{ TNilResultDereferencedTests }

procedure TNilResultDereferencedTests.IssueExamples;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := Findings(Fall('  mName: string;'#10,
    '  TButton(FindComponent(''btnAbbrechen'')).Caption := ''Cancel'';'#10 +
    '  mName := AJson.GetValue(''name'').Value;'#10));
  Assert.AreEqual(2, Integer(Length(mFound)), Messages(mFound));
  Assert.AreEqual('nil-result-dereferenced', mFound[0].RuleId);
  Assert.AreEqual(Ord(TRuleConfidence.High), Ord(mFound[0].Confidence));
  Assert.IsTrue(Pos('FindComponent(''btnAbbrechen'') liefert nil', Messages(mFound)) > 0, Messages(mFound));
  Assert.IsTrue(Pos('AJson.GetValue(''name'') liefert nil', Messages(mFound)) > 0, Messages(mFound));
  Assert.IsTrue(Pos('TryGetValue', mFound[1].Message) > 0, mFound[1].Message);
  Assert.IsFalse(Pos('TryGetValue', mFound[0].Message) > 0, mFound[0].Message);
end;

procedure TNilResultDereferencedTests.EverySourceDirect;
const
  cBodies: array[0..11] of string = (
    '  Caption := FindComponent(''a'').Name;'#10,
    '  mName := AData.FindField(''a'').FieldName;'#10,
    '  mName := AJson.GetValue(''a'').Value;'#10,
    '  mName := AJson.FindValue(''a.b'').Value;'#10,
    '  mName := AJson.Get(''a'').JsonValue.Value;'#10,
    '  mName := mContext.GetType(TObject).GetProperty(''a'').Name;'#10,
    '  mName := mContext.FindType(''a'').GetProperty(''b'').Name;'#10,
    '  mName := mType.GetField(''a'').Name + mType.GetMethod(''b'').Name;'#10,
    '  mName := mType.GetIndexedProperty(''a'').Name;'#10,
    '  mName := FindControl(0).Caption;'#10,
    '  mName := GetParentForm(Self).Caption;'#10,
    '  mName := Screen.ActiveForm.Caption + GetClass(''TButton'').ClassName;'#10);
  // GetType(TClass) liefert nie nil (de8c4c264e), nur GetProperty zählt.
  cCounts: array[0..11] of Integer = (1, 1, 1, 1, 1, 1, 2, 2, 1, 1, 1, 2);
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(cBodies) do
  begin
    Assert.AreEqual(cCounts[mIndex], Count(cBodies[mIndex], '  mName: string;'#10'  mContext: TRttiContext;'#10 +
      '  mType: TRttiType;'#10), cBodies[mIndex]);
  end;
end;

procedure TNilResultDereferencedTests.ThroughVariable;
var
  mFound: TArray<TRuleFinding>;
  mSource: string;
begin
  mSource := Fall('  mName: string;'#10'  mWert: TJSONValue;'#10,
    '  mWert := AJson.GetValue(''x'');'#10'  mName := mWert.Value;'#10);
  mFound := Findings(mSource);
  Assert.AreEqual(1, Integer(Length(mFound)), Messages(mFound));
  Assert.AreEqual(Ord(TRuleConfidence.High), Ord(mFound[0].Confidence));
  // Gemeldet wird der Zugriff, nicht die Abfrage.
  Assert.AreEqual(LineOf(mSource, 'mName := mWert.Value;'), Integer(mFound[0].Range.StartPos.Line), 'Zeile des Zugriffs');
  Assert.IsTrue(Pos('mWert hält das Ergebnis von AJson.GetValue(''x'')', Messages(mFound)) > 0, Messages(mFound));
  // Inline-Variable.
  Expect(1, '  var mWert := AJson.GetValue(''x'');'#10'  mWert.Value;'#10);
  Expect(1, '  var mWert: TJSONValue := AJson.GetValue(''x'');'#10'  Caption := mWert.Value;'#10);
end;

procedure TNilResultDereferencedTests.ThroughCastsAndAs;
begin
  Expect(1, '  (FindComponent(''a'') as TButton).Caption := ''x'';'#10);
  Expect(1, '  mButton := TButton(FindComponent(''a''));'#10'  mButton.Caption := ''x'';'#10,
    '  mButton: TButton;'#10);
  Expect(1, '  mButton := FindComponent(''a'') as TButton;'#10'  mButton.Caption := ''x'';'#10,
    '  mButton: TButton;'#10);
  Expect(1, '  mButton := (FindComponent(''a'') as TButton);'#10'  mButton.Caption := ''x'';'#10,
    '  mButton: TButton;'#10);
end;

procedure TNilResultDereferencedTests.ChainedSources;
begin
  // Beide Aufrufe können nil liefern: der innere und der äußere.
  Expect(2, '  mName := AJson.GetValue(''a'').FindValue(''b'').Value;'#10, '  mName: string;'#10);
end;

procedure TNilResultDereferencedTests.GuardsAreSilent;
begin
  // Die Abfrage selbst wird geprüft (dieselbe Quelle steht vorher in einer Prüfung).
  Expect(0, '  if AJson.GetValue(''x'') <> nil then'#10'    mName := AJson.GetValue(''x'').Value;'#10,
    '  mName: string;'#10);
  Expect(0, '  if Assigned(AJson.GetValue(''x'')) and (AJson.GetValue(''x'').Value = ''a'') then'#10 +
    '    Exit;'#10);
  Expect(0, '  if AJson.GetValue(''x'') = nil then'#10'    Exit;'#10 +
    '  mName := AJson.GetValue(''x'').Value;'#10, '  mName: string;'#10);
  Expect(0, '  if not (AJson.GetValue(''x'') is TJSONObject) then'#10'    Exit;'#10 +
    '  mName := AJson.GetValue(''x'').Value;'#10, '  mName: string;'#10);
  // Eine andere Abfrage ist keine Prüfung.
  Expect(1, '  if AJson.GetValue(''y'') <> nil then'#10'    mName := AJson.GetValue(''x'').Value;'#10,
    '  mName: string;'#10);
  // Geprüft wird oft an einer Umwandlung oder einem Alias desselben Objekts.
  Expect(0, '  if not (TJSONObject(AJson).GetValue(''x'') is TJSONObject) then'#10'    Exit;'#10 +
    '  mName := AJson.GetValue(''x'').Value;'#10, '  mName: string;'#10);
  // Jede Klasse hat RTTI: GetType(X.ClassType) liefert nie nil; GetType(PTypeInfo) schon.
  Expect(0, '  mName := mContext.GetType(AJson.ClassType).Name;'#10, '  mName: string;'#10'  mContext: TRttiContext;'#10);
  Expect(1, '  mName := mContext.GetType(TypeInfo(TObject)).Name;'#10, '  mName: string;'#10'  mContext: TRttiContext;'#10);
end;

procedure TNilResultDereferencedTests.RttiGetTypeOfClassNotReported;
const
  cVars = '  mName: string;'#10'  mContext: TRttiContext;'#10;
begin
  Expect(0, '  mName := mContext.GetType(TStringList).Name;'#10, cVars);
  Expect(0, '  mName := mContext.GetType(mClass).Name;'#10, cVars + '  mClass: TClass;'#10);
  // Eine PTypeInfo-Variable kann nil sein und bleibt gemeldet.
  Expect(1, '  mName := mContext.GetType(mInfo).Name;'#10, cVars + '  mInfo: PTypeInfo;'#10);
end;

procedure TNilResultDereferencedTests.GetTypeOfTypeInfoConstantReported;
const
  cVars = '  mName: string;'#10'  mContext: TRttiContext;'#10;
  cBody = '  mName := mContext.GetType(TInfo).Name;'#10;
var
  mSource: string;
  mFound: TArray<TRuleFinding>;
begin
  // #3870: Ein T…-Bezeichner, den der Resolver als Konstante bzw. Funktion kennt, ist kein Klassenname.
  Expect(1, cBody, cVars + 'const'#10'  TInfo = nil;'#10);
  mSource := StringReplace(Fall(cVars, cBody), 'implementation'#10,
    'function TInfo: PTypeInfo;'#10'implementation'#10'function TInfo: PTypeInfo;'#10'begin'#10 +
    '  Result := nil;'#10'end;'#10, []);
  mFound := Findings(mSource);
  Assert.AreEqual(1, Integer(Length(mFound)), Messages(mFound));
  // Positivprobe: ein Klassentyp aus dem Index bleibt still.
  Expect(0, '  mName := mContext.GetType(TButton).Name;'#10, cVars);
end;

procedure TNilResultDereferencedTests.FindComponentStillReported;
begin
  Expect(1, '  TButton(FindComponent(''x'')).Caption := ''y'';'#10);
end;

procedure TNilResultDereferencedTests.VariableGuardsAreSilent;
const
  cVars = '  mName: string;'#10'  mWert: TJSONValue;'#10;
begin
  Expect(0, '  mWert := AJson.GetValue(''x'');'#10'  if mWert <> nil then'#10'    mName := mWert.Value;'#10,
    cVars);
  Expect(0, '  mWert := AJson.GetValue(''x'');'#10'  if Assigned(mWert) then'#10'    mName := mWert.Value;'#10,
    cVars);
  Expect(0, '  mWert := AJson.GetValue(''x'');'#10'  if mWert = nil then'#10'    Exit;'#10 +
    '  mName := mWert.Value;'#10, cVars);
  Expect(0, '  mWert := AJson.GetValue(''x'');'#10'  if not (mWert is TJSONObject) then'#10 +
    '    Exit;'#10'  mName := mWert.Value;'#10, cVars);
  // Neu belegt, weitergereicht, nur im else-Zweig benutzt, außerhalb des Blocks oder Free.
  Expect(0, '  mWert := AJson.GetValue(''x'');'#10'  mWert := nil;'#10'  mName := mWert.Value;'#10, cVars);
  Expect(0, '  mWert := AJson.GetValue(''x'');'#10'  Check(mWert);'#10'  mName := mWert.Value;'#10, cVars);
  Expect(0, '  if mName = '''' then'#10'    mWert := AJson.GetValue(''x'');'#10 +
    '  mName := mWert.Value;'#10, cVars);
  Expect(0, '  mWert := AJson.GetValue(''x'');'#10'  mWert.Free;'#10, cVars);
  Expect(0, '  mWert := AJson.GetValue(''x'');'#10, cVars);
end;

procedure TNilResultDereferencedTests.SilentCases;
begin
  // TryGetValue, GetValue<T> (wirft selbst), die Quelle ohne Zugriff, im try mit except.
  Expect(0, '  if AJson.TryGetValue<string>(''name'', mName) then'#10'    Exit;'#10, '  mName: string;'#10);
  Expect(0, '  mName := AJson.GetValue<string>(''name'');'#10, '  mName: string;'#10);
  Expect(0, '  mWert := AJson.GetValue(''x'');'#10, '  mWert: TJSONValue;'#10);
  Expect(0, '  Check(AJson.GetValue(''x''));'#10);
  Expect(0, '  FindComponent(''a'').Free;'#10);
  Expect(0, '  try'#10'    mName := AJson.GetValue(''x'').Value;'#10'  except'#10'    mName := '''';'#10'  end;'#10,
    '  mName: string;'#10);
  // Im except-Teil schützt das try nicht.
  Expect(1, '  try'#10'    Exit;'#10'  except'#10'    mName := AJson.GetValue(''x'').Value;'#10'  end;'#10,
    '  mName: string;'#10);
  // Unbekannte Namen.
  Expect(0, '  Unknown.GetValue(''x'').Value;'#10);
  Expect(0, '  Foo.FindComponent(''a'').Name;'#10);
end;

procedure TNilResultDereferencedTests.OwnMethodsAreSilent;
begin
  // Eigene Methode gleichen Namens: TMyJson.GetValue, TOwnForm.FindComponent.
  Expect(0, '  mName := AMy.GetValue(''x'').ClassName;'#10, '  mName: string;'#10);
  Assert.AreEqual(0, Integer(Length(Findings(Fall('', '')))));
end;

procedure TNilResultDereferencedTests.WithoutIndex;
var
  mSource: string;
begin
  // Ohne Bibliothek im Index: Der deklarierte Typ des Empfängers nennt die Quelle, FindComponent ohne Empfänger in
  // einer Klasse mit unbekanntem Vorfahren auch.
  mSource := 'unit U;'#10'interface'#10'type'#10'  TFoo = class(TForm)'#10'    procedure Probe(AJson: TJSONObject);'#10 +
    '  end;'#10'  TOwn = class'#10'    function GetValue(const A: string): TObject;'#10'    procedure Run(AJson: TOwn);'#10 +
    '  end;'#10'implementation'#10'procedure TFoo.Probe(AJson: TJSONObject);'#10'begin'#10 +
    '  TButton(FindComponent(''a'')).Caption := ''x'';'#10'  Caption := AJson.GetValue(''n'').Value;'#10 +
    '  Screen.ActiveForm.Caption := ''x'';'#10'end;'#10'procedure TOwn.Run(AJson: TOwn);'#10'begin'#10 +
    '  AJson.GetValue(''n'').ClassName;'#10'end;'#10'end.';
  Assert.AreEqual(3, Integer(Length(TRuleAssert.Findings(TNilResultDereferencedRule.Create, mSource, '', 'U.pas'))),
    Messages(TRuleAssert.Findings(TNilResultDereferencedRule.Create, mSource, '', 'U.pas')));
end;

procedure TNilResultDereferencedTests.NamesInFormAreSilent;
const
  cForm = 'object Form1: TFoo'#13#10'  object btnOk: TButton'#13#10'  end'#13#10'  object pnlMain: TPanel'#13#10 +
    '    object btnInner: TButton'#13#10'    end'#13#10'  end'#13#10'end'#13#10;
  cSource = 'unit U;'#10'interface'#10'type'#10'  TFoo = class(TForm)'#10'    procedure Run;'#10'  end;'#10 +
    'implementation'#10'procedure TFoo.Run;'#10'begin'#10 +
    '  TButton(FindComponent(''btnOk'')).Caption := ''x'';'#10 +
    '  TButton(FindComponent(''BTNINNER'')).Caption := ''x'';'#10 +
    '  TButton(FindComponent(''btnFehlt'')).Caption := ''x'';'#10 +
    '  TButton(FindComponent(''Form1'')).Caption := ''x'';'#10'end;'#10'end.';
var
  mFound: TArray<TRuleFinding>;
begin
  // Namen, die die Formulardatei enthält, liefern sicher eine Komponente; ein fehlender Name und der Name des
  // Formulars selbst (es gehört sich nicht) bleiben Treffer. Ohne Formulardatei melden alle vier.
  mFound := TRuleAssert.FormFindings(TNilResultDereferencedRule.Create, cSource, cForm);
  Assert.AreEqual(2, Integer(Length(mFound)), Messages(mFound));
  Assert.IsTrue(Pos('btnFehlt', Messages(mFound)) > 0, Messages(mFound));
  Assert.IsTrue(Pos('Form1', Messages(mFound)) > 0, Messages(mFound));
  Assert.AreEqual(4, Integer(Length(TRuleAssert.Findings(TNilResultDereferencedRule.Create, cSource, '', 'U.pas'))));
end;

procedure TNilResultDereferencedTests.SourcesOption;
const
  cBody = '  mName := AMy.GetValue(''x'').ClassName;'#10'  mName := AJson.GetValue(''x'').Value;'#10;
begin
  Assert.AreEqual(1, Integer(Length(Findings(Fall('  mName: string;'#10, cBody),
    '{"rules": {"nil-result-dereferenced": {"nilSources": ["TMyJson.GetValue"]}}}'))));
  Assert.AreEqual(2, Integer(Length(Findings(Fall('  mName: string;'#10, cBody),
    '{"rules": {"nil-result-dereferenced": {"nilSources": ["TMyJson.GetValue", "TJSONObject.GetValue"]}}}'))));
  Assert.AreEqual(0, Integer(Length(Findings(Fall('  mName: string;'#10, cBody),
    '{"rules": {"nil-result-dereferenced": {"nilSources": []}}}'))));
end;

procedure TNilResultDereferencedTests.RuleCanBeSwitchedOff;
begin
  Assert.AreEqual(0, Integer(Length(Findings(Fall('  mName: string;'#10, '  mName := AJson.GetValue(''x'').Value;'#10),
    '{"rules": {"nil-result-dereferenced": "off"}}'))));
  Assert.AreEqual(0, Integer(Length(Findings(Fall('  mName: string;'#10, '  mName := AJson.GetValue(''x'').Value;'#10),
    '{"rules": {"nil-result-dereferenced": {"exclude": ["Fall.pas"]}}}'))));
end;

procedure TNilResultDereferencedTests.FixForStringTarget;
var
  mSource, mFixed: string;
  mFound: TArray<TRuleFinding>;
begin
  mSource := Fall('  mName: string;'#10, '  mName := AJson.GetValue(''name'').Value;'#10);
  mFound := Findings(mSource);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(1, Integer(Length(mFound[0].Fixes)));
  Assert.IsFalse(mFound[0].Fixes[0].Safe);
  mFixed := TTextChanges.Apply(mSource, mFound[0].Fixes[0].Edits);
  Assert.IsTrue(Pos('  if not AJson.TryGetValue<string>(''name'', mName) then'#10'    mName := '''';'#10, mFixed) > 0,
    mFixed);
  Assert.AreEqual(0, Integer(Length(Findings(mFixed))));
end;

procedure TNilResultDereferencedTests.NoFixForOtherTargets;
var
  mFound: TArray<TRuleFinding>;
begin
  // Kein String-Ziel, kein Value, keine einfache Zuweisung: keine Korrektur.
  mFound := Findings(Fall('  mCount: Integer;'#10, '  mCount := StrToInt(AJson.GetValue(''name'').Value);'#10));
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(0, Integer(Length(mFound[0].Fixes)));
  mFound := Findings(Fall('  mName: Integer;'#10, '  mName := AJson.GetValue(''name'').Value;'#10));
  Assert.AreEqual(0, Integer(Length(mFound[0].Fixes)));
  mFound := Findings(Fall('', '  FindComponent(''a'').Name;'#10));
  Assert.AreEqual(0, Integer(Length(mFound[0].Fixes)));
end;

procedure TNilResultDereferencedTests.RuleIsRegistered;
begin
  Assert.IsTrue(TRuleAssert.IsBuiltin('nil-result-dereferenced'));
end;

initialization
  TDUnitX.RegisterTestFixture(TNilResultDereferencedTests);

end.
