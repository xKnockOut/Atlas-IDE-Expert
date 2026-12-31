/// <summary>Regeln des Teils Migration aus regelkatalog.de.json für den eingebetteten Regelkatalog.</summary>
/// <remarks>
/// Erzeugt von Tools/Update-RuleCatalog.ps1 aus Katalog\regelkatalog.de.json.
/// Nicht von Hand ändern.
/// </remarks>
unit Rules.Internals.Catalog.Data.De.Migration;

interface

const
  /// <summary>JSON-Zeilen der Regeln des Teils Migration, Regeln durch Komma getrennt.</summary>
  cCatalogLinesDeMigration: array[0..39] of string = (
    '{',
    '      "id": "obsolete-version-branch",',
    '      "name": "Veralteter Versionszweig",',
    '      "description": "Ein bedingter Zweig, dessen Bedingung für alle unterstützten Delphi-Versionen denselben Wert hat: {$IF CompilerVersion < 20} ist nie wahr, {$IFDEF UNICODE} immer, {$IFDEF VER150}' +
    ' nie. Unterstützt ist alles ab versions.minimum in atlas.json („12“, „10.4“, „XE7“, „2009“ oder wie in der Registry „23.0“ für Delphi 12), sonst ab minDelphiVersion, sonst ab Delphi 12. Die Regel spie' +
    'lt jeden Zweig durch alle Compilerversionen ab dieser und durch eine ferne künftige durch; {$IF CompilerVersion < 40} gilt also nicht als immer wahr, nur weil Atlas keine neuere Version kennt. Symbole' +
    ', die vom Compiler abhängen (VER…, UNICODE, CONDITIONALEXPRESSIONS), wertet sie je Version aus; jedes andere Symbol (MSWINDOWS, DEBUG, eigene) kann jedes Projekt anders setzen und wird mit beiden Wert' +
    'en durchgespielt: {$IF (CompilerVersion < 20) or Defined(MYLIB)} bleibt stehen, {$IF (CompilerVersion < 20) and Defined(MYLIB)} ist nie wahr. Was der Auswerter nicht kennt (Konstanten des Codes, Decla' +
    'red, {$IFOPT}), lässt den Zweig in Ruhe, ebenso Zweige mit mehr als vier unbekannten Symbolen. Ein Zweig in einem anderen veralteten Zweig wird nicht einzeln gemeldet. Nur ein Hinweis: Der Zweig übers' +
    'etzt weiter, er ist nur Ballast, sobald die alten Versionen entfallen. Schnellkorrektur: löst den Zweig auf; die Direktiven und der nie gewählte Teil verschwinden, der gewählte Teil bleibt ohne Direkt' +
    'ive stehen (eine Direktive allein in ihrer Zeile nimmt die Zeile mit), verschachtelte veraltete Zweige werden mit aufgelöst. Das ganze Projekt auf einmal, mit Vorschau je Datei und einem Rückgängig-Sc' +
    'hritt je Datei, ist der Befehl „Veraltete Versionszweige auflösen“ (Einstellung build.obsoleteBranches)."',
    '    },',
    '{',
    '      "id": "pointer-integer-cast",',
    '      "name": "Zeiger in einer 32-Bit-Zahl",',
    '      "description": "Umstellung auf Win64 (#112): Integer(P), Cardinal(Obj), LongInt(@X), DWORD(Pointer(X)) und andere Umwandlungen in einen 32-Bit-Ganzzahltyp mit einem Zeiger, einem Objekt, einer K' +
    'lassenreferenz oder einem Interface als Argument. Unter Win64 sind Zeiger 8 Byte groß, die oberen 32 Bit gehen verloren. Auch umgekehrt: TKunde(I) bzw. IKunde(I) mit I: Integer heißt, I hat einen Zeig' +
    'er in 32 Bit gehalten. Pointer(I) bleibt still (Zahlen in Zeigerlisten sind gewollt und verlustfrei). Gemeldet wird nur bei sicher bekanntem Typ, dessen Deklaration immer mit der Umwandlung übersetzt ' +
    'wird; still in inaktiven Zweigen, in Zweigen nach Plattform ({$IFDEF CPUX86}, {$IFDEF WIN32}, {$IF SizeOf(Pointer) = 4} samt {$ELSE}) und vor Delphi XE2. Korrektur: NativeInt bzw. NativeUInt statt des' +
    ' 32-Bit-Typs."',
    '    },',
    '{',
    '      "id": "handle-as-integer",',
    '      "name": "Handle oder Nachrichtenparameter in einer 32-Bit-Zahl",',
    '      "description": "Umstellung auf Win64 (#112): Parameter wParam bzw. lParam (auch AWParam, ALParam) mit Longint, Integer, Cardinal oder DWORD und das Ergebnis einer solchen Routine (Fensterprozedu' +
    'r): Unter Win64 sind WPARAM, LPARAM und LRESULT 64 Bit breit. Außerdem die Zuweisung eines Handles (THandle, HWND, HDC, HMODULE …), WPARAM, LPARAM, LRESULT oder *_PTR an eine Variable mit 32-Bit-Ganzz' +
    'ahltyp; der Typ stammt aus der Deklaration der Quelle und gilt daher auch ohne Windows-Quelltexte. NativeInt nach Integer meldet narrowing-assignment. Still in inaktiven Zweigen, in Zweigen nach Platt' +
    'form und vor Delphi XE2. Korrekturen: WPARAM, LPARAM bzw. LRESULT als Typ; bei einer lokalen Variablen, die allein deklariert ist, den Typ der Quelle übernehmen."',
    '    },',
    '{',
    '      "id": "window-long-ptr",',
    '      "name": "…LongPtr statt …Long für Zeiger und Handles",',
    '      "description": "Umstellung auf Win64 (#112): SetWindowLong, GetWindowLong, SetClassLong und GetClassLong (auch mit A bzw. W) mit einem Index, der einen Zeiger oder ein Handle liest bzw. schreibt' +
    ': GWL_WNDPROC, GWL_USERDATA, GWL_HINSTANCE, GWL_HWNDPARENT, DWL_MSGRESULT, DWL_DLGPROC, DWL_USER und die GCL_-Indizes für Symbole, Mauszeiger, Hintergrund, Modul, Menüname und Fensterprozedur. Unter W' +
    'in64 lesen und schreiben diese Funktionen nur 32 Bit. Indizes mit 32-Bit-Werten (GWL_STYLE, GWL_EXSTYLE, GWL_ID) meldet die Regel nicht. Still in inaktiven Zweigen, in Zweigen nach Plattform und vor D' +
    'elphi XE2. Korrektur: …LongPtr mit dem GWLP_-, DWLP_- bzw. GCLP_-Index; eine 32-Bit-Umwandlung des neuen Werts wird LONG_PTR."',
    '    },',
    '{',
    '      "id": "asm-without-win64",',
    '      "name": "Assembler ohne Win64-Variante",',
    '      "description": "Umstellung auf Win64 (#112): asm-Block außerhalb eines Zweigs nach Plattform ({$IFDEF CPUX86}, {$IFNDEF CPUX64}, {$IFNDEF PUREPASCAL} …). dcc64 übersetzt weder x86-Assembler noch' +
    ' asm innerhalb von begin … end (E1025). Routinen, deren asm 64-Bit-Register (rax, r8 …) verwendet, sind schon Win64-Code und werden nicht gemeldet. Dateien für Free Pascal ({$MODE …}, {$ASMMODE …}) un' +
    'd Delphi-Versionen vor XE2 bleiben still. Keine Korrektur: Die Pascal-Variante entsteht von Hand."',
    '    },',
    '{',
    '      "id": "char-count-as-bytes",',
    '      "name": "Zeichenzahl als Byteanzahl",',
    '      "description": "Umstellung auf Unicode (#117): Length(S) bzw. StrLen(P) als Byteanzahl von Move, FillChar, CopyMemory, MoveMemory, ZeroMemory, FillMemory, CompareMem, BlockRead, BlockWrite, Read' +
    'File, WriteFile oder der Stream-Methoden Read, ReadBuffer, Write und WriteBuffer mit einem Puffer aus demselben String (S[1], @S[1], PChar(S), Pointer(S)^) sowie GetMem bzw. ReallocMem eines PChar mit' +
    ' Length(S) (+ 1). Seit Delphi 2009 hat ein Char 2 Byte: Es wird nur die Hälfte der Zeichen kopiert bzw. die Hälfte des Speichers angelegt. S ist sicher string, UnicodeString oder WideString, P sicher ' +
    'PChar bzw. PWideChar; Length(S) darf mit + bzw. - um eine Zahl verschoben sein. Still in inaktiven Zweigen, mit {$H-} und vor Delphi 2009. Korrektur: mit SizeOf(Char) malnehmen; nicht sicher, weil ein' +
    ' Zielpuffer aus AnsiChar dann überläuft und stattdessen eine Umwandlung braucht."',
    '    },',
    '{',
    '      "id": "ansi-api-call",',
    '      "name": "Ansi-Funktion mit umgewandeltem string",',
    '      "description": "Umstellung auf Unicode (#117): Aufruf einer …A-Funktion (MessageBoxA, CreateFileA …) mit PAnsiChar(AnsiString(S)) und S sicher string: Zeichen außerhalb der ANSI-Codepage gehen v' +
    'erloren. Die Funktion ohne A nimmt den string unverändert. Mischungen von AnsiString und string (string-conversion, W1057/W1058) und PChar auf AnsiString (suspicious-string-pointer-cast, W1044) sind e' +
    'igene Regeln. Still in inaktiven Zweigen, mit {$H-} und vor Delphi 2009. Korrektur: Funktion ohne A mit PChar(S); angeboten, wenn die Funktion nicht aufgelöst ist oder aus einer Winapi-Unit stammt und' +
    ' kein anderes Argument sicher ein Ansi-Typ ist."',
    '    },',
    '{',
    '      "id": "codepage-char-constant",',
    '      "name": "Zeichenkonstante hängt von der Codepage ab",',
    '      "description": "Umstellung auf Unicode (#4192): Zeichenkonstanten über 127 mit zwei Hexziffern (#$E4) oder dezimal (#228). Ohne {$HIGHCHARUNICODE ON} liest dcc sie als AnsiChar und wandelt sie ü' +
    'ber die ANSI-Codepage des übersetzenden Rechners in ein WideChar um: unter Codepage 1252 ist #$E4 ein ä, unter 936 oder 1251 ein anderes Zeichen oder dasselbe für mehrere Konstanten (W1063, doppelte c' +
    'ase-Marken E2030). Mit vier Hexziffern (#$00E4) ist die Konstante ein WideChar, überall gleich. Auch gemeldet bei UTF8String, das dcc über die Codepage füllt. Still in Strings, Kommentaren und inaktiv' +
    'en Zweigen, mit {$HIGHCHARUNICODE ON} in der Datei, vor Delphi 2009, an Bereichsgrenzen (#$80..#$FF), in Ord(…), Byte(…) und anderen Ganzzahlumwandlungen und wo ein AnsiChar gemeint ist: in Mengen (C ' +
    'in [#$E4], CharInSet, eine untypisierte Konstante Name = […], […] für ein Ziel mit Mengentyp, auch über Aliase, Include und Exclude) und Indizes, in AnsiChar(…), AnsiString(…) und RawByteString(…), in' +
    ' einer Anweisung oder Deklaration, die AnsiChar, AnsiString, RawByteString, ShortString, PAnsiChar oder TSysCharSet nennt, und wo Ziel der Zuweisung, case-Selektor oder Vergleichspartner sicher einen ' +
    'Ansi-Typ hat, auch als Element (S[i] eines AnsiString, P[i] eines PAnsiChar, ein Array aus AnsiChar). Korrektur: die vierstellige Form mit dem Zeichen der Codepage 1252 (#$E4 zu #$00E4, #$80 zu #$20AC' +
    '); sicher nur, wenn Ziel, Selektor oder Vergleichspartner sicher string, Char oder WideChar ist, sonst und immer beim Argument eines Aufrufs Konfidenz mittel. Ein {$HIGHCHARUNICODE ON} in einer Includ' +
    'e-Datei sieht die Regel nicht."',
    '    }');

implementation

end.
