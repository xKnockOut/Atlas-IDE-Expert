/// <summary>Regel field-lock-inconsistent: Feld mal unter einer Sperre, mal ohne sie geschrieben bzw. gelesen.
/// </summary>
/// <remarks>
/// Prüfregel field-lock-inconsistent (#3920; Teil von Rules.Builtin.Concurrency, dort registriert): Ein Feld wird in
/// Methoden seiner Klasse an mindestens zwei Stellen unter derselben Sperre geschrieben, an einer anderen Stelle aber
/// ohne Sperre. Gemeldet wird die ungeschützte Stelle. Hat das Feld einen Referenztyp, zählt auch eine ungeschützte
/// Lesestelle: ein anderer Thread kann das Objekt, den String oder das Array dazwischen ersetzen oder freigeben.
/// Referenztypen sind Strings, Variants, dynamische Arrays, Interfaces (IName), Klassen der Unit und gängige Klassen
/// der RTL (TList, TStringList, TDictionary&lt;K, V> …); Werttypen und unbekannte Typen zählen nur beim Schreiben.
///
/// Als Sperre gelten TMonitor.Enter/Exit(X), X.Enter/Leave bzw. X.Enter/Exit (TCriticalSection, TSpinLock),
/// X.Acquire/Release, X.BeginRead/EndRead und X.BeginWrite/EndWrite (TMultiReadExclusiveWriteSynchronizer,
/// TLightweightMREW), X.Lock/Unlock und EnterCriticalSection/LeaveCriticalSection(X) sowie weitere Paare aus der
/// Option "lockPairs" (als X.M und als Routine M(X)); die Sperre heißt nach X. Ein mit TAtlasSharedLock.New
/// angelegtes Sperrobjekt wird über TMonitor gesperrt und zählt damit ebenso. Der Bereich reicht von der Sperre bis
/// zur Freigabe in derselben Anweisungsliste oder im finally eines folgenden try.
///
/// Schreibstellen sind Zuweisungen und die eingebauten Routinen, die ihr Argument ändern (Inc, Dec, SetLength, Include,
/// Exclude, FreeAndNil, Insert, Delete). Eine Unit, die nirgends eine Sperre setzt, prüft die Regel nicht weiter.
///
/// Konstruktoren, Destruktoren, AfterConstruction und BeforeDestruction zählen nicht (noch bzw. kein anderer Thread).
/// Eine private oder geschützte (protected) Methode, die in der Klasse aufgerufen wird und deren Aufrufe alle unter
/// derselben Sperre stehen, gilt als geschützt – auch über weitere solche Methoden (AppendLine unter der Sperre ruft
/// WriteLocked); die Kette ist durch die Zahl dieser Methoden begrenzt, Zyklen ohne Sperre erben nichts. Als Aufruf zählt
/// jede Nennung ohne Empfänger oder über Self, auch im Ausdruck (X := M(…)); eine Nennung in einer anonymen Methode
/// oder lokalen Routine zählt als Aufruf ohne Sperre. Öffentliche Methoden erben nie: ihre Aufrufer außerhalb der
/// Unit sieht die Regel nicht. Ebenso wenig sieht sie Aufrufe über andere Empfänger (X.M) und Aufrufe aus abgeleiteten
/// Klassen anderer Units; eine geschützte Methode, die nur dort ohne Sperre aufgerufen wird, bleibt still.
/// Ein Feld mit dem Kommentar "// lock-free: &lt;Grund>" an seiner Deklaration bleibt still. Zugriffe in anonymen
/// Methoden und lokalen Routinen werden nicht betrachtet (sie laufen woanders bzw. später).
/// </remarks>
unit Rules.Builtin.Concurrency.FieldLock;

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
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Rules.Builtin.Concurrency.Syntax,
  Rules.Builtin.Concurrency.Threads.Shared,
  Atlas.Common.Localization.Texts,
  Rules.ManagedTypes,
  Rules.Trees;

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
  /// <summary>Methoden und Routinen, die eine Sperre setzen bzw. lösen: eingebaute und aus "lockPairs".</summary>
  TLockMethods = record
    Acquire: TArray<string>;
    Release: TArray<string>;
    AcquireRoutines: TArray<string>;
    ReleaseRoutines: TArray<string>;
  end;

  /// <summary>Schreib- oder Lesestelle eines Felds in einer Methode; Statement: Anweisung einer Schreibstelle.
  /// </summary>
  TFieldAccess = record
    Field: string;
    Method: string;
    Node: TSyntaxNode;
    Statement: TSyntaxNode;
    Lock: string;
  end;

  /// <summary>Aufruf einer Methode derselben Klasse (ohne Empfänger oder über Self, auch im Ausdruck).</summary>
  TSelfCall = record
    Caller: string;
    Lock: string;
  end;

  /// <summary>Knoten mit der Sperre, unter der er steht ('' = keine).</summary>
  TLockedNode = record
    Node: TSyntaxNode;
    Lock: string;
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
    /// <summary>Alle Methoden der Klasse (Schlüssel in Kleinbuchstaben).</summary>
    FMethods: TDictionary<string, Boolean>;
    /// <summary>Schreibstellen je Feld (Schlüssel in Kleinbuchstaben).</summary>
    FWrites: TObjectDictionary<string, TList<TFieldAccess>>;
    /// <summary>Lesestellen je Feld (Schlüssel in Kleinbuchstaben).</summary>
    FReads: TObjectDictionary<string, TList<TFieldAccess>>;
    FWriteTargets: TDictionary<TSyntaxNode, Boolean>;
    /// <summary>Aufrufe je aufgerufener Methode (Schlüssel in Kleinbuchstaben).</summary>
    FCalls: TObjectDictionary<string, TList<TSelfCall>>;
    /// <summary>Sperre, unter der eine private oder geschützte Methode stets aufgerufen wird (Schlüssel in
    /// Kleinbuchstaben).</summary>
    FInherited: TDictionary<string, string>;
    /// <summary>Schon gefragte Namen der Routine, die gerade gelesen wird (Kleinbuchstaben): lokale Variable?</summary>
    FLocalNames: TDictionary<string, Boolean>;
    procedure ReadClass(AClass: TSyntaxNode);
    /// <summary>Merkt das Feld AField (ohne "lock-free:"), bei Referenztyp auch für Lesestellen.</summary>
    procedure AddField(AField: TSyntaxNode);
    /// <summary>Ist ATypeName ein Referenztyp (String, Variant, dynamisches Array, Interface, Klasse)?</summary>
    function IsReferenceType(const ATypeName: string): Boolean;
    function MarkedLockFree(AField: TSyntaxNode): Boolean;
    procedure ScanRoutine(ARoutine: TSyntaxNode);
    /// <summary>Verdeckt eine lokale Variable von ARoutine den Namen AName? Geht je Name einmal durch die Routine.
    /// </summary>
    function IsLocalName(ARoutine: TSyntaxNode; const AName: string): Boolean;
    procedure ScanStatement(ARoutine: TSyntaxNode; const AEntry: TLockedNode);
    /// <summary>Merkt ATarget in der Anweisung AStatement als Schreibstelle, wenn es ein Feld der Klasse ist.</summary>
    procedure AddWrite(ARoutine, AStatement, ATarget: TSyntaxNode; const ALock: string);
    /// <summary>Argument, das der Aufruf ACall einer eingebauten Routine ändert (SetLength, Include …); nil ohne.
    /// </summary>
    function ChangedArgument(const ACall: TMethodCall): TSyntaxNode;
    /// <summary>Merkt ANode als Lesestelle, wenn es ein Feld mit Referenztyp und kein Schreibziel ist.</summary>
    procedure AddRead(ARoutine, ANode: TSyntaxNode; const ALock: string);
    /// <summary>Merkt ANode (M oder Self.M) als Aufruf einer Methode der Klasse unter ALock.</summary>
    procedure AddSelfCall(ARoutine, ANode: TSyntaxNode; const ALock: string);
    /// <summary>Merkt Aufrufe in der anonymen Methode bzw. lokalen Routine ANested als Aufrufe ohne Sperre.</summary>
    procedure AddNestedCalls(ARoutine, ANested: TSyntaxNode);
    function CallerLock(const ACall: TSelfCall): string;
    function UniformCallLock(const AMethod: string): string;
    procedure InheritLocks;
    /// <summary>Sperre der Stelle AAccess, auch geerbt über den Aufrufer; '' ohne Sperre.</summary>
    function AccessLock(const AAccess: TFieldAccess): string;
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

