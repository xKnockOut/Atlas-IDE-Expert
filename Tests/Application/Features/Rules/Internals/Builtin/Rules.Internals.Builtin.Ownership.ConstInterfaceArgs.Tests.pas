unit Rules.Internals.Builtin.Ownership.ConstInterfaceArgs.Tests;

// Tests der Regel create-to-const-interface-param (#3324): Beispiel aus dem Issue mit Meldung und sicherer Korrektur,
// Methoden und Überladungen, die Gegenbeispiele (Variable, Umwandlung, Parameter ohne const, Klasse ohne
// Referenzzählung, Parameter von Klassentyp), Fälle ohne Korrektur, Namenswahl und die Anmeldung.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TCreateToConstInterfaceParamTests = class
  public
    [Test]
    procedure IssueExampleWithFix;
    [Test]
    procedure MethodCall;
    [Test]
    procedure Overloads;
    [Test]
    procedure SilentCases;
    [Test]
    procedure NoFixWithoutBlock;
    [Test]
    procedure VariableNameIsFree;
    [Test]
    procedure RuleIsRegistered;
  end;

implementation

uses
  System.SysUtils,
  Rules.Contract,
  Rules.Internals.Builtin,
  Rules.Internals.Builtin.Ownership.ConstInterfaceArgs,
  Atlas.Common.Documents.TextChanges,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Findings.Contract;

const
  cTypes =
    'type'#10 +
    '  ICheckToken = interface'#10 +
    '    [''{6F1E7E50-3C0B-4C4D-9A77-5B5C2B0D1A01}'']'#10 +
    '    procedure Cancel;'#10 +
    '  end;'#10 +
    '  TCheckToken = class(TInterfacedObject, ICheckToken)'#10 +
    '  public'#10 +
    '    procedure Cancel;'#10 +
    '  end;'#10 +
    '  TOwnCount = class(TObject, ICheckToken)'#10 +
    '  public'#10 +
    '    function _AddRef: Integer; stdcall;'#10 +
    '    function _Release: Integer; stdcall;'#10 +
    '    procedure Cancel;'#10 +
    '  end;'#10 +
    '  TWorker = class'#10 +
    '  public'#10 +
    '    procedure Run(const AToken: ICheckToken);'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'var'#10'  GToken: ICheckToken;'#10 +
    'procedure TCheckToken.Cancel;'#10'begin'#10'end;'#10 +
    'function TOwnCount._AddRef: Integer;'#10'begin'#10'  Result := 1;'#10'end;'#10 +
    'function TOwnCount._Release: Integer;'#10'begin'#10'  Result := 1;'#10'end;'#10 +
    'procedure TOwnCount.Cancel;'#10'begin'#10'end;'#10 +
    'procedure TWorker.Run(const AToken: ICheckToken);'#10'begin'#10'end;'#10 +
    'procedure CheckFile(const AFile: string; const AToken: ICheckToken);'#10'begin'#10'end;'#10 +
    'procedure CheckValue(const AFile: string; AToken: ICheckToken);'#10'begin'#10'end;'#10 +
    'procedure CheckKeep(const AFile: string; const AToken: ICheckToken);'#10'begin'#10'  GToken := AToken;'#10'end;'#10 +
    'procedure CheckForward(const AFile: string; const AToken: ICheckToken);'#10'begin'#10'  CheckFile(AFile, AToken);'#10'end;'#10 +
    'procedure CheckRead(const AFile: string; const AToken: ICheckToken);'#10'begin'#10'  AToken.Cancel;'#10'end;'#10 +
    'procedure CheckClass(const AFile: string; const AToken: TCheckToken);'#10'begin'#10'end;'#10;

/// <summary>Unit mit den Typen und Routinen von oben und der Routine Probe mit den Anweisungen AStatements.</summary>
function Fall(const AVars, AStatements: string): string;
begin
  Result := 'unit Fall;'#10'interface'#10 + cTypes + 'procedure Probe(AWorker: TWorker; const AFile: string);'#10 +
    AVars + 'begin'#10 + AStatements + 'end;'#10'end.';
end;

function Findings(const ASource: string): TArray<TRuleFinding>;
begin
  Result := TRuleAssert.Findings(TCreateToConstInterfaceParamRule.Create, ASource, '', 'Fall.pas');
end;

function Messages(const AFound: TArray<TRuleFinding>): string;
begin
  Result := TRuleAssert.NumberedMessages(AFound, ' | ', 0);
end;

function Count(const ASource: string): Integer;
begin
  Result := Length(Findings(ASource));
end;

{ TCreateToConstInterfaceParamTests }

procedure TCreateToConstInterfaceParamTests.IssueExampleWithFix;
var
  mSource, mFixed: string;
  mFound: TArray<TRuleFinding>;
