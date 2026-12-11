unit Atlas.Testing.Properties.Tests;

// Test der mitgelieferten Unit Atlas.Testing.Properties (#2629): Erzeuger und Verkleinerer für Ganzzahlen, Zeichen-
// ketten (auch Ersatzpaare und Steuerzeichen), Felder und Auswahllisten; der Lauf mit Startwert, das Verkleinern auf
// den kleinsten Fall und die Meldung, die Atlas im Fenster „Atlas-Tests“ erkennt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasTestingPropertiesTests = class
  public
    [Test]
    procedure SameSeedGivesSameNumbers;
    [Test]
    procedure IntegersStayInRangeAndShrinkToTheSmallestFailure;
    [Test]
    procedure TextShrinksToTheSmallestFailingLength;
    [Test]
    procedure SameSeedRepeatsTheSameCase;
    [Test]
    procedure ShrinkingNeverSplitsASurrogatePair;
    [Test]
    procedure ControlCharactersAreGenerated;
    [Test]
    procedure ArraysShrinkToTheSmallestFailure;
    [Test]
    procedure ChoicesShrinkTowardsTheFirst;
    [Test]
    procedure BooleansShrinkToFalse;
    [Test]
    procedure LiteralsFollowPascalRules;
    [Test]
    procedure ExceptionsCountAsFailures;
    [Test]
    procedure PassingPropertyRunsAllRuns;
    [Test]
    procedure PinnedCaseRunsOnlyThatCase;
    [Test]
    procedure MessageNamesSeedCaseAndMarker;
    [Test]
    procedure MessageInEnglish;
    [Test]
    procedure CheckFailsWithTheMessage;
    [Test]
    procedure GeneratedNamesAreValidAndShrinkValid;
    [Test]
    procedure GeneratedUnitsLookLikeUnits;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Testing.Properties;

type
  /// <summary>Gleicher Typ wie TArray<Integer>; die Umsetzung für FPC liest verschachtelte Typen in Aufrufen nicht.
  /// </summary>
  TIntArray = TArray<Integer>;

const
  cSeed = 4711;

{ TAtlasTestingPropertiesTests }

procedure TAtlasTestingPropertiesTests.SameSeedGivesSameNumbers;
var
  mFirst, mSecond: TPropertyRandom;
  mIndex: Integer;
  mValue: Int64;
begin
  mFirst := TPropertyRandom.Create(cSeed);
  try
    mSecond := TPropertyRandom.Create(cSeed);
    try
      for mIndex := 1 to 20 do
      begin
        Assert.AreEqual(UIntToStr(mFirst.Next), UIntToStr(mSecond.Next), 'dieselbe Folge');
      end;
      Assert.AreEqual(7, Integer(mFirst.Int(7, 7)));
      mValue := mFirst.Int(-3, 3);
      Assert.IsTrue((mValue >= -3) and (mValue <= 3));
    finally
      mSecond.Free;
    end;
  finally
    mFirst.Free;
  end;
end;

procedure TAtlasTestingPropertiesTests.IntegersStayInRangeAndShrinkToTheSmallestFailure;
var
  mOutcome: TPropertyOutcome<Integer>;
  mSeen: Integer;
begin
  mSeen := 0;
  mOutcome := TProperty.Run<Integer>(Gen.Int(-5, 5), 200,
    function(const AValue: Integer): Boolean
    begin
      if (AValue < -5) or (AValue > 5) then
      begin
        Inc(mSeen);
      end;
      Result := True;
    end, cSeed);
  Assert.IsTrue(mOutcome.Passed);
  Assert.AreEqual(0, mSeen, 'Werte außerhalb des Bereichs');
  mOutcome := TProperty.Run<Integer>(Gen.Int(0, 1000), 100,
    function(const AValue: Integer): Boolean
    begin
      Result := AValue < 10;
    end, cSeed);
  Assert.IsFalse(mOutcome.Passed);
  Assert.AreEqual(10, mOutcome.Smallest, 'kleinster Fall');
  Assert.IsTrue(mOutcome.Original >= 10);
  Assert.AreEqual(IntToStr(cSeed), IntToStr(mOutcome.Seed), 'Startwert');
