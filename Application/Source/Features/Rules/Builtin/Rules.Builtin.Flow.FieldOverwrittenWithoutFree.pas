unit Rules.Builtin.Flow.FieldOverwrittenWithoutFree;

// Regel field-overwritten-without-free (#3838): Eine Methode (nicht Konstruktor, nicht Destruktor) erzeugt ein
// Objektfeld neu (FFeld := TKlasse.Create), ohne dass davor das alte Objekt freigegeben oder das Feld geprüft
// wird. Jeder weitere Aufruf der Methode leckt das vorige Objekt, auch wenn der Destruktor das Feld freigibt
// (dann bleibt field-not-freed stumm). Still bleibt die Regel, wenn davor in der Methode
//   - FFeld.Free, FreeAndNil(FFeld) oder Destroy steht,
//   - ein Feld der Klasse auf nil geprüft wird (Assigned, = nil, <> nil; auch im Kopf eines umschließenden if;
//     auch ein anderes, auch ein Interface-Feld: Lazy-Aufbau mit if FTypes = nil),
//   - FFeld schon zugewiesen wurde (auch nil) oder weitergegeben wird (rechte Seite, Argument),
// bei Komponenten mit Owner, Feldern vom Typ Interface oder Record, lokalen Variablen sowie in Methoden, die nur
// einmal laufen: Init, Initialize, AfterConstruction, Loaded, SetUp (DUnit), Methoden von DUnitX-Testklassen
// (Attribute [Setup], [TearDown], [Test]), OnCreate-Behandlungen (FormCreate(Sender: TObject)) und Methoden,
// die nur aus Konstruktoren der Klasse aufgerufen werden. Die Freigabe in einer Hilfsmethode davor wird nicht
// verfolgt. Korrektur: FreeAndNil(FFeld) vor die Zuweisung, wenn sie als eigene Anweisung in einem begin-Block
// steht.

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
    function Text(ANode: TSyntaxNode): string;
    function ObjectFieldsOf(const AQualifiedClass: string): TArray<string>;
    function IsTestClass(const AQualifiedClass: string): Boolean;
    function IsFieldCreation(ANode: TSyntaxNode; const AFields, ALocals: TArray<string>): Boolean;
    function Creations(ARoutine: TSyntaxNode; const AFields, ALocals: TArray<string>): TArray<TSyntaxNode>;
    function ChecksAnyField(ANode: TSyntaxNode; const AFields: TArray<string>): Boolean;
    function Guards(ANode: TSyntaxNode; const APath: string; const AFields: TArray<string>): Boolean;
    function Guarded(ARoutine, AAssign: TSyntaxNode; const APath: string; const AFields: TArray<string>): Boolean;
    function RunsOnce(ARoutine: TSyntaxNode): Boolean;
    function CalledOnlyFromConstructors(ARoutine: TSyntaxNode): Boolean;
    function InsertFix(AAssign: TSyntaxNode; const APath: string): TArray<TRuleFix>;
    procedure ReportCreations(ARoutine: TSyntaxNode);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    destructor Destroy; override;
    procedure Run;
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
end;

destructor TOverwriteCheck.Destroy;
begin
  FTestClasses.Free;
  FObjectFields.Free;
  FTypes.Free;
  inherited Destroy;
end;

function TOverwriteCheck.Text(ANode: TSyntaxNode): string;
begin
  Result := SourceText(FContext.Text, ANode);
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

/// <summary>Gibt ANode APath frei, prüft Felder auf nil, weist APath zu oder gibt es weiter (rechte Seite,
/// Argument)?</summary>
function TOverwriteCheck.Guards(ANode: TSyntaxNode; const APath: string; const AFields: TArray<string>): Boolean;
var
  mFreed: string;
  mToNil: Boolean;
  mIndex: Integer;
begin
  Result := (FreedBy(ANode, mFreed, mToNil) and SameText(mFreed, APath)) or ChecksAnyField(ANode, AFields);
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
begin
  mBefore := AAssign.StartOffset;
  Result := ARoutine.Search(
    function(ANode: TSyntaxNode): TSyntaxSearchStep
    begin
      Result := TSyntaxSearchStep.Descend;
      if (ANode <> ARoutine) and IsRoutineBody(ANode) then
      begin
        Result := TSyntaxSearchStep.Skip;
      end
      else if (ANode.StartOffset < mBefore) and Guards(ANode, APath, AFields) then
      begin
        Result := TSyntaxSearchStep.Found;
      end;
    end) <> nil;
end;

/// <summary>Wird die Methode nur aus Konstruktoren der Klasse aufgerufen (Init o. ä.)?</summary>
function TOverwriteCheck.CalledOnlyFromConstructors(ARoutine: TSyntaxNode): Boolean;
var
  mOther: TSyntaxNode;
  mFromConstructor: Boolean;
begin
  mFromConstructor := False;
  Result := True;
  for mOther in FRoutines do
  begin
    if Result and (mOther <> ARoutine) and SameText(ClassOf(mOther), ClassOf(ARoutine)) and
      CallsMethod(mOther, MethodOf(ARoutine)) then
    begin
      Result := StartsWithWord(FContext.Text, mOther, 'constructor');
      mFromConstructor := True;
    end;
  end;
  Result := Result and mFromConstructor;
end;

/// <summary>Methode, die nur einmal läuft oder deren Feld ein anderer Aufruf vorher freigibt.</summary>
function TOverwriteCheck.RunsOnce(ARoutine: TSyntaxNode): Boolean;
var
  mName, mHead: string;
begin
  mName := MethodOf(ARoutine);
  mHead := Trim(Text(ARoutine));
  Result := MatchText(mName, cOnceMethods) or IsTestClass(ClassOf(ARoutine)) or
    IsSenderHandler(mName, mHead, 'Create') or CalledOnlyFromConstructors(ARoutine);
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
  mAllFields := ClassFields(FindClassType(FContext.Tree.Root, DeclaredClassName(ClassOf(ARoutine))));
  for mAssign in Creations(ARoutine, mFields, LocalNames(ARoutine)) do
  begin
    mPath := FreedPath(mAssign[0]);
    if not Guarded(ARoutine, mAssign, mPath, mAllFields) and not RunsOnce(ARoutine) then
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
