/// <summary>Regel windows-hook-unsafe: Hook- und Fensterprozeduren ohne Exception-Grenze, ohne Weiterleitung oder
/// ohne Abbau.</summary>
/// <remarks>
/// Prüfregel windows-hook-unsafe (#4011, eigene Registrierung über RegisterWindowsHookRules). Eingesetzte Prozeduren:
///   - Hook-Prozeduren, deren Adresse an SetWindowsHookEx(A|W) geht,
///   - Fensterprozeduren aus SetWindowLong(Ptr)(A|W)(Fenster, GWL(P)_WNDPROC, …), auch über MakeObjectInstance und
///     eine Variable mit dessen Ergebnis (FInstance := MakeObjectInstance(SubProc)),
///   - Methoden, die einer WindowProc eines fremden Steuerelements zugewiesen werden (FEdit.WindowProc := …);
///     WindowProc := … am eigenen Objekt und überschriebene WndProc-Methoden bleiben still.
/// Befunde:
///   1. ohne Grenze: Die Hook- bzw. rohe Fensterprozedur kann werfen (Bewertung wie ota-entry-without-guard, Unit
///      OpenTools.ThrowRisk) außerhalb eines try … except, das alles fängt, und außerhalb einer Schutzroutine aus
///      "guards". Strenger als dort zählen Aufrufe auch, wenn der Rumpf nur aus Zuweisungen besteht (Result :=
///      GHook.Handle(…)); steht die Methode in der Unit, darf die Grenze in ihr liegen. Gängige Routinen der
///      Windows-API (GetKeyState, PostMessage) melden Fehler über ihren Rückgabewert und zählen nicht. Nicht bei
///      WindowProc: Die VCL fängt Ausnahmen daraus in TWinControl.MainWndProc.
///      Korrektur: Rumpf an die erste Schutzroutine übergeben bzw. in try … except mit Meldung legen.
///   2. Kette unterbrochen: Die Prozedur ruft auf keinem Weg weiter (Hook: CallNextHookEx; Fenster: die gemerkte
///      alte Prozedur, CallWindowProc, DefWindowProc, DefaultHandler, Dispatch, inherited oder die Weitergabe des
///      var-Nachrichtenparameters an eine andere Routine). Routinen und Methoden der Unit, an die sie übergibt,
///      zählen mit (bis vier Ebenen tief); geht der Aufruf mit allen Nachrichtenwerten (nCode, wParam, lParam) aus
///      der Unit hinaus, bleibt die Regel still. Gezielt verschluckte Nachrichten (Exit(1) in einem Zweig) bleiben
///      still, solange ein anderer Weg weiterleitet.
///   3. nicht gelöst: Das Handle aus SetWindowsHookEx landet in einem Feld oder einer Unit-Variablen und wird beim
///      Abbau nicht mit UnhookWindowsHookEx gelöst; ebenso eine Fensterprozedur, die beim Abbau nicht auf die
///      gemerkte zurückgesetzt wird. Abbau sind Destroy, BeforeDestruction, finalization, finally-Blöcke und Routinen
///      aus der Option "teardown", samt der Routinen der Unit, die sie (bis vier Ebenen tief) aufrufen. Still bleibt,
///      was dieselbe Routine wieder löst (try … finally UnhookWindowsHookEx), Handles und Steuerelemente in lokalen
///      Variablen. In Programmen und Bibliotheken (.dpr) zählt der Hauptblock mit zum Abbau: Er reicht bis zum Ende.
///      Hängt eine Klasse ihre eigene Methode in WindowProc eines Steuerelements, das ihr gehört (published-Feld
///      eines Formulars oder seines Basisformulars, mit Create(Self) angelegt), bleibt die Regel ebenfalls still: Es
///      stirbt mit der Klasse.
///      Zurückgesetzt ist nur, was die Variable mit der alten Prozedur genau dieses Fensters bekommt; lässt sie sich
///      in der einsetzenden Routine nicht zuordnen, genügt jede gemerkte alte Prozedur.
/// Von der IDE sprechen die Meldungen nur in Packages und ohne bekanntes Projekt, vom Entladen auch in Bibliotheken.
/// </remarks>
unit Rules.Internals.Builtin.OpenTools.WindowsHook;

interface

uses
  Rules.Contract,
  Rules.Internals.Registry;

type
  TWindowsHookUnsafeRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

