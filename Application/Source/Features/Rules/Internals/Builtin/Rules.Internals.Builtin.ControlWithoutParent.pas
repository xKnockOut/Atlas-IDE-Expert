/// <summary>Regel control-without-parent: im Code erzeugtes Steuerelement ohne Parent.</summary>
/// <remarks>
/// Regel control-without-parent (#3390, Gruppe Fehler finden):
///   Ein im Code erzeugtes Steuerelement (TXyz.Create(…) mit Vorfahr TWinControl, kein Formular) hat ohne Parent
///   kein Fenster. Mitglieder, die eins brauchen, lösen EInvalidOperation "Element … hat kein übergeordnetes Fenster"
///   aus: Items.Add einer TListBox, Style := lbVirtual*, Tabs eines TTabControl, ActivePage eines TPageControl,
///   TTabSheet.PageControl mit sichtbarem Reiter, Handle, HandleNeeded, SetFocus, ClientWidth/ClientHeight einer
///   TScrollBox, Items.Count einer Liste mit OwnerData (Option needsWindow, Vorgabe nur nachweislich
///   fensterpflichtige).
///   Fall 1: Das Steuerelement wird in der Routine angelegt (Result, lokale oder Inline-Variable, auch ein Feld), und
///   bis zur Stelle ist ihm sicher kein Parent zugewiesen: geradliniger Code in derselben Anweisungsliste. Eine
///   Übergabe an eine Routine, ein Aufruf einer Methode des Steuerelements, die Zuweisung an eine andere Variable, eine
///   Anweisung mit if/for/try/with, die es nennt, oder ein Aufruf einer eigenen Methode (bei Feldern) beendet die
///   Verfolgung: Parent kann dort gesetzt werden.
///   Fall 2: Im Konstruktor einer Ableitung von TWinControl (Rahmen, Panel; kein Formular) fehlt der Parent des
///   Steuerelements selbst noch; der Zugriff auf eigene Mitglieder, auf Kinder der Formulardatei und auf Kinder, die
///   der Konstruktor mit Parent := Self einhängt, scheitert dort
///   (Rules.Internals.Builtin.ControlWithoutParent.Constructors).
///   Still bei FMX-Units, wenn der Typ nicht sicher von TWinControl erbt (Kette unbekannt), bei Klassen ohne
///   WS_CHILD (Formulare) und in Konstruktoren von Klassen, die CreateParams überschreiben. Keine Korrektur.
/// </remarks>
unit Rules.Internals.Builtin.ControlWithoutParent;

interface

uses
  Rules.Contract,
  Rules.Internals.Registry;

const
  cControlWithoutParentRuleId = 'control-without-parent';

type
  TControlWithoutParentRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

