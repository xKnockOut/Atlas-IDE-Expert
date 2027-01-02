/// <summary>Regel field-lock-inconsistent: Feld mal unter einer Sperre, mal ohne sie geschrieben bzw. gelesen.
/// </summary>
/// <remarks>
/// Prüfregel field-lock-inconsistent (#3920; Teil von Rules.Internals.Builtin.Concurrency, dort registriert): Ein Feld wird in
/// Methoden seiner Klasse an mindestens zwei Stellen unter derselben Sperre geschrieben, an einer anderen Stelle aber
/// ohne Sperre. Gemeldet wird die ungeschützte Stelle. Hat das Feld einen Referenztyp, zählt auch eine ungeschützte
/// Lesestelle: ein anderer Thread kann das Objekt, den String oder das Array dazwischen ersetzen oder freigeben.
/// Referenztypen sind Strings, Variants, dynamische Arrays, Interfaces (IName), Klassen der Unit und gängige Klassen
/// der RTL (TList, TStringList, TDictionary&lt;K, V> …); Werttypen und unbekannte Typen zählen nur beim Schreiben.
///
/// Als Sperre gelten TMonitor.Enter/Exit(X), X.Enter/Leave bzw. X.Enter/Exit (TCriticalSection, TSpinLock),
/// X.Acquire/Release, X.BeginRead/EndRead und X.BeginWrite/EndWrite (TMultiReadExclusiveWriteSynchronizer,
/// TLightweightMREW), X.Lock/Unlock und EnterCriticalSection/LeaveCriticalSection(X) sowie weitere Paare aus der
/// Option "lockPairs" (als X.M und als Routine M(X)); die Sperre heißt nach X. Methoden der Klasse ohne Argumente,
/// deren Rumpf nur X sperrt oder freigibt (Lock ruft FLock.Enter, Unlock ruft FLock.Leave), zählen selbst als Sperre
/// von X. Sonst ist M ohne Empfänger dasselbe wie Self.M. Ein mit TAtlasSharedLock.New angelegtes Sperrobjekt wird über
/// TMonitor gesperrt und zählt damit ebenso. Der Bereich reicht von der Sperre bis zur Freigabe in derselben
/// Anweisungsliste oder im finally eines folgenden try. Verschachtelte Sperren gelten nebeneinander: Wer die innere
/// löst, hält die äußere noch, und eine Stelle unter zwei Sperren zählt für beide. "if not TryEnter(X) then Exit"
/// sperrt ab dort, "if TryEnter(X) then …" den then-Teil (auch TryAcquire, TMonitor.Enter(X, Timeout) und mit and
/// verknüpft).
///
/// Schreibstellen sind Zuweisungen und die eingebauten Routinen, die ihr Argument ändern (Inc, Dec, SetLength, Include,
/// Exclude, FreeAndNil, Insert, Delete). Eine Unit, die nirgends eine Sperre setzt, prüft die Regel nicht weiter.
///
/// Konstruktoren, Destruktoren, AfterConstruction und BeforeDestruction zählen nicht (noch bzw. kein anderer Thread),
/// ebenso wenig ungeschützte Stellen in privaten und geschützten Methoden, die nur sie aufrufen (Create ruft Init). Wer
/// eine solche Methode sonst erreichen kann, hebt das auf: ein Aufruf aus anderen Methoden, die Methode als Wert
/// (OnTimer := Init), eine anonyme Methode, eine lokale Routine einer anderen Methode, eine Property, eine öffentliche
/// Überladung, die Direktive message oder override und ein Interface, das die Methode umsetzt. virtual und dynamic
/// allein zählen nicht: Von außen ruft eine solche Methode nur, wer auch eine geschützte ohne sie rufen dürfte. Lokale
/// Routinen des Konstruktors gehören zu ihm.
/// Eine private oder geschützte (protected) Methode, die in der Klasse aufgerufen wird und deren Aufrufe alle unter
/// derselben Sperre stehen, gilt als geschützt – auch über weitere solche Methoden (AppendLine unter der Sperre ruft
/// WriteLocked); die Kette ist durch die Zahl dieser Methoden begrenzt. Selbstaufrufe, Aufrufe aus Konstruktor und
/// Destruktor und solche aus lokalen Routinen (deren Sperren kennt die Regel nicht) entscheiden dabei nichts, Zyklen
/// über mehrere Methoden erben nichts. Als Aufruf zählt jede Nennung ohne Empfänger oder über Self, auch im Ausdruck (X
/// := M(…)); eine Nennung in einer anonymen Methode zählt als Aufruf ohne Sperre, auch im Konstruktor. Öffentliche
/// Methoden (auch nur eine Überladung), solche, die eine öffentliche Property liest oder schreibt, Nachrichtenmethoden
/// und Umsetzungen eines Interfaces erben nie: ihre Aufrufer außerhalb der Unit sieht die Regel nicht. Ebenso wenig
/// sieht sie Aufrufe über andere Empfänger (X.M) und Aufrufe aus abgeleiteten Klassen anderer Units; eine geschützte
/// Methode, die nur dort ohne Sperre aufgerufen wird, bleibt still.
/// Ein Feld mit dem Kommentar "// lock-free: &lt;Grund>" an seiner Deklaration bleibt still. Zugriffe in anonymen
/// Methoden und lokalen Routinen werden nicht betrachtet (sie laufen woanders bzw. später).
/// </remarks>
unit Rules.Internals.Builtin.Concurrency.FieldLock;

interface

uses
  Rules.Contract;

type
  TFieldLockInconsistentRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Severity.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.Ancestry,
  Rules.Internals.Builtin.Concurrency.Syntax,
  Rules.Internals.Builtin.Concurrency.Threads.Shared,
  Atlas.Common.Localization.Texts,
  Rules.Internals.Derived,
  Rules.Internals.ManagedTypes,
  Rules.Internals.Trees;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen.</summary>
  TFieldLockText = (Title, Unguarded, UnguardedRead);

const
  cTexts: array[TFieldLockText] of TAtlasText = (
    (De: 'Feld meist unter Sperre geschrieben, hier ohne'; En: 'Field mostly written under a lock, here without'),
    (De: '%0:s wird an %1:d Stellen unter %2:s geschrieben (%3:s), hier ohne Sperre. Andere Threads können den ' +
      'Wert gleichzeitig ändern.';
     En: '%0:s is written at %1:d places under %2:s (%3:s), here without a lock. Other threads can change the ' +
      'value at the same time.'),
    (De: '%0:s wird an %1:d Stellen unter %2:s geschrieben (%3:s), hier ohne Sperre gelesen. Ein anderer Thread ' +
      'kann den Wert gleichzeitig ersetzen oder freigeben.';
     En: '%0:s is written at %1:d places under %2:s (%3:s), here read without a lock. Another thread can replace ' +
      'or free the value at the same time.'));

{$SCOPEDENUMS OFF}

const
  /// <summary>Methoden, in denen noch bzw. kein anderer Thread auf das Objekt zugreift.</summary>
  cLifetimeMethods: array[0..1] of string = ('AfterConstruction', 'BeforeDestruction');
  cLockFreeMarker = 'lock-free:';
  /// <summary>Methoden, die eine Sperre zu setzen versuchen ("if not X.TryEnter then Exit;").</summary>
  cTryAcquires: array[0..1] of string = ('TryEnter', 'TryAcquire');
  /// <summary>Kinder des Aufrufs TMonitor.Enter(X, Timeout): Ziel und zwei Argumente.</summary>
  cTimedEnterChildren = 3;
  /// <summary>Eingebaute Routinen, die ihr erstes Argument ändern.</summary>
  cFirstArgumentWriters: array[0..5] of string = ('Inc', 'Dec', 'SetLength', 'Include', 'Exclude', 'FreeAndNil');
  /// <summary>Kinder des Aufrufs von Insert(Quelle, Ziel, Index) bzw. Delete(Ziel, Index, Anzahl): Ziel und drei
  /// Argumente. Gleichnamige Methoden von Listen haben weniger.</summary>
  cEditCallChildren = 4;
  /// <summary>Klassen der RTL, deren Felder Referenzen sind (auch generisch: TList&lt;T>).</summary>
  cReferenceClasses: array[0..16] of string = ('TObject', 'TList', 'TObjectList', 'TStringList', 'TStrings',
    'TStream', 'TMemoryStream', 'TThread', 'TComponent', 'TDictionary', 'TObjectDictionary', 'TQueue', 'TStack',
    'TObjectQueue', 'TObjectStack', 'TThreadList', 'TInterfaceList');