/// <summary>Trägt TWindowsHookUnsafeRule in ARegistry ein.</summary>
procedure RegisterWindowsHookRules(const ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.Ancestry,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Severity.Contract,
  Atlas.Common.Projects.Contract.Group,
  Rules.Internals.Derived,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Concurrency.Syntax,
  Rules.Internals.Builtin.Flow.Shared,
  Rules.Internals.Builtin.Unused.Shared,
  Rules.Internals.Builtin.OpenTools.ThrowRisk;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen.</summary>
  TWindowsHookText = (Title, KindHook, KindWindow, EscapesCall, EscapesRaise, EscapesAs, ChainHook, ChainWindow,
    NotUnhooked, NotRestored, HostIde, HostProgram, HooksOfIde, HooksOfProgram, HookUnloaded, HookAlive,
    WindowUnloaded, WindowAlive);

  /// <summary>Art der eingesetzten Prozedur.</summary>
  TWindowsHookKind = (Hook, RawWindow, VclWindow);

const
  cTexts: array[TWindowsHookText] of TAtlasText = (
    (De: 'Hook- oder Fensterprozedur ohne Grenze, Weiterleitung oder Abbau';
     En: 'Hook or window procedure without boundary, forwarding or teardown'),
    (De: 'Hook-Prozedur'; En: 'Hook procedure'),
    (De: 'Fensterprozedur'; En: 'Window procedure'),
    (De: '%0:s „%1:s“ (%2:s) ruft „%3:s“ außerhalb einer Exception-Grenze; eine Ausnahme läuft durch Windows ' +
      'zurück und kann %4:s beenden.';
     En: '%0:s "%1:s" (%2:s) calls "%3:s" outside an exception boundary; an exception runs back through Windows ' +
      'and can terminate %4:s.'),
    (De: '%0:s „%1:s“ (%2:s) löst außerhalb einer Exception-Grenze eine Ausnahme aus (raise); sie läuft durch ' +
      'Windows zurück und kann %3:s beenden.';
     En: '%0:s "%1:s" (%2:s) raises an exception outside an exception boundary; it runs back through Windows and ' +
      'can terminate %3:s.'),
    (De: '%0:s „%1:s“ (%2:s) wandelt außerhalb einer Exception-Grenze mit as um; eine fehlschlagende Umwandlung ' +
      'läuft durch Windows zurück und kann %3:s beenden.';
     En: '%0:s "%1:s" (%2:s) casts with as outside an exception boundary; a failing cast runs back through ' +
      'Windows and can terminate %3:s.'),
    (De: 'Hook-Prozedur „%0:s“ ruft CallNextHookEx auf keinem Weg; %1:s bekommen die Nachricht nicht.';
     En: 'Hook procedure "%0:s" calls CallNextHookEx on no path; %1:s do not get the message.'),
    (De: 'Fensterprozedur „%s“ gibt die Nachricht auf keinem Weg weiter (alte Fensterprozedur, CallWindowProc, ' +
      'DefWindowProc oder inherited); das Fenster und andere Erweiterungen bekommen sie nicht.';
     En: 'Window procedure "%s" passes the message on on no path (old window procedure, CallWindowProc, ' +
      'DefWindowProc or inherited); the window and other extensions do not get it.'),
    (De: 'Hook „%0:s“ aus SetWindowsHookEx wird beim Abbau von %1:s (Destruktor, BeforeDestruction, finalization) ' +
      'nicht mit UnhookWindowsHookEx gelöst; %2:s.';
     En: 'Hook "%0:s" from SetWindowsHookEx is not released with UnhookWindowsHookEx on teardown of %1:s ' +
      '(destructor, BeforeDestruction, finalization); %2:s.'),
    (De: 'Fensterprozedur von „%0:s“ wird beim Abbau von %1:s (Destruktor, BeforeDestruction, finalization) nicht ' +
      'zurückgesetzt; %2:s.';
     En: 'The window procedure of "%0:s" is not restored on teardown of %1:s (destructor, BeforeDestruction, ' +
      'finalization); %2:s.'),
    (De: 'die IDE'; En: 'the IDE'),
    (De: 'das Programm'; En: 'the program'),
    (De: 'andere Hooks der IDE'; En: 'other hooks of the IDE'),
    (De: 'andere Hooks'; En: 'other hooks'),
    (De: 'nach dem Entladen springt Windows in freigegebenen Speicher';
     En: 'after unloading, Windows jumps into freed memory'),
    (De: 'der Hook ruft seine Prozedur weiter, auch wenn ihre Objekte schon freigegeben sind';
     En: 'the hook keeps calling its procedure even after its objects are freed'),
    (De: 'nach dem Entladen ruft Windows freigegebenen Code'; En: 'after unloading, Windows calls freed code'),
    (De: 'das Fenster ruft sie weiter, auch wenn ihr Objekt schon freigegeben ist';
     En: 'the window keeps calling it even after its object is freed'));

{$SCOPEDENUMS OFF}

const
  cHookInstalls: array[0..2] of string = ('SetWindowsHookEx', 'SetWindowsHookExA', 'SetWindowsHookExW');
  cUnhook = 'UnhookWindowsHookEx';
  cWindowLongs: array[0..11] of string = ('SetWindowLong', 'SetWindowLongA', 'SetWindowLongW', 'SetWindowLongPtr',
    'SetWindowLongPtrA', 'SetWindowLongPtrW', 'GetWindowLong', 'GetWindowLongA', 'GetWindowLongW',
    'GetWindowLongPtr', 'GetWindowLongPtrA', 'GetWindowLongPtrW');
  cWndProcIndexes: array[0..1] of string = ('GWL_WNDPROC', 'GWLP_WNDPROC');
  cWindowProc = 'WindowProc';
  /// <summary>Aufrufe, die eine Fensternachricht weitergeben.</summary>
  cWindowForwards: array[0..7] of string = ('CallWindowProc', 'CallWindowProcA', 'CallWindowProcW', 'DefWindowProc',
    'DefWindowProcA', 'DefWindowProcW', 'DefaultHandler', 'Dispatch');
  cNextHook = 'CallNextHookEx';
  cObjectInstance = 'MakeObjectInstance';
  /// <summary>Senden an ein anderes Fenster oder einen Thread: keine Weitergabe in der Kette.</summary>
  cSenders: array[0..14] of string = ('SendMessage', 'SendMessageA', 'SendMessageW', 'SendMessageTimeout',
    'SendMessageTimeoutA', 'SendMessageTimeoutW', 'SendNotifyMessage', 'SendNotifyMessageA', 'SendNotifyMessageW',
    'PostMessage', 'PostMessageA', 'PostMessageW', 'PostThreadMessage', 'PostThreadMessageA',
    'PostThreadMessageW');
  /// <summary>Routinen der Windows-API, die nicht werfen: Sie melden Fehler über ihren Rückgabewert und rufen keine
  /// Fensterprozedur im selben Thread auf (darum fehlen SendMessage, SendNotifyMessage und GetWindowText).</summary>
  cSafeCalls: array[0..69] of string = (cNextHook, cUnhook, 'CallWindowProc', 'CallWindowProcA', 'CallWindowProcW',
    'DefWindowProc', 'DefWindowProcA', 'DefWindowProcW', 'PostMessage', 'PostMessageA', 'PostMessageW',
    'PostThreadMessage', 'PostThreadMessageA', 'PostThreadMessageW', 'GetKeyState', 'GetAsyncKeyState',
    'GetKeyboardState', 'GetWindowRect', 'GetClientRect', 'GetClassName', 'GetClassNameA', 'GetClassNameW',
    'GetCursorPos', 'GetMessagePos', 'GetMessageTime', 'WindowFromPoint', 'ChildWindowFromPoint', 'ScreenToClient',
    'ClientToScreen', 'MapWindowPoints', 'PtInRect', 'IsWindow', 'IsWindowVisible', 'IsWindowEnabled', 'IsChild',
    'IsIconic', 'GetParent', 'GetAncestor', 'GetWindow', 'GetForegroundWindow', 'GetActiveWindow', 'GetFocus',
    'GetCapture', 'GetWindowLong', 'GetWindowLongA', 'GetWindowLongW', 'GetWindowLongPtr', 'GetWindowLongPtrA',
    'GetWindowLongPtrW', 'GetWindowThreadProcessId', 'GetCurrentThreadId', 'GetCurrentProcessId', 'GetTickCount',
    'GetTickCount64', 'QueryPerformanceCounter', 'GetLastError', 'SetEvent', 'ResetEvent', 'SetTimer', 'KillTimer',
    'InvalidateRect', 'OutputDebugString', 'OutputDebugStringA', 'OutputDebugStringW', 'LoWord', 'HiWord',
    'MakeLong', 'MakeWParam', 'MakeLParam', 'MakeLResult');
  /// <summary>Vorfahren ohne Formulardatei: Ihre Felder füllt kein Streaming.</summary>
  cPlainAncestors: array[0..5] of string = ('TObject', 'TInterfacedObject', 'TPersistent', 'TInterfacedPersistent',
    'TThread', 'TNotifierObject');
  cTeardownMethods: array[0..1] of string = ('Destroy', 'BeforeDestruction');
  /// <summary>Wie tief die Suchen nach Abbau und Weiterleitung Aufrufen von Routinen der Unit folgen.</summary>
  cMaxDepth = 4;

type
  /// <summary>Eine Stelle, die eine Hook- oder Fensterprozedur einsetzt.</summary>
  TWindowsHookInstall = record
    Kind: TWindowsHookKind;
    /// <summary>Oberste Routine mit der Stelle; nil im initialization-Abschnitt und im Hauptblock.</summary>
    Routine: TSyntaxNode;
    /// <summary>Aufruf von SetWindowsHookEx bzw. SetWindowLongPtr, Zuweisung an WindowProc.</summary>
    Node: TSyntaxNode;
    /// <summary>Hook: Variable mit dem Handle ('' ohne); Fenster: Ausdruck des Fensters bzw. Steuerelements.</summary>
    Handle: string;
    /// <summary>Fenster: Knoten des Fenster- bzw. Steuerelement-Ausdrucks; nil bei Hooks.</summary>
    Window: TSyntaxNode;
    /// <summary>Name der eingesetzten Prozedur.</summary>
    ProcName: string;
    /// <summary>Art des Hooks (WH_MOUSE_LL) bzw. Index (GWLP_WNDPROC).</summary>
    TypeText: string;
  end;

  /// <summary>Eine Variable mit dem Ergebnis von MakeObjectInstance.</summary>
  TObjectInstance = record
    /// <summary>Oberste Routine mit der Zuweisung; nil im initialization-Abschnitt und im Hauptblock.</summary>
    Routine: TSyntaxNode;
    /// <summary>Name der Variablen oder des Felds.</summary>
    Name: string;
    /// <summary>Methode, die MakeObjectInstance bekommt.</summary>
    Method: string;
  end;

/// <summary>Letzter Name in einem Ausdruck: X, Self.X, @X, (X), T(X), MakeObjectInstance(X); '' sonst.</summary>
function LastName(ANode: TSyntaxNode): string;
begin
  Result := '';
  if ANode = nil then
  begin
    Exit;
  end;
  case ANode.Kind of
    TSyntaxKind.Identifier, TSyntaxKind.MemberAccess:
      Result := ANode.Name;
    TSyntaxKind.AddressOf, TSyntaxKind.ParenExpr:
      if ANode.ChildCount > 0 then
      begin
        Result := LastName(ANode[0]);
      end;
    TSyntaxKind.Call:
      if ANode.ChildCount > 1 then
      begin
        Result := LastName(ANode[ANode.ChildCount - 1]);
      end;
  end;
end;

/// <summary>Erster Bezeichner eines Ausdrucks: mControl in mControl.Parent.Handle; '' ohne.</summary>
function RootName(ANode: TSyntaxNode): string;
var
  mNode: TSyntaxNode;
begin
  mNode := ANode;
  while (mNode <> nil) and (mNode.Kind in [TSyntaxKind.MemberAccess, TSyntaxKind.Call, TSyntaxKind.IndexAccess,
    TSyntaxKind.Dereference, TSyntaxKind.ParenExpr]) and (mNode.ChildCount > 0) do
  begin
    mNode := mNode[0];
  end;
  Result := '';
  if (mNode <> nil) and (mNode.Kind = TSyntaxKind.Identifier) then
  begin
    Result := mNode.Name;
  end;
end;

/// <summary>Ziel eines Aufrufs (Call, CallStatement ohne inneren Call); nil sonst.</summary>
function CallTarget(ANode: TSyntaxNode): TSyntaxNode;
begin
  Result := nil;
  if (ANode.Kind = TSyntaxKind.Call) and (ANode.ChildCount > 0) then
  begin
    Result := ANode[0];
  end
  else if (ANode.Kind = TSyntaxKind.CallStatement) and (ANode.ChildCount > 0) and
    (ANode[0].Kind <> TSyntaxKind.Call) then
  begin
    Result := ANode[0];
  end;
end;

/// <summary>Ruft ANode eine Routine aus ANames (letzter Namensteil)?</summary>
function CallsAny(ANode: TSyntaxNode; const ANames: array of string): Boolean;
var
  mTarget: TSyntaxNode;
begin
  mTarget := CallTarget(ANode);
  Result := (mTarget <> nil) and (mTarget.Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess]) and
    MatchText(mTarget.Name, ANames);
