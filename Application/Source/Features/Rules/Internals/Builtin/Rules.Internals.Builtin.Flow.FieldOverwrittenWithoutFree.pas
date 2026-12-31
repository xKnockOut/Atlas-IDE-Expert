/// <summary>Regel field-overwritten-without-free: Feld neu erzeugt, ohne das bisherige Objekt freizugeben.</summary>
/// <remarks>
/// Regel field-overwritten-without-free (#3838): Eine Methode (nicht Konstruktor, nicht Destruktor) erzeugt ein
/// Objektfeld neu (FFeld := TKlasse.Create), ohne dass davor das alte Objekt freigegeben oder das Feld geprüft
/// wird. Jeder weitere Aufruf der Methode leckt das vorige Objekt, auch wenn der Destruktor das Feld freigibt
/// (dann bleibt field-not-freed stumm). Still bleibt die Regel, wenn davor in der Methode
///   - FFeld.Free, FreeAndNil(FFeld) oder Destroy steht,
///   - ein Feld der Klasse auf nil geprüft wird (Assigned, = nil, &lt;> nil; auch im Kopf eines umschließenden if;
///     auch ein anderes, auch ein Interface-Feld: Lazy-Aufbau mit if FTypes = nil),
///   - FFeld schon zugewiesen wurde (auch nil) oder weitergegeben wird (rechte Seite, Argument),
///   - eine Methode der Klasse aufgerufen wird, die FFeld freigibt oder auf nil setzt (Cancel,
///     ReleaseThreads; eine Aufrufebene tief verfolgt),
/// wenn direkt nach der Zuweisung ein try … finally FFeld freigibt, bei Komponenten mit Owner, Feldern vom Typ
/// Interface oder Record, lokalen Variablen sowie in Methoden, die nur einmal laufen: Init, Initialize,
/// AfterConstruction, Loaded, SetUp (DUnit), Methoden von DUnitX-Testklassen (Attribute [Setup], [TearDown],
/// [Test]), OnCreate-Behandlungen (FormCreate(Sender: TObject)) und Methoden, deren Aufrufe in der Klasse, einer
/// Vorfahr- oder Unterklasse derselben Unit alle aus Konstruktoren kommen oder davor abgesichert sind: Freigabe,
/// freigebende Methode (ReleaseThreads vor StartLoad) oder nil-Prüfung von FFeld; ein Feld, das der Aufrufer oder
/// die Methode selbst setzt, nur als Wächter des Aufrufs (if FRefs = nil then Aufbauen; if FHost &lt;> nil then Exit;
/// FHost := …), nicht als Lazy-Aufbau davor (if FCache = nil then FCache := …; Rebuild, #3868).
/// Records und Komponenten aus anderen Units erkennt die Regel nur über den Index. Korrektur: FreeAndNil(FFeld)
/// vor die Zuweisung, wenn sie als eigene Anweisung in einem begin-Block steht.
/// Grenze des try … finally direkt nach der Zuweisung: Die Regel nimmt an, dass FFeld beim Eintritt leer ist (wie
/// nach dem finally des vorigen Aufrufs). Hielt FFeld davor schon ein Objekt (aus einer anderen Methode), leckt
/// dieses trotzdem; das erkennt die Regel dort nicht. Zwischen Zuweisung und try dürfen nur weitere Zuweisungen
/// stehen. Setzt das finally FFeld auf nil und gibt die Methode das Objekt vorher weiter (Result := FFeld), gehört es
/// dem Aufrufer. Ein try … finally des Aufrufers um den Aufruf herum zählt wie eines in der Methode selbst.
/// Einmal-Schalter: still hinter "if FStarted then Exit" bzw. "if FState &lt;&gt; dsIdle then raise …", wenn die
/// Methode
/// FStarted bzw. FState selbst auf einen festen Wert setzt und keine andere Methode den Schalter zurückstellt, ohne
/// FFeld freizugeben.
/// Objekt pro Lauf (#3873): still, wenn die Zuweisung im try-Teil eines try … finally steht, dessen finally FFeld
/// freigibt, oder wenn nach ihr auf oberster Ebene der Methode eine Methode der Klasse gerufen wird, die FFeld
/// freigibt (Execute … Finish); nicht in Schleifen und nicht bei mehrfacher Zuweisung. Start/Stop (#3873): still,
/// wenn Start der einzige Erzeuger ist (einmal), Stop FFeld freigibt und Start in der Unit nicht genannt wird; dass
/// Start nie zweimal ohne Stop läuft, nimmt die Regel
/// an. Grenze: Aufrufer in einer Basisklasse einer anderen Unit (Schablonenmethode Build in Atlas.IDE.Base ruft
/// BuildRows hinter einem Wächter) sieht die Regel nicht, denn der Index hat keine Methodenrümpfe; der Befund bleibt.
/// </remarks>
unit Rules.Internals.Builtin.Flow.FieldOverwrittenWithoutFree;

interface

uses
  Rules.Contract,
  Rules.Internals.Registry;

type
  TFieldOverwrittenWithoutFreeRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

const
  cFieldOverwrittenWithoutFreeRuleId = 'field-overwritten-without-free';