function LockedNode(ANode: TSyntaxNode; const ALock: string): TLockedNode;
begin
  Result.Node := ANode;
  Result.Lock := ALock;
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
  // Auch unit-qualifiziert (System.TMonitor); der Vergleich über das Ende bleibt unter FPC gleich.
  if SameText(mReceiver, 'TMonitor') or EndsText('.TMonitor', mReceiver) then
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

function AcquiredLock(const AText: string; AStatement: TSyntaxNode; const ALocks: TLockMethods): string;
begin
  Result := LockOf(AText, AStatement, ALocks.Acquire, ALocks.AcquireRoutines);
end;

function ReleasedLock(const AText: string; AStatement: TSyntaxNode; const ALocks: TLockMethods): string;
begin
  Result := LockOf(AText, AStatement, ALocks.Release, ALocks.ReleaseRoutines);
end;

/// <summary>Sperre aus "if not X.TryEnter then Exit;" bzw. TMonitor.TryEnter(X), TryAcquire: Danach ist sie gesetzt.
/// </summary>
function TryEnterLock(const AText: string; AStatement: TSyntaxNode): string;
var
  mCondition, mThen: TSyntaxNode;
  mCall: TMethodCall;
begin
  Result := '';
  if (AStatement.Kind <> TSyntaxKind.IfStatement) or (AStatement.ChildCount <> 2) then
  begin
    Exit;
  end;
  mCondition := AStatement[0];
  mThen := AStatement[1];
  if (mThen.Kind = TSyntaxKind.Block) and (mThen.ChildCount = 1) then
  begin
    mThen := mThen[0];
  end;
  if (mCondition.Kind <> TSyntaxKind.UnaryExpr) or (mCondition.ChildCount <> 1) or
    not ContainsText(SourceText(AText, mThen), 'Exit') then
  begin
    Exit;
  end;
  mCall := Default(TMethodCall);
  mCall.Call := mCondition[0];
  if (mCall.Call.Kind = TSyntaxKind.Call) and (mCall.Call.ChildCount > 0) and
    (mCall.Call[0].Kind = TSyntaxKind.MemberAccess) and (mCall.Call[0].ChildCount > 0) then
  begin
    mCall.Method := mCall.Call[0].Name;
    mCall.Receiver := mCall.Call[0][0];
    Result := LockOfCall(AText, mCall, cTryAcquires, []);
  end;
