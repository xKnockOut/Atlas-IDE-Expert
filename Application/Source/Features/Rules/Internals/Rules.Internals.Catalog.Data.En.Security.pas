/// <summary>Regeln des Teils Security aus regelkatalog.json für den eingebetteten Regelkatalog.</summary>
/// <remarks>
/// Erzeugt von Tools/Update-RuleCatalog.ps1 aus Katalog\regelkatalog.json.
/// Nicht von Hand ändern.
/// Die Beispiele "bad" zeigen absichtlich unsichere URLs (#1109).
/// </remarks>
unit Rules.Internals.Catalog.Data.En.Security;

// lsp-ignore-file: security-insecure-http

interface

const
  /// <summary>JSON-Zeilen der Regeln des Teils Security, Regeln durch Komma getrennt.</summary>
  cCatalogLinesEnSecurity: array[0..153] of string = (
    '{',
    '      "id": "bidi-control",',
    '      "name": "Bidirectional control character",',
    '      "category": "vulnerability",',
    '      "severity": "error",',
    '      "group": "security",',
    '      "description": "Bidirectional control characters can make code display differently from how it compiles (Trojan Source); also in form files. Direction marks in RTL text only with low confidence.' +
    '",',
    '      "bad": "if IsAdmin then { U+202E } begin",',
    '      "good": "if IsAdmin then begin",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "invisible-char",',
    '      "name": "Invisible character",',
    '      "category": "security-hotspot",',
    '      "severity": "warning",',
    '      "group": "security",',
    '      "description": "Invisible or zero-width characters in the source code and form files; medium confidence in strings and comments.",',
    '      "bad": "Count{U+200B} := 0;",',
    '      "good": "Count := 0;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "control-char",',
    '      "name": "Control character",',
    '      "category": "bug",',
    '      "severity": "error",',
    '      "group": "security",',
    '      "description": "NUL or control characters or invalid UTF-8 bytes in the source code and the form file; invalid bytes with exact line and column. Like dcc, a file without a BOM counts as UTF-8 on' +
    'ly if the whole file is valid UTF-8; an ANSI file is checked for invalid bytes only if its valid UTF-8 sequences outweigh them. U+FFFD is an error in code, a hint in strings and ignored in comments.",',
    '      "bad": "S := ''abc{U+0000}'';",',
    '      "good": "S := ''abc'' + #0;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "confusable-identifier",',
    '      "name": "Confusable identifier",',
    '      "category": "security-hotspot",',
    '      "severity": "warning",',
    '      "group": "security",',
    '      "description": "Identifiers that mix scripts or contain non-ASCII characters can be confused with others.",',
    '      "bad": "var Pаssword: string; { Cyrillic ''а'' }",',
    '      "good": "var Password: string;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "component-known-vulnerability",',
    '      "name": "Component with known vulnerabilities",',
    '      "category": "vulnerability",',
    '      "severity": "warning",',
    '      "group": "security",',
    '      "description": "OSV.dev knows vulnerabilities in a library or runtime file of the program, or the version no longer gets public updates (OpenSSL 1.0.2, 1.1.1, MySQL 5.7, PostgreSQL 12 ...). Chec' +
    'ked are the components of the SBOM (--sbom) that have a package id: well-known DLLs next to the exe (OpenSSL, SQLite, MySQL, PostgreSQL), DLLs from sbom.knownLibraries and libraries with purl under sb' +
    'om.components. Off by default: only sbom.vulnerabilities: \"osv\" in atlas.json allows the network access; only the package id and version leave the computer, no project name, path or source. An answe' +
    'r counts for 24 hours (sbom.vulnerabilityCacheHours); without a network the last answer applies with its date. Error from severity high, otherwise warning; also only a warning when OSV.dev assigns the' +
    ' versions of a product imprecisely (OpenSSL) or the hits apply to a whole product including the server while the DLL is only its client (PostgreSQL, MySQL). Reported at the .dpr entry through which th' +
    'e program first reaches the library or the unit that loads the file. After a review suppress it with a reason (// lsp-ignore: component-known-vulnerability -- not affected, because ...). Only AtlasSer' +
    'ver --check asks OSV.dev; the check tools of the MCP server report what is already remembered, the editor reports nothing. If a component stays without an answer, stderr says so. No finding is no proo' +
    'f of safety: OSV.dev does not list all vulnerabilities it knows for every version and never answers some package URLs, such as pkg:generic.",',
    '      "bad": "// atlas.json: \"sbom\": { \"vulnerabilities\": \"osv\" }; sqlite3.dll 3.39.0 is next to Kasse.exe\nuses\n  Datenbank in ''Datenbank.pas'';  // loads sqlite3.dll",',
    '      "good": "// sqlite3.dll replaced by a newer version without hits at OSV.dev\nuses\n  Datenbank in ''Datenbank.pas'';",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "security-command-injection",',
    '      "name": "Command injection",',
    '      "category": "vulnerability",',
    '      "severity": "warning",',
    '      "group": "security",',
    '      "description": "ShellExecute, ShellExecuteEx, CreateProcess or WinExec receives an argument built with +, Format or Concat from non-constant values. Input could inject further commands. Without ' +
    'data flow analysis only this simple pattern is found (medium confidence).",',
    '      "bad": "ShellExecute(0, ''open'', PChar(''cmd /c '' + Edit1.Text), nil, nil, SW_SHOW);",',
    '      "good": "ShellExecute(0, ''open'', ''tool.exe'', PChar(QuotedArgument), nil, SW_SHOW);  // validated",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "security-path-traversal",',
    '      "name": "Path traversal",',
    '      "category": "vulnerability",',
    '      "severity": "warning",',
    '      "group": "security",',
    '      "description": "A file access (TFileStream.Create, LoadFromFile, AssignFile, TFile.*) uses a path from input data (Edit1.Text, ParamStr, Request.PathInfo; a plain variable named Text or Request ' +
    'does not count) without TPath.GetFullPath check. Only the path (first argument) counts, not the written content (WriteAllText(Path, List.Text)). Experimental until data flow analysis is available.",',
    '      "bad": "List.LoadFromFile(''C:\\Data\\'' + Edit1.Text);",',
    '      "good": "Path := TPath.GetFullPath(TPath.Combine(Root, Edit1.Text));  // then check it starts with Root",',
    '      "safeFix": false,',
    '      "profiles": [',
    '        "strict"',
    '      ]',
    '    },',
    '{',
    '      "id": "security-weak-crypto",',
    '      "name": "Weak cryptography",',
    '      "category": "security-hotspot",',
    '      "severity": "hint",',
    '      "group": "security",',
    '      "description": "MD5, SHA-1, DES or RC4 is used. For checksums this is fine; for passwords and signatures it is not. Low confidence, medium when the statement mentions a password, secret or signa' +
    'ture.",',
    '      "bad": "Stored := THashSHA1.GetHashString(PasswordText);",',
    '      "good": "Stored := THashSHA2.GetHashString(Salt + PasswordText);",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "security-tls-verification-disabled",',
    '      "name": "TLS certificate check disabled",',
    '      "category": "vulnerability",',
    '      "severity": "warning",',
    '      "group": "security",',
    '      "description": "Indy SSLOptions.VerifyMode := [], an OnVerifyPeer handler that always returns True, or a ValidateServerCertificate handler that sets Accepted := True without a check.",',
    '      "bad": "IdSSL.SSLOptions.VerifyMode := [];",',
    '      "good": "IdSSL.SSLOptions.VerifyMode := [sslvrfPeer];",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "security-insecure-http",',
    '      "name": "Unencrypted http:// URL",',
    '      "category": "security-hotspot",',
    '      "severity": "hint",',
    '      "group": "security",',
    '      "description": "A string contains an http:// URL. XML namespaces and schema URIs, comments and localhost, 127.0.0.1 and [::1] are skipped. The fix replaces http:// with https://.",',
    '      "bad": "Client.Get(''http://api.example.com/data'');",',
    '      "good": "Client.Get(''https://api.example.com/data'');",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "security-insecure-random",',
    '      "name": "Random for security values",',
    '      "category": "security-hotspot",',
    '      "severity": "warning",',
    '      "group": "security",',
    '      "description": "Random is assigned to a token, password, salt, nonce or key. Random is predictable; use a cryptographic random generator. Missing Randomize is a separate topic (#153).",',
    '      "bad": "Token := IntToStr(Random(MaxInt));",',
    '      "good": "Token := TNetEncoding.Base64URL.EncodeBytesToString(CryptoRandomBytes(32));",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "security-hardcoded-credential",',
    '      "name": "Credentials in code",',
    '      "category": "vulnerability",',
    '      "severity": "warning",',
    '      "group": "security",',
    '      "description": "A password, key or token is written into the source or the form file. Three patterns in string literals (comments do not count): Password= or Pwd= with a value in a connection st' +
    'ring (ConnectionString, Params, Params.Add, also in the form file; no blank before =, so SQL such as WHERE Password = :Pwd stays silent), high confidence; known key formats (GitHub tokens, AWS access ' +
    'keys, private keys, Slack and Google keys) in any literal, also in resourcestring, high confidence; a literal assigned to or compared with a name that ends in Password, Passwd, Passwort, Kennwort, Pwd' +
    ', Secret, ApiKey, AccessKey, Token or PrivateKey (const, initialized variable, :=, =, Params.Values[''Password''], component property in the form file), medium confidence. Secret, key and token values c' +
    'ount from eight characters. Empty values, placeholders (''***'', ''xxx'', ''<…>'', ''%s'', ''{0}'', ''changeme'', :Param), texts with blanks and values that look like a key name stay silent. The finding never sho' +
    'ws the value in clear text: at most the first four characters, followed by ****. Form file findings appear at the component field in the unit. No quick fix; read credentials from the configuration, th' +
    'e environment or a vault.",',
    '      "bad": "const\n  DbPassword = ''geheim'';\n…\nConnection.ConnectionString := ''Provider=SQLOLEDB;User ID=sa;Password=geheim'';",',
    '      "good": "Connection.Params.Values[''Password''] := Settings.ReadString(''Db'', ''Password'', '''');",',
    '      "safeFix": false,',
    '      "options": [',
    '        {',
    '          "name": "patterns",',
    '          "type": "string-list",',
    '          "default": [],',
    '          "description": "Additional regular expressions for key formats of your own (e.g. \\bACME-[0-9]{6}\\b); they report like the built-in formats."',
    '        }',
    '      ]',
    '    },',
    '{',
    '      "id": "security-sql-injection",',
    '      "name": "SQL text built from values (SQL injection)",',
    '      "category": "vulnerability",',
    '      "severity": "warning",',
    '      "group": "security",',
    '      "description": "SQL.Text, SQL.Add, CommandText, ExecSQL or Open receives text built with + or Format from non-constant values. User input could inject SQL. Use parameters (:Name, ParamByName). C' +
    'onstants, resourcestrings, IntToStr and QuotedStr are not reported; user input (TEdit.Text, TMemo.Lines) raises the confidence to high.",',
    '      "bad": "Q.SQL.Text := ''select * from K where N = '''''' + Edit1.Text + '''''''';",',
    '      "good": "Q.SQL.Text := ''select * from K where N = :N'';\nQ.ParamByName(''N'').AsString := Edit1.Text;",',
    '      "safeFix": false',
    '    }');

implementation

end.