/// <summary>Trägt die Regel TFieldOverwrittenWithoutFreeRule in ARegistry ein.</summary>
procedure RegisterFieldOverwrittenRules(const ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.OwnedFields,
  Atlas.Common.Semantics.OwnedFields.Types,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Text.Lines,
  Rules.Internals.Derived,
  Rules.Internals.Builtin.Flow.Shared,
  Rules.Internals.Trees,
  Atlas.Common.Severity.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TFieldOverwrittenText = (Title, Overwritten, FreeBefore);

const
  cTexts: array[TFieldOverwrittenText] of TAtlasText = (
    (De: 'Feld wird neu erzeugt, ohne das bisherige Objekt freizugeben';
     En: 'Field is created again without freeing the previous object'),
    (De: '%s wird in %s neu erzeugt, ohne das bisherige Objekt freizugeben; jeder weitere Aufruf leckt es.';
     En: '%s is created again in %s without freeing the previous object; every further call leaks it.'),
    (De: 'Vorher FreeAndNil einfügen'; En: 'Insert FreeAndNil before'));

{$SCOPEDENUMS OFF}

const
  /// <summary>Methoden, die nur einmal laufen (Aufbau nach dem Konstruktor, SetUp von DUnit).</summary>
  cOnceMethods: array[0..4] of string = ('Init', 'Initialize', 'AfterConstruction', 'Loaded', 'SetUp');
  /// <summary>DUnitX-Attribute, an denen eine Testklasse zu erkennen ist.</summary>
  cTestLifecycle: array[0..5] of string = ('Setup', 'SetupFixture', 'TearDown', 'TearDownFixture', 'Test', 'TestCase');
  /// <summary>Paare aus Start- und Stop-Methode eines Moduls (#3873): gleicher Index gehört zusammen.</summary>
  cStartMethods: array[0..0] of string = ('Start');
  cStopMethods: array[0..0] of string = ('Stop');

type
  /// <summary>Prüfung einer Unit für field-overwritten-without-free.</summary>
  TOverwriteCheck = class
  strict private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FTypes: TFreeFieldTypes;
    FRoutines: TArray<TSyntaxNode>;
    FLineBreak: string;
    FObjectFields: TDictionary<string, TArray<string>>;
    FTestClasses: TDictionary<string, Boolean>;
    FMethods: TDictionary<string, TArray<TSyntaxNode>>;
    FReleases: TDictionary<string, Boolean>;
    FClassFields: TDictionary<string, TArray<string>>;
    FChains: TDictionary<string, TArray<string>>;
    function Text(ANode: TSyntaxNode): string;
    function MethodsNamed(const AClass, AMethod: string): TArray<TSyntaxNode>;
    function FieldsOfClass(const AClassName: string): TArray<string>;
    function ChainOf(const AClassName: string): TArray<string>;
    function Related(const ACallerClass, AClass: string): Boolean;
    function ObjectFieldsOf(const AQualifiedClass: string): TArray<string>;
    function IsTestClass(const AQualifiedClass: string): Boolean;
    function IsFieldCreation(ANode: TSyntaxNode; const AFields, ALocals: TArray<string>): Boolean;
    function Creations(ARoutine: TSyntaxNode; const AFields, ALocals: TArray<string>): TArray<TSyntaxNode>;
    function ChecksAnyField(ANode: TSyntaxNode; const AFields: TArray<string>): Boolean;
    function MethodReleases(const AClass, AMethod, APath: string; ADepth: Integer; AFreeOnly: Boolean): Boolean;
    function Guards(ANode: TSyntaxNode; const AClass, APath: string; const AFields: TArray<string>): Boolean;
    function Guarded(ARoutine, AAssign: TSyntaxNode; const APath: string; const AFields: TArray<string>): Boolean;
    function FreedInFinallyAfter(ARoutine, AAssign: TSyntaxNode; const APath: string): Boolean;
    function FreedByCaller(ACaller, ACall: TSyntaxNode; const APath: string): Boolean;
    function ReArmed(ARoutine, ACondition: TSyntaxNode; const AFlag, AValue, APath: string): Boolean;
    function IsOnceTest(ARoutine, ACondition: TSyntaxNode; const APath: string; const AFields: TArray<string>):
      Boolean;
    function RunsBehindOnceFlag(ARoutine, AAssign: TSyntaxNode; const APath: string;
      const AFields: TArray<string>): Boolean;
    function FreesInRun(ANode: TSyntaxNode; const AClass, APath: string): Boolean;
    function FreedInEnclosingFinally(ARoutine, AAssign: TSyntaxNode; const AClass, APath: string): Boolean;
    function FreedByLaterTopCall(ARoutine, AAssign: TSyntaxNode; const AClass, APath: string): Boolean;
    function FreedLaterInRun(ARoutine, AAssign: TSyntaxNode; const APath: string): Boolean;
    function StartStopPair(ARoutine: TSyntaxNode; const APath: string): Boolean;
    function RunsOnce(ARoutine: TSyntaxNode): Boolean;
    function CallersGuard(ARoutine: TSyntaxNode; const APath: string): Boolean;
    function InsertFix(AAssign: TSyntaxNode): TArray<TRuleFix>;
    procedure ReportCreations(ARoutine: TSyntaxNode);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    destructor Destroy; override;
    procedure Run;
  end;

/// <summary>Name der Methode, die ANode (Aufruf oder Aufrufanweisung) ohne Empfänger oder über Self ruft; ''
/// sonst.</summary>
function CalledName(ANode: TSyntaxNode): string;
var
  mCallee: TSyntaxNode;
begin
  Result := '';
  if not (ANode.Kind in [TSyntaxKind.CallStatement, TSyntaxKind.Call]) or (ANode.ChildCount = 0) then
  begin
    Exit;
  end;
  mCallee := ANode[0];
  if (ANode.Kind = TSyntaxKind.CallStatement) and (mCallee.Kind = TSyntaxKind.Call) and (mCallee.ChildCount > 0) then
  begin
    mCallee := mCallee[0];
  end;
  Result := FreedPath(mCallee);
end;

/// <summary>Gibt ANode APath frei (Free, Destroy, FreeAndNil)?</summary>
function FreesPath(ANode: TSyntaxNode; const APath: string): Boolean;
var
  mFreed: string;
  mToNil: Boolean;
begin
  Result := FreedBy(ANode, mFreed, mToNil) and SameText(mFreed, APath);
end;

/// <summary>Gibt ANode APath frei oder setzt es auf nil (Release-Methode, die das Objekt abgibt)? Die bloße
/// Weitergabe als Argument zählt nicht.</summary>
function FreesOrNils(ANode: TSyntaxNode; const APath: string): Boolean;
begin
  Result := FreesPath(ANode, APath) or ((ANode.Kind = TSyntaxKind.AssignStatement) and (ANode.ChildCount >= 2) and
    SameText(FreedPath(ANode[0]), APath) and (ANode[1].Kind = TSyntaxKind.Literal) and
    SameText(ANode[1].Name, 'nil'));
end;

/// <summary>Läuft der Inhalt von ANode nur bedingt oder mehrfach (if, case, Schleife)? Ausgenommen ist ein if, das
/// nur APath auf nil prüft (if Assigned(FFeld) then FFeld.Free gibt in jedem Fall frei).</summary>
function IsBranch(ANode: TSyntaxNode; const APath: string): Boolean;
begin
  Result := (ANode.Kind in [TSyntaxKind.CaseStatement, TSyntaxKind.ForStatement, TSyntaxKind.ForInStatement,
    TSyntaxKind.WhileStatement, TSyntaxKind.RepeatStatement]) or ((ANode.Kind = TSyntaxKind.IfStatement) and
    ((ANode.ChildCount = 0) or not MatchText(APath, NilCheckedPaths(ANode[0]))));
end;

/// <summary>Steht ANode innerhalb von ARoutine in einer Schleife?</summary>
function InLoop(ARoutine, ANode: TSyntaxNode): Boolean;
var
  mParent: TSyntaxNode;
begin
  Result := False;
  mParent := ANode.Parent;
  while (mParent <> nil) and (mParent <> ARoutine) and not Result do
  begin
    Result := mParent.Kind in [TSyntaxKind.ForStatement, TSyntaxKind.ForInStatement, TSyntaxKind.WhileStatement,
      TSyntaxKind.RepeatStatement];
    mParent := mParent.Parent;
  end;
end;

/// <summary>Kommt der Name AName in ARoutine vor (Aufruf, Methodenreferenz, @AName, Argument)?</summary>
function MentionsName(ARoutine: TSyntaxNode; const AName: string): Boolean;
var
  mName: string;
begin
  mName := AName;
  Result := ARoutine.Search(
    function(ANode: TSyntaxNode): TSyntaxSearchStep
    begin
      Result := TSyntaxSearchStep.Descend;
      if ((ANode.Kind = TSyntaxKind.Identifier) and SameText(ANode.Name, mName)) or
        SameText(CalledName(ANode), mName) then
      begin
        Result := TSyntaxSearchStep.Found;
      end;
    end) <> nil;
end;

/// <summary>Aufrufe der Methode AName (ohne Empfänger oder über Self) in ARoutine.</summary>
function CallsTo(ARoutine: TSyntaxNode; const AName: string): TArray<TSyntaxNode>;
var
  mName: string;
  mFound: TArray<TSyntaxNode>;
begin
  mName := AName;
  mFound := nil;
  ARoutine.Search(
    function(ANode: TSyntaxNode): TSyntaxSearchStep
    begin
      Result := TSyntaxSearchStep.Descend;
      if SameText(CalledName(ANode), mName) then
      begin
        mFound := mFound + [ANode];
        Result := TSyntaxSearchStep.Skip;
      end;
    end);
  Result := mFound;
end;

{ TOverwriteCheck }

constructor TOverwriteCheck.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
  FLineBreak := TTextLines.LineBreakOf(AContext.Text);
  FObjectFields := TDictionary<string, TArray<string>>.Create;
  FTestClasses := TDictionary<string, Boolean>.Create;
  FMethods := TDictionary<string, TArray<TSyntaxNode>>.Create;
  FReleases := TDictionary<string, Boolean>.Create;
  FClassFields := TDictionary<string, TArray<string>>.Create;
  FChains := TDictionary<string, TArray<string>>.Create;
end;

destructor TOverwriteCheck.Destroy;
begin
  FChains.Free;
  FClassFields.Free;
  FReleases.Free;
  FMethods.Free;
  FTestClasses.Free;
  FObjectFields.Free;
  FTypes.Free;
  inherited Destroy;
end;

function TOverwriteCheck.Text(ANode: TSyntaxNode): string;
begin
  Result := SourceText(FContext.Text, ANode);
end;

/// <summary>Routinen der Methode AMethod der Klasse AClass (einmal je Lauf nach Klasse und Methode eingeteilt).
/// </summary>
function TOverwriteCheck.MethodsNamed(const AClass, AMethod: string): TArray<TSyntaxNode>;
var
  mRoutine: TSyntaxNode;
  mKey: string;
  mList: TArray<TSyntaxNode>;
begin
  if FMethods.Count = 0 then
  begin
    for mRoutine in FRoutines do
    begin
      mKey := UpperCase(ClassOf(mRoutine) + '|' + MethodOf(mRoutine));
      if FMethods.TryGetValue(mKey, mList) then
      begin
        FMethods[mKey] := mList + [mRoutine];
      end
      else
      begin
        FMethods.Add(mKey, TArray<TSyntaxNode>.Create(mRoutine));
      end;
    end;
  end;
  if FMethods.TryGetValue(UpperCase(AClass + '|' + AMethod), mList) then
  begin
    Result := mList;
  end
  else
  begin
    Result := nil;
  end;
end;

/// <summary>Felder der Klasse AClassName (zwischengespeichert).</summary>
function TOverwriteCheck.FieldsOfClass(const AClassName: string): TArray<string>;
var
  mKey: string;
  mFields: TArray<string>;
begin
  mKey := UpperCase(AClassName);
  if not FClassFields.TryGetValue(mKey, mFields) then
  begin
    mFields := ClassFields(FindClassType(FContext.Tree.Root, AClassName));
    FClassFields.Add(mKey, mFields);
  end;
  Result := mFields;
end;

/// <summary>Klasse und Vorfahren von AClassName (zwischengespeichert).</summary>
function TOverwriteCheck.ChainOf(const AClassName: string): TArray<string>;
var
  mKey: string;
  mChain: TArray<string>;
  mEndsKnown: Boolean;
begin
  mKey := UpperCase(AClassName);
  if not FChains.TryGetValue(mKey, mChain) then
  begin
    mChain := FTypes.ComponentChain(AClassName, mEndsKnown);
    FChains.Add(mKey, mChain);
  end;
  Result := mChain;
end;

/// <summary>Ist ACallerClass die Klasse AClass, ein Vorfahr oder eine Unterklasse davon (in der Unit)?</summary>
function TOverwriteCheck.Related(const ACallerClass, AClass: string): Boolean;
begin
  Result := SameText(ACallerClass, AClass) or (IndexText(ACallerClass, ChainOf(AClass)) >= 0) or
    (IndexText(AClass, ChainOf(ACallerClass)) >= 0);
end;

/// <summary>Felder der Klasse mit Klassen- oder unbekanntem Typ (keine Records, Interfaces, einfachen Typen).
/// </summary>
function TOverwriteCheck.ObjectFieldsOf(const AQualifiedClass: string): TArray<string>;
var
  mKey: string;
  mFound: TArray<string>;
  mClassType: TSyntaxNode;
begin
  mKey := UpperCase(AQualifiedClass);
  if FObjectFields.TryGetValue(mKey, Result) then
  begin
    Exit;
  end;
  mFound := nil;
  mClassType := FindClassType(FContext.Tree.Root, DeclaredClassName(AQualifiedClass));
  if mClassType <> nil then
  begin
    mClassType.Search(
      function(ANode: TSyntaxNode): TSyntaxSearchStep
      var
        mTypeRef: TSyntaxNode;
        mName: string;
      begin
        Result := TSyntaxSearchStep.Descend;
        if (ANode <> mClassType) and (ANode.Kind = TSyntaxKind.TypeSection) then
        begin
          Result := TSyntaxSearchStep.Skip;
        end
        else if ANode.Kind = TSyntaxKind.Field then
        begin
          mTypeRef := ANode.FindChild(TSyntaxKind.TypeReference);
          if (mTypeRef <> nil) and not (FTypes.TypeGuess(TFreeFieldTypes.CodeOf(FContext.Text, mTypeRef)) in
            [tgRecord, tgInterface, tgOther]) then
          begin
            for mName in ANode.Name.Split([',']) do
            begin
              mFound := mFound + [Trim(mName)];
            end;
          end;
        end;
      end);
  end;
  FObjectFields.Add(mKey, mFound);
  Result := mFound;
end;

/// <summary>Testklasse (DUnitX): Ihre Methoden laufen zwischen [Setup] und [TearDown], die Felder anlegen und
/// freigeben, also je Test einmal.</summary>
function TOverwriteCheck.IsTestClass(const AQualifiedClass: string): Boolean;
var
  mKey: string;
begin
  mKey := UpperCase(AQualifiedClass);
  if not FTestClasses.TryGetValue(mKey, Result) then
  begin
    Result := AttributedMethods(FindClassType(FContext.Tree.Root, DeclaredClassName(AQualifiedClass)),
      cTestLifecycle) <> nil;
    FTestClasses.Add(mKey, Result);
  end;
end;

/// <summary>ANode ist "FFeld := TKlasse.Create(…)" mit einem Feld der Klasse, das niemand anders freigibt
/// (kein Owner).</summary>
function TOverwriteCheck.IsFieldCreation(ANode: TSyntaxNode; const AFields, ALocals: TArray<string>): Boolean;
var
  mPath, mTypeName: string;
  mOwned: Boolean;
begin
  Result := False;
  if (ANode.Kind <> TSyntaxKind.AssignStatement) or (ANode.ChildCount < 2) then
  begin
    Exit;
  end;
  mPath := FreedPath(ANode[0]);
  Result := (mPath <> '') and MatchText(mPath, AFields) and not MatchText(mPath, ALocals) and
    TOwnedFields.ObjectCreation(FContext.Tree, FContext.Text, FContext.Index, ANode[1], mTypeName, mOwned) and
    not mOwned;
end;

/// <summary>Zuweisungen von Feldern mit neuem Objekt in ARoutine (ohne lokale Routinen und anonyme Methoden).
/// </summary>
function TOverwriteCheck.Creations(ARoutine: TSyntaxNode; const AFields, ALocals: TArray<string>):
  TArray<TSyntaxNode>;
var
  mFound: TArray<TSyntaxNode>;
begin
  mFound := nil;
  ARoutine.Search(
    function(ANode: TSyntaxNode): TSyntaxSearchStep
    begin
      Result := TSyntaxSearchStep.Descend;
      if (ANode <> ARoutine) and IsRoutineBody(ANode) then
      begin
        Result := TSyntaxSearchStep.Skip;
      end
      else if IsFieldCreation(ANode, AFields, ALocals) then
      begin
        mFound := mFound + [ANode];
      end;
    end);
  Result := mFound;
end;

/// <summary>Prüft ANode ein Feld der Klasse auf nil (auch ein Interface-Feld)? Eine Methode, die so vor dem Erzeugen
/// fragt (auch ein anderes Feld, if FLineRef &lt;&gt; nil then Exit), baut nur beim ersten Aufruf auf (Lazy-Getter).
/// </summary>
function TOverwriteCheck.ChecksAnyField(ANode: TSyntaxNode; const AFields: TArray<string>): Boolean;
var
  mChecked: string;
begin
  Result := False;
  for mChecked in NilCheckedPaths(ANode) do
  begin
    Result := Result or MatchText(mChecked, AFields);
  end;
end;

/// <summary>Gibt die Methode AMethod der Klasse AClass APath frei oder setzt es auf nil (Cancel, ReleaseThreads)?
/// AFreeOnly: nur echte Freigabe (Free, Destroy, FreeAndNil) zählt. ADepth: wie viele Aufrufebenen weiter verfolgt
/// werden.</summary>
function TOverwriteCheck.MethodReleases(const AClass, AMethod, APath: string; ADepth: Integer;
  AFreeOnly: Boolean): Boolean;
var
  mRoutine: TSyntaxNode;
  mClass, mPath, mKey: string;
  mDepth: Integer;
  mResult, mFreeOnly: Boolean;
begin
  mKey := UpperCase(Format('%s|%s|%s|%d|%s', [AClass, AMethod, APath, ADepth, BoolToStr(AFreeOnly, True)]));
  if FReleases.TryGetValue(mKey, mResult) then
  begin
    Exit(mResult);
  end;
  mResult := False;
  // Vorläufig eintragen: Rekursive Aufrufe derselben Methode enden hier.
  FReleases.Add(mKey, False);
  mClass := AClass;
  mPath := APath;
  mDepth := ADepth;
  mFreeOnly := AFreeOnly;
  for mRoutine in MethodsNamed(AClass, AMethod) do
  begin
    if not mResult then
    begin
      mResult := mRoutine.Search(
        function(ANode: TSyntaxNode): TSyntaxSearchStep
        var
          mCalled: string;
        begin
          Result := TSyntaxSearchStep.Descend;
          if FreesPath(ANode, mPath) or (not mFreeOnly and FreesOrNils(ANode, mPath)) then
          begin
            Result := TSyntaxSearchStep.Found;
          end
          else if mFreeOnly and IsBranch(ANode, mPath) then
          begin
            // Freigabe nur in einem Zweig gibt nicht in jedem Fall frei (#3873).
            Result := TSyntaxSearchStep.Skip;
          end
          else if mDepth > 0 then
          begin
            mCalled := CalledName(ANode);
            if (mCalled <> '') and MethodReleases(mClass, mCalled, mPath, mDepth - 1, mFreeOnly) then
            begin
              Result := TSyntaxSearchStep.Found;
            end;
          end;
        end) <> nil;
    end;
  end;
  FReleases[mKey] := mResult;
  Result := mResult;
end;

/// <summary>Gibt ANode APath frei, prüft Felder auf nil, weist APath zu, gibt es weiter (rechte Seite, Argument)
/// oder ruft eine Methode von AClass, die APath freigibt?</summary>
function TOverwriteCheck.Guards(ANode: TSyntaxNode; const AClass, APath: string;
  const AFields: TArray<string>): Boolean;
var
  mFreed: string;
  mToNil: Boolean;
  mIndex: Integer;
  mCalled: string;
begin
  mCalled := CalledName(ANode);
  Result := (FreedBy(ANode, mFreed, mToNil) and SameText(mFreed, APath)) or ChecksAnyField(ANode, AFields) or
    ((mCalled <> '') and MethodReleases(AClass, mCalled, APath, 1, False));
  if Result then
  begin
    Exit;
  end;
  if (ANode.Kind = TSyntaxKind.AssignStatement) and (ANode.ChildCount >= 2) then
  begin
    Result := SameText(FreedPath(ANode[0]), APath) or SameText(FreedPath(ANode[1]), APath);
  end
  else if ANode.Kind = TSyntaxKind.Call then
  begin
    for mIndex := 1 to ANode.ChildCount - 1 do
    begin
      Result := Result or SameText(FreedPath(ANode[mIndex]), APath);
    end;
  end;
end;

/// <summary>Steht in ARoutine vor AAssign etwas, das das alte Objekt freigibt, prüft oder weitergibt?</summary>
function TOverwriteCheck.Guarded(ARoutine, AAssign: TSyntaxNode; const APath: string;
  const AFields: TArray<string>): Boolean;
var
  mBefore: Integer;
  mClass, mPath: string;
  mFields: TArray<string>;
begin
  mBefore := AAssign.StartOffset;
  mClass := ClassOf(ARoutine);
  mPath := APath;
  mFields := AFields;
  Result := ARoutine.Search(
    function(ANode: TSyntaxNode): TSyntaxSearchStep
    begin
      Result := TSyntaxSearchStep.Descend;
      if (ANode <> ARoutine) and IsRoutineBody(ANode) then
      begin
        Result := TSyntaxSearchStep.Skip;
      end
      else if (ANode.StartOffset < mBefore) and Guards(ANode, mClass, mPath, mFields) then
      begin
        Result := TSyntaxSearchStep.Found;
      end;
    end) <> nil;
end;

/// <summary>Anweisung hinter ANode in dessen Liste, weitere Zuweisungen dazwischen übersprungen; nil ohne.</summary>
function NextButAssignments(ANode: TSyntaxNode): TSyntaxNode;
var
  mParent: TSyntaxNode;
  mIndex: Integer;
  mBehind: Boolean;
begin
  Result := nil;
  mParent := ANode.Parent;
  if mParent = nil then
  begin
    Exit;
  end;
  mBehind := False;
  for mIndex := 0 to mParent.ChildCount - 1 do
  begin
    if mBehind and (mParent[mIndex].Kind <> TSyntaxKind.AssignStatement) then
    begin
      Exit(mParent[mIndex]);
    end;
    mBehind := mBehind or (mParent[mIndex] = ANode);
  end;
end;

/// <summary>Gibt ARoutine den Wert von APath weiter (Result := FFeld, Exit(FFeld))?</summary>
function HandsOver(ARoutine: TSyntaxNode; const APath: string): Boolean;
var
  mPath: string;
begin
  mPath := APath;
  Result := ARoutine.Search(
    function(ANode: TSyntaxNode): TSyntaxSearchStep
    begin
      Result := TSyntaxSearchStep.Descend;
      if IsAssignTo(ANode, 'Result') and SameText(FreedPath(ANode[1]), mPath) or
        (ANode.Kind = TSyntaxKind.Call) and (ANode.ChildCount = 2) and IsName(ANode[0], 'Exit') and
        SameText(FreedPath(ANode[1]), mPath) then
      begin
        Result := TSyntaxSearchStep.Found;
      end;
    end) <> nil;
end;

/// <summary>Steht nach AAssign (dazwischen höchstens weitere Zuweisungen) ein try … finally, das APath freigibt
/// (Objekt nur für die Dauer der Methode) oder nach der Weitergabe an den Aufrufer auf nil setzt?</summary>
function TOverwriteCheck.FreedInFinallyAfter(ARoutine, AAssign: TSyntaxNode; const APath: string): Boolean;
var
  mTry, mFinal: TSyntaxNode;
  mPath: string;
  mGiven: Boolean;
begin
  mTry := NextButAssignments(AAssign);
  mFinal := nil;
  if (mTry <> nil) and (mTry.Kind = TSyntaxKind.TryStatement) then
  begin
    mFinal := mTry.FindChild(TSyntaxKind.FinallyBlock);
  end;
  mPath := APath;
  mGiven := HandsOver(ARoutine, APath);
  Result := (mFinal <> nil) and (mFinal.Search(
    function(ANode: TSyntaxNode): TSyntaxSearchStep
    begin
      Result := TSyntaxSearchStep.Descend;
      if FreesPath(ANode, mPath) or (mGiven and FreesOrNils(ANode, mPath)) then
      begin
        Result := TSyntaxSearchStep.Found;
      end;
    end) <> nil);
end;

/// <summary>Räumt der Aufrufer ACaller APath in einem try … finally um den Aufruf ACall oder direkt dahinter wieder
/// auf?</summary>
function TOverwriteCheck.FreedByCaller(ACaller, ACall: TSyntaxNode; const APath: string): Boolean;
begin
  Result := not InLoop(ACaller, ACall) and (FreedInEnclosingFinally(ACaller, ACall, ClassOf(ACaller), APath) or
    FreedInFinallyAfter(ACaller, ACall, APath));
end;

/// <summary>Gibt ANode APath frei oder ruft eine Methode von AClass, die APath freigibt (eine Aufrufebene tief
/// verfolgt)? Auf nil setzen zählt nicht.</summary>
function TOverwriteCheck.FreesInRun(ANode: TSyntaxNode; const AClass, APath: string): Boolean;
var
  mCalled: string;
begin
  mCalled := CalledName(ANode);
  Result := FreesPath(ANode, APath) or ((mCalled <> '') and MethodReleases(AClass, mCalled, APath, 1, True));
end;

/// <summary>Objekt pro Lauf (#3873): Wird APath am Ende desselben Laufs freigegeben? Entweder steht nach der
/// Anweisung mit AAssign auf oberster Ebene des Hauptblocks ein Aufruf, der APath freigibt (Execute legt an, ruft
/// danach Finish, Finish gibt frei), oder AAssign steht im try-Teil eines try … finally, dessen finally APath
/// freigibt (direkt oder über eine Methode). Grenze: Ein Exit oder eine Ausnahme zwischen Zuweisung und Aufruf auf
/// oberster Ebene erkennt die Regel nicht; ein Aufruf oder eine Freigabe in einem Zweig (if, case, Schleife)
/// zählt nicht. Steht die Zuweisung in einer Schleife oder legt die Methode APath mehrfach an, leckt schon der Lauf
/// selbst: kein Lauf-Objekt.</summary>
function TOverwriteCheck.FreedLaterInRun(ARoutine, AAssign: TSyntaxNode; const APath: string): Boolean;
var
  mClass: string;
begin
  Result := False;
  if InLoop(ARoutine, AAssign) or
    (Length(Creations(ARoutine, TArray<string>.Create(APath), LocalNames(ARoutine))) > 1) then
  begin
    Exit;
  end;
  mClass := ClassOf(ARoutine);
  Result := FreedInEnclosingFinally(ARoutine, AAssign, mClass, APath) or
    FreedByLaterTopCall(ARoutine, AAssign, mClass, APath);
end;

/// <summary>Steht AAssign im try-Teil eines try … finally, dessen finally APath freigibt (direkt oder über eine
/// Methode von AClass)? Teil von FreedLaterInRun.</summary>
function TOverwriteCheck.FreedInEnclosingFinally(ARoutine, AAssign: TSyntaxNode; const AClass,
  APath: string): Boolean;
var
  mChild, mParent, mFinal: TSyntaxNode;
  mClass, mPath: string;
begin
  Result := False;
  mClass := AClass;
  mPath := APath;
  mChild := AAssign;
  mParent := AAssign.Parent;
  while (mParent <> nil) and (mChild <> ARoutine) and not Result do
  begin
    if (mParent.Kind = TSyntaxKind.TryStatement) and
      not (mChild.Kind in [TSyntaxKind.FinallyBlock, TSyntaxKind.ExceptBlock]) then
    begin
      mFinal := mParent.FindChild(TSyntaxKind.FinallyBlock);
      Result := (mFinal <> nil) and (mFinal.Search(
        function(ANode: TSyntaxNode): TSyntaxSearchStep
        begin
          Result := TSyntaxSearchStep.Descend;
          if FreesInRun(ANode, mClass, mPath) then
          begin
            Result := TSyntaxSearchStep.Found;
          end
          else if IsBranch(ANode, mPath) then
          begin
            Result := TSyntaxSearchStep.Skip;
          end;
        end) <> nil);
    end;
    mChild := mParent;
    mParent := mParent.Parent;
  end;
end;

/// <summary>Steht nach der Anweisung mit AAssign auf oberster Ebene des Hauptblocks von ARoutine ein Aufruf, der
/// APath freigibt? Teil von FreedLaterInRun.</summary>
function TOverwriteCheck.FreedByLaterTopCall(ARoutine, AAssign: TSyntaxNode; const AClass,
  APath: string): Boolean;
var
  mBlock: TSyntaxNode;
  mIndex, mTop: Integer;
begin
  Result := False;
  mBlock := ARoutine.FindChild(TSyntaxKind.Block);
  if mBlock = nil then
  begin
    Exit;
  end;
  mTop := -1;
  for mIndex := 0 to mBlock.ChildCount - 1 do
  begin
    if (mBlock[mIndex].StartOffset <= AAssign.StartOffset) and (AAssign.EndOffset <= mBlock[mIndex].EndOffset) then
    begin
      mTop := mIndex;
    end;
  end;
  if mTop < 0 then
  begin
    Exit;
  end;
  for mIndex := mTop + 1 to mBlock.ChildCount - 1 do
  begin
    Result := Result or ((CalledName(mBlock[mIndex]) <> '') and FreesInRun(mBlock[mIndex], AClass, APath));
  end;
end;

/// <summary>Start/Stop-Paar (#3873): Die Methode heißt Start, die Klasse hat Stop, das APath in jedem Fall freigibt
/// (direkt oder eine Aufrufebene tief), Start legt APath genau einmal und nicht in einer Schleife an, keine andere
/// Methode der Klasse, einer Vorfahr- oder Unterklasse der Unit legt APath an oder nennt Start (Aufruf,
/// Methodenreferenz, @Start); der Modul-Host ruft Start und Stop im Wechsel. Sonst entscheidet CallersGuard.
/// </summary>
function TOverwriteCheck.StartStopPair(ARoutine: TSyntaxNode; const APath: string): Boolean;
var
  mIndex: Integer;
  mClass, mName: string;
  mOther: TSyntaxNode;
  mOnly: TArray<string>;
  mOwn: TArray<TSyntaxNode>;
begin
  Result := False;
  mOnly := TArray<string>.Create(APath);
  mOwn := Creations(ARoutine, mOnly, LocalNames(ARoutine));
  if (Length(mOwn) <> 1) or InLoop(ARoutine, mOwn[0]) then
  begin
    Exit;
  end;
  mClass := DeclaredClassName(ClassOf(ARoutine));
  mName := MethodOf(ARoutine);
  for mIndex := 0 to High(cStartMethods) do
  begin
    Result := Result or (SameText(mName, cStartMethods[mIndex]) and
      MethodReleases(ClassOf(ARoutine), cStopMethods[mIndex], APath, 1, True));
  end;
  for mOther in FRoutines do
  begin
    if Result and (mOther <> ARoutine) and (DeclaredClassName(ClassOf(mOther)) <> '') and
      Related(DeclaredClassName(ClassOf(mOther)), mClass) then
    begin
      Result := (Creations(mOther, mOnly, LocalNames(mOther)) = nil) and not MentionsName(mOther, mName);
    end;
  end;
end;

/// <summary>Felder aus AFields, denen ARoutine etwas zuweist (ohne lokale Routinen).</summary>
function AssignedFields(ARoutine: TSyntaxNode; const AFields: TArray<string>): TArray<string>;
var
  mFields, mFound: TArray<string>;
begin
  mFields := AFields;
  mFound := nil;
  ARoutine.Search(
    function(ANode: TSyntaxNode): TSyntaxSearchStep
    var
      mPath: string;
    begin
      Result := TSyntaxSearchStep.Descend;
      if (ANode.Kind = TSyntaxKind.AssignStatement) and (ANode.ChildCount >= 2) then
      begin
        mPath := FreedPath(ANode[0]);
        if (mPath <> '') and MatchText(mPath, mFields) and not MatchText(mPath, mFound) then
        begin
          mFound := mFound + [mPath];
        end;
      end;
    end);
  Result := mFound;
end;

/// <summary>ANode ohne umschließende Klammern (ParenExpr mit einem Kind).</summary>
function WithoutParens(ANode: TSyntaxNode): TSyntaxNode;
begin
  Result := ANode;
  while (Result.Kind = TSyntaxKind.ParenExpr) and (Result.ChildCount = 1) do
  begin
    Result := Result[0];
  end;
end;

/// <summary>Ist ANode ein Vergleich (= bzw. &lt;&gt; je nach AWantNil) eines Feldes aus AFields mit nil?</summary>
function IsFieldNilCompare(ANode: TSyntaxNode; const AFields: TArray<string>; AWantNil: Boolean): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  if not ((AWantNil and (ANode.Name = '=')) or (not AWantNil and (ANode.Name = '<>'))) then
  begin
    Exit;
  end;
  for mIndex := 0 to 1 do
  begin
    if (ANode[1 - mIndex].Kind = TSyntaxKind.Literal) and SameText(ANode[1 - mIndex].Name, 'nil') and
      (FreedPath(ANode[mIndex]) <> '') and MatchText(FreedPath(ANode[mIndex]), AFields) then
    begin
      Result := True;
    end;
  end;
end;

/// <summary>Ist ANode ein Aufruf Assigned(F) mit F aus AFields?</summary>
function IsAssignedFieldCall(ANode: TSyntaxNode; const AFields: TArray<string>): Boolean;
begin
  Result := (ANode.Kind = TSyntaxKind.Call) and (ANode.ChildCount = 2) and IsName(ANode[0], 'Assigned') and
    MatchText(FreedPath(ANode[1]), AFields);
end;

/// <summary>Ist ACondition eine nil-Prüfung eines Feldes aus AFields: AWantNil = True für "F = nil" bzw.
/// "not Assigned(F)", False für "F &lt;&gt; nil" bzw. "Assigned(F)"? AJunction ('and' bzw. 'or'): Verknüpfung, über
/// die ein Teil reicht (Lazy-Zweig: and, Exit-Wächter: or); die andere Verknüpfung sichert nichts ab.</summary>
function IsFieldNilTest(ACondition: TSyntaxNode; const AFields: TArray<string>; AWantNil: Boolean;
  const AJunction: string): Boolean;
var
  mNode: TSyntaxNode;
begin
  Result := False;
  mNode := WithoutParens(ACondition);
  if (mNode.Kind = TSyntaxKind.UnaryExpr) and SameText(mNode.Name, 'not') and (mNode.ChildCount = 1) then
  begin
    // Nur eine einfache Prüfung verneinen (not Assigned(F)); keine verneinte Verknüpfung.
    mNode := WithoutParens(mNode[0]);
    Result := (mNode.Kind = TSyntaxKind.Call) and IsFieldNilTest(mNode, AFields, not AWantNil, '');
    Exit;
  end;
  if (mNode.Kind = TSyntaxKind.Call) and (mNode.ChildCount = 2) and IsName(mNode[0], 'Assigned') then
  begin
    Result := not AWantNil and IsAssignedFieldCall(mNode, AFields);
    Exit;
  end;
  if (mNode.Kind <> TSyntaxKind.BinaryExpr) or (mNode.ChildCount <> 2) then
  begin
    Exit;
  end;
  if (AJunction <> '') and SameText(mNode.Name, AJunction) then
  begin
    Result := IsFieldNilTest(mNode[0], AFields, AWantNil, AJunction) or
      IsFieldNilTest(mNode[1], AFields, AWantNil, AJunction);
    Exit;
  end;
  Result := IsFieldNilCompare(mNode, AFields, AWantNil);
end;

/// <summary>Ist AStatement (auch als begin Exit; end) ein bloßes Exit?</summary>
function IsBareExit(AStatement: TSyntaxNode): Boolean;
var
  mNode: TSyntaxNode;
begin
  mNode := AStatement;
  while (mNode.Kind in [TSyntaxKind.Block, TSyntaxKind.CallStatement]) and (mNode.ChildCount = 1) do
  begin
    mNode := mNode[0];
  end;
  if (mNode.Kind = TSyntaxKind.Call) and (mNode.ChildCount > 0) then
  begin
    mNode := mNode[0];
  end;
  Result := (mNode.Kind = TSyntaxKind.Identifier) and SameText(mNode.Name, 'Exit');
end;

/// <summary>Sichert ein fremdes Feld aus AFields den Aufruf ACall in ARoutine ab (#3868)? Nur, wenn ACall im
/// then-Zweig von "if F = nil" steht (Lazy-Aufbau: if FRefs = nil then BuildRefs) oder davor auf oberster Ebene
/// "if F &lt;&gt; nil then Exit" (Schablonenmethode: if FHost &lt;&gt; nil then Exit; FHost := AHost; BuildRows).
/// Eine Prüfung, nach der der Aufruf in jedem Fall läuft (if FCache = nil then FCache := …; Rebuild), zählt nicht.
/// </summary>
function ForeignFieldGuards(ARoutine, ACall: TSyntaxNode; const AFields: TArray<string>): Boolean;
var
  mChild, mParent, mBlock, mStatement: TSyntaxNode;
  mIndex: Integer;
begin
  Result := False;
  if AFields = nil then
  begin
    Exit;
  end;
  mChild := ACall;
  mParent := ACall.Parent;
  while (mParent <> nil) and (mChild <> ARoutine) and not Result do
  begin
    Result := (mParent.Kind = TSyntaxKind.IfStatement) and (mParent.ChildCount >= 2) and (mParent[1] = mChild) and
      IsFieldNilTest(mParent[0], AFields, True, 'and');
    mChild := mParent;
    mParent := mParent.Parent;
  end;
  mBlock := ARoutine.FindChild(TSyntaxKind.Block);
  if Result or (mBlock = nil) then
  begin
    Exit;
  end;
  for mIndex := 0 to mBlock.ChildCount - 1 do
  begin
    mStatement := mBlock[mIndex];
    if not Result and (mStatement.EndOffset <= ACall.StartOffset) and
      (mStatement.Kind = TSyntaxKind.IfStatement) and (mStatement.ChildCount = 2) and IsBareExit(mStatement[1]) then
    begin
      Result := IsFieldNilTest(mStatement[0], AFields, False, 'or');
    end;
  end;
end;

/// <summary>Verlässt AStatement die Routine (Exit, Exit(Wert), raise), auch als einzige Anweisung in begin … end?
/// </summary>
function LeavesRoutine(AStatement: TSyntaxNode): Boolean;
var
  mNode: TSyntaxNode;
begin
  mNode := AStatement;
  while (mNode.Kind = TSyntaxKind.Block) and (mNode.ChildCount > 0) do
  begin
    mNode := mNode[mNode.ChildCount - 1];
  end;
  Result := (mNode.Kind = TSyntaxKind.RaiseStatement) or IsBareExit(mNode);
end;

type
  /// <summary>Feld, das eine Methode auf einen festen Wert setzt (FStarted := True, FState := dsRunning).</summary>
  TFlagValue = record
    /// <summary>Name des Felds.</summary>
    Field: string;
    /// <summary>Zugewiesener Wert, letzter Namensteil bzw. Literal.</summary>
    Value: string;
  end;

/// <summary>Felder aus AFields, denen ARoutine einen festen Wert zuweist: Literal außer nil oder Konstante, kein
/// Parameter, keine Variable und kein Feld.</summary>
function FlagValues(ARoutine: TSyntaxNode; const AFields: TArray<string>): TArray<TFlagValue>;
var
  mFields, mVariables: TArray<string>;
  mFound: TArray<TFlagValue>;
begin
  mFields := AFields;
  mVariables := AFields + LocalNames(ARoutine);
  mFound := nil;
  ARoutine.Search(
    function(ANode: TSyntaxNode): TSyntaxSearchStep
    var
      mFlag: TFlagValue;
      mValue: TSyntaxNode;
    begin
      Result := TSyntaxSearchStep.Descend;
      if (ANode.Kind = TSyntaxKind.AssignStatement) and (ANode.ChildCount >= 2) then
      begin
        mFlag.Field := FreedPath(ANode[0]);
        mValue := ANode[1];
        mFlag.Value := mValue.Name;
        if (mFlag.Field <> '') and MatchText(mFlag.Field, mFields) and not SameText(mFlag.Value, 'nil') and
          ((mValue.Kind = TSyntaxKind.Literal) or
          (mValue.Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess]) and
          not MatchText(RootName(mValue), mVariables)) then
        begin
          mFound := mFound + [mFlag];
        end;
      end;
    end);
  Result := mFound;