end;

/// <summary>Namen eines Parameters, Felds oder einer Variablendeklaration: A und B bei "A, B: Integer".</summary>
function DeclaredNames(ANode: TSyntaxNode): TArray<string>;
begin
  Result := StringReplace(ANode.Name, ' ', '', [rfReplaceAll]).Split([',']);
end;

/// <summary>Namen aller Parameter von ARoutine, in Reihenfolge.</summary>
function ParameterNames(ARoutine: TSyntaxNode): TArray<string>;
var
  mNames: TArray<string>;
begin
  mNames := nil;
  ARoutine.Walk(
    function(ANode: TSyntaxNode): Boolean
    begin
      Result := not (ANode.Kind in [TSyntaxKind.Block, TSyntaxKind.RoutineDecl]) or (ANode = ARoutine);
      if ANode.Kind = TSyntaxKind.Parameter then
      begin
        mNames := mNames + DeclaredNames(ANode);
      end;
    end);
  Result := mNames;
end;

/// <summary>Bekommt der Aufruf ACall alle Werte der Nachricht von ARoutine: bei drei Parametern alle (nCode, wParam,
/// lParam), bei vier alle hinter dem Fenster (uMsg, wParam, lParam)?</summary>
function HandsOverAll(ARoutine, ACall: TSyntaxNode): Boolean;
var
  mNames, mGiven: TArray<string>;
  mIndex: Integer;
begin
  Result := False;
  mNames := ParameterNames(ARoutine);
  if not (Length(mNames) in [3, 4]) or (ACall.Kind <> TSyntaxKind.Call) then
  begin
    Exit;
  end;
  SetLength(mGiven, ACall.ChildCount - 1);
  for mIndex := 0 to High(mGiven) do
  begin
    mGiven[mIndex] := LastName(ACall[mIndex + 1]);
  end;
  for mIndex := Length(mNames) - 3 to High(mNames) do
  begin
    if not MatchText(mNames[mIndex], mGiven) then
    begin
      Exit;
    end;
  end;
  Result := True;
end;

/// <summary>Steht das Feld AName im Klassenrumpf ABody published oder vor der ersten Sichtbarkeit? Dort legt der
/// Formulardesigner die Komponenten ab.</summary>
function IsStreamedField(ABody: TSyntaxNode; const AName: string): Boolean;
var
  mIndex: Integer;
  mStreamed: Boolean;
begin
  mStreamed := True;
  for mIndex := 0 to ABody.ChildCount - 1 do
  begin
    if ABody[mIndex].Kind = TSyntaxKind.Visibility then
    begin
      mStreamed := SameText(ABody[mIndex].Name, 'published');
    end
    else if mStreamed and (ABody[mIndex].Kind = TSyntaxKind.Field) and
      MatchText(AName, DeclaredNames(ABody[mIndex])) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>AAll als dynamisches Array.</summary>
function ToArray(const AAll: array of string): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AAll));
  for mIndex := 0 to High(AAll) do
  begin
    Result[mIndex] := AAll[mIndex];
  end;
end;

/// <summary>AYes, wenn ACondition gilt, sonst ANo, in der Sprache der Meldungen.</summary>
function Choice(ACondition: Boolean; AYes, ANo: TWindowsHookText): string;
begin
  if ACondition then
  begin
    Result := cTexts[AYes].Text;
  end
  else
  begin
    Result := cTexts[ANo].Text;
  end;
end;

/// <summary>Ist AName in ARoutine als lokale oder Inline-Variable (mit AWithParams auch als Parameter)
/// deklariert?</summary>
function IsLocal(ARoutine: TSyntaxNode; const AName: string; AWithParams: Boolean): Boolean;
var
  mRoutine: TSyntaxNode;
  mKinds: TSyntaxKinds;
begin
  mRoutine := ARoutine;
  mKinds := [TSyntaxKind.VarDecl, TSyntaxKind.InlineVar];
  if AWithParams then
  begin
    Include(mKinds, TSyntaxKind.Parameter);
  end;
  Result := ARoutine.Search(
    function(ANode: TSyntaxNode): TSyntaxSearchStep
    begin
      Result := TSyntaxSearchStep.Descend;
      if (ANode.Kind = TSyntaxKind.RoutineDecl) and (ANode <> mRoutine) then
      begin
        Result := TSyntaxSearchStep.Skip;
      end
      else if (ANode.Kind in mKinds) and MatchText(AName, DeclaredNames(ANode)) then
      begin
        Result := TSyntaxSearchStep.Found;
      end;
    end) <> nil;
end;

/// <summary>Name des ersten var-Parameters (die Nachricht einer TWndMethod); '' ohne.</summary>
function MessageParam(ARoutine: TSyntaxNode): string;
var
  mParam: TSyntaxNode;
begin
  Result := '';
  mParam := ARoutine.Search(
    function(ANode: TSyntaxNode): TSyntaxSearchStep
    begin
      Result := TSyntaxSearchStep.Descend;
      if ANode.Kind = TSyntaxKind.Block then
      begin
        Result := TSyntaxSearchStep.Skip;
      end
      else if (ANode.Kind = TSyntaxKind.Parameter) and (ANode.Modifier = TParameterModifier.VarParam) then
      begin
        Result := TSyntaxSearchStep.Found;
      end;
    end);
  if mParam <> nil then
  begin
    Result := mParam.Name;
  end;
end;

/// <summary>Kann die Klasse AClass Komponenten aus einer Formulardatei bekommen? Sie erreicht TComponent, oder
/// ihre Vorfahren enden an einer Klasse ohne Quelltext (TForm der VCL).</summary>
function IsStreamedClass(AAncestry: TAncestry; const AClass: string): Boolean;
var
  mName, mParent: string;
  mDepth: Integer;
begin
  mName := AClass;
  mParent := AAncestry.ParentOf(mName);
  mDepth := 0;
  while (mParent <> '') and not SameText(mName, 'TComponent') and not MatchText(mName, cPlainAncestors) and
    (mDepth < 64) do
  begin
    mName := mParent;
    mParent := AAncestry.ParentOf(mName);
    Inc(mDepth);
  end;
  Result := not MatchText(mName, cPlainAncestors);
end;

/// <summary>Routine der Unit AClass.AName, sonst die freie Routine AName; nil ohne.</summary>
function FindRoutine(const ARoutines: TArray<TSyntaxNode>; const AClass, AName: string): TSyntaxNode;
var
  mRoutine: TSyntaxNode;
begin
  Result := nil;
  for mRoutine in ARoutines do
  begin
    if not IsUnitRoutine(mRoutine) then
    begin
      Continue;
    end;
    if (AClass <> '') and SameText(mRoutine.Name, AClass + '.' + AName) then
    begin
      Exit(mRoutine);
    end;
    if (Result = nil) and SameText(mRoutine.Name, AName) then
    begin
      Result := mRoutine;
    end;
  end;
end;