/// <summary>Meldet control-without-parent in ARegistry an.</summary>
procedure RegisterControlWithoutParentRules(const ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Severity.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Common.Index.UnitFrameworks,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.RoutineLocals,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Common.Semantics.Ancestry,
  Rules.Internals.Builtin.ControlWithoutParent.Constructors,
  Rules.Internals.Builtin.VclClasses,
  Rules.Internals.Builtin.WindowControls,
  Rules.Internals.Derived,
  Rules.Internals.Trees;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen.</summary>
  TControlWithoutParentText = (Title, NoParent, InConstructor);

const
  cTexts: array[TControlWithoutParentText] of TAtlasText = (
    (De: 'Fensterpflichtiges Mitglied eines Steuerelements ohne Parent';
     En: 'Window-dependent member of a control without a parent'),
    (De: '%s braucht ein Fenster, aber %s hat noch keinen Parent: löst EInvalidOperation aus. Erst Parent setzen ' +
      'oder in CreateWnd füllen.';
     En: '%s needs a window handle, but %s has no Parent yet. Raises EInvalidOperation. Set Parent first or fill it ' +
      'in CreateWnd.'),
    (De: '%s braucht ein Fenster, aber %s hat im Konstruktor noch keinen Parent: löst EInvalidOperation aus. In ' +
      'CreateWnd füllen oder erst nach dem Einhängen.';
     En: '%s needs a window handle, but %s has no parent yet in the constructor. Raises EInvalidOperation. Fill ' +
      'it in CreateWnd or after it is parented.'));

{$SCOPEDENUMS OFF}

const
  // Zuweisungen, die dem Steuerelement einen Parent geben (Seitenreiter über PageControl).
  cParentMembers: array[0..2] of string = ('Parent', 'ParentWindow', 'PageControl');
  // Anweisungslisten: Hier stehen Anweisungen hintereinander.
  cListKinds = [TSyntaxKind.Block, TSyntaxKind.TryStatement, TSyntaxKind.FinallyBlock, TSyntaxKind.ExceptBlock,
    TSyntaxKind.RepeatStatement, TSyntaxKind.CaseElse];

type
  /// <summary>Ein Steuerelement, das in der Routine ohne Parent angelegt wurde.</summary>
  TTrackedControl = record
    Name: string;
    ClassName: string;
    Chain: TArray<string>;
    OwnerData: Boolean;
    /// <summary>Ein Feld (kein Result, keine lokale Variable): eigene Aufrufe können Parent setzen.</summary>
    FieldLike: Boolean;
    /// <summary>Parent := Self im Konstruktor eines Rahmens: ohne Fenster, bis der Rahmen eingehängt ist.</summary>
    SelfParent: Boolean;
  end;

  /// <summary>Wie ein Bezeichner des Steuerelements benutzt wird.</summary>
  TControlUse = (Escapes, Property_, DirectCall);

  /// <summary>Verfolgt die Steuerelemente einer Routine ohne Parent und sammelt die Zugriffe, die ein Fenster
  /// brauchen.</summary>
  TParentScan = class
  private
    FContext: TRuleContext;
    FControls: TWindowControls;
    FRoutine: TSyntaxNode;
    FLocals: TArray<TRoutineLocal>;
    FTracked: TArray<TTrackedControl>;
    FHiddenTabs: TArray<string>;
    FConstructorClass: string;
    FHits: TArray<TWindowHit>;
    function CreatedClass(AValue: TSyntaxNode): string;
    function IndexOfTracked(const AName: string): Integer;
    procedure Track(const AName, AClassName: string);
    procedure Untrack(AIndex: Integer);
    procedure NoteHiddenTab(AStatement: TSyntaxNode);
    function UseOf(AUse: TSyntaxNode): TControlUse;
    function ReceiverOf(const ATracked: TTrackedControl): string;
    function SetsParent(const AChain: TAccessChain): Boolean;
    procedure AddHit(AUse: TSyntaxNode; const AChain: TAccessChain; const AMember: string;
      const ATracked: TTrackedControl);
    function CheckTabParent(AUse, AStatement: TSyntaxNode; const ATracked: TTrackedControl): Boolean;
    function EvaluateUse(AUse, AStatement: TSyntaxNode; var ATracked: TTrackedControl): Boolean;
    function Evaluate(AIndex: Integer; AStatement: TSyntaxNode): Boolean;
    procedure UntrackFields;
    procedure ScanSimple(AStatement: TSyntaxNode);
    procedure ScanComplex(AStatement: TSyntaxNode);
    procedure TrackCreated(AStatement: TSyntaxNode);
    procedure ScanList(AList: TSyntaxNode);
  public
    constructor Create(const AContext: TRuleContext; AControls: TWindowControls);
    /// <summary>Prüft die Anweisungslisten von ARoutine; AConstructorClass: Klasse, deren Konstruktor ARoutine ist und
    /// die ein Steuerelement ohne Parent ist (Parent := Self bleibt ohne Fenster), sonst ''.</summary>
    procedure ScanRoutine(ARoutine: TSyntaxNode; const AConstructorClass: string);
    property Hits: TArray<TWindowHit> read FHits;
  end;

{ TParentScan }

constructor TParentScan.Create(const AContext: TRuleContext; AControls: TWindowControls);
begin
  inherited Create;
  FContext := AContext;
  FControls := AControls;
end;

/// <summary>Klasse, die AValue anlegt (TXyz.Create(…)), wenn sie ein Steuerelement mit Fenster ist, sonst ''.
/// </summary>
function TParentScan.CreatedClass(AValue: TSyntaxNode): string;
var
  mCallee: TSyntaxNode;
  mName: string;
begin
  Result := '';
  mCallee := TSyntaxNodes.Unparen(AValue);
  if (mCallee.Kind = TSyntaxKind.Call) and (mCallee.ChildCount > 0) then
  begin
    mCallee := mCallee[0];
  end;
  if (mCallee.Kind <> TSyntaxKind.MemberAccess) or (mCallee.ChildCount <> 1) or
    not SameText(mCallee.Name, 'Create') then
  begin
    Exit;
  end;
  mName := TVclClasses.BareName(TSyntaxNodes.DottedName(mCallee[0]));
  if (mName <> '') and TWindowControls.IsChildControl(FControls.ChainOf(mName)) then
  begin
    Result := mName;
  end;
end;

function TParentScan.IndexOfTracked(const AName: string): Integer;
begin
  for Result := 0 to High(FTracked) do
  begin
    if SameText(FTracked[Result].Name, AName) then
    begin
      Exit;
    end;
  end;
  Result := -1;
end;

procedure TParentScan.Track(const AName, AClassName: string);
var
  mControl: TTrackedControl;
  mIndex: Integer;
begin
  mControl := Default(TTrackedControl);
  mControl.Name := AName;
  mControl.ClassName := AClassName;
  mControl.Chain := FControls.ChainOf(AClassName);
  mControl.FieldLike := not SameText(AName, 'Result') and
    (TRoutineLocals.IndexOf(FLocals, AName, FRoutine.EndOffset) < 0);
  mIndex := IndexOfTracked(AName);
  if mIndex >= 0 then
  begin
    FTracked[mIndex] := mControl;
  end
  else
  begin
    FTracked := FTracked + [mControl];
  end;
end;

procedure TParentScan.Untrack(AIndex: Integer);
begin
  Delete(FTracked, AIndex, 1);
end;

/// <summary>Merkt sich Name.TabVisible := False: Der Reiter des Seitenreiters ist versteckt.</summary>
procedure TParentScan.NoteHiddenTab(AStatement: TSyntaxNode);
var
  mTarget: TSyntaxNode;
begin
  if (AStatement.Kind <> TSyntaxKind.AssignStatement) or (AStatement.ChildCount <> 2) then
  begin
    Exit;
  end;
  mTarget := AStatement[0];
  if (mTarget.Kind = TSyntaxKind.MemberAccess) and SameText(mTarget.Name, 'TabVisible') and
    (mTarget.ChildCount = 1) and SameText(TSyntaxNodes.Unparen(AStatement[1]).Name, 'False') then
  begin
    FHiddenTabs := FHiddenTabs + [LowerCase(TSyntaxNodes.DottedName(mTarget[0]))];
  end;
end;

function TParentScan.UseOf(AUse: TSyntaxNode): TControlUse;
var
  mMember, mCaller: TSyntaxNode;
begin
  Result := TControlUse.Escapes;
  mMember := AUse.Parent;
  if (mMember = nil) or (mMember.Kind <> TSyntaxKind.MemberAccess) or (mMember[0] <> AUse) then
  begin
    Exit;
  end;
  Result := TControlUse.Property_;
  mCaller := mMember.Parent;
  if (mCaller <> nil) and (mCaller.Kind in [TSyntaxKind.Call, TSyntaxKind.CallStatement]) and
    (mCaller[0] = mMember) then
  begin
    Result := TControlUse.DirectCall;
  end;
end;

function TParentScan.SetsParent(const AChain: TAccessChain): Boolean;
begin
  Result := AChain.Written and (Length(AChain.Names) = 1) and MatchText(AChain.Names[0], cParentMembers);
end;

/// <summary>Wer ohne Fenster ist: das Steuerelement, bei einem Kind des Konstruktors (Parent := Self) die Klasse des
/// Konstruktors, die noch keinen Parent hat.</summary>
function TParentScan.ReceiverOf(const ATracked: TTrackedControl): string;
begin
  Result := ATracked.Name;
  if ATracked.SelfParent then
  begin
    Result := FConstructorClass;
  end;
end;

procedure TParentScan.AddHit(AUse: TSyntaxNode; const AChain: TAccessChain; const AMember: string;
  const ATracked: TTrackedControl);
var
  mHit: TWindowHit;
begin
  mHit := Default(TWindowHit);
  mHit.Range := TTextRange.Create(AUse.StartPos, AChain.Member.EndPos);
  mHit.Member := ATracked.ClassName + '.' + AMember;
  mHit.Receiver := ReceiverOf(ATracked);
  mHit.InConstructor := ATracked.SelfParent;
  FHits := FHits + [mHit];
end;

/// <summary>Sheet.PageControl := Seitenreiter, solange der Seitenreiter keinen Parent hat: Mit sichtbarem Reiter
/// trägt die VCL den Reiter ins Fenster des Seitenreiters ein. AUse ist der Seitenreiter auf der rechten Seite.
/// </summary>
function TParentScan.CheckTabParent(AUse, AStatement: TSyntaxNode; const ATracked: TTrackedControl): Boolean;
var
  mTarget: TSyntaxNode;
  mHit: TWindowHit;
begin
  mTarget := AStatement[0];
  Result := (AStatement.Kind = TSyntaxKind.AssignStatement) and (AStatement.ChildCount = 2) and
    (AStatement[1] = AUse) and (mTarget.Kind = TSyntaxKind.MemberAccess) and (mTarget.ChildCount = 1) and
    FControls.HasTabNeed(mTarget.Name) and TVclClasses.Has(ATracked.Chain, 'TPageControl') and
    not MatchText(LowerCase(TSyntaxNodes.DottedName(mTarget[0])), FHiddenTabs);
  if Result then
  begin
    mHit := Default(TWindowHit);
    mHit.Range := TTextRange.Create(mTarget.StartPos, mTarget.EndPos);
    mHit.Member := 'TTabSheet.' + mTarget.Name;
    mHit.Receiver := ReceiverOf(ATracked);
    mHit.InConstructor := ATracked.SelfParent;
    FHits := FHits + [mHit];
  end;
end;

/// <summary>Wertet einen Bezeichner des Steuerelements aus; False, wenn die Verfolgung dort endet.</summary>
function TParentScan.EvaluateUse(AUse, AStatement: TSyntaxNode; var ATracked: TTrackedControl): Boolean;
var
  mChain: TAccessChain;
  mMember: string;
  mNeeds: Boolean;
begin
  Result := False;
  if TSyntaxNodes.Enclosing(AUse, [TSyntaxKind.AnonymousMethod], FRoutine) <> nil then
  begin
    Exit;
  end;
  if UseOf(AUse) = TControlUse.Escapes then
  begin
    CheckTabParent(AUse, AStatement, ATracked);
    Exit;
  end;
  mChain := TAccessChain.Of_(AUse, False);
  if SetsParent(mChain) then
  begin
    ATracked.SelfParent := (FConstructorClass <> '') and SameText(mChain.Names[0], 'Parent') and
      SameText(TSyntaxNodes.Unparen(mChain.Top.Parent[1]).Name, 'Self');
    Exit(ATracked.SelfParent);
  end;
  if mChain.Written and (Length(mChain.Names) = 1) and SameText(mChain.Names[0], 'OwnerData') then
  begin
    ATracked.OwnerData := SameText(TSyntaxNodes.Unparen(mChain.Top.Parent[1]).Name, 'True');
  end;
  mNeeds := FControls.Needs(ATracked.Chain, mChain, ATracked.OwnerData, mMember);
  if mNeeds then
  begin
    AddHit(AUse, mChain, mMember, ATracked);
  end;
  Result := mNeeds or (UseOf(AUse) = TControlUse.Property_);
end;

/// <summary>Wertet die Anweisung für das Steuerelement an AIndex aus; False, wenn es die Verfolgung beendet.
/// </summary>
function TParentScan.Evaluate(AIndex: Integer; AStatement: TSyntaxNode): Boolean;
var
  mUse: TSyntaxNode;
  mTracked: TTrackedControl;
begin
  mTracked := FTracked[AIndex];
  Result := True;
  for mUse in TSyntaxNode.IdentifierUses(AStatement, mTracked.Name) do
  begin
    Result := EvaluateUse(mUse, AStatement, mTracked) and Result;
  end;
  FTracked[AIndex] := mTracked;
end;

/// <summary>Beendet die Verfolgung der Felder: Ein Aufruf einer eigenen Methode kann ihren Parent setzen.</summary>
procedure TParentScan.UntrackFields;
var
  mIndex: Integer;
begin
  for mIndex := High(FTracked) downto 0 do
  begin
    if FTracked[mIndex].FieldLike then
    begin
      Untrack(mIndex);
    end;
  end;
end;

/// <summary>Ruft die Anweisung eine Methode von Self (Aufruf ohne Objekt, Self.X(…), inherited) auf?</summary>
function CallsOwnMethod(AStatement: TSyntaxNode): Boolean;
var
  mNode, mCallee: TSyntaxNode;
begin
  for mNode in TSyntaxNode.PreOrder(AStatement) do
  begin
    if mNode.Kind = TSyntaxKind.InheritedExpr then
    begin
      Exit(True);
    end;
    if (mNode.Kind in [TSyntaxKind.Call, TSyntaxKind.CallStatement]) and (mNode.ChildCount > 0) then
    begin
      mCallee := mNode[0];
      if (mCallee.Kind = TSyntaxKind.Identifier) or ((mCallee.Kind = TSyntaxKind.MemberAccess) and
        (mCallee.ChildCount = 1) and SameText(TSyntaxNodes.DottedName(mCallee[0]), 'Self')) then
      begin
        Exit(True);
      end;
    end;
  end;
  Result := False;
end;

procedure TParentScan.ScanSimple(AStatement: TSyntaxNode);
var
  mIndex: Integer;
begin
  NoteHiddenTab(AStatement);
  for mIndex := High(FTracked) downto 0 do
  begin
    if not Evaluate(mIndex, AStatement) then
    begin
      Untrack(mIndex);
    end;
  end;
  if CallsOwnMethod(AStatement) then
  begin
    UntrackFields;
  end;
  TrackCreated(AStatement);
end;

/// <summary>if, for, try, with …: Was die Anweisung nennt, ist nicht mehr geradlinig und wird nicht verfolgt.
/// </summary>
procedure TParentScan.ScanComplex(AStatement: TSyntaxNode);
var
  mIndex: Integer;
begin
  for mIndex := High(FTracked) downto 0 do
  begin
    if TSyntaxNodes.Mentions(AStatement, FTracked[mIndex].Name) then
    begin
      Untrack(mIndex);
    end;
  end;
  if CallsOwnMethod(AStatement) then
  begin
    UntrackFields;
  end;
end;

/// <summary>Legt die Anweisung ein Steuerelement an (X := TXyz.Create(…), var X := TXyz.Create(…))? Dann wird X
/// verfolgt.</summary>
procedure TParentScan.TrackCreated(AStatement: TSyntaxNode);
var
  mClass, mName: string;
begin
  mClass := '';
  mName := '';
  if (AStatement.Kind = TSyntaxKind.AssignStatement) and (AStatement.ChildCount = 2) and
    (AStatement[0].Kind = TSyntaxKind.Identifier) then
  begin
    mName := AStatement[0].Name;
    mClass := CreatedClass(AStatement[1]);
  end
  else if (AStatement.Kind = TSyntaxKind.InlineVar) and (AStatement.ChildCount > 0) and
    (Pos(',', AStatement.Name) = 0) and not (AStatement[AStatement.ChildCount - 1].Kind in TRoutineLocals.cTypeKinds) then
  begin
    mName := AStatement.Name;
    mClass := CreatedClass(AStatement[AStatement.ChildCount - 1]);
  end;
  if mClass <> '' then
  begin
    Track(mName, mClass);
  end;
end;

procedure TParentScan.ScanList(AList: TSyntaxNode);
var
  mStatement: TSyntaxNode;
  mIndex: Integer;
begin
  FTracked := nil;
  FHiddenTabs := nil;
  for mIndex := 0 to AList.ChildCount - 1 do
  begin
    mStatement := AList[mIndex];
    if mStatement.Kind in [TSyntaxKind.AssignStatement, TSyntaxKind.CallStatement, TSyntaxKind.InlineVar] then
    begin
      ScanSimple(mStatement);
    end
    else
    begin
      ScanComplex(mStatement);
    end;
  end;
end;

procedure TParentScan.ScanRoutine(ARoutine: TSyntaxNode; const AConstructorClass: string);
var
  mLists: TArray<TSyntaxNode>;
  mList: TSyntaxNode;
begin
  FRoutine := ARoutine;
  FConstructorClass := AConstructorClass;
  FLocals := TRoutineLocals.Collect(FContext.Text, FContext.Tree, ARoutine);
  mLists := nil;
  ARoutine.Walk(
    function(ANode: TSyntaxNode): Boolean
    begin
      Result := (ANode = ARoutine) or (ANode.Kind <> TSyntaxKind.RoutineDecl);
      if Result and (ANode.Kind in cListKinds) then
      begin
        mLists := mLists + [ANode];
      end;
    end);
  for mList in mLists do
  begin
    ScanList(mList);
  end;
end;

{ TControlWithoutParentRule }

function TControlWithoutParentRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cControlWithoutParentRuleId, TRuleSeverity.Warning,
    cTexts[TControlWithoutParentText.Title].Text);
