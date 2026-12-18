/// <summary>Regel field-lock-inconsistent: Feld mal unter einer Sperre, mal ohne sie geschrieben.</summary>
/// <remarks>
/// Prüfregel field-lock-inconsistent (#3920; Teil von Rules.Builtin.Concurrency, dort registriert): Ein Feld wird in
/// Methoden seiner Klasse an mindestens zwei Stellen unter derselben Sperre geschrieben, an einer anderen Stelle aber
/// ohne Sperre. Gemeldet wird die ungeschützte Stelle.
///
/// Als Sperre gelten TMonitor.Enter/Exit(X), X.Enter/Leave bzw. X.Enter/Exit (TCriticalSection, TSpinLock),
/// X.Acquire/Release, X.BeginRead/EndRead und X.BeginWrite/EndWrite (TMultiReadExclusiveWriteSynchronizer,
/// TLightweightMREW), X.Lock/Unlock und EnterCriticalSection/LeaveCriticalSection(X); die Sperre heißt nach X. Ein
/// mit TAtlasSharedLock.New angelegtes Sperrobjekt wird über TMonitor gesperrt und zählt damit ebenso. Der Bereich
/// reicht von der Sperre bis zur Freigabe in derselben Anweisungsliste oder im finally eines folgenden try.
///
/// Konstruktoren, Destruktoren, AfterConstruction und BeforeDestruction zählen nicht (noch bzw. kein anderer Thread).
/// Eine private Methode, die in der Klasse nur unter derselben Sperre aufgerufen wird, gilt als geschützt. Ein Feld mit
/// dem Kommentar "// lock-free: &lt;Grund>" an seiner Deklaration bleibt still. Anonyme Methoden und lokale Routinen
/// werden nicht betrachtet (sie laufen woanders bzw. später).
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
  Rules.Trees;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen.</summary>
  TFieldLockText = (Title, Unguarded);

const
  cTexts: array[TFieldLockText] of TAtlasText = (
    (De: 'Feld meist unter Sperre geschrieben, hier ohne'; En: 'Field mostly written under a lock, here without'),
    (De: '%0:s wird an %1:d Stellen unter %2:s geschrieben (%3:s), hier ohne Sperre. Andere Threads können den ' +
      'Wert gleichzeitig ändern.';
     En: '%0:s is written at %1:d places under %2:s (%3:s), here without a lock. Other threads can change the ' +
      'value at the same time.'));

{$SCOPEDENUMS OFF}

const
  /// <summary>Methoden, die eine Sperre setzen bzw. lösen (X.M oder TMonitor.M(X)).</summary>
  cAcquire: array[0..4] of string = ('Enter', 'Acquire', 'BeginWrite', 'BeginRead', 'Lock');
  cRelease: array[0..5] of string = ('Leave', 'Exit', 'Release', 'EndWrite', 'EndRead', 'Unlock');
  /// <summary>Methoden, in denen noch bzw. kein anderer Thread auf das Objekt zugreift.</summary>
  cLifetimeMethods: array[0..1] of string = ('AfterConstruction', 'BeforeDestruction');
  cLockFreeMarker = 'lock-free:';

type
  /// <summary>Schreibstelle eines Felds in einer Methode.</summary>
  TFieldWrite = record
    Field: string;
    Method: string;
    Node: TSyntaxNode;
    Lock: string;
  end;

  /// <summary>Aufruf einer Methode derselben Klasse als Anweisung.</summary>
  TSelfCall = record
    Caller: string;
    Callee: string;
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
    FFields: TArray<string>;
    FPrivate: TArray<string>;
    FMethods: TArray<string>;
    FWrites: TList<TFieldWrite>;
    FCalls: TList<TSelfCall>;
    /// <summary>Sperre, unter der eine private Methode stets aufgerufen wird (Schlüssel in Kleinbuchstaben).</summary>
    FInherited: TDictionary<string, string>;
    procedure ReadClass(AClass: TSyntaxNode);
    function MarkedLockFree(AField: TSyntaxNode): Boolean;
    procedure ScanRoutine(ARoutine: TSyntaxNode);
    procedure ScanStatement(ARoutine: TSyntaxNode; const AEntry: TLockedNode);
    procedure AddWrite(ARoutine, ATarget: TSyntaxNode; const ALock: string);
    procedure AddSelfCall(ARoutine, AStatement: TSyntaxNode; const ALock: string);
    function CallerLock(const ACall: TSelfCall): string;
    function UniformCallLock(const AMethod: string): string;
    procedure InheritLocks;
    function WriteLock(const AWrite: TFieldWrite): string;
    function MainLock(const AField: string; out ACount: Integer): string;
    function LockedMethods(const AField, ALock: string): string;
    procedure ReportField(const AField: string);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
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

