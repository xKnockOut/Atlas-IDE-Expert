unit Rules.Builtin.Flow.FieldOverwrittenWithoutFree;

// Regel field-overwritten-without-free (#3838): Eine Methode (nicht Konstruktor, nicht Destruktor) erzeugt ein
// Objektfeld neu (FFeld := TKlasse.Create), ohne dass davor das alte Objekt freigegeben oder das Feld geprüft
// wird. Jeder weitere Aufruf der Methode leckt das vorige Objekt, auch wenn der Destruktor das Feld freigibt
// (dann bleibt field-not-freed stumm). Still bleibt die Regel, wenn davor in der Methode
//   - FFeld.Free, FreeAndNil(FFeld) oder Destroy steht,
//   - ein Feld der Klasse auf nil geprüft wird (Assigned, = nil, <> nil; auch im Kopf eines umschließenden if;
//     auch ein anderes, auch ein Interface-Feld: Lazy-Aufbau mit if FTypes = nil),
//   - FFeld schon zugewiesen wurde (auch nil) oder weitergegeben wird (rechte Seite, Argument),
//   - eine Methode der Klasse aufgerufen wird, die FFeld freigibt oder auf nil setzt (Cancel,
//     ReleaseThreads; eine Aufrufebene tief verfolgt),
// wenn direkt nach der Zuweisung ein try … finally FFeld freigibt, bei Komponenten mit Owner, Feldern vom Typ
// Interface oder Record, lokalen Variablen sowie in Methoden, die nur einmal laufen: Init, Initialize,
// AfterConstruction, Loaded, SetUp (DUnit), Methoden von DUnitX-Testklassen (Attribute [Setup], [TearDown],
// [Test]), OnCreate-Behandlungen (FormCreate(Sender: TObject)) und Methoden, deren Aufrufe in der Klasse, einer
// Vorfahr- oder Unterklasse derselben Unit alle aus Konstruktoren kommen oder davor abgesichert sind: Freigabe,
// freigebende Methode (ReleaseThreads vor StartLoad) oder nil-Prüfung von FFeld bzw. eines Feldes, das der
// Aufrufer oder die Methode selbst setzt (if FFeld = nil then Aufbauen; if FHost <> nil then Exit; FHost := …).
// Records und Komponenten aus anderen Units erkennt die Regel nur über den Index. Korrektur: FreeAndNil(FFeld)
// vor die Zuweisung, wenn sie als eigene Anweisung in einem begin-Block steht.
// Grenze des try … finally direkt nach der Zuweisung: Die Regel nimmt an, dass FFeld beim Eintritt leer ist (wie
// nach dem finally des vorigen Aufrufs). Hielt FFeld davor schon ein Objekt (aus einer anderen Methode), leckt
// dieses trotzdem; das erkennt die Regel dort nicht. Ebenso zählt nur ein try, das unmittelbar auf die Zuweisung
// folgt; eine Freigabe in einem späteren oder umschließenden finally zählt nicht.

interface

uses
  Rules.Contract,
  Rules.Registry;

type
  TFieldOverwrittenWithoutFreeRule = class(TInterfacedObject, IRule)
  public
    function Descriptor: TRuleDescriptor;
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

const
  cFieldOverwrittenWithoutFreeRuleId = 'field-overwritten-without-free';
  /// <summary>Methoden, die nur einmal laufen (Aufbau nach dem Konstruktor, SetUp von DUnit).</summary>
  cOnceMethods: array[0..4] of string = ('Init', 'Initialize', 'AfterConstruction', 'Loaded', 'SetUp');
  /// <summary>DUnitX-Attribute, an denen eine Testklasse zu erkennen ist.</summary>
  cTestLifecycle: array[0..5] of string = ('Setup', 'SetupFixture', 'TearDown', 'TearDownFixture', 'Test', 'TestCase');

