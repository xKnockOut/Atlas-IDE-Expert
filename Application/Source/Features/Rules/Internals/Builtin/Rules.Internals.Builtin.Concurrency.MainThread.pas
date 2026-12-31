/// <summary>Nebenläufigkeitsregeln für den Hauptthread.</summary>
/// <remarks>
/// Nebenläufigkeitsregeln für den Hauptthread (Teil von Rules.Internals.Builtin.Concurrency, dort registriert):
/// processmessages-in-loop, queue-nil-in-package, blocking-call-in-main-thread.
/// </remarks>
unit Rules.Internals.Builtin.Concurrency.MainThread;

interface

uses
  System.SysUtils,
  Atlas.Common.Pascal.SyntaxTree,
  Rules.Contract,
  Atlas.Common.Semantics.Ancestry;

type
  TProcessMessagesInLoopRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

  TBlockingCallInMainThreadRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Position des Timeouts unter den Argumenten von ACall (ab 0); -1 ohne Timeout.</summary>
    class function TimeoutArgument(const ACall: string): Integer; static;
  end;

  TQueueNilInPackageRule = class(TInterfacedObject, IRule)
  public const
    cDefaultWrapper = 'TAtlasMainThread.Queue';
    cDefaultOkMarker = 'mainthread-ok';
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Aufruf, der AWrapper für AMethod (Queue oder ForceQueue) ersetzt: bei ForceQueue wird aus
    /// …Queue …ForceQueue. Enthält AWrapper eine Klammer, steht er so vor den übrigen Argumenten.</summary>
    class function WrapperCall(const AWrapper, AMethod: string): string; static;
  end;

/// <summary>Läuft die Methode ARoutine im Hauptthread: Methode eines Formulars oder Frames bzw. Ereignis-Handler
/// außerhalb eines Threads? AThreads: Thread-Klassen der Unit. Gemeinsam für blocking-call-in-main-thread und
/// sleep-polling-loop, damit beide dieselbe Warteschleife nicht doppelt melden.</summary>
function RunsInMainThread(AAncestry: TAncestry; const AThreads: TArray<string>; ARoutine: TSyntaxNode): Boolean;


implementation

uses
  System.JSON,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Rules.Internals.Builtin.RtlTypePatterns,
  Rules.Internals.Derived,
  Atlas.Common.Configuration.RuleOptions,
  Rules.Internals.Builtin.Concurrency.Syntax,
  Rules.Internals.Builtin.Concurrency.EntryPoints,
  Rules.Internals.Builtin.Concurrency.IoCalls,
  Rules.Internals.Builtin.Concurrency.CallChain,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Projects.Facts,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Projects.Contract.Group,
  Rules.Internals.Trees,
  Atlas.Common.Severity.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TConcurrencyMainThreadText = (ProcessMessagesTitle, ReentryLoop, ReentryHandler, QueueTitle, ReplaceWith,
    ReplaceWithEnd, AfterUnload, ThisPackage, BlockingTitle, InClickHandler, InEventHandler, WaitForSync, Blocks,
    SleepLoop, ProcessMessagesAdvice, BlockingCallAdvice, ChainBlocks, ChainSleepLoop, ChainThreadWait, ChainIoFile,
    ChainIoNet, ChainOthers, ChainOthersAtLeast, ChainDetailsHeader, ChainCallLine, ChainBlockLine, ChainMediumNote,
    ChainSleepLoopLine, ChainWaitForLine);

const
  cTexts: array[TConcurrencyMainThreadText] of TAtlasText = (
    (De: 'Application.ProcessMessages in Schleifen'; En: 'Application.ProcessMessages in loops'),
    (De: 'ProcessMessages in der Schleife erlaubt Wiedereintritt (zweiter Klick, Formular schließen).';
     En: 'ProcessMessages in the loop allows reentry (second click, closing the form).'),
    (De: 'ProcessMessages im Ereignis-Handler erlaubt Wiedereintritt (zweiter Klick, Formular schließen).';
     En: 'ProcessMessages in the event handler allows reentry (second click, closing the form).'),
    (De: 'TThread.Queue(nil, …) in einem Package'; En: 'TThread.Queue(nil, …) in a package'),
    (De: 'Durch '; En: 'Replace with '),
    (De: '…) ersetzen'; En: '…)'),
    (De: '%s(nil, …) in %s: der Eintrag kann nach dem Entladen des Packages laufen.';
     En: '%s(nil, …) in %s: the entry can run after the package is unloaded.'),
    (De: 'diesem Package'; En: 'this package'),
    (De: 'Blockierender Aufruf im Hauptthread'; En: 'Blocking call in the main thread'),
    (De: 'im Click-Handler'; En: 'in the click handler'),
    (De: 'im Ereignis-Handler '; En: 'in the event handler '),
    (De: 'WaitFor %s blockiert den Hauptthread; ruft %s Synchronize auf, hängt das Programm.';
     En: 'WaitFor %s blocks the main thread; if %s calls Synchronize, the program hangs.'),
    (De: '%s %s blockiert den Hauptthread; die Oberfläche friert ein.';
     En: '%s %s blocks the main thread; the user interface freezes.'),
    (De: 'Warteschleife mit Sleep %s blockiert den Hauptthread; die Oberfläche friert ein.';
     En: 'Waiting loop with Sleep %s blocks the main thread; the user interface freezes.'),
    (De: ' Besser die Arbeit in einen Thread oder TTask auslagern oder den Auslöser bis zum Ende sperren.';
     En: ' Better move the work into a thread or TTask or disable the trigger until the end.'),
    (De: ' Besser die Arbeit mit TTask.Run auslagern und das Ergebnis über TThread.Queue melden.';
     En: ' Better move the work to TTask.Run and report the result via TThread.Queue.'),
    (De: '%s blockiert den Hauptthread: %s.'; En: '%s blocks the main thread: %s.'),
    (De: 'Warteschleife mit Sleep blockiert den Hauptthread: %s.';
     En: 'Waiting loop with Sleep blocks the main thread: %s.'),
    (De: 'WaitFor %s blockiert den Hauptthread: %s; ruft der Thread Synchronize auf, hängt das Programm.';
     En: 'WaitFor %s blocks the main thread: %s; if the thread calls Synchronize, the program hangs.'),
    (De: '%s in einer Schleife blockiert den Hauptthread: %s.'; En: '%s in a loop blocks the main thread: %s.'),
    (De: 'Synchroner Netzaufruf %s blockiert den Hauptthread: %s.';
     En: 'Synchronous network call %s blocks the main thread: %s.'),
    (De: ' (weitere Einstiegspunkte: %d)'; En: ' (more entry points: %d)'),
    (De: ' (weitere Einstiegspunkte: mindestens %d)'; En: ' (more entry points: at least %d)'),
    (De: 'Aufrufkette vom Hauptthread:'; En: 'Call chain from the main thread:'),
    (De: '%s:%d  %s ruft %s auf'; En: '%s:%d  %s calls %s'),
    (De: '%s:%d  %s: %s'; En: '%s:%d  %s: %s'),
    (De: 'Mindestens ein Aufruf geht über ein Interface oder eine virtuelle Methode, die der Index nur einmal umgesetzt kennt.';
     En: 'At least one call goes through an interface or a virtual method that the index knows with a single implementation.'),
    (De: 'Sleep in einer Warteschleife'; En: 'Sleep in a waiting loop'),
    (De: 'WaitFor %s'; En: 'WaitFor %s'));

