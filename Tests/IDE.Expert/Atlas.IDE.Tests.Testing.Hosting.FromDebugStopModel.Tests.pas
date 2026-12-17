unit Atlas.IDE.Tests.Testing.Hosting.FromDebugStopModel.Tests;

// Dialog „Test aus Haltepunkt“ ohne Steuerelemente (#3990): Zeile eines Werts (Feld, nicht gelesen, TODO, Literal),
// Zeile der Testunit, ob „Soll … werfen“ wählbar ist, die Wahl aus den Feldern und die angehakten Werte.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasStopDialogModelTests = class
  public
    [Test]
    procedure RowShowsLiteralBeforeText;
    [Test]
    procedure FieldRowIsMarked;
    [Test]
    procedure UnreadRowWinsOverTodo;
    [Test]
    procedure TodoRowHidesItsValue;
    [Test]
    procedure UnitLineSaysWhetherItExists;
    [Test]
    procedure RaisesNeedsAnExceptionClass;
    [Test]
    procedure ChoiceDropsExpectedWhenRaising;
    [Test]
    procedure ChoiceKeepsExpectedWhenWorking;
    [Test]
    procedure UnreadRowsAreNeverChosen;
    [Test]
    procedure RowsWithoutCheckKeepTheirChoice;
  end;

implementation

uses
  Atlas.IDE.Tests.Testing.Contract.FromDebugStop,
  Atlas.IDE.Tests.Testing.Hosting.Texts,
  Atlas.IDE.Tests.Testing.Hosting.FromDebugStopModel;

function Row(const AName, ATypeName, AText, ALiteral: string): TAtlasStopValueRow;
begin
  Result := Default(TAtlasStopValueRow);
  Result.Name := AName;
  Result.TypeName := ATypeName;
  Result.Text := AText;
  Result.Literal := ALiteral;
end;

function Description: TAtlasStopDescription;
begin
  Result := Default(TAtlasStopDescription);
  Result.TestUnit := 'Calc.Tests';
  Result.Rows := [Row('A', 'Integer', '3', '3'), Row('B', 'string', '', ''), Row('C', 'Double', '1,5', '1.5')];
  Result.Rows[0].Chosen := True;
  Result.Rows[2].Chosen := True;
end;

function Choice(const AExceptionClass: string): TAtlasStopChoice;
begin
  Result := Default(TAtlasStopChoice);
  Result.ExceptionClass := AExceptionClass;
  Result.Expected := '42';
  Result.MaxArray := 5;
end;

{ TAtlasStopDialogModelTests }

procedure TAtlasStopDialogModelTests.RowShowsLiteralBeforeText;
begin
  Assert.AreEqual('C: Double = 1.5', TAtlasStopDialogModel.RowCaption(Row('C', 'Double', '1,5', '1.5')));
  Assert.AreEqual('S: string = abc', TAtlasStopDialogModel.RowCaption(Row('S', 'string', 'abc', '')),
    'ohne Literal der gelesene Text');
end;

procedure TAtlasStopDialogModelTests.FieldRowIsMarked;
var
  mRow: TAtlasStopValueRow;
begin
  mRow := Row('FCount', 'Integer', '7', '7');
  mRow.Field := True;
  Assert.AreEqual(TAtlasTestsHostingTexts.Fmt(TAtlasTestsHostingTextId.TestsFromDebugField, ['FCount']) +
    ': Integer = 7', TAtlasStopDialogModel.RowCaption(mRow));
end;

procedure TAtlasStopDialogModelTests.UnreadRowWinsOverTodo;
var
  mRow: TAtlasStopValueRow;
begin
  mRow := Row('P', 'TObject', '', 'nil');
  mRow.Todo := True;
  Assert.AreEqual('P: TObject = ' + TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TestsFromDebugUnread),
    TAtlasStopDialogModel.RowCaption(mRow));
end;

procedure TAtlasStopDialogModelTests.TodoRowHidesItsValue;
var
  mRow: TAtlasStopValueRow;
begin
  mRow := Row('P', 'TList', '(TList)', 'nil');
  mRow.Todo := True;
  Assert.AreEqual('P: TList = ' + TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TestsFromDebugTodo),
    TAtlasStopDialogModel.RowCaption(mRow));
end;

procedure TAtlasStopDialogModelTests.UnitLineSaysWhetherItExists;
var
  mDescription: TAtlasStopDescription;
