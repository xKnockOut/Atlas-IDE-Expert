unit Atlas.IDE.Debugger.Debug.Internals.LogpointInputs.Tests;

// Gemerkte Eingaben der Logpunkte (#583, #2552): je Stelle, unabhängig von der Schreibweise, auch nach
// dem Verschieben der Haltepunkte (#4572), Suche nach dem Ort.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Debugger.Debug.Contract.Logpoint;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasLogpointInputsTests = class
  private
    FInputs: IAtlasLogpointInputs;
    /// <summary>Haltepunkt eines Logpunkts mit dem Text AText, gesetzt in AFileName, Zeile ALine.</summary>
    function PlanOf(const AFileName: string; ALine: Integer; const AText: string): TAtlasLogpointPlan;
    /// <summary>Text der Eingabe zum Haltepunkt PlanOf; '-' ohne.</summary>
    function TextOf(const AFileName: string; ALine: Integer; const AText: string): string;
    /// <summary>Merkt eine Eingabe mit dem Text AText.</summary>
    procedure PutText(const AFileName: string; ALine: Integer; const AText: string; ARecord: Boolean);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure KeepsInputPerLine;
    [Test]
    procedure RemoveAndClearForget;
    [Test]
    procedure RecordedFindsPlaceOfOutput;
    [Test]
    procedure RecordedNeedsRecordValues;
    /// <summary>#4572: Zeilen darüber eingefügt, der erste Logpunkt steht auf der früheren Zeile des zweiten.
    /// </summary>
    [Test]
    procedure MovedLogpointKeepsItsInput;
    [Test]
    procedure ChangingMovedLogpointKeepsTheOther;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Internals.Logpoint,
  Atlas.IDE.Debugger.Debug.Internals.LogpointInputs;

{ TAtlasLogpointInputsTests }

procedure TAtlasLogpointInputsTests.Setup;
begin
  FInputs := TAtlasLogpointInputs.Create;
end;

procedure TAtlasLogpointInputsTests.TearDown;
begin
  FInputs := nil;
end;

function TAtlasLogpointInputsTests.PlanOf(const AFileName: string; ALine: Integer;
  const AText: string): TAtlasLogpointPlan;
begin
  Result := TAtlasLogpoints.Build(TAtlasLogpoints.Parse(AText), '[LOG]', TAtlasLogpoints.PlaceOf(AFileName, ALine),
    '', 0);
end;

function TAtlasLogpointInputsTests.TextOf(const AFileName: string; ALine: Integer; const AText: string): string;
var
  mPlan: TAtlasLogpointPlan;
  mInput: TAtlasLogpointInput;
begin
  Result := '-';
  mPlan := PlanOf(AFileName, ALine, AText);
  if FInputs.TryGet(AFileName, mPlan.LogMessage, mPlan.EvalExpression, mInput) then
  begin
    Result := mInput.Text;
  end;
end;

procedure TAtlasLogpointInputsTests.PutText(const AFileName: string; ALine: Integer; const AText: string;
  ARecord: Boolean);
var
  mInput: TAtlasLogpointInput;
begin
  mInput := Default(TAtlasLogpointInput);
  mInput.Text := AText;
  mInput.RecordValues := ARecord;
  FInputs.Put(AFileName, ALine, mInput, PlanOf(AFileName, ALine, AText));
end;

procedure TAtlasLogpointInputsTests.KeepsInputPerLine;
var
  mOld: TAtlasLogpointPlan;
begin
  PutText('C:\App\Kunde.pas', 11, 'alt', False);
  mOld := PlanOf('C:\App\Kunde.pas', 11, 'alt');
  FInputs.Remove('C:\App\Kunde.pas', mOld.LogMessage, mOld.EvalExpression);
  PutText('C:\App\Kunde.pas', 11, 'x={x}', False);
  Assert.AreEqual('x={x}', TextOf('C:\App\Kunde.pas', 11, 'x={x}'));
  Assert.AreEqual('-', TextOf('C:\App\Kunde.pas', 11, 'alt'), 'ersetzt');
  Assert.AreEqual('-', TextOf('C:\App\Kunde.pas', 12, 'x={x}'));
  Assert.AreEqual('-', TextOf('C:\App\Lager.pas', 11, 'x={x}'));