end;

/// <summary>Name der Klasse, zu der der Konstruktor ARoutine gehört (TFrame1 bei TFrame1.Create); '' bei anderen
/// Routinen.</summary>
function ConstructorClassOf(const AContext: TRuleContext; ARoutine: TSyntaxNode): string;
var
  mHead: string;
  mDot: Integer;
begin
  Result := '';
  mHead := TrimLeft(Copy(AContext.Text, ARoutine.StartOffset + 1, Length('constructor') + 1));
  mDot := LastDelimiter('.', ARoutine.Name);
  if StartsText('constructor', mHead) and (mDot > 1) then
  begin
    Result := TVclClasses.BareName(Copy(ARoutine.Name, 1, mDot - 1));
  end;
end;

procedure ReportHits(const AReport: IRuleReport; const AHits: TArray<TWindowHit>);
var
  mHit: TWindowHit;
  mText: TAtlasText;
begin
  for mHit in AHits do
  begin
    mText := cTexts[TControlWithoutParentText.NoParent];
    if mHit.InConstructor then
    begin
      mText := cTexts[TControlWithoutParentText.InConstructor];
    end;
    AReport.Add(mHit.Range, mText.Fmt([mHit.Member, mHit.Receiver]), TRuleConfidence.High);
  end;
end;

