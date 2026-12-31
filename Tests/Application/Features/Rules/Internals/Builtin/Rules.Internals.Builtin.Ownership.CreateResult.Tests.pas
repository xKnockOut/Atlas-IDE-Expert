unit Rules.Internals.Builtin.Ownership.CreateResult.Tests;

// Tests der Regel create-result-discarded (#3839): Beispiel aus dem Issue mit Meldung und sicherer Korrektur,
// Klassen ohne Referenzzählung, Prozeduren und Eigenschaften, die Gegenbeispiele (Variable, Umwandlung, Owner,
// Free, Builder-Ketten, Klassen und Interfaces als Ergebnis, Überladungen, unbekannte Klassen, Records, Threads),
// Fälle ohne Korrektur, Abgrenzung zu create-without-assignment und create-to-const-interface-param und die Anmeldung.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TCreateResultDiscardedTests = class
  public
    [Test]
    procedure IssueExampleWithFix;
    [Test]
    procedure PlainClassAndProcedure;
    [Test]
    procedure PropertyAndField;
    [Test]
    procedure NoFixWithoutSingleInterface;
    [Test]
    procedure SilentWithVariableOrCast;
    [Test]
    procedure SilentWhenObjectHasOwner;
    [Test]
    procedure SilentForReleasingAccess;
    [Test]
    procedure SilentForBuilderChains;
    [Test]
    procedure SilentWhenNotSure;
    [Test]
    procedure NoDoubleReportWithNeighbours;
    [Test]
    procedure RuleIsRegistered;
  end;

implementation

uses
  System.SysUtils,
  Rules.Contract,
  Rules.Internals.Builtin,
  Rules.Internals.Builtin.Ownership,
  Rules.Internals.Builtin.Ownership.CreateWithoutAssignment,
  Rules.Internals.Builtin.Ownership.ConstInterfaceArgs,
  Rules.Internals.Builtin.Ownership.CreateResult,
  Atlas.Common.Documents.TextChanges,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Findings.Contract;

const
  cTypes =
    'type'#10 +
    '  IRegel = interface'#10 +
    '    [''{6F1E7E50-3C0B-4C4D-9A77-5B5C2B0D1A02}'']'#10 +
    '    function Name: string;'#10 +
    '    procedure Run;'#10 +
    '  end;'#10 +
    '  IOther = interface'#10 +
    '    [''{6F1E7E50-3C0B-4C4D-9A77-5B5C2B0D1A03}'']'#10 +
    '    function Name: string;'#10 +
    '  end;'#10 +
    '  TRegel = class(TInterfacedObject, IRegel)'#10 +
    '  public'#10 +
    '    function Name: string;'#10 +
    '    procedure Run;'#10 +
    '  end;'#10 +
    '  TBoth = class(TInterfacedObject, IRegel, IOther)'#10 +
    '  public'#10 +
    '    function Name: string;'#10 +
    '    procedure Run;'#10 +
    '  end;'#10 +
    '  TPoint2 = record'#10 +
    '    X: Integer;'#10 +
    '  end;'#10 +
    '  TPlain = class'#10 +
    '  private'#10 +
    '    FTitle: string;'#10 +
    '  public'#10 +
    '    Count: Integer;'#10 +
    '    function Name: string;'#10 +
    '    function Point: TPoint2;'#10 +
    '    function Me: TPlain;'#10 +
    '    function Echo(AValue: Integer): string; overload;'#10 +
    '    function Echo(const AValue: string): string; overload;'#10 +
    '    procedure Run;'#10 +
    '    property Title: string read FTitle write FTitle;'#10 +
    '  end;'#10 +
    '  TOwned = class(TComponent)'#10 +
    '  public'#10 +
    '    function Name: string;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'function TRegel.Name: string;'#10'begin'#10'  Result := '''';'#10'end;'#10 +
    'procedure TRegel.Run;'#10'begin'#10'end;'#10 +
    'function TBoth.Name: string;'#10'begin'#10'  Result := '''';'#10'end;'#10 +
    'procedure TBoth.Run;'#10'begin'#10'end;'#10 +
    'function TPlain.Name: string;'#10'begin'#10'  Result := '''';'#10'end;'#10 +
    'function TPlain.Point: TPoint2;'#10'begin'#10'  Result.X := 1;'#10'end;'#10 +
    'function TPlain.Me: TPlain;'#10'begin'#10'  Result := Self;'#10'end;'#10 +
    'function TPlain.Echo(AValue: Integer): string;'#10'begin'#10'  Result := '''';'#10'end;'#10 +
    'function TPlain.Echo(const AValue: string): string;'#10'begin'#10'  Result := AValue;'#10'end;'#10 +
    'procedure TPlain.Run;'#10'begin'#10'end;'#10 +
    'function TOwned.Name: string;'#10'begin'#10'  Result := '''';'#10'end;'#10;