{$SCOPEDENUMS OFF}

function RunsInMainThread(AAncestry: TAncestry; const AThreads: TArray<string>; ARoutine: TSyntaxNode): Boolean;
var
  mOwner: string;
begin
  mOwner := ClassPart(ARoutine.Name);
  if (mOwner = '') or IsThreadClass(AAncestry, AThreads, mOwner) then
  begin
    Exit(False);
  end;
  Result := IsFormClass(AAncestry, mOwner) or IsEventHandler(ARoutine);
end;


{ TProcessMessagesInLoopRule }

function TProcessMessagesInLoopRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('processmessages-in-loop', TRuleSeverity.Hint,
    cTexts[TConcurrencyMainThreadText.ProcessMessagesTitle].Text);
end;

procedure TProcessMessagesInLoopRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mAllowIn: TArray<string>;

  function Allowed(const ARoutineName: string): Boolean;
  var
    mName: string;
  begin
    for mName in mAllowIn do
    begin
      if SameText(mName, ARoutineName) or SameText(mName, MethodPart(ARoutineName)) then
      begin
        Exit(True);
      end;
    end;
    Result := False;
  end;

  function IsProcessMessages(ANode: TSyntaxNode): Boolean;
  var
    mCall: TMethodCall;
  begin
    Result := TryMethodCall(ANode, mCall) and SameText(mCall.Method, 'ProcessMessages') and
      (mCall.Receiver <> nil) and SameText(MethodPart(NodeText(AContext.Text, mCall.Receiver)), 'application');
  end;

  // Meldet ProcessMessages an ANode in einer Schleife (ALoops > 0) oder direkt im Ereignis-Handler.
  procedure ReportProcessMessages(ANode: TSyntaxNode; ALoops: Integer; AHandler: Boolean);
  begin
    if ALoops > 0 then
    begin
      AReport.Add(NodeRange(ANode), cTexts[TConcurrencyMainThreadText.ReentryLoop].Text +
        cTexts[TConcurrencyMainThreadText.ProcessMessagesAdvice].Text, TRuleConfidence.Medium);
    end
    else if AHandler then
    begin
      AReport.Add(NodeRange(ANode), cTexts[TConcurrencyMainThreadText.ReentryHandler].Text +
        cTexts[TConcurrencyMainThreadText.ProcessMessagesAdvice].Text, TRuleConfidence.Medium);
    end;
  end;

  procedure Visit(ANode: TSyntaxNode; ALoops: Integer; AHandler, AAllowed: Boolean);
  var
    mPending: TStack<TSyntaxNode>;
    mLoopStack: TStack<Integer>;
    mHandlers, mAlloweds: TStack<Boolean>;
    mNode: TSyntaxNode;
    mIndex, mLoops: Integer;
    mHandler, mIsAllowed: Boolean;
  begin
    // Iterativ (tiefe Bäume sprengen den Stapel nicht); parallele Stapel führen ALoops, AHandler und AAllowed je Knoten
    // mit.
    mPending := TStack<TSyntaxNode>.Create;
    mLoopStack := TStack<Integer>.Create;
    mHandlers := TStack<Boolean>.Create;
    mAlloweds := TStack<Boolean>.Create;
    try
      mPending.Push(ANode);
      mLoopStack.Push(ALoops);
      mHandlers.Push(AHandler);
      mAlloweds.Push(AAllowed);
      while mPending.Count > 0 do
      begin
        mNode := mPending.Pop;
        mLoops := mLoopStack.Pop;
        mHandler := mHandlers.Pop;
        mIsAllowed := mAlloweds.Pop;
        // Anonyme Methoden laufen später oder in einem Thread (dort meldet thread-vcl-access).
        if mNode.Kind = TSyntaxKind.AnonymousMethod then
        begin
          Continue;
        end;
        if mNode.Kind = TSyntaxKind.RoutineDecl then
        begin
          mHandler := IsEventHandler(mNode);
          mIsAllowed := Allowed(mNode.Name);
          mLoops := 0;
        end
        else if (mNode.Kind = TSyntaxKind.CallStatement) and not mIsAllowed and IsProcessMessages(mNode) then
        begin
          ReportProcessMessages(mNode, mLoops, mHandler);
          Continue;
        end;
        if mNode.Kind in [TSyntaxKind.ForStatement, TSyntaxKind.ForInStatement, TSyntaxKind.WhileStatement,
          TSyntaxKind.RepeatStatement] then
        begin
          Inc(mLoops);
        end;
        for mIndex := mNode.ChildCount - 1 downto 0 do
        begin
          mPending.Push(mNode[mIndex]);
          mLoopStack.Push(mLoops);
          mHandlers.Push(mHandler);
          mAlloweds.Push(mIsAllowed);
        end;
      end;
    finally
      mAlloweds.Free;
      mHandlers.Free;
      mLoopStack.Free;
      mPending.Free;
    end;
  end;

begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  mAllowIn := TRuleOptions.Strings(AContext.Options, 'allowIn', nil);
  Visit(AContext.Tree.Root, 0, False, False);
end;