/// <summary>Sperre, die der Aufruf ACall setzt (AMethods = cAcquire) bzw. löst (cRelease); '' sonst. ARoutine:
/// Routine ohne Empfänger mit der Sperre als Argument (EnterCriticalSection).</summary>
function LockOfCall(const AText: string; const ACall: TMethodCall; const AMethods: array of string;
  const ARoutine: string): string;
var
  mReceiver: string;
begin
  Result := '';
  if (ACall.Receiver = nil) and SameText(ACall.Method, ARoutine) and (ACall.Call <> nil) and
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

function LockOf(const AText: string; AStatement: TSyntaxNode; const AMethods: array of string;
  const ARoutine: string): string;
var
  mCall: TMethodCall;
begin
  Result := '';
  if TryMethodCall(AStatement, mCall) then
  begin
    Result := LockOfCall(AText, mCall, AMethods, ARoutine);
  end;
end;

function AcquiredLock(const AText: string; AStatement: TSyntaxNode): string;
begin
  Result := LockOf(AText, AStatement, cAcquire, 'EnterCriticalSection');
end;

function ReleasedLock(const AText: string; AStatement: TSyntaxNode): string;
begin
  Result := LockOf(AText, AStatement, cRelease, 'LeaveCriticalSection');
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
    Result := LockOfCall(AText, mCall, ['TryEnter', 'TryAcquire'], '');
  end;
end;

/// <summary>Löst der finally-Teil des try ATry die Sperre ALock?</summary>
function FinallyReleases(const AText: string; ATry: TSyntaxNode; const ALock: string): Boolean;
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
    Result := Result or SameText(ReleasedLock(AText, mFinally[mIndex]), ALock);
  end;
end;

/// <summary>Sperre nach der Anweisung AStatement einer Anweisungsliste, wenn vorher ALock galt.</summary>
function LockAfter(const AText: string; AStatement: TSyntaxNode; const ALock: string): string;
var
  mLock: string;
begin
  Result := ALock;
  mLock := AcquiredLock(AText, AStatement);
  if mLock = '' then
  begin
    mLock := TryEnterLock(AText, AStatement);
  end;
  if mLock <> '' then
  begin
    Exit(mLock);
  end;
  if (ALock <> '') and (SameText(ReleasedLock(AText, AStatement), ALock) or
    ((AStatement.Kind = TSyntaxKind.TryStatement) and FinallyReleases(AText, AStatement, ALock))) then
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

constructor TFieldLockScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
  FWrites := TList<TFieldWrite>.Create;
  FCalls := TList<TSelfCall>.Create;
  FInherited := TDictionary<string, string>.Create;
end;

destructor TFieldLockScan.Destroy;
begin
  FInherited.Free;
  FCalls.Free;
  FWrites.Free;
  inherited;
end;

// Steht an der Deklaration des Felds ein Kommentar "lock-free:"?
function TFieldLockScan.MarkedLockFree(AField: TSyntaxNode): Boolean;
var
  mToken: TPascalToken;
begin
  for mToken in FContext.Tree.Tokens do
  begin
    if (mToken.Kind = TPascalTokenKind.Comment) and (mToken.StartPos.Line = AField.StartPos.Line) and
      ContainsText(mToken.Text, cLockFreeMarker) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