end;

/// <summary>Löst der finally-Teil des try ATry die Sperre ALock?</summary>
function FinallyReleases(const AText: string; ATry: TSyntaxNode; const ALock: string;
  const ALocks: TLockMethods): Boolean;
var
  mFinally: TSyntaxNode;
  mIndex: Integer;
begin
  Result := False;
  mFinally := ATry.FindChild(TSyntaxKind.FinallyBlock);
  if mFinally = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mFinally.ChildCount - 1 do
  begin
    Result := Result or SameText(ReleasedLock(AText, mFinally[mIndex], ALocks), ALock);
  end;
end;

/// <summary>Sperre nach der Anweisung AStatement einer Anweisungsliste, wenn vorher ALock galt.</summary>
function LockAfter(const AText: string; AStatement: TSyntaxNode; const ALock: string;
  const ALocks: TLockMethods): string;
var
  mLock: string;
begin
  Result := ALock;
  mLock := AcquiredLock(AText, AStatement, ALocks);
  if mLock = '' then
  begin
    mLock := TryEnterLock(AText, AStatement);
  end;
  if mLock <> '' then
  begin
    Exit(mLock);
  end;
  if (ALock <> '') and (SameText(ReleasedLock(AText, AStatement, ALocks), ALock) or
    ((AStatement.Kind = TSyntaxKind.TryStatement) and FinallyReleases(AText, AStatement, ALock, ALocks))) then
  begin
    Result := '';
  end;
