/// <summary>Regeln des Teils Database aus regelkatalog.json für den eingebetteten Regelkatalog.</summary>
/// <remarks>
/// Erzeugt von Tools/Update-RuleCatalog.ps1 aus Katalog\regelkatalog.json.
/// Nicht von Hand ändern.
/// </remarks>
unit Rules.Internals.Catalog.Data.En.Database;

interface

const
  /// <summary>JSON-Zeilen der Regeln des Teils Database, Regeln durch Komma getrennt.</summary>
  cCatalogLinesEnDatabase: array[0..125] of string = (
    '{',
    '      "id": "dataset-loop-without-next",',
    '      "name": "Dataset loop without Next",',
    '      "category": "bug",',
    '      "severity": "error",',
    '      "group": "database",',
    '      "description": "while not Q.Eof do without Q.Next in the body, or with Next only on some of the paths that continue the loop (an if without else, Continue before Next). The loop spins forever on' +
    ' the same record. Delete, MoveBy, Last, Close, FindNext and Free also count as moving on; Break, Exit, Abort and raise end the loop. Nested while and for loops are not trusted to run. When Q is passed' +
    ' on in the body (argument, assignment, with), the called code may move the record pointer and the rule stays silent. High confidence when Next is missing entirely, medium when only some paths miss it.' +
    ' Quick fix: insert Q.Next; at the end of the begin … end body (only when Next is missing entirely).",',
    '      "bad": "qryPositionen.First;\nwhile not qryPositionen.Eof do\nbegin\n  Summe := Summe + qryPositionen.FieldByName(''Betrag'').AsCurrency;\nend;",',
    '      "good": "qryPositionen.First;\nwhile not qryPositionen.Eof do\nbegin\n  Summe := Summe + qryPositionen.FieldByName(''Betrag'').AsCurrency;\n  qryPositionen.Next;\nend;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "dataset-edit-without-post",',
    '      "name": "Edit or Append without Post",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "database",',
    '      "description": "After Edit, Append or Insert (without arguments) on a dataset, the same routine calls neither Post nor Cancel (nor CheckBrowseMode). The change stays open and is silently lost on' +
    ' scrolling or saved unexpectedly later; on an exception in between, nothing cancels it. Silent when another routine of the unit posts or cancels the same dataset (an Edit button with a separate Save b' +
    'utton) and when the dataset is passed on after Edit (argument, assignment, with). A type parameter with a class constraint (TStore<T: TRecord>) has the type of its constraint; if that does not descend' +
    ' from TDataSet, the rule stays silent. Medium confidence. Quick fix: wrap the following statements that use the dataset in try … except, with Post at the end of the try part and Cancel; raise; in the ' +
    'except part.",',
    '      "bad": "tblKunde.Edit;\ntblKunde.FieldByName(''Status'').AsInteger := Ord(ksAktiv);\nProtokollieren;",',
    '      "good": "tblKunde.Edit;\ntry\n  tblKunde.FieldByName(''Status'').AsInteger := Ord(ksAktiv);\n  tblKunde.Post;\nexcept\n  tblKunde.Cancel;\n  raise;\nend;\nProtokollieren;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "variant-null-to-scalar",',
    '      "name": "Variant value of a database field assigned to a scalar without Null check",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "database",',
    '      "description": "A Variant value from the database (TField.Value, TParam.Value, TFDParam.Value, TDataSet.FieldValues[] and TDataSet.Lookup, also through Fields[I]) is assigned directly to a varia' +
    'ble, field, Result or parameter of a scalar type (integer, floating point, Currency, TDateTime, Boolean, string). If the value is Null, the conversion raises EVariantTypeCastError, which usually shows' +
    ' up only at the first empty column at the customer. Silent when the same expression is checked earlier in the routine (IsNull, VarIsNull, VarIsClear, VarIsEmpty, = Null), when a conversion such as Var' +
    'ToStr, VarToStrDef or VarToIntDef stands in between, for Variant and OleVariant targets, for fields the form file knows as Required = True, in a try with except and, for string targets, when the file ' +
    'sets NullStrictConvert to False. The sources are the option sources as Type.Member. Medium confidence, because the schema (NOT NULL) is unknown. The quick fix replaces .Value with the matching As prop' +
    'erty (AsInteger, AsFloat, AsCurrency, AsDateTime, AsBoolean, AsString); the meaning changes for Null (0, False or empty instead of the exception), so it is applied in bulk only at medium confidence.",',
    '      "bad": "mAlter := qryKunde.FieldByName(''Alter'').Value;\nmName := qryKunde.FieldByName(''Name'').Value;",',
    '      "good": "if not qryKunde.FieldByName(''Alter'').IsNull then\n  mAlter := qryKunde.FieldByName(''Alter'').Value;\nmName := qryKunde.FieldByName(''Name'').AsString;",',
    '      "options": [',
    '        {',
    '          "name": "sources",',
    '          "type": "string-list",',
    '          "default": [',
    '            "TField.Value",',
    '            "TParam.Value",',
    '            "TFDParam.Value",',
    '            "TDataSet.FieldValues",',
    '            "TDataSet.Lookup"',
    '          ],',
    '          "description": "Properties and calls whose Variant result can be Null, as Type.Member."',
    '        }',
    '      ],',
    '      "safeFix": true',
    '    },',
    '{',
    '      "id": "fieldbyname-not-selected",',
    '      "name": "Field name is not in the SELECT list of the dataset",',
    '      "category": "bug",',
    '      "severity": "error",',
    '      "group": "database",',
    '      "description": "FieldByName(''X''), Fields.FieldByName(''X'') and FieldValues[''X''] on a dataset whose SQL the code knows for sure and whose SELECT list does not return X raise EDatabaseError \"Field' +
    ' ''X'' not found\" at runtime, often only after the SQL was changed and the field access was forgotten. The SQL comes from the code of the routine (SQL.Text := …, SQL.Clear and SQL.Add, Open(''…'') with l' +
    'iterals, constants and +) or, if the code changes it nowhere, from the form file (SQL.Strings, CommandText). Persistent fields of the form file, including calculated and lookup fields, count as presen' +
    't. Column names are read with alias (AS or blank), table prefix and quotes. Silent for *, expressions without a name, macros, several statements, SQL that may change between setting and access (branch' +
    ', loop, try, anonymous method, dataset or SQL handed on) and FindField (returns nil). High confidence; no quick fix, because it is open whether the SQL or the field name is wrong.",',
    '      "bad": "qryKunde.SQL.Text := ''SELECT Name, Ort FROM Kunde'';\nqryKunde.Open;\nmStrasse := qryKunde.FieldByName(''Strasse'').AsString;",',
    '      "good": "qryKunde.SQL.Text := ''SELECT Name, Ort, Strasse FROM Kunde'';\nqryKunde.Open;\nmStrasse := qryKunde.FieldByName(''Strasse'').AsString;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "transaction-without-rollback",',
    '      "name": "Transaction without Rollback",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "database",',
    '      "description": "StartTransaction without Rollback in the except part of the try that directly follows. On an exception the transaction stays open and holds locks. Recognized for FireDAC (TFDConn' +
    'ection, TFDTransaction), IBX and dbExpress (StartTransaction/Commit/Rollback), dbExpress from XE (BeginTransaction/CommitFreeAndNil/RollbackFreeAndNil, also as T := Conn.BeginTransaction) and ADO (Beg' +
    'inTrans/CommitTrans/RollbackTrans). The option pairs replaces these pairs with your own. The Rollback may sit in a try … except inside a try … finally that follows directly. Silent when another routin' +
    'e of the unit rolls back the same connection (transaction across several events). High confidence. Quick fix: wrap the statements up to the Commit of the same block in try … except with Rollback (with' +
    ' the arguments of the Commit) and raise; only when a Commit follows in the same block.",',
    '      "bad": "Verbindung.StartTransaction;\nBuchen(Auftrag);\nVerbindung.Commit;",',
    '      "good": "Verbindung.StartTransaction;\ntry\n  Buchen(Auftrag);\n  Verbindung.Commit;\nexcept\n  Verbindung.Rollback;\n  raise;\nend;",',
    '      "options": [',
    '        {',
    '          "name": "pairs",',
    '          "type": "json",',
    '          "default": [',
    '            {',
    '              "start": "StartTransaction",',
    '              "commit": "Commit",',
    '              "rollback": "Rollback"',
    '            },',
    '            {',
    '              "start": "BeginTransaction",',
    '              "commit": "CommitFreeAndNil",',
    '              "rollback": "RollbackFreeAndNil"',
    '            },',
    '            {',
    '              "start": "BeginTrans",',
    '              "commit": "CommitTrans",',
    '              "rollback": "RollbackTrans"',
    '            }',
    '          ],',
    '          "description": "Transaction methods per library as [{\"start\": …, \"commit\": …, \"rollback\": …}]; replaces the built-in pairs."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "sql-write-without-where",',
    '      "name": "UPDATE or DELETE without WHERE",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "database",',
    '      "description": "An UPDATE or DELETE without WHERE in a string literal, SQL.Text, SQL.Add, CommandText, the first argument of ExecSQL, ExecSQLScalar, Open, ExecuteDirect or Execute, or in SQL.Str' +
    'ings/CommandText of the form file. It affects every row of the table; usually the condition was forgotten. The rule assembles the SQL text per query within a routine (Clear and a new Text start over) ' +
    'and substitutes constants and local values. JOIN, TOP, LIMIT and ROWS restrict the rows as well; a WHERE in a subquery or comment does not count. Unknown parts behind the table name (variables, calls ' +
    'at the place of a clause) keep the statement silent; a dynamic table name reports with medium confidence. Silent when the routine passes the SQL on or another routine of the unit adds to it; form file' +
    ' SQL only counts when the unit does not change it. Literals outside SQL properties count only with DELETE or UPDATE in capitals, so message texts stay silent. High confidence, no quick fix; tables tha' +
    't are emptied on purpose go into allowTables.",',
    '      "bad": "qry.SQL.Text := ''DELETE FROM Warenkorb'';\nqry.ExecSQL;",',
    '      "good": "qry.SQL.Text := ''DELETE FROM Warenkorb WHERE Kunde = :Kunde'';\nqry.ParamByName(''Kunde'').AsInteger := KundeId;\nqry.ExecSQL;",',
    '      "options": [',
    '        {',
    '          "name": "allowTables",',
    '          "type": "string-list",',
    '          "default": [],',
    '          "description": "Tables that are deliberately emptied or changed completely, with or without schema."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "sql-select-star",',
    '      "name": "SELECT * in code",',
    '      "category": "code-smell",',
    '      "severity": "hint",',
    '      "group": "database",',
    '      "description": "SELECT * or SELECT alias.* in a column list, in the same places as sql-write-without-where: string literals, SQL.Text, SQL.Add, CommandText, the first argument of ExecSQL, Open a' +
    'nd similar calls, constants, local values and SQL.Strings/CommandText of the form file. New columns silently change the dataset, persistent fields no longer match, and more data is transferred than ne' +
    'eded. Subqueries count; EXISTS (SELECT * …) and COUNT(*) stay silent, as does a column list from a variable. Literals outside SQL properties count only with SELECT in capitals and a FROM, so message t' +
    'exts stay silent. Off by default (enable in the rules settings or with the strict profile). High confidence. Quick fix: when the star stands in a single literal and the dataset has persistent fields i' +
    'n the form file, replace * with their FieldName list (without calculated and lookup fields).",',
    '      "bad": "qry.SQL.Text := ''SELECT * FROM Kunden WHERE Ort = :Ort'';",',
    '      "good": "qry.SQL.Text := ''SELECT Id, Name, Ort FROM Kunden WHERE Ort = :Ort'';",',
    '      "safeFix": false,',
    '      "profiles": [',
    '        "strict"',
    '      ]',
    '    }');

implementation

end.