end;

/// <summary>Kommt AWord unter ANode als Name oder Literal vor?</summary>
function Mentions(ANode: TSyntaxNode; const AWord: string): Boolean;
var
  mWord: string;
begin
  mWord := AWord;
  Result := ANode.Search(
    function(AVisited: TSyntaxNode): TSyntaxSearchStep
    begin
      Result := TSyntaxSearchStep.Descend;
      if (AVisited.Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess, TSyntaxKind.Literal]) and
        SameText(AVisited.Name, mWord) then
      begin
        Result := TSyntaxSearchStep.Found;
      end;
    end) <> nil;
end;

/// <summary>Stellt eine andere Methode der Klasse den Schalter AFlag so zurück, dass ACondition wieder durchlässt,
/// ohne dabei APath freizugeben? Bei True und False zählt jeder andere Wert als AValue, sonst nur ein Wert, den
/// ACondition nennt (if FState &lt;&gt; dsIdle then …: FState := dsIdle).</summary>
function TOverwriteCheck.ReArmed(ARoutine, ACondition: TSyntaxNode; const AFlag, AValue, APath: string): Boolean;
var
  mOther: TSyntaxNode;
  mFlag: TFlagValue;
  mClass: string;
begin
  Result := False;
  mClass := ClassOf(ARoutine);
  for mOther in FRoutines do
  begin
    if (mOther = ARoutine) or not SameText(ClassOf(mOther), mClass) or
      StartsWithWord(FContext.Text, mOther, 'constructor') or MethodReleases(mClass, MethodOf(mOther), APath, 1, False)
    then
    begin
      Continue;
    end;
    for mFlag in FlagValues(mOther, TArray<string>.Create(AFlag)) do
    begin
      Result := Result or not SameText(mFlag.Value, AValue) and
        (MatchText(AValue, ['True', 'False']) or Mentions(ACondition, mFlag.Value));
    end;
  end;