type
  /// <summary>Ein Lauf von queue-nil-in-package über eine Unit eines Packages.</summary>
  TQueueNilScan = class
  private
    /// <summary>Nimmt die Befunde auf.</summary>
    FReport: IRuleReport;
    /// <summary>Token der Unit.</summary>
    FTokens: TArray<TPascalToken>;
    /// <summary>Indizes der Token in FTokens ohne Kommentare und Direktiven.</summary>
    FCode: TArray<Integer>;
    /// <summary>Aufruf, der als Ersatz vorgeschlagen wird (Option wrapper).</summary>
    FWrapper: string;
    /// <summary>Kommentartext, der eine Zeile ausnimmt (Option okMarker).</summary>
    FOkMarker: string;
    /// <summary>Name des Packages für die Meldung.</summary>
    FWhere: string;
    /// <summary>Methoden, deren Einträge die Unit mit RemoveQueuedEvents wieder entfernt.</summary>
    FRemoved: TArray<string>;
    /// <summary>Token an der Stelle APosition von FCode.</summary>
    function Token(APosition: Integer): TPascalToken;
    /// <summary>Steht in der Zeile ALine ein Kommentar mit der Ausnahme?</summary>
    function MarkedOk(ALine: Integer): Boolean;
    /// <summary>Anzahl der Argumente ab der öffnenden Klammer AOpen; -1 ohne schließende Klammer.</summary>
    function ArgumentCount(AOpen: Integer): Integer;
    /// <summary>Steht an AStart TThread.Queue(nil, bzw. TThread.ForceQueue(nil,?</summary>
    function IsQueueNilAt(AStart: Integer): Boolean;
    /// <summary>Merkt die Methode, wenn an AStart RemoveQueuedEvents(Methode) steht.</summary>
    procedure ReadRemoval(AStart: Integer);
    /// <summary>Reiht der Aufruf an AStart eine Methode ein, deren Einträge die Unit selbst wieder entfernt?</summary>
    function IsRemovedAgain(AStart: Integer): Boolean;
    /// <summary>Meldet den Aufruf an der Stelle AStart von FCode, wenn er mit nil einreiht und die Zeile nicht
    /// ausgenommen ist.</summary>
    procedure CheckAt(AStart: Integer);
  public
    /// <summary>Übernimmt, was die Prüfschritte gemeinsam brauchen.</summary>
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Prüft die Unit und meldet die Befunde.</summary>
    procedure Run;
  end;

{ TQueueNilScan }

constructor TQueueNilScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create;
  FReport := AReport;
  FWhere := cTexts[TConcurrencyMainThreadText.ThisPackage].Text;
  if AContext.ProjectName <> '' then
  begin
    FWhere := AContext.ProjectName + '.bpl';
  end;
  FWrapper := TRuleOptions.Text(AContext.Options, 'wrapper', TQueueNilInPackageRule.cDefaultWrapper);
  FOkMarker := TRuleOptions.Text(AContext.Options, 'okMarker', TQueueNilInPackageRule.cDefaultOkMarker);
  FTokens := AContext.Tree.Tokens;
end;

function TQueueNilScan.Token(APosition: Integer): TPascalToken;
begin
  Result := FTokens[FCode[APosition]];
end;

function TQueueNilScan.MarkedOk(ALine: Integer): Boolean;
var
  mItem: TPascalToken;
begin
  for mItem in FTokens do
  begin
    if (mItem.Kind = TPascalTokenKind.Comment) and (mItem.StartPos.Line <= ALine) and (mItem.EndPos.Line >= ALine) and
      ContainsText(mItem.Text, FOkMarker) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TQueueNilScan.ArgumentCount(AOpen: Integer): Integer;
var
  mPosition, mDepth: Integer;
begin
  Result := 1;
  mDepth := 0;
  for mPosition := AOpen to High(FCode) do
  begin
    if Token(mPosition).IsSymbol('(') or Token(mPosition).IsSymbol('[') then
    begin
      Inc(mDepth);
    end
    else if Token(mPosition).IsSymbol(')') or Token(mPosition).IsSymbol(']') then
    begin
      Dec(mDepth);
      if mDepth = 0 then
      begin
        Exit;
      end;
    end
    // Kommas in anonymen Methoden stehen in eigenen Klammern; begin … end zählt nicht.
    else if (mDepth = 1) and Token(mPosition).IsSymbol(',') then
    begin
      Inc(Result);
    end;
  end;
  Result := -1;
end;

function TQueueNilScan.IsQueueNilAt(AStart: Integer): Boolean;
begin
  Result := (AStart + 5 <= High(FCode)) and SameText(Token(AStart).Text, 'TThread') and
    Token(AStart + 1).IsSymbol('.') and Token(AStart + 3).IsSymbol('(');
  Result := Result and Token(AStart + 4).IsKeyword('nil') and Token(AStart + 5).IsSymbol(',') and
    MatchText(Token(AStart + 2).Text, ['Queue', 'ForceQueue']);
end;

procedure TQueueNilScan.ReadRemoval(AStart: Integer);
var
  mPosition: Integer;
begin
  if not SameText(Token(AStart).Text, 'RemoveQueuedEvents') or (AStart >= High(FCode)) or
    not Token(AStart + 1).IsSymbol('(') then
  begin
    Exit;
  end;
  mPosition := AStart + 2;
  while (mPosition < High(FCode)) and not Token(mPosition).IsSymbol(')') do
  begin
    Inc(mPosition);
  end;
  // Die Methode ist das letzte Argument: RemoveQueuedEvents(Fertig), RemoveQueuedEvents(nil, Self.Fertig).
  if Token(mPosition - 1).Kind = TPascalTokenKind.Identifier then
  begin
    FRemoved := FRemoved + [Token(mPosition - 1).Text];
  end;
end;

function TQueueNilScan.IsRemovedAgain(AStart: Integer): Boolean;
var
  mName: Integer;
begin
  mName := AStart + 6;
  if (mName + 2 <= High(FCode)) and SameText(Token(mName).Text, 'Self') and Token(mName + 1).IsSymbol('.') then
  begin
    Inc(mName, 2);
  end;
  Result := (mName < High(FCode)) and MatchText(Token(mName).Text, FRemoved) and
    (Token(mName + 1).IsSymbol(')') or Token(mName + 1).IsSymbol(','));
end;

procedure TQueueNilScan.CheckAt(AStart: Integer);
var
  mMethod: string;
  mComma: Integer;
  mRange, mReplace: TTextRange;
  mFixes: TArray<TRuleFix>;
begin
  // TThread . Queue|ForceQueue ( nil ,
  if not IsQueueNilAt(AStart) or IsRemovedAgain(AStart) or MarkedOk(Token(AStart).StartPos.Line) then
  begin
    Exit;
  end;
  mMethod := Token(AStart + 2).Text;
  mComma := AStart + 5;
  mRange := TTextRange.Create(Token(AStart).StartPos, Token(AStart + 4).EndPos);
  mFixes := nil;
  // Nur mit genau zwei Argumenten: die Verzögerung von ForceQueue kennt der Wrapper nicht.
  if ArgumentCount(AStart + 3) = 2 then
  begin
    mReplace := TTextRange.Create(Token(AStart).StartPos, Token(mComma).EndPos);
    // Steht das nächste Argument in derselben Zeile, fällt der Leerraum davor mit weg.
    if (mComma < High(FCode)) and (Token(mComma + 1).StartPos.Line = Token(mComma).EndPos.Line) then
    begin
      mReplace.EndPos := Token(mComma + 1).StartPos;
    end;
    mFixes := [TRuleFix.Create(cTexts[TConcurrencyMainThreadText.ReplaceWith].Text +
      TQueueNilInPackageRule.WrapperCall(FWrapper, mMethod) + cTexts[TConcurrencyMainThreadText.ReplaceWithEnd].Text,
      [TTextEdit.Create(mReplace, TQueueNilInPackageRule.WrapperCall(FWrapper, mMethod))])];
  end;
  FReport.Add(mRange, cTexts[TConcurrencyMainThreadText.AfterUnload].Fmt([mMethod, FWhere]), mFixes);
