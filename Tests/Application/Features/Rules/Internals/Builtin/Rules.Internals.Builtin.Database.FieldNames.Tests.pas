unit Rules.Internals.Builtin.Database.FieldNames.Tests;

// Tests der Regel fieldbyname-not-selected (#3399): Beispiel aus dem Issue, SQL aus Code (Literal, +, Konstante,
// SQL.Add, Open) und Formulardatei, Spaltennamen mit Alias, Präfix und Anführungszeichen, FieldValues und
// Fields.FieldByName, alle Gegenbeispiele (*, nicht konstantes SQL, FindField, persistente und berechnete Felder,
// Stored Procedures, Makros, Ausdrücke ohne Namen), SQL, das sich zwischen Setzen und Zugriff ändern kann, und die
// Anmeldung.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TFieldByNameNotSelectedTests = class
  public
    [Test]
    procedure IssueExample;
    [Test]
    procedure OtherAccessForms;
    [Test]
    procedure SqlSources;
    [Test]
    procedure ColumnNames;
    [Test]
    procedure FormFileSql;
    [Test]
    procedure PersistentFieldsCount;
    [Test]
    procedure CounterExamplesFromIssue;
    [Test]
    procedure UnsureSelectListsAreSilent;
    [Test]
    procedure SqlThatMayChangeIsSilent;
    [Test]
    procedure BranchesLoopsAndLambdas;
    [Test]
    procedure FormSqlChangedInCodeIsSilent;
    [Test]
    procedure NoDataSetIsSilent;
    [Test]
    procedure LocalVariableIsNoFormComponent;
    [Test]
    procedure RuleCanBeSwitchedOff;
    [Test]
    procedure RuleIsRegistered;
  end;

implementation

uses
  System.SysUtils,
  Rules.Internals.Builtin,
  Rules.Internals.Builtin.Database.FieldNames,
  Atlas.Common.Findings.Contract,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Severity.Contract;

const
  cForm =
    'object frmKunde: TfrmKunde'#13#10 +
    '  object qryKunde: TFDQuery'#13#10 +
    '    SQL.Strings = ('#13#10 +
    '      ''SELECT Name, Ort FROM Kunde'')'#13#10 +
    '    object qryKundeSumme: TFloatField'#13#10 +
    '      FieldKind = fkCalculated'#13#10 +
    '      FieldName = ''Summe'''#13#10 +
    '    end'#13#10 +
    '  end'#13#10 +
    '  object qryAlle: TFDQuery'#13#10 +
    '    SQL.Strings = ('#13#10 +
    '      ''SELECT * FROM Kunde'')'#13#10 +
    '  end'#13#10 +
    'end'#13#10;

/// <summary>Unit mit den Methoden Run (Parameter AQuery, lokal mText) und Weiter, den Komponenten qryKunde und
/// qryAlle, dem Feld FQuery, der Konstanten cSelect; ALocals sind weitere lokale Deklarationen von Run, ABody die
/// Anweisungen von Run, AOther die von Weiter.</summary>
function Fall(const ALocals, ABody: string; const AOther: string = ''): string;
begin
  Result := 'unit Fall;'#10'interface'#10'type'#10'  TFDQuery = class(TObject)'#10'  end;'#10 +
    '  TStringList = class(TObject)'#10'  end;'#10'  TKunde = class(TObject)'#10'  private'#10 +
    '    qryKunde: TFDQuery;'#10'    qryAlle: TFDQuery;'#10'    FQuery: TFDQuery;'#10'    FListe: TStringList;'#10 +
    '  public'#10'    procedure Run(AQuery: TFDQuery);'#10'    procedure Weiter;'#10'  end;'#10'const'#10 +
    '  cSelect = ''SELECT Name, Ort FROM Kunde'';'#10'implementation'#10 +
    'procedure TKunde.Run(AQuery: TFDQuery);'#10'var'#10'  mText: string;'#10 + ALocals + 'begin'#10 + ABody +
    'end;'#10'procedure TKunde.Weiter;'#10'begin'#10 + AOther + 'end;'#10'end.';