type
  /// <summary>Sucht, ob eine Prozedur ihre Nachricht weiterleitet, auch über Routinen der Unit.</summary>
  TMessageForwards = class
  private
    FRoutines: TArray<TSyntaxNode>;
    /// <summary>Löst X.M auf; gehört dem Aufrufer.</summary>
    FRiskScan: TThrowRiskScan;
    /// <summary>Variablen mit einer alten Fensterprozedur.</summary>
    FOldNames: TArray<string>;
    /// <summary>Gibt ANode selbst die Nachricht weiter? AMessage: var-Nachrichtenparameter der Routine.</summary>
    function IsForward(ANode: TSyntaxNode; AKind: TWindowsHookKind; const AMessage: string): Boolean;
    /// <summary>Routinen der Unit, die der Aufruf von ATarget in ACaller erreichen kann; AKnown: Das Ziel steht fest
    /// und liegt in der Unit.</summary>
    function TargetsOf(ACaller, ATarget: TSyntaxNode; out AKnown: Boolean): TArray<TSyntaxNode>;
    /// <summary>Kann der Aufruf ACall in ACaller die Nachricht außerhalb der verfolgten Routinen weiterleiten? Hängt
    /// Routinen der Unit, denen die Suche folgt, an ARoutines an.</summary>
    function LeavesUnit(ACaller, ACall: TSyntaxNode; AKind: TWindowsHookKind; AFollow: Boolean;
      var ARoutines: TArray<TSyntaxNode>): Boolean;
    /// <summary>Leitet der Rumpf von ARoutine die Nachricht weiter? AFollow und ARoutines wie bei LeavesUnit.
    /// </summary>
    function ForwardsHere(ARoutine: TSyntaxNode; AKind: TWindowsHookKind; AFollow: Boolean;
      var ARoutines: TArray<TSyntaxNode>): Boolean;
  public
    /// <summary>ARoutines sind die Routinen der Unit, AOldNames die Variablen mit einer alten Fensterprozedur;
    /// ARiskScan gehört dem Aufrufer.</summary>
    constructor Create(const ARoutines: TArray<TSyntaxNode>; ARiskScan: TThrowRiskScan;
      const AOldNames: TArray<string>);
    /// <summary>Gibt die Listen frei.</summary>
    destructor Destroy; override;
    /// <summary>Leitet AProc die Nachricht auf irgendeinem Weg weiter, auch über Routinen der Unit?</summary>
    function Forwards(AProc: TSyntaxNode; AKind: TWindowsHookKind): Boolean;
  end;

{ TMessageForwards }

constructor TMessageForwards.Create(const ARoutines: TArray<TSyntaxNode>; ARiskScan: TThrowRiskScan;
  const AOldNames: TArray<string>);
begin
  inherited Create;
  FRoutines := ARoutines;
  FRiskScan := ARiskScan;
  FOldNames := AOldNames;
end;

destructor TMessageForwards.Destroy;
begin
  FRoutines := nil;
  FOldNames := nil;
  inherited;
end;

function TMessageForwards.IsForward(ANode: TSyntaxNode; AKind: TWindowsHookKind; const AMessage: string): Boolean;
var
  mIndex: Integer;
begin
  if AKind = TWindowsHookKind.Hook then
  begin
    Exit(CallsAny(ANode, [cNextHook]));
  end;
  Result := (ANode.Kind = TSyntaxKind.InheritedExpr) or CallsAny(ANode, cWindowForwards) or
    ((CallTarget(ANode) <> nil) and MatchText(LastName(CallTarget(ANode)), FOldNames));
  // Weitergabe der Nachricht an eine andere Routine (CallOld(AMessage), FHandler(AMessage)).
  if not Result and (ANode.Kind = TSyntaxKind.Call) and (AMessage <> '') then
  begin
    for mIndex := 1 to ANode.ChildCount - 1 do
    begin
      if (ANode[mIndex].Kind = TSyntaxKind.Identifier) and SameText(ANode[mIndex].Name, AMessage) then
      begin
        Exit(True);
      end;
    end;
  end;
end;

// M und Self.M wie beim Abbau; X.M über den Typ von X, sonst jede Methode der Unit mit diesem Namen.
function TMessageForwards.TargetsOf(ACaller, ATarget: TSyntaxNode; out AKnown: Boolean): TArray<TSyntaxNode>;
var
  mRoutine: TSyntaxNode;
begin
  Result := nil;
  if VariableName(ATarget) <> '' then
  begin
    mRoutine := FindRoutine(FRoutines, ClassPart(TSyntaxNodes.OutermostRoutine(ACaller).Name), VariableName(ATarget));
  end
  else
  begin
    mRoutine := FRiskScan.ReceiverMethod(ATarget);
  end;
  AKnown := mRoutine <> nil;
  if AKnown then
  begin
    Result := [mRoutine];
    Exit;
  end;
  for mRoutine in FRoutines do
  begin
    if (mRoutine.Parent = ACaller) and SameText(mRoutine.Name, ATarget.Name) or (IsUnitRoutine(mRoutine) and
      (ATarget.Kind = TSyntaxKind.MemberAccess) and (ClassPart(mRoutine.Name) <> '') and
      SameText(MethodPart(mRoutine.Name), ATarget.Name)) then
    begin
      Result := Result + [mRoutine];
      AKnown := AKnown or (mRoutine.Parent = ACaller);
    end;
  end;
end;

function TMessageForwards.LeavesUnit(ACaller, ACall: TSyntaxNode; AKind: TWindowsHookKind; AFollow: Boolean;
  var ARoutines: TArray<TSyntaxNode>): Boolean;
var
  mTarget, mRoutine: TSyntaxNode;
  mAll, mKnown: Boolean;
begin
  mTarget := CallTarget(ACall);
  Result := False;
  if (mTarget = nil) or not (mTarget.Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess]) then
  begin
    Exit;
  end;
  mAll := HandsOverAll(ACaller, ACall);
  // Ein inherited oder Dispatch in einer Hilfsroutine sagt nur etwas, wenn sie die Nachricht bekommen hat;
  // CallNextHookEx ist überall eindeutig.
  if (AKind <> TWindowsHookKind.Hook) and not mAll then
  begin
    Exit;
  end;
  for mRoutine in TargetsOf(ACaller, mTarget, mKnown) do
  begin
    if AFollow and not TSyntaxNodes.Contains(ARoutines, mRoutine) then
    begin
      ARoutines := ARoutines + [mRoutine];
    end;
  end;
  Result := mAll and (not mKnown or not AFollow) and not MatchText(mTarget.Name, cSenders);
end;

// Auch in anonymen Methoden (Schutzroutinen laufen sofort).
function TMessageForwards.ForwardsHere(ARoutine: TSyntaxNode; AKind: TWindowsHookKind; AFollow: Boolean;
  var ARoutines: TArray<TSyntaxNode>): Boolean;
var
  mBody: TSyntaxNode;
  mMessage: string;
  mRoutines: TArray<TSyntaxNode>;
begin
  mBody := ARoutine.FindChild(TSyntaxKind.Block);
  if mBody = nil then
  begin
    Exit(True);
  end;
  mMessage := MessageParam(ARoutine);
  mRoutines := ARoutines;
  Result := mBody.Search(
    function(ANode: TSyntaxNode): TSyntaxSearchStep
    begin
      Result := TSyntaxSearchStep.Descend;
      if IsForward(ANode, AKind, mMessage) or LeavesUnit(ARoutine, ANode, AKind, AFollow, mRoutines) then
      begin
        Result := TSyntaxSearchStep.Found;
      end;
    end) <> nil;
  ARoutines := mRoutines;
end;

// Ebene für Ebene durch die aufgerufenen Routinen der Unit. Hinter der letzten Ebene bleibt offen, was sie tun.
function TMessageForwards.Forwards(AProc: TSyntaxNode; AKind: TWindowsHookKind): Boolean;
var
  mRoutines: TArray<TSyntaxNode>;
  mLevel, mAt, mLast: Integer;
begin
  mRoutines := [AProc];
  mAt := 0;
  for mLevel := 0 to cMaxDepth do
  begin
    mLast := High(mRoutines);
    while mAt <= mLast do
    begin
      if ForwardsHere(mRoutines[mAt], AKind, mLevel < cMaxDepth, mRoutines) then
      begin
        Exit(True);
      end;
      Inc(mAt);
    end;
  end;
  Result := False;