end;

procedure TAtlasTestingPropertiesTests.TextShrinksToTheSmallestFailingLength;
var
  mOutcome: TPropertyOutcome<string>;
begin
  // Absichtlich falsche Eigenschaft: „Länge < 10“. Der kleinste Fall hat genau 10 Zeichen, vereinfacht zu „a“.
  mOutcome := TProperty.Run<string>(Gen.Text(60), 100,
    function(const AValue: string): Boolean
    begin
      Result := Length(AValue) < 10;
    end, cSeed);
  Assert.IsFalse(mOutcome.Passed);
  Assert.AreEqual(10, Integer(Length(mOutcome.Smallest)));
  Assert.AreEqual('aaaaaaaaaa', mOutcome.Smallest);
  Assert.IsTrue(mOutcome.Shrinks > 0, 'verkleinert');
  Assert.IsTrue(Length(mOutcome.Original) >= Length(mOutcome.Smallest));
  Assert.IsTrue(mOutcome.Runs >= 1);
end;

procedure TAtlasTestingPropertiesTests.SameSeedRepeatsTheSameCase;
var
  mFirst, mSecond, mOther: TPropertyOutcome<string>;
  mShorter: TPropertyFunc<string>;
begin
  mShorter :=
    function(const AValue: string): Boolean
    begin
      Result := Length(AValue) < 10;
    end;
  mFirst := TProperty.Run<string>(Gen.Text(60), 100, mShorter, 81723);
  mSecond := TProperty.Run<string>(Gen.Text(60), 100, mShorter, 81723);
  mOther := TProperty.Run<string>(Gen.Text(60), 100, mShorter, 81724);
  Assert.AreEqual(mFirst.Original, mSecond.Original, 'derselbe Startwert, derselbe Fall');
  Assert.AreEqual(mFirst.Runs, mSecond.Runs);
  Assert.AreEqual(mFirst.Shrinks, mSecond.Shrinks);
  Assert.AreNotEqual(mFirst.Original, mOther.Original, 'anderer Startwert, anderer Fall');
end;

procedure TAtlasTestingPropertiesTests.ShrinkingNeverSplitsASurrogatePair;
var
  mOutcome: TPropertyOutcome<string>;
  mIndex: Integer;
  mBroken: Boolean;
  mWithPair: TPropertyFunc<string>;
begin
  mBroken := False;
  // Gilt, solange kein Zeichen außerhalb der BMP (Ersatzpaar) vorkommt; jeder Kandidat muss ganze Paare haben.
  mWithPair :=
    function(const AValue: string): Boolean
    var
      mAt: Integer;
    begin
      for mAt := 1 to Length(AValue) do
      begin
        if (Ord(AValue[mAt]) >= $D800) and (Ord(AValue[mAt]) <= $DBFF) and
          ((mAt = Length(AValue)) or (Ord(AValue[mAt + 1]) < $DC00) or (Ord(AValue[mAt + 1]) > $DFFF)) then
        begin
          mBroken := True;
        end;
        if (Ord(AValue[mAt]) >= $DC00) and (Ord(AValue[mAt]) <= $DFFF) and
          ((mAt = 1) or (Ord(AValue[mAt - 1]) < $D800) or (Ord(AValue[mAt - 1]) > $DBFF)) then
        begin
          mBroken := True;
        end;
      end;
      Result := Pos(Char($D83D), AValue) = 0;
    end;
  mOutcome := TProperty.Run<string>(Gen.Unicode(60), 300, mWithPair, cSeed);
  Assert.IsFalse(mOutcome.Passed, 'Zeichen außerhalb der BMP kommen vor');
  Assert.IsFalse(mBroken, 'ein Ersatzpaar wurde zerrissen');
  Assert.AreEqual(2, Integer(Length(mOutcome.Smallest)), 'ein einziges Paar');
  mIndex := Ord(mOutcome.Smallest[1]);
  Assert.AreEqual($D83D, mIndex);
