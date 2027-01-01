/// <summary>Regeln des Teils Ownership aus regelkatalog.de.json für den eingebetteten Regelkatalog.</summary>
/// <remarks>
/// Erzeugt von Tools/Update-RuleCatalog.ps1 aus Katalog\regelkatalog.de.json.
/// Nicht von Hand ändern.
/// </remarks>
unit Rules.Internals.Catalog.Data.De.Ownership;

interface

const
  /// <summary>JSON-Zeilen der Regeln des Teils Ownership, Regeln durch Komma getrennt.</summary>
  cCatalogLinesDeOwnership: array[0..161] of string = (
    '{',
    '      "id": "destroy-without-override",',
    '      "name": "Destroy ohne override",',
    '      "description": "Ein destructor Destroy ist ohne override deklariert. Free ruft TObject.Destroy auf, dieser Destruktor läuft also nie."',
    '    },',
    '{',
    '      "id": "field-not-freed",',
    '      "name": "Feld erzeugt, aber nie freigegeben",',
    '      "description": "Ein Objektfeld, das der Konstruktor (oder eine von ihm aufgerufene private Methode) mit TKlasse.Create erzeugt, wird in der Klasse nirgends freigegeben (kein Free, FreeAndNil ode' +
    'r eine Routine auf FreeAndNil wie ALFreeAndNil, Destroy oder DisposeOf): ein Speicherleck. Ausgenommen sind Komponenten mit einem Owner ungleich nil, Interface- und Record-Felder sowie die Klassen aus' +
    ' der Option ignoreTypes; TObjectList- und TObjectDictionary-Felder sind normale Felder. Konfidenz mittel. Schnellkorrekturen: das Feld im Destruktor freigeben oder alle eigenen Objekte der Klasse frei' +
    'geben; ein fehlender Destruktor wird mit override und inherited angelegt. Die Freigaben stehen vor inherited in umgekehrter Erzeugungsreihenfolge, als Free oder FreeAndNil (refactoring.freeFieldsStyle' +
    '). Bis #918 hieß die Regel owned-field-not-freed; Einstellungen und Unterdrückungen mit dieser Kennung wirken weiter.",',
    '      "options": [',
    '        {',
    '          "name": "ignoreTypes",',
    '          "description": "Klassen, die anderswo freigegeben werden; generische Typen treffen ohne Typparameter."',
    '        }',
    '      ]',
    '    },',
    '{',
    '      "id": "owned-field-free-unclear",',
    '      "name": "Unklar, ob ein erzeugtes Feld freigegeben werden muss",',
    '      "description": "Ein im Konstruktor erzeugtes, nicht freigegebenes Objektfeld wird auch zurückgegeben (Result := FFeld, Exit(FFeld)), an eine Property eines anderen Objekts oder an dessen Add…, I' +
    'nsert…, Register…, Attach…, Push oder Enqueue übergeben, ohne Create zugewiesen oder ist über eine Property (write FFeld) schreibbar. Ob die Klasse das Objekt noch besitzt, entscheidet der Entwickler;' +
    ' deshalb gibt es keine Schnellkorrektur. Still bleibt die Regel, wenn der Empfänger seine Elemente besitzt: ein Feld vom Typ TObjectList, TObjectStack, TObjectQueue oder TComponentList, das nicht mit ' +
    'False erzeugt wird, oder ein Feld, dessen Klasse (aus der Datei oder dem Index) eine solche Liste für den Elementtyp hält. Felder vom Typ TArray<T> sind dynamische Arrays und werden nie gemeldet."',
    '    },',
    '{',
    '      "id": "use-after-free",',
    '      "name": "Objekt nach Free weiter benutzt",',
    '      "description": "Nach X.Free, X.Destroy, X.DisposeOf, FreeAndNil(X) oder Dispose(X) wird X ohne neue Zuweisung wieder benutzt: Methode, Feld, Index oder X^, with X, nach Free auch Assigned(X) (im' +
    'mer True) oder ein zweites Free. Die Regel folgt dem Datenfluss der Routine; eine Zuweisung an X, die Übergabe von X an eine Routine, @X und nach FreeAndNil eine Abfrage auf nil beenden den Weg, Wege ' +
    'nur über eine mögliche Ausnahme bleiben aus. Konfidenz hoch, wenn Freigabe und Zugriff im selben Block nacheinander stehen, sonst mittel. Keine automatische Korrektur; die Aktion springt zur Freigabe.' +
    ' Der Befund trägt seinen Weg (path): die Bedingungen und Schleifen auf dem Weg, die Freigabe und den Zugriff als nummerierte Schritte (①②③), im Editor mit der Leiste „Schritt n von m“, im Fenster „Atl' +
    'as-Prüfung“ als Unterzeilen und in --check als path (JSON) und codeFlows (SARIF); Einstellung problems.findingPath."',
    '    },',
    '{',
    '      "id": "field-free-without-nil",',
    '      "name": "Feld freigegeben, Verweis bleibt stehen",',
    '      "description": "FFeld.Free in einer Methode außerhalb des Destruktors, und ein Weg zum Ende der Methode setzt das Feld nicht neu. Ein späterer Zugriff oder ein zweites Free trifft freigegebenen ' +
    'Speicher. Neu setzt eine Zuweisung oder der Aufruf einer Methode derselben Klasse, die das Feld zuweist. Felder sind die der Klassendeklaration in der Unit. Ausgenommen sind Destruktoren, Methoden mit' +
    ' [TearDown] oder [TearDownFixture], Methoden, die nur aus diesen aufgerufen werden, und die Methoden aus der Option ignoreMethods. Konfidenz mittel. Schnellkorrektur: FreeAndNil(FFeld).",',
    '      "options": [',
    '        {',
    '          "name": "ignoreMethods",',
    '          "description": "Methoden, in denen Free ohne nil erlaubt ist."',
    '        }',
    '      ]',
    '    },',
    '{',
    '      "id": "field-overwritten-without-free",',
    '      "name": "Feld neu erzeugt, ohne das bisherige Objekt freizugeben",',
    '      "description": "FFeld := TKlasse.Create(…) in einer Methode außer Konstruktor und Destruktor, und davor gibt nichts in der Methode das alte Objekt frei oder prüft das Feld. Jeder weitere Aufruf ' +
    'der Methode leckt das vorige Objekt, auch wenn der Destruktor das Feld freigibt (field-not-freed bleibt dann stumm). Still bleibt die Regel, wenn die Methode das Feld vor der Zuweisung freigibt (Free,' +
    ' FreeAndNil, Destroy), oder ein anderes Feld der Klasse auf nil prüft (Assigned, = nil, <> nil, auch im Kopf eines umschließenden if, auch ein Interface-Feld), schon zuweist (auch nil) oder weitergibt' +
    ' (rechte Seite, Argument); bei Komponenten mit Owner, Feldern vom Typ Interface oder Record, gleichnamigen lokalen Variablen und in Methoden, die nur einmal laufen: Init, Initialize, AfterConstruction' +
    ', Loaded, SetUp (DUnit), Methoden von DUnitX-Testklassen (Attribute [Setup], [TearDown], [Test]), OnCreate-Behandlungen (FormCreate(Sender: TObject)) und Methoden, die nur aus Konstruktoren der Klasse' +
    ' aufgerufen werden. Die Freigabe in einer Hilfsmethode davor wird nicht verfolgt. Konfidenz mittel, weil sich die Aufrufhäufigkeit statisch nur schätzen lässt. Schnellkorrektur: FreeAndNil(FFeld); vor' +
    ' die Zuweisung, wenn sie als eigene Anweisung in einem begin-Block steht."',
    '    },',
    '{',
    '      "id": "destroy-called-directly",',
    '      "name": "Destroy statt Free aufgerufen",',
    '      "description": "Obj.Destroy wird direkt als Anweisung aufgerufen. Ist Obj nil, knallt der Aufruf; Free prüft vorher auf nil und ist der übliche Weg, ein Objekt freizugeben. inherited Destroy und' +
    ' Aufrufe eines Destruktors mit Argumenten sind ausgenommen. Konfidenz hoch. Schnellkorrektur: aus Destroy wird Free."',
    '    },',
    '{',
    '      "id": "owned-item-freed",',
    '      "name": "Element einer besitzenden Liste zusätzlich freigegeben",',
    '      "description": "Ein Element einer TObjectList/TObjectList<T> (OwnsObjects, Vorgabe True) oder eines TObjectDictionary mit doOwnsValues wird mit Free, FreeAndNil, Destroy oder DisposeOf freigegeb' +
    'en, direkt (Liste[I].Free, Liste.Items[I].Free) oder über eine Variable aus Liste[I], Liste.First/Last oder einer for-in-Schleife über die Liste bzw. Dictionary.Values. Die Liste gibt das Element selb' +
    'st frei: bei Delete, Remove, Clear, einer Zuweisung an Liste[I] oder spätestens beim Freigeben, also doppelt. Besitzend ist eine Liste, wenn die Unit sie so erzeugt (TObjectList ohne False, TObjectDic' +
    'tionary mit doOwnsValues) oder ohne Erzeugung als TObjectList deklariert (nicht als Parameter, dessen OwnsObjects unbekannt ist), und kein OwnsObjects := False folgt. Extract in derselben Routine läss' +
    't die Regel schweigen. Sicherheit hoch. Korrekturen: Free entfernen (die ganze Schleife, wenn sie nur freigibt), Delete bzw. Remove statt Free, Extract statt Remove."',
    '    },',
    '{',
    '      "id": "create-without-assignment",',
    '      "name": "Objekt erzeugt und sofort verloren",',
    '      "description": "TStringList.Create; als eigene Anweisung: Das Objekt wird erzeugt, aber nirgends gespeichert und nie freigegeben (Speicherleck). Still bleiben Komponenten mit Owner (erstes Argum' +
    'ent Self, Owner, AOwner, Application oder ein Nachfahr von TComponent mit einem Argument ungleich nil), Threads (geben sich mit FreeOnTerminate selbst frei), Records, unbekannte Klassen mit Argumenten' +
    ' und Klassen aus selfRegistering. Sicherheit hoch. Korrektur: Zuweisung an eine neue lokale Variable, die folgenden Anweisungen des Blocks in try/finally mit Free.",',
    '      "options": [',
    '        {',
    '          "name": "selfRegistering",',
    '          "description": "Klassen, die sich im Konstruktor selbst registrieren, als Muster mit * und ?; Create als Anweisung bleibt für sie still."',
    '        }',
    '      ]',
    '    },',
    '{',
    '      "id": "raw-memory-leak",',
    '      "name": "GetMem oder New ohne Freigabe",',
    '      "description": "Eine lokale Variable erhält Speicher über GetMem, AllocMem, ReallocMem, GetMemory, New, StrAlloc oder StrNew, die Routine gibt ihn aber nie mit FreeMem, FreeMemory, Dispose, StrD' +
    'ispose oder ReallocMem(P, 0) frei, und der Zeiger verlässt die Routine nicht: weder zurückgegeben (Result, Exit) noch einer anderen Variablen oder einem Feld zugewiesen, nicht über seine Adresse (@P) ' +
    'weitergegeben, keiner Methode übergeben, die ihn behält (Add, Insert, Push …), nicht von einer anonymen Methode eingefangen und nicht in einer lokalen Routine benutzt. Zum Lesen oder Füllen weitergebe' +
    'n (Pruefsumme(P, N), Strom.ReadBuffer(P^, N)) ist erlaubt; eine Routine mit Free, Frei, Release, Dispose, Destroy oder Dealloc im Namen gilt als Freigabe. Eine Freigabe ohne try/finally meldet pair-wi' +
    'thout-finally. Konfidenz mittel. Schnellkorrektur: die folgenden Anweisungen des Blocks in try … finally mit der passenden Freigabe einschließen."',
    '    },',
    '{',
    '      "id": "local-object-not-freed",',
    '      "name": "Lokales Objekt nie freigegeben",',
    '      "description": "Eine lokale Variable (auch Inline-Variable) erhält T.Create(…) einer Klasse ohne Owner, die Routine gibt das Objekt aber nie frei, und es verlässt die Routine nicht: weder zurück' +
    'gegeben (Result, Exit) noch etwas anderem zugewiesen (Feld, andere Variable, Listenelement), nicht als Argument weitergegeben (außer an Routinen, die nur lesen: Assign, AddStrings, CopyFrom, LoadFromS' +
    'tream, SaveToStream, IndexOf, Contains, Equals, und an Routinen, die das Objekt laut Symbolindex nur leihen, auch in anderen Units, etwa eine Routine, die eine übergebene Liste nur füllt; ExtractStrin' +
    'gs ist als leihend bekannt), nicht mit raise ausgelöst, nicht mit as umgewandelt, nicht mit @, in einem Mengen- oder Array-Konstruktor oder mit with benutzt, kein Parent oder Owner gesetzt, nicht von ' +
    'einer anonymen Methode eingefangen und nicht in einer lokalen Routine benutzt. Free, Destroy, DisposeOf, Release, FreeAndNil und Routinen mit Free, Release, Destroy, Dispose oder Frei im Namen gelten ' +
    'als Freigabe; Show, Close, Start, Resume, Run und Execute als Übergabe (Formular mit caFree, Thread). Still bleiben Interface-Variablen, Records und dynamische Arrays (TPoint.Create, TArray<string>.Cr' +
    'eate), Threads, Komponenten mit Owner und unbekannte Klassen mit Argumenten (wie create-without-assignment); Routinen mit asm oder with bleiben still. Konfidenz hoch, wenn die Vorfahren der Klasse bis' +
    ' TObject bekannt sind, sonst mittel. Schnellkorrektur: die folgenden Anweisungen des Blocks in try … finally mit Free einschließen."',
    '    },',
    '{',
    '      "id": "created-result-not-freed",',
    '      "name": "Neues Objekt aus einer Funktion nie freigegeben",',
    '      "description": "Eine lokale Variable erhält das Ergebnis einer Funktion, die immer ein neues Objekt liefert, und die Routine gibt es weder frei noch weiter (gleiche Regeln wie local-object-not-f' +
    'reed). Eine Funktion derselben Datei zählt, wenn ihr Ergebnistyp eine Klasse ist (kein Record aus einer Klassenfunktion Create), jede Zuweisung an Result T.Create(…) ohne Owner ist, Result sonst nur ü' +
    'ber seine Mitglieder benutzt oder freigegeben wird (Aufräumen im except) und nie weitergeht, und jedes Exit(…) ebenfalls ein Objekt erzeugt; gleichnamige Überladungen müssen das alle erfüllen. Erkannt' +
    ' wird sie unqualifiziert, über Self oder über einen Typnamen aufgerufen; Methoden anderer Objekte kennt die Regel nur aus der Option factories. Konfidenz mittel. Schnellkorrektur: die folgenden Anweis' +
    'ungen des Blocks in try … finally mit Free einschließen.",',
    '      "options": [',
    '        {',
    '          "name": "factories",',
    '          "description": "Weitere Funktionen, die immer ein neues Objekt liefern, das dem Aufrufer gehört, als Name, Klasse.Name, Objekt.Name oder Unit.Name."',
    '        }',
    '      ]',
    '    },',
    '{',
    '      "id": "multiple-create-in-try",',
    '      "name": "Mehrere Objekte vor bzw. in einem gemeinsamen try … finally",',
    '      "description": "Zwei oder mehr lokale Variablen (auch Inline-Variablen) erhalten T.Create(…) einer Klasse ohne Owner (gleiche Erkennung wie local-object-not-freed), und ein gemeinsames try … fin' +
    'ally gibt sie frei (Free, Destroy, DisposeOf, FreeAndNil). Form 1: Die Zuweisungen stehen vor dem try. Scheitert ein späteres Create (oder eine Anweisung dazwischen), ist das frühere Objekt schon da, ' +
    'das try aber noch nicht betreten: Es leckt. Gemeldet am zweiten und jedem weiteren Create mit dem gefährdeten Objekt („Scheitert TFileStream.Create, wird mList nicht freigegeben.“). Still, wenn alle w' +
    'eiteren Konstruktoren nicht scheitern können und nichts dazwischen steht: Sammlungen auch mit Argumenten (TList<T>, TObjectList<T>, TStringList, TDictionary<K,V>, TObjectDictionary<K,V>, TStack<T>, TQ' +
    'ueue<T>, THashSet<T>, TThreadList<T> und ihre TObject-Fassungen) sowie ohne Argumente TObject, TMemoryStream, TBytesStream, TStringBuilder, TJSONObject, TJSONArray, TInterfaceList und TBits. Form 2: D' +
    'ie Zuweisungen stehen im try, und mindestens eine Variable ist vor dem try nicht auf nil gesetzt; scheitert ein Create, gibt das finally eine nicht gesetzte Variable frei. Gemeldet an ihrer ersten Fre' +
    'igabe. Still bei verschachtelten try … finally je Objekt, Interface-Variablen, Records, Komponenten mit Owner, Feldern und einem einzigen Objekt. Ein solches Leck zeigt sich nur, wenn der Konstruktor ' +
    'wirklich scheitert, also selten in Tests und Leckprüfung. Konfidenz hoch. Korrektur (sicher): alle beteiligten Variablen vor dem try auf nil setzen und die Create in den try-Block verschieben (Inline-' +
    'Variablen werden zu var X: T := nil); die Reihenfolge der Freigaben bleibt."',
    '    },',
    '{',
    '      "id": "anonymous-method-self-cycle",',
    '      "name": "Anonyme Methode hält ihren eigenen Rahmen fest",',
    '      "description": "Eine lokale Variable (auch Inline-Variable) erhält eine anonyme Methode der Routine, und eine anonyme Methode derselben Routine fängt diese Variable ein (auch die anonyme Methode' +
    ' selbst, bei Rekursion). Alle anonymen Methoden einer Routine teilen einen Rahmen, der die eingefangenen Variablen hält; über die Variable verweist der Rahmen dann auf sich selbst und wird nie freigeg' +
    'eben, samt allem, was er eingefangen hat. Still, wenn die Variable in der Routine auf nil gesetzt wird. Konfidenz hoch. Keine Schnellkorrektur: die Methodenreferenz in einer eigenen Routine bauen (der' +
    'en Rahmen hält die Variable nicht) oder die Variable vor dem Ende der Routine auf nil setzen."',
    '    },',
    '{',
    '      "id": "event-handler-not-unhooked",',
    '      "name": "Ereignis eines fremden Objekts nicht zurückgesetzt",',
    '      "description": "Eine Methode weist eine Methode der eigenen Klasse einem Ereignis OnXyz eines fremden Objekts zu (Fremd.OnChange := Handler oder Self.Handler), und weder Destroy, BeforeDestructi' +
    'on, Notification noch Release (Abmelden einer Klasse mit Klassenmethoden) der Klasse setzen dieses Ereignis zurück. Fremd heißt: Parameter der Methode oder Feld, das eine Methode der Klasse aus einem ' +
    'Parameter übernimmt (FFeld := AQuelle), das die Klasse nie selbst erzeugt und das nicht im published-Teil steht (Komponenten der Formulardatei gehören dem Formular). Lebt das fremde Objekt länger, ruf' +
    't es die Methode eines freigegebenen Objekts auf. Still bei eigenen Ereignissen (OnChange := …), Handlern, die keine Methoden der Klasse sind, und Anweisungen in with-Blöcken oder anonymen Methoden. K' +
    'onfidenz mittel. Schnellkorrektur bei Feldern: if Assigned(FFeld) then FFeld.OnXyz := nil; am Anfang des Destruktors der Datei einfügen."',
    '    },',
    '{',
    '      "id": "interface-object-mixed",',
    '      "name": "Objekt mit Referenzzählung als Objekt und als Interface benutzt",',
    '      "description": "Eine lokale Objektvariable einer Klasse mit Referenzzählung (Nachfahre von TInterfacedObject, keine Klasse der Kette deklariert _AddRef oder _Release selbst) wird als Interface w' +
    'eitergegeben und zusätzlich mit Free, FreeAndNil, Destroy oder DisposeOf freigegeben: Der letzte Interface-Verweis gibt das Objekt ein zweites Mal frei. Oder sie wird nur vorübergehend als Interface w' +
    'eitergegeben (X as IFoo oder IFoo(X) als Argument einer Routine; eine Methode eines anderen Objekts wie Liste.Add(X as IFoo) behält den Verweis meist und zählt wie eine Interface-Variable) und danach ' +
    'wieder über die Objektvariable benutzt: Fällt der vorübergehende Verweis weg, sinkt der Zähler auf 0, und das Objekt ist schon freigegeben. Als Interface weitergegeben heißt: einer Interface-Variablen' +
    ' der Routine oder Result einer Funktion mit Interface-Ergebnis zugewiesen, oder mit as bzw. einer Typumwandlung zu einem Interface gemacht. Still, wenn eine Interface-Variable das Objekt für die Routi' +
    'ne hält, und nachdem die Variable ein neues Objekt erhalten hat. Inline-Variablen und stille Umwandlungen an Interface-Parameter prüft die Regel nicht. Konfidenz mittel. Keine Schnellkorrektur: das Ob' +
    'jekt nur in einer Interface-Variablen halten."',
    '    },',
    '{',
    '      "id": "create-to-const-interface-param",',
    '      "name": "Neues Objekt direkt an einen const-Interface-Parameter",',
    '      "description": "T.Create(...) einer Klasse mit Referenzzählung (Nachfahre von TInterfacedObject, keine Klasse der Kette deklariert _AddRef oder _Release selbst) wird direkt als Argument an einen' +
    ' const-Parameter mit Interface-Typ übergeben. Bei const erhöht Delphi den Referenzzähler nicht: Der Zähler des neuen Objekts bleibt bei 0, niemand gibt es frei (ein Leck, oder eine Freigabe mitten im ' +
    'Aufruf, wenn die Routine das Interface weiterreicht und wieder loslässt). Die gerufene Routine wird über den Symbolindex aufgelöst, auch in anderen Units, und ihr Rumpf darf den Parameter nur lesen: H' +
    'ält sie das Interface in einem Feld oder einer Variablen oder gibt sie es weiter (Bind(...), Konstruktor), zählt die Referenz dort und nichts geht verloren. Bei Überladungen müssen alle Kandidaten, di' +
    'e so viele Argumente nehmen können, an dieser Stelle einen solchen Parameter haben. Still bei Parametern ohne const oder mit var bzw. out, bei (T.Create as IFoo), bei Klassen ohne Referenzzählung (Kom' +
    'ponenten, eigenes _AddRef) und wenn die Routine nicht sicher aufgelöst ist. Konfidenz mittel. Sichere Schnellkorrektur: eine Interface-Variable vor der Anweisung (var mFoo: IFoo := T.Create;) und das ' +
    'Argument durch sie ersetzt, angeboten für einen Aufruf oder eine Zuweisung als eigene Anweisung in einem begin-end-Block; das Objekt lebt dann bis zum Ende des Blocks."',
    '    },',
    '{',
    '      "id": "create-result-discarded",',
    '      "name": "Zugriff auf ein neues Objekt, das nirgends gespeichert wird",',
    '      "description": "T.Create(...).Name (Zugriff auf Methode, Eigenschaft oder Feld) einer Klasse ohne Owner: Das Objekt wird nur für diesen einen Zugriff angelegt und nirgends gespeichert, also nie ' +
    'freigegeben. Bei einer Klasse mit Referenzzählung (Nachfahre von TInterfacedObject) hängt es an keiner Interface-Referenz, der Zähler bleibt bei 0, und der Zugriff läuft über die Klasse, nicht über ei' +
    'n Interface. Gemeldet wird nur, wenn der Zugriff das Objekt sicher nicht selbst zurückgibt: eine Prozedur oder ein Mitglied mit Werttyp (string, Zahl, Boolean, Record, Aufzählung), aufgelöst über den ' +
    'Symbolindex. Still, wenn das Mitglied eine Klasse oder ein Interface liefert (Builder- und fluente Aufrufe wie TStringBuilder.Create.Append(...) liefern oft Self), wenn es überladen ist oder nicht gef' +
    'unden wird, bei Free, Destroy, DisposeOf und Release, bei Komponenten mit Owner, Threads, Records und Klassen, deren Vorfahren nicht bis TObject bekannt sind. Abgegrenzt von create-without-assignment ' +
    '(T.Create als eigene Anweisung) und create-to-const-interface-param (das Objekt ist Argument eines const-Interface-Parameters): Hier endet die Anweisung mit dem Zugriff, das Objekt ist der Empfänger. ' +
    'Konfidenz mittel. Sichere Schnellkorrektur bei einer Klasse mit Referenzzählung: (T.Create as IX).Name, wenn die Klasse genau ein Interface hat, das den Namen deklariert; sonst keine Schnellkorrektur,' +
    ' denn eine lokale Variable mit try ... finally ändert den Ablauf."',
    '    },',
    '{',
    '      "id": "interface-cycle-without-weak",',
    '      "name": "Interfaces halten sich gegenseitig ohne [weak]",',
    '      "description": "Zwei Klassen der Datei halten sich über Interface-Felder gegenseitig fest: Ein Feld der Klasse X zeigt auf ein Interface, das die Klasse Y implementiert (direkt, als TList<IFoo>,' +
    ' IList<IFoo>, TArray<IFoo> oder array of IFoo), und ein Feld von Y auf ein Interface von X. Innerhalb einer Klasse (Baum mit Rückverweis) muss eine Seite eine Liste und die andere ein einzelnes Feld s' +
    'ein; einzelne Felder derselben Klasse allein (verkettete Liste) bleiben still. Keines der Felder darf [weak] oder [unsafe] sein. Dann wird keines der Objekte freigegeben, weil jedes den Zähler des and' +
    'eren über 0 hält. Gemeldet an beiden Feldern. Experimentell: nur im Profil strict oder wenn in rules eingeschaltet. Klassen anderer Units bleiben außen vor. Konfidenz mittel. Schnellkorrektur: [weak] ' +
    'am einzelnen Feld, wenn die andere Seite eine Liste ist (Rückverweis des Kinds)."',
    '    },',
    '{',
    '      "id": "stringlist-objects-leak",',
    '      "name": "Objekte in einer TStringList ohne Besitz",',
    '      "description": "AddObject oder InsertObject legt ein neu erzeugtes Objekt (T.Create(…) direkt oder eine so erzeugte lokale Variable, die sonst nur gelesen wird) in eine TStringList (oder THashed' +
    'StringList), die die Unit ohne OwnsObjects erzeugt, oder in die Items eines Felds vom Typ TListBox, TComboBox, TCheckListBox, TComboBoxEx oder TColorListBox; niemand gibt diese Objekte frei. Besitzend' +
    ' ist eine Liste mit TStringList.Create(True) oder OwnsObjects := True. Still, wenn eine Routine der Unit Liste.Objects[…] liest und etwas freigibt, wenn die Liste weitergegeben wird (ObjekteFreigeben(' +
    'Liste), anderswo zugewiesen), wenn das Objekt einen Owner hat (Self, Owner, AOwner, Application oder ein Nachfahr von TComponent mit Argument) und bei Listen, die nicht in der Unit erzeugt werden. Kon' +
    'fidenz mittel. Schnellkorrektur: TStringList.Create(True) (auch statt Create(False)), bei anderen Konstruktoren OwnsObjects := True nach der Erzeugung; für Items von Steuerelementen keine."',
    '    },',
    '{',
    '      "id": "container-items-not-freed",',
    '      "name": "Objekte in einer Sammlung ohne Besitz",',
    '      "description": "Add, Insert, AddOrSetValue, Enqueue oder Push legt ein neu erzeugtes Objekt (T.Create(…) direkt oder eine so erzeugte lokale Variable, die sonst nur gelesen wird) in eine TList<T' +
    '>, TQueue<T>, TStack<T> oder TDictionary<K,V> (Werte), die die Unit erzeugt, oder in eine TObjectList<T>, TObjectQueue<T>, TObjectStack<T> mit Create(False) bzw. ein TObjectDictionary<K,V> ohne doOwns' +
    'Values, wenn T laut Index eine Klasse ist; niemand gibt diese Objekte frei, wenn die Sammlung zerstört wird. Gegenstück zu stringlist-objects-leak (nur TStringList.AddObject) und zu owned-item-freed (' +
    'doppelte Freigabe in besitzenden Sammlungen). Still bleiben Fälle, in denen eine Routine ein Element liest (Items, Values, Indexer, for-in, Pop, Dequeue, Extract, First, Last, Peek, ToArray, TryGetVal' +
    'ue, Remove, Delete) und etwas freigibt, Elemente oder die Sammlung weitergegeben werden (Argument, Zuweisung, @), die Besitzart erst zur Laufzeit feststeht (Variable als Argument von Create, OwnsObjec' +
    'ts zugewiesen), die Sammlung nicht in der Unit erzeugt wird, T ein Record, Interface oder unbekannter Typ ist und das Objekt einen Owner hat (Self, Owner, AOwner, Application oder eine TComponent-Able' +
    'itung mit Argument). Freigaben in anderen Units sieht die Regel nicht: solche Felder ausnehmen oder die Regel dafür abschalten. Mittlere Konfidenz. Korrektur (Variante A): Typ der Variablen und Create' +
    ' wechseln auf TObjectList<T>, TObjectQueue<T>, TObjectStack<T> bzw. TObjectDictionary<K,V> mit [doOwnsValues], aus Create(False) wird Create(True); nur bei einer Erzeugung, einer Variablen je Deklarat' +
    'ion, Create ohne Argumente und wenn die Unit nie Extract, ExtractPair, Remove oder Delete auf der Sammlung aufruft (eine besitzende Sammlung würde diese Elemente freigeben)."',
    '    },',
    '{',
    '      "id": "destructor-not-nil-safe",',
    '      "name": "Destruktor benutzt Felder, die nil sein können",',
    '      "description": "Wirft ein Konstruktor, ruft Delphi sofort den Destruktor auf, obwohl noch nicht alle Felder angelegt sind. Gemeldet wird ein Zugriff im Destruktor (oder in einer privaten Methode' +
    ', die nur der Destruktor aufruft) auf ein Feld wie FZeilen.Clear, FDatei.Position oder FZeilen[0], wenn ein Konstruktor der Klasse das Feld (TKlasse.Create) erst nach einem Aufruf anlegt, der werfen k' +
    'ann, oder nur auf manchen Wegen. Die Zugriffsverletzung verdeckt dann die eigentliche Exception. Free, FreeAndNil, DisposeOf und Zugriffe nach Assigned(FFeld) bzw. FFeld <> nil sind nil-sicher; Before' +
    'Destruction läuft auf diesem Weg nicht. Konstruktoren von RTL-Klassen, die höchstens EOutOfMemory werfen (TStringList.Create, TObjectList<T>.Create(True)), inherited Create und Supports zählen nicht a' +
    'ls werfend. Konfidenz hoch. Schnellkorrektur: if Assigned(FFeld) then vor die Anweisung setzen. Mit onlyAfterRaisingCode aus zählt jedes im Konstruktor angelegte Feld.",',
    '      "options": [',
    '        {',
    '          "name": "onlyAfterRaisingCode",',
    '          "description": "Nur melden, wenn der Konstruktor vor dem Anlegen des Felds etwas aufruft, das eine Exception werfen kann."',
    '        }',
    '      ]',
    '    },',
    '{',
    '      "id": "handle-leak",',
    '      "name": "Windows-Handle wird nicht geschlossen",',
    '      "description": "Ein Windows-Handle in einer lokalen Variablen wird auf einem Weg zum Ende der Routine nicht mit dem passenden Gegenstück geschlossen: CreateFile, CreateEvent, CreateMutex, OpenPr' +
    'ocess, CreateProcess (hProcess, hThread) und CreateToolhelp32Snapshot mit CloseHandle, FindFirstFile mit FindClose, RegOpenKeyEx/RegCreateKeyEx mit RegCloseKey, LoadLibrary mit FreeLibrary, GetDC mit ' +
    'ReleaseDC, CreatePen/CreateBrush/CreateFont/CreateBitmap mit DeleteObject, CreateCompatibleDC mit DeleteDC und weitere. Zurückgeben, Speichern in einem Feld oder einer globalen Variablen, Übergabe an ' +
    'eine unbekannte Routine, Speichern in einem Array ([H] in einem Ausdruck) und Verwenden in einer anonymen Methode gelten als Weitergabe. Zweige, in denen eine if-Prüfung sagt, dass das Öffnen misslang' +
    ' (H = 0, H = INVALID_HANDLE_VALUE, RegOpenKeyEx(...) <> ERROR_SUCCESS), und Ausnahmewege (siehe pair-without-finally) zählen nicht. Das gilt auch, wenn ein Merker das Ergebnis trägt, samt zweitem Vers' +
    'uch nur bei Misserfolg (Ok := OpenThreadToken(…); if not Ok then Ok := OpenProcessToken(…); if Ok then CloseHandle(…)), und wenn sich eine frühere, seither unveränderte Bedingung wiederholt (if IsNT t' +
    'hen öffnen; … if IsNT then schließen). Die Option pairs ergänzt eigene Paare. Konfidenz mittel. Schnellkorrektur, wenn das Handle nie geschlossen wird: die Anweisungen nach dem Öffnen in try … finally' +
    ' mit dem Schließen einschließen bzw. das Schließen anhängen, wenn das Öffnen die letzte Anweisung ist.",',
    '      "options": [',
    '        {',
    '          "name": "pairs",',
    '          "description": "Zusätzliche Paare aus Öffnen und Schließen als \"Oeffnen>Schliessen\" oder {\"open\": …, \"close\": …}; die Öffnen-Funktion liefert das Handle, die Schließen-Prozedur bekommt' +
    ' es als einziges Argument."',
    '        }',
    '      ]',
    '    },',
    '{',
    '      "id": "component-interface-dangling",',
    '      "name": "Komponente als Interface gespeichert und freigegeben",',
    '      "description": "Ein Nachfahr von TComponent (Formular, Frame, Datenmodul, eigene Komponente) implementiert ein Interface, aber TComponent zählt keine Referenzen. Gemeldet wird das Speichern des ' +
    'Objekts als Interface in einem Feld, einer globalen Variablen oder einer Liste (FAnsicht as IBeobachter an Bus.Anmelden, FListe.Add, Register, Subscribe …, Zuweisung an ein Feld oder eine globale Vari' +
    'able, Add in TList<IFoo>/TInterfaceList), wenn dieselbe Unit das Objekt freigibt (Free, Release, DisposeOf, FreeAndNil) und es nirgends abmeldet: FreeNotification auf dem Objekt, ein anderer Aufruf am' +
    ' selben Empfänger mit dem Objekt als Argument (Abmelden, Remove, Unsubscribe …), Clear oder eine weitere Zuweisung an dasselbe Feld. Nach der Freigabe zeigt das gespeicherte Interface ins Leere. Still' +
    ' bei Klassen mit eigenem _Release und wenn die Kette der Vorfahren an einer unbekannten Klasse endet. Ebenso gemeldet, ohne Schnellkorrektur: Nachfahren von TInterfacedObject, die so gespeichert und z' +
    'usätzlich mit Free freigegeben werden; das gespeicherte Interface hält dann ein freigegebenes Objekt, und eine Abmeldung davor gäbe es schon frei. Konfidenz mittel. Schnellkorrektur: Abmeldung vor der' +
    ' ersten Freigabe einfügen (Empfänger.Abmelden(…), wenn der Typ des Empfängers das Gegenstück hat, bzw. Feld := nil).",',
    '      "options": [',
    '        {',
    '          "name": "componentClasses",',
    '          "description": "Basisklassen ohne Referenzzählung; mit TComponent zählen auch die bekannten VCL- und FMX-Klassen (TForm, TFrame, TDataModule …)."',
    '        }',
    '      ]',
    '    }');

implementation

end.
