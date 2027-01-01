/// <summary>Regeln des Teils Ownership aus regelkatalog.json für den eingebetteten Regelkatalog.</summary>
/// <remarks>
/// Erzeugt von Tools/Update-RuleCatalog.ps1 aus Katalog\regelkatalog.json.
/// Nicht von Hand ändern.
/// </remarks>
unit Rules.Internals.Catalog.Data.En.Ownership;

interface

const
  /// <summary>JSON-Zeilen der Regeln des Teils Ownership, Regeln durch Komma getrennt.</summary>
  cCatalogLinesEnOwnership: array[0..327] of string = (
    '{',
    '      "id": "destroy-without-override",',
    '      "name": "Destroy without override",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "A destructor Destroy is declared without override. Free calls TObject.Destroy, so this destructor never runs.",',
    '      "bad": "type\n  TFoo = class\n    destructor Destroy;\n  end;",',
    '      "good": "type\n  TFoo = class\n    destructor Destroy; override;\n  end;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "field-not-freed",',
    '      "name": "Field created but never freed",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "An object field that the constructor (or a private method it calls) creates with TClass.Create is never freed in the class (no Free, FreeAndNil or a routine ending in FreeAndNil ' +
    'such as ALFreeAndNil, Destroy or DisposeOf): a memory leak. Components created with an owner other than nil, interface and record fields and the classes from the option ignoreTypes are exempt; TObject' +
    'List and TObjectDictionary fields are normal fields. Medium confidence. Quick fixes: free the field in the destructor, or free all owned objects of the class; a missing destructor is created with over' +
    'ride and inherited. The objects are freed before inherited in reverse creation order, as Free or FreeAndNil (refactoring.freeFieldsStyle). Up to #918 the rule was called owned-field-not-freed; setting' +
    's and suppressions with that id still apply.",',
    '      "bad": "constructor TImport.Create;\nbegin\n  FZeilen := TStringList.Create;\n  FFehler := TStringList.Create;\nend;\n\ndestructor TImport.Destroy;\nbegin\n  FZeilen.Free;\n  inherited;\nend;",',
    '      "good": "destructor TImport.Destroy;\nbegin\n  FFehler.Free;\n  FZeilen.Free;\n  inherited;\nend;",',
    '      "options": [',
    '        {',
    '          "name": "ignoreTypes",',
    '          "type": "string-list",',
    '          "default": [],',
    '          "description": "Classes that are freed elsewhere; generic types match without type parameters."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "owned-field-free-unclear",',
    '      "name": "Unclear whether a created field must be freed",',
    '      "category": "bug",',
    '      "severity": "hint",',
    '      "group": "find-bugs",',
    '      "description": "An object field created in the constructor and not freed is also returned (Result := FField, Exit(FField)), handed to a property of another object or to its Add…, Insert…, Regist' +
    'er…, Attach…, Push or Enqueue, assigned without Create or writable through a property (write FField). Whether the class still owns the object is up to the developer, so there is no quick fix. Silent w' +
    'hen the receiver owns its elements: a TObjectList, TObjectStack, TObjectQueue or TComponentList field not created with False, or a field whose class (from the file or the index) holds such a list for ' +
    'the element type. TArray<T> fields are dynamic arrays and never reported.",',
    '      "bad": "function TCache.Take: TList;\nbegin\n  Result := FList;  // created in Create, never freed\nend;",',
    '      "good": "function TCache.Take: TList;\nbegin\n  Result := FList;\n  FList := nil;  // ownership passes to the caller\nend;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "use-after-free",',
    '      "name": "Object used after Free",',
    '      "category": "bug",',
    '      "severity": "error",',
    '      "group": "find-bugs",',
    '      "description": "After X.Free, X.Destroy, X.DisposeOf, FreeAndNil(X) or Dispose(X), X is used again without a new assignment: a method, field, index or X^, with X, and after Free also Assigned(X)' +
    ' (always True) or a second Free. The rule follows the data flow of the routine; an assignment to X, passing X to a routine, @X and after FreeAndNil a check for nil end the path, ways only through a po' +
    'ssible exception are left out. Confidence high when release and access stand one after the other in the same block, otherwise medium. No automatic fix; the action jumps to the release. The finding car' +
    'ries the way (path): the conditions and loops on the way, the release and the access as numbered steps (①②③), shown in the editor with a bar \"Step n of m\", in the Atlas Findings window as sub-rows, ' +
    'and in --check as path (JSON) and codeFlows (SARIF); setting problems.findingPath.",',
    '      "bad": "Bericht.Free;\nProtokoll.Add(''Seiten: '' + IntToStr(Bericht.Seiten));",',
    '      "good": "Protokoll.Add(''Seiten: '' + IntToStr(Bericht.Seiten));\nBericht.Free;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "field-free-without-nil",',
    '      "name": "Field freed, reference stays",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "FField.Free in a method outside the destructor, and a path to the end of the method does not set the field again. A later access or a second Free hits freed memory. Setting it ag' +
    'ain means an assignment or the call of a method of the same class that assigns the field. Fields are those of the class declaration in the unit. Destructors, methods with [TearDown] or [TearDownFixtur' +
    'e], methods only called from these and the methods from the option ignoreMethods are exempt. Medium confidence. Quick fix: FreeAndNil(FField).",',
    '      "bad": "procedure TImport.Zuruecksetzen;\nbegin\n  FCache.Free;\nend;",',
    '      "good": "procedure TImport.Zuruecksetzen;\nbegin\n  FreeAndNil(FCache);\nend;",',
    '      "options": [',
    '        {',
    '          "name": "ignoreMethods",',
    '          "type": "string-list",',
    '          "default": [',
    '            "Destroy",',
    '            "BeforeDestruction"',
    '          ],',
    '          "description": "Methods in which Free without nil is allowed."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "field-overwritten-without-free",',
    '      "name": "Field created again without freeing the previous object",',
    '      "category": "bug",',
    '      "severity": "hint",',
    '      "group": "find-bugs",',
    '      "description": "FField := TClass.Create(…) in a method other than a constructor or destructor, and nothing before it in the method frees the old object or checks the field. Every further call of' +
    ' the method leaks the previous object, even if the destructor frees the field (field-not-freed is then silent). Silent if before the assignment the method frees the field (Free, FreeAndNil, Destroy), ' +
    'checks it, or another field of the class, against nil (Assigned, = nil, <> nil, also in the head of an enclosing if, also an interface field), already assigns it (also nil) or hands it on (right-hand ' +
    'side, argument); for components with an owner, fields of an interface or record type, local variables of the same name, and for methods that run only once: Init, Initialize, AfterConstruction, Loaded,' +
    ' SetUp (DUnit), methods of DUnitX test classes (attributes [Setup], [TearDown], [Test]), OnCreate handlers (FormCreate(Sender: TObject)) and methods called only from constructors of the class. A relea' +
    'se in a helper method before the assignment is not followed. Medium confidence, because the call frequency can only be estimated statically. Quick fix: FreeAndNil(FField); before the assignment, if it' +
    ' is a statement of its own in a begin block.",',
    '      "bad": "procedure TBericht.Neuladen;\nbegin\n  FZeilen := TStringList.Create;\n  FZeilen.LoadFromFile(FName);\nend;",',
    '      "good": "procedure TBericht.Neuladen;\nbegin\n  FreeAndNil(FZeilen);\n  FZeilen := TStringList.Create;\n  FZeilen.LoadFromFile(FName);\nend;",',
    '      "safeFix": true',
    '    },',
    '{',
    '      "id": "destroy-called-directly",',
    '      "name": "Destroy called instead of Free",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "Obj.Destroy is called directly as a statement. If Obj is nil, the call crashes; Free checks for nil first and is the usual way to release an object. inherited Destroy and calls o' +
    'f a destructor with arguments are exempt. High confidence. Quick fix: Destroy becomes Free.",',
    '      "bad": "Verbindung.Destroy;",',
    '      "good": "Verbindung.Free;",',
    '      "safeFix": true',
    '    },',
    '{',
    '      "id": "owned-item-freed",',
    '      "name": "Item of an owning list freed as well",',
    '      "category": "bug",',
    '      "severity": "error",',
    '      "group": "find-bugs",',
    '      "description": "An item of a TObjectList/TObjectList<T> (OwnsObjects, default True) or of a TObjectDictionary with doOwnsValues is freed with Free, FreeAndNil, Destroy or DisposeOf, directly (Li' +
    'st[I].Free, List.Items[I].Free) or through a variable taken from List[I], List.First/Last or a for-in loop over the list or Dictionary.Values. The list frees the item itself on Delete, Remove, Clear, ' +
    'an assignment to List[I], or at the latest when it is freed: a double free. A list is owning when the unit creates it that way (TObjectList without False, TObjectDictionary with doOwnsValues) or decla' +
    'res it as TObjectList without creating it (not as a parameter, whose OwnsObjects is unknown), and no OwnsObjects := False follows. Extract in the same routine keeps the rule silent. High confidence. Q' +
    'uick fixes: remove the Free (the whole loop when it only frees), Delete or Remove instead of Free, Extract instead of Remove.",',
    '      "bad": "Auftraege := TObjectList<TAuftrag>.Create;\n…\nAuftraege[I].Free;\nAuftraege.Delete(I);",',
    '      "good": "Auftraege := TObjectList<TAuftrag>.Create;\n…\nAuftraege.Delete(I);",',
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
    '      "id": "raw-memory-leak",',
    '      "name": "GetMem or New without release",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "A local variable receives memory from GetMem, AllocMem, ReallocMem, GetMemory, New, StrAlloc or StrNew, but the routine never releases it with FreeMem, FreeMemory, Dispose, StrDi' +
    'spose or ReallocMem(P, 0), and the pointer neither leaves the routine nor is stored: not returned (Result, Exit), not assigned to another variable or field, not passed by address (@P), not handed to a' +
    ' method that keeps it (Add, Insert, Push …), not captured by an anonymous method and not used in a local routine. Passing the pointer to read or fill it (Checksum(P, N), Stream.ReadBuffer(P^, N)) is f' +
    'ine; a routine whose name contains Free, Frei, Release, Dispose, Destroy or Dealloc counts as the release. A release without try/finally is reported by pair-without-finally. Medium confidence. Quick f' +
    'ix: wrap the following statements of the block in try … finally with the matching release.",',
    '      "bad": "GetMem(Puffer, Groesse);\nStrom.ReadBuffer(Puffer^, Groesse);\nErgebnis := Pruefsumme(Puffer, Groesse);",',
    '      "good": "GetMem(Puffer, Groesse);\ntry\n  Strom.ReadBuffer(Puffer^, Groesse);\n  Ergebnis := Pruefsumme(Puffer, Groesse);\nfinally\n  FreeMem(Puffer);\nend;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "local-object-not-freed",',
    '      "name": "Local object never released",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "A local variable (also an inline variable) receives T.Create(…) of a class without an owner, but the routine never releases it, and the object does not leave the routine: not ret' +
    'urned (Result, Exit), not assigned to anything else (field, other variable, list element), not passed as an argument (except to routines that only read it: Assign, AddStrings, CopyFrom, LoadFromStream' +
    ', SaveToStream, IndexOf, Contains, Equals, and to routines that according to the symbol index only borrow it, also in other units, such as a routine that only fills a list it is given; ExtractStrings ' +
    'is known to borrow), not raised, not converted with as, not used with @, in a set or array constructor or with with, not given a Parent or Owner, not captured by an anonymous method and not used in a ' +
    'local routine. Free, Destroy, DisposeOf, Release, FreeAndNil and routines with Free, Release, Destroy, Dispose or Frei in their name count as the release; Show, Close, Start, Resume, Run and Execute c' +
    'ount as handing the object over (a form with caFree, a thread). Silent for interface variables, records and dynamic arrays (TPoint.Create, TArray<string>.Create), threads, components with an owner and' +
    ' unknown classes with arguments (like create-without-assignment); routines with asm or with stay silent. High confidence when the ancestors of the class are known up to TObject, otherwise medium. Quic' +
    'k fix: wrap the following statements of the block in try … finally with Free.",',
    '      "bad": "var\n  Lines: TStringList;\nbegin\n  Lines := TStringList.Create;\n  Lines.Add(''a'');\n  Memo.Text := Lines.Text;\nend;",',
    '      "good": "var\n  Lines: TStringList;\nbegin\n  Lines := TStringList.Create;\n  try\n    Lines.Add(''a'');\n    Memo.Text := Lines.Text;\n  finally\n    Lines.Free;\n  end;\nend;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "created-result-not-freed",',
    '      "name": "New object from a function never released",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "A local variable receives the result of a function that always returns a new object, and the routine neither releases nor passes on that object (same rules as local-object-not-fr' +
    'eed). A function of the same file counts when its result type is a class (not a record from a class function Create), every assignment to Result is T.Create(…) without an owner, Result is otherwise on' +
    'ly used through its members or released (cleanup in except) and never passed on, and every Exit(…) creates an object as well; overloads of the same name must all qualify. It is matched when called wit' +
    'hout qualification, through Self or through a type name; methods of other objects are only known from the option factories. Medium confidence. Quick fix: wrap the following statements of the block in ' +
    'try … finally with Free.",',
    '      "bad": "function NewList: TStringList;\nbegin\n  Result := TStringList.Create;\nend;\n…\n  Lines := NewList;\n  Memo.Lines.Assign(Lines);",',
    '      "good": "  Lines := NewList;\n  try\n    Memo.Lines.Assign(Lines);\n  finally\n    Lines.Free;\n  end;",',
    '      "options": [',
    '        {',
    '          "name": "factories",',
    '          "type": "string-list",',
    '          "default": [],',
    '          "description": "Further functions that always return a new object owned by the caller, as Name, Class.Name, Object.Name or Unit.Name."',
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
    '      "id": "stringlist-objects-leak",',
    '      "name": "Objects in a TStringList without ownership",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "AddObject or InsertObject puts a newly created object (T.Create(…) directly, or a local variable created that way and otherwise only read) into a TStringList (or THashedStringLis' +
    't) that the unit creates without OwnsObjects, or into the Items of a TListBox, TComboBox, TCheckListBox, TComboBoxEx or TColorListBox field; nobody frees these objects. A list is owning with TStringLi' +
    'st.Create(True) or OwnsObjects := True. Silent when a routine of the unit reads List.Objects[…] and frees something, when the list is passed on (FreeObjects(List), assigned elsewhere), when the object' +
    ' has an owner (Self, Owner, AOwner, Application or a TComponent descendant with an argument) and for lists not created in the unit. Medium confidence. Quick fix: TStringList.Create(True) (also instead' +
    ' of Create(False)), with other constructors OwnsObjects := True after the creation; none for control items.",',
    '      "bad": "FKunden := TStringList.Create;\n…\nFKunden.AddObject(K.Name, TKunde.Create(K));",',
    '      "good": "FKunden := TStringList.Create(True);\n…\nFKunden.AddObject(K.Name, TKunde.Create(K));",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "container-items-not-freed",',
    '      "name": "Objects in a collection without ownership",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "Add, Insert, AddOrSetValue, Enqueue or Push puts a newly created object (T.Create(…) directly, or a local variable created that way and otherwise only read) into a TList<T>, TQue' +
    'ue<T>, TStack<T> or TDictionary<K,V> (values) that the unit creates, or into a TObjectList<T>, TObjectQueue<T>, TObjectStack<T> created with Create(False) or a TObjectDictionary<K,V> created without d' +
    'oOwnsValues, when T is a class according to the index; nobody frees these objects when the collection is destroyed. Counterpart of stringlist-objects-leak (TStringList.AddObject only) and of owned-ite' +
    'm-freed (double release in owning collections). Silent when a routine reads an item (Items, Values, indexer, for-in, Pop, Dequeue, Extract, First, Last, Peek, ToArray, TryGetValue, Remove, Delete) and' +
    ' frees something, when items or the collection are passed on (argument, assignment, @), when the ownership is only known at run time (a variable as argument of Create, OwnsObjects assigned), when the ' +
    'collection is not created in the unit, when T is a record, interface or unknown type, and when the object has an owner (Self, Owner, AOwner, Application or a TComponent descendant with an argument). I' +
    'tems freed in another unit are not seen: exclude such fields or switch the rule off for them. Medium confidence. Quick fix (variant A): the type of the variable and Create switch to TObjectList<T>, TO' +
    'bjectQueue<T>, TObjectStack<T> or TObjectDictionary<K,V> with [doOwnsValues], or Create(False) becomes Create(True); only with one creation, one variable per declaration, Create without arguments and ' +
    'when the unit never calls Extract, ExtractPair, Remove or Delete on the collection (an owning collection would free those items).",',
    '      "bad": "FAuftraege: TList<TAuftrag>;\n…\nFAuftraege := TList<TAuftrag>.Create;\nFAuftraege.Add(TAuftrag.Create(ANummer));",',
    '      "good": "FAuftraege: TObjectList<TAuftrag>;\n…\nFAuftraege := TObjectList<TAuftrag>.Create;\nFAuftraege.Add(TAuftrag.Create(ANummer));",',
    '      "safeFix": true',
    '    },',
    '{',
    '      "id": "destructor-not-nil-safe",',
    '      "name": "Destructor uses fields that may be nil",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "If a constructor raises, Delphi calls the destructor right away, even though not all fields exist yet. Reported is an access in the destructor (or in a private method that only t' +
    'he destructor calls) to a field such as FLines.Clear, FFile.Position or FLines[0], when a constructor of the class creates the field (TClass.Create) only after a call that can raise or only on some pa' +
    'ths. The resulting access violation hides the original exception. Free, FreeAndNil, DisposeOf and accesses after Assigned(FField) or FField <> nil are nil-safe; BeforeDestruction does not run on this ' +
    'path. Constructors of RTL classes that raise at most EOutOfMemory (TStringList.Create, TObjectList<T>.Create(True)), inherited Create and Supports do not count as raising. High confidence. Quick fix: ' +
    'put if Assigned(FField) then in front of the statement. With onlyAfterRaisingCode off, every field created in the constructor counts.",',
    '      "bad": "constructor TImport.Create(const Datei: string);\nbegin\n  inherited Create;\n  FStrom := TFileStream.Create(Datei, fmOpenRead);\n  FZeilen := TStringList.Create;\nend;\n\ndestructor TIm' +
    'port.Destroy;\nbegin\n  FZeilen.Clear;\n  FZeilen.Free;\n  FStrom.Free;\n  inherited;\nend;",',
    '      "good": "destructor TImport.Destroy;\nbegin\n  if Assigned(FZeilen) then\n    FZeilen.Clear;\n  FZeilen.Free;\n  FStrom.Free;\n  inherited;\nend;",',
    '      "options": [',
    '        {',
    '          "name": "onlyAfterRaisingCode",',
    '          "type": "boolean",',
    '          "default": true,',
    '          "description": "Only report when the constructor calls something that can raise before it creates the field."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "handle-leak",',
    '      "name": "Windows handle is not closed",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "A Windows handle in a local variable is not closed with its counterpart on some path to the end of the routine: CreateFile, CreateEvent, CreateMutex, OpenProcess, CreateProcess (' +
    'hProcess, hThread) and CreateToolhelp32Snapshot with CloseHandle, FindFirstFile with FindClose, RegOpenKeyEx/RegCreateKeyEx with RegCloseKey, LoadLibrary with FreeLibrary, GetDC with ReleaseDC, Create' +
    'Pen/CreateBrush/CreateFont/CreateBitmap with DeleteObject, CreateCompatibleDC with DeleteDC and others. Returning the handle, storing it in a field or global, passing it to an unknown routine or captu' +
    'ring it in an anonymous method counts as handing it on. Branches in which an if check says the open failed (H = 0, H = INVALID_HANDLE_VALUE, RegOpenKeyEx(...) <> ERROR_SUCCESS) and exception paths (se' +
    'e pair-without-finally) do not count. The same holds when a flag carries the result, including a second attempt only on failure (Ok := OpenThreadToken(…); if not Ok then Ok := OpenProcessToken(…); if ' +
    'Ok then CloseHandle(…)), and when an earlier condition that has not changed since is repeated (if IsNT then open; … if IsNT then close). The option pairs adds your own pairs. Medium confidence. Quick ' +
    'fix when the handle is never closed: wrap the statements after the open in try … finally with the close call, or append the close call when the open is the last statement.",',
    '      "bad": "H := CreateFile(PChar(Datei), GENERIC_READ, 0, nil, OPEN_EXISTING, 0, 0);\nif H = INVALID_HANDLE_VALUE then\n  RaiseLastOSError;\nReadFile(H, Puffer, SizeOf(Puffer), Gelesen, nil);",',
    '      "good": "H := CreateFile(PChar(Datei), GENERIC_READ, 0, nil, OPEN_EXISTING, 0, 0);\nif H = INVALID_HANDLE_VALUE then\n  RaiseLastOSError;\ntry\n  ReadFile(H, Puffer, SizeOf(Puffer), Gelesen, nil' +
    ');\nfinally\n  CloseHandle(H);\nend;",',
    '      "options": [',
    '        {',
    '          "name": "pairs",',
    '          "type": "json",',
    '          "default": [],',
    '          "description": "Additional open/close pairs as \"Open>Close\" or {\"open\": …, \"close\": …}; the open function returns the handle, the close procedure takes it as its only argument."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "component-interface-dangling",',
    '      "name": "Component stored as interface stays referenced after Free",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "find-bugs",',
    '      "description": "A descendant of TComponent (form, frame, data module, own component) implements an interface, but TComponent does not count references. Reported is storing the object as an inter' +
    'face in a field, a global variable or a list (FView as IObserver passed to Bus.Subscribe, FList.Add, Register, Anmelden …, assigned to a field or global, or added to a TList<IFoo>/TInterfaceList) when' +
    ' the same unit frees the object (Free, Release, DisposeOf, FreeAndNil) and nowhere unregisters it: FreeNotification on the object, another call on the same receiver with the object as argument (Unsubs' +
    'cribe, Remove, Abmelden …), Clear, or another assignment to the same field. After the Free the stored interface points to freed memory. Silent for classes with their own _Release and when the chain of' +
    ' ancestors ends at an unknown class. Also reported, without a quick fix: descendants of TInterfacedObject that are stored this way and additionally freed with Free; the stored interface keeps a freed ' +
    'object, and unregistering first would already free it. Medium confidence. Quick fix: insert the unregistration before the first Free (Receiver.Abmelden(…) when the receiver''s type has the counterpart,' +
    ' or Field := nil).",',
    '      "bad": "procedure TfrmHaupt.AnsichtOeffnen;\nbegin\n  FAnsicht := TfrmKunden.Create(Self);\n  Bus.Anmelden(FAnsicht as IBeobachter);\nend;\n\nprocedure TfrmHaupt.AnsichtSchliessen;\nbegin\n  FAn' +
    'sicht.Free;\nend;",',
    '      "good": "procedure TfrmHaupt.AnsichtOeffnen;\nbegin\n  FAnsicht := TfrmKunden.Create(Self);\n  Bus.Anmelden(FAnsicht as IBeobachter);\nend;\n\nprocedure TfrmHaupt.AnsichtSchliessen;\nbegin\n  Bu' +
    's.Abmelden(FAnsicht as IBeobachter);\n  FAnsicht.Free;\nend;",',
    '      "options": [',
    '        {',
    '          "name": "componentClasses",',
    '          "type": "string-list",',
    '          "default": [',
    '            "TComponent"',
    '          ],',
    '          "description": "Base classes without reference counting; with TComponent the known VCL and FMX classes (TForm, TFrame, TDataModule …) count as well."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    }');

implementation

end.