type
  /// <summary>Methode der Klasse ohne Argumente, deren Rumpf nur die Sperre Lock setzt (Acquires) oder löst.</summary>
  TLockWrapper = record
    Method: string;
    Lock: string;
    Acquires: Boolean;
  end;

  /// <summary>Methoden und Routinen, die eine Sperre setzen bzw. lösen: eingebaute und aus "lockPairs".</summary>
  TLockMethods = record
    Acquire: TArray<string>;
    Release: TArray<string>;
    AcquireRoutines: TArray<string>;
    ReleaseRoutines: TArray<string>;
    /// <summary>Zeichenflächen der Unit: C.Lock schützt nur das Gerät von C, keine Felder.</summary>
    Canvases: TArray<string>;
    /// <summary>Eigene Sperrmethoden der geprüften Klasse.</summary>
    Wrappers: TArray<TLockWrapper>;
  end;

  /// <summary>Schreib- oder Lesestelle eines Felds in einer Methode; Statement: Anweisung einer Schreibstelle.
  /// </summary>
  TFieldAccess = record
    Field: string;
    Method: string;
    Node: TSyntaxNode;
    Statement: TSyntaxNode;
    /// <summary>In der Methode selbst gehaltene Sperren, die äußerste zuerst.</summary>
    Locks: TArray<string>;
  end;

  /// <summary>Aufruf einer Methode derselben Klasse (ohne Empfänger oder über Self, auch im Ausdruck).</summary>
  TSelfCall = record
    Caller: string;
    Locks: TArray<string>;
    /// <summary>Läuft sofort im Aufrufer: kein Methodenwert und nicht in einer anonymen Methode oder lokalen Routine.
    /// </summary>
    Immediate: Boolean;
    /// <summary>Steht selbst in Konstruktor, Destruktor, AfterConstruction oder BeforeDestruction.</summary>
    InLifetimeMethod: Boolean;
    /// <summary>Steht in einer lokalen Routine: Unter welchen Sperren sie läuft, ist nicht bekannt.</summary>
    InLocalRoutine: Boolean;
  end;

  /// <summary>Knoten mit den Sperren, unter denen er steht, die äußerste zuerst.</summary>
  TLockedNode = record
    Node: TSyntaxNode;
    Locks: TArray<string>;
  end;

  /// <summary>Was die Klassendeklaration über einen Methodennamen sagt, für alle Überladungen zusammen.</summary>
  TMethodTraits = record
    /// <summary>Von außen erreichbar: öffentliche Überladung oder in einer Property genannt.</summary>
    Exposed: Boolean;
    /// <summary>Funktion ohne Parameter: Ihr Name allein ist im Ausdruck schon der Aufruf.</summary>
    PlainFunction: Boolean;
    /// <summary>Aufrufer außerhalb der Unit erreichen sie ohne Sperre: öffentliche Überladung, öffentliche Property,
    /// message oder Umsetzung eines Interfaces.</summary>
    CalledFromOutside: Boolean;
  end;

  /// <summary>Aufrufe der Methoden einer Klasse untereinander und was daraus für ihre privaten und geschützten Methoden
  /// folgt: stets gehaltene Sperren der Aufrufer oder Aufrufe nur aus Konstruktor und Destruktor.</summary>
  TSelfCallGraph = class
  private
    /// <summary>Aufrufe je aufgerufener Methode (Schlüssel in Kleinbuchstaben).</summary>
    FCalls: TObjectDictionary<string, TList<TSelfCall>>;
    /// <summary>Sperren, unter denen eine private oder geschützte Methode stets aufgerufen wird (Schlüssel in
    /// Kleinbuchstaben).</summary>
    FInherited: TDictionary<string, TArray<string>>;
    /// <summary>Methoden, die nur Konstruktor, Destruktor und Verwandte erreichen (Schlüssel in Kleinbuchstaben).
    /// </summary>
    FLifetime: TDictionary<string, Boolean>;
    /// <summary>Kommt der Aufruf ACall aus Konstruktor, Destruktor oder einer Methode, die nur sie erreichen?</summary>
    function FromLifetime(const ACall: TSelfCall): Boolean;
    /// <summary>Erreichen nur Konstruktor, Destruktor und Verwandte die Methode AMethod?</summary>
    function OnlyLifetimeCalls(const AMethod: string): Boolean;
    /// <summary>Sperren, die jeder Aufruf von AMethod in der Klasse hält; leer ohne Aufruf.</summary>
    function UniformCallLocks(const AMethod: string): TArray<string>;
  public
    /// <summary>Legt einen Graphen ohne Aufrufe an.</summary>
    constructor Create;
    /// <summary>Gibt die Aufrufe frei.</summary>
    destructor Destroy; override;
    /// <summary>Merkt ACall als Aufruf der Methode ACallee.</summary>
    procedure Add(const ACallee: string; const ACall: TSelfCall);
    /// <summary>Sucht unter AMethods die Methoden, die nur Konstruktor, Destruktor und Verwandte erreichen.</summary>
    procedure FindLifetimeMethods(const AMethods: TArray<string>);
    /// <summary>Vererbt den Methoden AHidden die Sperren, die alle ihre Aufrufer halten.</summary>
    procedure InheritLocks(const AHidden: TArray<string>);
    /// <summary>Geerbte Sperren der Methode AMethod; leer ohne.</summary>
    function InheritedLocks(const AMethod: string): TArray<string>;
    /// <summary>Hat FindLifetimeMethods die Methode AMethod gefunden?</summary>
    function IsLifetimeOnly(const AMethod: string): Boolean;
  end;

  /// <summary>Ein Lauf der Regel über eine Klasse der Unit.</summary>
  TFieldLockScan = class
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FClassName: string;
    FLocks: TLockMethods;
    FClassNames: TArray<string>;
    FTypes: TManagedTypes;
    /// <summary>Felder in der Reihenfolge ihrer Deklaration.</summary>
    FFields: TArray<string>;
    /// <summary>Je Feld (Schlüssel in Kleinbuchstaben): Referenztyp? Dann zählen auch ungeschützte Lesestellen.
    /// </summary>
    FReferenceTypes: TDictionary<string, Boolean>;
    /// <summary>Private und geschützte Methoden: nur sie können die Sperre ihrer Aufrufer erben.</summary>
    FHidden: TArray<string>;
    /// <summary>Namen (klein) der Methoden aus den Interfaces der Klasse und der Ziele ihrer Methodenzuordnungen.
    /// </summary>
    FInterfaceMethods: TDictionary<string, Boolean>;
    /// <summary>Alle Methoden der Klasse (Schlüssel in Kleinbuchstaben).</summary>
    FMethods: TDictionary<string, TMethodTraits>;
    /// <summary>Schreibstellen je Feld (Schlüssel in Kleinbuchstaben).</summary>
    FWrites: TObjectDictionary<string, TList<TFieldAccess>>;
    /// <summary>Lesestellen je Feld (Schlüssel in Kleinbuchstaben).</summary>
    FReads: TObjectDictionary<string, TList<TFieldAccess>>;
    FWriteTargets: TDictionary<TSyntaxNode, Boolean>;
    FCalls: TSelfCallGraph;
    /// <summary>Schon gefragte Namen der Routine, die gerade gelesen wird (Kleinbuchstaben): lokale Variable?</summary>
    FLocalNames: TDictionary<string, Boolean>;
    procedure ReadClass(AClass: TSyntaxNode);
    /// <summary>Füllt FInterfaceMethods aus den Interfaces, die AClass nennt, samt deren Vorfahren; aus der Unit oder
    /// dem Index.</summary>
    procedure ReadInterfaceMethods(AClass: TSyntaxNode);
    /// <summary>Merkt die Methode ARoutine als eigene Sperrmethode, wenn ihr Rumpf nur eine Sperre setzt oder löst.
    /// </summary>
    procedure AddLockWrapper(ARoutine: TSyntaxNode);
    /// <summary>Merkt die Methode AHeader der Klassendeklaration; AHidden: privat oder geschützt.</summary>
    procedure AddMethod(AHeader: TSyntaxNode; AHidden: Boolean);
    /// <summary>Merkt Methoden, die die Property AProperty nennt (read, write, stored), als von außen erreichbar.
    /// </summary>
    procedure ExposeAccessors(AProperty: TSyntaxNode; AHidden: Boolean);
    /// <summary>Merkt das Feld AField (ohne "lock-free:"), bei Referenztyp auch für Lesestellen.</summary>
    procedure AddField(AField: TSyntaxNode);
    /// <summary>Ist ATypeName ein Referenztyp (String, Variant, dynamisches Array, Interface, Klasse)?</summary>
    function IsReferenceType(const ATypeName: string): Boolean;
    function MarkedLockFree(AField: TSyntaxNode): Boolean;
    procedure ScanRoutine(ARoutine: TSyntaxNode);
    /// <summary>Merkt nur die Aufrufe im Konstruktor, Destruktor usw. ARoutine: Seine Schreibstellen zählen nicht.
    /// </summary>
    procedure ScanLifetimeCalls(ARoutine: TSyntaxNode);
    /// <summary>Verdeckt eine lokale Variable oder ein Parameter von ARoutine den Namen AName? Geht je Name einmal
    /// durch die Routine.</summary>
    function IsLocalName(ARoutine: TSyntaxNode; const AName: string): Boolean;
    procedure ScanStatement(ARoutine: TSyntaxNode; const AEntry: TLockedNode);
    /// <summary>Merkt ATarget in der Anweisung AStatement als Schreibstelle, wenn es ein Feld der Klasse ist.</summary>
    procedure AddWrite(ARoutine, AStatement, ATarget: TSyntaxNode; const ALocks: TArray<string>);
    /// <summary>Argument, das der Aufruf ACall einer eingebauten Routine ändert (SetLength, Include …); nil ohne.
    /// </summary>
    function ChangedArgument(const ACall: TMethodCall): TSyntaxNode;
    /// <summary>Merkt ANode als Lesestelle, wenn es ein Feld mit Referenztyp und kein Schreibziel ist.</summary>
    procedure AddRead(ARoutine, ANode: TSyntaxNode; const ALocks: TArray<string>);
    /// <summary>Merkt ANode (M oder Self.M), wenn es eine Methode der Klasse nennt, als Aufruf mit den Angaben ACall
    /// (Sperren, Art).</summary>
    procedure AddSelfCall(ARoutine, ANode: TSyntaxNode; ACall: TSelfCall);
    /// <summary>Ruft die Nennung ANode einer Methode der Klasse sie auf, statt sie als Wert weiterzugeben?</summary>
    function IsInvocation(ANode: TSyntaxNode): Boolean;
    /// <summary>Merkt Aufrufe in der anonymen Methode bzw. lokalen Routine ANested als Aufrufe ohne Sperre;
    /// AInLifetimeMethod: ARoutine ist Konstruktor, Destruktor usw.</summary>
    procedure AddNestedCalls(ARoutine, ANested: TSyntaxNode; AInLifetimeMethod: Boolean);
    /// <summary>Sperren der Stelle AAccess ohne Doppelte, auch über die Aufrufer geerbte.</summary>
    function AccessLocks(const AAccess: TFieldAccess): TArray<string>;
    /// <summary>Kann ein anderer Thread die Stelle AAccess ohne Sperre erreichen?</summary>
    function IsUnguarded(const AAccess: TFieldAccess): Boolean;
    /// <summary>Liegt die Lesestelle ARead in einer ungeschützten der Schreibstellen AWrites ihres Felds?</summary>
    function InUnguardedWrite(const ARead: TFieldAccess; AWrites: TList<TFieldAccess>): Boolean;
    /// <summary>Häufigste Sperre der Schreibstellen AWrites eines Felds, mit der Zahl dieser Stellen in ACount.
    /// </summary>
    function MainLock(AWrites: TList<TFieldAccess>; out ACount: Integer): string;
    /// <summary>Methoden der Schreibstellen AWrites unter ALock, durch Komma getrennt.</summary>
    function LockedMethods(AWrites: TList<TFieldAccess>; const ALock: string): string;
    procedure ReportField(const AField: string);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport; const ALocks: TLockMethods;
      const AClassNames: TArray<string>);
    destructor Destroy; override;
    procedure Run(AClassDecl: TSyntaxNode; const ARoutines: TArray<TSyntaxNode>);
  end;