end;

/// <summary>Fragt ACondition einen Schalter aus AFields ab, den ARoutine selbst oder die in ACondition gerufene Methode
/// (if not BeginBuild then Exit) auf einen festen Wert setzt?</summary>
function TOverwriteCheck.IsOnceTest(ARoutine, ACondition: TSyntaxNode; const APath: string;
  const AFields: TArray<string>): Boolean;
var
  mFlag: TFlagValue;
  mSetter: TSyntaxNode;
  mName: string;
begin
  Result := False;
  for mFlag in FlagValues(ARoutine, AFields) do
  begin
    Result := Result or Mentions(ACondition, mFlag.Field) and
      not ReArmed(ARoutine, ACondition, mFlag.Field, mFlag.Value, APath);
  end;
  mSetter := WithoutParens(ACondition);
  if (mSetter.Kind = TSyntaxKind.UnaryExpr) and SameText(mSetter.Name, 'not') and (mSetter.ChildCount = 1) then
  begin
    mSetter := WithoutParens(mSetter[0]);
  end;
  mName := CalledName(mSetter);
  if mName = '' then
  begin
    mName := FreedPath(mSetter);
  end;
  for mSetter in MethodsNamed(ClassOf(ARoutine), mName) do
  begin
    for mFlag in FlagValues(mSetter, AFields) do
    begin
      Result := Result or not ReArmed(mSetter, ACondition, mFlag.Field, mFlag.Value, APath);
    end;
  end;