end;

procedure TQueueNilScan.Run;
var
  mIndex: Integer;
begin
  FCode := nil;
  for mIndex := 0 to High(FTokens) do
  begin
    if not (FTokens[mIndex].Kind in [TPascalTokenKind.Comment, TPascalTokenKind.Directive]) then
    begin
      FCode := FCode + [mIndex];
    end;
  end;
  FRemoved := nil;
  for mIndex := 0 to High(FCode) do
  begin
    ReadRemoval(mIndex);
  end;
  for mIndex := 0 to High(FCode) do
  begin
    if FTokens[FCode[mIndex]].Kind = TPascalTokenKind.Identifier then
    begin
      CheckAt(mIndex);
    end;
  end;
end;

{ TQueueNilInPackageRule }

function TQueueNilInPackageRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('queue-nil-in-package', TRuleSeverity.Warning,
    cTexts[TConcurrencyMainThreadText.QueueTitle].Text);
end;

procedure TQueueNilInPackageRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mKind: TApplicationKind;
  mScan: TQueueNilScan;
begin
  if (AContext.Tree = nil) or (AContext.Text = '') then
  begin
    Exit;
  end;
  mKind := AContext.Application;
  // Ohne Projekt: die .dpk selbst.
  if mKind = TApplicationKind.Unknown then
  begin
    mKind := TProjectFacts.ApplicationKind('', AContext.Text);
  end;
  if mKind <> TApplicationKind.Package then
  begin
    Exit;
  end;
  mScan := TQueueNilScan.Create(AContext, AReport);
  try
    mScan.Run;
  finally
    mScan.Free;
  end;
end;

class function TQueueNilInPackageRule.WrapperCall(const AWrapper, AMethod: string): string;
var
  mName, mRest: string;
  mParen: Integer;
begin
  mParen := Pos('(', AWrapper);
  if mParen > 0 then
  begin
    mName := TrimRight(Copy(AWrapper, 1, mParen - 1));
    mRest := Copy(AWrapper, mParen, MaxInt);
  end
  else
  begin
    mName := AWrapper;
    mRest := '(';
  end;
  if SameText(AMethod, 'ForceQueue') and EndsText('Queue', mName) and not EndsText('ForceQueue', mName) then
  begin
    mName := Copy(mName, 1, Length(mName) - Length('Queue')) + 'ForceQueue';
  end;
  Result := mName + mRest;
end;

{ TBlockingCallInMainThreadRule }

const
  cWindowsWaitCalls: array[0..2] of string = ('Sleep', 'WaitForSingleObject', 'WaitForMultipleObjects');

{ TBlockingCallInMainThreadRule }

function TBlockingCallInMainThreadRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('blocking-call-in-main-thread', TRuleSeverity.Warning,
    cTexts[TConcurrencyMainThreadText.BlockingTitle].Text);
end;

{$SCOPEDENUMS ON}
type
  /// <summary>Art eines blockierenden Aufrufs: lange Wartezeit aus calls, kurzes Sleep in einer Warteschleife, WaitFor
  /// auf einem Thread, Dateiaufruf in einer Schleife und synchroner Netzaufruf aus ioCalls.</summary>
  TBlockingKind = (Long, SleepLoop, ThreadWait, IoFile, IoNet);

  /// <summary>Rolle der Routine, die der Abstieg gerade besucht: Main läuft im Hauptthread (Befunde dort direkt),
  /// Candidate nicht (Befunde nur mit Kette zu einem Einstiegspunkt), Other nie. Die Rolle steht erst fest, wenn ein
  /// blockierender Aufruf in der Routine vorkommt (Undecided): Die meisten Routinen haben keinen.</summary>
  TRoutineRole = (Undecided, Main, Candidate, Other);
{$SCOPEDENUMS OFF}

  /// <summary>Blockierender Aufruf in einer Routine.</summary>
  TBlockingSite = record
    Routine: TSyntaxNode;
    Range: TTextRange;
    Kind: TBlockingKind;
    /// <summary>Long und die Aufrufe aus ioCalls: Text des Aufrufs; ThreadWait: der Thread; sonst leer.</summary>
    Subject: string;
  end;

  /// <summary>Stand des Abstiegs durch den Baum.</summary>
  TScanFrame = record
    Node: TSyntaxNode;
    /// <summary>Routine mit Rumpf auf oberster Ebene, in der der Knoten steht; nil außerhalb.</summary>
    Routine: TSyntaxNode;
    Loop: TSyntaxNode;
    Role: TRoutineRole;
  end;

  /// <summary>Ein Lauf von TBlockingCallInMainThreadRule über eine Unit: Kontext, Bericht und der gemeinsame
  /// Zustand der Prüfschritte. Check legt ihn an und ruft Run.</summary>
  TBlockingCallInMainThreadScan = class
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FCalls: TArray<string>;
    FMaxSleep: Integer;
    FAncestry: TAncestry;
    FThreads: TArray<string>;
    // Nur mit maxDepth > 0: Einstiegspunkte der Datei, ioCalls, Kettensuche und die Aufrufe, die auf eine Kette warten.
    FEntries: TMainThreadEntryPoints;
    FIo: TBlockingIoCalls;
    FChains: TBlockingCallChains;
    FSites: TList<TBlockingSite>;
    FChainCache: TDictionary<TSyntaxNode, TBlockingChain>;
    function InMainThread(ARoutine: TSyntaxNode): Boolean;
    function RoleOf(ARoutine: TSyntaxNode): TRoutineRole;
    function Milliseconds(ANode: TSyntaxNode): Integer;
    function MentionsProcessMessages(ANode: TSyntaxNode): Boolean;
    function Where(ARoutine: TSyntaxNode): string;
    function IsBlockingCall(ACallee: TSyntaxNode): Boolean;
    function IsFinishedOf(ANode: TSyntaxNode; const AReceiver: string): Boolean;
    procedure FinishedMentions(ACondition: TSyntaxNode; const AReceiver: string; out ANegated, APlain: Boolean);
    class function MentionsExit(ANode: TSyntaxNode): Boolean; static;
    function FinishedKnown(ACallee, ARoutine: TSyntaxNode): Boolean;
    function TimeoutOf(const AName: string; AArgs: TSyntaxNode; out ATimeout: Integer): Boolean;
    function LongVerdict(ACallee, AArgs, ARoutine: TSyntaxNode; var ASite: TBlockingSite): Boolean;
    function CallsVerdict(ACallee, AArgs: TSyntaxNode; const AFrame: TScanFrame; var ASite: TBlockingSite): Boolean;
    function IoVerdict(ACallee, ANode: TSyntaxNode; var ASite: TBlockingSite): Boolean;
    function ConfidenceOf(const ASite: TBlockingSite; const AChain: TBlockingChain): TRuleConfidence;
    function Describe(const ASite: TBlockingSite): string;
    function ChainText(const AChain: TBlockingChain): string;
    function ChainDetails(const ASite: TBlockingSite; const AChain: TBlockingChain): string;
    procedure ReportChained(const ASite: TBlockingSite; const AChain: TBlockingChain);
    procedure ReportDirect(const ASite: TBlockingSite);
    function ChainOf(ARoutine: TSyntaxNode; out AChain: TBlockingChain): Boolean;
    procedure ReportSites;
    procedure CheckCall(ACallee, AArgs, ANode: TSyntaxNode; var AFrame: TScanFrame);
    procedure Enter(ANode: TSyntaxNode; var AFrame: TScanFrame);
    procedure CheckNode(ANode: TSyntaxNode; var AFrame: TScanFrame);
    procedure Visit(ANode: TSyntaxNode);
    procedure Prepare;
    procedure Release;
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    destructor Destroy; override;
    procedure Run;
  end;

