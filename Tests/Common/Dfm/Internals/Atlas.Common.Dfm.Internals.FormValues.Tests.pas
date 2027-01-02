unit Atlas.Common.Dfm.Internals.FormValues.Tests;

// Tests für die Werte einer Formulardatei (#2583): Vergleich nach Wert statt Schreibweise und lesbare Anzeige.

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests für TDfmFormValue und TDfmComparableValue.</summary>
  [TestFixture]
  TDfmFormValueTests = class
  public
    /// <summary>Umbrüche und Einrückung zählen nicht, Leerraum in Texten schon.</summary>
    [Test]
    procedure IgnoresLineBreaksOutsideTexts;
    /// <summary>Gleitkommawerte nach Wert, bis zur Genauigkeit der Schreibweise von Delphi.</summary>
    [Test]
    procedure ComparesFloatsByValue;
    /// <summary>Kennbuchstaben, Ganzzahlen und Bezeichner vergleicht der Text.</summary>
    [Test]
    procedure ComparesOtherValuesAsText;
    /// <summary>Größe von Binärdaten in Bytes.</summary>
    [Test]
    procedure CountsBytesOfData;
    /// <summary>Literale, Zeichencodes und Fortsetzungen werden ein Literal.</summary>
    [Test]
    procedure JoinsLiterals;
    /// <summary>Steuerzeichen, feste Leerzeichen und Zeichen ohne Breite bleiben Codes.</summary>
    [Test]
    procedure KeepsInvisibleCharactersAsCodes;
    /// <summary>Listen mit einer Zeile je Eintrag, auch mit Fortsetzungen darin.</summary>
    [Test]
    procedure ShowsListsLineByLine;
    /// <summary>Zahlen, Bezeichner, Mengen und leere Kollektionen bleiben, Binärdaten werden ihre Größe.</summary>
    [Test]
    procedure ShowsOtherValuesUnchanged;
    /// <summary>Unvollständige Werte enden ohne Fehler.</summary>
    [Test]
    procedure SurvivesBrokenValues;
    /// <summary>Zeichencode und Zeichen, Fortsetzung und ein Literal sind derselbe Text (#4605).</summary>
    [Test]
    procedure ComparesTextsByContent;
  end;

implementation

uses
  Atlas.Common.Dfm.Internals.FormValues;

{ TDfmFormValueTests }