procedure RegisterFieldOverwrittenRules(const ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Semantics.OwnedFields,
  Atlas.Common.Semantics.OwnedFields.Types,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Text.Lines,
  Rules.Derived,
  Rules.Builtin.Flow.Shared,
  Rules.Trees;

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
    function MethodReleases(const AClass, AMethod, APath: string; ADepth: Integer): Boolean;
    function Guards(ANode: TSyntaxNode; const AClass, APath: string; const AFields: TArray<string>): Boolean;
    function Guarded(ARoutine, AAssign: TSyntaxNode; const APath: string; const AFields: TArray<string>): Boolean;
    function FreedInFinallyAfter(AAssign: TSyntaxNode; const APath: string): Boolean;
    function RunsOnce(ARoutine: TSyntaxNode): Boolean;
    function CallersGuard(ARoutine: TSyntaxNode; const APath: string): Boolean;
    function InsertFix(AAssign: TSyntaxNode; const APath: string): TArray<TRuleFix>;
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
/// fragt (auch ein anderes Feld, if FLineRef <> nil then Exit), baut nur beim ersten Aufruf auf (Lazy-Getter).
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

/// <summary>Gibt die Methode AMethod der Klasse AClass APath frei, setzt es auf nil oder gibt es weiter (Cancel,
/// ReleaseThreads)? ADepth: wie viele Aufrufebenen weiter verfolgt werden.</summary>
function TOverwriteCheck.MethodReleases(const AClass, AMethod, APath: string; ADepth: Integer): Boolean;
var
  mRoutine: TSyntaxNode;
  mClass, mPath, mKey: string;
  mDepth: Integer;
  mResult: Boolean;
begin
  mKey := UpperCase(Format('%s|%s|%s|%d', [AClass, AMethod, APath, ADepth]));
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
          if FreesOrNils(ANode, mPath) then
          begin
            Result := TSyntaxSearchStep.Found;
          end
          else if mDepth > 0 then
          begin
            mCalled := CalledName(ANode);
            if (mCalled <> '') and MethodReleases(mClass, mCalled, mPath, mDepth - 1) then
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
    ((mCalled <> '') and MethodReleases(AClass, mCalled, APath, 1));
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

/// <summary>Steht direkt nach AAssign ein try … finally, das APath freigibt (Objekt nur für die Dauer der Methode)?
/// </summary>
function TOverwriteCheck.FreedInFinallyAfter(AAssign: TSyntaxNode; const APath: string): Boolean;
var
  mParent, mFinal: TSyntaxNode;
  mIndex: Integer;
  mPath: string;
begin
  Result := False;
  mParent := AAssign.Parent;
  if mParent = nil then
  begin
    Exit;
  end;
  mPath := APath;
  for mIndex := 0 to mParent.ChildCount - 2 do
  begin
    if (mParent[mIndex] = AAssign) and (mParent[mIndex + 1].Kind = TSyntaxKind.TryStatement) then
    begin
      mFinal := mParent[mIndex + 1].FindChild(TSyntaxKind.FinallyBlock);
      Result := (mFinal <> nil) and (mFinal.Search(
        function(ANode: TSyntaxNode): TSyntaxSearchStep
        begin
          Result := TSyntaxSearchStep.Descend;
          if FreesPath(ANode, mPath) then
          begin
            Result := TSyntaxSearchStep.Found;
          end;
        end) <> nil);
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

/// <summary>Wird die Methode in der Klasse, einer Vorfahr- oder einer Unterklasse der Unit aufgerufen, und kommt
/// jeder Aufruf aus einem Konstruktor oder steht hinter einer Absicherung für APath (Freigabe, Methode, die APath
/// freigibt, nil-Prüfung von APath oder eines Feldes, das der Aufrufer oder die Methode selbst danach setzt)?
/// Lazy-Aufbau (if FRefs = nil then BuildRefs) und Schablonenmethoden der Basisklasse (if FHost <> nil then Exit;
/// FHost := AHost; BuildRows). Eine nil-Prüfung eines anderen Feldes, das niemand setzt (if FOwner = nil then
/// Exit), sichert nichts ab.</summary>
function TOverwriteCheck.CallersGuard(ARoutine: TSyntaxNode; const APath: string): Boolean;
var
  mOther, mCall: TSyntaxNode;
  mFound, mConstructor: Boolean;
  mClass, mCallerClass: string;
  mCalls: TArray<TSyntaxNode>;
  mOwnAssigned, mChecked: TArray<string>;
begin
  mClass := DeclaredClassName(ClassOf(ARoutine));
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
        mChecked := TArray<string>.Create(APath) + mOwnAssigned +
          AssignedFields(mOther, FieldsOfClass(mCallerClass) + FieldsOfClass(mClass));
        for mCall in mCalls do
        begin
          mFound := True;
          Result := Result and (mConstructor or Guarded(mOther, mCall, APath, mChecked));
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
function TOverwriteCheck.InsertFix(AAssign: TSyntaxNode; const APath: string): TArray<TRuleFix>;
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
      not FreedInFinallyAfter(mAssign, mPath) and not CallersGuard(ARoutine, mPath) then
    begin
      FReport.Add(NodeRange(mAssign), cTexts[TFieldOverwrittenText.Overwritten].Fmt([mPath, MethodOf(ARoutine)]),
        TRuleConfidence.Medium, InsertFix(mAssign, mPath));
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
  TAtlasTextTables.Add('Rules.Builtin.Flow.FieldOverwrittenWithoutFree', cTexts);

end.