end;

/// <summary>Kein anderer Thread sieht das Objekt: Konstruktor, Destruktor, AfterConstruction, BeforeDestruction.
/// </summary>
function IsLifetimeMethod(const AText: string; ARoutine: TSyntaxNode): Boolean;
var
  mHead: string;
begin
  mHead := NodeText(AText, ARoutine);
  Result := StartsStr('constructor', mHead) or StartsStr('destructor', mHead) or StartsStr('class ', mHead) or
    MatchText(MethodPart(ARoutine.Name), cLifetimeMethods);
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
  FMethods := TDictionary<string, Boolean>.Create;
  FWrites := TObjectDictionary<string, TList<TFieldAccess>>.Create([doOwnsValues]);
  FReads := TObjectDictionary<string, TList<TFieldAccess>>.Create([doOwnsValues]);
  FWriteTargets := TDictionary<TSyntaxNode, Boolean>.Create;
  FCalls := TObjectDictionary<string, TList<TSelfCall>>.Create([doOwnsValues]);
  FInherited := TDictionary<string, string>.Create;
  FLocalNames := TDictionary<string, Boolean>.Create;
end;

destructor TFieldLockScan.Destroy;
begin
  FLocalNames.Free;
  FInherited.Free;
  FCalls.Free;
  FWriteTargets.Free;
  FReads.Free;
  FWrites.Free;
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

// Felder (ohne "lock-free:"), private und geschützte Methoden und alle Methodennamen der Klasse.
procedure TFieldLockScan.ReadClass(AClass: TSyntaxNode);
var
  mIndex: Integer;
  mMember: TSyntaxNode;
  mHidden: Boolean;
begin
  mHidden := False;
  for mIndex := 0 to AClass.ChildCount - 1 do
  begin
    mMember := AClass[mIndex];
    case mMember.Kind of
      TSyntaxKind.Visibility:
        mHidden := EndsStr('private', mMember.Name) or EndsStr('protected', mMember.Name);
      TSyntaxKind.Field:
        AddField(mMember);
      TSyntaxKind.RoutineHeader:
        begin
          FMethods.AddOrSetValue(LowerCase(mMember.Name), True);
          if mHidden then
          begin
            FHidden := FHidden + [mMember.Name];
          end;
        end;
    end;
  end;
end;

function TFieldLockScan.IsLocalName(ARoutine: TSyntaxNode; const AName: string): Boolean;
begin
  if not FLocalNames.TryGetValue(LowerCase(AName), Result) then
  begin
    Result := DeclaresLocalVariable(ARoutine, AName);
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

procedure TFieldLockScan.AddWrite(ARoutine, AStatement, ATarget: TSyntaxNode; const ALock: string);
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
  mWrite.Lock := ALock;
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
procedure TFieldLockScan.AddRead(ARoutine, ANode: TSyntaxNode; const ALock: string);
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
  mRead.Lock := ALock;
  AddAccess(FReads, mRead);
end;

// Nennung M oder Self.M einer Methode der Klasse: als Anweisung (M;, Self.M()) oder im Ausdruck (X := M(…)).
procedure TFieldLockScan.AddSelfCall(ARoutine, ANode: TSyntaxNode; const ALock: string);
var
  mSelfCall: TSelfCall;
  mCallee: string;
  mCalls: TList<TSelfCall>;