end;

procedure TAtlasLogpointInputsTests.RemoveAndClearForget;
var
  mPlan: TAtlasLogpointPlan;
begin
  PutText('Kunde.pas', 1, 'a', False);
  PutText('Kunde.pas', 2, 'b', False);
  mPlan := PlanOf('Kunde.pas', 1, 'a');
  FInputs.Remove('KUNDE.pas', mPlan.LogMessage, mPlan.EvalExpression);
  Assert.AreEqual('-', TextOf('Kunde.pas', 1, 'a'));
  Assert.AreEqual('b', TextOf('Kunde.pas', 2, 'b'));
  FInputs.Remove('Kunde.pas', 'fremd', '');
  Assert.AreEqual('b', TextOf('Kunde.pas', 2, 'b'), 'fremder Haltepunkt');
  FInputs.Clear;
  Assert.AreEqual('-', TextOf('Kunde.pas', 2, 'b'));
end;

procedure TAtlasLogpointInputsTests.RecordedFindsPlaceOfOutput;
var
  mInput: TAtlasLogpointInput;
begin
  PutText('Kunde.pas', 11, 'x={x}', True);
  Assert.IsTrue(FInputs.TryRecorded('Kunde.pas:12', mInput), 'Ort zählt ab 1');
  Assert.AreEqual('x={x}', mInput.Text);
  Assert.IsFalse(FInputs.TryRecorded('Kunde.pas:11', mInput));
  Assert.IsFalse(FInputs.TryRecorded('', mInput));
end;

procedure TAtlasLogpointInputsTests.RecordedNeedsRecordValues;
var
  mInput: TAtlasLogpointInput;
begin
  PutText('Kunde.pas', 11, 'x={x}', False);
  Assert.IsFalse(FInputs.TryRecorded('Kunde.pas:12', mInput));
  Assert.AreEqual('', mInput.Text);
end;

procedure TAtlasLogpointInputsTests.MovedLogpointKeepsItsInput;
var
  mFirst: TAtlasLogpointPlan;
begin
  // Der Haltepunkt behält Meldung und Ausdruck; seine Zeile kennt der Speicher nicht mehr.
  PutText('Kunde.pas', 10, 'eins {a}', False);
  PutText('Kunde.pas', 12, 'zwei {b}', False);
  Assert.AreEqual('eins {a}', TextOf('Kunde.pas', 10, 'eins {a}'));
  Assert.AreEqual('zwei {b}', TextOf('Kunde.pas', 12, 'zwei {b}'));
  mFirst := PlanOf('Kunde.pas', 10, 'eins {a}');
  FInputs.Remove('Kunde.pas', mFirst.LogMessage, mFirst.EvalExpression);
  Assert.AreEqual('zwei {b}', TextOf('Kunde.pas', 12, 'zwei {b}'), 'der andere bleibt');
end;

procedure TAtlasLogpointInputsTests.ChangingMovedLogpointKeepsTheOther;
var
  mInput: TAtlasLogpointInput;
begin
  PutText('Kunde.pas', 10, 'eins {a}', False);
  PutText('Kunde.pas', 20, 'zwei {b}', True);
  // Zehn Zeilen eingefügt: Der erste steht jetzt auf der früheren Zeile des zweiten und wird dort geändert.
  PutText('Kunde.pas', 20, 'eins neu {a}', False);
  Assert.AreEqual('eins neu {a}', TextOf('Kunde.pas', 20, 'eins neu {a}'));
  Assert.AreEqual('zwei {b}', TextOf('Kunde.pas', 20, 'zwei {b}'));
  Assert.IsTrue(FInputs.TryRecorded('Kunde.pas:21', mInput), 'zeichnet weiter auf');
  Assert.AreEqual('zwei {b}', mInput.Text);
  // Zeichnen zwei mit diesem Ort auf, gilt der zuletzt gesetzte.
  PutText('Kunde.pas', 20, 'drei {c}', True);
  Assert.IsTrue(FInputs.TryRecorded('Kunde.pas:21', mInput));
  Assert.AreEqual('drei {c}', mInput.Text);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLogpointInputsTests);

end.
