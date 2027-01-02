/// <summary>Regel modal-in-ide-callback: modaler Dialog oder ProcessMessages mitten in einem IDE-Ereignis.</summary>
/// <remarks>
/// Prüfregel modal-in-ide-callback (#4012, eigene Registrierung: liest über den Index projektweit, darum
/// nicht in Rules.Internals.Builtin.OpenTools, deren übrige Regeln unit-lokal bleiben): Ein modaler Dialog
/// oder Application.ProcessMessages in einem IDE-Ereignis öffnet eine Nachrichtenschleife, während die IDE mitten im
/// Übersetzen, Speichern, Laden oder Anhalten des Debuggers steht (Wiedereintritt, Notifier in falscher Reihenfolge,
/// Abstürze beim Schließen; #3896).
///
/// - Einstiegspunkte: public- und published-Methoden einer Klasse, die (auch über Vorfahren) ein Interface aus der
///   Option callbacks umsetzt; ein Eintrag ist Interface.Methode (Muster mit * und ?), ohne Methodenteil zählen alle
///   Methoden.
/// - Vorwärtssuche über den Index: Die Regel folgt Aufrufen über Unit-Grenzen bis maxDepth Aufrufebenen, nur wo der
///   Index genau ein Ziel kennt (Interface oder virtuelle Methode mit genau einem Rumpf, sonst still).
/// - Gemeldet wird jede Aufrufstelle im Einstiegspunkt, die einen Aufruf aus modalCalls erreicht, mit ihrer kürzesten
///   Kette; auch wenn mehrere Stellen über dieselbe Routine dorthin kommen.
/// - Still: Aufrufe innerhalb des Aufrufs einer Routine aus deferrers (TAtlasMainThread.Queue, TThread.Queue …; dort
///   übergebene anonyme Methoden und Methodenzeiger laufen nach dem Ereignis, auch eine anonyme Methode aus einer lokalen
///   Variablen, die sonst nirgends gebraucht wird) und Routinen, die einem Ereignis (On…) oder Timer zugewiesen werden.
/// - Die Regel sieht keine Bedingungen (Parameter, die das Fragen abschalten): Konfidenz mittel.
/// </remarks>
unit Rules.Internals.Builtin.OpenTools.ModalInCallback;

interface

uses
  Rules.Contract,
  Rules.Internals.Registry;

type
  /// <summary>Meldet modale Dialoge und ProcessMessages, die ein IDE-Ereignis erreicht (#4012).</summary>
  TModalInIdeCallbackRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