begin
  mCallee := LowerCase(VariableName(ANode));
  if (mCallee <> '') and FMethods.ContainsKey(mCallee) and not IsLocalName(ARoutine, mCallee) then
  begin
    mSelfCall.Caller := MethodPart(ARoutine.Name);
    mSelfCall.Lock := ALock;
    if not FCalls.TryGetValue(mCallee, mCalls) then
    begin
      mCalls := TList<TSelfCall>.Create;
      FCalls.Add(mCallee, mCalls);
    end;
    mCalls.Add(mSelfCall);
  end;
end;

// Läuft woanders bzw. später: Aufrufe darin stehen unter keiner Sperre des Aufrufers.
procedure TFieldLockScan.AddNestedCalls(ARoutine, ANested: TSyntaxNode);
begin
  ANested.Walk(
    function(ANode: TSyntaxNode): Boolean
    begin
      Result := True;
      if ANode.Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess] then
      begin
        AddSelfCall(ARoutine, ANode, '');
      end;
    end);
end;

// Merkt Schreibstellen und Aufrufe der Anweisung bzw. des Ausdrucks AEntry.Node.
procedure TFieldLockScan.ScanStatement(ARoutine: TSyntaxNode; const AEntry: TLockedNode);
var
  mNode, mTarget: TSyntaxNode;
  mCall: TMethodCall;
begin
  mNode := AEntry.Node;
  if (mNode.Kind = TSyntaxKind.AssignStatement) and (mNode.ChildCount > 0) then
  begin
    AddWrite(ARoutine, mNode, mNode[0], AEntry.Lock);
  end
  else if mNode.Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess] then
  begin
    // Die Kinder einer Anweisung folgen ihr: Schreibziele sind dann schon bekannt.
    AddRead(ARoutine, mNode, AEntry.Lock);
    AddSelfCall(ARoutine, mNode, AEntry.Lock);
  end
  else if (mNode.Kind = TSyntaxKind.CallStatement) and TryMethodCall(mNode, mCall) then
  begin
    mTarget := ChangedArgument(mCall);
    if mTarget <> nil then
    begin
      AddWrite(ARoutine, mNode, mTarget, AEntry.Lock);
    end;
  end;
end;

// Läuft iterativ durch den Rumpf; in Anweisungslisten gilt eine Sperre ab ihrer Anweisung bis zur Freigabe.
procedure TFieldLockScan.ScanRoutine(ARoutine: TSyntaxNode);
var
  mPending: TStack<TLockedNode>;
  mEntry: TLockedNode;
  mIndex: Integer;
  mLocks: TArray<string>;
begin
  FLocalNames.Clear;
  mPending := TStack<TLockedNode>.Create;
  try
    mPending.Push(LockedNode(ARoutine.FindChild(TSyntaxKind.Block), ''));
    while mPending.Count > 0 do
    begin
      mEntry := mPending.Pop;
      if mEntry.Node = nil then
      begin
        Continue;
      end;
      if mEntry.Node.Kind in [TSyntaxKind.AnonymousMethod, TSyntaxKind.RoutineDecl] then
      begin
        AddNestedCalls(ARoutine, mEntry.Node);
        Continue;
      end;
      ScanStatement(ARoutine, mEntry);
      SetLength(mLocks, mEntry.Node.ChildCount);
      for mIndex := 0 to mEntry.Node.ChildCount - 1 do
      begin
        mLocks[mIndex] := mEntry.Lock;
        if IsStatementList(mEntry.Node) and (mIndex > 0) then
        begin
          mLocks[mIndex] := LockAfter(FContext.Text, mEntry.Node[mIndex - 1], mLocks[mIndex - 1], FLocks);
        end;
      end;
      for mIndex := mEntry.Node.ChildCount - 1 downto 0 do
      begin
        mPending.Push(LockedNode(mEntry.Node[mIndex], mLocks[mIndex]));
      end;
    end;
  finally
    mPending.Free;
  end;
end;

function TFieldLockScan.CallerLock(const ACall: TSelfCall): string;
begin
  Result := ACall.Lock;
  if Result = '' then
  begin
    if not FInherited.TryGetValue(LowerCase(ACall.Caller), Result) then
    begin
      Result := '';
    end;
  end;