begin
  mDescription := Description;
  Assert.AreEqual(TAtlasTestsHostingTexts.Fmt(TAtlasTestsHostingTextId.TestsFromDebugNewUnit, ['Calc.Tests']),
    TAtlasStopDialogModel.UnitCaption(mDescription));
  mDescription.TestUnitExists := True;
  Assert.AreEqual(TAtlasTestsHostingTexts.Fmt(TAtlasTestsHostingTextId.TestsFromDebugUnit, ['Calc.Tests']),
    TAtlasStopDialogModel.UnitCaption(mDescription));
end;

procedure TAtlasStopDialogModelTests.RaisesNeedsAnExceptionClass;
begin
  Assert.IsFalse(TAtlasStopDialogModel.CanRaise(Choice('')), 'ohne Exception');
  Assert.IsTrue(TAtlasStopDialogModel.CanRaise(Choice('EConvertError')));
end;

procedure TAtlasStopDialogModelTests.ChoiceDropsExpectedWhenRaising;
var
  mChoice: TAtlasStopChoice;
begin
  mChoice := TAtlasStopDialogModel.Choice(Choice('EConvertError'), True, ' 42 ', '  RaisesOnText ');
  Assert.IsTrue(mChoice.Raises);
  Assert.AreEqual('', mChoice.Expected, 'wer wirft, liefert nichts');
  Assert.AreEqual('RaisesOnText', mChoice.TestName);
  Assert.AreEqual('EConvertError', mChoice.ExceptionClass);
  Assert.AreEqual(5, mChoice.MaxArray, 'übrige Felder bleiben');
  // Ohne Exception kann der Knopf nicht gewählt sein, auch wenn er noch als angehakt gilt.
  mChoice := TAtlasStopDialogModel.Choice(Choice(''), True, '42', 'Works');
  Assert.IsFalse(mChoice.Raises);
  Assert.AreEqual('42', mChoice.Expected);
end;

procedure TAtlasStopDialogModelTests.ChoiceKeepsExpectedWhenWorking;
var
  mChoice: TAtlasStopChoice;
begin
  mChoice := TAtlasStopDialogModel.Choice(Choice('EConvertError'), False, ' 7 ', 'Adds');
  Assert.IsFalse(mChoice.Raises);
  Assert.AreEqual('7', mChoice.Expected);
  Assert.AreEqual('Adds', mChoice.TestName);
end;

procedure TAtlasStopDialogModelTests.UnreadRowsAreNeverChosen;
var
  mBefore, mAfter: TAtlasStopDescription;
begin
  mBefore := Description;
  Assert.IsFalse(TAtlasStopDialogModel.CanChoose(mBefore.Rows[1]), 'nicht gelesen');
  Assert.IsTrue(TAtlasStopDialogModel.CanChoose(mBefore.Rows[0]));
  mAfter := TAtlasStopDialogModel.Chosen(mBefore, [False, True, True]);
  Assert.IsFalse(mAfter.Rows[0].Chosen, 'abgewählt');
  Assert.IsFalse(mAfter.Rows[1].Chosen, 'ohne Wert nicht wählbar');
  Assert.IsTrue(mAfter.Rows[2].Chosen);
  // Eigene Kopie: Die Beschreibung des Aufrufers bleibt.
  Assert.IsTrue(mBefore.Rows[0].Chosen, 'Original unverändert');
end;

procedure TAtlasStopDialogModelTests.RowsWithoutCheckKeepTheirChoice;
var
  mAfter: TAtlasStopDescription;
begin
  // Die Liste hat noch nicht alle Zeilen (Fenster nie gezeigt): Die übrigen behalten ihre Wahl.
  mAfter := TAtlasStopDialogModel.Chosen(Description, [False]);
  Assert.AreEqual(3, Integer(Length(mAfter.Rows)));
  Assert.IsFalse(mAfter.Rows[0].Chosen);
  Assert.IsTrue(mAfter.Rows[2].Chosen, 'ohne Haken in der Liste bleibt die Wahl');
  mAfter := TAtlasStopDialogModel.Chosen(Description, [True, True, True, True]);
  Assert.AreEqual(3, Integer(Length(mAfter.Rows)), 'mehr Haken als Zeilen');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasStopDialogModelTests);

end.
