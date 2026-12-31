unit Atlas.Common.Dfm.SqlText.Tests;

// Tests für den SQL-Text der Datenbank-Schnellbefehle (#302).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TSqlTextTests = class
  public
    [Test]
    procedure ParamsInOrder;
    [Test]
    procedure LayoutBreaksBeforeClauses;
    [Test]
    procedure SqlFromSource;
    [Test]
    procedure SqlFromForm;
    [Test]
    procedure AssignedAndMissing;
    [Test]
    procedure QuotedEndFindsClosingChar;
    [Test]
    procedure ParamsIgnoreBlockComments;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Dfm.SqlText;

function Joined(const AItems: TArray<string>): string;
begin
  Result := string.Join('|', AItems);
end;

{ TSqlTextTests }

procedure TSqlTextTests.ParamsInOrder;
begin
  Assert.AreEqual('Nr|Name', Joined(TSqlText.Params(
    'select * from Kunde where Nr = :Nr and Name = :Name or Nr = :nr')));
  // Nicht in Strings, Kommentaren und bei ::.
  Assert.AreEqual('A', Joined(TSqlText.Params('select '':X'', a::int, "b:c" from T -- :Y'#10'where A = :A')));
end;

procedure TSqlTextTests.LayoutBreaksBeforeClauses;
begin
  Assert.AreEqual('select * from T', Joined(TSqlText.Layout('select * from T', 80)));
  Assert.AreEqual('select K.Nr, A.Datum|from Kunde K|left outer join Auftrag A on A.Kunde = K.Nr|' +
    'where K.Ort = ''Bad Oldesloe''|and A.Datum > :Ab|order by A.Datum', Joined(TSqlText.Layout(
    'select K.Nr, A.Datum from Kunde K left outer join Auftrag A on A.Kunde = K.Nr ' +
    'where K.Ort = ''Bad Oldesloe'' and A.Datum > :Ab order by A.Datum', 40)));
end;

procedure TSqlTextTests.SqlFromSource;
const
  cSource = 'begin'#10 +
    '  Q.SQL.Text := ''select * from T'' + sLineBreak + ''where A = :A'';'#10 +
    '  DM.Q.SQL.Text := ''falsch'';'#10 +
    '  Q2.SQL.Clear;'#10 +
    '  Q2.SQL.Add(''select 1'');'#10 +
    '  Q2.SQL.Add(''from T where B = :B'');'#10 +
    'end;';
begin
  Assert.AreEqual('select * from T'#13#10'where A = :A', TSqlText.FromSource(cSource, 'Q'));
  Assert.AreEqual('falsch', TSqlText.FromSource(cSource, 'DM.Q'));
  Assert.AreEqual('select 1'#13#10'from T where B = :B', TSqlText.FromSource(cSource, 'q2'));
  Assert.AreEqual('', TSqlText.FromSource(cSource, 'Q3'));
end;

procedure TSqlTextTests.SqlFromForm;
const
  cForm = 'object DM: TDM'#13#10 +
    '  object Q: TFDQuery'#13#10 +
    '    SQL.Strings = ('#13#10 +
    '      ''select * from T'''#13#10 +
    '      ''where A = :A and B = '' +'#13#10 +
    '      '':B'')'#13#10 +
    '  end'#13#10 +
    'end'#13#10;
begin
  Assert.AreEqual('select * from T'#13#10'where A = :A and B = :B', TSqlText.FromForm(cForm, 'DM.Q'));
  Assert.AreEqual('', TSqlText.FromForm(cForm, 'Fehlt'));
end;

procedure TSqlTextTests.AssignedAndMissing;
const
  cSource = 'begin'#10 +
    '  Q.ParamByName(''A'').AsInteger := 1;'#10 +
    '  Q.Params.ParamByName(''b'').Value := 2;'#10 +
    '  Ado.Parameters.ParamByName(''C'').Value := 3;'#10 +
    '  Q2.ParamByName(''X'').Value := 4;'#10 +
    'end;';
begin
  Assert.AreEqual('A|b', Joined(TSqlText.AssignedParams(cSource, 'Q')));
  Assert.AreEqual('C', Joined(TSqlText.AssignedParams(cSource, 'Ado')));
  Assert.AreEqual('C', Joined(TSqlText.Missing(['A', 'B', 'C'], TSqlText.AssignedParams(cSource, 'Q'))));
end;

procedure TSqlTextTests.QuotedEndFindsClosingChar;
const
  cSql = 'select [Kunden Nr], "Name", `Ort`, ''x'' from T';
begin
  Assert.AreEqual(Integer(Pos(']', cSql)), TSqlText.QuotedEnd(cSql, Pos('[', cSql)));
  Assert.AreEqual(Integer(Pos('",', cSql)), TSqlText.QuotedEnd(cSql, Pos('"', cSql)));
  Assert.AreEqual(Integer(Pos('`,', cSql)), TSqlText.QuotedEnd(cSql, Pos('`', cSql)));
  Assert.AreEqual(Integer(Pos(''' from', cSql)), TSqlText.QuotedEnd(cSql, Pos('''', cSql)));
  // Ohne schließendes Zeichen hinter dem Text.
  Assert.AreEqual(Integer(Length('a [b') + 1), TSqlText.QuotedEnd('a [b', 3));
end;

procedure TSqlTextTests.ParamsIgnoreBlockComments;
begin
  Assert.AreEqual('A|B', Joined(TSqlText.Params('select /* :X, ''offen */ :A /* :Y'#10':Z */ + :B / 2 /* :Ende')));
end;

initialization
  TDUnitX.RegisterTestFixture(TSqlTextTests);

end.
