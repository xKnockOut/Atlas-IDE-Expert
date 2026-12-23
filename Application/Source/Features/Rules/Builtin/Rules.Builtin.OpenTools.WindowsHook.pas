/// <summary>Regel windows-hook-unsafe: Hook- und Fensterprozeduren ohne Exception-Grenze, ohne Weiterleitung oder
/// ohne Abbau.</summary>
/// <remarks>
/// Prüfregel windows-hook-unsafe (#4011, eigene Registrierung über RegisterWindowsHookRules). Eingesetzte Prozeduren:
///   - Hook-Prozeduren, deren Adresse an SetWindowsHookEx(A|W) geht,
///   - Fensterprozeduren aus SetWindowLong(Ptr)(A|W)(Fenster, GWL(P)_WNDPROC, …) (auch über MakeObjectInstance),
///   - Methoden, die einer WindowProc eines fremden Steuerelements zugewiesen werden (FEdit.WindowProc := …);
///     WindowProc := … am eigenen Objekt und überschriebene WndProc-Methoden bleiben still.
/// Befunde:
///   1. ohne Grenze: Die Hook- bzw. rohe Fensterprozedur kann werfen (Bewertung wie ota-entry-without-guard, Unit
///      OpenTools.ThrowRisk) außerhalb eines try … except, das alles fängt, und außerhalb einer Schutzroutine aus
///      "guards". Nicht bei WindowProc: Die VCL fängt Ausnahmen daraus in TWinControl.MainWndProc.
///      Korrektur: Rumpf an die erste Schutzroutine übergeben bzw. in try … except mit Meldung legen.
///   2. Kette unterbrochen: Die Prozedur ruft auf keinem Weg weiter (Hook: CallNextHookEx; Fenster: die gemerkte
///      alte Prozedur, CallWindowProc, DefWindowProc, DefaultHandler, Dispatch, inherited oder die Weitergabe des
///      var-Nachrichtenparameters an eine andere Routine). Gezielt verschluckte Nachrichten (Exit(1) in einem Zweig)
///      bleiben still, solange ein anderer Weg weiterleitet.
///   3. nicht gelöst: Das Handle aus SetWindowsHookEx landet in einem Feld oder einer Unit-Variablen und wird beim
///      Abbau nicht mit UnhookWindowsHookEx gelöst; ebenso eine Fensterprozedur, die beim Abbau nicht auf die
///      gemerkte zurückgesetzt wird. Abbau sind Destroy, BeforeDestruction, finalization, finally-Blöcke und Routinen
///      aus der Option "teardown", samt der Routinen der Unit, die sie (bis vier Ebenen tief) aufrufen. Still bleibt,
///      was dieselbe Routine wieder löst (try … finally UnhookWindowsHookEx), Handles und Steuerelemente in lokalen
///      Variablen. In Programmen und Bibliotheken (.dpr) zählt der Hauptblock mit zum Abbau: Er reicht bis zum Ende.
/// </remarks>
unit Rules.Builtin.OpenTools.WindowsHook;

interface

uses
  Rules.Contract,
  Rules.Registry;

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
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Common.Semantics.Ancestry,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Configuration.Contract,
  Rules.Derived,
  Rules.Trees,
  Rules.Builtin.Concurrency.Syntax,
  Rules.Builtin.Flow.Shared,
  Rules.Builtin.Unused.Shared,
  Rules.Builtin.OpenTools.ThrowRisk;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen.</summary>
  TWindowsHookText = (Title, KindHook, KindWindow, EscapesCall, EscapesRaise, EscapesAs, ChainHook, ChainWindow,
    NotUnhooked, NotRestored);

  /// <summary>Art der eingesetzten Prozedur.</summary>
  TWindowsHookKind = (Hook, RawWindow, VclWindow);