function LockedNode(ANode: TSyntaxNode; const ALocks: TArray<string>): TLockedNode;
begin
  Result.Node := ANode;
  Result.Locks := ALocks;
end;

/// <summary>Letzter Platz der Sperre ALock in ALocks; -1 ohne.</summary>
function LastIndexOfLock(const ALocks: TArray<string>; const ALock: string): Integer;
begin
  Result := High(ALocks);
  while (Result >= 0) and not SameText(ALocks[Result], ALock) do
  begin
    Dec(Result);
  end;
end;

/// <summary>ALocks ohne den letzten Eintrag ALock: Eine zweimal gesetzte Sperre gilt danach noch einmal.</summary>
function WithoutLock(const ALocks: TArray<string>; const ALock: string): TArray<string>;
var
  mFound: Integer;
begin
  mFound := LastIndexOfLock(ALocks, ALock);
  if mFound < 0 then
  begin
    Result := ALocks;
  end
  else
  begin
    Result := Copy(ALocks, 0, mFound) + Copy(ALocks, mFound + 1, High(ALocks) - mFound);
  end;
end;

/// <summary>Sperren aus ALocks und AOther, jede einmal.</summary>
function UnitedLocks(const ALocks, AOther: TArray<string>): TArray<string>;
var
  mLock: string;
begin
  Result := nil;
  for mLock in ALocks + AOther do
  begin
    if LastIndexOfLock(Result, mLock) < 0 then
    begin
      Result := Result + [mLock];
    end;
  end;
end;

/// <summary>Sperren aus ALocks, die auch in AOther stehen.</summary>
function CommonLocks(const ALocks, AOther: TArray<string>): TArray<string>;
var
  mLock: string;
begin
  Result := nil;
  for mLock in ALocks do
  begin
    if LastIndexOfLock(AOther, mLock) >= 0 then
    begin
      Result := Result + [mLock];
    end;
  end;
end;

/// <summary>Name der Sperre ohne "Self." und Leerraum.</summary>
function LockName(const AText: string; ANode: TSyntaxNode): string;
begin
  Result := StringReplace(SourceText(AText, ANode), ' ', '', [rfReplaceAll]);
  if StartsText('Self.', Result) then
  begin
    Result := Copy(Result, Length('Self.') + 1, MaxInt);
  end;
end;

/// <summary>Sperren der eingebauten Paare und der Paare APairs aus "lockPairs".</summary>
function LockMethods(const APairs: TArray<TArray<string>>): TLockMethods;
var
  mPair: TArray<string>;
begin
  Result.Canvases := nil;
  Result.Wrappers := nil;
  Result.Acquire := TArray<string>.Create('Enter', 'Acquire', 'BeginWrite', 'BeginRead', 'Lock');
  Result.Release := TArray<string>.Create('Leave', 'Exit', 'Release', 'EndWrite', 'EndRead', 'Unlock');
  Result.AcquireRoutines := TArray<string>.Create('EnterCriticalSection');
  Result.ReleaseRoutines := TArray<string>.Create('LeaveCriticalSection');
  for mPair in APairs do
  begin
    Result.Acquire := Result.Acquire + [mPair[0]];
    Result.Release := Result.Release + [mPair[1]];
    Result.AcquireRoutines := Result.AcquireRoutines + [mPair[0]];
    Result.ReleaseRoutines := Result.ReleaseRoutines + [mPair[1]];
  end;
end;

/// <summary>Ist der Empfänger AReceiver TMonitor, auch unit-qualifiziert (System.TMonitor)?</summary>
function IsMonitor(const AReceiver: string): Boolean;
begin
  // Der Vergleich über das Ende bleibt unter FPC gleich.
  Result := SameText(AReceiver, 'TMonitor') or EndsText('.TMonitor', AReceiver);
end;

/// <summary>Sperre, die der Aufruf ACall setzt (AMethods: Sperrmethoden) bzw. löst (Freigaben); '' sonst.
/// ARoutines: Routinen ohne Empfänger mit der Sperre als Argument (EnterCriticalSection).</summary>
function LockOfCall(const AText: string; const ACall: TMethodCall; const AMethods, ARoutines: array of string):
  string;
var
  mReceiver: string;
begin
  Result := '';
  if (ACall.Receiver = nil) and MatchText(ACall.Method, ARoutines) and (ACall.Call <> nil) and
    (ACall.Call.ChildCount = 2) then
  begin
    Exit(LockName(AText, ACall.Call[1]));
  end;
  if (ACall.Receiver = nil) or not MatchText(ACall.Method, AMethods) then
  begin
    Exit;
  end;
  mReceiver := LockName(AText, ACall.Receiver);
  if IsMonitor(mReceiver) then
  begin
    if (ACall.Call <> nil) and (ACall.Call.ChildCount >= 2) then
    begin
      Result := LockName(AText, ACall.Call[1]);
    end;
  end
  else
  begin
    Result := mReceiver;
  end;
end;

function LockOf(const AText: string; AStatement: TSyntaxNode; const AMethods, ARoutines: array of string): string;
var
  mCall: TMethodCall;
begin
  Result := '';
  if TryMethodCall(AStatement, mCall) then
  begin
    Result := LockOfCall(AText, mCall, AMethods, ARoutines);
  end;
end;

/// <summary>Namen der Variablen, Parameter und Felder unter ARoot, deren Typ eine Zeichenfläche ist (TCanvas,
/// TMetafileCanvas).</summary>
function CanvasNames(const AText: string; ARoot: TSyntaxNode): TArray<string>;
var
  mText: string;
  mNames: TArray<string>;