end;

type
  /// <summary>Ein Lauf der Regel über eine Unit.</summary>
  TWindowsHookScan = class
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FRoutines: TArray<TSyntaxNode>;
    FAncestry: TAncestry;
    FRiskScan: TThrowRiskScan;
    /// <summary>Suche nach der Weiterleitung; entsteht nach dem Sammeln der alten Fensterprozeduren.</summary>
    FForwards: TMessageForwards;
    FTeardownOption: TArray<string>;
    /// <summary>Variablen, in denen eine alte Fensterprozedur liegt (FOld := X.WindowProc).</summary>
    FOldNames: TArray<string>;
    /// <summary>Variablen mit dem Ergebnis von MakeObjectInstance.</summary>
    FInstances: TArray<TObjectInstance>;
    FInstalls: TArray<TWindowsHookInstall>;
    /// <summary>Schon geprüfte Prozeduren (Befunde 1 und 2 je Prozedur einmal).</summary>
    FChecked: TArray<TSyntaxNode>;
    /// <summary>Abbau-Routinen samt finalization, beim ersten Bedarf berechnet.</summary>
    FTeardown: TArray<TSyntaxNode>;
    FTeardownReady: Boolean;
    /// <summary>Läuft der Code in der IDE? Ja in Packages und, solange kein Projekt bekannt ist, auch sonst.
    /// </summary>
    function InIde: Boolean;
    /// <summary>Quelltext von ANode ohne Leerzeichen.</summary>
    function TargetText(ANode: TSyntaxNode): string;
    /// <summary>SetWindowLong(Ptr) bzw. GetWindowLong(Ptr) mit dem Index GWL(P)_WNDPROC?</summary>
    function IsWndProcCall(ANode: TSyntaxNode): Boolean;
    /// <summary>Sammelt die Variablen, in denen eine alte Fensterprozedur liegt (FOldNames).</summary>
    procedure CollectOldNames;
    /// <summary>Sammelt die Variablen mit dem Ergebnis von MakeObjectInstance (FInstances).</summary>
    procedure CollectInstances;
    /// <summary>Methode hinter der Variablen AName aus FInstances, zuerst aus ARoutine, dann aus ihrer Klasse, dann
    /// aus der Unit; AName selbst, wenn die Variable dort nicht steht.</summary>
    function InstanceMethod(ARoutine: TSyntaxNode; const AName: string): string;
    /// <summary>Merkt eine Stelle, die AProc einsetzt; das Einsetzen einer gemerkten alten Prozedur zählt nicht.
    /// </summary>
    procedure AddInstall(AKind: TWindowsHookKind; ANode, AProc, AWindow: TSyntaxNode; const AHandle,
      ATypeText: string);
    /// <summary>Erkennt an ANode SetWindowsHookEx, SetWindowLong(Ptr) mit GWL(P)_WNDPROC oder X.WindowProc := ….
    /// </summary>
    procedure CollectInstall(ANode: TSyntaxNode);
    /// <summary>Merkt ANode, wenn es SetWindowsHookEx aufruft; das Handle ist das Ziel der Zuweisung darum.
    /// </summary>
    function TryHookInstall(ANode: TSyntaxNode): Boolean;
    /// <summary>Merkt ANode, wenn es X.WindowProc := … für ein fremdes Steuerelement ist.</summary>
    function TryWindowProcInstall(ANode: TSyntaxNode): Boolean;
    /// <summary>Destroy, BeforeDestruction oder eine Routine aus der Option teardown?</summary>
    function IsTeardownStart(ARoutine: TSyntaxNode): Boolean;
    /// <summary>Routinen der Unit, die ANode direkt aufruft (Name, Self.Name; Klasse der umgebenden Routine
    /// zuerst).</summary>
    function CalledRoutines(ANode: TSyntaxNode): TArray<TSyntaxNode>;
    /// <summary>Abbau-Routinen, finalization, finally-Blöcke und die von dort aufgerufenen Routinen der Unit.
    /// </summary>
    function TeardownNodes: TArray<TSyntaxNode>;
    /// <summary>Variablen, in die AInstall.Routine die alte Prozedur dieses Fensters legt; ohne Zuordnung alle aus
    /// FOldNames.</summary>
    function OldNamesOf(const AInstall: TWindowsHookInstall): TArray<string>;
    /// <summary>Löst ARoot den Hook bzw. setzt die alte Fensterprozedur (in einer Variablen aus AOldNames) zurück?
    /// </summary>
    function Releases(ARoot: TSyntaxNode; const AInstall: TWindowsHookInstall;
      const AOldNames: TArray<string>): Boolean;
    /// <summary>Befund 1: AProc lässt eine Ausnahme nach Windows durch.</summary>
    procedure CheckBoundary(AProc: TSyntaxNode; const AInstall: TWindowsHookInstall);
    /// <summary>Befunde 1 und 2 an der eingesetzten Prozedur, je Prozedur einmal.</summary>
    procedure CheckProc(const AInstall: TWindowsHookInstall);
    /// <summary>Klasse der einsetzenden Routine, sonst der Name der Unit.</summary>
    function OwnerText(const AInstall: TWindowsHookInstall): string;
    /// <summary>Weist die Klasse AClass ihrem Feld AField etwas anderes zu als T.Create(Self) oder nil? ACreated:
    /// mindestens einmal T.Create(Self).</summary>
    function AssignsForeign(const AClass, AField: string; out ACreated: Boolean): Boolean;
    /// <summary>Steht das Feld AField in seiner Klasse AOwner published oder vor der ersten Sichtbarkeit?</summary>
    function IsStreamedIn(const AOwner: TSymbolLocation; const AField: TIndexSymbol): Boolean;
    /// <summary>Erbt AClass ein Feld AField, das die Formulardatei füllt?</summary>
    function InheritsStreamed(const AClass, AField: string): Boolean;
    /// <summary>Hängt die Klasse eine eigene Methode in ein Steuerelement, das ihr gehört und mit ihr stirbt?</summary>
    function OwnsControl(const AInstall: TWindowsHookInstall): Boolean;
    /// <summary>Lebt das Handle bzw. Steuerelement nur in der Routine oder mit der Klasse?</summary>
    function NeedsNoRelease(const AInstall: TWindowsHookInstall): Boolean;
    /// <summary>Befund 3 an der Stelle, die einsetzt.</summary>
    procedure CheckRelease(const AInstall: TWindowsHookInstall);
  public
    /// <summary>Lauf über die Unit aus AContext; Befunde gehen an AReport.</summary>
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Gibt Bewertung und Vorfahren frei.</summary>
    destructor Destroy; override;
    /// <summary>Sucht eingesetzte Prozeduren und meldet die drei Befunde.</summary>
    procedure Run;
  end;

{ TWindowsHookScan }

constructor TWindowsHookScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
  FRoutines := TRuleDerived.Routines(TRuleDerived.Open(FContext), FContext);
  FAncestry := TAncestry.Create(FContext.Index, TRuleDerived.UnitIndex(TRuleDerived.Open(FContext), FContext));
  FRiskScan := TThrowRiskScan.Create(FContext, FRoutines, FAncestry, TRuleOptions.Strings(FContext.Options, 'guards',
    []), ToArray(cSafeCalls));
  FRiskScan.ForHooks := True;
  FTeardownOption := TRuleOptions.Strings(FContext.Options, 'teardown', []);
end;

destructor TWindowsHookScan.Destroy;
begin
  FForwards.Free;
  FRiskScan.Free;
  FAncestry.Free;
  FRoutines := nil;
  FTeardownOption := nil;
  FOldNames := nil;
  FInstances := nil;
  FInstalls := nil;
  FChecked := nil;
  FTeardown := nil;
  inherited;
end;

function TWindowsHookScan.InIde: Boolean;
begin
  Result := (FContext.Application in [TApplicationKind.Package, TApplicationKind.Unknown]) and
    (FContext.Tree.Root.Kind <> TSyntaxKind.ProgramFile);
end;

function TWindowsHookScan.TargetText(ANode: TSyntaxNode): string;
begin
  Result := StringReplace(SourceText(FContext.Text, ANode), ' ', '', [rfReplaceAll]);
end;

