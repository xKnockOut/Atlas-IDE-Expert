/// <summary>Regeln des Teils Performance aus regelkatalog.json für den eingebetteten Regelkatalog.</summary>
/// <remarks>
/// Erzeugt von Tools/Update-RuleCatalog.ps1 aus Katalog\regelkatalog.json.
/// Nicht von Hand ändern.
/// </remarks>
unit Rules.Internals.Catalog.Data.En.Performance;

interface

const
  /// <summary>JSON-Zeilen der Regeln des Teils Performance, Regeln durch Komma getrennt.</summary>
  cCatalogLinesEnPerformance: array[0..102] of string = (
    '{',
    '      "id": "string-concat-in-loop",',
    '      "name": "String concatenation in a loop",',
    '      "category": "code-smell",',
    '      "severity": "hint",',
    '      "group": "performance",',
    '      "description": "A string variable is extended step by step inside a loop. Delphi usually grows strings in place, so this is reported only with low confidence and is off by default; for many iter' +
    'ations TStringBuilder is faster. Silent when the variable is assigned anew earlier in every iteration, directly in the loop body and not behind then, else or a case label (it does not grow across the ' +
    'loop).",',
    '      "bad": "for I := 1 to 10000 do\n  S := S + IntToStr(I);",',
    '      "good": "Builder := TStringBuilder.Create;\ntry\n  for I := 1 to 10000 do\n    Builder.Append(I);\n  S := Builder.ToString;\nfinally\n  Builder.Free;\nend;",',
    '      "safeFix": false,',
    '      "profiles": [',
    '        "strict"',
    '      ]',
    '    },',
    '{',
    '      "id": "loop-invariant-call",',
    '      "name": "Expensive call in a loop condition",',
    '      "category": "code-smell",',
    '      "severity": "hint",',
    '      "group": "performance",',
    '      "description": "The condition of while and until is evaluated on every iteration. Calls like Trim or Format and properties like Lines.Text there are recomputed each time; compute them once befor' +
    'e the loop. Bounds of for loops are evaluated only once and are not reported, nor is .Text when it is a field (record field of a type in the same file, or according to the name resolution a field, var' +
    'iable, constant, enumeration value such as TXmlNodeKind.Text or a property reading a field), nor a property whose receiver the loop changes (Items[I].Text), nor FileExists and DirectoryExists (waiting' +
    ' for a file), nor calls whose argument the loop changes (assignment, Inc, Dec, Delete, SetLength, Include, Exclude). Off by default.",',
    '      "bad": "while I < Length(Trim(Memo.Lines.Text)) do\n  Inc(I);",',
    '      "good": "Text := Trim(Memo.Lines.Text);\nwhile I < Length(Text) do\n  Inc(I);",',
    '      "safeFix": false,',
    '      "profiles": [',
    '        "strict"',
    '      ]',
    '    },',
    '{',
    '      "id": "missing-begin-update",',
    '      "name": "Adding items in a loop without BeginUpdate",',
    '      "category": "code-smell",',
    '      "severity": "hint",',
    '      "group": "performance",',
    '      "description": "Items.Add, Lines.Add and similar calls in a loop repaint the control on every call. Wrap the loop in BeginUpdate and try … finally EndUpdate. Silent for menus (TMenuItem has no B' +
    'eginUpdate, also through fields such as FParts.Menu.Items, including records nested in the class), for lists without a control (TObjectList<T>, TList, TDictionary), for types in the index without Begi' +
    'nUpdate and for for loops with at most 10 iterations (fixed bounds or a static array of the same file). Off by default.",',
    '      "bad": "for I := 1 to 1000 do\n  ListBox1.Items.Add(IntToStr(I));",',
    '      "good": "ListBox1.Items.BeginUpdate;\ntry\n  for I := 1 to 1000 do\n    ListBox1.Items.Add(IntToStr(I));\nfinally\n  ListBox1.Items.EndUpdate;\nend;",',
    '      "safeFix": false,',
    '      "profiles": [',
    '        "strict"',
    '      ]',
    '    },',
    '{',
    '      "id": "setlength-in-loop",',
    '      "name": "Array grows by one element in a loop",',
    '      "category": "code-smell",',
    '      "severity": "hint",',
    '      "group": "performance",',
    '      "description": "SetLength(A, Length(A) + 1) inside a loop requests memory on every iteration, where a length set beforehand does it once; if the block cannot grow in place, the array is copied a' +
    's well. Appending with A := A + [X] costs about the same and is not reported. The rule only reports when A is surely a dynamic array (array of, TArray<T>, an array type of the file or a known RTL type' +
    ' such as TBytes), never for strings. In a for loop the count is known: the message names it, and when A is a local variable not used before the loop and only written as A[High(A)] or A[Length(A) - 1] ' +
    'inside it, the quick fix sets the length once before the loop and indexes with the loop variable. Otherwise collect the values in a TList<T>.",',
    '      "bad": "for I := 0 to Liste.Count - 1 do\nbegin\n  SetLength(Namen, Length(Namen) + 1);\n  Namen[High(Namen)] := Liste[I].Name;\nend;",',
    '      "good": "SetLength(Namen, Liste.Count);\nfor I := 0 to Liste.Count - 1 do\n  Namen[I] := Liste[I].Name;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "managed-param-without-const",',
    '      "name": "Managed parameter without const",',
    '      "category": "code-smell",',
    '      "severity": "hint",',
    '      "group": "performance",',
    '      "description": "A value parameter of type string, interface, dynamic or open array, or a record of the file with at least minRecordSize bytes, that the routine never changes. Every call pays ref' +
    'erence counting or a copy; const avoids both. Changed means: assigned, a part assigned (characters, fields, elements), passed to var or out, @Param, a method call on a record, a for loop variable. The' +
    ' rule only reports when this is certain: calls with unknown signature (methods without the symbol index, overloads), with blocks, captures in anonymous methods, bare inherited and asm make it stay sil' +
    'ent. Virtual, dynamic, abstract and message methods, calling conventions, external and exported routines, methods of classes implementing interfaces, published methods and methods used as values (even' +
    't handlers, @Routine, form file) are skipped because their signature is given from outside; overrides only with ignoreOverrides = false and then without fix. The fix adds const in the implementation a' +
    'nd the declaration and splits parameter groups when needed. With the project files (IDE, MCP) a use as a value in units that use this unit counts too, such as an assignment to a TFunc<string, …> whose' +
    ' parameter has no const; without them (command line without project) the compiler reports such references after the fix.",',
    '      "bad": "function Formatieren(Text: string; Kunde: TKundenDaten): string;\nbegin\n  Result := Text + Kunde.Name;\nend;",',
    '      "good": "function Formatieren(const Text: string; const Kunde: TKundenDaten): string;\nbegin\n  Result := Text + Kunde.Name;\nend;",',
    '      "options": [',
    '        {',
    '          "name": "minRecordSize",',
    '          "type": "integer",',
    '          "default": 16,',
    '          "description": "Report record parameters from this size in bytes on."',
    '        },',
    '        {',
    '          "name": "ignoreOverrides",',
    '          "type": "boolean",',
    '          "default": true,',
    '          "description": "Do not report overrides; their signature is given by the ancestor."',
    '        }',
    '      ],',
    '      "safeFix": false,',
    '      "profiles": [',
    '        "strict"',
    '      ]',
    '    },',
    '{',
    '      "id": "case-insensitive-compare",',
    '      "name": "Comparison through UpperCase or LowerCase",',
    '      "category": "code-smell",',
    '      "severity": "hint",',
    '      "group": "performance",',
    '      "description": "UpperCase(A) = UpperCase(B), LowerCase(A) <> ''x'', AnsiUpperCase(...) or A.ToUpper = B.ToUpper creates two strings for one comparison. SameText (AnsiSameText for the Ansi function' +
    's and the Unicode string helpers) is shorter and faster. A literal is only accepted if the conversion does not change it; UpperCase(A) = LowerCase(B) and UpperCase(A) = ''ja'' are left alone because the' +
    'y are different mistakes. Does not replace the string helper modernisation of #71. High confidence. Quick fix: SameText(A, B) or not SameText(A, B).",',
    '      "bad": "if UpperCase(Land) = UpperCase(Standard) then",',
    '      "good": "if SameText(Land, Standard) then",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "linear-lookup-in-loop",',
    '      "name": "Linear search in a list that grows in the loop",',
    '      "category": "code-smell",',
    '      "severity": "hint",',
    '      "group": "performance",',
    '      "description": "Contains or IndexOf on an unsorted list that grows in the same loop (Add, Insert, AddRange or AddObject on the same receiver): the dedupe pattern \"if not L.Contains(X) then L.Ad' +
    'd(X)\" searches the list linearly in every round and becomes quadratic. Lists: TList<T>, TObjectList<T>, TList, TObjectList and TStringList, the type of the receiver must be certain. Silent for a TStr' +
    'ingList whose Sorted is set anywhere in the unit (the search is then binary), for for loops with fixed bounds (constants, Low/High of an enumeration), for dictionaries and sets, when the list does not' +
    ' grow in the loop and for a search outside a loop. No automatic fix: case sensitivity and order are for you to decide. Use THashSet<T> or TDictionary for sets, a list and a set together when the order' +
    ' matters. Medium confidence.",',
    '      "bad": "for mUnit in AUnits do\n  if not mSeen.Contains(mUnit) then\n    mSeen.Add(mUnit);",',
    '      "good": "mKnown := THashSet<string>.Create;\ntry\n  for mUnit in AUnits do\n    if mKnown.Add(mUnit) then\n      mSeen.Add(mUnit);\nfinally\n  mKnown.Free;\nend;",',
    '      "safeFix": false',
    '    }');

implementation

end.