/// <summary>Zugriffe in AClassName.Create ohne Parent (Fall 2); leer, wenn die Klasse kein Steuerelement mit
/// Fenster ist oder CreateParams überschreibt.</summary>
function ConstructorHits(const AContext: TRuleContext; AControls: TWindowControls; ARoutine: TSyntaxNode;
  const AClassName: string): TArray<TWindowHit>;
var
  mScan: TConstructorScan;
begin
  Result := nil;
  if (AClassName = '') or not TWindowControls.IsChildControl(AControls.ChainOf(AClassName)) or
    TConstructorScan.OverridesCreateParams(AContext, AClassName) then
  begin
    Exit;
  end;
  mScan := TConstructorScan.Create(AContext, AControls, ARoutine, AClassName,
    TRoutineLocals.Collect(AContext.Text, AContext.Tree, ARoutine));
  try
    Result := mScan.Find;
  finally
    mScan.Free;
  end;
end;

procedure TControlWithoutParentRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mCache: IRuleDerivedCache;
  mAncestry: TAncestry;
  mControls: TWindowControls;
  mScan: TParentScan;
  mRoutine: TSyntaxNode;
  mClass: string;
begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) or
    (TUnitFrameworks.OfUses(TPascalUses.UsedUnits(AContext.Tree.Tokens)) <> TUnitFramework.Vcl) then
  begin
    Exit;
  end;
  mCache := TRuleDerived.Open(AContext);
  mAncestry := TAncestry.Create(AContext.Index, TRuleDerived.UnitIndex(mCache, AContext));
  try
    mControls := TWindowControls.Create(mAncestry, TWindowControls.Parse(
      TRuleOptions.Strings(AContext.Options, 'needsWindow', TWindowControls.Defaults)));
    try
      mScan := TParentScan.Create(AContext, mControls);
      try
        for mRoutine in TRuleDerived.Routines(mCache, AContext) do
        begin
          mClass := ConstructorClassOf(AContext, mRoutine);
          if not TWindowControls.IsChildControl(mControls.ChainOf(mClass)) then
          begin
            mClass := '';
          end;
          mScan.ScanRoutine(mRoutine, mClass);
          ReportHits(AReport, ConstructorHits(AContext, mControls, mRoutine, mClass));
        end;
        ReportHits(AReport, mScan.Hits);
      finally
        mScan.Free;
      end;
    finally
      mControls.Free;
    end;
  finally
    mAncestry.Free;
  end;
end;

procedure RegisterControlWithoutParentRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TControlWithoutParentRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.ControlWithoutParent', cTexts);

end.