const
  cTexts: array[TWindowsHookText] of TAtlasText = (
    (De: 'Hook- oder Fensterprozedur ohne Grenze, Weiterleitung oder Abbau';
     En: 'Hook or window procedure without boundary, forwarding or teardown'),
    (De: 'Hook-Prozedur'; En: 'Hook procedure'),
    (De: 'Fensterprozedur'; En: 'Window procedure'),
    (De: '%0:s „%1:s“ (%2:s) ruft „%3:s“ außerhalb einer Exception-Grenze; eine Ausnahme läuft durch Windows ' +
      'zurück und kann die IDE beenden.';
     En: '%0:s "%1:s" (%2:s) calls "%3:s" outside an exception boundary; an exception runs back through Windows ' +
      'and can terminate the IDE.'),
    (De: '%0:s „%1:s“ (%2:s) löst außerhalb einer Exception-Grenze eine Ausnahme aus (raise); sie läuft durch ' +
      'Windows zurück und kann die IDE beenden.';
     En: '%0:s "%1:s" (%2:s) raises an exception outside an exception boundary; it runs back through Windows and ' +
      'can terminate the IDE.'),
    (De: '%0:s „%1:s“ (%2:s) wandelt außerhalb einer Exception-Grenze mit as um; eine fehlschlagende Umwandlung ' +
      'läuft durch Windows zurück und kann die IDE beenden.';
     En: '%0:s "%1:s" (%2:s) casts with as outside an exception boundary; a failing cast runs back through ' +
      'Windows and can terminate the IDE.'),
    (De: 'Hook-Prozedur „%s“ ruft CallNextHookEx auf keinem Weg; andere Hooks der IDE bekommen die Nachricht nicht.';
     En: 'Hook procedure "%s" calls CallNextHookEx on no path; other hooks of the IDE do not get the message.'),
    (De: 'Fensterprozedur „%s“ gibt die Nachricht auf keinem Weg weiter (alte Fensterprozedur, CallWindowProc, ' +
      'DefWindowProc oder inherited); das Fenster und andere Erweiterungen bekommen sie nicht.';
     En: 'Window procedure "%s" passes the message on on no path (old window procedure, CallWindowProc, ' +
      'DefWindowProc or inherited); the window and other extensions do not get it.'),
    (De: 'Hook „%0:s“ aus SetWindowsHookEx wird beim Abbau von %1:s (Destruktor, BeforeDestruction, finalization) ' +
      'nicht mit UnhookWindowsHookEx gelöst; nach dem Entladen springt Windows in freigegebenen Speicher.';
     En: 'Hook "%0:s" from SetWindowsHookEx is not released with UnhookWindowsHookEx on teardown of %1:s ' +
      '(destructor, BeforeDestruction, finalization); after unloading, Windows jumps into freed memory.'),
    (De: 'Fensterprozedur von „%0:s“ wird beim Abbau von %1:s (Destruktor, BeforeDestruction, finalization) nicht ' +
      'zurückgesetzt; nach dem Entladen ruft Windows freigegebenen Code.';
     En: 'The window procedure of "%0:s" is not restored on teardown of %1:s (destructor, BeforeDestruction, ' +
      'finalization); after unloading, Windows calls freed code.'));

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
  /// <summary>Weiterleitungen, die selbst nicht werfen (für die Bewertung "kann werfen").</summary>
  cSafeForwards: array[0..6] of string = ('CallNextHookEx', 'CallWindowProc', 'CallWindowProcA', 'CallWindowProcW',
    'DefWindowProc', 'DefWindowProcA', 'DefWindowProcW');
  cTeardownMethods: array[0..1] of string = ('Destroy', 'BeforeDestruction');
  /// <summary>Wie tief die Abbau-Suche Aufrufen von Routinen der Unit folgt.</summary>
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

type
  /// <summary>Ein Lauf der Regel über eine Unit.</summary>
  TWindowsHookScan = class
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FRoutines: TArray<TSyntaxNode>;
    FAncestry: TAncestry;
    FRiskScan: TThrowRiskScan;
    FTeardownOption: TArray<string>;
    /// <summary>Variablen, in denen eine alte Fensterprozedur liegt (FOld := X.WindowProc).</summary>
    FOldNames: TArray<string>;
    FInstalls: TArray<TWindowsHookInstall>;
    /// <summary>Schon geprüfte Prozeduren (Befunde 1 und 2 je Prozedur einmal).</summary>
    FChecked: TArray<TSyntaxNode>;
    /// <summary>Abbau-Routinen samt finalization, beim ersten Bedarf berechnet.</summary>
    FTeardown: TArray<TSyntaxNode>;
    FTeardownReady: Boolean;
    /// <summary>Quelltext von ANode ohne Leerzeichen.</summary>
    function TargetText(ANode: TSyntaxNode): string;
    /// <summary>SetWindowLong(Ptr) bzw. GetWindowLong(Ptr) mit dem Index GWL(P)_WNDPROC?</summary>
    function IsWndProcCall(ANode: TSyntaxNode): Boolean;
    /// <summary>Sammelt die Variablen, in denen eine alte Fensterprozedur liegt (FOldNames).</summary>
    procedure CollectOldNames;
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
    /// <summary>Routine der Unit AClass.AName, sonst die freie Routine AName; nil ohne.</summary>
    function FindRoutine(const AClass, AName: string): TSyntaxNode;
    /// <summary>Destroy, BeforeDestruction oder eine Routine aus der Option teardown?</summary>
    function IsTeardownStart(ARoutine: TSyntaxNode): Boolean;
    /// <summary>Routinen der Unit, die ANode direkt aufruft (Name, Self.Name; Klasse der umgebenden Routine
    /// zuerst).</summary>
    function CalledRoutines(ANode: TSyntaxNode): TArray<TSyntaxNode>;
    /// <summary>Abbau-Routinen, finalization, finally-Blöcke und die von dort aufgerufenen Routinen der Unit.
    /// </summary>
    function TeardownNodes: TArray<TSyntaxNode>;
    /// <summary>Löst ARoot den Hook bzw. setzt die alte Fensterprozedur zurück?</summary>
    function Releases(ARoot: TSyntaxNode; const AInstall: TWindowsHookInstall): Boolean;
    /// <summary>Ist AName in ARoutine als lokale oder Inline-Variable (mit AWithParams auch als Parameter)
    /// deklariert?</summary>
    function IsLocal(ARoutine: TSyntaxNode; const AName: string; AWithParams: Boolean): Boolean;
    /// <summary>Name des ersten var-Parameters (die Nachricht einer TWndMethod); '' ohne.</summary>
    function MessageParam(ARoutine: TSyntaxNode): string;
    /// <summary>Leitet AProc die Nachricht auf irgendeinem Weg weiter?</summary>
    function Forwards(AProc: TSyntaxNode; AKind: TWindowsHookKind): Boolean;
    /// <summary>Befund 1: AProc lässt eine Ausnahme nach Windows durch.</summary>
    procedure CheckBoundary(AProc: TSyntaxNode; const AInstall: TWindowsHookInstall);
    /// <summary>Befunde 1 und 2 an der eingesetzten Prozedur, je Prozedur einmal.</summary>
    procedure CheckProc(const AInstall: TWindowsHookInstall);
    /// <summary>Klasse der einsetzenden Routine, sonst der Name der Unit.</summary>
    function OwnerText(const AInstall: TWindowsHookInstall): string;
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
    []), TArray<string>.Create(cSafeForwards[0], cSafeForwards[1], cSafeForwards[2], cSafeForwards[3],
    cSafeForwards[4], cSafeForwards[5], cSafeForwards[6]));
  FTeardownOption := TRuleOptions.Strings(FContext.Options, 'teardown', []);