begin
  mText := AText;
  mNames := nil;
  ARoot.Walk(
    function(ANode: TSyntaxNode): Boolean
    var
      mType: TSyntaxNode;
      mName: string;
    begin
      Result := True;
      if ANode.Kind in [TSyntaxKind.Parameter, TSyntaxKind.VarDecl, TSyntaxKind.InlineVar, TSyntaxKind.Field] then
      begin
        mType := ANode.FindChild(TSyntaxKind.TypeReference);
        if (mType <> nil) and EndsText('Canvas', Trim(SourceText(mText, mType))) then
        begin
          for mName in ANode.Name.Split([',']) do
          begin
            mNames := mNames + [Trim(mName)];
          end;
        end;
      end;
    end);
  Result := mNames;
end;

/// <summary>Methode M der eigenen Klasse, die die Anweisung AStatement ohne Argumente ruft (M;, M();, Self.M;); ''
/// sonst.</summary>
function OwnCall(AStatement: TSyntaxNode): string;
var
  mTarget: TSyntaxNode;
begin
  Result := '';
  if (AStatement.Kind <> TSyntaxKind.CallStatement) or (AStatement.ChildCount = 0) then
  begin
    Exit;
  end;
  mTarget := AStatement[0];
  if (mTarget.Kind = TSyntaxKind.Call) and (mTarget.ChildCount = 1) then
  begin
    mTarget := mTarget[0];
  end;
  Result := VariableName(mTarget);
end;

/// <summary>Sperre, die AStatement über eine eigene Sperrmethode der Klasse setzt (AAcquires) bzw. löst, sonst 'Self'
/// für eine Methode aus AMethods ohne Empfänger; '' ohne.</summary>
function OwnLock(AStatement: TSyntaxNode; const ALocks: TLockMethods; AAcquires: Boolean;
  const AMethods: array of string): string;
var
  mMethod: string;
  mWrapper: TLockWrapper;
begin
  Result := '';
  mMethod := OwnCall(AStatement);
  // "Exit;" ohne Empfänger verlässt die Routine.
  if (mMethod = '') or SameText(mMethod, 'Exit') then
  begin
    Exit;
  end;
  for mWrapper in ALocks.Wrappers do
  begin
    if (mWrapper.Acquires = AAcquires) and SameText(mWrapper.Method, mMethod) then
    begin
      Exit(mWrapper.Lock);
    end;
  end;
  if MatchText(mMethod, AMethods) then
  begin
    Result := 'Self';
  end;
end;

function AcquiredLock(const AText: string; AStatement: TSyntaxNode; const ALocks: TLockMethods): string;
var
  mName: string;
begin
  Result := OwnLock(AStatement, ALocks, True, ALocks.Acquire);
  if Result <> '' then
  begin
    Exit;
  end;
  Result := LockOf(AText, AStatement, ALocks.Acquire, ALocks.AcquireRoutines);
  mName := Copy(Result, LastDelimiter('.', Result) + 1, MaxInt);
  if EndsText('Canvas', mName) or MatchText(mName, ALocks.Canvases) then
  begin
    Result := '';
  end;
end;

function ReleasedLock(const AText: string; AStatement: TSyntaxNode; const ALocks: TLockMethods): string;
begin
  Result := OwnLock(AStatement, ALocks, False, ALocks.Release);
  if Result = '' then
  begin
    Result := LockOf(AText, AStatement, ALocks.Release, ALocks.ReleaseRoutines);
  end;
end;

/// <summary>Sperre, die der Ausdruck ANode zu setzen versucht: X.TryEnter, X.TryAcquire, TMonitor.TryEnter(X) oder
/// TMonitor.Enter(X, Timeout); '' sonst.</summary>
function AttemptedLock(const AText: string; ANode: TSyntaxNode): string;
var
  mCall: TMethodCall;
begin
  Result := '';
  mCall := Default(TMethodCall);
  mCall.Member := TSyntaxNodes.Unparen(ANode);
  if (mCall.Member.Kind = TSyntaxKind.Call) and (mCall.Member.ChildCount > 0) then
  begin
    mCall.Call := mCall.Member;
    mCall.Member := mCall.Call[0];
  end;
  if (mCall.Member.Kind <> TSyntaxKind.MemberAccess) or (mCall.Member.ChildCount = 0) then
  begin
    Exit;
  end;
  mCall.Method := mCall.Member.Name;
  mCall.Receiver := mCall.Member[0];
  if MatchText(mCall.Method, cTryAcquires) or (SameText(mCall.Method, 'Enter') and (mCall.Call <> nil) and
    (mCall.Call.ChildCount = cTimedEnterChildren) and IsMonitor(LockName(AText, mCall.Receiver))) then
  begin
    Result := LockOfCall(AText, mCall, [mCall.Method], []);
  end;
end;

/// <summary>Verlässt der Zweig ABranch die Routine, nennt er also Exit?</summary>
function LeavesRoutine(const AText: string; ABranch: TSyntaxNode): Boolean;
begin
  Result := ContainsText(SourceText(AText, ABranch), 'Exit');
end;

/// <summary>Sperre aus "if not X.TryEnter then Exit;" (Formen wie AttemptedLock): Danach ist sie gesetzt.</summary>
function TryEnterLock(const AText: string; AStatement: TSyntaxNode): string;
var
  mCondition: TSyntaxNode;
begin
  Result := '';
  if (AStatement.Kind <> TSyntaxKind.IfStatement) or (AStatement.ChildCount <> 2) then
  begin
    Exit;
  end;
  mCondition := AStatement[0];
  if (mCondition.Kind = TSyntaxKind.UnaryExpr) and (mCondition.ChildCount = 1) and
    LeavesRoutine(AText, AStatement[1]) then
  begin
    Result := AttemptedLock(AText, mCondition[0]);
  end;
end;

/// <summary>Sperren, die im then-Teil von AIf gelten, weil seine Bedingung sie setzt: Sie ist oder enthält, mit and
/// verknüpft, einen Versuch wie in AttemptedLock.</summary>
function LocksOfCondition(const AText: string; AIf: TSyntaxNode): TArray<string>;
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mLock: string;
begin
  Result := nil;
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(AIf[0]);
    while mPending.Count > 0 do
    begin
      mNode := TSyntaxNodes.Unparen(mPending.Pop);
      if TSyntaxNodes.IsBinary(mNode, 'and') then
      begin
        mPending.Push(mNode[1]);
        mPending.Push(mNode[0]);
        Continue;
      end;
      mLock := AttemptedLock(AText, mNode);
      if mLock <> '' then
      begin
        Result := Result + [mLock];
      end;
    end;
  finally
    mPending.Free;
  end;
end;

/// <summary>ALocks ohne die Sperren, die der finally-Teil des try ATry löst.</summary>
function LocksAfterFinally(const AText: string; ATry: TSyntaxNode; const ALocks: TArray<string>;
  const AMethods: TLockMethods): TArray<string>;
var
  mFinally: TSyntaxNode;
  mIndex: Integer;
begin
  Result := ALocks;
  mFinally := ATry.FindChild(TSyntaxKind.FinallyBlock);
  if mFinally = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mFinally.ChildCount - 1 do
  begin
    Result := WithoutLock(Result, ReleasedLock(AText, mFinally[mIndex], AMethods));
  end;
end;

/// <summary>Sperren nach der Anweisung AStatement einer Anweisungsliste, wenn vorher ALocks galten.</summary>
function LocksAfter(const AText: string; AStatement: TSyntaxNode; const ALocks: TArray<string>;
  const AMethods: TLockMethods): TArray<string>;
var
  mLock: string;
begin
  mLock := AcquiredLock(AText, AStatement, AMethods);
  if mLock = '' then
  begin
    mLock := TryEnterLock(AText, AStatement);
  end;
  if mLock <> '' then
  begin
    Result := ALocks + [mLock];
  end
  else if ALocks = nil then
  begin
    Result := nil;
  end
  else if AStatement.Kind = TSyntaxKind.TryStatement then
  begin
    Result := LocksAfterFinally(AText, AStatement, ALocks, AMethods);
  end
  else
  begin
    Result := WithoutLock(ALocks, ReleasedLock(AText, AStatement, AMethods));
  end;
end;

/// <summary>Klassenmethode? Sie hat kein Objekt, dessen Felder die Regel betrachtet.</summary>
function IsClassMethod(const AText: string; ARoutine: TSyntaxNode): Boolean;
begin
  Result := StartsStr('class ', NodeText(AText, ARoutine));
end;

/// <summary>Kein anderer Thread sieht das Objekt: Konstruktor, Destruktor, AfterConstruction, BeforeDestruction.
/// </summary>
function IsLifetimeMethod(const AText: string; ARoutine: TSyntaxNode): Boolean;
var
  mHead: string;
