/// <summary>Regeln für Datenmengen und Transaktionen, die offen bleiben.</summary>
/// <remarks>
/// Datenmengen und Transaktionen, die offen bleiben (#909):
///   dataset-loop-without-next
///                     while not Q.Eof do ohne Q.Next auf jedem Weg durch den
///                     Rumpf, der die Schleife fortsetzt (#963); Delete, MoveBy,
///                     Last, Close und FindNext zählen mit. Wird Q im Rumpf
///                     weitergegeben oder stammt Q sicher nicht von TDataSet ab
///                     (Stream mit ReadLine), bleibt die Regel still.
///   dataset-edit-without-post
///                     Q.Edit, Q.Append bzw. Q.Insert ohne folgendes Post, Cancel
///                     oder CheckBrowseMode in der Routine (#964); still, wenn
///                     eine andere Routine der Unit Q postet oder Q weitergegeben wird,
///                     und wenn Q sicher nicht von TDataSet abstammt (#1326: Insert
///                     und Edit eines ActiveRecord, eines Records oder einer Liste); ein
///                     Typparameter hat den Typ seiner Klassen-Einschränkung
///                     (TMVCRepository&lt;T: TMVCActiveRecord>).
///   transaction-without-rollback
///                     StartTransaction (BeginTransaction, BeginTrans) ohne Rollback
///                     im except des unmittelbar folgenden try (#965); Paare aus der
///                     Option pairs (start, commit, rollback) ersetzen die eingebauten.
/// </remarks>
unit Rules.Internals.Builtin.Statements.Datasets;

interface

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Localization.Texts,
  Rules.Internals.Builtin.Statements.Datasets.Shared;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Statements.Datasets', cTexts);

end.