end;

function Findings(const ASource: string; const AConfig: string = ''): TArray<TRuleFinding>;
begin
  Result := TRuleAssert.Findings(TFieldByNameNotSelectedRule.Create, ASource, AConfig);
end;

function FormFindings(const ASource: string): TArray<TRuleFinding>;
begin
  Result := TRuleAssert.FormFindings(TFieldByNameNotSelectedRule.Create, ASource, cForm);
end;

function Messages(const AFound: TArray<TRuleFinding>): string;
begin
  Result := TRuleAssert.NumberedMessages(AFound, ' | ', 0);
end;

/// <summary>Prüft, dass ABody (mit den lokalen Deklarationen ALocals) genau AExpected Treffer im Code liefert; die
/// Meldung nennt den Quelltext und die Treffer.</summary>
procedure Expect(AExpected: Integer; const ABody: string; const ALocals: string = '');
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := Findings(Fall(ALocals, ABody));
  Assert.AreEqual(AExpected, Integer(Length(mFound)), ABody + ' => ' + Messages(mFound));
end;

/// <summary>Wie Expect, mit der Formulardatei cForm.</summary>
procedure ExpectForm(AExpected: Integer; const ABody: string; const AOther: string = '');
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := FormFindings(Fall('', ABody, AOther));
  Assert.AreEqual(AExpected, Integer(Length(mFound)), ABody + ' => ' + Messages(mFound));
end;

{ TFieldByNameNotSelectedTests }