begin
  mHead := NodeText(AText, ARoutine);
  Result := StartsStr('constructor', mHead) or StartsStr('destructor', mHead) or
    MatchText(MethodPart(ARoutine.Name), cLifetimeMethods);
end;

{ TSelfCallGraph }

constructor TSelfCallGraph.Create;
begin
  inherited Create;
  FCalls := TObjectDictionary<string, TList<TSelfCall>>.Create([doOwnsValues]);
  FInherited := TDictionary<string, TArray<string>>.Create;
  FLifetime := TDictionary<string, Boolean>.Create;
end;

destructor TSelfCallGraph.Destroy;
begin
  FLifetime.Free;
  FInherited.Free;
  FCalls.Free;
  inherited;
end;

procedure TSelfCallGraph.Add(const ACallee: string; const ACall: TSelfCall);
var
  mCalls: TList<TSelfCall>;
begin
  if not FCalls.TryGetValue(LowerCase(ACallee), mCalls) then
  begin
    mCalls := TList<TSelfCall>.Create;
    FCalls.Add(LowerCase(ACallee), mCalls);
  end;
  mCalls.Add(ACall);
end;

function TSelfCallGraph.IsLifetimeOnly(const AMethod: string): Boolean;
begin
  Result := FLifetime.ContainsKey(LowerCase(AMethod));
end;

function TSelfCallGraph.FromLifetime(const ACall: TSelfCall): Boolean;
begin
  Result := ACall.Immediate and (ACall.InLifetimeMethod or IsLifetimeOnly(ACall.Caller));
end;

function TSelfCallGraph.OnlyLifetimeCalls(const AMethod: string): Boolean;
var
  mCalls: TList<TSelfCall>;
  mCall: TSelfCall;
begin
  Result := False;
  if not FCalls.TryGetValue(LowerCase(AMethod), mCalls) then
  begin
    Exit;
  end;
  for mCall in mCalls do
  begin
    if FromLifetime(mCall) then
    begin
      Result := True;
    end
    else if not (mCall.Immediate and SameText(mCall.Caller, AMethod)) then
    begin
      Exit(False);
    end;
  end;
end;

// Fixpunkt über Ketten (Create ruft Prepare, Prepare ruft Init); höchstens so viele Runden wie Methoden.
procedure TSelfCallGraph.FindLifetimeMethods(const AMethods: TArray<string>);
var
  mFound: Integer;
  mMethod: string;
begin
  repeat
    mFound := FLifetime.Count;
    for mMethod in AMethods do
    begin
      if not IsLifetimeOnly(mMethod) and OnlyLifetimeCalls(mMethod) then
      begin
        FLifetime.Add(LowerCase(mMethod), True);
      end;
    end;
  until FLifetime.Count = mFound;
end;

function TSelfCallGraph.InheritedLocks(const AMethod: string): TArray<string>;
begin
  if not FInherited.TryGetValue(LowerCase(AMethod), Result) then
  begin
    Result := nil;
  end;
end;

// Aufrufe aus Konstruktor und Destruktor und Selbstaufrufe entscheiden nichts: Bei den einen sieht noch kein anderer
// Thread das Objekt, bei den anderen galt die Sperre schon beim Eintritt. Aus lokalen Routinen ist sie unbekannt.
function TSelfCallGraph.UniformCallLocks(const AMethod: string): TArray<string>;
var
  mCalls: TList<TSelfCall>;
  mCall: TSelfCall;
  mLocks: TArray<string>;
  mFirst: Boolean;
begin
  Result := nil;
  if not FCalls.TryGetValue(LowerCase(AMethod), mCalls) then
  begin
    Exit;
  end;
  mFirst := True;
  for mCall in mCalls do
  begin
    if mCall.InLocalRoutine or FromLifetime(mCall) or (mCall.Immediate and SameText(mCall.Caller, AMethod)) then
    begin
      Continue;
    end;
    mLocks := UnitedLocks(mCall.Locks, InheritedLocks(mCall.Caller));
    if not mFirst then
    begin
      mLocks := CommonLocks(Result, mLocks);
    end;
    Result := mLocks;
    if Result = nil then
    begin
      Exit;
    end;
    mFirst := False;
  end;
end;

// Fixpunkt: private und geschützte Methoden, die nur unter einer Sperre aufgerufen werden, erben sie (auch über
// Ketten). Geerbte Sperren kommen je Runde nur hinzu. Höchstens so viele Runden wie solche Methoden: Jede Runde
// verlängert eine Kette um ein Glied.
procedure TSelfCallGraph.InheritLocks(const AHidden: TArray<string>);
var
  mChanged: Boolean;
  mMethod: string;
  mLocks: TArray<string>;
  mRound: Integer;
begin
  mRound := 0;
  repeat
    mChanged := False;
    for mMethod in AHidden do
    begin
      mLocks := UniformCallLocks(mMethod);
      if Length(mLocks) > Length(InheritedLocks(mMethod)) then
      begin
        FInherited.AddOrSetValue(LowerCase(mMethod), mLocks);
        mChanged := True;
      end;
    end;
    Inc(mRound);
  until not mChanged or (mRound > Length(AHidden));
end;

{ TFieldLockScan }

constructor TFieldLockScan.Create(const AContext: TRuleContext; const AReport: IRuleReport;
  const ALocks: TLockMethods; const AClassNames: TArray<string>);
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
  FLocks := ALocks;
  FClassNames := AClassNames;
  // Ohne Index: Ob ein Feld einen Referenztyp hat, liest die Regel nur aus der Unit (sie bleibt unit-lokal).
  FTypes := TManagedTypes.Create(AContext.Tree, AContext.Text, nil);
  FReferenceTypes := TDictionary<string, Boolean>.Create;
  FMethods := TDictionary<string, TMethodTraits>.Create;
  FInterfaceMethods := TDictionary<string, Boolean>.Create;
  FWrites := TObjectDictionary<string, TList<TFieldAccess>>.Create([doOwnsValues]);
  FReads := TObjectDictionary<string, TList<TFieldAccess>>.Create([doOwnsValues]);
  FWriteTargets := TDictionary<TSyntaxNode, Boolean>.Create;
  FCalls := TSelfCallGraph.Create;
  FLocalNames := TDictionary<string, Boolean>.Create;
end;

destructor TFieldLockScan.Destroy;
begin
  FLocalNames.Free;
  FCalls.Free;
  FWriteTargets.Free;
  FReads.Free;
  FWrites.Free;
  FInterfaceMethods.Free;
  FMethods.Free;
  FReferenceTypes.Free;
  FTypes.Free;
  inherited;
end;

// Strings, Variants, dynamische Arrays, Interfaces (IName), Klassen der Unit und gängige Klassen der RTL.
function TFieldLockScan.IsReferenceType(const ATypeName: string): Boolean;
var
  mName: string;
begin
  mName := Trim(ATypeName);
  if Pos('<', mName) > 0 then
  begin
    mName := Copy(mName, 1, Pos('<', mName) - 1);
  end;
  Result := FTypes.IsPrimitive(ATypeName) or MatchText(mName, FClassNames) or MatchText(mName, cReferenceClasses) or
    ((Length(mName) >= 2) and (mName[1] = 'I') and CharInSet(mName[2], ['A'..'Z']));
end;

// Ein Feld (auch "A, B: T"), sofern ohne "lock-free:".
procedure TFieldLockScan.AddField(AField: TSyntaxNode);
var
  mName: string;
  mReference: Boolean;
begin
  if MarkedLockFree(AField) then
  begin
    Exit;
  end;
  mReference := IsReferenceType(FTypes.NodeTypeText(AField));
  for mName in AField.Name.Split([',']) do
  begin
    FFields := FFields + [Trim(mName)];
    FReferenceTypes.AddOrSetValue(LowerCase(Trim(mName)), mReference);
  end;
end;

// Steht an der Deklaration des Felds ein Kommentar "lock-free:"?
function TFieldLockScan.MarkedLockFree(AField: TSyntaxNode): Boolean;
var
  mTokens: TArray<TPascalToken>;
  mIndex: Integer;
begin
  Result := False;
  mTokens := FContext.Tree.Tokens;
  // Nur die Token, die in der Zeile des Felds beginnen, auch vor ihm.
  mIndex := FContext.Tree.FirstTokenFrom(AField.StartOffset - AField.StartPos.Character);
  while not Result and (mIndex <= High(mTokens)) and (mTokens[mIndex].StartPos.Line = AField.StartPos.Line) do
  begin
    Result := (mTokens[mIndex].Kind = TPascalTokenKind.Comment) and
      ContainsText(mTokens[mIndex].Text, cLockFreeMarker);
    Inc(mIndex);
  end;
end;