// SetWindowLong(Ptr)/GetWindowLong(Ptr) mit dem Index GWL(P)_WNDPROC.
function TWindowsHookScan.IsWndProcCall(ANode: TSyntaxNode): Boolean;
begin
  Result := (ANode.Kind = TSyntaxKind.Call) and (ANode.ChildCount >= 3) and CallsAny(ANode, cWindowLongs) and
    MatchText(ShortName(TargetText(ANode[2])), cWndProcIndexes);
end;

// Variablen, die eine alte Fensterprozedur aufnehmen: X := …SetWindowLongPtr(…, GWLP_WNDPROC, …)…,
// X := …GetWindowLongPtr(…, GWLP_WNDPROC)…, X := Y.WindowProc.
procedure TWindowsHookScan.CollectOldNames;
begin
  FOldNames := nil;
  FContext.Tree.Root.Walk(
    function(ANode: TSyntaxNode): Boolean
    var
      mName: string;
    begin
      Result := True;
      if (ANode.Kind <> TSyntaxKind.AssignStatement) or (ANode.ChildCount <> 2) then
      begin
        Exit;
      end;
      mName := LastName(ANode[0]);
      if (mName <> '') and (((ANode[1].Kind = TSyntaxKind.MemberAccess) and SameText(ANode[1].Name, cWindowProc)) or
        (ANode[1].Search(
          function(AItem: TSyntaxNode): TSyntaxSearchStep
          begin
            Result := TSyntaxSearchStep.Descend;
            if IsWndProcCall(AItem) then
            begin
              Result := TSyntaxSearchStep.Found;
            end;
          end) <> nil)) and not MatchText(mName, FOldNames) then
      begin
        FOldNames := FOldNames + [mName];
      end;
    end);
end;

// FInstance := MakeObjectInstance(SubProc), auch hinter Umwandlungen: FreeObjectInstance braucht den Zeiger später.
procedure TWindowsHookScan.CollectInstances;
begin
  FInstances := nil;
  FContext.Tree.Root.Walk(
    function(ANode: TSyntaxNode): Boolean
    var
      mAssign: TSyntaxNode;
      mInstance: TObjectInstance;
    begin
      Result := True;
      if (ANode.Kind <> TSyntaxKind.Call) or (ANode.ChildCount <> 2) or not CallsAny(ANode, [cObjectInstance]) then
      begin
        Exit;
      end;
      mAssign := ANode.Parent;
      // Nur Klammern und Umwandlungen: In SetWindowLongPtr(…) steht die Methode schon an der Stelle selbst.
      while (mAssign <> nil) and ((mAssign.Kind = TSyntaxKind.ParenExpr) or ((mAssign.Kind = TSyntaxKind.Call) and
        (mAssign.ChildCount = 2))) do
      begin
        mAssign := mAssign.Parent;
      end;
      if (mAssign <> nil) and (mAssign.Kind = TSyntaxKind.AssignStatement) and (LastName(mAssign[0]) <> '') then
      begin
        mInstance.Routine := TSyntaxNodes.OutermostRoutine(ANode);
        mInstance.Name := LastName(mAssign[0]);
        mInstance.Method := LastName(ANode[1]);
        FInstances := FInstances + [mInstance];
      end;
    end);
end;

function TWindowsHookScan.InstanceMethod(ARoutine: TSyntaxNode; const AName: string): string;
var
  mInstance: TObjectInstance;
  mRank, mBest: Integer;
begin
  Result := AName;
  mBest := 0;
  for mInstance in FInstances do
  begin
    if not SameText(mInstance.Name, AName) then
    begin
      Continue;
    end;
    mRank := 1;
    if mInstance.Routine = ARoutine then
    begin
      mRank := 3;
    end
    else if (ARoutine <> nil) and (mInstance.Routine <> nil) and
      SameText(ClassPart(ARoutine.Name), ClassPart(mInstance.Routine.Name)) then
    begin
      mRank := 2;
    end;
    if mRank > mBest then
    begin
      mBest := mRank;
      Result := mInstance.Method;
    end;
  end;
end;

procedure TWindowsHookScan.AddInstall(AKind: TWindowsHookKind; ANode, AProc, AWindow: TSyntaxNode; const AHandle,
  ATypeText: string);
var
  mInstall: TWindowsHookInstall;
begin
  mInstall.Kind := AKind;
  mInstall.Routine := TSyntaxNodes.OutermostRoutine(ANode);
  mInstall.Node := ANode;
  mInstall.Handle := AHandle;
  mInstall.Window := AWindow;
  mInstall.ProcName := LastName(AProc);
  mInstall.TypeText := ATypeText;
  // Eine gemerkte alte Prozedur einsetzen heißt zurücksetzen, nicht einhängen.
  if (mInstall.ProcName <> '') and not MatchText(mInstall.ProcName, FOldNames) then
  begin
    mInstall.ProcName := InstanceMethod(mInstall.Routine, mInstall.ProcName);
    FInstalls := FInstalls + [mInstall];
  end;
end;

// SetWindowsHookEx; das Handle: FHook := SetWindowsHookEx(…), auch hinter Klammern und Umwandlungen.
function TWindowsHookScan.TryHookInstall(ANode: TSyntaxNode): Boolean;
var
  mAssign: TSyntaxNode;
  mHandle: string;
begin
  Result := (ANode.Kind = TSyntaxKind.Call) and (ANode.ChildCount >= 3) and CallsAny(ANode, cHookInstalls);
  if not Result then
  begin
    Exit;
  end;
  mAssign := ANode.Parent;
  while (mAssign <> nil) and (mAssign.Kind in [TSyntaxKind.Call, TSyntaxKind.ParenExpr]) do
  begin
    mAssign := mAssign.Parent;
  end;
  mHandle := '';
  if (mAssign <> nil) and (mAssign.Kind = TSyntaxKind.AssignStatement) and (mAssign.ChildCount = 2) then
  begin
    mHandle := LastName(mAssign[0]);
  end;
  AddInstall(TWindowsHookKind.Hook, ANode, ANode[2], nil, mHandle, TargetText(ANode[1]));
end;

// X.WindowProc := … mit X <> Self.
function TWindowsHookScan.TryWindowProcInstall(ANode: TSyntaxNode): Boolean;
begin
  Result := (ANode.Kind = TSyntaxKind.AssignStatement) and (ANode.ChildCount = 2) and
    (ANode[0].Kind = TSyntaxKind.MemberAccess) and SameText(ANode[0].Name, cWindowProc) and
    (ANode[0].ChildCount = 1) and not SameText(VariableName(ANode[0][0]), 'Self');
  if Result then
  begin
    AddInstall(TWindowsHookKind.VclWindow, ANode, ANode[1], ANode[0][0], TargetText(ANode[0][0]), cWindowProc);
  end;
end;

procedure TWindowsHookScan.CollectInstall(ANode: TSyntaxNode);
begin
  if TryHookInstall(ANode) or TryWindowProcInstall(ANode) then
  begin
    Exit;
  end;
  if IsWndProcCall(ANode) and (ANode.ChildCount >= 4) and StartsText('Set', ANode[0].Name) then
  begin
    AddInstall(TWindowsHookKind.RawWindow, ANode, ANode[3], ANode[1], TargetText(ANode[1]),
      ShortName(TargetText(ANode[2])));
  end;
end;

function TWindowsHookScan.IsTeardownStart(ARoutine: TSyntaxNode): Boolean;
var
  mPattern: string;
begin
  if MatchText(MethodPart(ARoutine.Name), cTeardownMethods) then
  begin
    Exit(True);
  end;
  for mPattern in FTeardownOption do
  begin
    if MatchesWildcard(ARoutine.Name, mPattern) or MatchesWildcard(MethodPart(ARoutine.Name), mPattern) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

// Routinen der Unit, die ANode direkt aufruft (Name, Self.Name; Klasse der Routine zuerst).
function TWindowsHookScan.CalledRoutines(ANode: TSyntaxNode): TArray<TSyntaxNode>;
var
  mFound: TArray<TSyntaxNode>;
  mClass: string;