end;

procedure TAtlasTestingPropertiesTests.ControlCharactersAreGenerated;
var
  mOutcome: TPropertyOutcome<string>;
begin
  mOutcome := TProperty.Run<string>(Gen.Controls(60), 200,
    function(const AValue: string): Boolean
    var
      mChar: Char;
    begin
      Result := True;
      for mChar in AValue do
      begin
        Result := Result and (Ord(mChar) >= 32) and (Ord(mChar) <> 127);
      end;
    end, cSeed);
  Assert.IsFalse(mOutcome.Passed);
  Assert.AreEqual(1, Integer(Length(mOutcome.Smallest)), 'ein Steuerzeichen');
  Assert.IsTrue((Ord(mOutcome.Smallest[1]) < 32) or (Ord(mOutcome.Smallest[1]) = 127));
end;

procedure TAtlasTestingPropertiesTests.ArraysShrinkToTheSmallestFailure;
var
  mOutcome: TPropertyOutcome<TIntArray>;
begin
  mOutcome := TProperty.Run<TIntArray>(Gen.ArrayOf<Integer>(Gen.Int(0, 100), 10), 200,
    function(const AValue: TIntArray): Boolean
    var
      mSum, mItem: Integer;
    begin
      mSum := 0;
      for mItem in AValue do
      begin
        Inc(mSum, mItem);
      end;
      Result := mSum < 100;
    end, cSeed);
  Assert.IsFalse(mOutcome.Passed);
  Assert.AreEqual(1, Integer(Length(mOutcome.Smallest)), 'ein Element genügt');
  Assert.AreEqual(100, mOutcome.Smallest[0]);
  Assert.AreEqual('TArray<Integer>.Create(100)', Gen.ArrayOf<Integer>(Gen.Int).Show(mOutcome.Smallest));
  Assert.AreEqual('nil', Gen.ArrayOf<Integer>(Gen.Int).Show(nil));
end;

procedure TAtlasTestingPropertiesTests.ChoicesShrinkTowardsTheFirst;
var
  mOutcome: TPropertyOutcome<string>;
  mNumbers: TPropertyOutcome<Integer>;
begin
  mOutcome := TProperty.Run<string>(Gen.OneOf(['eins', 'zwei', 'drei']), 100,
    function(const AValue: string): Boolean
    begin
      Result := AValue = 'eins';
    end, cSeed);
  Assert.IsFalse(mOutcome.Passed);
  Assert.AreEqual('zwei', mOutcome.Smallest, 'der erste Wert, der fehlschlägt');
  mNumbers := TProperty.Run<Integer>(Gen.OneOf([5, 7, 9]), 100,
    function(const AValue: Integer): Boolean
    begin
      Result := AValue = 5;
    end, cSeed);
  Assert.IsFalse(mNumbers.Passed);
  Assert.AreEqual(7, mNumbers.Smallest);
end;

procedure TAtlasTestingPropertiesTests.BooleansShrinkToFalse;
var
  mOutcome: TPropertyOutcome<Boolean>;
begin
  mOutcome := TProperty.Run<Boolean>(Gen.Bool, 100,
    function(const AValue: Boolean): Boolean
    begin
      Result := False;
    end, cSeed);
  Assert.IsFalse(mOutcome.Passed);
  Assert.IsFalse(mOutcome.Smallest, 'False ist schon der kleinste Fall');
end;