/// <summary>Namen aus AMore, die noch nicht in ANames stehen (Groß-/Kleinschreibung egal).</summary>
function NewNames(ANames: TList<string>; const AMore: TArray<string>): TArray<string>;
var
  mName: string;
begin
  Result := nil;
  for mName in AMore do
  begin
    if not MatchText(mName, ANames.ToArray) then
    begin
      Result := Result + [mName];
    end;
  end;
end;

// Ohne Symbole des Interfaces (fremde Bibliothek ohne Quelltext) bleibt offen, welche Methoden es hat: dann keine.
procedure TFieldLockScan.ReadInterfaceMethods(AClass: TSyntaxNode);
var
  mAncestry: TAncestry;
  mNames: TList<string>;
  mType: TSymbolLocation;
  mMember: TIndexSymbol;
  mIndex: Integer;
begin
  mNames := TList<string>.Create;
  try
    for mIndex := 0 to AClass.ChildCount - 1 do
    begin
      if AClass[mIndex].Kind = TSyntaxKind.TypeReference then
      begin
        mNames.Add(AClass[mIndex].Name);
      end
      else if (AClass[mIndex].Kind = TSyntaxKind.RoutineHeader) and (AClass[mIndex].ResolutionTarget <> '') then
      begin
        FInterfaceMethods.AddOrSetValue(LowerCase(AClass[mIndex].ResolutionTarget), True);
      end;
    end;
    if mNames.Count = 0 then
    begin
      Exit;
    end;
    mAncestry := TAncestry.Create(FContext.Index, TRuleDerived.UnitIndex(TRuleDerived.Open(FContext), FContext));
    try
      // mNames wächst um die Vorfahren der Interfaces; jeder Name steht nur einmal darin.
      mIndex := 0;
      while mIndex < mNames.Count do
      begin
        if mAncestry.FindAnyType(mNames[mIndex], mType) and (mType.Symbol.Kind = TIndexSymbolKind.InterfaceType) then
        begin
          for mMember in mAncestry.Members(mType) do
          begin
            FInterfaceMethods.AddOrSetValue(LowerCase(mMember.Name), True);
          end;
          mNames.AddRange(NewNames(mNames, mType.Symbol.Ancestors));
        end;
        Inc(mIndex);
      end;
    finally
      mAncestry.Free;
    end;
  finally
    mNames.Free;
  end;
end;

procedure TFieldLockScan.AddLockWrapper(ARoutine: TSyntaxNode);
var
  mHeader, mBody: TSyntaxNode;
  mWrapper: TLockWrapper;
begin
  mHeader := ARoutine.FindChild(TSyntaxKind.RoutineHeader);
  mBody := ARoutine.FindChild(TSyntaxKind.Block);
  if (mHeader = nil) or (mHeader.FindChild(TSyntaxKind.Parameters) <> nil) or (mBody = nil) or
    (mBody.ChildCount <> 1) then
  begin
    Exit;
  end;
  mWrapper.Method := MethodPart(ARoutine.Name);
  mWrapper.Lock := LockOf(FContext.Text, mBody[0], FLocks.Acquire, FLocks.AcquireRoutines);
  mWrapper.Acquires := mWrapper.Lock <> '';
  if not mWrapper.Acquires then
  begin
    mWrapper.Lock := LockOf(FContext.Text, mBody[0], FLocks.Release, FLocks.ReleaseRoutines);
  end;
  if mWrapper.Lock <> '' then
  begin
    FLocks.Wrappers := FLocks.Wrappers + [mWrapper];
  end;
end;

procedure TFieldLockScan.AddMethod(AHeader: TSyntaxNode; AHidden: Boolean);
var
  mTraits: TMethodTraits;
  mOutside: Boolean;
begin
  if not FMethods.TryGetValue(LowerCase(AHeader.Name), mTraits) then
  begin
    mTraits := Default(TMethodTraits);
  end;
  mOutside := not AHidden or FInterfaceMethods.ContainsKey(LowerCase(AHeader.Name)) or
    TSyntaxNodes.HasDirective(AHeader, ['message']);
  mTraits.CalledFromOutside := mTraits.CalledFromOutside or mOutside;
  mTraits.Exposed := mTraits.Exposed or mOutside or TSyntaxNodes.HasDirective(AHeader, ['override']);
  mTraits.PlainFunction := mTraits.PlainFunction or (StartsStr('function', NodeText(FContext.Text, AHeader)) and
    (AHeader.FindChild(TSyntaxKind.Parameters) = nil));
  FMethods.AddOrSetValue(LowerCase(AHeader.Name), mTraits);
  if AHidden then
  begin
    FHidden := FHidden + [AHeader.Name];
  end;
end;

// Der Baum trägt read und write nicht: Jeder Bezeichner der Property, der eine Methode nennt, zählt.
procedure TFieldLockScan.ExposeAccessors(AProperty: TSyntaxNode; AHidden: Boolean);
var
  mTokens: TArray<TPascalToken>;
  mIndex: Integer;
  mTraits: TMethodTraits;
begin
  mTokens := FContext.Tree.Tokens;
  mIndex := FContext.Tree.FirstTokenFrom(AProperty.StartOffset);
  while (mIndex <= High(mTokens)) and (mTokens[mIndex].Offset < AProperty.EndOffset) do
  begin
    if (mTokens[mIndex].Kind = TPascalTokenKind.Identifier) and
      FMethods.TryGetValue(LowerCase(mTokens[mIndex].Text), mTraits) then
    begin
      mTraits.Exposed := True;
      mTraits.CalledFromOutside := mTraits.CalledFromOutside or not AHidden;
      FMethods.AddOrSetValue(LowerCase(mTokens[mIndex].Text), mTraits);
    end;
    Inc(mIndex);
  end;
end;

// Felder (ohne "lock-free:"), private und geschützte Methoden und alle Methodennamen der Klasse. Eine Property nennt nur
// Methoden, die vor ihr stehen.
procedure TFieldLockScan.ReadClass(AClass: TSyntaxNode);
var
  mIndex: Integer;
  mMember: TSyntaxNode;
  mHidden: Boolean;
begin
  ReadInterfaceMethods(AClass);
  mHidden := False;
  for mIndex := 0 to AClass.ChildCount - 1 do
  begin
    mMember := AClass[mIndex];
    case mMember.Kind of
      TSyntaxKind.Visibility:
        mHidden := EndsStr('private', mMember.Name) or EndsStr('protected', mMember.Name);
      TSyntaxKind.Field:
        AddField(mMember);
      TSyntaxKind.PropertyDecl:
        ExposeAccessors(mMember, mHidden);
      TSyntaxKind.RoutineHeader:
        if not mMember.IsMethodResolution then
        begin
          AddMethod(mMember, mHidden);
        end;
    end;
  end;
end;

function TFieldLockScan.IsLocalName(ARoutine: TSyntaxNode; const AName: string): Boolean;
begin
  if not FLocalNames.TryGetValue(LowerCase(AName), Result) then
  begin
    Result := DeclaresLocalVariable(ARoutine, AName) or DeclaresParameter(ARoutine, AName);
    FLocalNames.Add(LowerCase(AName), Result);
  end;
end;

/// <summary>Hängt AAccess in AByField an die Stellen ihres Felds.</summary>
procedure AddAccess(AByField: TObjectDictionary<string, TList<TFieldAccess>>; const AAccess: TFieldAccess);
var
  mList: TList<TFieldAccess>;
begin
  if not AByField.TryGetValue(LowerCase(AAccess.Field), mList) then
  begin
    mList := TList<TFieldAccess>.Create;
    AByField.Add(LowerCase(AAccess.Field), mList);
  end;
  mList.Add(AAccess);
end;

procedure TFieldLockScan.AddWrite(ARoutine, AStatement, ATarget: TSyntaxNode;
  const ALocks: TArray<string>);
var
  mWrite: TFieldAccess;
begin
  mWrite.Field := VariableName(ATarget);
  if (mWrite.Field = '') or not FReferenceTypes.ContainsKey(LowerCase(mWrite.Field)) or
    IsLocalName(ARoutine, mWrite.Field) then
  begin
    Exit;
  end;
  mWrite.Method := MethodPart(ARoutine.Name);
  mWrite.Node := ATarget;
  mWrite.Statement := AStatement;
  mWrite.Locks := ALocks;
  AddAccess(FWrites, mWrite);
  FWriteTargets.AddOrSetValue(ATarget, True);
end;