procedure TDfmFormValueTests.IgnoresLineBreaksOutsideTexts;
begin
  Assert.IsTrue(TDfmFormValue.Same('('#13#10'  ''a'''#13#10'  ''b'')', '('#10'''a'' ''b'')'));
  Assert.IsTrue(TDfmFormValue.Same('{'#13#10'  0011'#13#10'  22}', '{001122}'));
  Assert.IsFalse(TDfmFormValue.Same('''a  b''', '''a b'''));
end;

procedure TDfmFormValueTests.ComparesFloatsByValue;
begin
  Assert.IsTrue(TDfmFormValue.Same('24.000000000000000000', '24'));
  Assert.IsTrue(TDfmFormValue.Same('10.300000190734860000', '10.300000190734863'));
  Assert.IsTrue(TDfmFormValue.Same('-0.500000000000000000', '-0.5'));
  Assert.IsTrue(TDfmFormValue.Same('0.000000000033333333', '3.33333333333333E-11'), '18 Nachkommastellen');
  Assert.IsFalse(TDfmFormValue.Same('0.000000000033333333', '0.000000000033333334'));
  Assert.IsFalse(TDfmFormValue.Same('10.300000190734860000', '10.300000190734870000'));
  Assert.IsFalse(TDfmFormValue.Same('24.000000000000000000', '-24'));
end;

procedure TDfmFormValueTests.ComparesOtherValuesAsText;
begin
  Assert.IsFalse(TDfmFormValue.Same('9007199254740993', '9007199254740992'));
  Assert.IsFalse(TDfmFormValue.Same('0.5s', '0.5'));
  Assert.IsFalse(TDfmFormValue.Same('''1.0''', '''1.00'''));
  Assert.IsFalse(TDfmFormValue.Same('Form1.Edit1', 'Form1.Edit2'));
  Assert.IsTrue(TDfmFormValue.Same('', ''));
end;

procedure TDfmFormValueTests.CountsBytesOfData;
begin
  Assert.AreEqual(3, TDfmFormValue.DataSize('{'#13#10'  0011'#13#10'  22}'));
  Assert.AreEqual(0, TDfmFormValue.DataSize('{}'));
  Assert.IsTrue(TDfmFormValue.IsData('{00}'));
  Assert.IsFalse(TDfmFormValue.IsData(''));
  Assert.IsTrue(TDfmFormValue.IsCollection('<>'));
  Assert.IsFalse(TDfmFormValue.IsCollection('''<'''));
end;

procedure TDfmFormValueTests.JoinsLiterals;
begin
  Assert.AreEqual('''L' + #$00F6 + 'schen''', TDfmFormValue.DisplayText('''L''#246''schen'''));
  Assert.AreEqual('''L' + #$00F6 + 'schen''', TDfmFormValue.DisplayText('''L''#$F6''schen'''));
  Assert.AreEqual('''' + #$20AC + '''', TDfmFormValue.DisplayText('#8364'));
  Assert.AreEqual('''erster zweiter''', TDfmFormValue.DisplayText('''erster '' +'#13#10'      ''zweiter'''));
  Assert.AreEqual('''Kai''''s''', TDfmFormValue.DisplayText('''Kai''#39''s'''));
  Assert.AreEqual('''Kai''''s''', TDfmFormValue.DisplayText('''Kai''''s'''));
  Assert.AreEqual('''''', TDfmFormValue.DisplayText(''''''));
end;

procedure TDfmFormValueTests.KeepsInvisibleCharactersAsCodes;
begin
  Assert.AreEqual('''a''#13#10''b''', TDfmFormValue.DisplayText('''a''#13#10''b'''));
  Assert.AreEqual('''a''#160''b''', TDfmFormValue.DisplayText('''a''#160''b'''));
  Assert.AreEqual('#8203', TDfmFormValue.DisplayText('#8203'));
end;

procedure TDfmFormValueTests.ShowsListsLineByLine;
begin
  Assert.AreEqual('('#13#10'''eins'''#13#10'''zwei drei'')',
    TDfmFormValue.DisplayText('('#13#10'      ''eins'''#13#10'      ''zwei '' +'#13#10'      ''drei'')'));
  Assert.AreEqual('('#13#10'0'#13#10'10)', TDfmFormValue.DisplayText('('#13#10'      0'#13#10'      10)'));
  Assert.AreEqual('(''a'' ''b'')', TDfmFormValue.DisplayText('(''a''  ''b'')'));
end;

procedure TDfmFormValueTests.ShowsOtherValuesUnchanged;
begin
  Assert.AreEqual('24.5', TDfmFormValue.DisplayText('24.5'));
  Assert.AreEqual('[akLeft, akTop]', TDfmFormValue.DisplayText('[akLeft, akTop]'));
  Assert.AreEqual('<>', TDfmFormValue.DisplayText('<>'));
  Assert.AreEqual('{4}', TDfmFormValue.DisplayText('{'#13#10'  00112233}'));
  Assert.AreEqual('', TDfmFormValue.DisplayText(''));
end;

procedure TDfmFormValueTests.SurvivesBrokenValues;
begin
  Assert.AreEqual('''offen''', TDfmFormValue.DisplayText('''offen'));
  Assert.AreEqual('''a''', TDfmFormValue.DisplayText('''a'' +'));
  Assert.AreEqual('''?''', TDfmFormValue.DisplayText('#'));
  Assert.IsFalse(TDfmFormValue.Same('-', '-.'));
end;

procedure TDfmFormValueTests.ComparesTextsByContent;
begin
  Assert.IsTrue(TDfmFormValue.Same('''L''#246''schen''', '''L' + #$00F6 + 'schen'''));
  Assert.IsTrue(TDfmFormValue.Same('''L''#246''schen''', '''L''#$F6''schen'''));
  Assert.IsTrue(TDfmFormValue.Same('''Kai''#39''s''', '''Kai''''s'''));
  Assert.IsTrue(TDfmFormValue.Same('''erster '' +'#13#10'  ''zweiter''', '''erster zweiter'''));
  Assert.IsTrue(TDfmFormValue.Same('('#13#10'  #228'#13#10'  ''b'')', '( ''' + #$00E4 + ''' ''b'')'), 'Liste');
  Assert.IsFalse(TDfmFormValue.Same('''a'' ''b''', '''ab'''), 'zwei Einträge');
  Assert.IsFalse(TDfmFormValue.Same('''L''#246''schen''', '''Loeschen'''));
  Assert.IsFalse(TDfmFormValue.Same('''#246''', '#246'), 'Text mit dem Zeichencode');
end;

initialization
  TDUnitX.RegisterTestFixture(TDfmFormValueTests);

end.