end;

// Sperre, unter der jeder Aufruf von AMethod in der Klasse steht; '' ohne Aufruf oder bei verschiedenen Sperren.
function TFieldLockScan.UniformCallLock(const AMethod: string): string;
var
  mCalls: TList<TSelfCall>;
  mCall: TSelfCall;
  mLock: string;
  mFirst: Boolean;
begin
  Result := '';
  if not FCalls.TryGetValue(LowerCase(AMethod), mCalls) then
  begin
    Exit;
  end;
  mFirst := True;
  for mCall in mCalls do
  begin
    mLock := CallerLock(mCall);
    if (mLock = '') or not (mFirst or SameText(mLock, Result)) then
    begin
      Exit('');
    end;
    Result := mLock;
    mFirst := False;
  end;
end;

// Fixpunkt: private und geschützte Methoden, die nur unter einer Sperre aufgerufen werden, erben sie (auch über
// Ketten). Höchstens so viele Runden wie solche Methoden: Jede Runde verlängert eine Kette um ein Glied.
procedure TFieldLockScan.InheritLocks;
var
  mChanged: Boolean;
  mMethod, mLock, mKnown: string;
  mRound: Integer;
begin
  mRound := 0;
  repeat
    mChanged := False;
    for mMethod in FHidden do
    begin
      mLock := UniformCallLock(mMethod);
      if (mLock <> '') and not (FInherited.TryGetValue(LowerCase(mMethod), mKnown) and SameText(mKnown, mLock)) then
      begin
        FInherited.AddOrSetValue(LowerCase(mMethod), mLock);
        mChanged := True;
      end;
    end;
    Inc(mRound);
  until not mChanged or (mRound > Length(FHidden));
end;

function TFieldLockScan.AccessLock(const AAccess: TFieldAccess): string;
begin
  Result := AAccess.Lock;
  if Result = '' then
  begin
    if not FInherited.TryGetValue(LowerCase(AAccess.Method), Result) then
    begin
      Result := '';
    end;
  end;
end;

// Steht die Lesestelle in einer ungeschützten Schreibstelle desselben Felds (FA := FA + […])? Die meldet schon.
function TFieldLockScan.InUnguardedWrite(const ARead: TFieldAccess; AWrites: TList<TFieldAccess>): Boolean;
var
  mWrite: TFieldAccess;
begin
  for mWrite in AWrites do
  begin
    if (AccessLock(mWrite) = '') and (ARead.Node.StartOffset >= mWrite.Statement.StartOffset) and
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
      mLock := AccessLock(mWrite);
      if mLock <> '' then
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
      if SameText(AccessLock(mWrite), ALock) and not mSeen.ContainsKey(mWrite.Method) then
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
    if AccessLock(mWrite) = '' then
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
    if (AccessLock(mRead) = '') and not InUnguardedWrite(mRead, mWrites) then
    begin
      FReport.Add(NodeRange(mRead.Node), Format(cTexts[TFieldLockText.UnguardedRead].Text,
        [mRead.Field, mCount, mLock, mMethods]), TRuleConfidence.Medium);
    end;
  end;
end;

procedure TFieldLockScan.Run(AClassDecl: TSyntaxNode; const ARoutines: TArray<TSyntaxNode>);
var
  mRoutine: TSyntaxNode;
  mField: string;
begin
  FClassName := AClassDecl.Name;
  ReadClass(AClassDecl.FindChild(TSyntaxKind.ClassType));
  if FFields = nil then
  begin
    Exit;
  end;
  for mRoutine in ARoutines do
  begin
    if SameText(ClassPart(mRoutine.Name), FClassName) and not IsLifetimeMethod(FContext.Text, mRoutine) then
    begin
      ScanRoutine(mRoutine);
    end;
  end;
  InheritLocks;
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
  TAtlasTextTables.Add('Rules.Builtin.Concurrency.FieldLock', cTexts);

end.
