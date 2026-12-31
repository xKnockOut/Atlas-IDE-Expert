/// <summary>Regeln für SQL im Quelltext und in der Formulardatei.</summary>
/// <remarks>
/// Regeln für SQL im Quelltext und in der Formulardatei (#909, Gruppe Datenbank):
///   sql-write-without-where  UPDATE bzw. DELETE ohne WHERE (#966). Der SQL-Text
///                            entsteht je Empfänger in einer Routine aus
///                            SQL.Text :=, SQL.Add, CommandText := und Clear, dazu
///                            das erste Argument von ExecSQL, ExecSQLScalar, Open,
///                            ExecuteDirect und Execute; Werte aus Konstanten und
///                            lokalen Zuweisungen setzt die Regel ein. In der
///                            Formulardatei zählen SQL.Strings (auch DeleteSQL,
///                            ModifySQL) und CommandText, solange die Unit die
///                            Eigenschaft nicht selbst verändert.
///   sql-select-star          SELECT * bzw. SELECT t.* (#967) in denselben
///                            Quellen; EXISTS (SELECT * …) und COUNT(*) bleiben
///                            still. Korrektur: * durch die persistenten Felder
///                            der Datenmenge aus der Formulardatei ersetzen,
///                            solange der Stern in einem einzelnen Literal steht.
///
/// Beide Regeln teilen den Lauf TSqlScan; welche Stellen eines SQL-Texts zählen,
/// entscheidet ein TSqlFinder je Regel.
///
/// Zwei weitere Regeln der Familie, fieldbyname-not-selected und variant-null-to-scalar, meldet
/// Rules.Internals.Builtin.Registration.Frameworks an.
///
/// Unbekannte Teile (Variablen, Aufrufe) stehen im SQL-Text als #1. Stehen sie
/// hinter der Tabelle an einer Stelle, an der eine Klausel stehen kann, bleibt
/// die Anweisung still; ein dynamischer Tabellenname meldet mit mittlerer
/// Konfidenz. Ein Empfänger, den die Routine weitergibt oder den eine andere
/// Routine ergänzt, gilt als unbekannt. Literale außerhalb von SQL-Eigenschaften
/// zählen nur mit DELETE bzw. UPDATE in Großbuchstaben, damit Meldungstexte wie
/// 'Delete from cart failed' still bleiben.
/// </remarks>
unit Rules.Internals.Builtin.Database;

interface

uses
  System.SysUtils,
  Rules.Internals.Registry;

/// <summary>Trägt die Regeln TSqlWriteWithoutWhereRule und TSqlSelectStarRule in ARegistry ein.</summary>
procedure RegisterDatabaseRules(const ARegistry: TRuleRegistry);

implementation

uses
  Atlas.Common.Localization.Texts,
  Rules.Internals.Builtin.Database.SqlWriteWithoutWhere,
  Rules.Internals.Builtin.Database.SqlSelectStar,
  Rules.Internals.Builtin.Database.Sql;

procedure RegisterDatabaseRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TSqlWriteWithoutWhereRule.Create);
  ARegistry.Register(TSqlSelectStarRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Database', cTexts);

end.