begin
  mSource := Fall('', '  CheckFile(AFile, TCheckToken.Create);'#10);
  mFound := Findings(mSource);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.IsTrue(Pos('TCheckToken.Create geht an den const-Parameter AToken (ICheckToken)', Messages(mFound)) > 0,
    Messages(mFound));
  Assert.AreEqual(1, Integer(Length(mFound[0].Fixes)));
  Assert.IsTrue(mFound[0].Fixes[0].Safe);
  mFixed := TTextChanges.Apply(mSource, mFound[0].Fixes[0].Edits);
  Assert.AreEqual(StringReplace(mSource, '  CheckFile(AFile, TCheckToken.Create);'#10,
    '  var mCheckToken: ICheckToken := TCheckToken.Create;'#10'  CheckFile(AFile, mCheckToken);'#10, []), mFixed);
  Assert.AreEqual('', Messages(Findings(mFixed)));
  mFound := nil;
end;

procedure TCreateToConstInterfaceParamTests.MethodCall;
begin
  Assert.AreEqual(1, Count(Fall('', '  AWorker.Run(TCheckToken.Create);'#10)));
end;

procedure TCreateToConstInterfaceParamTests.Overloads;
const
  cOverloads =
    'procedure Use(const AToken: ICheckToken); overload;'#10'begin'#10'end;'#10 +
    'procedure Use(const AToken: ICheckToken; ACount: Integer); overload;'#10'begin'#10'end;'#10;
  cMixed =
    'procedure Mix(const AToken: ICheckToken); overload;'#10'begin'#10'end;'#10 +
    'procedure Mix(AToken: TObject); overload;'#10'begin'#10'end;'#10;
var
  mSource: string;
begin
  // Beide Überladungen haben an dieser Stelle einen const-Interface-Parameter.
  mSource := StringReplace(Fall('', '  Use(TCheckToken.Create);'#10'  Use(TCheckToken.Create, 2);'#10),
    'procedure Probe(AWorker', cOverloads + 'procedure Probe(AWorker', []);
  Assert.AreEqual(2, Count(mSource));
  // Eine Überladung nimmt ein Objekt: Welche gemeint ist, bleibt offen.
  mSource := StringReplace(Fall('', '  Mix(TCheckToken.Create);'#10),
    'procedure Probe(AWorker', cMixed + 'procedure Probe(AWorker', []);
  Assert.AreEqual(0, Count(mSource));
end;

procedure TCreateToConstInterfaceParamTests.SilentCases;
begin
  // Schon ein Interface (Variable), Umwandlung, Parameter ohne const, Parameter von Klassentyp.
  Assert.AreEqual(0, Count(Fall('var'#10'  mToken: ICheckToken;'#10, '  CheckFile(AFile, mToken);'#10)));
  Assert.AreEqual(0, Count(Fall('', '  CheckFile(AFile, TCheckToken.Create as ICheckToken);'#10)));
  Assert.AreEqual(0, Count(Fall('', '  CheckValue(AFile, TCheckToken.Create);'#10)));
  Assert.AreEqual(0, Count(Fall('', '  CheckClass(AFile, TCheckToken.Create);'#10)));
  // Die Routine hält das Interface (Feld oder Variable) oder gibt es weiter: Dort zählt die Referenz.
  Assert.AreEqual(0, Count(Fall('', '  CheckKeep(AFile, TCheckToken.Create);'#10)));
  Assert.AreEqual(0, Count(Fall('', '  CheckForward(AFile, TCheckToken.Create);'#10)));
  // Nur gelesen: Leck.
  Assert.AreEqual(1, Count(Fall('', '  CheckRead(AFile, TCheckToken.Create);'#10)));
  // Eigene Zählung: kein Nachfahre von TInterfacedObject ohne _AddRef.
  Assert.AreEqual(0, Count(Fall('', '  CheckFile(AFile, TOwnCount.Create);'#10)));
  // Unbekannte Routine, andere Aufrufe mit Create.
  Assert.AreEqual(0, Count(Fall('', '  Unbekannt(AFile, TCheckToken.Create);'#10)));
  Assert.AreEqual(0, Count(Fall('var'#10'  mToken: TCheckToken;'#10, '  mToken := TCheckToken.Create;'#10'  mToken.Free;'#10)));
end;

procedure TCreateToConstInterfaceParamTests.NoFixWithoutBlock;
var
  mFound: TArray<TRuleFinding>;
begin
  // Der Aufruf steht allein hinter then: Eine Variable davor änderte den Ablauf; gemeldet wird trotzdem.
  mFound := Findings(Fall('', '  if AFile <> '''' then'#10'    CheckFile(AFile, TCheckToken.Create);'#10));
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(0, Integer(Length(mFound[0].Fixes)));
  mFound := nil;
end;

procedure TCreateToConstInterfaceParamTests.VariableNameIsFree;
var
  mSource, mFixed: string;
  mFound: TArray<TRuleFinding>;
begin
  mSource := Fall('var'#10'  mCheckToken: Integer;'#10, '  mCheckToken := 1;'#10'  CheckFile(AFile, TCheckToken.Create);'#10);
  mFound := Findings(mSource);
  Assert.AreEqual(1, Integer(Length(mFound)));
  mFixed := TTextChanges.Apply(mSource, mFound[0].Fixes[0].Edits);
  Assert.IsTrue(Pos('var mCheckToken2: ICheckToken := TCheckToken.Create;', mFixed) > 0, mFixed);
  // Pascal unterscheidet Groß- und Kleinschreibung nicht (#4588).
  mSource := mSource.Replace('mCheckToken', 'mchecktoken');
  mFound := Findings(mSource);
  Assert.AreEqual(1, Integer(Length(mFound)));
  mFixed := TTextChanges.Apply(mSource, mFound[0].Fixes[0].Edits);
  Assert.IsTrue(Pos('var mCheckToken2: ICheckToken := TCheckToken.Create;', mFixed) > 0, mFixed);
  mFound := nil;
end;

procedure TCreateToConstInterfaceParamTests.RuleIsRegistered;
var
  mRule: IRule;
  mFound: Boolean;
begin
  mFound := False;
  for mRule in BuiltinRules do
  begin
    mFound := mFound or (mRule.Descriptor.Id = cCreateToConstInterfaceParamRuleId);
  end;
  Assert.IsTrue(mFound);
end;

initialization
  TDUnitX.RegisterTestFixture(TCreateToConstInterfaceParamTests);

end.