{ TBlockingCallInMainThreadScan }

constructor TBlockingCallInMainThreadScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
end;

destructor TBlockingCallInMainThreadScan.Destroy;
begin
  Release;
  inherited;
end;

// Alles, was nur mit maxDepth > 0 gebraucht wird, freigeben (vor FAncestry: Die Kettensuche hält sie).
procedure TBlockingCallInMainThreadScan.Release;
begin
  FreeAndNil(FChainCache);
  FreeAndNil(FSites);
  FreeAndNil(FChains);
  FreeAndNil(FIo);
  FreeAndNil(FEntries);
end;

// Läuft ARoutine im Hauptthread: Methode eines Formulars oder Frames bzw. Ereignis-Handler außerhalb eines Threads, mit
// maxDepth > 0 auch jeder gewählte Einstiegspunkt (entryPoints).
function TBlockingCallInMainThreadScan.InMainThread(ARoutine: TSyntaxNode): Boolean;
begin
  Result := RunsInMainThread(FAncestry, FThreads, ARoutine) or ((FEntries <> nil) and FEntries.IsEntry(ARoutine));
end;

function TBlockingCallInMainThreadScan.RoleOf(ARoutine: TSyntaxNode): TRoutineRole;
begin
  Result := TRoutineRole.Other;
  if InMainThread(ARoutine) then
  begin
    Result := TRoutineRole.Main;
  end
  else if (FChains <> nil) and not FEntries.IsThreadMethod(ARoutine) and FChains.Usable then
  begin
    Result := TRoutineRole.Candidate;
  end;
end;

// Timeout in Millisekunden: Zahl, INFINITE = MaxInt; -1 = unbekannt.
function TBlockingCallInMainThreadScan.Milliseconds(ANode: TSyntaxNode): Integer;
begin
  if (ANode.Kind = TSyntaxKind.Identifier) and SameText(ANode.Name, 'INFINITE') then
  begin
    Exit(MaxInt);
  end;
  if (ANode.Kind <> TSyntaxKind.Literal) or not TryStrToInt(ANode.Name, Result) then
  begin
    Result := -1;
  end;
end;

function TBlockingCallInMainThreadScan.MentionsProcessMessages(ANode: TSyntaxNode): Boolean;
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  Result := False;
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ANode);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if (mNode.Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess]) and
        SameText(mNode.Name, 'ProcessMessages') then
      begin
        Exit(True);
      end;
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        mPending.Push(mNode[mIndex]);
      end;
    end;
  finally
    mPending.Free;
  end;
end;

function TBlockingCallInMainThreadScan.Where(ARoutine: TSyntaxNode): string;
var
  mMethod: string;
begin
  mMethod := MethodPart(ARoutine.Name);
  if EndsText('Click', mMethod) then
  begin
    Result := cTexts[TConcurrencyMainThreadText.InClickHandler].Text;
  end
  else if IsEventHandler(ARoutine) then
  begin
    Result := cTexts[TConcurrencyMainThreadText.InEventHandler].Text + mMethod;
  end
  else
  begin
    Result := 'in ' + mMethod;
  end;
end;

// Ist ACallee ein geprüfter blockierender Aufruf? Sleep und die Wait-Funktionen der Windows-API ohne Empfänger
// (oder Winapi.Windows.…), WaitFor und Wait mit Empfänger.
function TBlockingCallInMainThreadScan.IsBlockingCall(ACallee: TSyntaxNode): Boolean;
begin
  if MatchText(ACallee.Name, cWindowsWaitCalls) then
  begin
    Result := (ACallee.Kind <> TSyntaxKind.MemberAccess) or MatchText(SourceText(FContext.Text, ACallee[0]),
      ['Windows', 'Winapi.Windows']);
  end
  else
  begin
    Result := not MatchText(ACallee.Name, ['WaitFor', 'Wait']) or (ACallee.Kind = TSyntaxKind.MemberAccess);
  end;
  Result := Result and MatchText(ACallee.Name, FCalls);
end;

// Ist ANode AReceiver.Finished (Leerraum zählt nicht)?
function TBlockingCallInMainThreadScan.IsFinishedOf(ANode: TSyntaxNode; const AReceiver: string): Boolean;
begin
  Result := (ANode.Kind = TSyntaxKind.MemberAccess) and SameText(ANode.Name, 'Finished') and
    (ANode.ChildCount = 1) and SameText(StringReplace(SourceText(FContext.Text, ANode[0]), ' ', '', [rfReplaceAll]),
    AReceiver);
end;

// Ist der Thread vor WaitFor (ACallee) schon fertig? Ja hinter "if … not X.Finished … then … Exit" in derselben
// Routine und in "if … X.Finished … then X.WaitFor": WaitFor wartet dann nicht mehr, sondern holt nur den
// Ausgang ab (Abfrage per Timer).
function TBlockingCallInMainThreadScan.FinishedKnown(ACallee, ARoutine: TSyntaxNode): Boolean;
var
  mNode: TSyntaxNode;
  mReceiver: string;
  mInThen, mNegated, mPlain: Boolean;
