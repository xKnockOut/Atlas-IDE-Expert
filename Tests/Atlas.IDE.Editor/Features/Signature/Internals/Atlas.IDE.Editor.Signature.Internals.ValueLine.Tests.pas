unit Atlas.IDE.Editor.Signature.Internals.ValueLine.Tests;

// Wertezeile des Parameter-Hints (#2584) ohne Fenster: Einträge, die in die Breite passen, „+n“ für den Rest,
// markierter Standardwert und eingesetzter Text bei Mengen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasSignatureValueLineTests = class
  public
    [Test]
    procedure AllValuesFit;
    [Test]
    procedure RestBecomesMore;
    [Test]
    procedure ServerOmittedCountsToMore;
    [Test]
    procedure AtLeastOneValue;
    [Test]
    procedure OtherParameterGivesNothing;
    [Test]
    procedure SetInsertsBrackets;
    [Test]
    procedure DefaultWithAndWithoutPrefix;
    [Test]
    procedure RulesDelegate;
  end;

implementation

uses
  Atlas.IDE.Editor.Signature.Contract,
  Atlas.IDE.Editor.Signature.Providers.Rules,
  Atlas.IDE.Editor.Signature.Internals.ValueLine;

/// <summary>Jedes Zeichen ist 10 Bildpunkte breit.</summary>
function CharWidth: TAtlasSignatureTextWidth;
begin
  Result :=
    function(const AText: string): Integer
    begin
      Result := 10 * Length(AText);
    end;
end;

function Values(const AItems: array of string; AMore: Integer): TAtlasSignatureValues;
var
  mIndex: Integer;
begin
  Result := Default(TAtlasSignatureValues);
  Result.Parameter := 1;
  Result.More := AMore;
  SetLength(Result.Values, Length(AItems));
  for mIndex := 0 to High(AItems) do
  begin
    Result.Values[mIndex] := AItems[mIndex];
  end;
end;

{ TAtlasSignatureValueLineTests }

procedure TAtlasSignatureValueLineTests.AllValuesFit;
var
  mChips: TArray<TAtlasSignatureValueChip>;
begin
  // „True“ + Trenner + „False“ = 40 + 20 + 50.
  mChips := TAtlasSignatureValueLine.Chips(Values(['True', 'False'], 0), 1, 110, 20, CharWidth());
  Assert.AreEqual(2, Integer(Length(mChips)));
  Assert.AreEqual('True', mChips[0].Text);
  Assert.AreEqual('False', mChips[1].Insert);
end;

procedure TAtlasSignatureValueLineTests.RestBecomesMore;
var
  mChips: TArray<TAtlasSignatureValueChip>;
begin
  // „aaa“ (30) passt mit „ +2“ (20 + 20), „bbb“ dazu nicht mehr.
  mChips := TAtlasSignatureValueLine.Chips(Values(['aaa', 'bbb', 'ccc'], 0), 1, 80, 20, CharWidth());
  Assert.AreEqual(2, Integer(Length(mChips)));
  Assert.AreEqual('aaa', mChips[0].Text);
  Assert.AreEqual('+2', mChips[1].Text);
  Assert.AreEqual('', mChips[1].Insert, '„+n“ setzt nichts ein');
end;

procedure TAtlasSignatureValueLineTests.ServerOmittedCountsToMore;
var
  mChips: TArray<TAtlasSignatureValueChip>;
begin
  mChips := TAtlasSignatureValueLine.Chips(Values(['a', 'b'], 5), 1, 1000, 20, CharWidth());
  Assert.AreEqual(3, Integer(Length(mChips)));
  Assert.AreEqual('+5', mChips[2].Text);
end;

procedure TAtlasSignatureValueLineTests.AtLeastOneValue;
var
  mChips: TArray<TAtlasSignatureValueChip>;
begin
  mChips := TAtlasSignatureValueLine.Chips(Values(['Langerwert', 'b'], 0), 1, 10, 20, CharWidth());
  Assert.AreEqual(2, Integer(Length(mChips)));
  Assert.AreEqual('Langerwert', mChips[0].Text);
  Assert.AreEqual('+1', mChips[1].Text);
end;

procedure TAtlasSignatureValueLineTests.OtherParameterGivesNothing;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasSignatureValueLine.Chips(Values(['a'], 0), 0, 1000, 20, CharWidth()))));
  Assert.AreEqual(0, Integer(Length(TAtlasSignatureValueLine.Chips(Values([], 0), 1, 1000, 20, CharWidth()))),
    'ohne Werte');
end;

procedure TAtlasSignatureValueLineTests.SetInsertsBrackets;
var
  mValues: TAtlasSignatureValues;
begin
  mValues := Values(['fsBold'], 0);
  Assert.AreEqual('fsBold', TAtlasSignatureValueLine.InsertText(mValues, 'fsBold'));
  mValues.IsSet := True;
  Assert.AreEqual('[fsBold]', TAtlasSignatureValueLine.InsertText(mValues, 'fsBold'));
  Assert.AreEqual('[fsBold]', TAtlasSignatureValueLine.Chips(mValues, 1, 1000, 20, CharWidth())[0].Insert);
end;

procedure TAtlasSignatureValueLineTests.DefaultWithAndWithoutPrefix;
var
  mValues: TAtlasSignatureValues;
  mChips: TArray<TAtlasSignatureValueChip>;
begin
  Assert.IsTrue(TAtlasSignatureValueLine.IsDefault('TMode.Read', 'Read'));
  Assert.IsTrue(TAtlasSignatureValueLine.IsDefault('Read', 'TMode.Read'));
  Assert.IsTrue(TAtlasSignatureValueLine.IsDefault('read', 'Read'));
  Assert.IsFalse(TAtlasSignatureValueLine.IsDefault('ReadWrite', 'Read'));
  Assert.IsFalse(TAtlasSignatureValueLine.IsDefault('Read', ''), 'ohne Standardwert');
  mValues := Values(['TMode.Read', 'TMode.Write'], 0);
  mValues.DefaultValue := 'Write';
  mChips := TAtlasSignatureValueLine.Chips(mValues, 1, 1000, 20, CharWidth());
  Assert.IsFalse(mChips[0].IsDefault);
  Assert.IsTrue(mChips[1].IsDefault);
end;

procedure TAtlasSignatureValueLineTests.RulesDelegate;
var
  mRules: IAtlasSignatureRules;
begin
  mRules := TAtlasSignatureRules.Create;
  Assert.AreEqual(2, Integer(Length(mRules.ValueChips(Values(['a', 'b'], 0), 1, 1000, 20, CharWidth()))));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSignatureValueLineTests);

end.