procedure TFieldByNameNotSelectedTests.IssueExample;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := Findings(Fall('',
    '  qryKunde.SQL.Text := ''SELECT Name, Ort FROM Kunde WHERE Id = :Id'';'#10'  qryKunde.Open;'#10 +
    '  mText := qryKunde.FieldByName(''Strasse'').AsString;'#10));
  Assert.AreEqual(1, Integer(Length(mFound)), Messages(mFound));
  Assert.AreEqual('''Strasse'' steht nicht in der Spaltenliste von qryKunde (Name, Ort). Löst EDatabaseError "Field ' +
    'not found" aus.', mFound[0].Message);
  Assert.AreEqual(Ord(TRuleSeverity.Error), Ord(mFound[0].Severity), 'Fehler');
  Assert.AreEqual(Ord(TRuleConfidence.High), Ord(mFound[0].Confidence), 'Konfidenz hoch');
end;

procedure TFieldByNameNotSelectedTests.OtherAccessForms;
begin
  Expect(1, '  qryKunde.SQL.Text := ''SELECT Name, Ort FROM Kunde'';'#10 +
    '  mText := qryKunde.Fields.FieldByName(''Strasse'').AsString;'#10);
  Expect(1, '  qryKunde.SQL.Text := ''SELECT Name, Ort FROM Kunde'';'#10 +
    '  mText := qryKunde.FieldValues[''Strasse''];'#10);
  Expect(1, '  Self.qryKunde.SQL.Text := ''SELECT Name, Ort FROM Kunde'';'#10 +
    '  mText := Self.qryKunde.FieldByName(''Strasse'').AsString;'#10);
  Expect(1, '  AQuery.SQL.Text := ''SELECT Name, Ort FROM Kunde'';'#10 +
    '  mText := AQuery.FieldByName(''Strasse'').AsString;'#10);
  Expect(1, '  FQuery.SQL.Text := ''SELECT Name, Ort FROM Kunde'';'#10 +
    '  mText := FQuery.FieldByName(''Strasse'').AsString;'#10);
  Expect(2, '  qryKunde.SQL.Text := ''SELECT Name, Ort FROM Kunde'';'#10 +
    '  mText := qryKunde.FieldByName(''Strasse'').AsString + qryKunde.FieldByName(''Plz'').AsString;'#10);
  // Die Namen in der Spaltenliste sind sicher da.
  Expect(0, '  qryKunde.SQL.Text := ''SELECT Name, Ort FROM Kunde'';'#10 +
    '  mText := qryKunde.FieldByName(''Name'').AsString + qryKunde.Fields.FieldByName(''ORT'').AsString +'#10 +
    '    qryKunde.FieldValues[''name''];'#10);
end;

procedure TFieldByNameNotSelectedTests.SqlSources;
const
  cAccess = '  mText := qryKunde.FieldByName(''Strasse'').AsString;'#10;
begin
  // Verkettete Literale und Konstanten.
  Expect(1, '  qryKunde.SQL.Text := ''SELECT Name, '' + ''Ort FROM Kunde'';'#10 + cAccess);
  Expect(1, '  qryKunde.SQL.Text := cSelect;'#10 + cAccess);
  Expect(1, '  qryKunde.SQL.Text := cSelect + '' WHERE Id = 1'';'#10 + cAccess);
  Expect(1, '  qryKunde.SQL.Text := (''SELECT Name, Ort'' + sLineBreak + ''FROM Kunde'');'#10 + cAccess);
  Expect(1, '  qryKunde.SQL.Text := ''SELECT Name, Ort''#13#10''FROM Kunde'';'#10 + cAccess);
  // SQL.Clear und SQL.Add, mit und ohne Klammern; Append.
  Expect(1, '  qryKunde.SQL.Clear;'#10'  qryKunde.SQL.Add(''SELECT Name,'');'#10 +
    '  qryKunde.SQL.Add(''  Ort'');'#10'  qryKunde.SQL.Add(''FROM Kunde'');'#10 + cAccess);
  Expect(1, '  qryKunde.SQL.Clear;'#10'  qryKunde.SQL.Append(''SELECT Name, Ort FROM Kunde'');'#10 + cAccess);
  Expect(1, '  qryKunde.SQL.Text := ''SELECT Name'';'#10'  qryKunde.SQL.Add('', Ort FROM Kunde'');'#10 + cAccess);
  // FireDAC: Open mit dem SQL; CommandText.
  Expect(1, '  qryKunde.Open(''SELECT Name, Ort FROM Kunde'');'#10 + cAccess);
  Expect(1, '  qryKunde.CommandText := ''SELECT Name, Ort FROM Kunde'';'#10 + cAccess);
  // Das letzte SQL gilt.
  Expect(1, '  qryKunde.SQL.Text := ''SELECT Name, Strasse FROM Kunde'';'#10 +
    '  qryKunde.SQL.Text := ''SELECT Name, Ort FROM Kunde'';'#10 + cAccess);
  Expect(0, '  qryKunde.SQL.Text := ''SELECT Name, Ort FROM Kunde'';'#10 +
    '  qryKunde.SQL.Text := ''SELECT Name, Strasse FROM Kunde'';'#10 + cAccess);
  // Lesen des SQL und Zugriffe, die den Text nicht ändern.
  Expect(1, '  qryKunde.SQL.Text := ''SELECT Name, Ort FROM Kunde'';'#10'  mText := qryKunde.SQL.Text;'#10 +
    '  qryKunde.SQL.BeginUpdate;'#10'  qryKunde.Prepare;'#10'  qryKunde.Open;'#10'  qryKunde.First;'#10 + cAccess);
end;

procedure TFieldByNameNotSelectedTests.ColumnNames;
const
  cAccess = '  mText := qryKunde.FieldByName(''Stadt'').AsString;'#10;
begin
  Expect(0, '  qryKunde.SQL.Text := ''SELECT k.Name, k.Ort AS Stadt FROM Kunde k'';'#10 + cAccess);
  Expect(0, '  qryKunde.SQL.Text := ''SELECT Name, Ort Stadt FROM Kunde'';'#10 + cAccess);
  Expect(0, '  qryKunde.SQL.Text := ''SELECT Name, "Stadt" FROM Kunde'';'#10 + cAccess);
  Expect(0, '  qryKunde.SQL.Text := ''SELECT Name, [Stadt] FROM Kunde'';'#10 + cAccess);
  Expect(0, '  qryKunde.SQL.Text := ''SELECT Name, k.STADT FROM Kunde k'';'#10 + cAccess);
  Expect(0, '  qryKunde.SQL.Text := ''SELECT DISTINCT TOP 10 Name, Ort AS stadt FROM Kunde'';'#10 + cAccess);
  Expect(0, '  qryKunde.SQL.Text := ''SELECT Name, (SELECT MAX(Ort) FROM Ort) AS Stadt FROM Kunde'';'#10 + cAccess);
  Expect(0, '  qryKunde.SQL.Text := ''SELECT Name, SUM(Betrag) Stadt FROM Kunde GROUP BY Name'';'#10 + cAccess);
  // Der Alias ersetzt den Spaltennamen; die erste Liste einer UNION gibt die Namen vor.
  Expect(1, '  qryKunde.SQL.Text := ''SELECT Name, Ort AS Stadt FROM Kunde'';'#10 +
    '  mText := qryKunde.FieldByName(''Ort'').AsString;'#10);
  Expect(1, '  qryKunde.SQL.Text := ''SELECT Name, Ort FROM Kunde UNION SELECT Name, Stadt FROM Alt'';'#10 + cAccess);
  Expect(1, '  qryKunde.SQL.Text := ''-- Liste'' + sLineBreak + ''SELECT /* alle */ Name, Ort FROM Kunde'';'#10 + cAccess);
end;

procedure TFieldByNameNotSelectedTests.FormFileSql;
begin
  // SQL.Strings der Formulardatei; die Komponente ist im Code unberührt.
  ExpectForm(1, '  mText := qryKunde.FieldByName(''Strasse'').AsString;'#10);
  ExpectForm(1, '  mText := Self.qryKunde.FieldByName(''Strasse'').AsString;'#10);
  ExpectForm(1, '  mText := qryKunde.FieldValues[''Strasse''];'#10);
  ExpectForm(0, '  mText := qryKunde.FieldByName(''Ort'').AsString;'#10);
  // Das SQL im Code gilt vor dem der Formulardatei; deren Namen kommen hinzu (im Zweifel still).
  ExpectForm(1, '  qryKunde.SQL.Text := ''SELECT Name, Strasse FROM Kunde'';'#10 +
    '  mText := qryKunde.FieldByName(''Plz'').AsString;'#10);
  ExpectForm(0, '  qryKunde.SQL.Text := ''SELECT Name, Strasse FROM Kunde'';'#10 +
    '  mText := qryKunde.FieldByName(''Strasse'').AsString + qryKunde.FieldByName(''Ort'').AsString;'#10);
end;

procedure TFieldByNameNotSelectedTests.PersistentFieldsCount;
begin
  // Berechnetes Feld der Formulardatei.
  ExpectForm(0, '  mText := qryKunde.FieldByName(''Summe'').AsString;'#10);
  ExpectForm(0, '  qryKunde.SQL.Text := ''SELECT Name FROM Kunde'';'#10 +
    '  mText := qryKunde.FieldByName(''Summe'').AsString;'#10);
  // SELECT * in der Formulardatei: unbekannt.
  ExpectForm(0, '  mText := qryAlle.FieldByName(''Strasse'').AsString;'#10);
end;

procedure TFieldByNameNotSelectedTests.CounterExamplesFromIssue;
begin
  Expect(0, '  qryKunde.SQL.Text := ''SELECT * FROM Kunde'';'#10 +
    '  mText := qryKunde.FieldByName(''Strasse'').AsString;'#10);
  Expect(0, '  qryKunde.SQL.Text := ''SELECT k.*, Name FROM Kunde k'';'#10 +
    '  mText := qryKunde.FieldByName(''Strasse'').AsString;'#10);
  Expect(0, '  qryKunde.SQL.Text := cSql + mFilter;'#10 +
    '  mText := qryKunde.FieldByName(''Strasse'').AsString;'#10, '  mFilter: string;'#10);
  Expect(0, '  qryKunde.SQL.Text := ''SELECT Name, Ort FROM Kunde'';'#10 +
    '  mFeld := qryKunde.FindField(''Strasse'');'#10, '  mFeld: TObject;'#10);
  Expect(0, '  qryKunde.SQL.Text := ''SELECT Name, Ort FROM Kunde'' + mFilter;'#10 +
    '  mText := qryKunde.FieldByName(''Strasse'').AsString;'#10, '  mFilter: string;'#10);
  // Eine Nicht-Konstante: Format.
  Expect(0, '  qryKunde.SQL.Text := Format(''SELECT %s FROM Kunde'', [mFilter]);'#10 +
    '  mText := qryKunde.FieldByName(''Strasse'').AsString;'#10, '  mFilter: string;'#10);
  // Ein Name, der kein Literal ist.
  Expect(0, '  qryKunde.SQL.Text := ''SELECT Name, Ort FROM Kunde'';'#10 +
    '  mText := qryKunde.FieldByName(mFilter).AsString;'#10, '  mFilter: string;'#10);
end;

procedure TFieldByNameNotSelectedTests.UnsureSelectListsAreSilent;
const
  cAccess = '  mText := qryKunde.FieldByName(''Strasse'').AsString;'#10;
begin
  // Ausdruck ohne Alias: Sein Name hängt vom Datenbanksystem ab.
  Expect(0, '  qryKunde.SQL.Text := ''SELECT Name, COUNT(*) FROM Kunde GROUP BY Name'';'#10 + cAccess);
  Expect(0, '  qryKunde.SQL.Text := ''SELECT Name, Plz + Ort FROM Kunde'';'#10 + cAccess);
  Expect(0, '  qryKunde.SQL.Text := ''SELECT Name, CAST(Ort AS VARCHAR(10)) FROM Kunde'';'#10 + cAccess);
  // Stored Procedure, CTE, mehrere Anweisungen, Makros und Escape-Folgen des Treibers.
  Expect(0, '  qryKunde.SQL.Text := ''EXEC sp_Kunden :Id'';'#10 + cAccess);
  Expect(0, '  qryKunde.SQL.Text := ''{call sp_Kunden(:Id)}'';'#10 + cAccess);
  Expect(0, '  qryKunde.SQL.Text := ''WITH x AS (SELECT Name FROM Kunde) SELECT Name FROM x'';'#10 + cAccess);
  Expect(0, '  qryKunde.SQL.Text := ''SELECT Name FROM Kunde; SELECT Ort FROM Kunde'';'#10 + cAccess);
  Expect(0, '  qryKunde.SQL.Text := ''SELECT Name, &Spalte FROM Kunde'';'#10 + cAccess);
  Expect(0, '  qryKunde.SQL.Text := ''SELECT Name, !Spalte FROM Kunde'';'#10 + cAccess);
  Expect(0, '  qryKunde.SQL.Text := ''SELECT Name, {fn UCASE(Ort)} AS Ort FROM Kunde'';'#10 + cAccess);
  Expect(0, '  qryKunde.SQL.Text := '''';'#10 + cAccess);
end;

procedure TFieldByNameNotSelectedTests.SqlThatMayChangeIsSilent;
const
  cSet = '  qryKunde.SQL.Text := ''SELECT Name, Ort FROM Kunde'';'#10;
  cAccess = '  mText := qryKunde.FieldByName(''Strasse'').AsString;'#10;
begin
  // Dazwischen ändert Code das SQL oder gibt die Datenmenge weiter.
  Expect(0, '  qryKunde.SQL.Text := ''SELECT Name'';'#10'  qryKunde.SQL.Add('', Strasse'');'#10 +
    '  qryKunde.SQL.Add(''FROM Kunde'');'#10 + cAccess);
  Expect(0, cSet + '  qryKunde.SQL.Add(mText);'#10 + cAccess);
  Expect(0, cSet + '  qryKunde.SQL.Text := cSql + mText;'#10 + cAccess);
  Expect(0, cSet + '  qryKunde.SQL.Clear;'#10 + cAccess);
  Expect(0, cSet + '  qryKunde.SQL.Assign(FListe);'#10 + cAccess);
  Expect(0, cSet + '  qryKunde.SQL.LoadFromFile(mText);'#10 + cAccess);
  Expect(0, cSet + '  qryKunde.SQL[0] := mText;'#10 + cAccess);
  Expect(0, cSet + '  qryKunde.SQL := FListe;'#10 + cAccess);
  Expect(0, cSet + '  Anpassen(qryKunde);'#10 + cAccess);
  Expect(0, cSet + '  Anpassen(qryKunde.SQL);'#10 + cAccess);
  Expect(0, cSet + '  qryKunde := nil;'#10 + cAccess);
  Expect(0, cSet + '  with qryKunde do'#10'    SQL.Add(''x'');'#10 + cAccess);
  Expect(0, cSet + '  qryKunde.Open(mText);'#10 + cAccess);
  Expect(0, cSet + '  qryKunde.ExecSQL(mText);'#10 + cAccess);
  // Vor dem Setzen und für eine andere Datenmenge ändert nichts.
  Expect(1, '  Anpassen(qryKunde);'#10 + cSet + cAccess);
  Expect(1, cSet + '  Anpassen(qryAlle);'#10'  qryAlle.SQL.Add(''x'');'#10 + cAccess);
  Expect(1, cSet + cAccess + '  qryKunde.SQL.Add('', Strasse'');'#10);
  Expect(1, cSet + '  qryKunde.SQL.Add(''WHERE Id = 1'');'#10 + cAccess);
end;

procedure TFieldByNameNotSelectedTests.BranchesLoopsAndLambdas;
const
  cSet = '  qryKunde.SQL.Text := ''SELECT Name, Ort FROM Kunde'';'#10;
  cAccess = '  mText := qryKunde.FieldByName(''Strasse'').AsString;'#10;
begin
  // Das SQL wird nur in einem Zweig geändert, der Zugriff steht dahinter oder in einem anderen Zweig.
  Expect(0, cSet + '  if mFlag then'#10'    qryKunde.SQL.Text := ''SELECT Strasse FROM Kunde'';'#10 + cAccess,
    '  mFlag: Boolean;'#10);
  Expect(0, '  if mFlag then'#10'    qryKunde.SQL.Text := ''SELECT Name, Ort FROM Kunde'''#10'  else'#10 +
    '    qryKunde.SQL.Text := ''SELECT Name, Strasse FROM Kunde'';'#10 + cAccess, '  mFlag: Boolean;'#10);
  Expect(0, '  if mFlag then'#10'    qryKunde.SQL.Text := ''SELECT Name, Ort FROM Kunde'';'#10 + cAccess,
    '  mFlag: Boolean;'#10);
  Expect(0, '  try'#10'    qryKunde.SQL.Text := ''SELECT Name, Ort FROM Kunde'';'#10'  except'#10 +
    '    mText := qryKunde.FieldByName(''Strasse'').AsString;'#10'  end;'#10);
  // Gesetzt und gelesen im selben Zweig oder in einem umgebenden Block.
  Expect(1, '  if mFlag then'#10'  begin'#10'  ' + cSet + '  ' + cAccess + '  end;'#10, '  mFlag: Boolean;'#10);
  Expect(1, cSet + '  if mFlag then'#10'  begin'#10'  ' + cAccess + '  end;'#10, '  mFlag: Boolean;'#10);
  Expect(1, '  try'#10'  ' + cSet + '  ' + cAccess + '  finally'#10'    qryKunde.Close;'#10'  end;'#10);
  // Schleifen: Ein späteres SQL im Rumpf wirkt im nächsten Durchgang.
  Expect(0, cSet + '  while mFlag do'#10'  begin'#10'  ' + cAccess +
    '    qryKunde.SQL.Text := ''SELECT Strasse FROM Kunde'';'#10'  end;'#10, '  mFlag: Boolean;'#10);
  Expect(1, '  while mFlag do'#10'  begin'#10'  ' + cSet + '  ' + cAccess + '  end;'#10, '  mFlag: Boolean;'#10);
  // Eine anonyme Methode läuft später: nur ihr eigenes SQL zählt.
  Expect(0, cSet + '  mProc := procedure'#10'    begin'#10'      mText := qryKunde.FieldByName(''Strasse'').AsString;'#10 +
    '    end;'#10, '  mProc: TProc;'#10);
  Expect(1, '  mProc := procedure'#10'    begin'#10'  ' + cSet + '    ' + cAccess + '    end;'#10, '  mProc: TProc;'#10);
end;

procedure TFieldByNameNotSelectedTests.FormSqlChangedInCodeIsSilent;
const
  cAccess = '  mText := qryKunde.FieldByName(''Strasse'').AsString;'#10;
begin
  // Ändert Code der Unit das SQL der Komponente oder gibt er sie weiter, ist das SQL der Formulardatei unsicher.
  ExpectForm(0, cAccess + '  qryKunde.SQL.Text := ''SELECT Strasse FROM Kunde'';'#10);
  ExpectForm(0, cAccess, '  qryKunde.SQL.Add(''x'');'#10);
  ExpectForm(0, cAccess, '  Anpassen(qryKunde);'#10);
  ExpectForm(0, cAccess, '  qryKunde.Open(''SELECT Strasse FROM Kunde'');'#10);
  // Eine andere Komponente stört nicht.
  ExpectForm(1, cAccess, '  qryAlle.SQL.Text := ''SELECT Strasse FROM Kunde'';'#10);
  ExpectForm(1, cAccess, '  qryKunde.Open;'#10);
end;

procedure TFieldByNameNotSelectedTests.NoDataSetIsSilent;
begin
  // Kein Typ einer Datenmenge: Das SQL-Gebilde ist eine Liste.
  Expect(0, '  FListe.SQL.Text := ''SELECT Name, Ort FROM Kunde'';'#10 +
    '  mText := FListe.FieldByName(''Strasse'').AsString;'#10);
  // Unbekannter Empfänger.
  Expect(0, '  Hole.SQL.Text := ''SELECT Name, Ort FROM Kunde'';'#10 +
    '  mText := Hole.FieldByName(''Strasse'').AsString;'#10);
  // Ein Aufruf als Empfänger hat keinen Schlüssel.
  Expect(0, '  Hole(1).SQL.Text := ''SELECT Name, Ort FROM Kunde'';'#10 +
    '  mText := Hole(1).FieldByName(''Strasse'').AsString;'#10);
end;

procedure TFieldByNameNotSelectedTests.LocalVariableIsNoFormComponent;
begin
  // Heißt eine lokale Variable wie die Komponente, gilt die Formulardatei nicht.
  Assert.AreEqual(0, Integer(Length(FormFindings(Fall('  qryKunde: TFDQuery;'#10,
    '  mText := qryKunde.FieldByName(''Strasse'').AsString;'#10)))));
  Assert.AreEqual(1, Integer(Length(FormFindings(Fall('  qryKunde: TFDQuery;'#10,
    '  qryKunde.SQL.Text := ''SELECT Name FROM Kunde'';'#10'  mText := qryKunde.FieldByName(''Strasse'').AsString;'#10)))));
end;

procedure TFieldByNameNotSelectedTests.RuleCanBeSwitchedOff;
var
  mSource: string;
begin
  mSource := Fall('', '  qryKunde.SQL.Text := ''SELECT Name FROM Kunde'';'#10 +
    '  mText := qryKunde.FieldByName(''Strasse'').AsString;'#10);
  Assert.AreEqual(1, Integer(Length(Findings(mSource))));
  Assert.AreEqual(0, Integer(Length(Findings(mSource, '{"rules": {"fieldbyname-not-selected": "off"}}'))));
end;

procedure TFieldByNameNotSelectedTests.RuleIsRegistered;
begin
  Assert.IsTrue(TRuleAssert.IsBuiltin('fieldbyname-not-selected'));
end;

initialization
  TDUnitX.RegisterTestFixture(TFieldByNameNotSelectedTests);

end.