end;

destructor TWindowsHookScan.Destroy;
begin
  FRiskScan.Free;
  FAncestry.Free;
  FRoutines := nil;
  FTeardownOption := nil;
  FOldNames := nil;
  FInstalls := nil;
  FChecked := nil;
  FTeardown := nil;
  inherited;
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

// Routine der Unit: AClass.AName, sonst die freie Routine AName.
function TWindowsHookScan.FindRoutine(const AClass, AName: string): TSyntaxNode;
var
  mRoutine: TSyntaxNode;
begin
  Result := nil;
  for mRoutine in FRoutines do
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
        mRoutine := FindRoutine(mClass, VariableName(mTarget));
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

// Löst ARoot den Hook bzw. setzt die alte Fensterprozedur zurück?
function TWindowsHookScan.Releases(ARoot: TSyntaxNode; const AInstall: TWindowsHookInstall): Boolean;
var
  mInstall: TWindowsHookInstall;
begin
  mInstall := AInstall;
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
          mHit := IsWndProcCall(ANode) and (ANode.ChildCount >= 4) and MatchText(LastName(ANode[3]), FOldNames);
      else
        mHit := (ANode.Kind = TSyntaxKind.AssignStatement) and (ANode.ChildCount = 2) and
          (ANode[0].Kind = TSyntaxKind.MemberAccess) and SameText(ANode[0].Name, cWindowProc) and
          MatchText(LastName(ANode[1]), FOldNames);
      end;
      if mHit then
      begin
        Result := TSyntaxSearchStep.Found;
      end;
    end) <> nil;
end;

function TWindowsHookScan.IsLocal(ARoutine: TSyntaxNode; const AName: string; AWithParams: Boolean): Boolean;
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
      else if (ANode.Kind in mKinds) and
        MatchText(AName, SplitString(StringReplace(ANode.Name, ' ', '', [rfReplaceAll]), ',')) then
      begin
        Result := TSyntaxSearchStep.Found;
      end;
    end) <> nil;
end;

// Name des ersten var-Parameters (die Nachricht einer TWndMethod); '' ohne.
function TWindowsHookScan.MessageParam(ARoutine: TSyntaxNode): string;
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

// Leitet AProc die Nachricht auf irgendeinem Weg weiter? Auch in anonymen Methoden (Schutzroutinen laufen sofort).
function TWindowsHookScan.Forwards(AProc: TSyntaxNode; AKind: TWindowsHookKind): Boolean;
var
  mBody: TSyntaxNode;
  mMessage: string;
