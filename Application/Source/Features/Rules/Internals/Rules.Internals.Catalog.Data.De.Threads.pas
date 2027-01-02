/// <summary>Regeln des Teils Threads aus regelkatalog.de.json für den eingebetteten Regelkatalog.</summary>
/// <remarks>
/// Erzeugt von Tools/Update-RuleCatalog.ps1 aus Katalog\regelkatalog.de.json.
/// Nicht von Hand ändern.
/// </remarks>
unit Rules.Internals.Catalog.Data.De.Threads;

interface

const
  /// <summary>JSON-Zeilen der Regeln des Teils Threads, Regeln durch Komma getrennt.</summary>
  cCatalogLinesDeThreads: array[0..150] of string = (
    '{',
    '      "id": "thread-vcl-access",',
    '      "name": "VCL-Zugriff aus einem Thread",',
    '      "description": "TThread.Execute, TThread.CreateAnonymousThread oder TTask greift außerhalb von Synchronize oder Queue auf die VCL zu (Application, Screen, ShowMessage, MessageDlg …). Die VCL ist' +
    ' nicht threadsicher."',
    '    },',
    '{',
    '      "id": "lock-without-finally",',
    '      "name": "Sperre ohne try/finally",',
    '      "description": "Auf eine Sperre (TCriticalSection.Enter/Acquire, TMonitor.Enter, BeginRead/BeginWrite, TSpinLock.Enter, TMutex.Acquire, EnterCriticalSection oder ein Paar aus der Option lockPair' +
    's) folgt kein try/finally mit der Freigabe. Eine Ausnahme lässt die Sperre gesetzt.",',
    '      "options": [',
    '        {',
    '          "name": "lockPairs",',
    '          "description": "Weitere Sperrpaare als [[\"Sperren\", \"Freigeben\"]]."',
    '        }',
    '      ]',
    '    },',
    '{',
    '      "id": "thread-use-after-free-on-terminate",',
    '      "name": "Thread nach dem Start mit FreeOnTerminate benutzt",',
    '      "description": "Ein Thread mit FreeOnTerminate := True kann sich gleich nach dem Start selbst freigeben; danach greift die Variable womöglich auf ein freigegebenes Objekt zu."',
    '    },',
    '{',
    '      "id": "thread-free-with-free-on-terminate",',
    '      "name": "Free auf einem Thread mit FreeOnTerminate",',
    '      "description": "Free auf einem Thread mit FreeOnTerminate := True gibt ihn doppelt frei."',
    '    },',
    '{',
    '      "id": "synchronize-in-destructor",',
    '      "name": "Synchronize im Destruktor eines Threads",',
    '      "description": "Synchronize im Destruktor eines TThread-Nachfahren (oder in einer Methode, die er aufruft) verklemmt sich: Der Hauptthread wartet in WaitFor, der Thread auf Synchronize."',
    '    },',
    '{',
    '      "id": "thread-resume-suspend",',
    '      "name": "Veraltetes TThread.Resume/Suspend",',
    '      "description": "TThread.Resume und Suspend sind veraltet. Einen erzeugten Thread mit Start starten; Suspend hat keinen sicheren Ersatz, stattdessen mit einem Ereignis warten. Still, wenn der dek' +
    'larierte Typ des Empfängers eine vollständige Vorfahrenkette ohne TThread hat (eigene Klassen mit Methoden Resume/Suspend)."',
    '    },',
    '{',
    '      "id": "threadvar-managed",',
    '      "name": "threadvar mit verwaltetem Typ",',
    '      "description": "Delphi finalisiert threadvar-Variablen nicht. Ein String, Interface, dynamisches Array oder Variant in einer threadvar (auch in einem Record oder statischen Array) leckt in jedem' +
    ' Thread, der endet. Typen werden in der Datei und im Index aufgelöst. Konfidenz hoch. Keine Schnellkorrektur: den Wert am Thread-Ende freigeben (etwa in TThread.Execute auf '''' bzw. nil setzen) oder st' +
    'attdessen einen Zeiger bzw. Puffer fester Größe ablegen."',
    '    },',
    '{',
    '      "id": "processmessages-in-loop",',
    '      "name": "Application.ProcessMessages in Schleifen",',
    '      "description": "Application.ProcessMessages in einer for-, while- oder repeat-Schleife oder direkt in einem Ereignis-Handler (Methode mit Parameter Sender) öffnet die Tür für Wiedereintritt: Der' +
    ' Benutzer klickt erneut, schließt das Formular oder startet den Vorgang doppelt. Aufrufe in anonymen Methoden überlässt die Regel thread-vcl-access; ProcessMessages anderer Objekte zählt nicht. Konfid' +
    'enz mittel, keine Schnellkorrektur: die Arbeit in einen Thread oder TTask auslagern oder den Auslöser bis zum Ende sperren. Die Option allowIn nennt Methoden, in denen es erlaubt ist.",',
    '      "options": [',
    '        {',
    '          "name": "allowIn",',
    '          "description": "Methoden, in denen ProcessMessages erlaubt ist, als Name oder Klasse.Name."',
    '        }',
    '      ]',
    '    },',
    '{',
    '      "id": "queue-nil-in-package",',
    '      "name": "TThread.Queue(nil, …) in einem Package",',
    '      "description": "TThread.Queue(nil, …) oder TThread.ForceQueue(nil, …) in einer Unit eines Design-Time- oder Laufzeit-Packages: Der Eintrag gehört keinem Thread, beim Entladen des Packages räumt ' +
    'ihn niemand weg, und CheckSynchronize ruft ihn womöglich danach in fremdem Speicher auf. Package-Units erkennt die Regel über die .dpk bzw. .dproj des geladenen Projekts (eine .dpk ohne Projekt für si' +
    'ch). Eine Zeile mit dem Kommentar aus okMarker (Vorgabe mainthread-ok) ist ausgenommen. Sicherheit hoch. Korrektur: auf den Wrapper aus der Option wrapper umschreiben (Vorgabe TAtlasMainThread.Queue, ' +
    'bei ForceQueue ForceQueue); mit Klammer steht der Text so vor den übrigen Argumenten. ForceQueue mit Verzögerung bekommt keine Korrektur. Der Kommandozeilen-Linter liest die .dpk-Dateien unter dem gep' +
    'rüften Ordner. Leistet für jedes Plugin-Projekt dasselbe wie Tools/Check-MainThreadQueue.ps1; das Skript bleibt für Prüfungen ohne Atlas-Server.",',
    '      "options": [',
    '        {',
    '          "name": "wrapper",',
    '          "description": "Ersatz für TThread.Queue(nil, in der Schnellkorrektur."',
    '        },',
    '        {',
    '          "name": "okMarker",',
    '          "description": "Kommentar, der eine Zeile ausnimmt."',
    '        }',
    '      ]',
    '    },',
    '{',
    '      "id": "queue-without-remove",',
    '      "name": "Thread reiht ein, entfernt die Einträge aber nie",',
    '      "description": "Ein Nachfahr von TThread reiht am eigenen Thread in den Hauptthread ein (Queue(…), ForceQueue(…), TThread.Queue(Self, …) oder TThread.Queue(CurrentThread, …)), aber niemand entfe' +
    'rnt die Einträge mit RemoveQueuedEvents. Was beim Anhalten des Threads noch wartet, läuft danach mit freigegebenen Objekten bzw. nach dem Entladen des Packages in fremdem Speicher. TThread.Destroy ruf' +
    't selbst RemoveQueuedEvents(Self) (Delphi und Free Pascal); die Regel meldet deshalb nur, wenn ein Destruktor der Klasse oder eines Vorfahren der Unit inherited nicht aufruft. Als Entfernen zählt auße' +
    'rdem ein Aufruf in einer Methode der Klasse oder eines Vorfahren der Unit, ein Aufruf mit einem anderen Argument als Self oder nil an anderer Stelle der Unit (der Besitzer räumt beim Anhalten auf, TTh' +
    'read.RemoveQueuedEvents(FWorker)) und eine andere Unit des Projekts, die Klasse und RemoveQueuedEvents nennt (Index mit index.usages). Synchronize wartet und wird nicht gemeldet; Queue(nil, …) meldet ' +
    'queue-nil-in-package; eine eigene Methode namens Queue zählt nicht. Sicherheit hoch; niedrig, wenn ein Vorfahr aus einer anderen Unit die Einträge entfernen könnte. Korrektur: RemoveQueuedEvents(Self)' +
    ' im Destruktor vor inherited ergänzen (legt den Destruktor hinter dem letzten Konstruktor an, wenn er fehlt; nicht bei eingebetteten Klassen)."',
    '    },',
    '{',
    '      "id": "field-lock-inconsistent",',
    '      "name": "Feld meist unter Sperre geschrieben, hier ohne",',
    '      "description": "Ein Feld wird in Methoden seiner Klasse mindestens zweimal unter derselben Sperre geschrieben, an anderer Stelle aber ohne Sperre; der Befund steht an der ungeschützten Schreibst' +
    'elle. Andere Threads können den Wert gleichzeitig ändern: verlorene Zählungen, beschädigte Listen, Zugriffsverletzungen. Schreibstellen sind Zuweisungen und die eingebauten Routinen, die ihr Argument ' +
    'ändern: Inc, Dec, SetLength, Include, Exclude, FreeAndNil, Insert und Delete. Hat das Feld einen Referenztyp (String, Variant, dynamisches Array, Interface IName, Klasse der Unit oder gängige Klasse d' +
    'er RTL wie TList, TStringList, TDictionary<K, V>), meldet die Regel auch ungeschützte Lesestellen: ein anderer Thread kann den Wert dazwischen ersetzen oder freigeben. Sperren sind TMonitor.Enter/Exit' +
    '(X) (auch auf einem Objekt aus TAtlasSharedLock.New), X.Enter/Leave bzw. Enter/Exit (TCriticalSection, TSpinLock), X.Acquire/Release, X.BeginRead/EndRead und X.BeginWrite/EndWrite (TMultiReadExclusive' +
    'WriteSynchronizer, TLightweightMREW), X.Lock/Unlock, EnterCriticalSection/LeaveCriticalSection(X) und Paare aus der Option lockPairs (als X.M und als Routine M(X)), Methoden der Klasse ohne Argumente,' +
    ' deren Rumpf nur X sperrt oder freigibt (Lock ruft FLock.Enter), sonst M ohne Empfänger wie Self.M, auch if not TryEnter(X) then Exit und der then-Zweig von if TryEnter(X) then (ebenso TryAcquire und ' +
    'TMonitor.Enter(X, Zeitgrenze)); der Bereich reicht von der Sperre bis zur Freigabe in derselben Anweisungsliste oder im finally-Teil eines folgenden try. Bei verschachtelten Sperren zählen alle gehalt' +
    'enen: Das Feld ist geschützt, wenn eine davon die ist, unter der es sonst geschrieben wird. Konstruktoren, Destruktoren, Klassenmethoden, AfterConstruction und BeforeDestruction zählen nicht (noch bzw' +
    '. kein anderer Thread sieht das Objekt), ebenso private und geschützte Methoden, die nur sie aufrufen und die von außen nichts erreicht (öffentliche Überladung, message, override, Methode eines Interf' +
    'aces der Klasse). Eine private oder geschützte Methode, die die Klasse nur unter derselben Sperre aufruft, gilt als geschützt, außer eine öffentliche Property liest oder schreibt über sie, eine ihrer ' +
    'Überladungen ist öffentlich, sie behandelt eine Nachricht oder setzt ein Interface der Klasse um; Aufrufe aus Konstruktor und Destruktor und Aufrufe ihrer selbst ändern daran nichts. Ein Feld mit dem ' +
    'Kommentar // lock-free: <Grund> an seiner Deklaration bleibt still. Anonyme Methoden, lokale Routinen, Sperren in Basisklassen und über Hilfsobjekte werden nicht betrachtet. Sicherheit mittel.",',
    '      "options": [',
    '        {',
    '          "name": "lockPairs",',
    '          "description": "Weitere Sperrpaare als [[\"Sperren\", \"Freigeben\"]], etwa für eigene Sperrklassen oder Hilfsroutinen."',
    '        }',
    '      ]',
    '    },',
    '{',
    '      "id": "blocking-call-in-main-thread",',
    '      "name": "Blockierender Aufruf im Hauptthread",',
    '      "description": "Sleep, WaitFor, WaitForSingleObject, WaitForMultipleObjects oder Wait in Methoden von Formularen und Frames (Klassen, die von TForm, TCustomForm, TFrame oder TCustomFrame erben) ' +
    'und in Ereignis-Handlern (Methoden mit Parameter Sender) außerhalb von Thread-Klassen. Die Oberfläche friert ein, solange der Aufruf wartet; wartet der andere Thread auf Synchronize, hängt das Program' +
    'm. WaitFor ohne Timeout auf einer Variablen nennt die Gefahr der Synchronize-Verklemmung. Sleep, WaitForSingleObject und WaitForMultipleObjects zählen nur ohne Empfänger (oder mit Winapi.Windows), Wai' +
    'tFor und Wait nur mit Empfänger. Ein Literal-Timeout unter maxSleepMs (Sleep(10), WaitForSingleObject(H, 0)) bleibt still, außer ein kurzes Sleep in einer Warteschleife ohne Application.ProcessMessage' +
    's. Anonyme Methoden sind ausgenommen (TTask.Run, TThread.Queue), eingebettete Routinen gehören zu ihrer Methode. Aufrufe in Hilfsroutinen zählen auch, ebenso in anderen Units: Der Befund steht an der ' +
    'blockierenden Stelle und nennt die Kette vom Einstiegspunkt des Hauptthreads (maxDepth Aufrufebenen, Vorgabe 3; 0 meldet nur den Einstiegspunkt selbst, wie vor 2.5). Einstiegspunkte (entryPoints): Ere' +
    'ignis-Handler, Methoden von Formularen und Frames, Timer von TTimer-Nachfahren und Methoden, die einem OnTimer zugewiesen werden, Paint, CreateWnd und WndProc von Steuerelementen, Methoden von Klassen' +
    ', die ToolsAPI-Notifier umsetzen. Die Kette endet bei einem Aufruf in einer anonymen Methode (TTask.Run, TThread.CreateAnonymousThread, TParallel.For), in einer Thread-Klasse, in einem Zyklus und bei ' +
    'einem Aufruf über ein Interface oder eine virtuelle Methode, die der Index mit mehr als einer Umsetzung kennt; mit genau einer Umsetzung hat der Befund mittlere Konfidenz. Erreichen mehrere Einstiegsp' +
    'unkte den Aufruf, nennt der Befund die kürzeste Kette und zählt die übrigen. Der Hover zeigt jedes Glied mit Datei und Zeile. ioCalls nennen Aufrufe, die nur in bestimmten Lagen blockieren: TFile.*, T' +
    'Directory.GetFiles und TStringList.LoadFromFile in einer Schleife, synchrone HTTP-Aufrufe (TNetHTTPClient, THTTPClient, TIdHTTP) überall. Ketten brauchen das Projekt der Unit und einen vollständigen I' +
    'ndex; ohne sie werden nur Aufrufe im Einstiegspunkt selbst gemeldet. Gesucht wird nur in den Projekten, die die Unit übersetzen, und nur so weit, wie es billig bleibt: Ein Name, der in mehr als 16 Dat' +
    'eien steht, und Aufrufer jenseits von 24 gelesenen Dateien je Routine bleiben ungesehen. Konfidenz mittel für Aufrufe im Einstiegspunkt selbst, hoch für Ketten über sichere Aufrufe. Keine Schnellkorre' +
    'ktur: die Arbeit in TTask.Run auslagern und das Ergebnis mit TThread.Queue melden.",',
    '      "options": [',
    '        {',
    '          "name": "maxSleepMs",',
    '          "description": "Literal-Timeouts unter diesem Wert (Millisekunden) werden nicht gemeldet; ein kurzes Sleep in einer Warteschleife schon."',
    '        },',
    '        {',
    '          "name": "calls",',
    '          "description": "Aufrufe, die blockieren. Andere Namen werden unabhängig von ihren Argumenten gemeldet."',
    '        },',
    '        {',
    '          "name": "maxDepth",',
    '          "description": "Aufrufebenen ab dem Einstiegspunkt des Hauptthreads, in denen blockierende Aufrufe von Hilfsroutinen gemeldet werden; 0 meldet nur Aufrufe im Einstiegspunkt selbst (Verhalten' +
    ' bis 2.4) und kennt ioCalls nicht."',
    '        },',
    '        {',
    '          "name": "ioCalls",',
    '          "description": "Aufrufe, die nur in bestimmten Lagen blockieren, als Typ.Methode (Typ.* für jede Methode des Typnamens im Aufruf). Dateiaufrufe zählen in einer Schleife, Aufrufe mit HTTP im ' +
    'Typnamen überall. Eine leere Liste schaltet sie ab."',
    '        },',
    '        {',
    '          "name": "entryPoints",',
    '          "description": "Einstiegspunkte des Hauptthreads: handlers, forms, timers, paint, notifiers. Eine leere Liste wählt alle."',
    '        }',
    '      ]',
    '    },',
    '{',
    '      "id": "thread-loop-without-terminated",',
    '      "name": "Thread-Schleife ohne Terminated",',
    '      "description": "Eine while- oder repeat-Schleife in TThread.Execute oder in einer Methode der Thread-Klasse, die nur von dort aufgerufen wird (auch über andere solche Methoden, eingebettete Rout' +
    'inen eingeschlossen), prüft Terminated nicht. Terminate wirkt dann nicht, und WaitFor bzw. Free hängen beim Beenden. Gemeldet für Endlosschleifen (while True, until False) und für Warteschleifen mit S' +
    'leep, WaitFor, WaitForSingleObject, WaitForMultipleObjects, MsgWaitForMultipleObjects, Wait oder Yield, deren Bedingung und Rumpf Terminated bzw. CheckTerminated nie erwähnen. Thread-Klassen kommen au' +
    's der Unit und dem Index. Begrenzte Schleifen, for-Schleifen, anonyme Methoden und Klassen, die TerminatedSet überschreiben (sie beenden ihre Schleifen auf anderem Weg), bleiben still. Konfidenz hoch.' +
    ' Korrektur: Terminated in die Schleifenbedingung aufnehmen (while True → while not Terminated, sonst and not Terminated; until False → until Terminated, sonst or Terminated)."',
    '    },',
    '{',
    '      "id": "anonymous-thread-not-started",',
    '      "name": "Anonymer Thread nie gestartet",',
    '      "description": "TThread.CreateAnonymousThread(…) legt den Thread angehalten und mit FreeOnTerminate an. Ohne Start läuft er nie, und weil er nie endet, wird er auch nie freigegeben. Gemeldet für' +
    ' den Aufruf als eigene Anweisung und für eine lokale Variable (auch Inline-Variable), die weder mit Start oder Resume gestartet noch weitergegeben wird (Argument, Zuweisung, Result, Feld). Eigenschaft' +
    'en wie FreeOnTerminate oder OnTerminate zu setzen gilt nicht als Weitergabe. Konfidenz hoch. Korrektur: .Start anhängen; bei einer Variablen T.Start; nach der letzten Anweisung desselben Blocks, die s' +
    'ie erwähnt."',
    '    },',
    '{',
    '      "id": "task-exception-unobserved",',
    '      "name": "Exception in TTask geht verloren",',
    '      "description": "TTask.Run(…) bzw. TTask.Create(…).Start, dessen Ergebnis nicht gespeichert und nie mit Wait, Status o. ä. abgefragt wird und dessen anonyme Methode kein try … except hat. Eine Ex' +
    'ception im Task verschwindet still. Auch gemeldet für eine lokale Variable, die nie wieder vorkommt (bei TTask.Create nur in V.Start). Still bei gespeicherten Ergebnissen (Felder, Result, jede andere ' +
    'Verwendung der Variablen) und bei Methodenzeigern, deren Rumpf die Regel nicht sieht. Konfidenz mittel. Korrektur: den Rumpf in try … except einschließen und die Meldung über TThread.Queue mit ShowMes' +
    'sage im Hauptthread zeigen (ergänzt Vcl.Dialogs, in FireMonkey-Units FMX.Dialogs, und System.SysUtils im uses, wenn sie fehlen); nur, wenn begin und end der anonymen Methode auf eigenen Zeilen stehen.' +
    '"',
    '    },',
    '{',
    '      "id": "thread-execute-without-except",',
    '      "name": "Ausnahme in TThread.Execute beendet den Thread still",',
    '      "description": "Eine Überschreibung von Execute in einem Nachfahren von TThread (aus Unit und Index, auch über eigene Thread-Vorfahren), deren Rumpf nicht ganz in einem try … except steht, das j' +
    'ede Ausnahme fängt (except ohne on, on E: Exception, on TObject oder ein else-Teil). Eine Ausnahme, die Execute verlässt, beendet den Thread still: Delphi legt sie nur in FatalException ab, und gemeld' +
    'et wird nichts, solange niemand die Eigenschaft liest. Um den Schutz erlaubt sind ein try … finally und ein vorangestelltes NameThreadForDebugging. Ein Rumpf, der nur eine Routine aufruft (auch mit Me' +
    'thodenreferenz als Argument, inherited, eine Methode der Klasse oder eine eingebettete Routine), gilt als geschützt, wenn diese Routine selbst geschützt ist; steht ihr Rumpf nicht in der Unit, hat der' +
    ' Befund Konfidenz niedrig und nennt die Routine. Still, wenn die Klasse FatalException auswertet: eine andere Methode der Klasse oder eines Vorfahren (DoTerminate) liest sie, eine Routine, die die Kla' +
    'sse nennt, liest sie (Code nach WaitFor, OnTerminate-Handler) oder weist einen solchen OnTerminate-Handler zu, oder eine andere Unit des Projekts nennt Klasse und FatalException (Index mit index.usage' +
    's). Konfidenz hoch. Korrektur nur, wenn die Klasse ein Feld vom Typ ILogger hat: den Rumpf in try … except on E: Exception do einschließen und die Meldung mit Error protokollieren (ergänzt System.SysU' +
    'tils, wenn es fehlt); ohne Protokoll keine Korrektur, damit kein leerer Handler entsteht. catch-all-without-raise bleibt für diesen äußeren Handler still."',
    '    },',
    '{',
    '      "id": "sleep-polling-loop",',
    '      "name": "Warteschleife mit Sleep statt Warten auf ein Ereignis",',
    '      "description": "Eine while- oder repeat-Schleife, deren Rumpf nur mit Sleep oder SleepEx wartet (optional mit Zähler, Zeitmessung in lokalen Variablen oder einer Zeitprüfung, die mit Exit, Break' +
    ' oder raise abbricht), und deren Bedingung einen Zustand außerhalb der Routine liest: ein Feld, eine Eigenschaft, eine globale Variable oder eine Funktion (nicht nur lokale Variablen, Konstanten, Zeit' +
    'funktionen oder Terminated). Eine solche Schleife reagiert spät (bis zu einem Sleep-Intervall), kostet bei jedem Durchlauf Rechenzeit und hängt still, wenn sich der Zustand nie ändert. Die Meldung nen' +
    'nt den abgefragten Zustand und den Ersatz: TThread.WaitFor bei Finished, ITask.Wait bei Status, sonst TEvent.WaitFor bzw. TLightweightEvent.WaitFor mit Zeitgrenze. Still, wenn der Rumpf anderes tut, s' +
    'chon auf ein Ereignis wartet, bei Sleep(0) (Zeitscheibe abgeben im Spinlock), bei Bedingungen, die eine Aktion wiederholen (Aufruf mit Argumenten wie TryReplace(…)), für die Zeitgrenze selbst (Verglei' +
    'ch mit GetTickCount64 oder ElapsedMilliseconds), bei Schleifen in anonymen Methoden (für sich geprüft) und wo eine andere Regel die Schleife schon meldet: Methoden von Thread-Klassen ohne Terminated i' +
    'n der Schleife (thread-loop-without-terminated) und Methoden, die im Hauptthread laufen, etwa Formulare, Frames, Ereignis-Handler, Timer, Zeichenmethoden und Notifier (blocking-call-in-main-thread). K' +
    'onfidenz mittel; keine Korrektur, weil das Ereignis dort gesetzt werden muss, wo sich der Zustand ändert."',
    '    },',
    '{',
    '      "id": "parallel-for-shared-write",',
    '      "name": "Gemeinsame Variable in TParallel.For geschrieben",',
    '      "description": "Der Rumpf von TParallel.For bzw. eines TTask.Run/Create/Future, der in einer Schleife entsteht, schreibt eine Variable von außerhalb ohne Sperre: Summe := Summe + …, Inc/Dec oder' +
    ' eine andere Zuweisung, oder er verändert eine Sammlung von außerhalb (Add, Delete, Clear, Insert, Remove …). Die Durchläufe laufen gleichzeitig; Additionen gehen verloren oder die Liste wird beschädi' +
    'gt. Von außerhalb heißt: lokale Variable oder Parameter der umgebenden Routine, Feld ihrer Klasse oder globale Variable der Unit; Namen unbekannter Herkunft bleiben still. Rümpfe mit Sperre (TMonitor,' +
    ' Enter, Acquire, Lock, LockList, BeginWrite, TInterlocked), Zugriffe über Index (Werte[I] := …) und verschachtelte anonyme Methoden (Synchronize, Queue) zählen nicht. Typen aus threadSafeTypes gelten ' +
    'als threadsicher. Sicherheit mittel. Korrekturen: TInterlocked.Add/Increment/Decrement bei Integer, Int64 und Cardinal (ergänzt System.SyncObjs), System.TMonitor.Enter/Exit in try … finally um den Sam' +
    'mlungsaufruf.",',
    '      "options": [',
    '        {',
    '          "name": "threadSafeTypes",',
    '          "description": "Typen, die als threadsicher gelten; ihre Sammlungsaufrufe bleiben still."',
    '        }',
    '      ]',
    '    },',
    '{',
    '      "id": "thread-unsafe-increment",',
    '      "name": "Zähler im Thread ohne TInterlocked",',
    '      "description": "Inc, Dec, X := X + 1 oder X := X - 1 ohne Sperre auf einer globalen Variablen in Execute eines TThread-Nachfahren bzw. auf einem Feld oder einer globalen Variablen im Rumpf von T' +
    'Task.Run/Create/Future außerhalb von Schleifen und von TThread.CreateAnonymousThread. Inc ist nicht atomar: zählen mehrere Threads gleichzeitig, gehen Erhöhungen verloren. Thread-Klassen kommen aus de' +
    'r Unit (auch über Zwischenklassen) und aus dem Index. Eigene Felder des Threads in Execute und eingefangene lokale Variablen eines einzelnen Tasks haben nur einen Schreiber und bleiben still, ebenso R' +
    'ümpfe mit Sperre (TMonitor, Enter, Acquire, Lock, LockList, BeginWrite, TInterlocked) und verschachtelte anonyme Methoden (Synchronize, Queue). Tasks in Schleifen und TParallel.For meldet parallel-for' +
    '-shared-write. Sicherheit mittel. Korrektur: TInterlocked.Increment/Decrement/Add bei Integer, Int64 und Cardinal (ergänzt System.SyncObjs)."',
    '    }');

implementation

end.
