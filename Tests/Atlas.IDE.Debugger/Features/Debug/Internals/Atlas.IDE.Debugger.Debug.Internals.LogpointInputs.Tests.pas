unit Atlas.IDE.Debugger.Debug.Internals.LogpointInputs.Tests;

// Gemerkte Eingaben der Logpunkte (#583, #2552): je Stelle, unabhängig von der Schreibweise, Suche nach dem Ort.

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
  end;

implementation

uses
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

procedure TAtlasLogpointInputsTests.PutText(const AFileName: string; ALine: Integer; const AText: string;
  ARecord: Boolean);
var
  mInput: TAtlasLogpointInput;
begin
  mInput := Default(TAtlasLogpointInput);
  mInput.Text := AText;
  mInput.RecordValues := ARecord;
  FInputs.Put(AFileName, ALine, mInput);
end;

procedure TAtlasLogpointInputsTests.KeepsInputPerLine;
var
  mInput: TAtlasLogpointInput;
begin
  PutText('C:\App\Kunde.pas', 11, 'alt', False);
  PutText('C:\App\Kunde.pas', 11, 'x={x}', False);
  Assert.IsTrue(FInputs.TryGet('c:/app/KUNDE.pas', 11, mInput), 'Schreibweise egal');
  Assert.AreEqual('x={x}', mInput.Text);
  Assert.IsFalse(FInputs.TryGet('C:\App\Kunde.pas', 12, mInput));
  Assert.AreEqual('', mInput.Text);
end;

procedure TAtlasLogpointInputsTests.RemoveAndClearForget;
var
  mInput: TAtlasLogpointInput;
begin
  PutText('Kunde.pas', 1, 'a', False);
  PutText('Kunde.pas', 2, 'b', False);
  FInputs.Remove('KUNDE.pas', 1);
  Assert.IsFalse(FInputs.TryGet('Kunde.pas', 1, mInput));
  Assert.IsTrue(FInputs.TryGet('Kunde.pas', 2, mInput));
  FInputs.Clear;
  Assert.IsFalse(FInputs.TryGet('Kunde.pas', 2, mInput));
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

initialization
  TDUnitX.RegisterTestFixture(TAtlasLogpointInputsTests);

end.