/// <summary>Unit mit den Typen von oben und der Routine Probe mit den Anweisungen AStatements.</summary>
function Fall(const AVars, AStatements: string): string;
begin
  Result := 'unit Fall;'#10'interface'#10 + cTypes + 'procedure Probe(AOwner: TComponent; var AText: string);'#10 +
    AVars + 'begin'#10 + AStatements + 'end;'#10'end.';
end;

function Findings(const ASource: string): TArray<TRuleFinding>;
begin
  Result := TRuleAssert.Findings(TCreateResultDiscardedRule.Create, ASource, '', 'Fall.pas');
end;

function Messages(const AFound: TArray<TRuleFinding>): string;
begin
  Result := TRuleAssert.NumberedMessages(AFound, ' | ', 0);
end;

function Count(const ASource: string): Integer;
begin
  Result := Length(Findings(ASource));
end;

{ TCreateResultDiscardedTests }

procedure TCreateResultDiscardedTests.IssueExampleWithFix;
var
  mSource, mFixed: string;
  mFound: TArray<TRuleFinding>;
begin
  mSource := Fall('', '  AText := TRegel.Create.Name;'#10);
  mFound := Findings(mSource);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.IsTrue(Pos('TRegel.Create wird nur für diesen Zugriff angelegt', Messages(mFound)) > 0, Messages(mFound));
  Assert.IsTrue(Pos('Zähler bleibt bei 0', Messages(mFound)) > 0, Messages(mFound));
  Assert.AreEqual(1, Integer(Length(mFound[0].Fixes)));
  Assert.IsTrue(mFound[0].Fixes[0].Safe);
  mFixed := TTextChanges.Apply(mSource, mFound[0].Fixes[0].Edits);
  Assert.AreEqual(StringReplace(mSource, 'TRegel.Create.Name', '(TRegel.Create as IRegel).Name', []), mFixed);
  Assert.AreEqual('', Messages(Findings(mFixed)));
  mFound := nil;
end;

procedure TCreateResultDiscardedTests.PlainClassAndProcedure;
var
  mFound: TArray<TRuleFinding>;
begin
  // Klasse ohne Referenzzählung: Meldung ohne Zähler, keine Korrektur.
  mFound := Findings(Fall('', '  AText := TPlain.Create.Name;'#10));
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.IsTrue(Pos('nie freigegeben', Messages(mFound)) > 0, Messages(mFound));
  Assert.AreEqual(0, Pos('Zähler', Messages(mFound)), Messages(mFound));
  Assert.AreEqual(0, Integer(Length(mFound[0].Fixes)));
  // Prozedur: nichts wird zurückgegeben.
  Assert.AreEqual(1, Count(Fall('', '  TPlain.Create.Run;'#10)));
  Assert.AreEqual(1, Count(Fall('', '  TRegel.Create.Run;'#10)));
  mFound := nil;
end;

procedure TCreateResultDiscardedTests.PropertyAndField;
begin
  Assert.AreEqual(1, Count(Fall('', '  AText := TPlain.Create.Title;'#10)));
  Assert.AreEqual(1, Count(Fall('', '  TPlain.Create.Title := AText;'#10)));
  Assert.AreEqual(1, Count(Fall('var'#10'  mCount: Integer;'#10, '  mCount := TPlain.Create.Count;'#10)));
  // Record als Ergebnis ist ein Wert.
  Assert.AreEqual(1, Count(Fall('var'#10'  mPoint: TPoint2;'#10, '  mPoint := TPlain.Create.Point;'#10)));
end;

procedure TCreateResultDiscardedTests.NoFixWithoutSingleInterface;
var
  mFound: TArray<TRuleFinding>;
begin
  // Zwei Interfaces deklarieren Name: Welches gemeint ist, bleibt offen, also keine Korrektur.
  mFound := Findings(Fall('', '  AText := TBoth.Create.Name;'#10));
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(0, Integer(Length(mFound[0].Fixes)));
  // Nur ein Interface hat Run.
  mFound := Findings(Fall('', '  TBoth.Create.Run;'#10));
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(1, Integer(Length(mFound[0].Fixes)));
  mFound := nil;
end;

procedure TCreateResultDiscardedTests.SilentWithVariableOrCast;
begin
  Assert.AreEqual(0, Count(Fall('var'#10'  mRegel: IRegel;'#10, '  mRegel := TRegel.Create;'#10'  AText := mRegel.Name;'#10)));
  Assert.AreEqual(0, Count(Fall('', '  AText := (TRegel.Create as IRegel).Name;'#10)));
  Assert.AreEqual(0, Count(Fall('var'#10'  mPlain: TPlain;'#10,
    '  mPlain := TPlain.Create;'#10'  try'#10'    AText := mPlain.Name;'#10'  finally'#10'    mPlain.Free;'#10'  end;'#10)));
end;

procedure TCreateResultDiscardedTests.SilentWhenObjectHasOwner;
begin
  Assert.AreEqual(0, Count(Fall('', '  AText := TOwned.Create(AOwner).Name;'#10)));
  Assert.AreEqual(0, Count(Fall('', '  AText := TPlain.Create(AOwner).Name;'#10)));
  // Komponente ohne Owner (nil) bleibt ohne Besitzer.
  Assert.AreEqual(1, Count(Fall('', '  AText := TOwned.Create(nil).Name;'#10)));
end;

procedure TCreateResultDiscardedTests.SilentForReleasingAccess;
begin
  Assert.AreEqual(0, Count(Fall('', '  TPlain.Create.Free;'#10)));
  Assert.AreEqual(0, Count(Fall('', '  TPlain.Create.Destroy;'#10)));
  Assert.AreEqual(0, Count(Fall('', '  TPlain.Create.DisposeOf;'#10)));
end;

procedure TCreateResultDiscardedTests.SilentForBuilderChains;
begin
  // Das Mitglied liefert eine Klasse (kann Self sein): Ergebnis wird weiter benutzt oder gespeichert.
  Assert.AreEqual(0, Count(Fall('var'#10'  mPlain: TPlain;'#10, '  mPlain := TPlain.Create.Me;'#10)));
  Assert.AreEqual(0, Count(Fall('', '  AText := TPlain.Create.Me.Name;'#10)));
  Assert.AreEqual(0, Count(Fall('', '  TPlain.Create.Me.Run;'#10)));
end;

procedure TCreateResultDiscardedTests.SilentWhenNotSure;
begin
  // Überladen: Welche Überladung gemeint ist, bleibt offen.
  Assert.AreEqual(0, Count(Fall('', '  AText := TPlain.Create.Echo(1);'#10)));
  // Unbekannte Klasse (Vorfahren nicht bis TObject bekannt), Mitglied unbekannt, Thread.
  Assert.AreEqual(0, Count(Fall('', '  AText := TUnbekannt.Create.Name;'#10)));
  Assert.AreEqual(0, Count(Fall('', '  AText := TPlain.Create.Unbekannt;'#10)));
  Assert.AreEqual(0, Count(Fall('', '  AText := TThread.Create.Name;'#10)));
end;

procedure TCreateResultDiscardedTests.NoDoubleReportWithNeighbours;
var
  mSource: string;
begin
  // create-without-assignment: T.Create als eigene Anweisung; hier endet die Anweisung mit dem Zugriff.
  mSource := Fall('', '  TPlain.Create;'#10);
  Assert.AreEqual(0, Count(mSource));
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TCreateWithoutAssignmentRule.Create,
    mSource, '', 'Fall.pas'))));
  mSource := Fall('', '  TPlain.Create.Run;'#10);
  Assert.AreEqual(1, Count(mSource));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TCreateWithoutAssignmentRule.Create,
    mSource, '', 'Fall.pas'))));
  // create-to-const-interface-param: das Objekt ist Argument, nicht Empfänger.
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TCreateToConstInterfaceParamRule.Create,
    mSource, '', 'Fall.pas'))));
end;

procedure TCreateResultDiscardedTests.RuleIsRegistered;
var
  mRule: IRule;
  mFound: Boolean;
begin
  mFound := False;
  for mRule in BuiltinRules do
  begin
    mFound := mFound or (mRule.Descriptor.Id = cCreateResultDiscardedRuleId);
  end;
  Assert.IsTrue(mFound);
end;

initialization
  TDUnitX.RegisterTestFixture(TCreateResultDiscardedTests);

end.