procedure TAtlasTestingPropertiesTests.LiteralsFollowPascalRules;
begin
  Assert.AreEqual('''''', TPropertyText.Literal(''));
  Assert.AreEqual('''abc''', TPropertyText.Literal('abc'));
  Assert.AreEqual('''it''''s''', TPropertyText.Literal('it''s'));
  Assert.AreEqual('''a''#13#10''b''', TPropertyText.Literal('a'#13#10'b'));
  Assert.AreEqual('#0', TPropertyText.Literal(#0));
  Assert.AreEqual('''ä''', TPropertyText.Literal('ä'));
end;

procedure TAtlasTestingPropertiesTests.ExceptionsCountAsFailures;
var
  mOutcome: TPropertyOutcome<Integer>;
begin
  mOutcome := TProperty.Run<Integer>(Gen.Int(0, 100), 100,
    function(const AValue: Integer): Boolean
    begin
      if AValue > 20 then
      begin
        raise EInvalidOp.Create('zu groß');
      end;
      Result := True;
    end, cSeed);
  Assert.IsFalse(mOutcome.Passed);
  Assert.AreEqual(21, mOutcome.Smallest);
  Assert.AreEqual('EInvalidOp: zu groß', mOutcome.Problem);
end;

procedure TAtlasTestingPropertiesTests.PassingPropertyRunsAllRuns;
var
  mOutcome: TPropertyOutcome<string>;
  mCalls: Integer;
begin
  mCalls := 0;
  mOutcome := TProperty.Run<string>(Gen.Text, 50,
    function(const AValue: string): Boolean
    begin
      Inc(mCalls);
      Result := Pos(#0, AValue) = 0;
    end, cSeed);
  Assert.IsTrue(mOutcome.Passed);
  Assert.AreEqual(50, mCalls);
  Assert.AreEqual(50, mOutcome.Runs);
  Assert.AreEqual(0, mOutcome.Shrinks);
end;

procedure TAtlasTestingPropertiesTests.PinnedCaseRunsOnlyThatCase;
var
  mOutcome: TPropertyOutcome<string>;
  mSeen: string;
  mCalls: Integer;
  mLooksAt: TPropertyFunc<string>;
begin
  mCalls := 0;
  mLooksAt :=
    function(const AValue: string): Boolean
    begin
      Inc(mCalls);
      mSeen := AValue;
      Result := Length(AValue) < 3;
    end;
  TProperty.Pin<string>('abcdef');
  mOutcome := TProperty.Run<string>(Gen.Text, 100, mLooksAt, cSeed);
  Assert.IsTrue(mOutcome.Pinned);
  Assert.IsFalse(mOutcome.Passed);
  Assert.AreEqual(1, mCalls, 'nur der festgehaltene Fall');
  Assert.AreEqual('abcdef', mSeen);
  Assert.AreEqual('abcdef', mOutcome.Smallest, 'ein fester Fall wird nicht verkleinert');
  // Der nächste Lauf ist wieder frei.
  mOutcome := TProperty.Run<string>(Gen.Text, 20, mLooksAt, cSeed);
  Assert.IsFalse(mOutcome.Pinned);
  TProperty.Pin<string>('ab');
  mOutcome := TProperty.Run<string>(Gen.Text, 100, mLooksAt, cSeed);
  Assert.IsTrue(mOutcome.Passed, 'ein bestandener fester Fall besteht');
end;

procedure TAtlasTestingPropertiesTests.MessageNamesSeedCaseAndMarker;
var
  mGen: IGen<string>;
  mOutcome: TPropertyOutcome<string>;
  mMessage, mLast: string;
  mLines: TArray<string>;
begin
  TProperty.English := False;
  mGen := Gen.Text(30);
  mOutcome := TProperty.Run<string>(mGen, 100,
    function(const AValue: string): Boolean
    begin
      Result := Length(AValue) < 3;
    end, 81723);
  mMessage := TProperty.Describe<string>(mGen, mOutcome);
  Assert.IsTrue(mMessage.StartsWith('Eigenschaft verletzt nach '), mMessage);
  Assert.IsTrue(mMessage.Contains('Startwert 81723 (zum Wiederholen)'), mMessage);
  mLines := mMessage.Split([#10]);
  mLast := mLines[High(mLines)];
  Assert.IsTrue(mLast.StartsWith('##atlas-property seed=81723 runs='), mLast);
  Assert.IsTrue(mLast.Contains(' pinned=0 type=string case=''aaa'''), mLast);
end;

procedure TAtlasTestingPropertiesTests.MessageInEnglish;
var
  mGen: IGen<Integer>;
  mOutcome: TPropertyOutcome<Integer>;
  mMessage: string;
begin
  TProperty.English := True;
  try
    mGen := Gen.Int(0, 100);
    mOutcome := TProperty.Run<Integer>(mGen, 100,
      function(const AValue: Integer): Boolean
      begin
        Result := AValue < 7;
      end, 55);
    mMessage := TProperty.Describe<Integer>(mGen, mOutcome);
    Assert.IsTrue(mMessage.StartsWith('Property violated after '), mMessage);
    Assert.IsTrue(mMessage.Contains('Seed 55 (to repeat)'), mMessage);
    Assert.IsTrue(mMessage.Contains('##atlas-property seed=55 '), mMessage);
    Assert.IsTrue(mMessage.EndsWith(' type=Integer case=7'), mMessage);
  finally
    TProperty.English := False;
  end;
end;

procedure TAtlasTestingPropertiesTests.CheckFailsWithTheMessage;
var
  mFailed: Boolean;
  mMessage: string;
begin
  mFailed := False;
  try
    TProperty.Check<Integer>(Gen.Int(0, 100), 100,
      function(const AValue: Integer): Boolean
      begin
        Result := AValue < 50;
      end, cSeed);
  except
    on mError: Exception do
    begin
      mFailed := True;
      mMessage := mError.Message;
    end;
  end;
  Assert.IsTrue(mFailed, 'Check meldet den Fehlschlag');
  Assert.IsTrue(mMessage.Contains('##atlas-property seed=4711 '), mMessage);
  Assert.IsTrue(mMessage.EndsWith(' type=Integer case=50'), mMessage);
  TProperty.Check<Integer>(Gen.Int(0, 100), 50,
    function(const AValue: Integer): Boolean
    begin
      Result := AValue <= 100;
    end, cSeed);
end;

procedure TAtlasTestingPropertiesTests.GeneratedNamesAreValidAndShrinkValid;
var
  mOutcome: TPropertyOutcome<string>;
begin
  mOutcome := TProperty.Run<string>(Gen.PascalIdent, 300,
    function(const AValue: string): Boolean
    begin
      Result := TPropertyPascal.IsIdent(AValue);
    end, cSeed);
  Assert.IsTrue(mOutcome.Passed, 'jeder erzeugte Name ist gültig');
  mOutcome := TProperty.Run<string>(Gen.PascalIdent, 300,
    function(const AValue: string): Boolean
    begin
      Result := Length(AValue) < 4;
    end, cSeed);
  Assert.IsFalse(mOutcome.Passed);
  Assert.AreEqual(4, Integer(Length(mOutcome.Smallest)));
  Assert.IsTrue(TPropertyPascal.IsIdent(mOutcome.Smallest), 'auch der verkleinerte Name ist gültig');
end;

procedure TAtlasTestingPropertiesTests.GeneratedUnitsLookLikeUnits;
var
  mOutcome: TPropertyOutcome<string>;
begin
  mOutcome := TProperty.Run<string>(Gen.UnitText, 100,
    function(const AValue: string): Boolean
    begin
      Result := AValue.StartsWith('unit U') and AValue.Contains('interface') and AValue.Contains('implementation') and
        AValue.Contains('end.');
    end, cSeed);
  Assert.IsTrue(mOutcome.Passed, mOutcome.Smallest);
  mOutcome := TProperty.Run<string>(Gen.Expression, 100,
    function(const AValue: string): Boolean
    begin
      Result := AValue <> '';
    end, cSeed);
  Assert.IsTrue(mOutcome.Passed, mOutcome.Smallest);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTestingPropertiesTests);

end.
