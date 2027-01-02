/// <summary>Regeln des Teils Threads aus regelkatalog.json für den eingebetteten Regelkatalog.</summary>
/// <remarks>
/// Erzeugt von Tools/Update-RuleCatalog.ps1 aus Katalog\regelkatalog.json.
/// Nicht von Hand ändern.
/// </remarks>
unit Rules.Internals.Catalog.Data.En.Threads;

interface

const
  /// <summary>JSON-Zeilen der Regeln des Teils Threads, Regeln durch Komma getrennt.</summary>
  cCatalogLinesEnThreads: array[0..326] of string = (
    '{',
    '      "id": "thread-vcl-access",',
    '      "name": "VCL access from a thread",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "threads",',
    '      "description": "TThread.Execute, TThread.CreateAnonymousThread or TTask accesses the VCL (Application, Screen, ShowMessage, MessageDlg …) outside Synchronize or Queue. The VCL is not thread-safe' +
    '.",',
    '      "bad": "procedure TWorker.Execute;\nbegin\n  Application.Title := ''Done'';\nend;",',
    '      "good": "procedure TWorker.Execute;\nbegin\n  TThread.Queue(nil, procedure begin Application.Title := ''Done'' end);\nend;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "lock-without-finally",',
    '      "name": "Lock without try/finally",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "threads",',
    '      "description": "A lock (TCriticalSection.Enter/Acquire, TMonitor.Enter, BeginRead/BeginWrite, TSpinLock.Enter, TMutex.Acquire, EnterCriticalSection or a pair from the lockPairs option) is not di' +
    'rectly followed by try/finally releasing it. An exception leaves the lock held.",',
    '      "bad": "CS.Enter;\nDoWork;\nCS.Leave;",',
    '      "good": "CS.Enter;\ntry\n  DoWork;\nfinally\n  CS.Leave;\nend;",',
    '      "options": [',
    '        {',
    '          "name": "lockPairs",',
    '          "type": "json",',
    '          "default": [],',
    '          "description": "Additional lock pairs as [[\"Lock\", \"Release\"]]."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "thread-use-after-free-on-terminate",',
    '      "name": "Thread used after start with FreeOnTerminate",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "threads",',
    '      "description": "A thread with FreeOnTerminate := True may free itself as soon as it is started; using the variable afterwards can access a freed object.",',
    '      "bad": "T.FreeOnTerminate := True;\nT.Start;\nLog(T.ThreadID);",',
    '      "good": "Log(T.ThreadID);\nT.FreeOnTerminate := True;\nT.Start;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "thread-free-with-free-on-terminate",',
    '      "name": "Free on a thread with FreeOnTerminate",',
    '      "category": "bug",',
    '      "severity": "error",',
    '      "group": "threads",',
    '      "description": "Free on a thread with FreeOnTerminate := True frees it twice.",',
    '      "bad": "T.FreeOnTerminate := True;\nT.Start;\nT.Free;",',
    '      "good": "T.FreeOnTerminate := True;\nT.Start;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "synchronize-in-destructor",',
    '      "name": "Synchronize in thread destructor",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "threads",',
    '      "description": "Synchronize in the destructor of a TThread descendant (or a method it calls) deadlocks: the main thread waits in WaitFor while the thread waits for Synchronize.",',
    '      "bad": "destructor TWorker.Destroy;\nbegin\n  Synchronize(Notify);\n  inherited;\nend;",',
    '      "good": "destructor TWorker.Destroy;\nbegin\n  inherited;\nend;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "thread-resume-suspend",',
    '      "name": "Deprecated TThread.Resume/Suspend",',
    '      "category": "code-smell",',
    '      "severity": "warning",',
    '      "group": "threads",',
    '      "description": "TThread.Resume and Suspend are deprecated. Start a created thread with Start; Suspend has no safe replacement, wait with an event instead. Silent when the receiver''s declared typ' +
    'e has a complete ancestor chain without TThread (own classes with Resume/Suspend methods).",',
    '      "bad": "FWorker.Resume;",',
    '      "good": "FWorker.Start;",',
    '      "safeFix": true',
    '    },',
    '{',
    '      "id": "threadvar-managed",',
    '      "name": "threadvar with a managed type",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "threads",',
    '      "description": "Delphi does not finalize threadvar variables. A string, interface, dynamic array or variant in a threadvar (also inside a record or static array) leaks in every thread that ends.' +
    ' Types are resolved in the file and in the index. High confidence. No quick fix: release the value at the end of the thread (for example set it to '''' or nil in TThread.Execute), or store a pointer or ' +
    'a fixed-size buffer instead.",',
    '      "bad": "threadvar\n  LetzteMeldung: string;",',
    '      "good": "threadvar\n  LetzteMeldung: PChar;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "processmessages-in-loop",',
    '      "name": "Application.ProcessMessages in loops",',
    '      "category": "code-smell",',
    '      "severity": "hint",',
    '      "group": "threads",',
    '      "description": "Application.ProcessMessages inside a for, while or repeat loop, or directly in an event handler (a method with a Sender parameter), opens the door for re-entrancy: the user click' +
    's again, closes the form or starts the operation twice. Calls inside anonymous methods are left to thread-vcl-access; other objects'' ProcessMessages methods are ignored. Medium confidence, no quick fi' +
    'x: move the work to a thread or TTask, or disable the trigger until it is done. Option allowIn lists methods where it is allowed.",',
    '      "bad": "while not Done do\nbegin\n  Step;\n  Application.ProcessMessages;\nend;",',
    '      "good": "StartButton.Enabled := False;\nTTask.Run(\n  procedure\n  begin\n    while not Done do\n      Step;\n    TThread.Queue(nil, procedure begin StartButton.Enabled := True; end);\n  end);",',
    '      "options": [',
    '        {',
    '          "name": "allowIn",',
    '          "type": "string-list",',
    '          "default": [],',
    '          "description": "Methods in which ProcessMessages is allowed, as Name or Class.Name."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "queue-nil-in-package",',
    '      "name": "TThread.Queue(nil, …) in a package",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "threads",',
    '      "description": "TThread.Queue(nil, …) or TThread.ForceQueue(nil, …) in a unit of a design-time or runtime package: the entry belongs to no thread, so nobody removes it when the package is unload' +
    'ed, and CheckSynchronize may call it afterwards in memory that no longer holds the code. Package units are recognized through the .dpk or .dproj of the loaded project (a .dpk on its own without projec' +
    't). A line with the comment from okMarker (default mainthread-ok) is exempt. High confidence. Quick fix: rewrite to the wrapper from the wrapper option (default TAtlasMainThread.Queue, ForceQueue for ' +
    'ForceQueue); with a parenthesis the wrapper text is put in front of the remaining arguments. ForceQueue with a delay gets no quick fix. The command-line linter reads the .dpk files below the checked f' +
    'older. Does the same as Tools/Check-MainThreadQueue.ps1 for any plugin project; the script stays for checks without the Atlas server.",',
    '      "bad": "TThread.Queue(nil,\n  procedure\n  begin\n    FPanel.Aktualisieren;\n  end);",',
    '      "good": "TAtlasMainThread.Queue(\n  procedure\n  begin\n    FPanel.Aktualisieren;\n  end);",',
    '      "options": [',
    '        {',
    '          "name": "wrapper",',
    '          "type": "string",',
    '          "default": "TAtlasMainThread.Queue",',
    '          "description": "Replacement for TThread.Queue(nil, in the quick fix."',
    '        },',
    '        {',
    '          "name": "okMarker",',
    '          "type": "string",',
    '          "default": "mainthread-ok",',
    '          "description": "Comment that exempts a line."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "queue-without-remove",',
    '      "name": "Thread queues but never removes the entries",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "threads",',
    '      "description": "A descendant of TThread queues into the main thread on its own thread (Queue(…), ForceQueue(…), TThread.Queue(Self, …) or TThread.Queue(CurrentThread, …)), but nobody removes the' +
    ' entries with RemoveQueuedEvents. Whatever is still waiting when the thread stops runs afterwards with freed objects or, after the package is unloaded, in foreign memory. TThread.Destroy itself calls ' +
    'RemoveQueuedEvents(Self) (Delphi and Free Pascal); the rule therefore reports only when a destructor of the class or of an ancestor in the unit does not call inherited. Removing also counts in a metho' +
    'd of the class or of an ancestor in the unit, as a call with another argument than Self or nil elsewhere in the unit (the owner cleans up when stopping, TThread.RemoveQueuedEvents(FWorker)), and when ' +
    'another project unit names the class and RemoveQueuedEvents (index with index.usages). Synchronize waits and is not reported; Queue(nil, …) is reported by queue-nil-in-package; an own method named Que' +
    'ue does not count. High confidence; low when an ancestor from another unit could remove the entries. Quick fix: add RemoveQueuedEvents(Self) to the destructor before inherited (creates the destructor ' +
    'behind the last constructor if it is missing; not for nested classes).",',
    '      "bad": "procedure TOrderWorker.Execute;\nbegin\n  Queue(procedure begin FForm.Caption := ''fertig'' end);\nend;\n\ndestructor TOrderWorker.Destroy;\nbegin\n  FLog.Free;\nend;",',
    '      "good": "procedure TOrderWorker.Execute;\nbegin\n  Queue(procedure begin FForm.Caption := ''fertig'' end);\nend;\n\ndestructor TOrderWorker.Destroy;\nbegin\n  FLog.Free;\n  inherited;\nend;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "field-lock-inconsistent",',
    '      "name": "Field mostly written under a lock, here without",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "threads",',
    '      "description": "A field is written in methods of its class at least twice under the same lock but elsewhere without a lock; the finding is at the unguarded write. Other threads can change the va' +
    'lue at the same time: lost counts, damaged lists, access violations. Writes are assignments and the intrinsics that change their argument: Inc, Dec, SetLength, Include, Exclude, FreeAndNil, Insert and' +
    ' Delete. If the field has a reference type (string, Variant, dynamic array, interface IName, class of the unit or a common RTL class such as TList, TStringList, TDictionary<K, V>), the rule also repor' +
    'ts unguarded reads: another thread can replace or free the value in between. Locks are TMonitor.Enter/Exit(X) (also on an object from TAtlasSharedLock.New), X.Enter/Leave or Enter/Exit (TCriticalSecti' +
    'on, TSpinLock), X.Acquire/Release, X.BeginRead/EndRead and X.BeginWrite/EndWrite (TMultiReadExclusiveWriteSynchronizer, TLightweightMREW), X.Lock/Unlock, EnterCriticalSection/LeaveCriticalSection(X) a' +
    'nd pairs from the lockPairs option (as X.M and as routine M(X)), methods of the class without arguments whose body only locks or releases X (Lock calls FLock.Enter), otherwise M without a receiver lik' +
    'e Self.M, also if not TryEnter(X) then Exit and the then branch of if TryEnter(X) then (likewise TryAcquire and TMonitor.Enter(X, Timeout)); the region reaches from the lock to the release in the same' +
    ' statement list or in the finally part of a following try. Of nested locks all that are held count: the field is guarded if one of them is the one it is written under elsewhere. Constructors, destruct' +
    'ors, class methods, AfterConstruction and BeforeDestruction do not count (no other thread sees the object yet or any more), nor do private and protected methods that only they call and nothing outside' +
    ' reaches (public overload, message, override, method of an interface of the class). A private or protected method that the class calls only under the same lock counts as guarded, unless a public prope' +
    'rty reads or writes through it, one of its overloads is public, it handles a message or implements an interface of the class; calls from constructors and destructors and calls of itself do not change ' +
    'that. A field with the comment // lock-free: <reason> at its declaration stays silent. Anonymous methods, local routines, locks in base classes and through helper objects are not considered. Medium co' +
    'nfidence.",',
    '      "bad": "procedure TCache.Add;\nbegin\n  System.TMonitor.Enter(FLock);\n  try\n    Inc(FCount);\n  finally\n    System.TMonitor.Exit(FLock);\n  end;\nend;\n\nprocedure TCache.Remove;\nbegin\n  Sy' +
    'stem.TMonitor.Enter(FLock);\n  try\n    Dec(FCount);\n  finally\n    System.TMonitor.Exit(FLock);\n  end;\nend;\n\nprocedure TCache.Reset;\nbegin\n  FCount := 0;\nend;",',
    '      "good": "procedure TCache.Add;\nbegin\n  System.TMonitor.Enter(FLock);\n  try\n    Inc(FCount);\n  finally\n    System.TMonitor.Exit(FLock);\n  end;\nend;\n\nprocedure TCache.Remove;\nbegin\n  S' +
    'ystem.TMonitor.Enter(FLock);\n  try\n    Dec(FCount);\n  finally\n    System.TMonitor.Exit(FLock);\n  end;\nend;\n\nprocedure TCache.Reset;\nbegin\n  System.TMonitor.Enter(FLock);\n  try\n    FCount :' +
    '= 0;\n  finally\n    System.TMonitor.Exit(FLock);\n  end;\nend;",',
    '      "options": [',
    '        {',
    '          "name": "lockPairs",',
    '          "type": "json",',
    '          "default": [],',
    '          "description": "Additional lock pairs as [[\"Lock\", \"Release\"]], e.g. for own lock classes or helper routines."',
    '        }',
    '      ],',
    '      "safeFix": false,',
    '      "profiles": [',
    '        "strict"',
    '      ]',
    '    },',
    '{',
    '      "id": "blocking-call-in-main-thread",',
    '      "name": "Blocking call in the main thread",',
    '      "category": "code-smell",',
    '      "severity": "warning",',
    '      "group": "threads",',
    '      "description": "Sleep, WaitFor, WaitForSingleObject, WaitForMultipleObjects or Wait in methods of forms and frames (classes that inherit from TForm, TCustomForm, TFrame or TCustomFrame) and in e' +
    'vent handlers (methods with a Sender parameter) outside thread classes. The user interface freezes while the call waits; if the other thread waits for Synchronize, the program hangs. WaitFor without a' +
    ' timeout on a variable names the risk of the Synchronize deadlock. Sleep, WaitForSingleObject and WaitForMultipleObjects count only without a receiver (or with Winapi.Windows), WaitFor and Wait only o' +
    'n a receiver. A literal timeout below maxSleepMs (Sleep(10), WaitForSingleObject(H, 0)) stays silent, except a short Sleep in a waiting loop without Application.ProcessMessages. Anonymous methods are ' +
    'skipped (TTask.Run, TThread.Queue), nested routines belong to their method. Calls in helper routines count too, also in other units: the finding stands at the blocking call and names the chain from th' +
    'e entry point of the main thread (maxDepth call levels, default 3; 0 reports only the entry point itself, as before 2.5). Entry points (entryPoints): event handlers, methods of forms and frames, Timer' +
    ' of TTimer descendants and methods assigned to an OnTimer, Paint, CreateWnd and WndProc of controls, methods of classes that implement ToolsAPI notifiers. The chain ends at a call in an anonymous meth' +
    'od (TTask.Run, TThread.CreateAnonymousThread, TParallel.For), in a thread class, in a cycle and at a call through an interface or virtual method that the index knows with more than one implementation;' +
    ' with exactly one implementation the finding has medium confidence. If several entry points reach the call, the finding names the shortest chain and counts the others. The hover lists every link with ' +
    'file and line. ioCalls name calls that block only in some situations: TFile.*, TDirectory.GetFiles and TStringList.LoadFromFile in a loop, synchronous HTTP calls (TNetHTTPClient, THTTPClient, TIdHTTP)' +
    ' anywhere. Chains need the project of the unit and a complete index; without them only calls in the entry point itself are reported. The search looks only in the projects that compile the unit, and on' +
    'ly as far as it stays cheap: a name used in more than 16 files and callers beyond 24 files read for one routine stay unseen. Medium confidence for calls in the entry point itself, high for chains thro' +
    'ugh certain calls. No quick fix: move the work into TTask.Run and report the result with TThread.Queue.",',
    '      "bad": "procedure TfrmHaupt.btnExportClick(Sender: TObject);\nbegin\n  FExport.Start;\n  FExport.WaitFor;\nend;",',
    '      "good": "procedure TfrmHaupt.btnExportClick(Sender: TObject);\nbegin\n  btnExport.Enabled := False;\n  TTask.Run(\n    procedure\n    begin\n      FExport.Ausfuehren;\n      TThread.Queue(nil, p' +
    'rocedure begin btnExport.Enabled := True; end);\n    end);\nend;",',
    '      "options": [',
    '        {',
    '          "name": "maxSleepMs",',
    '          "type": "integer",',
    '          "default": 50,',
    '          "description": "Literal timeouts below this value (milliseconds) are not reported; a short Sleep in a waiting loop still is."',
    '        },',
    '        {',
    '          "name": "calls",',
    '          "type": "string-list",',
    '          "default": [',
    '            "Sleep",',
    '            "WaitFor",',
    '            "WaitForSingleObject",',
    '            "WaitForMultipleObjects",',
    '            "Wait"',
    '          ],',
    '          "description": "Calls that block. Other names are reported regardless of their arguments."',
    '        },',
    '        {',
    '          "name": "maxDepth",',
    '          "type": "integer",',
    '          "default": 3,',
    '          "description": "Call levels from the entry point of the main thread in which blocking calls of helper routines are reported; 0 reports only calls in the entry point itself (behavior up to 2.' +
    '4) and ignores ioCalls."',
    '        },',
    '        {',
    '          "name": "ioCalls",',
    '          "type": "string-list",',
    '          "default": [',
    '            "TFile.*",',
    '            "TDirectory.GetFiles",',
    '            "TDirectory.GetDirectories",',
    '            "TDirectory.GetFileSystemEntries",',
    '            "TStringList.LoadFromFile",',
    '            "TNetHTTPClient.Get",',
    '            "THTTPClient.Get",',
    '            "TNetHTTPClient.Post",',
    '            "THTTPClient.Post",',
    '            "TNetHTTPClient.Put",',
    '            "THTTPClient.Put",',
    '            "TNetHTTPClient.Delete",',
    '            "THTTPClient.Delete",',
    '            "TNetHTTPClient.Head",',
    '            "THTTPClient.Head",',
    '            "TNetHTTPClient.Patch",',
    '            "THTTPClient.Patch",',
    '            "TNetHTTPClient.Execute",',
    '            "THTTPClient.Execute",',
    '            "TIdHTTP.Get",',
    '            "TIdHTTP.Post"',
    '          ],',
    '          "description": "Calls that block only in some situations, as Type.Method (Type.* for every method of the type name in the call). File calls count in a loop, calls whose type name contains HT' +
    'TP anywhere. An empty list turns them off."',
    '        },',
    '        {',
    '          "name": "entryPoints",',
    '          "type": "string-list",',
    '          "default": [',
    '            "handlers",',
    '            "forms",',
    '            "timers",',
    '            "paint",',
    '            "notifiers"',
    '          ],',
    '          "description": "Entry points of the main thread: handlers, forms, timers, paint, notifiers. An empty list selects all."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "thread-loop-without-terminated",',
    '      "name": "Thread loop without Terminated",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "threads",',
    '      "description": "A while or repeat loop in TThread.Execute, or in a method of the thread class that is only called from there (also through other such methods, including nested routines), does no' +
    't check Terminated. Terminate then has no effect, and WaitFor or Free hang when the program shuts down. Reported for endless loops (while True, until False) and for waiting loops with Sleep, WaitFor, ' +
    'WaitForSingleObject, WaitForMultipleObjects, MsgWaitForMultipleObjects, Wait or Yield whose condition and body never mention Terminated or CheckTerminated. Thread classes come from the unit and the in' +
    'dex. Bounded loops, for loops, anonymous methods and classes that override TerminatedSet (they end their loops another way) stay silent. High confidence. Quick fix: add Terminated to the loop conditio' +
    'n (while True → while not Terminated, otherwise and not Terminated; until False → until Terminated, otherwise or Terminated).",',
    '      "bad": "procedure TPoller.Execute;\nbegin\n  while True do\n  begin\n    Abfragen;\n    Sleep(1000);\n  end;\nend;",',
    '      "good": "procedure TPoller.Execute;\nbegin\n  while not Terminated do\n  begin\n    Abfragen;\n    Sleep(1000);\n  end;\nend;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "anonymous-thread-not-started",',
    '      "name": "Anonymous thread never started",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "threads",',
    '      "description": "TThread.CreateAnonymousThread(…) creates the thread suspended with FreeOnTerminate set. Without Start the thread never runs, and because it never terminates it is never freed eit' +
    'her. Reported for the call as a statement of its own and for a local variable (also an inline variable) that is never started with Start or Resume and not passed on (argument, assignment, Result, fiel' +
    'd). Setting properties such as FreeOnTerminate or OnTerminate does not count as passing on. High confidence. Quick fix: append .Start; for a variable, T.Start; after the last statement of the same blo' +
    'ck that mentions it.",',
    '      "bad": "TThread.CreateAnonymousThread(\n  procedure\n  begin\n    Synchronisieren;\n  end);",',
    '      "good": "TThread.CreateAnonymousThread(\n  procedure\n  begin\n    Synchronisieren;\n  end).Start;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "task-exception-unobserved",',
    '      "name": "Exception in TTask gets lost",',
    '      "category": "code-smell",',
    '      "severity": "hint",',
    '      "group": "threads",',
    '      "description": "TTask.Run(…) or TTask.Create(…).Start whose result is never kept or queried with Wait, Status or similar, and whose anonymous method has no try … except. An exception in the task' +
    ' disappears silently. Also reported for a local variable that is never mentioned again (for TTask.Create only in V.Start). Silent for kept results (fields, Result, any other use of the variable) and f' +
    'or method references, whose body the rule cannot see. Medium confidence. Quick fix: wrap the body in try … except and report the message on the main thread through TThread.Queue with ShowMessage (adds' +
    ' Vcl.Dialogs, or FMX.Dialogs in FireMonkey units, and System.SysUtils to the uses clause when missing); only when begin and end of the anonymous method stand on their own lines.",',
    '      "bad": "TTask.Run(\n  procedure\n  begin\n    Importieren(Datei);\n  end);",',
    '      "good": "TTask.Run(\n  procedure\n  begin\n    try\n      Importieren(Datei);\n    except\n      on E: Exception do\n      begin\n        var Fehler := E.Message;\n        TThread.Queue(nil,\n  ' +
    '        procedure\n          begin\n            ShowMessage(Fehler);\n          end);\n      end;\n    end;\n  end);",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "thread-execute-without-except",',
    '      "name": "Exception in TThread.Execute ends the thread silently",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "threads",',
    '      "description": "An override of Execute in a descendant of TThread (from the unit and the index, also through own thread ancestors) whose body is not entirely inside a try … except that catches e' +
    'very exception (except without on, on E: Exception, on TObject or an else part). An exception that leaves Execute ends the thread silently: Delphi only stores it in FatalException, and nothing reports' +
    ' it unless someone reads that property. Also allowed around the guard: try … finally and a leading NameThreadForDebugging. A body that only calls one routine (also with a method reference as argument,' +
    ' inherited, a method of the class or a nested routine) counts as guarded when that routine is guarded itself; if its body is not in the unit, the finding has low confidence and names the routine. Sile' +
    'nt when the class evaluates FatalException: another method of the class or an ancestor (DoTerminate) reads it, a routine that names the class reads it (code after WaitFor, OnTerminate handler) or assi' +
    'gns such an OnTerminate handler, or another project unit names the class and FatalException (index with index.usages). High confidence. Quick fix only when the class has a field of type ILogger: wrap ' +
    'the body in try … except on E: Exception do and log the message with Error (adds System.SysUtils when missing); without a log no fix, so no empty handler appears. catch-all-without-raise stays silent ' +
    'for this outer handler.",',
    '      "bad": "procedure TIndexWorker.Execute;\nbegin\n  while not Terminated do\n    ProcessNext;\nend;",',
    '      "good": "procedure TIndexWorker.Execute;\nbegin\n  try\n    while not Terminated do\n      ProcessNext;\n  except\n    on E: Exception do\n      FLogger.Error(ClassName + ''.Execute: '' + E.Messag' +
    'e);\n  end;\nend;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "sleep-polling-loop",',
    '      "name": "Waiting loop with Sleep instead of an event",',
    '      "category": "code-smell",',
    '      "severity": "hint",',
    '      "group": "threads",',
    '      "description": "A while or repeat loop whose body only waits with Sleep or SleepEx (optionally with a counter, a time measurement in local variables or a time check that leaves with Exit, Break ' +
    'or raise) and whose condition reads state outside the routine: a field, a property, a global variable or a function (not only local variables, constants, time functions or Terminated). Such a loop rea' +
    'cts late (up to one Sleep interval), costs CPU time on every pass and hangs silently when the state never changes. The message names the polled state and the replacement: TThread.WaitFor for Finished,' +
    ' ITask.Wait for Status, otherwise TEvent.WaitFor or TLightweightEvent.WaitFor with a timeout. Silent when the body does other work, when it already waits on an event, for Sleep(0) (yielding in a spin ' +
    'lock), for conditions that repeat an action (a call with arguments such as TryReplace(…)), for the time limit itself (a comparison with GetTickCount64 or ElapsedMilliseconds), for loops in anonymous m' +
    'ethods (checked on their own) and where another rule already reports the loop: methods of thread classes without Terminated in the loop (thread-loop-without-terminated) and methods that run in the mai' +
    'n thread such as forms, frames, event handlers, timers, paint methods and notifiers (blocking-call-in-main-thread). Medium confidence; no quick fix, because the event has to be set where the state cha' +
    'nges.",',
    '      "bad": "procedure TAtlasBuildInbox.WaitForSignal;\nbegin\n  while not FSignalled do\n    Sleep(25);\nend;",',
    '      "good": "procedure TAtlasBuildInbox.WaitForSignal;\nbegin\n  FSignal.WaitFor(cTimeoutMs);\nend;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "parallel-for-shared-write",',
    '      "name": "Shared variable written in TParallel.For",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "threads",',
    '      "description": "The body of TParallel.For, or of a TTask.Run/Create/Future started inside a loop, writes a variable from outside without a lock: Summe := Summe + …, Inc/Dec or another assignment' +
    ', or changes a collection from outside (Add, Delete, Clear, Insert, Remove …). The iterations run at the same time, so additions get lost or the list is corrupted. Outside means a local variable or pa' +
    'rameter of the enclosing routine, a field of its class or a global variable of the unit; names of unknown origin stay silent. Bodies with a lock (TMonitor, Enter, Acquire, Lock, LockList, BeginWrite, ' +
    'TInterlocked), writes through an index (Werte[I] := …) and nested anonymous methods (Synchronize, Queue) do not count. Types listed in threadSafeTypes count as thread-safe. Medium confidence. Quick fi' +
    'xes: TInterlocked.Add/Increment/Decrement for Integer, Int64 and Cardinal (adds System.SyncObjs), System.TMonitor.Enter/Exit in try … finally around the collection call.",',
    '      "bad": "TParallel.For(0, High(Werte), procedure(I: Integer)\n  begin\n    Summe := Summe + Werte[I];\n  end);",',
    '      "good": "TParallel.For(0, High(Werte), procedure(I: Integer)\n  begin\n    TInterlocked.Add(Summe, Werte[I]);\n  end);",',
    '      "options": [',
    '        {',
    '          "name": "threadSafeTypes",',
    '          "type": "string-list",',
    '          "default": [',
    '            "TThreadList",',
    '            "TThreadedQueue"',
    '          ],',
    '          "description": "Types that count as thread-safe; their collection calls stay silent."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "thread-unsafe-increment",',
    '      "name": "Counter in a thread without TInterlocked",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "threads",',
    '      "description": "Inc, Dec, X := X + 1 or X := X - 1 without a lock on a global variable in Execute of a TThread descendant, or on a field or global variable in the body of TTask.Run/Create/Future' +
    ' outside loops and of TThread.CreateAnonymousThread. Inc is not atomic: when several threads count at the same time, increments get lost. Thread classes come from the unit (also through intermediate c' +
    'lasses) and from the index. Own fields of the thread in Execute and captured local variables of a single task have only one writer and stay silent, as do bodies with a lock (TMonitor, Enter, Acquire, ' +
    'Lock, LockList, BeginWrite, TInterlocked) and nested anonymous methods (Synchronize, Queue). Tasks inside loops and TParallel.For are reported by parallel-for-shared-write. Medium confidence. Quick fi' +
    'x: TInterlocked.Increment/Decrement/Add for Integer, Int64 and Cardinal (adds System.SyncObjs).",',
    '      "bad": "procedure TArbeiter.Execute;\nbegin\n  while not Terminated do\n    if Holen then Inc(GVerarbeitet);\nend;",',
    '      "good": "procedure TArbeiter.Execute;\nbegin\n  while not Terminated do\n    if Holen then TInterlocked.Increment(GVerarbeitet);\nend;",',
    '      "safeFix": false',
    '    }');

implementation

end.