// Felder (ohne "lock-free:"), private Methoden und alle Methodennamen der Klasse.
procedure TFieldLockScan.ReadClass(AClass: TSyntaxNode);
var
  mIndex: Integer;
  mMember: TSyntaxNode;
  mName: string;
  mPrivate: Boolean;
begin
  mPrivate := False;
  for mIndex := 0 to AClass.ChildCount - 1 do
  begin
    mMember := AClass[mIndex];
    case mMember.Kind of
      TSyntaxKind.Visibility:
        mPrivate := EndsStr('private', mMember.Name);
      TSyntaxKind.Field:
        if not MarkedLockFree(mMember) then
        begin
          for mName in mMember.Name.Split([',']) do
          begin
            FFields := FFields + [Trim(mName)];
          end;
        end;
      TSyntaxKind.RoutineHeader:
        begin
          FMethods := FMethods + [mMember.Name];
          if mPrivate then
          begin
            FPrivate := FPrivate + [mMember.Name];
          end;
        end;
    end;
  end;
end;

procedure TFieldLockScan.AddWrite(ARoutine, ATarget: TSyntaxNode; const ALock: string);
var
  mWrite: TFieldWrite;
begin
  mWrite.Field := VariableName(ATarget);
  if (mWrite.Field = '') or not MatchText(mWrite.Field, FFields) or
    DeclaresLocalVariable(ARoutine, mWrite.Field) then
  begin
    Exit;
  end;
  mWrite.Method := MethodPart(ARoutine.Name);
  mWrite.Node := ATarget;
  mWrite.Lock := ALock;
  FWrites.Add(mWrite);
end;

// Aufruf M, M(…) oder Self.M(…) einer Methode der Klasse.
procedure TFieldLockScan.AddSelfCall(ARoutine, AStatement: TSyntaxNode; const ALock: string);
var
  mCall: TMethodCall;
  mSelfCall: TSelfCall;
begin
  mSelfCall.Callee := '';
  if TryMethodCall(AStatement, mCall) and
    ((mCall.Receiver = nil) or SameText(VariableName(mCall.Receiver), 'Self')) then
  begin
    mSelfCall.Callee := mCall.Method;
  end
  else if (AStatement.Kind = TSyntaxKind.CallStatement) and (AStatement.ChildCount = 1) and
    (AStatement[0].Kind = TSyntaxKind.Identifier) then
  begin
    mSelfCall.Callee := AStatement[0].Name;
  end;
  if MatchText(mSelfCall.Callee, FMethods) then
  begin
    mSelfCall.Caller := MethodPart(ARoutine.Name);
    mSelfCall.Lock := ALock;
    FCalls.Add(mSelfCall);
  end;
end;

// Merkt Schreibstellen und Aufrufe der Anweisung bzw. des Ausdrucks AEntry.Node.
procedure TFieldLockScan.ScanStatement(ARoutine: TSyntaxNode; const AEntry: TLockedNode);
var
  mNode: TSyntaxNode;
  mCall: TMethodCall;
begin
  mNode := AEntry.Node;
  if (mNode.Kind = TSyntaxKind.AssignStatement) and (mNode.ChildCount > 0) then
  begin
    AddWrite(ARoutine, mNode[0], AEntry.Lock);
  end
  else if mNode.Kind = TSyntaxKind.CallStatement then
  begin
    if TryMethodCall(mNode, mCall) and (mCall.Receiver = nil) and MatchText(mCall.Method, ['Inc', 'Dec']) and
      (mCall.Call <> nil) and (mCall.Call.ChildCount >= 2) then
    begin
      AddWrite(ARoutine, mCall.Call[1], AEntry.Lock);
    end;
    AddSelfCall(ARoutine, mNode, AEntry.Lock);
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
  mPending := TStack<TLockedNode>.Create;
  try
    mPending.Push(LockedNode(ARoutine.FindChild(TSyntaxKind.Block), ''));
    while mPending.Count > 0 do
    begin
      mEntry := mPending.Pop;
      if (mEntry.Node = nil) or (mEntry.Node.Kind in [TSyntaxKind.AnonymousMethod, TSyntaxKind.RoutineDecl]) then
      begin
        Continue;
      end;
      ScanStatement(ARoutine, mEntry);
      SetLength(mLocks, mEntry.Node.ChildCount);
      for mIndex := 0 to mEntry.Node.ChildCount - 1 do
      begin
        mLocks[mIndex] := mEntry.Lock;
        if IsStatementList(mEntry.Node) and (mIndex > 0) then
        begin
          mLocks[mIndex] := LockAfter(FContext.Text, mEntry.Node[mIndex - 1], mLocks[mIndex - 1]);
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
  mCall: TSelfCall;
  mLock: string;
  mFirst: Boolean;