/// <summary>Trägt TModalInIdeCallbackRule in ARegistry ein.</summary>
procedure RegisterModalInIdeCallbackRules(const ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.ImplementationSites,
  Atlas.Common.Semantics.Ancestry,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.NameResolver.Symbols,
  Atlas.Common.Semantics.Hierarchies,
  Atlas.Common.Semantics.ReferenceConfidence,
  Atlas.Common.Severity.Contract,
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Names,
  Atlas.Text.PathKeys,
  Rules.Internals.Derived,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Concurrency.Syntax,
  Rules.Internals.Builtin.Concurrency.Threads.Shared,
  Rules.Internals.Builtin.Unused.Shared;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Regel in beiden Sprachen.</summary>
  TModalCallbackText = (Title, Found);

const
  cTexts: array[TModalCallbackText] of TAtlasText = (
    (De: 'Modaler Dialog mitten in einem IDE-Ereignis'; En: 'Modal dialog in the middle of an IDE event'),
    (De: 'Modaler Aufruf im IDE-Ereignis: %s. Die IDE steht mitten im Ereignis (Build, Speichern, Laden, ' +
      'Debugger); die Frage nach dem Ereignis stellen (in den Hauptthread einreihen, beim Entladen entfernen) ' +
      'oder vorher.';
     En: 'Modal call in an IDE event: %s. The IDE is in the middle of the event (build, save, load, debugger); ask ' +
      'after the event (queue it to the main thread, remove it on unload) or before it.'));

{$SCOPEDENUMS OFF}

const
  cRuleId = 'modal-in-ide-callback';
  /// <summary>Vorgabe der Option maxDepth.</summary>
  cDefaultMaxDepth = 5;
  /// <summary>So viele Routinen besucht die Suche ab einem Einstiegspunkt höchstens.</summary>
  cMaxVisits = 300;
  cArrow = ' → ';
  cRoutineKinds = [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_, TIndexSymbolKind.Routine];

/// <summary>Vorgabe der Option callbacks.</summary>
function DefaultCallbacks: TArray<string>;
begin
  Result := TArray<string>.Create('IOTAIDENotifier*.BeforeCompile', 'IOTAIDENotifier*.AfterCompile',
    'IOTAIDENotifier*.FileNotification', 'IOTACompileNotifier*', 'IOTADebuggerNotifier*', 'IOTAModuleNotifier*',
    'IOTAEditorNotifier*');
end;

/// <summary>Vorgabe der Option modalCalls.</summary>
function DefaultModalCalls: TArray<string>;
begin
  // Ganze Namen: "ShowMessage*" träfe auch ShowMessageView der Open Tools API, das nur ein Fenster einblendet.
  Result := TArray<string>.Create('ShowModal', 'MessageDlg', 'MessageDlgPos', 'MessageDlgPosHelp', 'TaskMessageDlg',
    'TaskMessageDlgPos', 'TaskMessageDlgPosHelp', 'ShowMessage', 'ShowMessageFmt', 'ShowMessagePos',
    'TTaskDialog.Execute', 'Application.MessageBox', 'Application.ProcessMessages', 'InputQuery', 'InputBox');
end;

/// <summary>Vorgabe der Option deferrers.</summary>
function DefaultDeferrers: TArray<string>;
begin
  Result := TArray<string>.Create('TAtlasMainThread.Queue', 'TAtlasMainThread.ForceQueue', 'TAtlasMainThread.Post',
    'TThread.Queue', 'TThread.ForceQueue', 'TThread.CreateAnonymousThread', 'TTask.Run', '*Timer*.*');
end;

/// <summary>Teil vor dem letzten Punkt ('' ohne Punkt).</summary>
function HeadOf(const APattern: string): string;
begin
  Result := '';
  if APattern.LastIndexOf('.') >= 0 then
  begin
    Result := Copy(APattern, 1, APattern.LastIndexOf('.'));
  end;
end;

/// <summary>Teil nach dem letzten Punkt (alles ohne Punkt).</summary>
function TailOf(const APattern: string): string;
begin
  Result := Copy(APattern, APattern.LastIndexOf('.') + 2, MaxInt);
end;

/// <summary>Trifft ein Muster aus APatterns den Aufruf ATarget (Text ohne Leerraum)? Mit Punkt zählen die letzten zwei
/// Glieder, ohne das letzte.</summary>
function TargetMatches(const ATarget: string; const APatterns: TArray<string>): Boolean;
var
  mPattern, mHead: string;
begin
  mHead := TailOf(HeadOf(ATarget));
  for mPattern in APatterns do
  begin
    if MatchesWildcard(TailOf(ATarget), TailOf(mPattern)) and
      ((HeadOf(mPattern) = '') or MatchesWildcard(mHead, HeadOf(mPattern))) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

type
  /// <summary>Eine besuchte Routine der Suche ab einem Einstiegspunkt.</summary>
  TModalStep = record
    /// <summary>Die Routine.</summary>
    Item: THierarchyItem;
    /// <summary>Kleinste Aufrufebene ab dem Einstiegspunkt (0).</summary>
    Level: Integer;
    /// <summary>Erster Aufruf aus modalCalls im Rumpf; '' ohne.</summary>
    Modal: string;
    /// <summary>Aufgerufene Routinen (Schritte) in der Reihenfolge des Rumpfs.</summary>
    Callees: TArray<Integer>;
    /// <summary>Aufrufe bis zur nächsten Routine mit Modal; -1, solange keine erreicht ist.</summary>
    Distance: Integer;
    /// <summary>Nächster Schritt auf der kürzesten Kette (bei Distance über 0).</summary>
    Next: Integer;
  end;

  /// <summary>Ein Aufruf im Rumpf des Einstiegspunkts.</summary>
  TModalSite = record
    /// <summary>Name des aufgerufenen Ziels.</summary>
    Range: TTextRange;
    /// <summary>Glied für die Kette, wenn die Stelle selbst einen Aufruf aus modalCalls enthält; sonst ''.</summary>
    Modal: string;
    /// <summary>Aufgerufener Schritt, wenn Modal leer ist.</summary>
    Target: Integer;
  end;

  /// <summary>Ein Lauf der Regel über eine Unit.</summary>
  TModalScan = class
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FAncestry: TAncestry;
    FResolver: TNameResolver;
    FCallbacks, FModalCalls, FDeferrers: TArray<string>;
    FMaxDepth: Integer;
    // Bäume fremder Dateien (gehören dem Lauf) und ihre Texte.
    FTrees: TObjectDictionary<string, TSyntaxTree>;
    FTexts: TDictionary<string, string>;
    /// <summary>Einstiegspunkt der laufenden Suche.</summary>
    FEntry: TSyntaxNode;
    FSteps: TList<TModalStep>;
    /// <summary>Schritt je Routine (KeyOf): Jede wird nur einmal durchgegangen.</summary>
    FSeen: TDictionary<string, Integer>;
    /// <summary>Aufrufstellen im Einstiegspunkt, in der Reihenfolge des Quelltexts.</summary>
    FSites: TList<TModalSite>;
    /// <summary>Setzt die Klasse AClass oder ein Vorfahr ein Interface um, das APattern trifft?</summary>
    function Implements(const AClass, APattern: string): Boolean;
    /// <summary>Ist AMethod in der Klasse AType public oder published deklariert?</summary>
    function IsVisible(const AType: TSymbolLocation; const AClass, AMethod: string): Boolean;
    /// <summary>Ist ARoutine ein Einstiegspunkt laut callbacks?</summary>
    function IsEntry(ARoutine: TSyntaxNode): Boolean;
    /// <summary>Baum und Text der Datei AFileName; False, wenn sie sich nicht lesen lässt.</summary>
    function TreeOf(const AFileName: string; out ATree: TSyntaxTree; out AText: string): Boolean;
    /// <summary>Teile von ABlock, die nach dem Ereignis laufen.</summary>
    function Deferred(ABlock: TSyntaxNode; const AText: string): TArray<TSyntaxNode>;
    /// <summary>Trifft der Bezeichner AToken ein Muster aus modalCalls? ADisplay: Glied für die Kette.</summary>
    function ModalAt(ATree: TSyntaxTree; const AFileName: string; AToken: Integer; out ADisplay: string): Boolean;
    /// <summary>Einziges Ziel des Aufrufs AResolved; False bei mehreren.</summary>
    function TargetOf(const AResolved: TResolvedSymbol; out AItem: THierarchyItem): Boolean;
    /// <summary>Schlüssel einer Routine für die schon besuchten.</summary>
    function KeyOf(const AItem: THierarchyItem): string;
    /// <summary>Glied der Kette für AItem, mit der Unit, wenn sie von der des Schritts AParent abweicht.</summary>
    function LinkOf(const AItem: THierarchyItem; AParent: Integer): string;
    /// <summary>Merkt den Aufruf ARange aus modalCalls im Schritt AStep.</summary>
    procedure NoteModal(AStep: Integer; const ARange: TTextRange; const ADisplay: string);
    /// <summary>Merkt den Aufruf von AResolved im Schritt AStep an ARange; eine neue Routine wird ein Schritt.</summary>
    procedure AddCallee(AStep: Integer; const ARange: TTextRange; const AResolved: TResolvedSymbol);
    /// <summary>Geht den Rumpf ABody des Schritts AStep durch.</summary>
    procedure Visit(AStep: Integer; ABody: TSyntaxNode; ATree: TSyntaxTree; const AText: string);
    /// <summary>Sucht den Rumpf des Schritts AStep und geht ihn durch.</summary>
    procedure VisitStep(AStep: Integer);
    /// <summary>Setzt Distance und Next aller Schritte.</summary>
    procedure MeasureDistances;
    /// <summary>Meldet die Stelle ASite, wenn sie innerhalb von maxDepth einen Aufruf aus modalCalls erreicht.
    /// </summary>
    procedure ReportSite(const ASite: TModalSite);
    /// <summary>Breitensuche ab dem Einstiegspunkt ARoutine.</summary>
    procedure Search(ARoutine: TSyntaxNode);
  public
    /// <summary>Lauf über die Unit aus AContext; meldet an AReport.</summary>
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Gibt Bäume und Listen des Laufs frei.</summary>
    destructor Destroy; override;
    /// <summary>Sucht ab jedem Einstiegspunkt der Unit.</summary>
    procedure Run;
  end;

{ TModalScan }

constructor TModalScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
  FAncestry := TAncestry.Create(FContext.Index, TRuleDerived.UnitIndex(TRuleDerived.Open(FContext), FContext));
  FCallbacks := TRuleOptions.Strings(FContext.Options, 'callbacks', DefaultCallbacks);
  FModalCalls := TRuleOptions.Strings(FContext.Options, 'modalCalls', DefaultModalCalls);
  FDeferrers := TRuleOptions.Strings(FContext.Options, 'deferrers', DefaultDeferrers);
  FMaxDepth := TRuleOptions.Int(FContext.Options, 'maxDepth', cDefaultMaxDepth);
  FTrees := TObjectDictionary<string, TSyntaxTree>.Create([doOwnsValues]);
  FTexts := TDictionary<string, string>.Create;
  FSteps := TList<TModalStep>.Create;
  FSeen := TDictionary<string, Integer>.Create;
  FSites := TList<TModalSite>.Create;
end;

destructor TModalScan.Destroy;
begin
  FSites.Free;
  FSeen.Free;
  FSteps.Free;
  FTexts.Free;
  FTrees.Free;
  FResolver.Free;
  FAncestry.Free;
  inherited;
end;

// Setzt die Klasse AClass oder ein Vorfahr ein Interface um, das APattern trifft?
function TModalScan.Implements(const AClass, APattern: string): Boolean;
var
  mType, mStep: TSymbolLocation;
  mComplete, mMissing: Boolean;
  mAncestor: string;
begin
  Result := False;
  if not FAncestry.FindClass(AClass, mType) then
  begin
    Exit;
  end;
  for mStep in TArray<TSymbolLocation>.Create(mType) + FAncestry.Ancestors(mType, mComplete, mMissing) do
  begin
    for mAncestor in mStep.Symbol.Ancestors do
    begin
      if MatchesWildcard(TTextNames.BareTypeName(mAncestor), APattern) then
      begin
        Exit(True);
      end;
    end;
  end;
end;

// Nur die Deklarationen in der Klasse AType tragen die Sichtbarkeit, die Symbole der Rümpfe nicht.
function TModalScan.IsVisible(const AType: TSymbolLocation; const AClass, AMethod: string): Boolean;
var
  mSymbol: TIndexSymbol;
begin
  for mSymbol in FAncestry.Local.Symbols do
  begin
    if (mSymbol.Kind = TIndexSymbolKind.Method) and SameText(mSymbol.Container, AClass) and
      SameText(mSymbol.Name, AMethod) and AType.Symbol.Range.Contains(mSymbol.SelectionRange.StartPos) and
      (mSymbol.Visibility in [TIndexVisibility.Public, TIndexVisibility.Published]) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TModalScan.IsEntry(ARoutine: TSyntaxNode): Boolean;
var
  mClass, mMethod, mPattern: string;
  mType: TSymbolLocation;
begin
  Result := False;
  mClass := ClassPart(ARoutine.Name);
  mMethod := MethodPart(ARoutine.Name);
  if (mClass = '') or (Pos('.', mClass) > 0) or not FAncestry.FindClass(mClass, mType) or
    not IsVisible(mType, mClass, mMethod) then
  begin
    Exit;
  end;
  for mPattern in FCallbacks do
  begin
    if ((HeadOf(mPattern) = '') and Implements(mClass, mPattern)) or ((HeadOf(mPattern) <> '') and
      MatchesWildcard(mMethod, TailOf(mPattern)) and Implements(mClass, HeadOf(mPattern))) then
    begin
      Exit(True);
    end;
  end;
end;

// Baum und Text der Datei AFileName: die geprüfte Datei oder eine des Projekts, einmal je Lauf geparst.
function TModalScan.TreeOf(const AFileName: string; out ATree: TSyntaxTree; out AText: string): Boolean;
var
  mKey: string;
begin
  if TPathKeys.Same(AFileName, FContext.FileName) then
  begin
    ATree := FContext.Tree;
    AText := FContext.Text;
    Exit(True);
  end;
  mKey := TPathKeys.KeyOf(AFileName);
  if FTrees.TryGetValue(mKey, ATree) then
  begin
    AText := FTexts[mKey];
    Exit(True);
  end;
  Result := (FContext.ProjectFiles <> nil) and FContext.ProjectFiles.ReadText(AFileName, AText);
  if Result then
  begin
    ATree := TSyntaxTreeCache.Parse(AText);
    FTrees.Add(mKey, ATree);
    FTexts.Add(mKey, AText);
  end;
end;

/// <summary>Name der Variablen, die die anonyme Methode AMethod bekommt (X := procedure … oder var X := …); '' sonst.
/// </summary>
function TargetVariable(AMethod: TSyntaxNode): string;
var
  mParent: TSyntaxNode;
begin
  Result := '';
  mParent := AMethod.Parent;
  if (mParent.Kind = TSyntaxKind.AssignStatement) and (mParent[0].Kind = TSyntaxKind.Identifier) then
  begin
    Result := mParent[0].Name;
  end
  else if mParent.Kind = TSyntaxKind.InlineVar then
  begin
    Result := mParent.Name;
  end;
end;

/// <summary>Steht jede Verwendung von AName in ABlock (mindestens eine, außer als Ziel einer Zuweisung) in einem der
/// Aufrufe ACalls?</summary>
function OnlyUsedIn(ABlock: TSyntaxNode; const AName: string; const ACalls: TArray<TSyntaxNode>): Boolean;
var
  mUse: TSyntaxNode;
begin
  Result := False;
  for mUse in TSyntaxNode.IdentifierUses(ABlock, AName) do
  begin
    if TSyntaxNodes.AnyAt(ACalls, mUse.StartOffset) then
    begin
      Result := True;
    end
    else if (mUse.Parent.Kind <> TSyntaxKind.AssignStatement) or (mUse.Parent[0] <> mUse) then
    begin
      Exit(False);
    end;
  end;
end;

/// <summary>Anonyme Methoden in ABlock, die nur in eine lokale Variable kommen, deren Verwendungen alle in den
/// aufgeschobenen Aufrufen ACalls stehen.</summary>
function DeferredVariables(ABlock: TSyntaxNode; const ACalls: TArray<TSyntaxNode>): TArray<TSyntaxNode>;
var
  mNode: TSyntaxNode;
  mName: string;
begin
  Result := nil;
  for mNode in TSyntaxNodes.OfKind(ABlock, TSyntaxKind.AnonymousMethod) do
  begin
    mName := TargetVariable(mNode);
    if (mName <> '') and DeclaresLocalVariable(ABlock.Parent, mName) and OnlyUsedIn(ABlock, mName, ACalls) then
    begin
      Result := Result + [mNode];
    end;
  end;
end;

// Teile von ABlock, die nach dem Ereignis laufen: Aufrufe einer Routine aus deferrers samt Argumenten und Routinen,
// die einem Ereignis (On…) oder Timer zugewiesen werden; dazu anonyme Methoden über eine lokale Variable.
function TModalScan.Deferred(ABlock: TSyntaxNode; const AText: string): TArray<TSyntaxNode>;
var
  mNode: TSyntaxNode;
  mTarget: string;
  mCalls: TArray<TSyntaxNode>;
begin
  Result := nil;
  mCalls := nil;
  for mNode in TSyntaxNode.PreOrder(ABlock) do
  begin
    if (mNode.Kind = TSyntaxKind.Call) and (mNode.ChildCount > 0) then
    begin
      mTarget := StringReplace(SourceText(AText, mNode[0]), ' ', '', [rfReplaceAll]);
      if TargetMatches(mTarget, FDeferrers) then
      begin
        mCalls := mCalls + [mNode];
      end;
    end
    else if (mNode.Kind = TSyntaxKind.AssignStatement) and (mNode.ChildCount = 2) and
      (mNode[0].Kind = TSyntaxKind.MemberAccess) and (StartsText('On', mNode[0].Name) or
      ContainsText(mNode[0].Name, 'Timer')) then
    begin
      Result := Result + [mNode[1]];
    end;
  end;
  Result := Result + mCalls + DeferredVariables(ABlock, mCalls);
end;

// Trifft der Bezeichner AToken ein Muster aus modalCalls? ADisplay: Text für die Kette.
function TModalScan.ModalAt(ATree: TSyntaxTree; const AFileName: string; AToken: Integer;
  out ADisplay: string): Boolean;
var
  mName, mReceiver, mPattern, mType: string;
  mHasReceiver, mTypeKnown: Boolean;
begin
  mName := ATree.Tokens[AToken].Text;
  mHasReceiver := (AToken >= 2) and ATree.Tokens[AToken - 1].IsSymbol('.') and
    (ATree.Tokens[AToken - 2].Kind = TPascalTokenKind.Identifier);
  mReceiver := '';
  mType := '';
  mTypeKnown := False;
  if mHasReceiver then
  begin
    mReceiver := ATree.Tokens[AToken - 2].Text;
  end;
  for mPattern in FModalCalls do
  begin
    if not MatchesWildcard(mName, TailOf(mPattern)) then
    begin
      Continue;
    end;
    ADisplay := mName;
    if HeadOf(mPattern) = '' then
    begin
      Exit(True);
    end;
    if not mHasReceiver then
    begin
      Continue;
    end;
    if MatchesWildcard(mReceiver, HeadOf(mPattern)) then
    begin
      ADisplay := mReceiver + '.' + mName;
      Exit(True);
    end;
    // Typ des Empfängers erst fragen, wenn der Name passt: mDialog.Execute mit mDialog: TTaskDialog.
    if not mTypeKnown then
    begin
      mType := FResolver.Resolve(ATree, AFileName, ATree.Tokens[AToken - 2].StartPos).TypeName;
      mTypeKnown := True;
    end;
    if (mType <> '') and MatchesWildcard(mType, HeadOf(mPattern)) then
    begin
      ADisplay := mType + '.' + mName;
      Exit(True);
    end;
  end;
  Result := False;
end;

// Ziel des Aufrufs AResolved: die Routine selbst oder, über ein Interface bzw. eine virtuelle Methode, der einzige
// Rumpf, den der Index kennt; False bei mehreren Zielen.
function TModalScan.TargetOf(const AResolved: TResolvedSymbol; out AItem: THierarchyItem): Boolean;
var
  mCount: Integer;
  mSite, mFound: TImplementationSite;
  mDispatch: TReferenceReason;
begin
  AItem := Default(THierarchyItem);
  mFound := Default(TImplementationSite);
  mDispatch := THierarchies.DispatchOf(FContext.Index, AResolved, mCount);
  if mDispatch = TReferenceReason.None then
  begin
    AItem := THierarchies.ItemOfResolved(AResolved);
    Exit(True);
  end;
  mCount := 0;
  for mSite in TImplementationSites.Find(FContext.Index, nil, AResolved.Container, AResolved.Name,
    mDispatch = TReferenceReason.Interface_) do
  begin
    if mSite.HasBody then
    begin
      mFound := mSite;
      Inc(mCount);
    end;
  end;
  Result := mCount = 1;
  if Result then
  begin
    AItem.Name := mFound.MethodName;
    AItem.Container := mFound.DeclaringType;
    AItem.SymbolKind := TIndexSymbolKind.Method;
    AItem.UnitName := mFound.UnitName;
    AItem.FileName := mFound.FileName;
    AItem.Range := mFound.Range;
    AItem.SelectionRange := mFound.SelectionRange;
  end;
end;

function TModalScan.KeyOf(const AItem: THierarchyItem): string;
begin
  Result := TPathKeys.KeyOf(AItem.FileName) + UpperCase('|' + AItem.QualifiedName) + '|' +
    IntToStr(AItem.SelectionRange.StartPos.Line);
end;

function TModalScan.LinkOf(const AItem: THierarchyItem; AParent: Integer): string;
begin
  Result := AItem.QualifiedName;
  if (AItem.UnitName <> '') and not SameText(AItem.UnitName, FSteps[AParent].Item.UnitName) then
  begin
    Result := Result + ' (' + AItem.UnitName + ')';
  end;
end;

procedure TModalScan.NoteModal(AStep: Integer; const ARange: TTextRange; const ADisplay: string);
var
  mSite: TModalSite;
  mStep: TModalStep;
begin
  if AStep = 0 then
  begin
    mSite := Default(TModalSite);
    mSite.Range := ARange;
    mSite.Modal := ADisplay;
    FSites.Add(mSite);
    Exit;
  end;
  mStep := FSteps[AStep];
  if mStep.Modal = '' then
  begin
    mStep.Modal := ADisplay;
    FSteps[AStep] := mStep;
  end;
end;

// Auch der Aufruf einer schon besuchten Routine zählt: Jede Stelle im Einstiegspunkt bekommt ihren eigenen Befund.
procedure TModalScan.AddCallee(AStep: Integer; const ARange: TTextRange; const AResolved: TResolvedSymbol);
var
  mNew, mCaller: TModalStep;
  mSite: TModalSite;
  mAt: Integer;
begin
  mNew := Default(TModalStep);
  if (FSteps[AStep].Level >= FMaxDepth) or not TargetOf(AResolved, mNew.Item) then
  begin
    Exit;
  end;
  if not FSeen.TryGetValue(KeyOf(mNew.Item), mAt) then
  begin
    if FSteps.Count >= cMaxVisits then
    begin
      Exit;
    end;
    mNew.Level := FSteps[AStep].Level + 1;
    mAt := FSteps.Add(mNew);
    FSeen.Add(KeyOf(mNew.Item), mAt);
  end;
  if AStep = 0 then
  begin
    mSite := Default(TModalSite);
    mSite.Range := ARange;
    mSite.Target := mAt;
    FSites.Add(mSite);
    Exit;
  end;
  mCaller := FSteps[AStep];
  mCaller.Callees := mCaller.Callees + [mAt];
  FSteps[AStep] := mCaller;
end;

// Geht die Bezeichner im Rumpf ABody durch: Aufrufe aus modalCalls merken, andere Routinen als Schritte aufnehmen.
procedure TModalScan.Visit(AStep: Integer; ABody: TSyntaxNode; ATree: TSyntaxTree; const AText: string);
var
  mBlock: TSyntaxNode;
  mDeferred: TArray<TSyntaxNode>;
  mIndex: Integer;
  mToken: TPascalToken;
  mDisplay, mFile: string;
  mResolved: TResolvedSymbol;
  mModal, mKnown, mRoutine: Boolean;
begin
  mBlock := ABody.FindChild(TSyntaxKind.Block);
  if mBlock = nil then
  begin
    Exit;
  end;
  mFile := FSteps[AStep].Item.FileName;
  mDeferred := Deferred(mBlock, AText);
  for mIndex := ATree.FirstTokenFrom(mBlock.StartOffset) to High(ATree.Tokens) do
  begin
    mToken := ATree.Tokens[mIndex];
    if mToken.Offset >= mBlock.EndOffset then
    begin
      Break;
    end;
    if (mToken.Kind <> TPascalTokenKind.Identifier) or TSyntaxNodes.AnyAt(mDeferred, mToken.Offset) then
    begin
      Continue;
    end;
    mModal := ModalAt(ATree, mFile, mIndex, mDisplay);
    mResolved := FResolver.Resolve(ATree, mFile, mToken.StartPos);
    mKnown := mResolved.Kind in [TResolvedKind.Symbol, TResolvedKind.Local];
    mRoutine := mKnown and (mResolved.SymbolKind in cRoutineKinds);
    if mModal then
    begin
      // Ein Feld, eine Variable oder Eigenschaft gleichen Namens öffnet nichts; unbekannt (VCL ohne Quelltext) zählt.
      if mRoutine or not mKnown then
      begin
        NoteModal(AStep, TTextRange.Create(mToken.StartPos, mToken.EndPos), mDisplay);
      end;
    end
    else if mRoutine then
    begin
      AddCallee(AStep, TTextRange.Create(mToken.StartPos, mToken.EndPos), mResolved);
    end;
  end;
end;

procedure TModalScan.VisitStep(AStep: Integer);
var
  mTree: TSyntaxTree;
  mText: string;
  mBody: TSyntaxNode;
begin
  if not TreeOf(FSteps[AStep].Item.FileName, mTree, mText) then
  begin
    Exit;
  end;
  mBody := THierarchies.BodyOf(mTree, FSteps[AStep].Item);
  // Ruft eine Routine den Einstiegspunkt zurück, stehen dessen Stellen schon in FSites.
  if (mBody <> nil) and (mBody <> FEntry) then
  begin
    Visit(AStep, mBody, mTree, mText);
  end;
end;

// Von den Routinen mit modalem Aufruf rückwärts, je Runde ein Aufruf weiter.
procedure TModalScan.MeasureDistances;
var
  mIndex, mCallee, mRound: Integer;
  mStep: TModalStep;
begin
  for mIndex := 0 to FSteps.Count - 1 do
  begin
    mStep := FSteps[mIndex];
    mStep.Distance := -1;
    if mStep.Modal <> '' then
    begin
      mStep.Distance := 0;
    end;
    FSteps[mIndex] := mStep;
  end;
  for mRound := 1 to FMaxDepth - 1 do
  begin
    for mIndex := 0 to FSteps.Count - 1 do
    begin
      mStep := FSteps[mIndex];
      if mStep.Distance >= 0 then
      begin
        Continue;
      end;
      for mCallee in mStep.Callees do
      begin
        if FSteps[mCallee].Distance = mRound - 1 then
        begin
          mStep.Distance := mRound;
          mStep.Next := mCallee;
          FSteps[mIndex] := mStep;
          Break;
        end;
      end;
    end;
  end;
end;

procedure TModalScan.ReportSite(const ASite: TModalSite);
var
  mChain, mModal: string;
  mAt, mParent, mLink: Integer;
begin
  mChain := FSteps[0].Item.QualifiedName;
  mModal := ASite.Modal;
  if mModal = '' then
  begin
    mAt := ASite.Target;
    if (FSteps[mAt].Distance < 0) or (FSteps[mAt].Distance >= FMaxDepth) then
    begin
      Exit;
    end;
    mParent := 0;
    for mLink := 0 to FSteps[mAt].Distance do
    begin
      mChain := mChain + cArrow + LinkOf(FSteps[mAt].Item, mParent);
      mModal := FSteps[mAt].Modal;
      mParent := mAt;
      mAt := FSteps[mAt].Next;
    end;
  end;
  FReport.Add(ASite.Range, cTexts[TModalCallbackText.Found].Fmt([mChain + cArrow + mModal]), TRuleConfidence.Medium);
end;

// Breitensuche ab dem Einstiegspunkt ARoutine: Level ist damit die kleinste Ebene jeder Routine.
procedure TModalScan.Search(ARoutine: TSyntaxNode);
var
  mStart: TModalStep;
  mSite: TModalSite;
  mAt: Integer;
begin
  FSteps.Clear;
  FSeen.Clear;
  FSites.Clear;
  FEntry := ARoutine;
  mStart := Default(TModalStep);
  mStart.Item := THierarchies.RoutineOf(FContext.Tree, FContext.FileName, ARoutine);
  mStart.Item.UnitName := FContext.UnitName;
  FSteps.Add(mStart);
  FSeen.Add(KeyOf(mStart.Item), 0);
  Visit(0, ARoutine, FContext.Tree, FContext.Text);
  mAt := 1;
  while mAt < FSteps.Count do
  begin
    VisitStep(mAt);
    Inc(mAt);
  end;
  MeasureDistances;
  for mSite in FSites do
  begin
    ReportSite(mSite);
  end;
end;

procedure TModalScan.Run;
var
  mRoutine: TSyntaxNode;
begin
  for mRoutine in TRuleDerived.Routines(TRuleDerived.Open(FContext), FContext) do
  begin
    if IsEntry(mRoutine) then
    begin
      if FResolver = nil then
      begin
        FResolver := TNameResolver.Create(FContext.Index);
      end;
      Search(mRoutine);
    end;
  end;
end;

{ TModalInIdeCallbackRule }

function TModalInIdeCallbackRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cRuleId, TRuleSeverity.Warning, cTexts[TModalCallbackText.Title].Text);
end;

procedure TModalInIdeCallbackRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TModalScan;
begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) or (AContext.Index = nil) then
  begin
    Exit;
  end;
  mScan := TModalScan.Create(AContext, AReport);
  try
    mScan.Run;
  finally
    mScan.Free;
  end;
end;

procedure RegisterModalInIdeCallbackRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TModalInIdeCallbackRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.OpenTools.ModalInCallback', cTexts);

end.