// Eine Methode der Klasse mit dem Namen einer eingebauten Routine verdeckt sie und ändert ihr Argument nicht.
function TFieldLockScan.ChangedArgument(const ACall: TMethodCall): TSyntaxNode;
begin
  Result := nil;
  if (ACall.Receiver <> nil) or (ACall.Call = nil) or (ACall.Call.ChildCount < 2) or
    FMethods.ContainsKey(LowerCase(ACall.Method)) then
  begin
    Exit;
  end;
  if MatchText(ACall.Method, cFirstArgumentWriters) or
    (SameText(ACall.Method, 'Delete') and (ACall.Call.ChildCount = cEditCallChildren)) then
  begin
    Result := ACall.Call[1];
  end
  else if SameText(ACall.Method, 'Insert') and (ACall.Call.ChildCount = cEditCallChildren) then
  begin
    Result := ACall.Call[2];
  end;
end;

// Lesestelle eines Felds mit Referenztyp: FFeld oder Self.FFeld, das nicht Ziel einer Schreibstelle ist.
procedure TFieldLockScan.AddRead(ARoutine, ANode: TSyntaxNode; const ALocks: TArray<string>);
var
  mRead: TFieldAccess;
  mReference: Boolean;
begin
  mRead.Field := VariableName(ANode);
  if (mRead.Field = '') or not FReferenceTypes.TryGetValue(LowerCase(mRead.Field), mReference) or not mReference or
    FWriteTargets.ContainsKey(ANode) or IsLocalName(ARoutine, mRead.Field) then
  begin
    Exit;
  end;
  mRead.Method := MethodPart(ARoutine.Name);
  mRead.Node := ANode;
  mRead.Statement := nil;
  mRead.Locks := ALocks;
  AddAccess(FReads, mRead);
end;

// Nennung M oder Self.M einer Methode der Klasse: als Anweisung (M;, Self.M()) oder im Ausdruck (X := M(…)).
procedure TFieldLockScan.AddSelfCall(ARoutine, ANode: TSyntaxNode; ACall: TSelfCall);
var
  mCallee: string;
begin
  mCallee := VariableName(ANode);
  if (mCallee <> '') and FMethods.ContainsKey(LowerCase(mCallee)) and not IsLocalName(ARoutine, mCallee) then
  begin
    ACall.Caller := MethodPart(ARoutine.Name);
    ACall.Immediate := ACall.Immediate and IsInvocation(ANode);
    FCalls.Add(mCallee, ACall);
  end;
end;

// M; und M(…) rufen auf, @M nicht. Sonst ist der Name allein (X := M, Run(M)) nur bei einer Funktion ohne Parameter ein
// Aufruf: OnTimer := M und Run(M) geben die Methode weiter.
function TFieldLockScan.IsInvocation(ANode: TSyntaxNode): Boolean;
var
  mParent: TSyntaxNode;
  mTraits: TMethodTraits;
begin
  mParent := ANode.Parent;
  if (mParent = nil) or (mParent.Kind = TSyntaxKind.AddressOf) then
  begin
    Exit(False);
  end;
  Result := (mParent.Kind in [TSyntaxKind.CallStatement, TSyntaxKind.Call]) and (mParent[0] = ANode);
  if not Result and FMethods.TryGetValue(LowerCase(VariableName(ANode)), mTraits) then
  begin
    Result := mTraits.PlainFunction;
  end;
end;

// Anonyme Methode bzw. lokale Routine ANested. Eine anonyme Methode läuft woanders bzw. später: Aufrufe darin stehen
// unter keiner Sperre des Aufrufers.
procedure TFieldLockScan.AddNestedCalls(ARoutine, ANested: TSyntaxNode; AInLifetimeMethod: Boolean);
var
  mCall: TSelfCall;
begin
  mCall := Default(TSelfCall);
  mCall.InLifetimeMethod := AInLifetimeMethod;
  mCall.InLocalRoutine := ANested.Kind = TSyntaxKind.RoutineDecl;
  ANested.Walk(
    function(ANode: TSyntaxNode): Boolean
    begin
      Result := True;
      if ANode.Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess] then
      begin
        AddSelfCall(ARoutine, ANode, mCall);
      end;
    end);
end;

// Mit den lokalen Routinen: Sie laufen, solange Konstruktor bzw. Destruktor laufen.
procedure TFieldLockScan.ScanLifetimeCalls(ARoutine: TSyntaxNode);
var
  mCall: TSelfCall;
begin
  FLocalNames.Clear;
  mCall := Default(TSelfCall);
  mCall.Immediate := True;
  mCall.InLifetimeMethod := True;
  ARoutine.Walk(
    function(ANode: TSyntaxNode): Boolean
    begin
      Result := ANode.Kind <> TSyntaxKind.AnonymousMethod;
      if not Result then
      begin
        AddNestedCalls(ARoutine, ANode, True);
      end
      else if ANode.Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess] then
      begin
        AddSelfCall(ARoutine, ANode, mCall);
      end;
    end);
end;

// Merkt Schreibstellen und Aufrufe der Anweisung bzw. des Ausdrucks AEntry.Node.
procedure TFieldLockScan.ScanStatement(ARoutine: TSyntaxNode; const AEntry: TLockedNode);
var
  mNode, mTarget: TSyntaxNode;
  mCall: TMethodCall;
  mSelfCall: TSelfCall;
begin
  mNode := AEntry.Node;
  if (mNode.Kind = TSyntaxKind.AssignStatement) and (mNode.ChildCount > 0) then
  begin
    AddWrite(ARoutine, mNode, mNode[0], AEntry.Locks);
  end
  else if mNode.Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess] then
  begin
    // Die Kinder einer Anweisung folgen ihr: Schreibziele sind dann schon bekannt.
    AddRead(ARoutine, mNode, AEntry.Locks);
    mSelfCall := Default(TSelfCall);
    mSelfCall.Locks := AEntry.Locks;
    mSelfCall.Immediate := True;
    AddSelfCall(ARoutine, mNode, mSelfCall);
  end
  else if (mNode.Kind = TSyntaxKind.CallStatement) and TryMethodCall(mNode, mCall) then
  begin
    mTarget := ChangedArgument(mCall);
    if mTarget <> nil then
    begin
      AddWrite(ARoutine, mNode, mTarget, AEntry.Locks);
    end;
  end;
end;

/// <summary>Sperren je Kind von AEntry.Node: In Anweisungslisten gilt eine Sperre ab ihrer Anweisung bis zur Freigabe,
/// im then-Teil eines if auch die, die seine Bedingung setzt.</summary>
function LocksOfChildren(const AText: string; const AEntry: TLockedNode; const AMethods: TLockMethods):
  TArray<TArray<string>>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, AEntry.Node.ChildCount);
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex] := AEntry.Locks;
    if (mIndex > 0) and IsStatementList(AEntry.Node) then
    begin
      Result[mIndex] := LocksAfter(AText, AEntry.Node[mIndex - 1], Result[mIndex - 1], AMethods);
    end
    else if (mIndex = 1) and (AEntry.Node.Kind = TSyntaxKind.IfStatement) then
    begin
      Result[mIndex] := AEntry.Locks + LocksOfCondition(AText, AEntry.Node);
    end;
  end;
end;

// Läuft iterativ durch den Rumpf und führt je Knoten die gehaltenen Sperren mit.
procedure TFieldLockScan.ScanRoutine(ARoutine: TSyntaxNode);
var
  mPending: TStack<TLockedNode>;
  mEntry: TLockedNode;
  mIndex: Integer;
  mLocks: TArray<TArray<string>>;
begin
  FLocalNames.Clear;
  // Lokale Routinen stehen neben dem Rumpf.
  for mIndex := 0 to ARoutine.ChildCount - 1 do
  begin
    if ARoutine[mIndex].Kind = TSyntaxKind.RoutineDecl then
    begin
      AddNestedCalls(ARoutine, ARoutine[mIndex], False);
    end;
  end;
  mPending := TStack<TLockedNode>.Create;
  try
    mPending.Push(LockedNode(ARoutine.FindChild(TSyntaxKind.Block), nil));
    while mPending.Count > 0 do
    begin
      mEntry := mPending.Pop;
      if mEntry.Node = nil then
      begin
        Continue;
      end;
      if mEntry.Node.Kind in [TSyntaxKind.AnonymousMethod, TSyntaxKind.RoutineDecl] then
      begin
        AddNestedCalls(ARoutine, mEntry.Node, False);
        Continue;
      end;
      ScanStatement(ARoutine, mEntry);
      mLocks := LocksOfChildren(FContext.Text, mEntry, FLocks);
      for mIndex := High(mLocks) downto 0 do
      begin
        mPending.Push(LockedNode(mEntry.Node[mIndex], mLocks[mIndex]));
      end;
    end;
  finally
    mPending.Free;
  end;
end;

function TFieldLockScan.AccessLocks(const AAccess: TFieldAccess): TArray<string>;
begin
  Result := UnitedLocks(AAccess.Locks, FCalls.InheritedLocks(AAccess.Method));
end;

function TFieldLockScan.IsUnguarded(const AAccess: TFieldAccess): Boolean;
begin
  Result := (AAccess.Locks = nil) and (FCalls.InheritedLocks(AAccess.Method) = nil) and
    not FCalls.IsLifetimeOnly(AAccess.Method);