begin
  Result := '';
  mFirst := True;
  for mCall in FCalls do
  begin
    if SameText(mCall.Callee, AMethod) then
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
end;

// Fixpunkt: private Methoden, die nur unter einer Sperre aufgerufen werden, erben sie (auch über Ketten).
procedure TFieldLockScan.InheritLocks;
var
  mChanged: Boolean;
  mMethod, mLock, mKnown: string;
  mRound: Integer;
begin
  mRound := 0;
  repeat
    mChanged := False;
    for mMethod in FPrivate do
    begin
      mLock := UniformCallLock(mMethod);
      if (mLock <> '') and not (FInherited.TryGetValue(LowerCase(mMethod), mKnown) and SameText(mKnown, mLock)) then
      begin
        FInherited.AddOrSetValue(LowerCase(mMethod), mLock);
        mChanged := True;
      end;
    end;
    Inc(mRound);
  until not mChanged or (mRound > Length(FPrivate));
end;

function TFieldLockScan.WriteLock(const AWrite: TFieldWrite): string;
begin
  Result := AWrite.Lock;
  if Result = '' then
  begin
    if not FInherited.TryGetValue(LowerCase(AWrite.Method), Result) then
    begin
      Result := '';
    end;
  end;
end;

// Sperre, unter der AField am häufigsten geschrieben wird, mit der Zahl dieser Stellen in ACount.
function TFieldLockScan.MainLock(const AField: string; out ACount: Integer): string;
var
  mCounts: TDictionary<string, Integer>;
  mWrite: TFieldWrite;
  mLock: string;
  mCount: Integer;
begin
  Result := '';
  ACount := 0;
  mCounts := TDictionary<string, Integer>.Create;
  try
    for mWrite in FWrites do
    begin
      mLock := WriteLock(mWrite);
      if SameText(mWrite.Field, AField) and (mLock <> '') then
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

// Methoden, in denen AField unter ALock geschrieben wird, durch Komma getrennt.
function TFieldLockScan.LockedMethods(const AField, ALock: string): string;
var
  mWrite: TFieldWrite;
  mMethods: TList<string>;
  mSeen: TDictionary<string, Boolean>;
begin
  mSeen := TDictionary<string, Boolean>.Create;
  mMethods := TList<string>.Create;
  try
    for mWrite in FWrites do
    begin
      if SameText(mWrite.Field, AField) and SameText(WriteLock(mWrite), ALock) and
        not mSeen.ContainsKey(mWrite.Method) then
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

// Meldet die ungeschützten Schreibstellen von AField, wenn mindestens zwei unter derselben Sperre stehen.
procedure TFieldLockScan.ReportField(const AField: string);
var
  mWrite: TFieldWrite;
  mLock, mMethods: string;
  mCount: Integer;
begin
  mLock := MainLock(AField, mCount);
  if mCount < 2 then
  begin
    Exit;
  end;
  mMethods := LockedMethods(AField, mLock);
  for mWrite in FWrites do
  begin
    if SameText(mWrite.Field, AField) and (WriteLock(mWrite) = '') then
    begin
      FReport.Add(NodeRange(mWrite.Node), Format(cTexts[TFieldLockText.Unguarded].Text,
        [mWrite.Field, mCount, mLock, mMethods]), TRuleConfidence.Medium);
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
begin
  if AContext.Tree = nil then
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
  for mClass in mClasses do
  begin
    mScan := TFieldLockScan.Create(AContext, AReport);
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
