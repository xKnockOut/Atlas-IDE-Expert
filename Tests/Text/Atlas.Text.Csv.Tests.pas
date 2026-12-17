unit Atlas.Text.Csv.Tests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TTextCsvTests = class
  public
    [Test]
    procedure PlainCellUnchanged;
    [Test]
    procedure QuotesSeparatorQuoteAndBreak;
    /// <summary>Mit anderem Trenner (#3886): nur dieser Trenner erzwingt Anführungszeichen.</summary>
    [Test]
    procedure QuotesOnlyTheGivenSeparator;
    /// <summary>Zeile aus Feldern: leere Felder bleiben leer, Umlaute unverändert.</summary>
    [Test]
    procedure RowJoinsEscapedCells;
    /// <summary>Trenner aus der Einstellung, sonst das Listentrennzeichen des Systems, sonst Semikolon.</summary>
    [Test]
    procedure SeparatorFromSettingOrSystem;
    /// <summary>Gespeicherter Trenner: ein Zeichen oder \t, sonst leer (Vorgabe).</summary>
    [Test]
    procedure NormalizedSeparatorKeepsOneCharacter;
    /// <summary>Ein einzelnes LF oder CR genügt für Anführungszeichen, nicht erst CR LF (Mutationslauf, #3990).
    /// </summary>
    [Test]
    procedure QuotesALoneLineFeedOrCarriageReturn;
  end;

implementation

uses
  Atlas.Text.Csv;

{ TTextCsvTests }

procedure TTextCsvTests.PlainCellUnchanged;
begin
  Assert.AreEqual('TKunde, TAuftrag', TTextCsv.Cell('TKunde, TAuftrag'));
  Assert.AreEqual('', TTextCsv.Cell(''));
end;

procedure TTextCsvTests.QuotesSeparatorQuoteAndBreak;
begin
  Assert.AreEqual('"a;b"', TTextCsv.Cell('a;b'));
  Assert.AreEqual('"sagt ""ja"""', TTextCsv.Cell('sagt "ja"'));
  Assert.AreEqual('"a'#13#10'b"', TTextCsv.Cell('a'#13#10'b'));
end;

procedure TTextCsvTests.QuotesOnlyTheGivenSeparator;
begin
  Assert.AreEqual('"a,b"', TTextCsv.Cell('a,b', ','));
  Assert.AreEqual('a;b', TTextCsv.Cell('a;b', ','));
  Assert.AreEqual('"a'#9'b"', TTextCsv.Cell('a'#9'b', #9));
  Assert.AreEqual('"x""y"', TTextCsv.Cell('x"y', ','));
end;

procedure TTextCsvTests.RowJoinsEscapedCells;
begin
  Assert.AreEqual('Größe;;"a;b";Müller', TTextCsv.Row(TArray<string>.Create('Größe', '', 'a;b', 'Müller'), ';'));
  Assert.AreEqual('a,"b,c",', TTextCsv.Row(TArray<string>.Create('a', 'b,c', ''), ','));
  Assert.AreEqual('', TTextCsv.Row(nil, ';'));
end;

procedure TTextCsvTests.SeparatorFromSettingOrSystem;
begin
  Assert.AreEqual(',', string(TTextCsv.Separator(' , ', ';')));
  Assert.AreEqual(';', string(TTextCsv.Separator('', ';')));
  Assert.AreEqual(',', string(TTextCsv.Separator('  ', ',')));
  Assert.AreEqual(';', string(TTextCsv.Separator('', #0)));
  Assert.AreEqual(#9, string(TTextCsv.Separator('\t', ',')));
end;

procedure TTextCsvTests.NormalizedSeparatorKeepsOneCharacter;
begin
  Assert.AreEqual(',', TTextCsv.NormalizedSeparator(' , '));
  Assert.AreEqual('', TTextCsv.NormalizedSeparator(''));
  Assert.AreEqual('', TTextCsv.NormalizedSeparator('ab'));
  Assert.AreEqual('', TTextCsv.NormalizedSeparator('"'));
  Assert.AreEqual('\t', TTextCsv.NormalizedSeparator(' \T '));
end;

procedure TTextCsvTests.QuotesALoneLineFeedOrCarriageReturn;
begin
  Assert.AreEqual('"a'#10'b"', TTextCsv.Cell('a'#10'b'));
  Assert.AreEqual('"a'#13'b"', TTextCsv.Cell('a'#13'b'));
end;

initialization
  TDUnitX.RegisterTestFixture(TTextCsvTests);

end.