end;

/// <summary>Läuft AAssign nur hinter einem Einmal-Schalter: im then-Zweig von "if not FTried then" oder hinter
/// "if FStarted then Exit" bzw. "… then raise" in derselben oder einer umschließenden Anweisungsliste?</summary>
function TOverwriteCheck.RunsBehindOnceFlag(ARoutine, AAssign: TSyntaxNode; const APath: string;
  const AFields: TArray<string>): Boolean;
var
  mChild, mParent, mBefore: TSyntaxNode;
  mIndex: Integer;
begin
  Result := False;
  mChild := AAssign;
  mParent := AAssign.Parent;
  while (mParent <> nil) and (mChild <> ARoutine) and not Result do
  begin
    if (mParent.Kind = TSyntaxKind.IfStatement) and (mParent.ChildCount >= 2) and (mParent[1] = mChild) then
    begin
      Result := IsOnceTest(ARoutine, mParent[0], APath, AFields);
    end;
    for mIndex := 0 to mParent.ChildCount - 1 do
    begin
      mBefore := mParent[mIndex];
      if not Result and (mBefore.Kind = TSyntaxKind.IfStatement) and (mBefore.ChildCount = 2) and
        (mBefore.EndOffset <= mChild.StartOffset) and LeavesRoutine(mBefore[1]) then
      begin
        Result := IsOnceTest(ARoutine, mBefore[0], APath, AFields);
      end;
    end;
    mChild := mParent;
    mParent := mParent.Parent;
  end;
