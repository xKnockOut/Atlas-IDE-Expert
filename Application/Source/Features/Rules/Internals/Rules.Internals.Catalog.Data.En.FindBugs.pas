/// <summary>Regeln des Teils FindBugs aus regelkatalog.json für den eingebetteten Regelkatalog.</summary>
/// <remarks>
/// Erzeugt von Tools/Update-RuleCatalog.ps1 aus Katalog\regelkatalog.json.
/// Nicht von Hand ändern.
/// </remarks>
unit Rules.Internals.Catalog.Data.En.FindBugs;

interface

const
  /// <summary>JSON-Zeilen der Regeln des Teils FindBugs, Regeln durch Komma getrennt.</summary>
  cCatalogLinesEnFindBugs: array[0..1360] of string = (
    '{',
    '      "id": "result-not-set",',
    '      "name": "Function result possibly not set",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "A path through the function ends without assigning Result. The caller then reads an undefined value. A for loop runs at least once when both bounds are number literals or true co' +
    'nstants of the unit (cAttempts = 3) and the range is not empty, as Delphi evaluates it.",',
    '      "bad": "function Find: Integer;\nbegin\n  if Ok then\n    Result := 1;\nend;",',
    '      "good": "function Find: Integer;\nbegin\n  Result := 0;\n  if Ok then\n    Result := 1;\nend;",',
    '      "compilerCodes": [',
    '        "W1035"',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "possibly-uninitialized",',
    '      "name": "Variable possibly uninitialized",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "A local variable is read on a path where it was never assigned. The finding carries the way (path): the conditions and loops on the way and the read as numbered steps (①②③), show' +
    'n in the editor with a bar \"Step n of m\", in the Atlas Findings window as sub-rows, and in --check as path (JSON) and codeFlows (SARIF); setting problems.findingPath.",',
    '      "bad": "var I: Integer;\nbegin\n  if Ok then\n    I := 1;\n  Writeln(I);\nend;",',
    '      "good": "var I: Integer;\nbegin\n  I := 0;\n  if Ok then\n    I := 1;\n  Writeln(I);\nend;",',
    '      "compilerCodes": [',
    '        "W1036"',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "managed-result-read-before-set",',
    '      "name": "Result read before it is set",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "A function whose result is a dynamic array or a string reads Result before assigning it: SetLength(Result, N) followed by a read of an element (if Result[I], Inc(Result[I])), Set' +
    'Length(Result, Length(Result) + 1), Result := Result + ..., Length(Result), for X in Result, Insert, Delete or Copy on Result. Delphi passes a managed Result as the caller''s variable (A := F(...) hand' +
    's over A), so SetLength keeps the caller''s old values and Result + ... appends to them; Free Pascal starts with an empty value, so tests stay green there. Writing elements after SetLength, Length afte' +
    'r SetLength, Result as an argument of another routine (it may be a var or out parameter) and anonymous methods stay silent. Medium confidence. Quick fix: Result := nil (or '''') before the statement.",',
    '      "bad": "function Sichtbar(const A: TArray<Integer>): TArray<Boolean>;\nvar\n  I: Integer;\nbegin\n  SetLength(Result, Length(A));\n  for I := 0 to High(A) do\n    if not Result[I] then\n      Re' +
    'sult[I] := A[I] > 0;\nend;",',
    '      "good": "function Sichtbar(const A: TArray<Integer>): TArray<Boolean>;\nvar\n  I: Integer;\nbegin\n  Result := nil;\n  SetLength(Result, Length(A));\n  for I := 0 to High(A) do\n    if not Resul' +
    't[I] then\n      Result[I] := A[I] > 0;\nend;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "trygetvalue-out-default",',
    '      "name": "TryGetValue overwrites the preset value",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "TryGetValue (TDictionary, TJSONValue.TryGetValue<T> and others) is called as a statement, its result is discarded, and the out argument got a value earlier in the routine that is' +
    ' not the default value (not nil, '''', 0, False, [] or Default(T)). Delphi sets the out argument to the default value even when the key is missing, so the preset is lost; Free Pascal leaves it unchanged' +
    ', so tests stay green there. A preset with the default value, an evaluated result (if not D.TryGetValue(K, V) then V := ...) and an argument without a preset stay silent. Medium confidence. Fix: read ' +
    'into a variable of its own and take it over only when TryGetValue returns True.",',
    '      "bad": "Result.Top := cVorgabe;\nArgumente.TryGetValue<Integer>(''top'', Result.Top);",',
    '      "good": "if Argumente.TryGetValue<Integer>(''top'', mTop) then\n  Result.Top := mTop;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "record-array-shared",',
    '      "name": "Copied record shares its array",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "A record is copied with B := A (names, fields and indexes, no call), and later in the routine an element of a dynamic array field of B or A is written in place (B.Items[0] := ...' +
    ', B.Items[0].State := ...). Dynamic arrays are references without copy-on-write in Delphi: the copy and the original share the array, the write changes both. The rule needs the symbol index and report' +
    's only when name resolution knows the record and the dynamic array for sure. A new array for the field before the write (Copy, SetLength, a new assignment), static arrays, string fields, classes and a' +
    ' record assigned again stay silent. Quick fix: B.Items := Copy(B.Items) before the write.",',
    '      "bad": "mKopie := Ansicht;\nmKopie.Extras[0].State := Rot;",',
    '      "good": "mKopie := Ansicht;\nmKopie.Extras := Copy(mKopie.Extras);\nmKopie.Extras[0].State := Rot;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "extractfile-forward-slash",',
    '      "name": "File name with / split",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "ExtractFileName, ExtractFilePath, ExtractFileDir, ExtractFileExt or ExtractFileDrive gets a path with ''/'': a literal with ''/'', a concatenation with such a literal, StringReplace(' +
    'X, ''\\'', ''/'', ...) or X.Replace(''\\'', ''/''), or a local variable whose last assignment in the routine is one of these. These routines split only at PathDelim and DriveDelim, which is ''\\'' on Windows an' +
    'd ''/'' on Linux, so the path stays in one piece on Windows. PathDelim as the replacement, ''\\'' and other variables stay silent. Quick fix for StringReplace(..., ''/'', ...): replace with PathDelim.",',
    '      "bad": "Name := ExtractFileName(StringReplace(Pfad, ''\\'', ''/'', [rfReplaceAll]));",',
    '      "good": "Name := ExtractFileName(StringReplace(Pfad, ''/'', PathDelim, [rfReplaceAll]));",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "line-break-split-replace",',
    '      "name": "#13 and #10 replaced separately",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "A routine replaces #13 and #10 in two separate calls (StringReplace, ReplaceStr, ReplaceText, .Replace) without replacing #13#10 or sLineBreak first. A Windows line break #13#10 ' +
    'then turns into two characters, for example two spaces instead of one. Under Linux, where sLineBreak is #10, tests do not notice. The calls count in the order they run (inner calls of a chain first). ' +
    'Silent if the first call removes #13 or turns it into #10, or if the second removes #13: then exactly one character remains.",',
    '      "bad": "Result := StringReplace(AText, #13, '' '', [rfReplaceAll]);\nResult := StringReplace(Result, #10, '' '', [rfReplaceAll]);",',
    '      "good": "Result := StringReplace(AText, #13#10, '' '', [rfReplaceAll]);\nResult := StringReplace(Result, #13, '' '', [rfReplaceAll]);\nResult := StringReplace(Result, #10, '' '', [rfReplaceAll]);",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "hash-overflow-checked",',
    '      "name": "Intended overflow with overflow checking",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "A multiplication with an FNV prime (16777619 or 1099511628211, as a literal, $-hex number or constant of the unit, also inside UInt64(...)) that overflows is in a place where ove' +
    'rflow checking applies: no {$Q-} or {$OVERFLOWCHECKS OFF} before it. In a debug build with {$Q+} the intended overflow of the hash stops with EIntOverflow; typical is a {$IFOPT Q+}...{$Q-}{$ENDIF} bra' +
    'cket around the wrong routine. The directives of the file count in order, {$PUSHOPT}/{$POPOPT} included; the project setting is not known, so overflow checking counts as on. A 32-bit product with UInt' +
    '64(...) or Int64(...) on the other side does not overflow and stays silent. Fix: enclose the routine in {$IFOPT Q+}{$DEFINE X}{$Q-}{$ENDIF} ... {$IFDEF X}{$Q+}{$UNDEF X}{$ENDIF}.",',
    '      "bad": "function Pruefsumme(const A: string): UInt64;\nvar\n  C: Char;\nbegin\n  Result := UInt64($CBF29CE484222325);\n  for C in A do\n    Result := (Result xor Ord(C)) * UInt64($00000100000001' +
    'B3);\nend;",',
    '      "good": "{$IFOPT Q+}{$DEFINE HASH_UEBERLAUF}{$Q-}{$ENDIF}\nfunction Pruefsumme(const A: string): UInt64;\nvar\n  C: Char;\nbegin\n  Result := UInt64($CBF29CE484222325);\n  for C in A do\n    Res' +
    'ult := (Result xor Ord(C)) * UInt64($00000100000001B3);\nend;\n{$IFDEF HASH_UEBERLAUF}{$Q+}{$UNDEF HASH_UEBERLAUF}{$ENDIF}",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "unreachable-code",',
    '      "name": "Unreachable code",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "A statement after Exit, raise, Abort, Halt, Break, Continue or goto is never executed. Usually a leftover or a misplaced jump. Only the first statement of an unreachable section ' +
    'is reported.",',
    '      "bad": "procedure Save;\nbegin\n  Exit;\n  Store;\nend;",',
    '      "good": "procedure Save;\nbegin\n  if not Ready then\n    Exit;\n  Store;\nend;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "duplicate-assignment",',
    '      "name": "Field or property assigned twice",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "The same field or property (Panel.Left, Self.FWert, P^.X) gets a value twice in a row without being read or anything being called in between; usually the second line should have ' +
    'a different target (Left/Top). Between the two only assignments to other objects with values that call nothing and do not name the target may stand; the second value must not read the target. Local va' +
    'riables are covered by unused-assignment, targets with an index or a call do not count. Silent for a False/True toggle (it often triggers something, like Active), for a second assignment compiled only' +
    ' under an additional condition ({$IFDEF DEBUG}), for different branches of the same {$IFDEF} and for properties from allowProperties. If the counterpart (Left/Top, Width/Height …) is missing from the ' +
    'sequence, the message suggests it. High confidence. No quick fix; jump to the first assignment.",',
    '      "bad": "Panel.Left := 8;\nPanel.Left := 40;\nPanel.Width := 200;",',
    '      "good": "Panel.Left := 8;\nPanel.Top := 40;\nPanel.Width := 200;",',
    '      "options": [',
    '        {',
    '          "name": "allowProperties",',
    '          "type": "string-list",',
    '          "default": [',
    '            "Visible",',
    '            "Enabled"',
    '          ],',
    '          "description": "Properties where setting twice may be intended (setter with side effects), patterns with * and ?."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "declared-not-implemented",',
    '      "name": "Declared but not implemented",',
    '      "category": "bug",',
    '      "severity": "error",',
    '      "group": "find-bugs",',
    '      "description": "A method is declared in a class, record or object but has no body in the implementation section. The compiler reports this only when compiling (E2065). A body of the same name wi' +
    'th a different header is reported by signature-mismatch instead. Bodies in include files of the implementation section ({$I}, {$INCLUDE}, also nested) count as well; if one cannot be read, the confide' +
    'nce drops to medium.",',
    '      "bad": "type\n  TFoo = class\n    procedure Run;\n  end;\n\nimplementation\n\nend.",',
    '      "good": "type\n  TFoo = class\n    procedure Run;\n  end;\n\nimplementation\n\nprocedure TFoo.Run;\nbegin\nend;\n\nend.",',
    '      "compilerCodes": [',
    '        "E2065"',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "implemented-not-declared",',
    '      "name": "Implemented but not declared",',
    '      "category": "bug",',
    '      "severity": "error",',
    '      "group": "find-bugs",',
    '      "description": "A method body TFoo.Bar has no declaration of that name in the type. A declaration of the same name with a different header is reported by signature-mismatch instead.",',
    '      "bad": "type\n  TFoo = class\n  end;\n\nimplementation\n\nprocedure TFoo.Run;\nbegin\nend;",',
    '      "good": "type\n  TFoo = class\n  private\n    procedure Run;\n  end;\n\nimplementation\n\nprocedure TFoo.Run;\nbegin\nend;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "setter-recursion",',
    '      "name": "Setter or getter calls itself",',
    '      "category": "bug",',
    '      "severity": "error",',
    '      "group": "find-bugs",',
    '      "description": "A setter assigns to its own property (Name := Value in SetName) or a getter reads it (Result := Name in GetName). The accessor calls itself endlessly and ends in a stack overflow' +
    ' at run time; the compiler stays silent. Quick fix: use the field instead (the field from the property declaration, otherwise F plus the name, if the class has it). Formerly recursive-property-accesso' +
    'r; settings and suppressions with the old ID still apply.",',
    '      "bad": "procedure TKunde.SetName(const Value: string);\nbegin\n  if Name <> Value then\n    Name := Value;\nend;",',
    '      "good": "procedure TKunde.SetName(const Value: string);\nbegin\n  if FName <> Value then\n    FName := Value;\nend;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "hides-virtual",',
    '      "name": "Method hides virtual method",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "A method has the same name as a virtual method of an ancestor but neither overrides nor reintroduces it (compiler warning W1010).",',
    '      "bad": "type\n  TBase = class\n    procedure Run; virtual;\n  end;\n  TFoo = class(TBase)\n    procedure Run;\n  end;",',
    '      "good": "type\n  TBase = class\n    procedure Run; virtual;\n  end;\n  TFoo = class(TBase)\n    procedure Run; override;\n  end;",',
    '      "compilerCodes": [',
    '        "W1010"',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "virtual-instead-of-override",',
    '      "name": "virtual instead of override",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "A descendant declares a method virtual although the ancestor already has a virtual method with the same signature; this starts a new chain instead of overriding.",',
    '      "bad": "type\n  TFoo = class(TBase)\n    procedure Run; virtual;\n  end;",',
    '      "good": "type\n  TFoo = class(TBase)\n    procedure Run; override;\n  end;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "captured-loop-variable",',
    '      "name": "Captured loop variable",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "An anonymous method passed to a deferred API (TThread.Queue, TTask.Run, ...) captures a variable that changes before it runs, such as a for-in loop variable. Delphi captures the ' +
    'variable, not its value. Silent when the anonymous method assigns the variable itself (event handlers that keep a state).",',
    '      "bad": "for S in List do\n  TThread.Queue(nil, procedure begin Memo1.Lines.Add(S); end);",',
    '      "good": "function CaptureS(const AValue: string): TProc;\nbegin\n  Result := procedure begin Memo1.Lines.Add(AValue); end;\nend;\n...\nfor S in List do\n  TThread.Queue(nil, CaptureS(S));",',
    '      "options": [',
    '        {',
    '          "name": "deferredApis",',
    '          "type": "string-list",',
    '          "default": [],',
    '          "description": "Additional deferred APIs (besides TThread.Queue, TTask.Run and others)."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "interface-guid",',
    '      "name": "Interface without GUID",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "An interface declares no GUID. Supports, as and QueryInterface need one. The confidence is high when the interface is used with them in the same file, otherwise low; with such a ' +
    'use Delphi reports E2232 there (like E2232). The quick fix inserts a new GUID. A dispinterface without GUID does not compile; dispinterface-invalid reports it.",',
    '      "bad": "type\n  ISaver = interface\n    procedure Save;\n  end;",',
    '      "good": "type\n  ISaver = interface\n    [''{6C1D2A57-0E3B-4F8A-9B2D-5A7E4C3F1D08}'']\n    procedure Save;\n  end;",',
    '      "compilerCodes": [',
    '        "E2232"',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "duplicate-interface-guid",',
    '      "name": "Two interfaces with the same GUID",',
    '      "category": "bug",',
    '      "severity": "error",',
    '      "group": "find-bugs",',
    '      "description": "Two interfaces in the file declare the same GUID, usually after copying a declaration. Supports and as then mix them up. The quick fix generates a new GUID.",',
    '      "bad": "ILoader = interface\n  [''{6C1D2A57-0E3B-4F8A-9B2D-5A7E4C3F1D08}'']\nend;\nISaver = interface\n  [''{6C1D2A57-0E3B-4F8A-9B2D-5A7E4C3F1D08}'']\nend;",',
    '      "good": "ILoader = interface\n  [''{6C1D2A57-0E3B-4F8A-9B2D-5A7E4C3F1D08}'']\nend;\nISaver = interface\n  [''{0B9E4F21-7C6D-4A3E-8F15-2D9C7B6A4E31}'']\nend;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "self-assignment",',
    '      "name": "Assignment to itself",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "A variable, field or property is assigned to itself. Usually a different value was meant, for example a parameter or another field. If a parameter or local variable hides a field' +
    ' of the same name (Name := Name), Atlas offers Self.Name := Name as the fix.",',
    '      "bad": "FName := FName;",',
    '      "good": "FName := AName;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "exception-not-raised",',
    '      "name": "Exception created but not raised",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "An exception object is created as a statement on its own. Without raise nothing happens and the object leaks.",',
    '      "bad": "if X = nil then\n  EArgumentException.Create(''X missing'');",',
    '      "good": "if X = nil then\n  raise EArgumentException.Create(''X missing'');",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "assert-side-effect",',
    '      "name": "Assert with side effect",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "The argument of Assert changes data (Inc, Dec, a Try… function with an out parameter or a method from the option mutatingMethods). With {$C-} the compiler removes the whole call ' +
    'including the side effect.",',
    '      "bad": "Assert(List.Remove(X) >= 0);",',
    '      "good": "Index := List.Remove(X);\nAssert(Index >= 0);",',
    '      "options": [',
    '        {',
    '          "name": "mutatingMethods",',
    '          "type": "string-list",',
    '          "default": [',
    '            "Add",',
    '            "Delete",',
    '            "Remove",',
    '            "Extract",',
    '            "Clear",',
    '            "Insert"',
    '          ],',
    '          "description": "Methods that change their object."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "ifthen-side-effect",',
    '      "name": "IfThen evaluates both branches",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "IfThen is a function: both branches are evaluated before the call. A nil access or a function call in the branch that is not chosen still happens. High confidence when a branch d' +
    'ereferences a name checked in the condition, medium for a function call.",',
    '      "bad": "S := IfThen(Assigned(X), X.Name, '''');",',
    '      "good": "if Assigned(X) then S := X.Name else S := '''';",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "int32-mul-overflow",',
    '      "name": "Int32 multiplication assigned to Int64",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "Both operands have at most 32 bits, so the product is computed in 32 bits and overflows before it is assigned to the Int64 variable. Cast one operand to Int64.",',
    '      "bad": "Total := Width * Height; // Total: Int64; Width, Height: Integer",',
    '      "good": "Total := Int64(Width) * Height;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "sizeof-pointer",',
    '      "name": "SizeOf of a pointer in Move or FillChar",',
    '      "category": "bug",',
    '      "severity": "error",',
    '      "group": "find-bugs",',
    '      "description": "SizeOf of a pointer, string or dynamic array is the size of the reference (4 or 8 bytes), not of the data. Move and FillChar then copy or clear too little.",',
    '      "bad": "FillChar(Buffer[0], SizeOf(Buffer), 0); // Buffer: TBytes",',
    '      "good": "FillChar(Buffer[0], Length(Buffer) * SizeOf(Buffer[0]), 0);",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "char-to-pchar",',
    '      "name": "Char cast to PChar",',
    '      "category": "bug",',
    '      "severity": "error",',
    '      "group": "find-bugs",',
    '      "description": "PChar(C) with a Char variable turns the character code into an address. A string was meant.",',
    '      "bad": "ShowMessage(PChar(C)); // C: Char",',
    '      "good": "ShowMessage(PChar(string(C)));",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "unrelated-class-cast",',
    '      "name": "Hard cast between unrelated classes",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "TButton(Obj) checks nothing. If the static type of Obj is neither an ancestor nor a descendant of TButton (e.g. TEdit or TForm), the access reads memory of an object with a diffe' +
    'rent layout. Reported only when both types are known for sure, both inheritance chains are known up to TObject and both declarations are always compiled together with the cast. Interfaces, pointers, n' +
    'umbers, TObject as source and casts to or from class references (class of) stay silent, as does the accessor class trick: the target and its ancestors up to a common ancestor declare neither fields no' +
    'r new virtual methods (THackControl = class(TControl)), so the layout is the same. High confidence. Quick fix: (Obj as TButton) checks the type at run time.",',
    '      "bad": "procedure TForm1.EditExit(Sender: TObject);\nvar\n  mEdit: TEdit;\nbegin\n  mEdit := Sender as TEdit;\n  TButton(mEdit).Caption := ''OK'';\nend;",',
    '      "good": "procedure TForm1.EditExit(Sender: TObject);\nvar\n  mEdit: TEdit;\nbegin\n  mEdit := Sender as TEdit;\n  (mEdit as TButton).Caption := ''OK'';\nend;",',
    '      "options": [',
    '        {',
    '          "name": "allowTypes",',
    '          "type": "string-list",',
    '          "default": [],',
    '          "description": "Types that may be hard cast on purpose: a type name (as source or target) or a pair \"Source=Target\"."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "first-char-address",',
    '      "name": "Address of the first character via S[1]",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "@S[1] and PChar(@S[1]) raise a range check error for an empty string with {$R+}; without range checking they yield nil or garbage. The index access also forces a unique copy (Uni' +
    'queString). PChar(S) and Pointer(S) are safe for empty strings too. Applies to string, UnicodeString, WideString, AnsiString, RawByteString and UTF8String, also S[Low(S)]; ShortString, arrays and othe' +
    'r indexes stay silent. Reported only when the type of S is known for sure. High confidence. Quick fix for const parameters: replace with PChar(S) (PAnsiChar for AnsiString types), a surrounding PChar(' +
    '…), PAnsiChar(…), PWideChar(…), PByte(…) or Pointer(…) is replaced as a whole. For other strings the pointer may be used for writing, where the unique copy is intended, so there is no quick fix and th' +
    'e message names UniqueString(S).",',
    '      "bad": "procedure Send(const AText: string);\nbegin\n  WriteBuffer(@AText[1], Length(AText) * SizeOf(Char));\nend;",',
    '      "good": "procedure Send(const AText: string);\nbegin\n  WriteBuffer(PChar(AText), Length(AText) * SizeOf(Char));\nend;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "float-equality",',
    '      "name": "Floating-point comparison with = or <>",',
    '      "category": "bug",',
    '      "severity": "hint",',
    '      "group": "find-bugs",',
    '      "description": "Floating-point values are rarely exactly equal after calculations. Compare with SameValue from System.Math and a tolerance. Comparisons with 0 are not reported.",',
    '      "bad": "if Total = Expected then",',
    '      "good": "if SameValue(Total, Expected) then",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "constructor-on-instance",',
    '      "name": "Constructor called on an instance",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "Create is called on a variable instead of the class. That does not create a new object; with an unassigned variable it crashes. Class references (class of …) are not reported.",',
    '      "bad": "List.Create; // List: TStringList",',
    '      "good": "List := TStringList.Create;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "format-args",',
    '      "name": "Format string does not match its arguments",',
    '      "category": "bug",',
    '      "severity": "error",',
    '      "group": "find-bugs",',
    '      "description": "Format, FmtStr, FormatBuf, StrFmt, StrLFmt, WideFormat, WideFmtStr, Exception.CreateFmt or CreateFmtHelp and TStringBuilder.AppendFormat with a known format string (a literal, li' +
    'terals joined with +, a const or resourcestring of the file or the index) whose placeholders do not match the argument list [...]: an invalid placeholder (%q, ''%'' or ''%5'' at the end, %0: without a typ' +
    'e letter), fewer arguments than placeholders, or an argument of the wrong type: %d %u %x take only integers, %e %f %g %n %m only floating-point numbers, %s strings, characters and variants, %p pointer' +
    's and objects, a * for width or precision an integer; variants fit everywhere. Boolean and enumeration values are reported at every type letter with Ord(...) or BoolToStr(..., True) as advice. All of ' +
    'this raises EConvertError at runtime. An argument behind the last used one is reported with medium confidence (only without an index in the format string), it is never printed. Types are only checked ' +
    'when they are known for sure; format strings from variables, index * and ranges stay silent. Own routines named Format stay silent when name resolution finds them. Shares its format string parser with' +
    ' format-without-settings. No quick fix. High confidence.",',
    '      "bad": "Result := Format(''%d orders for %s'', [ACustomer.Name]);",',
    '      "good": "Result := Format(''%d orders for %s'', [ACustomer.OrderCount, ACustomer.Name]);",',
    '      "options": [',
    '        {',
    '          "name": "formatMethods",',
    '          "type": "string-list",',
    '          "default": [],',
    '          "description": "Further routines with a format string followed by an array of const argument list, e.g. \"TLogger.LogFmt\" or \"Protokoll\". With a dot the method name after any qualifier co' +
    'unts when name resolution cannot find the routine."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "text-concat-without-space",',
    '      "name": "Text joined without a space",',
    '      "category": "bug",',
    '      "severity": "hint",',
    '      "group": "find-bugs",',
    '      "description": "Two string literals are joined with + and at the seam there is neither a space nor a separator: ''Bli Bla Blubb'' + ''Bla Bla Bla'' gives Bli Bla BlubbBla Bla Bla. Reported when a le' +
    'tter or digit meets a letter or digit, or , ; : ! ? meets a capital letter. Silent when the joined text does not look like text for people (identifiers, class names, at least three letters and a space' +
    ' are needed), when the word at the seam is a path, URL, mail address, identifier with _ or markup, when the left text ends with a format placeholder (%s can be the separator itself) and for long texts' +
    ' wrapped by a tool (left literal with at least wrapLength characters, usually split in the middle of a word). A period counts as part of a name: it is never a seam (''System.'' + ''SysUtils''), and a word' +
    ' at the seam with a period inside (Unit.Class, Unit1.pas, 1.2) stays silent. SQL is not exempt: ''SELECT a FROM t'' + ''WHERE x'' is a real error. Medium confidence. Option expressions (off by default, lo' +
    'w confidence) also reports a literal next to an expression (''Loading '' + Name is fine, ''Loading'' + Name is not); separators such as sLineBreak, PathDelim or QuotedStr(…) stay silent. Quick fix: a spac' +
    'e at the end of the left text (with an expression on the left at the start of the right text).",',
    '      "bad": "ShowMessage(''Bli Bla Blubb'' + ''Bla Bla Bla'');",',
    '      "good": "ShowMessage(''Bli Bla Blubb '' + ''Bla Bla Bla'');",',
    '      "options": [',
    '        {',
    '          "name": "wrapLength",',
    '          "type": "integer",',
    '          "default": 120,',
    '          "description": "Left literals with at least this many characters count as wrapped by a tool and stay silent. 0 reports them too."',
    '        },',
    '        {',
    '          "name": "expressions",',
    '          "type": "boolean",',
    '          "default": false,',
    '          "description": "Also report a text literal next to an expression without a space (''Error in'' + FileName, Name + ''was deleted''), with low confidence."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "unresolved-identifier",',
    '      "name": "Unresolved identifier",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "An identifier in a statement is declared neither in the unit nor in the units it uses (like compiler error E2003). Checked while typing, without the compiler; with blocks and asm' +
    ' are skipped. After a dot the rule also reports a member that the type before it lacks, even invisibly (like E2003), when that type is surely and completely known: a class, object, record, interface o' +
    'r enumeration from the index, not generic, with known ancestors. While a unit from uses is missing from the index, the rule stays silent except for members without an object (see below). Old object sy' +
    'ntax: in New(P, Init) and Dispose(P, Done) the second argument is a constructor or destructor of the object type behind P; if that type lacks it, the rule reports like E2601 or E2602, and Fail outside' +
    ' a constructor like E2078. A member of a class of this file used without an object in a free routine (List.OnSelectItem := ListSelectItem in procedure CreateList(AFrame: TFrame)) gets its own message,' +
    ' even without System in the index, but then only for methods used as a value; quick fix: put the parameter of the class type in front (AFrame.ListSelectItem). Needs the units of the `uses` clauses in ' +
    'the index (#2993): for a unit that is missing there (not on the search paths, only as .dcu, excluded by `index.exclude`, parse error) the rule checks only partly; `get_index_coverage` lists the gaps a' +
    'nd the rules they affect.",',
    '      "bad": "procedure Foo;\nbegin\n  Lst.Add(''x'');\nend;",',
    '      "good": "procedure Foo;\nvar\n  Lst: TStringList;\nbegin\n  Lst := TStringList.Create;\n  Lst.Add(''x'');\nend;",',
    '      "compilerCodes": [',
    '        "E2003",',
    '        "E2601",',
    '        "E2602",',
    '        "E2078"',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "type-used-before-declaration",',
    '      "name": "Type used before its declaration",',
    '      "category": "bug",',
    '      "severity": "error",',
    '      "group": "find-bugs",',
    '      "description": "A class, interface, record or other type is used in a type declaration (field, parameter, result, property, generic argument, class of) but declared only further down in the same' +
    ' scope (like compiler error E2003). Ancestors, aliases and pointer types are not reported, nor is class of to a class declared further down in the same type block (dcc accepts that) or a name that app' +
    'ears further down only as an alias or descendant of the same-named type of another unit (TX = UnitY.TX or TX = class(UnitY.TX): before it, UnitY.TX from uses applies). Quick fixes: add a forward decla' +
    'ration at the start of the type block, merge type blocks (const, var and label sections in between move in front of the first block) or move a record up in front of its first user; without a safe fix ' +
    'the message gives the reason.",',
    '      "bad": "type\n  TTree = class\n    FRoot: TNode;\n  end;\n  TNode = class\n  end;",',
    '      "good": "type\n  TNode = class;\n  TTree = class\n    FRoot: TNode;\n  end;\n  TNode = class\n  end;",',
    '      "compilerCodes": [',
    '        "E2003"',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "operator-precedence",',
    '      "name": "Precedence of not overlooked",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "In Pascal not binds more tightly than in and comparisons: not X in Set means (not X) in Set, not A = B means (not A) = B, and on integers not works bitwise. The rule reports thes' +
    'e forms when the declared type of the operand shows that this cannot be meant (not Boolean). not E is T means (not E) is T and does not compile in Delphi for any type (E2015, Free Pascal accepts it); ' +
    'the rule always reports it. Quick fix: add parentheses, not (X in Set).",',
    '      "bad": "if not Zustand in [zsOffen, zsGesperrt] then\n  Bearbeiten;",',
    '      "good": "if not (Zustand in [zsOffen, zsGesperrt]) then\n  Bearbeiten;",',
    '      "compilerCodes": [',
    '        "E2015"',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "empty-statement",',
    '      "name": "Empty statement after then, do or else",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "A semicolon right after then, do or else ends the statement: the following line always runs, or the loop spins empty. An empty begin … end after then, do or else is reported too,' +
    ' unless it contains an explanatory comment (option allowCommented) or code for other platforms in {$IFDEF}/{$ELSE}. A semicolon right before end, until, except or finally changes nothing and is not re' +
    'ported. Quick fix: remove the semicolon.",',
    '      "bad": "if Liste.Count = 0 then;\n  raise EKeineDaten.Create(''Keine Daten'');",',
    '      "good": "if Liste.Count = 0 then\n  raise EKeineDaten.Create(''Keine Daten'');",',
    '      "options": [',
    '        {',
    '          "name": "allowCommented",',
    '          "type": "boolean",',
    '          "default": true,',
    '          "description": "Do not report begin { intentionally empty } end."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "loop-off-by-one",',
    '      "name": "Loop runs one step too far",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "for I := 0 to List.Count or to Length(A) over zero-based lists and arrays reads one element past the end when the body indexes List[I] or A[I]. With one-based strings it is the o' +
    'ther way round: S[0] (Delphi reports E2157) and for I := 0 to Length(S) read before the first character; {$ZEROBASEDSTRINGS ON} is taken into account. Quick fix: add - 1 or use High(A); for strings Lo' +
    'w(S) and High(S). The option countNames lists the names that return a count.",',
    '      "bad": "for I := 0 to Kunden.Count do\n  Ausgabe(Kunden[I].Name);",',
    '      "good": "for I := 0 to Kunden.Count - 1 do\n  Ausgabe(Kunden[I].Name);",',
    '      "options": [',
    '        {',
    '          "name": "countNames",',
    '          "type": "string-list",',
    '          "default": [',
    '            "Count",',
    '            "Length"',
    '          ],',
    '          "description": "Names that return a count (property like Count or function like Length)."',
    '        }',
    '      ],',
    '      "compilerCodes": [',
    '        "E2157"',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "collection-modified-in-loop",',
    '      "name": "List modified inside its own loop",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "Delete, Remove, Add or another method from the option mutatingMethods is called on the list that the loop is walking forwards by index or with for … in. Forwards, Delete skips th' +
    'e next element and runs past the end, Add is not visited and Insert visits the same element twice; with for … in the RTL raises an exception. A Break or Exit without a condition after the call in the ' +
    'same block ends the loop and stays silent (a Break in an inner loop does not count), downto loops too. Quick fix for index loops: rewrite as downto; for for … in collect the elements and change the li' +
    'st after the loop.",',
    '      "bad": "for I := 0 to Liste.Count - 1 do\n  if Liste[I].Erledigt then\n    Liste.Delete(I);",',
    '      "good": "for I := Liste.Count - 1 downto 0 do\n  if Liste[I].Erledigt then\n    Liste.Delete(I);",',
    '      "options": [',
    '        {',
    '          "name": "mutatingMethods",',
    '          "type": "string-list",',
    '          "default": [',
    '            "Add",',
    '            "Insert",',
    '            "Delete",',
    '            "Remove",',
    '            "Extract",',
    '            "Clear"',
    '          ],',
    '          "description": "Methods that change the list."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "deref-before-nil-check",',
    '      "name": "Used first, checked for nil later",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "X is dereferenced (X.Field, X.Method, X^) and only afterwards checked with Assigned(X), X <> nil or X = nil. Either the check is superfluous or the access before it can crash. Re' +
    'ported only when every path to the check passes the access and X was not checked before; a new assignment, FreeAndNil(X), passing X or one of its fields or elements (X.Field, X[I]) to a routine and, f' +
    'or fields and global variables, any call in between end the path. Medium confidence. When the check is an if without else directly after the access in the same block, the quick fix moves the access in' +
    'to it. The finding carries the way (path): the assignment or the conditions and loops through which X can be nil, the access and the later check as numbered steps (①②③), shown in the editor with a bar' +
    ' \"Step n of m\", in the Atlas Findings window as sub-rows, and in --check as path (JSON) and codeFlows (SARIF); setting problems.findingPath.",',
    '      "bad": "Titel := Kunde.Name;\nif Assigned(Kunde) then\n  Anzeigen(Kunde);",',
    '      "good": "if Assigned(Kunde) then\nbegin\n  Titel := Kunde.Name;\n  Anzeigen(Kunde);\nend;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "nil-result-dereferenced",',
    '      "name": "Result that can be nil used without a check",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "A function that returns nil when nothing is found (FindComponent, FindField, TJSONObject.GetValue, FindValue, Get, TRttiContext.GetType and FindType, TRttiType.GetProperty, GetFi' +
    'eld, GetMethod and GetIndexedProperty, FindControl, GetParentForm, Screen.ActiveForm, GetClass) is dereferenced directly (member access, hard cast or as with access), or the result is stored in a loca' +
    'l variable that is used without Assigned, <> nil, an = nil exit or is before. The access violation does not name the missing entry. Silent when the same query is checked earlier in the routine (a chec' +
    'k on a cast or alias of the same object with the same arguments counts), in a try with except, for GetValue<T> (raises its own exception), for GetType(X.ClassType) (every class has RTTI), for Free, fo' +
    'r own methods of the same name (resolved through the symbol index) and for FindComponent(''Name'') of the own form when the form file contains the name. The quick fix (never safe) is offered only for X ' +
    ':= J.GetValue(''k'').Value with a string target and writes TryGetValue<string>; a missing name then leaves X empty.",',
    '      "bad": "TButton(FindComponent(''btnAbbrechen'')).Caption := ''Cancel'';\nmName := AJson.GetValue(''name'').Value;",',
    '      "good": "if not AJson.TryGetValue<string>(''name'', mName) then\n  mName := '''';\nmButton := FindComponent(''btnAbbrechen'') as TButton;\nif Assigned(mButton) then\n  mButton.Caption := ''Cancel'';",',
    '      "options": [',
    '        {',
    '          "name": "nilSources",',
    '          "type": "string-list",',
    '          "default": [',
    '            "TComponent.FindComponent",',
    '            "TDataSet.FindField",',
    '            "TJSONObject.GetValue",',
    '            "TJSONValue.FindValue",',
    '            "TJSONObject.Get",',
    '            "TRttiContext.GetType",',
    '            "TRttiContext.FindType",',
    '            "TRttiType.GetProperty",',
    '            "TRttiType.GetField",',
    '            "TRttiType.GetMethod",',
    '            "TRttiType.GetIndexedProperty",',
    '            "FindControl",',
    '            "GetParentForm",',
    '            "TScreen.ActiveForm",',
    '            "GetClass"',
    '          ],',
    '          "description": "Functions and properties whose result can be nil, as Type.Member or the name of a free routine."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "missing-inherited",',
    '      "name": "Constructor or destructor without inherited",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "A constructor, or an override of Destroy, AfterConstruction or BeforeDestruction, does not call inherited, in any class whose ancestor is not TObject. Constructors are reported o' +
    'nly if an ancestor declares a constructor of its own (file, index or a known RTL/VCL class) and the constructor does not call another constructor of the same class. For components, Destroy is reported' +
    ' only by component-missing-inherited. High confidence. Quick fix: insert inherited; at the end of Destroy and BeforeDestruction, at the start of constructors and AfterConstruction; a constructor with ' +
    'parameters without override gets inherited Create;.",',
    '      "bad": "destructor TExport.Destroy;\nbegin\n  FDatei.Free;\nend;",',
    '      "good": "destructor TExport.Destroy;\nbegin\n  FDatei.Free;\n  inherited;\nend;",',
    '      "options": [',
    '        {',
    '          "name": "methods",',
    '          "type": "string-list",',
    '          "default": [',
    '            "Create",',
    '            "Destroy",',
    '            "AfterConstruction",',
    '            "BeforeDestruction"',
    '          ],',
    '          "description": "Checked methods; Create stands for all constructors whose name starts with Create."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "inherited-order",',
    '      "name": "inherited in the wrong place",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "In a destructor, inherited (inherited; or inherited Destroy) stands as a statement of the method body before a later statement frees a field of the class itself (F.Free, F.Dispos' +
    'eOf, FreeAndNil(F), also with Self.): the ancestor may still call virtual methods that need the field. Classes whose chain contains a class with Thread in its name stay silent, because TThread.Destroy' +
    ' waits for Execute and belongs at the start there. In a constructor, the statements before inherited access a field or property inherited from an ancestor (resolved through the file and the index; own' +
    ' fields, parameters and local variables do not count), while the ancestor is not set up yet. missing-inherited reports a missing inherited; this rule the order. Medium confidence. Quick fix: move inhe' +
    'rited to the end of the destructor or the start of the constructor; not when the arguments of inherited Create use local variables set before.",',
    '      "bad": "destructor TExport.Destroy;\nbegin\n  inherited;\n  FDatei.Free;\nend;",',
    '      "good": "destructor TExport.Destroy;\nbegin\n  FDatei.Free;\n  inherited;\nend;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "inherited-wrong-method",',
    '      "name": "inherited calls a different method",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "In the overridden method Speichern there is inherited Laden(…) instead of inherited Speichern(…), usually after copying a method. Only calls count (inherited Name as a statement ' +
    'or with parentheses); inherited Caption without parentheses may be a property. Silent in constructors (inherited Create(nil), CreateNew), in methods without override and when the method also calls its' +
    'elf in the ancestor (inherited; or inherited Speichern), which makes the other call intentional. Also silent when the class overrides the called method itself without calling the ancestor there: inher' +
    'ited then bypasses it on purpose (sorted set: its own Insert is blocked, Add inserts through inherited Insert at the sorted position). Pairs from the option allowed stay silent. High confidence. Quick' +
    ' fix: replace the name with the method''s own, when the number of arguments matches its parameters.",',
    '      "bad": "procedure TKundenForm.Speichern;\nbegin\n  inherited Laden;\n  Protokollieren;\nend;",',
    '      "good": "procedure TKundenForm.Speichern;\nbegin\n  inherited Speichern;\n  Protokollieren;\nend;",',
    '      "options": [',
    '        {',
    '          "name": "allowed",',
    '          "type": "string-list",',
    '          "default": [],',
    '          "description": "Allowed pairs \"Method>inherited method\", patterns with * and ?, e.g. \"Speichern>Pruefen\"."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "getter-side-effect",',
    '      "name": "Getter changes the state",',
    '      "category": "code-smell",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "The read method of a property assigns fields or properties of its own object (FAbrufe, Self.FWert, inherited fields as well), calls Inc/Dec/Include/Exclude on them or passes a ne' +
    'wly created object to a method of a field (FListe.Add(TEintrag.Create)). The debugger evaluates getters when displaying them and so changes the state. Lazy initialization is allowed: an enclosing if t' +
    'ests something that its branch assigns (if FListe = nil then FListe := …, if Result = nil then … FListe := Result, if not FGeladen then … FGeladen := True). Local variables with the same name as a fie' +
    'ld, Result, methods without a property and anonymous methods stay silent. One message per getter and field. Medium confidence. No quick fix.",',
    '      "bad": "function TZaehler.GetWert: Integer;\nbegin\n  Inc(FAbrufe);\n  Result := FWert;\nend;",',
    '      "good": "function TZaehler.GetWert: Integer;\nbegin\n  Result := FWert;\nend;",',
    '      "options": [',
    '        {',
    '          "name": "allowLazyInit",',
    '          "type": "boolean",',
    '          "default": true,',
    '          "description": "Allow lazy initialization in the getter (if FListe = nil then FListe := …)."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "equals-without-gethashcode",',
    '      "name": "Equals without GetHashCode",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "A class overrides Equals but not GetHashCode (or the other way round). In TDictionary and THashSet with the default comparer equal objects then do not find each other. Silent whe' +
    'n an ancestor overrides the counterpart, when the ancestor chain is not known completely and for Equals without override. Also applies to records of the file with class operator Equal used as keys of ' +
    'TDictionary, TObjectDictionary, THashSet or TMultiMap without a comparer (Create without arguments or only with constants such as capacity or ownership): the default comparer compares records byte by ' +
    'byte, which is only wrong for fields of type string, Variant, floating point, interface or TArray; records with only such ordinal fields stay silent. High confidence. Quick fix for classes: declare Ge' +
    'tHashCode after Equals and implement it after the body of Equals with THashBobJenkins over the own fields that Equals compares (case-insensitively via LowerCase when Equals uses SameText), adding Syst' +
    'em.Hash to uses.",',
    '      "bad": "  TKundenNr = class\n    function Equals(Obj: TObject): Boolean; override;\n  end;",',
    '      "good": "  TKundenNr = class\n    function Equals(Obj: TObject): Boolean; override;\n    function GetHashCode: Integer; override;\n  end;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "managed-type-raw-memory",',
    '      "name": "FillChar, Move or GetMem on managed types",',
    '      "category": "bug",',
    '      "severity": "error",',
    '      "group": "find-bugs",',
    '      "description": "FillChar, ZeroMemory, FillMemory, Move, CopyMemory, GetMem or FreeMem on a variable whose type contains strings, interfaces, dynamic arrays or variants (records, static arrays an' +
    'd aliases are resolved in the file and in the index). Reference counts are overwritten or skipped: leaks, double frees, access violations. Only plain variables (X, @X, P^) are checked; array elements ' +
    'such as S[1] and types that cannot be resolved stay silent. High confidence. Quick fixes: FillChar(X, SizeOf(X), 0) becomes X := Default(T), Move(A, B, SizeOf(T)) becomes B := A, GetMem(P, SizeOf(T)) ' +
    'becomes New(P) and FreeMem(P) becomes Dispose(P); otherwise Initialize and Finalize help.",',
    '      "bad": "FillChar(Adresse, SizeOf(Adresse), 0);",',
    '      "good": "Adresse := Default(TAdresse);",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "pchar-of-temporary",',
    '      "name": "PChar of a temporary string",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "PChar (PWideChar, PAnsiChar) of a temporary string, such as a concatenation with a string (S + ''.bak'') or a function result (IntToStr(N)), is stored in a variable, a field or Res' +
    'ult, or passed to PostMessage, PostThreadMessage, SendNotifyMessage or SendMessageCallback (also behind LPARAM(…)). The temporary string is released after the statement, so the pointer points to freed' +
    ' memory. Passing it to an ordinary call such as CopyFile is fine. High confidence. Quick fix for local variables: keep the intermediate result in an inline string variable.",',
    '      "bad": "Ziel := PChar(Pfad + ''.bak'');\nCopyFile(PChar(Pfad), Ziel, False);",',
    '      "good": "var ZielText: string := Pfad + ''.bak'';\nZiel := PChar(ZielText);\nCopyFile(PChar(Pfad), Ziel, False);",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "out-param-read",',
    '      "name": "out parameter read before it is set",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "An out parameter is read before the routine sets it on some path through the control flow. For managed types (string, interfaces, dynamic arrays, Variant) the caller has already ' +
    'cleared it, so the old value is gone; for other types the value is undefined. Usually var was meant. Uses the control flow graph cannot follow (passing the parameter to a routine, setting a field of i' +
    't, @Param) stay silent. High confidence. Quick fix: out becomes var in the implementation and in the declaration. The finding carries the way (path): the parameter the call leaves unset, the condition' +
    's and loops up to the read, and the read as numbered steps (①②③), shown in the editor with a bar \"Step n of m\", in the Atlas Findings window as sub-rows, and in --check as path (JSON) and codeFlows ' +
    '(SARIF); setting problems.findingPath.",',
    '      "bad": "procedure Anhaengen(out Text: string);\nbegin\n  Text := Text + sLineBreak + ''Ende'';\nend;",',
    '      "good": "procedure Anhaengen(var Text: string);\nbegin\n  Text := Text + sLineBreak + ''Ende'';\nend;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "noreturn-returns",',
    '      "name": "noreturn routine can return normally",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "A routine marked noreturn (Delphi 13 and later) may only end through raise, Abort, Halt, RunError or a call to another noreturn routine. When a path reaches the end of the body o' +
    'r an Exit, the routine returns normally; the compiler has dropped the code after the call, the behaviour is undefined. The directive counts on the implementation and on the declaration (interface, cla' +
    'ss). Calls whose target neither the file, the standard routines nor the symbol index knows might be noreturn themselves and end the path too, so only paths made of known statements are reported. Incom' +
    'plete control flow (asm, syntax errors) stays silent. Exit is reported at the statement, the end of the body at the routine name. High confidence. No quick fix.",',
    '      "bad": "procedure Fehler(const AText: string); noreturn;\nbegin\n  if AText <> '''' then\n    raise EImport.Create(AText);\nend;",',
    '      "good": "procedure Fehler(const AText: string); noreturn;\nbegin\n  if AText = '''' then\n    raise EImport.Create(''Unbekannter Fehler'');\n  raise EImport.Create(AText);\nend;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "stringlist-unsorted",',
    '      "name": "Find or Duplicates on an unsorted TStringList",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "Find on a TStringList or THashedStringList that is created in the unit but never sorted: Find searches binary and returns wrong results on an unsorted list. The same holds for Du' +
    'plicates := dupIgnore or dupError, which only works on sorted lists. Sorted counts as Sorted := True (or any value other than False), Sort, CustomSort, Create(Duplicates, True, ...) and with List do. ' +
    'A list passed to a routine or assigned to another variable stays silent. Locals are tracked per routine, fields across the unit. Medium confidence. Quick fixes: Sorted := True after the creation (not ' +
    'offered when the list uses Insert, Move or Exchange, which raise on sorted lists) and, for if List.Find(S, I) then, I := List.IndexOf(S) with if I >= 0.",',
    '      "bad": "Namen := TStringList.Create;\nNamen.LoadFromFile(Datei);\nif Namen.Find(Suche, Index) then\n  Namen.Delete(Index);",',
    '      "good": "Namen := TStringList.Create;\nNamen.Sorted := True;\nNamen.LoadFromFile(Datei);\nif Namen.Find(Suche, Index) then\n  Namen.Delete(Index);",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "writeln-in-gui-app",',
    '      "name": "Writeln in a program without console",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "Write, Writeln, Read or Readln on standard input or output in a program without a console: at run time Writeln raises EInOutError (I/O error 105), Readln I/O error 104. The appli' +
    'cation type comes from DCC_ConsoleTarget in the .dproj and {$APPTYPE CONSOLE} in the .dpr (also inside {$IFDEF}); units are only checked when they belong to the loaded project, a .dpr without project ' +
    'on its own. Libraries and packages stay silent. Calls with a text file as first argument, calls under if IsConsole, routines of the same name declared in the unit and Read/Write inside methods (TStrea' +
    'm.Read) are exempt. High confidence. Quick fix for Write and Writeln: replace with OutputDebugString(PChar(...)) and add Winapi.Windows; numbers and Boolean go through IntToStr, FloatToStr and BoolToS' +
    'tr. Option replacement sets another target, e.g. Log.Info or Logger.Log(TLogLevel.Info, %s). No fix for width specifiers (X:5) or arguments of unknown type.",',
    '      "bad": "procedure TfrmHaupt.btnStartClick(Sender: TObject);\nbegin\n  Writeln(''Start: '', TimeToStr(Now));\nend;",',
    '      "good": "procedure TfrmHaupt.btnStartClick(Sender: TObject);\nbegin\n  OutputDebugString(PChar(''Start: '' + TimeToStr(Now)));\nend;",',
    '      "options": [',
    '        {',
    '          "name": "replacement",',
    '          "type": "string",',
    '          "default": "OutputDebugString",',
    '          "description": "Replacement for Write and Writeln in the quick fix; %s stands for the text."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "duplicate-condition",',
    '      "name": "Duplicate condition or identical branches",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "The same condition twice in an if ... else if chain (the later branch is never reached), identical then and else branches, the same operand twice in an and, or or xor chain, and ' +
    'comparisons of an expression with itself (X = X, X < X). Usually a copy error. Expressions are compared by their tokens without whitespace, comments and case. Chains with calls that may change state (' +
    'anything but SameText, Length, Assigned, Pos and similar pure functions, or Read, Next, Pop, Random ...) stay silent, as do float self-comparisons (NaN check X <> X) and comparisons on class members s' +
    'uch as TFoo.Shared = TFoo.Shared. High confidence. No quick fix; the action jumps to the first occurrence.",',
    '      "bad": "if Betrag > 1000 then\n  Stufe := 3\nelse if Betrag > 500 then\n  Stufe := 2\nelse if Betrag > 1000 then\n  Stufe := 1;",',
    '      "good": "if Betrag > 1000 then\n  Stufe := 3\nelse if Betrag > 500 then\n  Stufe := 2\nelse if Betrag > 100 then\n  Stufe := 1;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "case-missing-enum-value",',
    '      "name": "case over an enumeration without all values",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "A case over an enumerated type without else does not cover all values; a value added later silently falls through. The message names the missing values. The type of the selector ' +
    '(variable, parameter, field or chain A.B) comes from name resolution, the values from the index or the unit itself; aliases are followed. Ranges (bsNeu..bsBezahlt) and lists count as present. Selector' +
    's with calls, integer and unknown types stay silent. With option requireElse a case with else is reported as well. High confidence. Quick fix \"Add missing values (n)\" adds empty branches in declarat' +
    'ion order before else or end, with type prefix when the labels use one ({$SCOPEDENUMS ON}).",',
    '      "bad": "case Bestellung.Status of\n  bsNeu: Anlegen;\n  bsBezahlt: Versenden;\nend;",',
    '      "good": "case Bestellung.Status of\n  bsNeu: Anlegen;\n  bsBezahlt: Versenden;\n  bsStorniert: ;\n  bsZurueck: ;\nend;",',
    '      "options": [',
    '        {',
    '          "name": "requireElse",',
    '          "type": "boolean",',
    '          "default": false,',
    '          "description": "Also report case statements with else when values are missing."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "pair-without-finally",',
    '      "name": "Paired calls without try/finally",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "Generalises lock-without-finally (whose lock pairs stay there) to other pairs: DisableControls/EnableControls, BeginUpdate/EndUpdate, FindFirst/FindClose (also in if FindFirst(..' +
    '.) = 0 then begin ... end), Reset, Rewrite or Append/CloseFile, GetMem or AllocMem/FreeMem and Screen.Cursor := ... with a later Screen.Cursor := .... Reported when the closing call stands unprotected' +
    ' later in the same statement list with at least one statement in between; an exception there leaves the state hanging. Both calls must use the same receiver or argument. Overlapping pairs are reported' +
    ' together. High confidence. Quick fix: wrap the statements in between in try/finally with the closing calls, when the closing calls follow each other directly. Option pairs adds own pairs.",',
    '      "bad": "Screen.Cursor := crHourGlass;\nTabelle.DisableControls;\nImportieren;\nTabelle.EnableControls;\nScreen.Cursor := crDefault;",',
    '      "good": "Screen.Cursor := crHourGlass;\nTabelle.DisableControls;\ntry\n  Importieren;\nfinally\n  Tabelle.EnableControls;\n  Screen.Cursor := crDefault;\nend;",',
    '      "options": [',
    '        {',
    '          "name": "pairs",',
    '          "type": "json",',
    '          "default": [],',
    '          "description": "Additional pairs as [{\"open\": \"Freeze\", \"close\": \"Thaw\"}], optionally with openArg/closeArg."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "unchecked-conversion",',
    '      "name": "Unchecked conversion of input from outside",',
    '      "category": "bug",',
    '      "severity": "hint",',
    '      "group": "find-bugs",',
    '      "description": "StrToInt, StrToInt64, StrToFloat, StrToDate, StrToDateTime or StrToCurr applied directly to input from outside (Edit.Text, Grid.Cells[...], Memo.Lines[...], also inside Trim) out' +
    'side the try part of a try/except. The input also comes from INI files and the registry (ReadString), list entries (Values[...], ValueFromIndex[...]), the command line (ParamStr), the environment (Get' +
    'EnvironmentVariable), JSON (TJSONValue.Value) and database fields (TField.AsString). Invalid input or an empty value raises EConvertError with an English message. try/finally does not count as protect' +
    'ion. Medium confidence. Quick fix for X := StrToInt(Edit.Text); as its own statement, when X is a variable or field of the matching type: if not TryStrToInt(Edit.Text, X) then raise EConvertError.Crea' +
    'te(''X ist keine Zahl''). For StrToInt(Ini.ReadString(S, K, ''8080'')) with a number as the default, the safe quick fix is Ini.ReadInteger(S, K, 8080); it returns the default for an empty or invalid value' +
    ' instead of raising. format-without-settings additionally reports locale-dependent conversions without TFormatSettings; conversion-always-fails reports conversions whose fixed argument always fails. O' +
    'ptions functions and sources choose the checked conversions and the sources that count as input.",',
    '      "bad": "Menge := StrToInt(edtMenge.Text);",',
    '      "good": "if not TryStrToInt(edtMenge.Text, Menge) then\n  raise EConvertError.Create(''Menge ist keine Zahl'');",',
    '      "options": [',
    '        {',
    '          "name": "functions",',
    '          "type": "string-list",',
    '          "default": [',
    '            "StrToInt",',
    '            "StrToInt64",',
    '            "StrToFloat",',
    '            "StrToDate",',
    '            "StrToDateTime",',
    '            "StrToCurr"',
    '          ],',
    '          "description": "Checked conversions."',
    '        },',
    '        {',
    '          "name": "sources",',
    '          "type": "string-list",',
    '          "default": [',
    '            "Text",',
    '            "Cells",',
    '            "Lines",',
    '            "Values",',
    '            "ValueFromIndex",',
    '            "ParamStr",',
    '            "GetEnvironmentVariable",',
    '            "TIniFile.ReadString",',
    '            "TMemIniFile.ReadString",',
    '            "TCustomIniFile.ReadString",',
    '            "TRegistryIniFile.ReadString",',
    '            "TRegistry.ReadString",',
    '            "TJSONValue.Value",',
    '            "TField.AsString"',
    '          ],',
    '          "description": "Sources that count as input from outside: a property name (Text, Cells, Values), a routine name (ParamStr) or Type.Member (TIniFile.ReadString, TField.AsString), the latter r' +
    'esolved through the declaration."',
    '        }',
    '      ],',
    '      "safeFix": true',
    '    },',
    '{',
    '      "id": "conversion-always-fails",',
    '      "name": "Conversion with a fixed argument always fails",',
    '      "category": "bug",',
    '      "severity": "error",',
    '      "group": "find-bugs",',
    '      "description": "StrToInt, StrToInt64, StrToUInt, StrToUInt64, EncodeDate, EncodeTime, EncodeDateTime, StrToBool or StringToGUID with fixed arguments (literals, constants of the unit and +) that ' +
    'always raise EConvertError: a text that is no number or exceeds the range of the type (decimal and hexadecimal), a date outside the calendar (leap years respected, also when only some arguments are fi' +
    'xed, such as month 13, April 31 or February 30), a time outside 0..23:0..59:0..59.0..999, a text other than True, False and numbers for StrToBool and a malformed GUID. Silent for variables, in the try' +
    ' part of a try/except, in a method passed to WillRaise, Throws, CheckException or ExpectException, in a test with [WillRaise] or [ExpectedException], for a routine of the same name in the project and ' +
    'when the unit changes TrueBoolStrs. High confidence. There is no quick fix, because the right value is unknown. The locale-dependent StrToFloat(''1.5'') is reported by format-without-settings; unchecked' +
    '-conversion reports conversions of input from outside.",',
    '      "bad": "mDatum := EncodeDate(2026, 2, 30);\nmPort := StrToInt('''');",',
    '      "good": "mDatum := EncodeDate(2028, 2, 29);\nmPort := StrToIntDef('''', 8080);",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "dictionary-get-without-check",',
    '      "name": "Dictionary access without key check",',
    '      "category": "bug",',
    '      "severity": "hint",',
    '      "group": "find-bugs",',
    '      "description": "Dict[Key] or Dict.Items[Key] is read on a TDictionary or TObjectDictionary (also through a type alias of the file) although neither ContainsKey nor TryGetValue checked the same k' +
    'ey earlier in the routine. The rule stays silent when the routine fills the dictionary itself beforehand (Add, AddOrSetValue, TryAdd, Dict[K] := ...) or when the key stems from Keys or the pairs (for ' +
    'K in Dict.Keys, Names := Dict.Keys.ToArray, for Pair in Dict with K := Pair.Key). A missing key raises EListError. Medium confidence. Quick fix for X := Dict[Key]; as its own statement, when X is a va' +
    'riable of the value type: if not Dict.TryGetValue(Key, X) then X := 0 (or '''', False, Default(T)).",',
    '      "bad": "Preis := Preise[Artikel.Nummer];",',
    '      "good": "if not Preise.TryGetValue(Artikel.Nummer, Preis) then\n  Preis := 0;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "event-call-without-assigned",',
    '      "name": "Event called without Assigned check",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "FOnChange(Self) or OnChange(Self) is called in a method of the class without Assigned(FOnChange) or FOnChange <> nil guarding the call: without a handler an access violation foll' +
    'ows. Events are fields and properties of the class with a method pointer or reference type (procedure ... of object, reference to ..., TNotifyEvent, TProc/TFunc, types ending in Event, procedural type' +
    's of the unit or the index). Guards: the then branch of a condition with Assigned (also while), the else branch of not Assigned, \"Assigned(F) and\" before the call (also in parentheses), or \"if not ' +
    'Assigned(F) then Exit/raise\" before it, including a flag variable or a parameterless method of the class whose Result contains Assigned(F). Fields that a constructor sets to a value (injected depende' +
    'ncies such as FReadText := AReadText), properties reading them and local names that shadow the event stay silent. High confidence. Quick fix: wrap the call in \"if Assigned(F) then\" when it is a stat' +
    'ement of its own in a block.",',
    '      "bad": "procedure TZaehler.Erhoehen;\nbegin\n  Inc(FWert);\n  FOnChange(Self);\nend;",',
    '      "good": "procedure TZaehler.Erhoehen;\nbegin\n  Inc(FWert);\n  if Assigned(FOnChange) then\n    FOnChange(Self);\nend;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "create-without-assignment",',
    '      "name": "Object created and lost at once",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "TStringList.Create; as a statement of its own: the object is created but stored nowhere and never freed (memory leak). Silent for components with an owner (first argument Self, O' +
    'wner, AOwner, Application, or a TComponent descendant with an argument other than nil), threads (they free themselves with FreeOnTerminate), records, unknown classes with arguments and classes listed ' +
    'in selfRegistering. High confidence. Quick fix: assign to a new local variable and wrap the following statements of the block in try/finally with Free.",',
    '      "bad": "procedure TImport.Starten;\nbegin\n  TImportProtokoll.Create;\n  Laden;\nend;",',
    '      "good": "procedure TImport.Starten;\nvar\n  ImportProtokoll: TImportProtokoll;\nbegin\n  ImportProtokoll := TImportProtokoll.Create;\n  try\n    Laden;\n  finally\n    ImportProtokoll.Free;\n  e' +
    'nd;\nend;",',
    '      "options": [',
    '        {',
    '          "name": "selfRegistering",',
    '          "type": "string-list",',
    '          "default": [],',
    '          "description": "Classes that register themselves in their constructor, as patterns with * and ?; Create as a statement stays silent for them."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "multiple-create-in-try",',
    '      "name": "Several objects before or inside one shared try … finally",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "Two or more local variables (also inline variables) receive T.Create(…) of a class without owner (same detection as local-object-not-freed) and one shared try … finally frees the' +
    'm (Free, Destroy, DisposeOf, FreeAndNil). Form 1: the assignments stand before the try. If a later Create (or another statement in between) raises, the earlier object already exists but the try has no' +
    't been entered yet: it leaks. Reported at the second and every further Create, naming the object at risk (\"If TFileStream.Create fails, mList is not freed.\"). Silent when all further constructors ca' +
    'nnot fail and nothing stands in between: collections also with arguments (TList<T>, TObjectList<T>, TStringList, TDictionary<K,V>, TObjectDictionary<K,V>, TStack<T>, TQueue<T>, THashSet<T>, TThreadLis' +
    't<T> and their TObject variants) and, without arguments, TObject, TMemoryStream, TBytesStream, TStringBuilder, TJSONObject, TJSONArray, TInterfaceList and TBits. Form 2: the assignments stand inside t' +
    'he try and at least one variable is not set to nil before the try; if a Create fails, the finally frees an unassigned variable. Reported at its first release. Silent for nested try … finally per objec' +
    't, interface variables, records, components with owner, fields and a single object. Such a leak only appears when the constructor really fails, so tests and leak checks rarely see it. High confidence.' +
    ' Quick fix (safe): set all involved variables to nil before the try and move the Create calls into the try block (inline variables become var X: T := nil); the order of the releases stays.",',
    '      "bad": "mList := TStringList.Create;\nmStream := TFileStream.Create(AFile, fmOpenRead);\ntry\n  mList.LoadFromStream(mStream);\nfinally\n  mStream.Free;\n  mList.Free;\nend;",',
    '      "good": "mList := nil;\nmStream := nil;\ntry\n  mList := TStringList.Create;\n  mStream := TFileStream.Create(AFile, fmOpenRead);\n  mList.LoadFromStream(mStream);\nfinally\n  mStream.Free;\n  m' +
    'List.Free;\nend;",',
    '      "safeFix": true',
    '    },',
    '{',
    '      "id": "anonymous-method-self-cycle",',
    '      "name": "Anonymous method keeps its own frame alive",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "A local variable (also an inline variable) receives an anonymous method of the routine, and an anonymous method of the same routine captures that variable (also the anonymous met' +
    'hod itself, for recursion). All anonymous methods of a routine share one frame object that holds the captured variables; through the variable the frame then references itself and is never released, to' +
    'gether with everything it captured. Silent when the variable is set to nil in the routine. High confidence. No quick fix: build the method reference in a routine of its own (its frame then does not ho' +
    'ld the variable) or set the variable to nil before the routine ends.",',
    '      "bad": "var\n  Step: TProc;\nbegin\n  Step := procedure\n    begin\n    end;\n  TThread.Queue(nil,\n    procedure\n    begin\n      Step();\n    end);\nend;",',
    '      "good": "function MakeStep: TProc;\nbegin\n  Result := procedure\n    begin\n    end;\nend;\n…\n  Step := MakeStep;\n  TThread.Queue(nil, Step);",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "event-handler-not-unhooked",',
    '      "name": "Event of a foreign object not unhooked",',
    '      "category": "bug",',
    '      "severity": "hint",',
    '      "group": "find-bugs",',
    '      "description": "A method assigns a method of its own class to an event OnXyz of a foreign object (Foreign.OnChange := Handler or Self.Handler), and neither Destroy, BeforeDestruction, Notificati' +
    'on nor Release (teardown of a class with class methods) of the class resets that event. Foreign means a parameter of the method or a field that a method of the class takes over from a parameter (FFiel' +
    'd := ASource), that the class never creates itself and that is not in the published part (components of the form file belong to the form). If the foreign object lives longer, it calls the method of a ' +
    'released object. Silent for own events (OnChange := …), handlers that are not methods of the class and statements in with blocks or anonymous methods. Medium confidence. Quick fix for fields: insert i' +
    'f Assigned(FField) then FField.OnXyz := nil; at the start of the destructor in the file.",',
    '      "bad": "constructor TObserver.Create(ASource: TStringList);\nbegin\n  FSource := ASource;\n  FSource.OnChange := SourceChanged;\nend;",',
    '      "good": "destructor TObserver.Destroy;\nbegin\n  if Assigned(FSource) then\n    FSource.OnChange := nil;\n  inherited;\nend;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "interface-object-mixed",',
    '      "name": "Reference-counted object used as object and as interface",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "A local object variable of a class with reference counting (descendant of TInterfacedObject, and no class in the chain declares _AddRef or _Release itself) is passed on as an int' +
    'erface and also released with Free, FreeAndNil, Destroy or DisposeOf: the last interface reference releases the object a second time. Or it is passed on only temporarily as an interface (X as IFoo or ' +
    'IFoo(X) as an argument of a routine; a method of another object such as List.Add(X as IFoo) usually keeps the reference and counts like an interface variable) and then used again through the object va' +
    'riable: when the temporary reference goes away, the counter drops to 0 and the object is already released. Passed on as interface means: assigned to an interface variable of the routine or to Result o' +
    'f a function with an interface result, or converted with as or a cast to an interface. Silent when an interface variable keeps the object for the routine, and after the variable receives a new object.' +
    ' Inline variables and implicit conversions to interface parameters are not checked. Medium confidence. No quick fix: keep the object in an interface variable only.",',
    '      "bad": "Counter := TCounter.Create;\nUse(Counter as ICounter);\nCounter.Increment;",',
    '      "good": "var Counter: ICounter := TCounter.Create;\nUse(Counter);\nCounter.Increment;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "create-to-const-interface-param",',
    '      "name": "New object passed directly to a const interface parameter",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "T.Create(...) of a class with reference counting (descendant of TInterfacedObject, and no class in the chain declares _AddRef or _Release itself) is passed directly as an argumen' +
    't to a const parameter of an interface type. For const, Delphi does not increase the reference counter: the counter of the new object stays at 0, nobody releases it (a leak, or a release in the middle' +
    ' of the call when the routine passes the interface on and drops it again). The called routine is resolved through the symbol index, also in other units, and its body must only read the parameter: when' +
    ' it keeps the interface in a field or variable or passes it on (Bind(...), a constructor), the reference is counted there and nothing leaks. With overloads all candidates that can take that many argum' +
    'ents must have such a parameter at that position. Silent for parameters without const or with var or out, for (T.Create as IFoo), for classes without reference counting (components, own _AddRef) and w' +
    'hen the routine is not resolved for certain. Medium confidence. Safe quick fix: an interface variable before the statement (var mFoo: IFoo := T.Create;) and the argument replaced by it, offered for a ' +
    'call or an assignment that is a statement of its own in a begin-end block; the object then lives until the end of the block.",',
    '      "bad": "procedure CheckFile(const AFile: string; const AToken: ICheckToken);\n...\nCheckFile(mFile, TCheckToken.Create);",',
    '      "good": "var mToken: ICheckToken := TCheckToken.Create;\nCheckFile(mFile, mToken);",',
    '      "safeFix": true',
    '    },',
    '{',
    '      "id": "create-result-discarded",',
    '      "name": "Access to a new object that is never stored",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "T.Create(...).Name (method, property or field access) of a class without owner: the object is created only for this one access and stored nowhere, so it is never released. For a ' +
    'class with reference counting (descendant of TInterfacedObject) the object is held by no interface reference, the counter stays at 0 and the access is one through the class, not through an interface. ' +
    'Reported only when the access certainly does not return the object itself: a procedure or a member of a value type (string, number, Boolean, record, enumeration), resolved through the symbol index. Si' +
    'lent when the member returns a class or an interface (builder and fluent calls such as TStringBuilder.Create.Append(...) often return Self), when the member is overloaded or not found, for Free, Destr' +
    'oy, DisposeOf and Release, for components with an owner, threads, records and classes whose ancestors are not known up to TObject. Distinct from create-without-assignment (T.Create as a statement of i' +
    'ts own) and create-to-const-interface-param (the object is an argument of a const interface parameter): the statement here ends with the access, the object is the receiver. Medium confidence. Safe qui' +
    'ck fix for a class with reference counting: (T.Create as IX).Name, when the class has exactly one interface that declares the member; no quick fix otherwise, because a local variable with try ... fina' +
    'lly changes the flow.",',
    '      "bad": "function RuleName: string;\nbegin\n  Result := TRule.Create.Descriptor.Name;\nend;",',
    '      "good": "function RuleName: string;\nbegin\n  Result := (TRule.Create as IRule).Descriptor.Name;\nend;",',
    '      "safeFix": true',
    '    },',
    '{',
    '      "id": "stream-wrapper-owns-nothing",',
    '      "name": "Reader or writer does not release the stream",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "TStreamReader, TStreamWriter, TBinaryReader and TBinaryWriter (and the classes of the option wrapperClasses) release the stream they are given only when ownership is asked for ex' +
    'plicitly: OwnStream right after the Create for TStreamReader and TStreamWriter, AOwnsStream = True for TBinaryReader and TBinaryWriter. TStreamReader.Create(TFileStream.Create(AName, fmOpenRead)) leak' +
    's the stream and keeps the file open; neither local-object-not-freed (variables only) nor create-without-assignment (a statement of its own) sees a Create that is passed as an argument. Reported is a ' +
    'stream that goes to such a wrapper and is never released: a new stream as the argument (T.Create of TFileStream, TMemoryStream, TStringStream, TBytesStream, TResourceStream or a descendant of TStream)' +
    ' or a local stream variable that only receives new streams, only goes to wrappers and is never released (Free, FreeAndNil, a call that releases). Silent when ownership is set (OwnStream on the variabl' +
    'e that receives the wrapper, AOwnsStream not False), for a file name instead of a stream, for streams that come from parameters, fields or return values, and when the wrapper does not end up in a loca' +
    'l variable or Result (then nobody can be seen to set ownership). Medium confidence. Safe quick fix: OwnStream as the statement after the one that creates the wrapper, or AOwnsStream = True as the argu' +
    'ment (nil as the encoding if there is none); no fix for classes from the option.",',
    '      "bad": "mReader := TStreamReader.Create(TFileStream.Create(AName, fmOpenRead));",',
    '      "good": "mReader := TStreamReader.Create(TFileStream.Create(AName, fmOpenRead));\nmReader.OwnStream;",',
    '      "options": [',
    '        {',
    '          "name": "wrapperClasses",',
    '          "type": "string-list",',
    '          "default": [],',
    '          "description": "Further classes whose Create takes a stream as the first argument and releases it only on request (as TStreamReader), as a class name. Reported without a quick fix."',
    '        }',
    '      ],',
    '      "safeFix": true',
    '    },',
    '{',
    '      "id": "interface-cycle-without-weak",',
    '      "name": "Interfaces reference each other without [weak]",',
    '      "category": "bug",',
    '      "severity": "hint",',
    '      "group": "find-bugs",',
    '      "description": "Two classes of the file keep each other alive through interface fields: a field of class X points to an interface that class Y implements (directly, as TList<IFoo>, IList<IFoo>, ' +
    'TArray<IFoo> or array of IFoo), and a field of Y points to an interface of X. Within one class (tree with a back reference) one side must be a list and the other a single field; single fields of the s' +
    'ame class alone (linked list) stay silent. None of the fields may be [weak] or [unsafe]. Then neither object is released, because each one holds the counter of the other above 0. Reported at both fiel' +
    'ds. Experimental: only in the profile strict or when switched on in rules. Classes in other units are not considered. Medium confidence. Quick fix: [weak] on the single field when the other side is a ' +
    'list (the back reference of the child).",',
    '      "bad": "TNode = class(TInterfacedObject, INode)\nprivate\n  FParent: INode;\n  FChildren: TList<INode>;\nend;",',
    '      "good": "TNode = class(TInterfacedObject, INode)\nprivate\n  [weak] FParent: INode;\n  FChildren: TList<INode>;\nend;",',
    '      "profiles": [',
    '        "strict"',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "message-handler-without-inherited",',
    '      "name": "Message handler without inherited",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "A method with message WM_... or CM_... calls neither inherited nor DefaultHandler (or DefWindowProc, CallWindowProc). The default handling of the VCL or Windows is lost: no reali' +
    'gnment on WM_SIZE, no closing on WM_CLOSE, no painting on WM_PAINT. The message names the consequence for common messages. Silent for classes without an ancestor, for messages listed in swallow (defau' +
    'lt WM_ERASEBKGND) and for handlers that set Msg.Result themselves (deliberate answer such as MA_NOACTIVATE). Medium confidence. Quick fix: insert inherited; at the start.",',
    '      "bad": "procedure TfrmHaupt.WMSize(var Msg: TWMSize);\nbegin\n  AnordnungAnpassen;\nend;",',
    '      "good": "procedure TfrmHaupt.WMSize(var Msg: TWMSize);\nbegin\n  inherited;\n  AnordnungAnpassen;\nend;",',
    '      "options": [',
    '        {',
    '          "name": "swallow",',
    '          "type": "string-list",',
    '          "default": [',
    '            "WM_ERASEBKGND"',
    '          ],',
    '          "description": "Messages that may be handled without inherited; replaces the default."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "string-index-base",',
    '      "name": "String index from 0 or Pos result compared with -1",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "The classic string routines count from 1: Copy(S, 0, N) and Insert(T, S, 0) only work like 1 by chance, Delete(S, 0, N) deletes nothing. The string must be known: declared type i' +
    'n the file, literal, or .Text/.Caption; dynamic arrays (0-based) stay silent. Pos, PosEx and AnsiPos return 0 for no match: Pos(...) > -1, >= 0 and <> -1 are always true, = -1 and < 0 never. Conversel' +
    'y S.IndexOf(...) > 0 or >= 1 misses a match at the start, < 1 or <= 0 counts it as not found (medium confidence; LastIndexOf stays silent, where > 0 usually means \"not at the start\"). High confidenc' +
    'e for Delete and Pos. Quick fix: start value 1 or the corrected comparison (> 0, = 0, >= 0, < 0).",',
    '      "bad": "if Pos('';'', Zeile) > -1 then\n  Felder := Copy(Zeile, 0, Pos('';'', Zeile) - 1);",',
    '      "good": "if Pos('';'', Zeile) > 0 then\n  Felder := Copy(Zeile, 1, Pos('';'', Zeile) - 1);",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "delimited-text-without-strict",',
    '      "name": "DelimitedText without StrictDelimiter",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "List.DelimitedText := ... after List.Delimiter := ... in the same routine without StrictDelimiter being set: DelimitedText then also splits at spaces, ''Max Muster;Berlin'' becomes' +
    ' three entries instead of two. StrictDelimiter also counts in with List do and through a typecast (TStringList(List), List as TStringList), for fields anywhere in the unit (often in the constructor). ' +
    'For parameters and lists the routine does not create itself (function result) the rule stays silent: the caller or the creating function sets StrictDelimiter there; StrictDelimiter := False is deliber' +
    'ate and stays silent, as does DelimitedText without a Delimiter of its own. High confidence. Quick fix: insert StrictDelimiter := True; before the assignment.",',
    '      "bad": "Teile.Delimiter := '';'';\nTeile.DelimitedText := Zeile;",',
    '      "good": "Teile.Delimiter := '';'';\nTeile.StrictDelimiter := True;\nTeile.DelimitedText := Zeile;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "self-as-interface-in-constructor",',
    '      "name": "Self passed as interface during construction",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "Self is passed as an interface while reference counting can already free the object. Only two real error cases are reported: (1) a class with its own reference counting (an _Rele' +
    'ase in the class chain frees the object, no class overrides NewInstance, the chain is known up to TObject) passes Self as an interface in a constructor or in AfterConstruction: the counter goes from 0' +
    ' to 1 and back to 0, the object is destroyed before construction ends. (2) A TInterfacedObject descendant passes Self as an interface in AfterConstruction after inherited: inherited AfterConstruction ' +
    'has already removed the protective count from NewInstance. In the constructor of a TInterfacedObject descendant Self is protected and the rule stays silent. Passing counts as Self as IX, IX(Self), an ' +
    'argument whose parameter is an interface in all known overloads, and an assignment to an interface variable. High confidence. Quick fix in case 2: move the statement before inherited.",',
    '      "bad": "procedure TBeobachter.AfterConstruction;\nbegin\n  inherited;\n  FQuelle.Anmelden(Self);\nend;",',
    '      "good": "procedure TBeobachter.AfterConstruction;\nbegin\n  FQuelle.Anmelden(Self);\n  inherited;\nend;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "unchecked-enum-cast",',
    '      "name": "Number cast to enumeration without check",',
    '      "category": "bug",',
    '      "severity": "hint",',
    '      "group": "find-bugs",',
    '      "description": "TStatus(N) with an enumeration type declared in the file or the index, where N comes from a call listed in the option sources (FieldByName, ReadInteger, AsInteger, StrToInt): dir' +
    'ectly in the argument or via a variable that is not read (checked) between its assignment and the cast. A value outside the range yields an invalid enumeration value that falls through case statements' +
    '. EnsureRange, Min or Max in the argument count as a check; constants, arithmetic and unknown types stay silent. For enumerations with explicit ordinal values the range is given as Ord(Low(T))..Ord(Hi' +
    'gh(T)). Medium confidence. Quick fix for a direct source in a statement of its own: helper variable, InRange check with raise EConvertError before it, System.Math added to uses.",',
    '      "bad": "Status := TStatus(qry.FieldByName(''Status'').AsInteger);",',
    '      "good": "Wert := qry.FieldByName(''Status'').AsInteger;\nif not InRange(Wert, Ord(Low(TStatus)), Ord(High(TStatus))) then\n  raise EConvertError.CreateFmt(''Ungültiger Wert %d für TStatus'', [Wert])' +
    ';\nStatus := TStatus(Wert);",',
    '      "options": [',
    '        {',
    '          "name": "sources",',
    '          "type": "string-list",',
    '          "default": [',
    '            "FieldByName",',
    '            "ReadInteger",',
    '            "AsInteger",',
    '            "StrToInt"',
    '          ],',
    '          "description": "Calls whose result counts as unchecked."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "createprocess-readonly-commandline",',
    '      "name": "CreateProcess with a read-only command line",',
    '      "category": "bug",',
    '      "severity": "error",',
    '      "group": "find-bugs",',
    '      "description": "CreateProcess (CreateProcessW) and CreateProcessAsUser write into the buffer of lpCommandLine. A PChar on memory that cannot be written causes an access violation. Reported for P' +
    'Char(...)/PWideChar(...) on: a string literal or constant; a concatenation of exactly one literal and one value (if the value is empty, the RTL returns the literal itself); a local string variable who' +
    'se last assignment before the call is one of these, without UniqueString afterwards; a string parameter (medium confidence, the caller may pass a literal). Function results such as Format and concaten' +
    'ations with several parts are writable heap strings and stay silent, as does CreateProcessA, which copies the command line itself. Quick fix: copy the command line into a local variable and call Uniqu' +
    'eString; for a variable, UniqueString before the statement. No quick fix in loop conditions.",',
    '      "bad": "CreateProcess(nil, PChar(''notepad.exe '' + Datei), nil, nil, False, 0, nil, nil, SI, PI);",',
    '      "good": "Befehl := ''notepad.exe '' + Datei;\nUniqueString(Befehl);\nCreateProcess(nil, PChar(Befehl), nil, nil, False, 0, nil, nil, SI, PI);",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "form-access-before-create",',
    '      "name": "Access to a form that is not created yet",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "The constructor, AfterConstruction or the OnCreate handler of an automatically created form or data module uses the global variable of another form that the .dpr creates later wi' +
    'th Application.CreateForm. The variable is still nil at that point. The order comes from the .dpr of the project the unit belongs to; the OnCreate handler from the form file (FormCreate or DataModuleC' +
    'reate without one). Silent when the routine checks the variable (Assigned, comparison with nil), assigns it itself, creates it with CreateForm or declares a local name of the same name, and for forms ' +
    'that are not created automatically. Each variable is reported once per routine. Medium confidence. No quick fix: change the order in the .dpr or move the access to OnShow.",',
    '      "bad": "procedure TfrmHaupt.FormCreate(Sender: TObject);\nbegin\n  lblNutzer.Caption := dmDaten.Benutzer;\nend;",',
    '      "good": "// .dpr: Application.CreateForm(TdmDaten, dmDaten) before TfrmHaupt\nprocedure TfrmHaupt.FormCreate(Sender: TObject);\nbegin\n  lblNutzer.Caption := dmDaten.Benutzer;\nend;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "control-without-parent",',
    '      "name": "Control used before it has a Parent",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "A control that the code creates itself (TXyz.Create, a TWinControl descendant, no form) has no window until it gets a Parent. Members that need the window raise EInvalidOperation' +
    ' (\"Control X has no parent window\"): writing to the Items of a TListBox (Add, Clear, Items := …), Style := lbVirtual or lbVirtualOwnerDraw, Tabs of a TTabControl, ActivePage of a TPageControl, assig' +
    'ning a TTabSheet with a visible tab to a PageControl that has no Parent, Handle, HandleNeeded, SetFocus, ClientWidth and ClientHeight of a TScrollBox and Items.Count of a list with OwnerData. The rule' +
    ' follows the control in the routine that creates it (Result, local or inline variable, field) as long as nothing can have set its Parent: a hand-over to a routine, a call of one of its methods, an ass' +
    'ignment to another variable, an if, for, try or with that names it, and for fields a call of an own method end the tracking. Second case: in the constructor of a frame, panel or own TWinControl descen' +
    'dant the control itself has no Parent yet (the caller sets it after Create). Access to its own handle members, to children from the form file (ListBox1.Items.Add) or to children hooked in with Parent ' +
    ':= Self raises the same exception; fill them in CreateWnd or after the control is parented. Silent for FMX units, forms (no WS_CHILD), classes whose ancestor chain is unknown, classes that override Cr' +
    'eateParams and code in anonymous methods. The option needsWindow lists the members as Class.Member or Class.Member:kind (write, virtual, tab, ownerdata); the default contains only members that are kno' +
    'wn to need the window. No fix: where the control is parented depends on the code.",',
    '      "bad": "Result := TListBox.Create(AOwner);\nResult.Style := lbVirtualOwnerDraw;\nResult.Items.Add(''Erste Zeile'');",',
    '      "good": "Result := TListBox.Create(AOwner);\nResult.Parent := APanel;\nResult.Style := lbVirtualOwnerDraw;\nResult.Items.Add(''Erste Zeile'');",',
    '      "options": [',
    '        {',
    '          "name": "needsWindow",',
    '          "type": "string-list",',
    '          "default": [',
    '            "TWinControl.Handle",',
    '            "TWinControl.HandleNeeded",',
    '            "TWinControl.SetFocus",',
    '            "TCustomListBox.Items:write",',
    '            "TCustomListBox.Style:virtual",',
    '            "TTabControl.Tabs:write",',
    '            "TPageControl.ActivePage:write",',
    '            "TTabSheet.PageControl:tab",',
    '            "TScrollBox.ClientWidth",',
    '            "TScrollBox.ClientHeight",',
    '            "TCustomListView.Items:ownerdata"',
    '          ],',
    '          "description": "Members that need the window of a control without Parent as Class.Member or Class.Member:kind. Kinds: write (assignment or changing call such as Add), virtual (Style := lbVir' +
    'tual*), tab (TTabSheet.PageControl with visible tab), ownerdata (Items.Count with OwnerData); without a kind every access counts. Replaces the default list; an empty list switches the rule off."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "inactive-branch-syntax",',
    '      "name": "Syntax error in an inactive branch",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "Code in a branch of conditional compilation that does not apply to the active configuration ({$IFDEF RELEASE} while working in Debug, {$IFDEF WIN32} under Win64) is never seen by' +
    ' the compiler, so a syntax error in it shows up only when someone builds the other configuration. The rule reads the file again under symbols that switch such a branch on (one run per symbol named in ' +
    'the conditions of the inactive branches, at most eight) and reports the first syntax error of each branch as a warning with the note \"only active in: Release\", \"only active with symbol X\" or \"onl' +
    'y active without symbol X\". Begin/end pairs spread over several branches are read together with the counterpart that applies, so they raise no false alarm; errors that exist in the active configurati' +
    'on as well and errors outside the branch are not reported. Not checked are branches whose condition names an ignored symbol (option ignoreSymbols, default NEVER and FPC) and branches that no symbol ca' +
    'n switch on ({$IF False}, {$IF CompilerVersion >= 30}). The rule finds syntax errors only, without a compiler; type and name errors in the other configuration still need a real build.",',
    '      "bad": "procedure TLog.Write(const AText: string);\nbegin\n{$IFDEF RELEASE}\n  FFile.Add(AText)\n  FFile.Flush;\n{$ELSE}\n  OutputDebugString(PChar(AText));\n{$ENDIF}\nend;",',
    '      "good": "procedure TLog.Write(const AText: string);\nbegin\n{$IFDEF RELEASE}\n  FFile.Add(AText);\n  FFile.Flush;\n{$ELSE}\n  OutputDebugString(PChar(AText));\n{$ENDIF}\nend;",',
    '      "options": [',
    '        {',
    '          "name": "ignoreSymbols",',
    '          "type": "string-list",',
    '          "default": [',
    '            "NEVER",',
    '            "FPC"',
    '          ],',
    '          "description": "Symbols whose branches are not checked: a branch whose condition names one of them is skipped. Replaces the default list; an empty list checks every branch."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "constant-condition",',
    '      "name": "Condition is always the same",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "The condition of if, while or until is fixed: True, False, comparisons of numbers and untyped constants of the file, also through and, or, xor and not (X or True is always true, ' +
    'X and False always false). The branch is dead code or always runs. while True do and repeat … until False count as deliberate endless loops (infinite-loop checks their exit). Constants listed in switc' +
    'hConstants, constants inside a {$IF…} branch and constants from other units count as unknown. Quick fix for if: remove the dead branch or the condition.",',
    '      "bad": "if (Count > 0) or True then\n  Process;",',
    '      "good": "if Count > 0 then\n  Process;",',
    '      "options": [',
    '        {',
    '          "name": "switchConstants",',
    '          "type": "string-list",',
    '          "default": [],',
    '          "description": "Constants that deliberately serve as switches; conditions on them are not reported."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "infinite-loop",',
    '      "name": "Loop without exit",',
    '      "category": "bug",',
    '      "severity": "error",',
    '      "group": "find-bugs",',
    '      "description": "while True do, repeat … until False or another loop whose condition never ends it, without an exit in the body: no Break (a Break in a nested loop only leaves that loop), Exit, r' +
    'aise, goto, Halt, Abort or RunError, no call of a routine of the file that raises an exception or ends the program, and no check of Terminated (thread loops are covered by thread-loop-without-terminat' +
    'ed). Anonymous methods in the body do not count. The action jumps to the loop head.",',
    '      "bad": "while True do\nbegin\n  Line := Reader.ReadLine;\n  Process(Line);\nend;",',
    '      "good": "while not Reader.EndOfStream do\nbegin\n  Line := Reader.ReadLine;\n  Process(Line);\nend;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "loop-condition-unchanged",',
    '      "name": "Loop condition never changes in the body",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "No variable of the while or until condition changes in the body: no assignment, no Inc/Dec, no argument (possibly var), no method or member access on the object of the condition,' +
    ' no for loop over it. Typically a forgotten Inc(I) or Next. The rule only reports when every variable of the condition is a local variable or value parameter of the routine and at least one appears di' +
    'rectly (not only as X.Property). Conditions with function calls, fields, global variables, var and out parameters and Terminated are not reported, nor loops with an exit (Break, Exit, raise …), waitin' +
    'g loops (Sleep, ProcessMessages …), with, calls of local routines or variables captured by an anonymous method. Changes through X[…] count only when the condition reads X[…].",',
    '      "bad": "I := 0;\nwhile I < List.Count do\nbegin\n  Check(List[I]);\nend;",',
    '      "good": "I := 0;\nwhile I < List.Count do\nbegin\n  Check(List[I]);\n  Inc(I);\nend;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "loop-runs-at-most-once",',
    '      "name": "Loop runs at most once",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "Every path through the body of a for, for-in, while or repeat loop ends with Exit, Break, raise, Halt, Abort, RunError, ExitProcess or a call of a routine of the file that raises' +
    ', so the loop runs at most once. Usually an if is missing before the jump, or Continue was meant. A path counts as a jump for if with else and both branches, case with else and all branches, try … fin' +
    'ally with the try or the finally part and try … except with the try part and every handler. Silent with Continue of this loop, goto or labels and conditional directives in the body; Break of inner loo' +
    'ps does not count. Complements infinite-loop and loop-condition-unchanged. No quick fix, the intent is unclear; if the jump directly follows an if without else, the message asks whether it belongs int' +
    'o the if branch. High confidence.",',
    '      "bad": "for mCustomer in FCustomers do\nbegin\n  if mCustomer.Id = AId then\n    Result := mCustomer;\n  Exit;\nend;",',
    '      "good": "for mCustomer in FCustomers do\n  if mCustomer.Id = AId then\n    Exit(mCustomer);",',
    '      "options": [',
    '        {',
    '          "name": "allowFirstElement",',
    '          "type": "boolean",',
    '          "default": false,',
    '          "description": "Do not report a for-in loop of simple statements that ends with Exit or Break (fetching the first element)."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "unconditional-recursion",',
    '      "name": "Recursion without a stop",',
    '      "category": "bug",',
    '      "severity": "error",',
    '      "group": "find-bugs",',
    '      "description": "A routine calls itself on every path before it can return: there is no path without a self-call and no Exit or raise before it. The result is a stack overflow. Paths without a ca' +
    'll are: an if without else or a case without else, the body of while and for, the right side of and/or, branches of if expressions and anonymous methods. Getters and setters of their own property are ' +
    'reported by setter-recursion; overloaded routines stay silent (the call may go to another overload). The margin marker from #623 shows every recursion.",',
    '      "bad": "function TTree.Depth(N: TNode): Integer;\nbegin\n  Result := 1 + Max(Depth(N.Left), Depth(N.Right));\nend;",',
    '      "good": "function TTree.Depth(N: TNode): Integer;\nbegin\n  if N = nil then\n    Exit(0);\n  Result := 1 + Max(Depth(N.Left), Depth(N.Right));\nend;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "pos-arguments-swapped",',
    '      "name": "Arguments of Pos swapped",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "Pos(Text, '';''): Pos, PosEx, AnsiPos, StartsText, StartsStr, EndsText and EndsStr (also with Ansi prefix) expect the searched part first and the text second; ContainsText and Cont' +
    'ainsStr expect the text first. Reported when a short literal (up to maxLiteralLength characters, default 3; '''' counts as one character, #9 as well) stands where the text belongs and a certain string s' +
    'tands where the part belongs: a variable or field of a string type declared in the file, .Text or .Caption, a string function of the RTL (Trim, UpperCase, Copy-like LeftStr, Format …) or a concatenati' +
    'on with a string part. Characters stay silent, because Pos(C, '';,'') deliberately checks whether C is one of the separators; so do unknown types, two literals and methods of other objects (Liste.Pos). ' +
    'Medium confidence. Quick fix: swap the arguments in one edit; comments between them stay.",',
    '      "bad": "if Pos(Zeile, '';'') > 0 then",',
    '      "good": "if Pos('';'', Zeile) > 0 then",',
    '      "options": [',
    '        {',
    '          "name": "maxLiteralLength",',
    '          "type": "integer",',
    '          "default": 3,',
    '          "description": "Longest literal in the place of the text that is still taken as swapped."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "integer-division-to-float",',
    '      "name": "Integer division assigned to a floating-point number",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "Average := Sum div Count with Average: Double: div cuts off the fraction before the value is assigned. Also Percent := Part div Total * 100, Result of a function with a floating-' +
    'point result and var X: Double := A div B. The div is searched through parentheses, signs and + - * /, not inside calls (Round(A div B)), indexes, mod or comparisons. The target must be a variable, fi' +
    'eld (also Self.X) or Result whose type Single, Double, Extended, Real, Currency … is declared in the file. TDateTime, TDate and TTime stay silent (whole days are usually intended there), as do assignm' +
    'ents inside with and Trunc(A) div Trunc(B) (also Round, Floor, Ceil: explicitly converted, so integer division is intended). High confidence. Quick fix: replace div with / (same precedence).",',
    '      "bad": "var Average: Double;\n…\nAverage := Sum div Count;",',
    '      "good": "var Average: Double;\n…\nAverage := Sum / Count;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "power-integer-arguments",',
    '      "name": "Power with integer arguments",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "Power from System.Math with two arguments that are certainly integers: integer literals, constants with an integer value, variables or expressions of type Integer, Cardinal, Byte' +
    ', Word … or arithmetic of them with + - * div mod and or xor shl shr. Delphi then picks the Single overload: only about seven significant digits, 0.5 becomes 0.500000007. Free Pascal is more precise h' +
    'ere, so tests under FPC stay green. Also Math.Power and System.Math.Power. Silent when one argument is floating-point or of unknown type, for Int64, UInt64 and NativeInt (which overload Delphi picks t' +
    'here has not been measured), with a type argument, without System.Math or Math in uses, and when name resolution finds a Power outside System.Math (your own routine). Quick fix (safe): wrap both argum' +
    'ents in Double(...).",',
    '      "bad": "Result := Power(10, AExponent);  // AExponent: Integer",',
    '      "good": "Result := Power(Double(10), Double(AExponent));",',
    '      "safeFix": true',
    '    },',
    '{',
    '      "id": "index-beyond-known-count",',
    '      "name": "Index beyond the known count of a list",',
    '      "category": "bug",',
    '      "severity": "error",',
    '      "group": "find-bugs",',
    '      "description": "A list or an array is created and filled in a straight stretch of code, then a constant index reaches behind its end: EListError (TStringList: EStringListError) \"List index out ' +
    'of bounds\", for dynamic arrays ERangeError with {$R+}, without range checking a read of foreign memory. Counted only in one statement sequence: TStringList.Create, TList.Create, TList<T>.Create and T' +
    'ObjectList<T>.Create (without an argument that brings items, True/False for OwnsObjects is fine) start with 0 items; SetLength(A, N) with a constant N, A := [...] and TArray<T>.Create(...) set the len' +
    'gth; every Add, AddObject and Append as a statement counts one more. Branches of an if are followed when no branch changes the count, the body of a try … finally as well. Any other use of the list end' +
    's the count: Clear, Delete, Insert, Remove, Assign, AddStrings, LoadFrom…, Text :=, Sorted :=, passing it as an argument (also const), assignment to another variable, with, a loop or case that names i' +
    't, a nested routine or anonymous method that names it, and for fields and global variables every statement in between that does not name the list (a call of an own method may change it). Index: only l' +
    'iterals and real constants (also from other units), and First and Last on a list that is surely empty. Silent when {$IFDEF} branches lie between creation and access and when the type is not surely a l' +
    'ist of these kinds. High confidence, no quick fix (a wrong index or a missing Add is not clear); the message names the lines that fix the count.",',
    '      "bad": "mList := TStringList.Create;\nmList.Add(''a'');\nmList.Add(''b'');\nS := mList[2];  // only 0..1",',
    '      "good": "S := mList[1];  // or add the third item first",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "index-equals-count",',
    '      "name": "Index equal to Count or Length",',
    '      "category": "bug",',
    '      "severity": "error",',
    '      "group": "find-bugs",',
    '      "description": "An index that is exactly X.Count, Length(X) or one of them plus a constant K >= 0, where X is the very object that is indexed: with zero-based lists and arrays the access is alwa' +
    'ys at least one past the end, without any data flow (EListError, EStringListError, with {$R+} ERangeError for arrays). Reported: X[...], X.Items[...], X.Strings[...], X.Objects[...], X.Names[...], X.V' +
    'alueFromIndex[...] (reading and writing) and the methods Delete, Exchange and Move of TStrings and TList. X must be a plain name or chain (no call, no index) whose type is surely TStrings, TStringList' +
    ', TList, TList<T>, TObjectList<T> or a related list of the RTL, or a dynamic array (TArray<T>, array of T); strings only with {$ZEROBASEDSTRINGS ON} (otherwise S[Length(S)] is the last character). Sil' +
    'ent for unknown types, own classes (also with their own default property), another object in the index (A[B.Count]), dictionaries, Length of a list, Count - 1 and Insert(Count, ...), which is allowed.' +
    ' High confidence. Quick fix (safe, only when the index is exactly Count or Length): append - 1; for dynamic arrays High(X).",',
    '      "bad": "mLast := AList[AList.Count];\nmValue := AItems[Length(AItems)];",',
    '      "good": "mLast := AList[AList.Count - 1];\nmValue := AItems[High(AItems)];",',
    '      "safeFix": true',
    '    },',
    '{',
    '      "id": "access-after-negative-check",',
    '      "name": "Access in the branch that proved emptiness or a missing key",',
    '      "category": "bug",',
    '      "severity": "error",',
    '      "group": "find-bugs",',
    '      "description": "A branch has just proved that a list is empty, that a key is missing or already there, or that a search found nothing, and still reaches in: X[0], X.First, X.Last or X.Items[0] o' +
    'n the empty list (EListError, EStringListError, with {$R+} ERangeError for arrays), D[K] without the key (EListError: key not found), D.Add(K, ...) where D.ContainsKey(K) is true (EListError: duplicat' +
    'e key), X.Delete(X.IndexOf(Y)) and X[X.IndexOf(Y)] after IndexOf < 0 (index -1). Proofs: X.Count = 0, < 1, <= 0 (also with the constant on the left), Length(X) = 0, X = nil for a dynamic array and X.I' +
    'sEmpty; not D.ContainsKey(K) and not D.TryGetValue(K, V); X.IndexOf(Y) < 0, <= -1 and = -1; each also with not, joined by and (then branch) or or (else branch). A proof holds in the then branch, in th' +
    'e else branch (with the opposite condition), after a branch that always ends with Exit, Break, Continue or raise, in the body of a while loop and in the right operand of and and or: (L.Count = 0) or (' +
    'L[0] = '''') is silent, (L.Count = 0) and (L[0] = '''') is reported. It holds only until something can change the list: Add, Insert, Clear, Delete, Assign, passing the list as an argument, an assignment, ' +
    'a loop, case or anonymous method that names it, and for fields and global variables a call of an own method or any statement that does not name the list. Only queries (Count, ContainsKey, TryGetValue,' +
    ' IndexOf, Contains) and reads with another key or index keep it. The key and the search value must be the same text on both sides and free of calls. Silent for TryAdd and AddOrSetValue, for the correc' +
    't branch and for types that are not surely a list, dictionary or dynamic array. High confidence, no quick fix; the message names the line of the check.",',
    '      "bad": "if AList.Count = 0 then\n  mFirst := AList[0]  // EListError\nelse\n  mFirst := '''';\nif ADict.ContainsKey(AName) then\n  ADict.Add(AName, 1);  // duplicate key",',
    '      "good": "if AList.Count = 0 then\n  mFirst := ''''\nelse\n  mFirst := AList[0];\nif not ADict.ContainsKey(AName) then\n  ADict.Add(AName, 1);",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "indexof-result-unchecked",',
    '      "name": "IndexOf result used as an index without a check",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "IndexOf returns -1 when nothing is found. If the result is used as an index without a comparison, EListError \"List index out of bounds (-1)\" follows, exactly in the rare case i' +
    'n which the entry is missing; tests with an existing entry stay green. Sources: IndexOf, IndexOfName, IndexOfObject and IndexOfItem on TStrings, TList, TList<T> and descendants (option sources). Repor' +
    'ted only inside one routine: the result stands directly as an index (X[...], X.Items[...], X.Strings[...], X.Objects[...], Delete, Exchange, Move of a list), or it is assigned to a local variable (als' +
    'o var X := ...) that is next used as such an index; any other use of the variable counts as a check (comparison, Assert, hand-over, calculation, new assignment), and one finding is reported per search' +
    '. Fields and global variables are not followed, because a call can change them. Silent when the list and the searched value occur in an enclosing if or while condition, in the left operand of and or o' +
    'r, or in an earlier statement of the same sequence (check, Add of the same value), when the value comes from the list itself (X.IndexOf(X[I])), for unknown receiver types and for classes with their ow' +
    'n IndexOf. When a check proves the opposite (IndexOf < 0), access-after-negative-check reports instead. The option sources replaces the names of the sources; names outside the default apply to every o' +
    'bject. High confidence. Quick fix (not safe; only a single-line statement of its own in a begin-end): wrap it in if X >= 0 then, for a direct call with the search repeated in the condition.",',
    '      "bad": "mIndex := AList.IndexOf(AName);\nAList.Delete(mIndex);  // -1 when AName is missing\nAList.Objects[AList.IndexOf(''Kopf'')] := nil;",',
    '      "good": "mIndex := AList.IndexOf(AName);\nif mIndex >= 0 then\n  AList.Delete(mIndex);",',
    '      "options": [',
    '        {',
    '          "name": "sources",',
    '          "type": "string-list",',
    '          "default": [',
    '            "IndexOf",',
    '            "IndexOfName",',
    '            "IndexOfObject",',
    '            "IndexOfItem"',
    '          ],',
    '          "description": "Names of the methods whose result is -1 when nothing is found. The names of the default need a list (TStrings, TList, TList<T>) as receiver; other names, e.g. an own FindInde' +
    'x, apply to every object. Replaces the default list; an empty list switches the rule off."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "sorted-list-modify",',
    '      "name": "Insert, Move, Exchange or assignment on a sorted TStringList",',
    '      "category": "bug",',
    '      "severity": "error",',
    '      "group": "find-bugs",',
    '      "description": "A TStringList with Sorted := True rejects Insert, InsertObject, Move, Exchange and assigning Strings[I] (or the default property [I]) with EStringListError \"Operation not allowe' +
    'd on sorted list\"; with Duplicates = dupError every Add of a value that is already in the list fails as well (\"List does not allow duplicates\"). Reported only while the sorting is surely known: the' +
    ' rule starts behind X.Sorted := True or X := TStringList.Create(Duplicates, True, ...) in the same routine (local variable) or method (field) and follows the straight stretch of code: begin-end blocks' +
    ', the branches of an if (a branch that changes the state ends the tracking) and the body of try ... finally. Sorted := False and every use of the list that is not known end it: hand-over as an argumen' +
    't, assignment to another variable, Assign, LoadFrom..., Sort, a loop, case or with that names it, and for fields and global variables every statement that does not name the list or calls an own method' +
    '. Add, AddObject, Find, IndexOf, Delete, Clear, Count, Objects[I] and reading Strings[I] do not disturb the sorting. Duplicates: the second Add of the same string literal while Duplicates = dupError a' +
    'pplies (from the constructor, or Duplicates := dupError before or behind Sorted := True); Delete and Clear forget the added values. Also THashedStringList; silent for unknown types and own descendants' +
    ' (which can override Insert). Fields across methods (Sorted set in the constructor) are not followed. High confidence. Quick fix (not safe): Insert(I, S) becomes Add(S), InsertObject(I, S, O) becomes ' +
    'AddObject(S, O); Move and Exchange have none.",',
    '      "bad": "mUnits := TStringList.Create;\nmUnits.Sorted := True;\nmUnits.Add(''System.Classes'');\nmUnits.Insert(0, ''System.SysUtils'');  // EStringListError",',
    '      "good": "mUnits := TStringList.Create;\nmUnits.Sorted := True;\nmUnits.Add(''System.Classes'');\nmUnits.Add(''System.SysUtils'');",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "ignored-result",',
    '      "name": "Result of a function without side effects discarded",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "A function without side effects is called as a statement on its own, so its result is lost: Trim(S); does not change S, S.Replace(''a'', ''b''); does not either. Reported are the sta' +
    'ndard routines listed below (also with the unit in front, SysUtils.Trim), methods of TStringHelper without side effects when the receiver is surely of type string, and the functions from the option pu' +
    'reFunctions. If name resolution finds the name in a unit outside the RTL, or the file declares a routine of that name itself (an own Trim with a var parameter), the rule stays silent; likewise inside ' +
    'with blocks. Routines with var or out parameters and routines that raise on bad input on purpose (StrToInt or S.ToInteger used as a check) are not on the list. High confidence. Quick fix \"Assign the ' +
    'result\": if the function returns the type of its first argument or of the helper receiver (Trim, StringReplace, Copy, S.Replace …) and that is assignable, it becomes S := Trim(S); otherwise a new inl' +
    'ine variable var Value := … (only directly in a begin … end block and from Delphi 10.3 on). Standard routines by unit: System: Abs, Assigned, Chr, Concat, Copy, Frac, High, Int, Length, Low, Odd, Ord,' +
    ' Pos, Pred, Round, SizeOf, Sqr, Sqrt, StringOfChar, Succ, Trunc, UpCase; System.SysUtils: IntToStr, IntToHex, FloatToStr, CurrToStr, BoolToStr, Format, FormatFloat, QuotedStr, AnsiQuotedStr, Trim, Tri' +
    'mLeft, TrimRight, LowerCase, UpperCase, AnsiLowerCase, AnsiUpperCase, StringReplace, SameText, SameStr, CompareText, CompareStr, AnsiSameText, AnsiSameStr, AnsiCompareText, AnsiCompareStr, AnsiPos, St' +
    'rToIntDef, StrToInt64Def, StrToFloatDef, StrToBoolDef, ExtractFileName, ExtractFileExt, ExtractFilePath, ExtractFileDir, ExtractFileDrive, ChangeFileExt, ChangeFilePath, IncludeTrailingPathDelimiter, ' +
    'ExcludeTrailingPathDelimiter, IncludeTrailingBackslash, ExcludeTrailingBackslash, AdjustLineBreaks, IsDelimiter, LastDelimiter, string.Join, string.Create, string.Format, string.IsNullOrEmpty, string.' +
    'IsNullOrWhiteSpace, string.Compare, string.CompareOrdinal, string.CompareText, string.LowerCase, string.UpperCase, string.EndsText; System.StrUtils: PosEx, ContainsText, ContainsStr, StartsText, Start' +
    'sStr, EndsText, EndsStr, MatchText, MatchStr, IndexText, IndexStr, LeftStr, RightStr, MidStr, ReplaceStr, ReplaceText, AnsiReplaceStr, AnsiReplaceText, AnsiContainsText, AnsiStartsText, AnsiEndsText, ' +
    'DupeString, ReverseString, SplitString, IfThen; System.Math: Max, Min, Ceil, Floor, Power, IntPower, Sign, EnsureRange, InRange, SameValue, IsZero, RoundTo, SimpleRoundTo, Log10, Log2; System.IOUtils:' +
    ' TPath.Combine, TPath.GetFileName, TPath.GetFileNameWithoutExtension, TPath.GetExtension, TPath.GetDirectoryName, TPath.ChangeExtension. TStringHelper: Trim, TrimLeft, TrimRight, TrimStart, TrimEnd, T' +
    'oUpper, ToLower, ToUpperInvariant, ToLowerInvariant, Replace, Substring, PadLeft, PadRight, Insert, Remove, QuotedString, DeQuotedString, Contains, StartsWith, EndsWith, IndexOf, IndexOfAny, LastIndex' +
    'Of, LastIndexOfAny, IsEmpty, Split, ToCharArray, Equals, CompareTo, CountChar, IsDelimiter, LastDelimiter, GetHashCode.",',
    '      "bad": "Trim(Input);\nS.Replace(''a'', ''b'');",',
    '      "good": "Input := Trim(Input);\nS := S.Replace(''a'', ''b'');",',
    '      "options": [',
    '        {',
    '          "name": "pureFunctions",',
    '          "type": "string-list",',
    '          "default": [],',
    '          "description": "Further functions without side effects that are reported like the standard routines, as Name, Class.Name or Unit.Name."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "virtual-call-in-constructor",',
    '      "name": "Virtual method in the constructor reads a field the descendant sets later",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "A constructor calls a virtual or dynamic method of Self (unqualified or Self.M, also through non-virtual methods of its own class and nested routines, up to four levels), and a d' +
    'escendant overrides that method so that the override reads a field the descendant declares and only sets in its constructor after inherited. The override then runs before the field is set. Descendants' +
    ' come from the unit and, through the index, from other units of the project (their source is read on demand). The message names the descendant and the field: \"BuildControls is virtual; TAtlasRuleDial' +
    'og.BuildControls reads FRules, which is only set after inherited Create.\" Silent for methods no descendant overrides, abstract methods without an override, overrides that check the field for nil (Ass' +
    'igned(F), F <> nil), fields set before inherited, writes, FreeAndNil and Free. Without an index, and when no descendant in the unit gives a clear case, only a hint with low confidence for a call befor' +
    'e inherited (shown from minConfidence low). Medium confidence; no fix (move the setup to a later point such as CreateWnd, Loaded or AfterConstruction). The code action jumps to the override when it is' +
    ' in the same file.",',
    '      "bad": "constructor TAtlasDialog.Create(AOwner: TComponent);\nbegin\n  inherited CreateNew(AOwner);\n  BuildControls;\nend;\n\nprocedure TAtlasRuleDialog.BuildControls;\nbegin\n  FRules.Add(''Reg' +
    'el'');\nend;",',
    '      "good": "procedure TAtlasDialog.AfterConstruction;\nbegin\n  inherited;\n  BuildControls;\nend;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "class-reference-nonvirtual-constructor",',
    '      "name": "Constructor called through a class reference is not virtual",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "Create called through a class reference (class of TBasis) whose constructor is not virtual. On Win32 and Win64 this compiles silently but always runs the constructor of TBasis: f' +
    'ields that descendants set up in their own constructors stay empty. The receiver may be a variable, field, parameter or function result whose type is a class reference; the constructor is resolved by ' +
    'name resolution in the nearest class that declares it, including overloads by argument count. The rule stays silent when a matching overload is virtual, dynamic, override or abstract, when a declarati' +
    'on lies in another branch of conditional compilation, and when a type cannot be resolved. Quick fix when the constructor is declared in this file: virtual on it and override on the constructors with t' +
    'he same signature in descendants in this file.",',
    '      "bad": "type\n  TPluginKlasse = class of TPlugin;\n  TPlugin = class\n    constructor Create;\n  end;\n...\n  P := Klasse.Create;",',
    '      "good": "type\n  TPluginKlasse = class of TPlugin;\n  TPlugin = class\n    constructor Create; virtual;\n  end;\n  TSpezial = class(TPlugin)\n    constructor Create; override;\n  end;\n...\n  P ' +
    ':= Klasse.Create;",',
    '      "level": "B",',
    '      "safeFix": false',
    '    }');

implementation

end.