begin
  mBody := AProc.FindChild(TSyntaxKind.Block);
  if mBody = nil then
  begin
    Exit(True);
  end;
  mMessage := MessageParam(AProc);
  Result := mBody.Search(
    function(ANode: TSyntaxNode): TSyntaxSearchStep
    var
      mIndex: Integer;
    begin
      Result := TSyntaxSearchStep.Descend;
      if AKind = TWindowsHookKind.Hook then
      begin
        if CallsAny(ANode, ['CallNextHookEx']) then
        begin
          Result := TSyntaxSearchStep.Found;
        end;
        Exit;
      end;
      if (ANode.Kind = TSyntaxKind.InheritedExpr) or CallsAny(ANode, cWindowForwards) or
        ((CallTarget(ANode) <> nil) and MatchText(LastName(CallTarget(ANode)), FOldNames)) then
      begin
        Exit(TSyntaxSearchStep.Found);
      end;
      // Weitergabe der Nachricht an eine andere Routine (CallOld(AMessage), FHandler(AMessage)).
      if (ANode.Kind = TSyntaxKind.Call) and (mMessage <> '') then
      begin
        for mIndex := 1 to ANode.ChildCount - 1 do
        begin
          if (ANode[mIndex].Kind = TSyntaxKind.Identifier) and SameText(ANode[mIndex].Name, mMessage) then
          begin
            Exit(TSyntaxSearchStep.Found);
          end;
        end;
      end;
    end) <> nil;
end;

procedure TWindowsHookScan.CheckBoundary(AProc: TSyntaxNode; const AInstall: TWindowsHookInstall);
var
  mKind, mName: string;
begin
  if FRiskScan.Escaping(AProc) = nil then
  begin
    Exit;
  end;
  if AInstall.Kind = TWindowsHookKind.Hook then
  begin
    mKind := cTexts[TWindowsHookText.KindHook].Text;
  end
  else
  begin
    mKind := cTexts[TWindowsHookText.KindWindow].Text;
  end;
  mName := MethodPart(AProc.Name);
  case FRiskScan.Risk of
    TThrowRisk.Raising:
      FReport.Add(HeaderNameRange(FContext, AProc), cTexts[TWindowsHookText.EscapesRaise].Fmt([mKind, mName,
        AInstall.TypeText]), TRuleConfidence.Medium, FRiskScan.Fixes(AProc));
    TThrowRisk.AsCast:
      FReport.Add(HeaderNameRange(FContext, AProc), cTexts[TWindowsHookText.EscapesAs].Fmt([mKind, mName,
        AInstall.TypeText]), TRuleConfidence.Medium, FRiskScan.Fixes(AProc));
  else
    FReport.Add(HeaderNameRange(FContext, AProc), cTexts[TWindowsHookText.EscapesCall].Fmt([mKind, mName,
      AInstall.TypeText, FRiskScan.RiskText]), TRuleConfidence.Medium, FRiskScan.Fixes(AProc));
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
  mProc := FindRoutine(mClass, AInstall.ProcName);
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
  if Forwards(mProc, AInstall.Kind) then
  begin
    Exit;
  end;
  if AInstall.Kind = TWindowsHookKind.Hook then
  begin
    FReport.Add(HeaderNameRange(FContext, mProc), cTexts[TWindowsHookText.ChainHook].Fmt([MethodPart(mProc.Name)]),
      TRuleConfidence.Medium);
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

// Befund 3 an der Stelle, die einsetzt.
procedure TWindowsHookScan.CheckRelease(const AInstall: TWindowsHookInstall);
var
  mNode: TSyntaxNode;
begin
  if (AInstall.Routine <> nil) and Releases(AInstall.Routine, AInstall) then
  begin
    Exit;
  end;
  // Handle bzw. Steuerelement lebt nur in der Routine (lokale Variable): kein Abbau nötig.
  if (AInstall.Kind = TWindowsHookKind.Hook) and ((AInstall.Handle = '') or
    ((AInstall.Routine <> nil) and IsLocal(AInstall.Routine, AInstall.Handle, True))) then
  begin
    Exit;
  end;
  if (AInstall.Kind <> TWindowsHookKind.Hook) and (AInstall.Routine <> nil) and
    IsLocal(AInstall.Routine, RootName(AInstall.Window), False) then
  begin
    Exit;
  end;
  for mNode in TeardownNodes do
  begin
    if Releases(mNode, AInstall) then
    begin
      Exit;
    end;
  end;
  if AInstall.Kind = TWindowsHookKind.Hook then
  begin
    FReport.Add(NodeRange(AInstall.Node), cTexts[TWindowsHookText.NotUnhooked].Fmt([AInstall.Handle,
      OwnerText(AInstall)]), TRuleConfidence.Medium);
  end
  else
  begin
    FReport.Add(NodeRange(AInstall.Node), cTexts[TWindowsHookText.NotRestored].Fmt([AInstall.Handle,
      OwnerText(AInstall)]), TRuleConfidence.Medium);
  end;
end;

procedure TWindowsHookScan.Run;
var
  mInstall: TWindowsHookInstall;
begin
  CollectOldNames;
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
  TAtlasTextTables.Add('Rules.Builtin.OpenTools.WindowsHook', cTexts);

end.