begin
  mFound := nil;
  mClass := '';
  if TSyntaxNodes.OutermostRoutine(ANode) <> nil then
  begin
    mClass := ClassPart(TSyntaxNodes.OutermostRoutine(ANode).Name);
  end;
  ANode.Walk(
    function(AItem: TSyntaxNode): Boolean
    var
      mTarget, mRoutine: TSyntaxNode;
    begin
      Result := True;
      mTarget := CallTarget(AItem);
      if (mTarget <> nil) and (VariableName(mTarget) <> '') then
      begin
        mRoutine := FindRoutine(FRoutines, mClass, VariableName(mTarget));
        if mRoutine <> nil then
        begin
          mFound := mFound + [mRoutine];
        end;
      end;
    end);
  Result := mFound;
end;

function TWindowsHookScan.TeardownNodes: TArray<TSyntaxNode>;
var
  mRoutine, mCalled, mMain: TSyntaxNode;
  mLevel, mFirst, mLast, mIndex: Integer;
begin
  if FTeardownReady then
  begin
    Exit(FTeardown);
  end;
  FTeardownReady := True;
  FTeardown := nil;
  // finalization und finally-Blöcke (try … finally Stop): Was dort läuft, läuft sicher.
  FTeardown := TSyntaxNodes.OfKinds(FContext.Tree.Root, [TSyntaxKind.FinalizationSection, TSyntaxKind.FinallyBlock]);
  if FContext.Tree.Root.Kind in [TSyntaxKind.ProgramFile, TSyntaxKind.LibraryFile] then
  begin
    mMain := TSyntaxNodes.BlockOf(FContext.Tree.Root);
    if mMain <> nil then
    begin
      FTeardown := FTeardown + [mMain];
    end;
  end;
  for mRoutine in FRoutines do
  begin
    if IsUnitRoutine(mRoutine) and IsTeardownStart(mRoutine) then
    begin
      FTeardown := FTeardown + [mRoutine];
    end;
  end;
  // Aufgerufene Routinen der Unit, Ebene für Ebene.
  mFirst := 0;
  for mLevel := 1 to cMaxDepth do
  begin
    mLast := High(FTeardown);
    for mIndex := mFirst to mLast do
    begin
      for mCalled in CalledRoutines(FTeardown[mIndex]) do
      begin
        if not TSyntaxNodes.Contains(FTeardown, mCalled) then
        begin
          FTeardown := FTeardown + [mCalled];
        end;
      end;
    end;
    mFirst := mLast + 1;
  end;
  Result := FTeardown;
end;

// X := FEdit.WindowProc bzw. X := GetWindowLongPtr(FWnd, GWLP_WNDPROC) neben dem Einsetzen in dasselbe Fenster,
// X := SetWindowLongPtr(…) an der Stelle selbst.
function TWindowsHookScan.OldNamesOf(const AInstall: TWindowsHookInstall): TArray<string>;
var
  mInstall: TWindowsHookInstall;
  mScope, mAssign: TSyntaxNode;
begin
  Result := nil;
  mInstall := AInstall;
  mScope := AInstall.Routine;
  if mScope = nil then
  begin
    mScope := FContext.Tree.Root;
  end;
  for mAssign in TSyntaxNodes.OfKind(mScope, TSyntaxKind.AssignStatement) do
  begin
    if (mAssign.ChildCount = 2) and MatchText(LastName(mAssign[0]), FOldNames) and (mAssign[1].Search(
      function(ANode: TSyntaxNode): TSyntaxSearchStep
      begin
        Result := TSyntaxSearchStep.Descend;
        if (ANode = mInstall.Node) or (IsWndProcCall(ANode) and StartsText('Get', ANode[0].Name) and
          SameText(TargetText(ANode[1]), mInstall.Handle)) or ((ANode.Kind = TSyntaxKind.MemberAccess) and
          (ANode.ChildCount = 1) and SameText(ANode.Name, cWindowProc) and
          SameText(TargetText(ANode[0]), mInstall.Handle)) then
        begin
          Result := TSyntaxSearchStep.Found;
        end;
      end) <> nil) then
    begin
      Result := Result + [LastName(mAssign[0])];
    end;
  end;
  if Result = nil then
  begin
    Result := FOldNames;
  end;
end;

// Löst ARoot den Hook bzw. setzt die alte Fensterprozedur zurück?
function TWindowsHookScan.Releases(ARoot: TSyntaxNode; const AInstall: TWindowsHookInstall;
  const AOldNames: TArray<string>): Boolean;
var
  mInstall: TWindowsHookInstall;
  mOldNames: TArray<string>;
begin
  mInstall := AInstall;
  mOldNames := AOldNames;
  Result := ARoot.Search(
    function(ANode: TSyntaxNode): TSyntaxSearchStep
    var
      mHit: Boolean;
    begin
      Result := TSyntaxSearchStep.Descend;
      case mInstall.Kind of
        TWindowsHookKind.Hook:
          mHit := CallsAny(ANode, [cUnhook]) and (ANode.Kind = TSyntaxKind.Call) and (ANode.ChildCount > 1) and
            SameText(LastName(ANode[1]), mInstall.Handle);
        TWindowsHookKind.RawWindow:
          mHit := IsWndProcCall(ANode) and (ANode.ChildCount >= 4) and MatchText(LastName(ANode[3]), mOldNames);
      else
        mHit := (ANode.Kind = TSyntaxKind.AssignStatement) and (ANode.ChildCount = 2) and
          (ANode[0].Kind = TSyntaxKind.MemberAccess) and SameText(ANode[0].Name, cWindowProc) and
          MatchText(LastName(ANode[1]), mOldNames);
      end;
      if mHit then
      begin
        Result := TSyntaxSearchStep.Found;
      end;
    end) <> nil;
end;

procedure TWindowsHookScan.CheckBoundary(AProc: TSyntaxNode; const AInstall: TWindowsHookInstall);
var
  mKind, mName, mHost: string;
begin
  if FRiskScan.Escaping(AProc) = nil then
  begin
    Exit;
  end;
  mHost := Choice(InIde, TWindowsHookText.HostIde, TWindowsHookText.HostProgram);
  mKind := Choice(AInstall.Kind = TWindowsHookKind.Hook, TWindowsHookText.KindHook, TWindowsHookText.KindWindow);
  mName := MethodPart(AProc.Name);
  case FRiskScan.Risk of
    TThrowRisk.Raising:
      FReport.Add(HeaderNameRange(FContext, AProc), cTexts[TWindowsHookText.EscapesRaise].Fmt([mKind, mName,
        AInstall.TypeText, mHost]), TRuleConfidence.Medium, FRiskScan.Fixes(AProc));
    TThrowRisk.AsCast:
      FReport.Add(HeaderNameRange(FContext, AProc), cTexts[TWindowsHookText.EscapesAs].Fmt([mKind, mName,
        AInstall.TypeText, mHost]), TRuleConfidence.Medium, FRiskScan.Fixes(AProc));
  else
    FReport.Add(HeaderNameRange(FContext, AProc), cTexts[TWindowsHookText.EscapesCall].Fmt([mKind, mName,
      AInstall.TypeText, FRiskScan.RiskText, mHost]), TRuleConfidence.Medium, FRiskScan.Fixes(AProc));
  end;
end;

// Befunde 1 und 2 an der eingesetzten Prozedur, je Prozedur einmal.
procedure TWindowsHookScan.CheckProc(const AInstall: TWindowsHookInstall);
var
  mProc: TSyntaxNode;
  mClass: string;
begin
  mClass := '';
  if AInstall.Routine <> nil then
  begin
    mClass := ClassPart(AInstall.Routine.Name);
  end;
  mProc := FindRoutine(FRoutines, mClass, AInstall.ProcName);
  if (mProc = nil) or TSyntaxNodes.Contains(FChecked, mProc) then
  begin
    Exit;
  end;
  FChecked := FChecked + [mProc];
  // Ausnahmen aus WindowProc fängt TWinControl.MainWndProc.
  if AInstall.Kind <> TWindowsHookKind.VclWindow then
  begin
    CheckBoundary(mProc, AInstall);
  end;
  if FForwards.Forwards(mProc, AInstall.Kind) then
  begin
    Exit;
  end;
  if AInstall.Kind = TWindowsHookKind.Hook then
  begin
    FReport.Add(HeaderNameRange(FContext, mProc), cTexts[TWindowsHookText.ChainHook].Fmt([MethodPart(mProc.Name),
      Choice(InIde, TWindowsHookText.HooksOfIde, TWindowsHookText.HooksOfProgram)]), TRuleConfidence.Medium);
  end
  else
  begin
    FReport.Add(HeaderNameRange(FContext, mProc), cTexts[TWindowsHookText.ChainWindow].Fmt(
      [MethodPart(mProc.Name)]), TRuleConfidence.Medium);
  end;