end;

/// <summary>Wird die Methode in der Klasse, einer Vorfahr- oder einer Unterklasse der Unit aufgerufen, und kommt
/// jeder Aufruf aus einem Konstruktor oder steht hinter einer Absicherung für APath (Freigabe, Methode, die APath
/// freigibt, nil-Prüfung von APath)? Ein Feld, das der Aufrufer oder die Methode selbst setzt, zählt nur als
/// Lazy- oder Exit-Wächter des Aufrufs (ForeignFieldGuards, #3868): if FRefs = nil then BuildRefs bzw.
/// if FHost &lt;&gt; nil then Exit; FHost := AHost; BuildRows. Der Lazy-Aufbau eines anderen Feldes vor dem Aufruf
/// (if FCache = nil then FCache := …; Rebuild) und die nil-Prüfung eines Feldes, das niemand setzt
/// (if FOwner = nil then Exit), sichern nichts ab.</summary>
function TOverwriteCheck.CallersGuard(ARoutine: TSyntaxNode; const APath: string): Boolean;
var
  mOther, mCall: TSyntaxNode;
  mFound, mConstructor: Boolean;
  mClass, mCallerClass: string;
  mCalls: TArray<TSyntaxNode>;
  mOwnAssigned, mForeign, mOwnPath: TArray<string>;