end;

// Steht die Lesestelle in einer ungeschützten Schreibstelle desselben Felds (FA := FA + […])? Die meldet schon.
function TFieldLockScan.InUnguardedWrite(const ARead: TFieldAccess; AWrites: TList<TFieldAccess>): Boolean;
var
  mWrite: TFieldAccess;
begin
  for mWrite in AWrites do
  begin
    if IsUnguarded(mWrite) and (ARead.Node.StartOffset >= mWrite.Statement.StartOffset) and
      (ARead.Node.EndOffset <= mWrite.Statement.EndOffset) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TFieldLockScan.MainLock(AWrites: TList<TFieldAccess>; out ACount: Integer): string;
var
  mCounts: TDictionary<string, Integer>;
  mWrite: TFieldAccess;
  mLock: string;
  mCount: Integer;
begin
  Result := '';
  ACount := 0;
  mCounts := TDictionary<string, Integer>.Create;
  try
    for mWrite in AWrites do
    begin
      for mLock in AccessLocks(mWrite) do
      begin
        if not mCounts.TryGetValue(LowerCase(mLock), mCount) then
        begin
          mCount := 0;
        end;
        Inc(mCount);
        mCounts.AddOrSetValue(LowerCase(mLock), mCount);
        if mCount > ACount then
        begin
          Result := mLock;
          ACount := mCount;
        end;
      end;
    end;
  finally
    mCounts.Free;
  end;
end;

function TFieldLockScan.LockedMethods(AWrites: TList<TFieldAccess>; const ALock: string): string;
var
  mWrite: TFieldAccess;
  mMethods: TList<string>;
  mSeen: TDictionary<string, Boolean>;
begin
  mSeen := TDictionary<string, Boolean>.Create;
  mMethods := TList<string>.Create;
  try
    for mWrite in AWrites do
    begin
      if (LastIndexOfLock(AccessLocks(mWrite), ALock) >= 0) and not mSeen.ContainsKey(mWrite.Method) then
      begin
        mSeen.Add(mWrite.Method, True);
        mMethods.Add(mWrite.Method);
      end;
    end;
    Result := string.Join(', ', mMethods.ToArray);
  finally
    mMethods.Free;
    mSeen.Free;
  end;
end;

// Meldet die ungeschützten Schreib- und (bei Referenztypen) Lesestellen von AField, wenn es an mindestens zwei Stellen
// unter derselben Sperre geschrieben wird.
procedure TFieldLockScan.ReportField(const AField: string);
var
  mWrites, mReads: TList<TFieldAccess>;
  mWrite, mRead: TFieldAccess;
  mLock, mMethods: string;
  mCount: Integer;
begin
  if not FWrites.TryGetValue(LowerCase(AField), mWrites) then
  begin
    Exit;
  end;
  mLock := MainLock(mWrites, mCount);
  if mCount < 2 then
  begin
    Exit;
  end;
  mMethods := LockedMethods(mWrites, mLock);
  for mWrite in mWrites do
  begin
    if IsUnguarded(mWrite) then
    begin
      FReport.Add(NodeRange(mWrite.Node), Format(cTexts[TFieldLockText.Unguarded].Text,
        [mWrite.Field, mCount, mLock, mMethods]), TRuleConfidence.Medium);
    end;
  end;
  if not FReads.TryGetValue(LowerCase(AField), mReads) then
  begin
    Exit;
  end;
  for mRead in mReads do
  begin
    if IsUnguarded(mRead) and not InUnguardedWrite(mRead, mWrites) then
    begin
      FReport.Add(NodeRange(mRead.Node), Format(cTexts[TFieldLockText.UnguardedRead].Text,
        [mRead.Field, mCount, mLock, mMethods]), TRuleConfidence.Medium);
    end;
  end;
end;

procedure TFieldLockScan.Run(AClassDecl: TSyntaxNode; const ARoutines: TArray<TSyntaxNode>);
var
  mRoutine: TSyntaxNode;
  mField, mMethod: string;
  mCandidates: TArray<string>;
  mMethods: TArray<TSyntaxNode>;
begin
  // Bei einer verschachtelten Klasse mit den äußeren: TOuter.TInner.
  FClassName := AClassDecl.EnclosingTypeName;
  ReadClass(AClassDecl.FindChild(TSyntaxKind.ClassType));
  if FFields = nil then
  begin
    Exit;
  end;
  mMethods := nil;
  for mRoutine in ARoutines do
  begin
    if SameText(ClassPart(mRoutine.Name), FClassName) and not IsClassMethod(FContext.Text, mRoutine) then
    begin
      mMethods := mMethods + [mRoutine];
      AddLockWrapper(mRoutine);
    end;
  end;
  for mRoutine in mMethods do
  begin
    if IsLifetimeMethod(FContext.Text, mRoutine) then
    begin
      ScanLifetimeCalls(mRoutine);
    end
    else
    begin
      ScanRoutine(mRoutine);
    end;
  end;
  mCandidates := nil;
  for mMethod in FHidden do
  begin
    if not FMethods[LowerCase(mMethod)].Exposed then
    begin
      mCandidates := mCandidates + [mMethod];
    end;
  end;
  FCalls.FindLifetimeMethods(mCandidates);
  // Ein Aufruf von außen führt am Aufruf unter der Sperre vorbei.
  mCandidates := nil;
  for mMethod in FHidden do
  begin
    if not FMethods[LowerCase(mMethod)].CalledFromOutside then
    begin
      mCandidates := mCandidates + [mMethod];
    end;
  end;
  FCalls.InheritLocks(mCandidates);
  for mField in FFields do
  begin
    ReportField(mField);
  end;
end;

/// <summary>Nennt AContext irgendwo eine Methode oder Routine aus ALocks, die eine Sperre setzt? Ohne sie kann kein
/// Feld unter einer Sperre stehen.</summary>
function UsesLocks(const AContext: TRuleContext; const ALocks: TLockMethods): Boolean;
var
  mNames: TDictionary<string, Boolean>;
  mName: string;
  mToken: TPascalToken;
begin
  mNames := TDictionary<string, Boolean>.Create;
  try
    for mName in ALocks.Acquire + ALocks.AcquireRoutines do
    begin
      mNames.AddOrSetValue(LowerCase(mName), True);
    end;
    for mName in cTryAcquires do
    begin
      mNames.AddOrSetValue(LowerCase(mName), True);
    end;
    for mToken in AContext.Tree.Tokens do
    begin
      if (mToken.Kind = TPascalTokenKind.Identifier) and mNames.ContainsKey(LowerCase(mToken.Text)) then
      begin
        Exit(True);
      end;
    end;
    Result := False;
  finally
    mNames.Free;
  end;
end;

{ TFieldLockInconsistentRule }

function TFieldLockInconsistentRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('field-lock-inconsistent', TRuleSeverity.Warning,
    cTexts[TFieldLockText.Title].Text);
end;

procedure TFieldLockInconsistentRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mClasses, mRoutines: TArray<TSyntaxNode>;
  mClass: TSyntaxNode;
  mScan: TFieldLockScan;
  mClassNames: TArray<string>;
  mLocks: TLockMethods;
begin
  if AContext.Tree = nil then
  begin
    Exit;
  end;
  mLocks := LockMethods(ConfiguredLockPairs(AContext.Options));
  if not UsesLocks(AContext, mLocks) then
  begin
    Exit;
  end;
  mLocks.Canvases := CanvasNames(AContext.Text, AContext.Tree.Root);
  mClasses := nil;
  mRoutines := nil;
  // Iterativ; lokale Routinen zählen nicht als Methoden.
  AContext.Tree.Root.Walk(
    function(ANode: TSyntaxNode): Boolean
    begin
      Result := ANode.Kind <> TSyntaxKind.RoutineDecl;
      if not Result then
      begin
        mRoutines := mRoutines + [ANode];
      end
      else if (ANode.Kind = TSyntaxKind.TypeDecl) and (ANode.FindChild(TSyntaxKind.ClassType) <> nil) then
      begin
        mClasses := mClasses + [ANode];
      end;
    end);
  mClassNames := nil;
  for mClass in mClasses do
  begin
    // Ohne Typparameter: TStapel<T> -> TStapel, wie der Typname eines Felds verglichen wird.
    mClassNames := mClassNames + [Trim(Copy(mClass.Name, 1, Pos('<', mClass.Name + '<') - 1))];
  end;
  for mClass in mClasses do
  begin
    mScan := TFieldLockScan.Create(AContext, AReport, mLocks, mClassNames);
    try
      mScan.Run(mClass, mRoutines);
    finally
      mScan.Free;
    end;
  end;
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Concurrency.FieldLock', cTexts);

end.