end;

// Klasse der einsetzenden Routine, sonst der Name der Unit.
function TWindowsHookScan.OwnerText(const AInstall: TWindowsHookInstall): string;
begin
  Result := '';
  if AInstall.Routine <> nil then
  begin
    Result := ClassPart(AInstall.Routine.Name);
  end;
  if Result = '' then
  begin
    Result := FContext.UnitName;
  end;
  if Result = '' then
  begin
    Result := FContext.Tree.Root.Name;
  end;
end;

function TWindowsHookScan.AssignsForeign(const AClass, AField: string; out ACreated: Boolean): Boolean;
var
  mAssign, mRoutine, mValue: TSyntaxNode;
begin
  ACreated := False;
  Result := False;
  for mAssign in TSyntaxNodes.OfKind(FContext.Tree.Root, TSyntaxKind.AssignStatement) do
  begin
    mRoutine := TSyntaxNodes.OutermostRoutine(mAssign);
    if (mAssign.ChildCount <> 2) or (mRoutine = nil) or not SameText(ClassPart(mRoutine.Name), AClass) or
      not SameText(VariableName(mAssign[0]), AField) then
    begin
      Continue;
    end;
    mValue := mAssign[1];
    if CallsAny(mValue, ['Create']) and (mValue.Kind = TSyntaxKind.Call) and (mValue.ChildCount = 2) and
      SameText(TargetText(mValue[1]), 'Self') then
    begin
      ACreated := True;
    end
    else if not SameText(TargetText(mValue), 'nil') then
    begin
      Exit(True);
    end;
  end;
end;

// Der Index führt Felder ohne Sichtbarkeit wie public; was von beidem gilt, steht nur in der Unit des Vorfahren. Lässt
// sie sich nicht lesen, bleibt die Regel still.
function TWindowsHookScan.IsStreamedIn(const AOwner: TSymbolLocation; const AField: TIndexSymbol): Boolean;
var
  mTree: TSyntaxTree;
  mBody: TSyntaxNode;
  mBytes: TBytes;
  mFormat: TFileFormat;
begin
  Result := AField.Visibility in [TIndexVisibility.Public, TIndexVisibility.Published];
  if AField.Visibility <> TIndexVisibility.Public then
  begin
    Exit;
  end;
  if AOwner.FileName = '' then
  begin
    mBody := FindTypeBody(FContext.Tree.Root, AOwner.Symbol.Name);
    Exit((mBody <> nil) and IsStreamedField(mBody, AField.Name));
  end;
  if not Assigned(FContext.ReadFile) or not FContext.ReadFile(AOwner.FileName, mBytes) then
  begin
    Exit;
  end;
  mTree := TSyntaxTreeCache.ParseFile(AOwner.FileName, TFileEncoding.Decode(mBytes, mFormat), FContext.SourceOf);
  try
    mBody := FindTypeBody(mTree.Root, AOwner.Symbol.Name);
    Result := (mBody = nil) or IsStreamedField(mBody, AField.Name);
  finally
    mTree.Free;
  end;
end;

function TWindowsHookScan.InheritsStreamed(const AClass, AField: string): Boolean;
var
  mOwner: TSymbolLocation;
  mMember: TIndexSymbol;
  mComplete, mObjectMissing: Boolean;
begin
  for mOwner in FAncestry.Ancestors(AClass, mComplete, mObjectMissing) do
  begin
    for mMember in FAncestry.Members(mOwner) do
    begin
      if SameText(mMember.Name, AField) then
      begin
        Exit((mMember.Kind = TIndexSymbolKind.Field) and IsStreamedIn(mOwner, mMember));
      end;
    end;
  end;
  Result := False;
end;

function TWindowsHookScan.OwnsControl(const AInstall: TWindowsHookInstall): Boolean;
var
  mClass, mField: string;
  mBody: TSyntaxNode;
  mCreated: Boolean;
begin
  Result := False;
  mField := VariableName(AInstall.Window);
  // Die Methode eines anderen Objekts kann vor dem Steuerelement sterben.
  if (AInstall.Kind <> TWindowsHookKind.VclWindow) or (AInstall.Routine = nil) or (mField = '') or
    (VariableName(AInstall.Node[1]) = '') then
  begin
    Exit;
  end;
  mClass := ClassPart(AInstall.Routine.Name);
  if (mClass = '') or ((AInstall.Window.Kind = TSyntaxKind.Identifier) and
    IsLocal(AInstall.Routine, mField, True)) or AssignsForeign(mClass, mField, mCreated) then
  begin
    Exit;
  end;
  mBody := FindTypeBody(FContext.Tree.Root, ShortName(mClass));
  Result := mCreated or (((mBody <> nil) and IsStreamedField(mBody, mField) or InheritsStreamed(mClass, mField)) and
    IsStreamedClass(FAncestry, mClass));
end;

function TWindowsHookScan.NeedsNoRelease(const AInstall: TWindowsHookInstall): Boolean;
begin
  if AInstall.Kind = TWindowsHookKind.Hook then
  begin
    Result := (AInstall.Handle = '') or ((AInstall.Routine <> nil) and
      IsLocal(AInstall.Routine, AInstall.Handle, True));
  end
  else
  begin
    Result := ((AInstall.Routine <> nil) and IsLocal(AInstall.Routine, RootName(AInstall.Window), False)) or
      OwnsControl(AInstall);
  end;
end;

// Befund 3 an der Stelle, die einsetzt.
procedure TWindowsHookScan.CheckRelease(const AInstall: TWindowsHookInstall);
var
  mNode: TSyntaxNode;
  mOldNames: TArray<string>;
  mUnloads: Boolean;
begin
  mOldNames := OldNamesOf(AInstall);
  if ((AInstall.Routine <> nil) and Releases(AInstall.Routine, AInstall, mOldNames)) or NeedsNoRelease(AInstall) then
  begin
    Exit;
  end;
  for mNode in TeardownNodes do
  begin
    if Releases(mNode, AInstall, mOldNames) then
    begin
      Exit;
    end;
  end;
  mUnloads := InIde or (FContext.Application = TApplicationKind.Library_);
  if AInstall.Kind = TWindowsHookKind.Hook then
  begin
    FReport.Add(NodeRange(AInstall.Node), cTexts[TWindowsHookText.NotUnhooked].Fmt([AInstall.Handle,
      OwnerText(AInstall), Choice(mUnloads, TWindowsHookText.HookUnloaded, TWindowsHookText.HookAlive)]),
      TRuleConfidence.Medium);
  end
  else
  begin
    FReport.Add(NodeRange(AInstall.Node), cTexts[TWindowsHookText.NotRestored].Fmt([AInstall.Handle,
      OwnerText(AInstall), Choice(mUnloads, TWindowsHookText.WindowUnloaded, TWindowsHookText.WindowAlive)]),
      TRuleConfidence.Medium);
  end;
end;

procedure TWindowsHookScan.Run;
var
  mInstall: TWindowsHookInstall;
begin
  CollectOldNames;
  CollectInstances;
  FForwards := TMessageForwards.Create(FRoutines, FRiskScan, FOldNames);
  FInstalls := nil;
  FContext.Tree.Root.Walk(
    function(ANode: TSyntaxNode): Boolean
    begin
      Result := True;
      CollectInstall(ANode);
    end);
  for mInstall in FInstalls do
  begin
    CheckProc(mInstall);
    CheckRelease(mInstall);
  end;
end;

{ TWindowsHookUnsafeRule }

function TWindowsHookUnsafeRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('windows-hook-unsafe', TRuleSeverity.Warning, cTexts[TWindowsHookText.Title].Text);
end;

procedure TWindowsHookUnsafeRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TWindowsHookScan;
begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  mScan := TWindowsHookScan.Create(AContext, AReport);
  try
    mScan.Run;
  finally
    mScan.Free;
  end;
end;

procedure RegisterWindowsHookRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TWindowsHookUnsafeRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.OpenTools.WindowsHook', cTexts);

end.