begin
  mClass := DeclaredClassName(ClassOf(ARoutine));
  mOwnPath := TArray<string>.Create(APath);
  mOwnAssigned := AssignedFields(ARoutine, FieldsOfClass(mClass));
  mFound := False;
  Result := True;
  for mOther in FRoutines do
  begin
    mCallerClass := DeclaredClassName(ClassOf(mOther));
    if Result and (mOther <> ARoutine) and (mCallerClass <> '') and Related(mCallerClass, mClass) then
    begin
      mCalls := CallsTo(mOther, MethodOf(ARoutine));
      if mCalls <> nil then
      begin
        mConstructor := StartsWithWord(FContext.Text, mOther, 'constructor');
        mForeign := mOwnAssigned + AssignedFields(mOther, FieldsOfClass(mCallerClass) + FieldsOfClass(mClass));
        for mCall in mCalls do
        begin
          mFound := True;
          Result := Result and (mConstructor or Guarded(mOther, mCall, APath, mOwnPath) or
            ForeignFieldGuards(mOther, mCall, mForeign) or FreedByCaller(mOther, mCall, APath));
        end;
      end;
    end;
  end;
  Result := Result and mFound;
end;

/// <summary>Methode, die nur einmal läuft.</summary>
function TOverwriteCheck.RunsOnce(ARoutine: TSyntaxNode): Boolean;
var
  mName, mHead: string;