begin
  Result := False;
  if (ACallee.Kind <> TSyntaxKind.MemberAccess) or (ACallee.ChildCount <> 1) then
  begin
    Exit;
  end;
  mReceiver := StringReplace(SourceText(FContext.Text, ACallee[0]), ' ', '', [rfReplaceAll]);
  for mNode in TSyntaxNode.PreOrder(ARoutine) do
  begin
    if (mNode.Kind <> TSyntaxKind.IfStatement) or (mNode.ChildCount < 2) or
      (mNode.StartOffset >= ACallee.StartOffset) then
    begin
      Continue;
    end;
    FinishedMentions(mNode[0], mReceiver, mNegated, mPlain);
    mInThen := (ACallee.StartOffset >= mNode[1].StartOffset) and (ACallee.EndOffset <= mNode[1].EndOffset);
    if (mPlain and mInThen) or (mNegated and (ACallee.StartOffset >= mNode.EndOffset) and MentionsExit(mNode[1])) then
    begin
      Exit(True);
    end;
  end;
end;

// Fragt die Bedingung ACondition "not AReceiver.Finished" (ANegated) bzw. "AReceiver.Finished" ohne not (APlain) ab?
procedure TBlockingCallInMainThreadScan.FinishedMentions(ACondition: TSyntaxNode; const AReceiver: string;
  out ANegated, APlain: Boolean);
var
  mInner: TSyntaxNode;
begin
  ANegated := False;
  APlain := False;
  for mInner in TSyntaxNode.PreOrder(ACondition) do
  begin
    if (mInner.Kind = TSyntaxKind.UnaryExpr) and SameText(mInner.Name, 'not') and (mInner.ChildCount = 1) and
      IsFinishedOf(mInner[0], AReceiver) then
    begin
      ANegated := True;
    end
    else if IsFinishedOf(mInner, AReceiver) and not ((mInner.Parent.Kind = TSyntaxKind.UnaryExpr) and
      SameText(mInner.Parent.Name, 'not')) then
    begin
      APlain := True;
    end;
  end;
end;

// Steht in ANode ein Exit?
class function TBlockingCallInMainThreadScan.MentionsExit(ANode: TSyntaxNode): Boolean;
var
  mInner: TSyntaxNode;
begin
  for mInner in TSyntaxNode.PreOrder(ANode) do
  begin
    if (mInner.Kind = TSyntaxKind.Identifier) and SameText(mInner.Name, 'Exit') then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

// Timeout des Aufrufs AName mit den Argumenten AArgs (MaxInt ohne Timeout-Argument); False bei Sleep ohne
// Argument.
function TBlockingCallInMainThreadScan.TimeoutOf(const AName: string; AArgs: TSyntaxNode;
  out ATimeout: Integer): Boolean;
var
  mPosition: Integer;
begin
  mPosition := TBlockingCallInMainThreadRule.TimeoutArgument(AName);
  ATimeout := MaxInt;
  Result := True;
  if (mPosition >= 0) and (AArgs <> nil) and (AArgs.ChildCount > mPosition + 1) then
  begin
    ATimeout := Milliseconds(AArgs[mPosition + 1]);
  end
  else
  begin
    Result := not SameText(AName, 'Sleep');
  end;
end;

// Ist der Aufruf ACallee ein langer oder unbegrenzter blockierender Aufruf? WaitFor auf einem Thread warnt vor dem
// Synchronize-Stillstand (ThreadWait), außer der Thread ist schon fertig.
function TBlockingCallInMainThreadScan.LongVerdict(ACallee, AArgs, ARoutine: TSyntaxNode;
  var ASite: TBlockingSite): Boolean;
var
  mReceiver: string;
begin
  mReceiver := '';
  if ACallee.Kind = TSyntaxKind.MemberAccess then
  begin
    mReceiver := VariableName(ACallee[0]);
  end;
  if SameText(ACallee.Name, 'WaitFor') and ((AArgs = nil) or (AArgs.ChildCount = 1)) and (mReceiver <> '') then
  begin
    ASite.Kind := TBlockingKind.ThreadWait;
    ASite.Subject := mReceiver;
    Exit(not FinishedKnown(ACallee, ARoutine));
  end;
  ASite.Kind := TBlockingKind.Long;
  if AArgs <> nil then
  begin
    ASite.Subject := SourceText(FContext.Text, AArgs);
  end
  else
  begin
    ASite.Subject := SourceText(FContext.Text, ACallee);
  end;
  Result := True;
end;

// Steht ACallee in der Liste calls und blockiert es? ACallee: Identifier oder MemberAccess mit dem Namen; AArgs: Aufruf
// mit Argumenten oder nil.
function TBlockingCallInMainThreadScan.CallsVerdict(ACallee, AArgs: TSyntaxNode; const AFrame: TScanFrame;
  var ASite: TBlockingSite): Boolean;
var
  mTimeout: Integer;
begin
  Result := False;
  if not IsBlockingCall(ACallee) or not TimeoutOf(ACallee.Name, AArgs, mTimeout) then
  begin
    Exit;
  end;
  if (mTimeout < 0) or (mTimeout >= FMaxSleep) then
  begin
    Result := LongVerdict(ACallee, AArgs, AFrame.Routine, ASite);
  end
  // Kurzes Sleep nur in einer Warteschleife ohne ProcessMessages.
  else if SameText(ACallee.Name, 'Sleep') and (AFrame.Loop <> nil) and not MentionsProcessMessages(AFrame.Loop) then
  begin
    ASite.Kind := TBlockingKind.SleepLoop;
    Result := True;
  end;
end;

// Steht ACallee (im Aufruf ANode) in der Liste ioCalls und blockiert es in dieser Lage?
function TBlockingCallInMainThreadScan.IoVerdict(ACallee, ANode: TSyntaxNode; var ASite: TBlockingSite): Boolean;
var
  mKind: TIoCallKind;
begin
  Result := False;
  if (FIo = nil) or (ACallee.Kind <> TSyntaxKind.MemberAccess) then
  begin
    Exit;
  end;
  mKind := FIo.Classify(ACallee, TBlockingIoCalls.InLoopBody(ANode));
  if mKind = TIoCallKind.None then
  begin
    Exit;
  end;
  ASite.Kind := TBlockingKind.IoFile;
  if mKind = TIoCallKind.Network then
  begin
    ASite.Kind := TBlockingKind.IoNet;
  end;
  ASite.Subject := SourceText(FContext.Text, ACallee);
  Result := True;
end;

// Sichere Kette und Aufrufe, die schon heute nur mittlere Sicherheit haben: hoch; sonst mittel.
function TBlockingCallInMainThreadScan.ConfidenceOf(const ASite: TBlockingSite;
  const AChain: TBlockingChain): TRuleConfidence;
begin
  Result := TRuleConfidence.High;
  if AChain.Medium or (ASite.Kind in [TBlockingKind.SleepLoop, TBlockingKind.ThreadWait]) then
  begin
    Result := TRuleConfidence.Medium;
  end;
