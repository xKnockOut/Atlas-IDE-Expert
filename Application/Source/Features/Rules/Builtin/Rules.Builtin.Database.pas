unit Rules.Builtin.Database;

// Regeln für SQL im Quelltext und in der Formulardatei (#909, Gruppe Datenbank):
//   sql-write-without-where  UPDATE bzw. DELETE ohne WHERE (#966). Der SQL-Text
//                            entsteht je Empfänger in einer Routine aus
//                            SQL.Text :=, SQL.Add, CommandText := und Clear, dazu
//                            das erste Argument von ExecSQL, ExecSQLScalar, Open,
//                            ExecuteDirect und Execute; Werte aus Konstanten und
//                            lokalen Zuweisungen setzt die Regel ein. In der
//                            Formulardatei zählen SQL.Strings (auch DeleteSQL,
//                            ModifySQL) und CommandText, solange die Unit die
//                            Eigenschaft nicht selbst verändert.
//   sql-select-star          SELECT * bzw. SELECT t.* (#967) in denselben
//                            Quellen; EXISTS (SELECT * …) und COUNT(*) bleiben
//                            still. Korrektur: * durch die persistenten Felder
//                            der Datenmenge aus der Formulardatei ersetzen,
//                            solange der Stern in einem einzelnen Literal steht.
//
// Beide Regeln teilen den Lauf TSqlScan; welche Stellen eines SQL-Texts zählen,
// entscheidet ein TSqlFinder je Regel.
//
// Unbekannte Teile (Variablen, Aufrufe) stehen im SQL-Text als #1. Stehen sie
// hinter der Tabelle an einer Stelle, an der eine Klausel stehen kann, bleibt
// die Anweisung still; ein dynamischer Tabellenname meldet mit mittlerer
// Konfidenz. Ein Empfänger, den die Routine weitergibt oder den eine andere
// Routine ergänzt, gilt als unbekannt. Literale außerhalb von SQL-Eigenschaften
// zählen nur mit DELETE bzw. UPDATE in Großbuchstaben, damit Meldungstexte wie
// 'Delete from cart failed' still bleiben.

interface

uses
  System.SysUtils,
  Rules.Registry;

procedure RegisterDatabaseRules(const ARegistry: TRuleRegistry);

implementation

uses
  Rules.Contract,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Dfm.Contract,
  Atlas.Common.Pascal.TokenCursor,
  Rules.Derived,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Contract,
  Rules.Builtin.Database.SqlWriteWithoutWhere,
  Rules.Builtin.Database.SqlSelectStar,
  Rules.Builtin.Database.Sql;

procedure RegisterDatabaseRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TSqlWriteWithoutWhereRule.Create);
  ARegistry.Register(TSqlSelectStarRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Builtin.Database', cTexts);

end.