begin
  mName := MethodOf(ARoutine);
  mHead := Trim(Text(ARoutine));
  Result := MatchText(mName, cOnceMethods) or IsTestClass(ClassOf(ARoutine)) or
    IsSenderHandler(mName, mHead, 'Create');
end;

/// <summary>FreeAndNil(FFeld); vor AAssign, wenn die Zuweisung als eigene Anweisung in einem begin-Block steht.
/// </summary>
function TOverwriteCheck.InsertFix(AAssign: TSyntaxNode): TArray<TRuleFix>;
var
  mIndent: string;
  mStatement: string;
begin
  Result := nil;
  if (AAssign.Parent = nil) or (AAssign.Parent.Kind <> TSyntaxKind.Block) or
    not LineIndent(FContext.Text, AAssign, mIndent) then
  begin
    Exit;
  end;
  mStatement := Format('FreeAndNil(%s);', [Text(AAssign[0])]) + FLineBreak + mIndent;
  Result := [TRuleFix.Create(cTexts[TFieldOverwrittenText.FreeBefore].Text,
    [TTextEdit.Create(TTextRange.Create(AAssign.StartPos, AAssign.StartPos), mStatement)], True)];
end;

procedure TOverwriteCheck.ReportCreations(ARoutine: TSyntaxNode);
var
  mFields, mAllFields: TArray<string>;
  mAssign: TSyntaxNode;
  mPath: string;
begin
  mFields := ObjectFieldsOf(ClassOf(ARoutine));
  if mFields = nil then
  begin
    Exit;
  end;
  mAllFields := FieldsOfClass(DeclaredClassName(ClassOf(ARoutine)));
  for mAssign in Creations(ARoutine, mFields, LocalNames(ARoutine)) do
  begin
    mPath := FreedPath(mAssign[0]);
    if not Guarded(ARoutine, mAssign, mPath, mAllFields) and not RunsOnce(ARoutine) and
      not FreedInFinallyAfter(ARoutine, mAssign, mPath) and not FreedLaterInRun(ARoutine, mAssign, mPath) and
      not StartStopPair(ARoutine, mPath) and not RunsBehindOnceFlag(ARoutine, mAssign, mPath, mAllFields) and
      not CallersGuard(ARoutine, mPath) then
    begin
      FReport.Add(NodeRange(mAssign), cTexts[TFieldOverwrittenText.Overwritten].Fmt([mPath, MethodOf(ARoutine)]),
        TRuleConfidence.Medium, InsertFix(mAssign));
    end;
  end;
end;

procedure TOverwriteCheck.Run;
var
  mCache: IRuleDerivedCache;
  mRoutine: TSyntaxNode;
begin
  if FContext.Tree = nil then
  begin
    Exit;
  end;
  FTypes := TFreeFieldTypes.Create(FContext.Tree, FContext.Text, FContext.Index);
  mCache := TRuleDerived.Open(FContext);
  FRoutines := TRuleDerived.Routines(mCache, FContext);
  for mRoutine in FRoutines do
  begin
    // Konstruktoren und Destruktoren legen Felder an bzw. räumen auf; class constructor läuft einmal.
    if (ClassOf(mRoutine) <> '') and not StartsWithWord(FContext.Text, mRoutine, 'constructor') and
      not StartsWithWord(FContext.Text, mRoutine, 'destructor') and
      not StartsText('class', TrimLeft(Text(mRoutine))) then
    begin
      ReportCreations(mRoutine);
    end;
  end;
end;

{ TFieldOverwrittenWithoutFreeRule }

function TFieldOverwrittenWithoutFreeRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cFieldOverwrittenWithoutFreeRuleId, TRuleSeverity.Hint,
    cTexts[TFieldOverwrittenText.Title].Text);
end;

procedure TFieldOverwrittenWithoutFreeRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mCheck: TOverwriteCheck;
begin
  mCheck := TOverwriteCheck.Create(AContext, AReport);
  try
    mCheck.Run;
  finally
    mCheck.Free;
  end;
end;

procedure RegisterFieldOverwrittenRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TFieldOverwrittenWithoutFreeRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Flow.FieldOverwrittenWithoutFree', cTexts);

end.