end;

// Der blockierende Aufruf in wenigen Worten, für die letzte Zeile der Kette.
function TBlockingCallInMainThreadScan.Describe(const ASite: TBlockingSite): string;
begin
  case ASite.Kind of
    TBlockingKind.SleepLoop:
      Result := cTexts[TConcurrencyMainThreadText.ChainSleepLoopLine].Text;
    TBlockingKind.ThreadWait:
      Result := cTexts[TConcurrencyMainThreadText.ChainWaitForLine].Fmt([ASite.Subject]);
  else
    Result := ASite.Subject;
  end;
end;

// Die Kette für die Meldung: TfrmExport.btnExportClick → TVorlagenLader.WarteAufDienst, gegebenenfalls mit der Zahl
// der übrigen Einstiegspunkte.
function TBlockingCallInMainThreadScan.ChainText(const AChain: TBlockingChain): string;
var
  mLink: TChainLink;
begin
  Result := '';
  for mLink in AChain.Links do
  begin
    if Result <> '' then
    begin
      Result := Result + ' → ';
    end;
    Result := Result + mLink.Routine;
  end;
  if AChain.Others > 0 then
  begin
    if AChain.Truncated then
    begin
      Result := Result + cTexts[TConcurrencyMainThreadText.ChainOthersAtLeast].Fmt([AChain.Others]);
    end
    else
    begin
      Result := Result + cTexts[TConcurrencyMainThreadText.ChainOthers].Fmt([AChain.Others]);
    end;
  end;
end;

// Die ganze Kette mit Datei:Zeile je Glied für Hover und explain_finding.
function TBlockingCallInMainThreadScan.ChainDetails(const ASite: TBlockingSite; const AChain: TBlockingChain): string;
var
  mIndex: Integer;
  mLink: TChainLink;
begin
  Result := cTexts[TConcurrencyMainThreadText.ChainDetailsHeader].Text;
  for mIndex := 0 to High(AChain.Links) - 1 do
  begin
    mLink := AChain.Links[mIndex];
    Result := Result + #10 + cTexts[TConcurrencyMainThreadText.ChainCallLine].Fmt([ExtractFileName(mLink.FileName),
      mLink.Site.StartPos.Line + 1, mLink.Routine, AChain.Links[mIndex + 1].Routine]);
  end;
  mLink := AChain.Links[High(AChain.Links)];
  Result := Result + #10 + cTexts[TConcurrencyMainThreadText.ChainBlockLine].Fmt([ExtractFileName(mLink.FileName),
    ASite.Range.StartPos.Line + 1, mLink.Routine, Describe(ASite)]);
  if AChain.Medium then
  begin
    Result := Result + #10 + cTexts[TConcurrencyMainThreadText.ChainMediumNote].Text;
  end;
end;

// Befund mit Kette: Die Meldung nennt sie, der Zusatz für den Hover zeigt jedes Glied mit Datei und Zeile.
procedure TBlockingCallInMainThreadScan.ReportChained(const ASite: TBlockingSite; const AChain: TBlockingChain);
var
  mChain, mMessage: string;
begin
  mChain := ChainText(AChain);
  case ASite.Kind of
    TBlockingKind.SleepLoop:
      mMessage := cTexts[TConcurrencyMainThreadText.ChainSleepLoop].Fmt([mChain]);
    TBlockingKind.ThreadWait:
      mMessage := cTexts[TConcurrencyMainThreadText.ChainThreadWait].Fmt([ASite.Subject, mChain]);
    TBlockingKind.IoFile:
      mMessage := cTexts[TConcurrencyMainThreadText.ChainIoFile].Fmt([ASite.Subject, mChain]);
    TBlockingKind.IoNet:
      mMessage := cTexts[TConcurrencyMainThreadText.ChainIoNet].Fmt([ASite.Subject, mChain]);
  else
    mMessage := cTexts[TConcurrencyMainThreadText.ChainBlocks].Fmt([ASite.Subject, mChain]);
  end;
  FReport.AddWithDetails(ASite.Range, mMessage + cTexts[TConcurrencyMainThreadText.BlockingCallAdvice].Text,
    ChainDetails(ASite, AChain), ConfidenceOf(ASite, AChain), nil);
end;

// Befund in einer Routine, die im Hauptthread läuft: Aufrufe aus calls melden wie vor 2.5, die aus ioCalls als Kette
// aus dem Einstiegspunkt allein.
procedure TBlockingCallInMainThreadScan.ReportDirect(const ASite: TBlockingSite);
var
  mAdvice: string;
  mChain: TBlockingChain;
  mLink: TChainLink;
begin
  mAdvice := cTexts[TConcurrencyMainThreadText.BlockingCallAdvice].Text;
  case ASite.Kind of
    TBlockingKind.Long:
      FReport.Add(ASite.Range, cTexts[TConcurrencyMainThreadText.Blocks].Fmt([ASite.Subject, Where(ASite.Routine)]) +
        mAdvice, TRuleConfidence.Medium);
    TBlockingKind.ThreadWait:
      FReport.Add(ASite.Range, cTexts[TConcurrencyMainThreadText.WaitForSync].Fmt([Where(ASite.Routine),
        ASite.Subject]) + mAdvice, TRuleConfidence.Medium);
    TBlockingKind.SleepLoop:
      FReport.Add(ASite.Range, cTexts[TConcurrencyMainThreadText.SleepLoop].Fmt([Where(ASite.Routine)]) + mAdvice,
        TRuleConfidence.Medium);
  else
    mChain := Default(TBlockingChain);
    mLink := Default(TChainLink);
    mLink.Routine := ASite.Routine.Name;
    mLink.FileName := FContext.FileName;
    mChain.Links := [mLink];
    ReportChained(ASite, mChain);
  end;
end;

// Kette zur Routine ARoutine, je Routine nur einmal gesucht; False ohne Einstiegspunkt in Reichweite.
function TBlockingCallInMainThreadScan.ChainOf(ARoutine: TSyntaxNode; out AChain: TBlockingChain): Boolean;
begin
  if not FChainCache.TryGetValue(ARoutine, AChain) then
  begin
    FChains.Find(ARoutine, AChain);
    FChainCache.Add(ARoutine, AChain);
  end;
  Result := AChain.Links <> nil;
end;

// Meldet die gesammelten Aufrufe der Routinen außerhalb des Hauptthreads, soweit eine Kette zu einem Einstiegspunkt
// führt.
procedure TBlockingCallInMainThreadScan.ReportSites;
var
  mSite: TBlockingSite;
  mChain: TBlockingChain;
begin
  if FSites = nil then
  begin
    Exit;
  end;
  for mSite in FSites do
  begin
    if ChainOf(mSite.Routine, mChain) then
    begin
      ReportChained(mSite, mChain);
    end;
  end;
end;

// ACallee: Identifier oder MemberAccess mit dem Namen; AArgs: Aufruf mit Argumenten oder nil; ANode: der Aufruf.
procedure TBlockingCallInMainThreadScan.CheckCall(ACallee, AArgs, ANode: TSyntaxNode; var AFrame: TScanFrame);
var
  mSite: TBlockingSite;
begin
  mSite := Default(TBlockingSite);
  mSite.Routine := AFrame.Routine;
  mSite.Range := NameRange(ACallee);
  if not (CallsVerdict(ACallee, AArgs, AFrame, mSite) or IoVerdict(ACallee, ANode, mSite)) then
  begin
    Exit;
  end;
  if AFrame.Role = TRoutineRole.Undecided then
  begin
    AFrame.Role := RoleOf(AFrame.Routine);
  end;
  if AFrame.Role = TRoutineRole.Main then
  begin
    ReportDirect(mSite);
  end
  else if AFrame.Role = TRoutineRole.Candidate then
  begin
    FSites.Add(mSite);
  end;
end;

// Routine und Schleife für die Kinder von ANode: eine Routine mit Rumpf auf oberster Ebene setzt beide neu
// (eingebettete Routinen gehören zur äußeren), eine Schleife setzt Loop.
procedure TBlockingCallInMainThreadScan.Enter(ANode: TSyntaxNode; var AFrame: TScanFrame);
begin
  if (ANode.Kind = TSyntaxKind.RoutineDecl) and (AFrame.Routine = nil) and
    (ANode.FindChild(TSyntaxKind.Block) <> nil) then
  begin
    AFrame.Routine := ANode;
    AFrame.Role := TRoutineRole.Undecided;
    AFrame.Loop := nil;
  end
  else if ANode.Kind in [TSyntaxKind.WhileStatement, TSyntaxKind.RepeatStatement, TSyntaxKind.ForStatement,
    TSyntaxKind.ForInStatement] then
  begin
    AFrame.Loop := ANode;
  end;
end;

// Prüft Aufrufe an ANode in einer Routine.
procedure TBlockingCallInMainThreadScan.CheckNode(ANode: TSyntaxNode; var AFrame: TScanFrame);
begin
  if AFrame.Routine = nil then
  begin
    Exit;
  end;
  if (ANode.Kind = TSyntaxKind.Call) and (ANode.ChildCount > 0) and
    (ANode[0].Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess]) then
  begin
    CheckCall(ANode[0], ANode, ANode, AFrame);
  end
  else if (ANode.Kind = TSyntaxKind.CallStatement) and (ANode.ChildCount > 0) and
    (ANode[0].Kind = TSyntaxKind.MemberAccess) then
  begin
    CheckCall(ANode[0], nil, ANode, AFrame);
  end;
end;

procedure TBlockingCallInMainThreadScan.Visit(ANode: TSyntaxNode);
var
  mPending: TStack<TScanFrame>;
  mFrame, mChild: TScanFrame;
  mIndex: Integer;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht); jeder Eintrag führt Routine, Schleife und Rolle mit.
  mPending := TStack<TScanFrame>.Create;
  try
    mFrame := Default(TScanFrame);
    mFrame.Node := ANode;
    mPending.Push(mFrame);
    while mPending.Count > 0 do
    begin
      mFrame := mPending.Pop;
      // Anonyme Methoden laufen oft in einem Thread oder später.
      if mFrame.Node.Kind = TSyntaxKind.AnonymousMethod then
      begin
        Continue;
      end;
      Enter(mFrame.Node, mFrame);
      CheckNode(mFrame.Node, mFrame);
      mChild := mFrame;
      for mIndex := mFrame.Node.ChildCount - 1 downto 0 do
      begin
        mChild.Node := mFrame.Node[mIndex];
        mPending.Push(mChild);
      end;
    end;
  finally
    mPending.Free;
  end;
end;

// Einstellungen und Hilfen für maxDepth > 0 (Vorgabe 3); mit 0 bleibt alles wie vor 2.5.
procedure TBlockingCallInMainThreadScan.Prepare;
var
  mDepth: Integer;
  mKinds: TMainThreadEntries;
begin
  mDepth := TRuleOptions.Int(FContext.Options, 'maxDepth', 3);
  if mDepth <= 0 then
  begin
    Exit;
  end;
  mKinds := TMainThreadEntryOptions.Parse(FContext.Options);
  FEntries := TMainThreadEntryPoints.Create(FAncestry, FThreads, mKinds, FContext.Tree);
  FIo := TBlockingIoCalls.Create(FContext, TRuleOptions.Strings(FContext.Options, 'ioCalls',
    TBlockingIoCalls.DefaultEntries));
  FChains := TBlockingCallChains.Create(FContext, mDepth, mKinds, FAncestry, FThreads);
  FSites := TList<TBlockingSite>.Create;
  FChainCache := TDictionary<TSyntaxNode, TBlockingChain>.Create;
end;

procedure TBlockingCallInMainThreadScan.Run;
begin
  if (FContext.Tree = nil) or (FContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  FCalls := TRuleOptions.Strings(FContext.Options, 'calls', ['Sleep', 'WaitFor', 'WaitForSingleObject',
    'WaitForMultipleObjects', 'Wait']);
  FMaxSleep := TRuleOptions.Int(FContext.Options, 'maxSleepMs', 50);
  FThreads := ThreadClasses(FContext.Tree.Root);
  FAncestry := TAncestry.Create(FContext.Index, TRuleDerived.UnitIndex(TRuleDerived.Open(FContext), FContext));
  try
    Prepare;
    Visit(FContext.Tree.Root);
    ReportSites;
  finally
    Release;
    FAncestry.Free;
  end;
end;

procedure TBlockingCallInMainThreadRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TBlockingCallInMainThreadScan;
begin
  mScan := TBlockingCallInMainThreadScan.Create(AContext, AReport);
  try
    mScan.Run;
  finally
    mScan.Free;
  end;
end;

class function TBlockingCallInMainThreadRule.TimeoutArgument(const ACall: string): Integer;
begin
  // Position des Timeouts in den Argumenten (ab 0); -1: Aufruf ohne Timeout, blockiert immer.
  if SameText(ACall, 'Sleep') or SameText(ACall, 'WaitFor') or SameText(ACall, 'Wait') then
  begin
    Result := 0;
  end
  else if SameText(ACall, 'WaitForSingleObject') then
  begin
    Result := 1;
  end
  else if SameText(ACall, 'WaitForMultipleObjects') then
  begin
    Result := 3;
  end
  else
  begin
    Result := -1;
  end;
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Concurrency.MainThread', cTexts);

end.
