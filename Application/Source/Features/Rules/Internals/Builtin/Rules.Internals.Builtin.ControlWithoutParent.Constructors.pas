/// <summary>Zweiter Fall von control-without-parent: Zugriff im Konstruktor, bevor das Steuerelement einen Parent
/// hat.</summary>
/// <remarks>
/// Zweiter Fall der Regel control-without-parent (#3390): Im Konstruktor einer Ableitung von TWinControl (Rahmen,
/// Panels, eigene Steuerelemente; keine Formulare) hat das Steuerelement noch keinen Parent, denn den setzt der
/// Aufrufer
/// erst nach dem Anlegen. Greift der Konstruktor auf eigene Mitglieder zu, die ein Fenster brauchen (Handle,
/// SetFocus …), oder auf Kinder aus der Formulardatei, deren Fenster das des Rahmens voraussetzt (ListBox1.Items.Add,
/// PageControl1.ActivePage := …), löst das EInvalidOperation aus. Ab einer Zuweisung an Parent bzw. ParentWindow des
/// jeweiligen Steuerelements zählt der Zugriff nicht mehr. Anonyme Methoden laufen später und zählen nicht.
/// Kinder, die der Konstruktor selbst anlegt und mit Parent := Self einhängt, kennt TParentScan.
/// </remarks>
unit Rules.Internals.Builtin.ControlWithoutParent.Constructors;

interface

uses
  System.SysUtils,
  Atlas.Common.Pascal.RoutineLocals,
  Atlas.Common.Pascal.SyntaxTree,
  Rules.Internals.Builtin.WindowControls,
  Rules.Contract;

type
  /// <summary>Ein Kind aus der Formulardatei des Rahmens: Name, Klasse, Kette und OwnerData.</summary>
  TFormChild = record
    Name: string;
    ClassName: string;
    Chain: TArray<string>;
    OwnerData: Boolean;
  end;

  /// <summary>Ab dieser Stelle im Konstruktor hat das Steuerelement einen Parent (Key: Name klein, Self = '').
  /// </summary>
  TParentCutoff = record
    Key: string;
    Offset: Integer;
  end;

  TConstructorScan = class
  private
    FContext: TRuleContext;
    FControls: TWindowControls;
    FRoutine: TSyntaxNode;
    FClassName: string;
    FSelfChain: TArray<string>;
    FLocals: TArray<TRoutineLocal>;
    FChildren: TArray<TFormChild>;
    FCutoffs: TArray<TParentCutoff>;
    procedure LoadChildren;
    /// <summary>Stellen im Konstruktor, ab denen ein Steuerelement über eine Zuweisung an Parent einen Parent
    /// hat.</summary>
    procedure FindCutoffs;
    /// <summary>Sucht das Unterelement AName aus der Formulardatei.</summary>
    function ChildNamed(const AName: string; out AChild: TFormChild): Boolean;
    /// <summary>Ist AName an AOffset eine lokale Variable der Routine oder Result?</summary>
    function IsLocal(const AName: string; AOffset: Integer): Boolean;
    /// <summary>Liegt AOffset hinter der Stelle, an der das Steuerelement mit dem Schlüssel AKey einen Parent
    /// bekommt?</summary>
    function BeyondCutoff(const AKey: string; AOffset: Integer): Boolean;
    /// <summary>Treffer für die Verwendung AUse, wenn sie ein Fenster braucht, das Steuerelement aber noch keinen
    /// Parent hat.</summary>
    function HitOf(AUse: TSyntaxNode; ABare: Boolean; const AChain: TArray<string>; const ADisplay: string;
      AOwnerData: Boolean; out AHit: TWindowHit): Boolean;
    function Skipped(AUse: TSyntaxNode): Boolean;
  public
    /// <summary>Prüft den Konstruktor ARoutine der Klasse AClassName mit den Steuerelementen AControls und Locals
    /// ALocals.</summary>
    constructor Create(const AContext: TRuleContext; AControls: TWindowControls; ARoutine: TSyntaxNode;
      const AClassName: string; const ALocals: TArray<TRoutineLocal>);
    /// <summary>Zugriffe im Rumpf des Konstruktors, die ein Fenster brauchen, in Quelltextreihenfolge.</summary>
    function Find: TArray<TWindowHit>;
    /// <summary>Überschreibt die Klasse AClassName der Unit CreateParams? Dann kann sie WS_CHILD abschalten und der
    /// Konstruktor braucht keinen Parent.</summary>
    class function OverridesCreateParams(const AContext: TRuleContext; const AClassName: string): Boolean; static;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Dfm.Contract,
  Atlas.Common.Dfm.FormModel,
  Atlas.Common.Pascal.SyntaxNodes,
  Rules.Internals.Trees;

const
  cParentMembers: array[0..1] of string = ('Parent', 'ParentWindow');

constructor TConstructorScan.Create(const AContext: TRuleContext; AControls: TWindowControls; ARoutine: TSyntaxNode;
  const AClassName: string; const ALocals: TArray<TRoutineLocal>);
begin
  inherited Create;
  FContext := AContext;
  FControls := AControls;
  FRoutine := ARoutine;
  FClassName := AClassName;
  FLocals := ALocals;
  FSelfChain := AControls.ChainOf(AClassName);
  LoadChildren;
  FindCutoffs;
end;

/// <summary>OwnerData = True unter den Eigenschaften der Komponente?</summary>
function HasOwnerData(AObject: TDfmObject): Boolean;
var
  mProperty: TDfmProperty;
begin
  for mProperty in AObject.Properties do
  begin
    if SameText(mProperty.Name, 'OwnerData') then
    begin
      Exit(SameText(Trim(mProperty.Value), 'True'));
    end;
  end;
  Result := False;
end;

/// <summary>Die Komponenten der Formulardatei, die Steuerelemente mit Fenster sind; nur wenn die Datei zur Klasse
/// gehört.</summary>
procedure TConstructorScan.LoadChildren;
var
  mModel: TFormModel;
  mComponent: TFormComponent;
  mChild: TFormChild;
begin
  FChildren := nil;
  if Trim(FContext.FormText) = '' then
  begin
    Exit;
  end;
  mModel := TFormModel.Create(FContext.FormText);
  try
    if not SameText(mModel.FormClass, FClassName) then
    begin
      Exit;
    end;
    for mComponent in mModel.Components do
    begin
      mChild.Name := mComponent.Obj.Name;
      mChild.ClassName := mComponent.Obj.TypeName;
      mChild.Chain := FControls.ChainOf(mChild.ClassName);
      mChild.OwnerData := HasOwnerData(mComponent.Obj);
      if (mChild.Name <> '') and TWindowControls.IsChildControl(mChild.Chain) then
      begin
        FChildren := FChildren + [mChild];
      end;
    end;
  finally
    mModel.Free;
  end;
end;

/// <summary>Schlüssel des Steuerelements, dessen Parent die Zuweisung ATarget setzt: Self = '', Kind = Name klein;
/// nil-Wert ohne Zuweisung dieser Art.</summary>
function ParentTargetKey(ATarget: TSyntaxNode; out AKey: string): Boolean;
begin
  Result := False;
  AKey := '';
  if (ATarget.Kind = TSyntaxKind.Identifier) and MatchText(ATarget.Name, cParentMembers) then
  begin
    Result := True;
  end
  else if (ATarget.Kind = TSyntaxKind.MemberAccess) and (ATarget.ChildCount = 1) and
    MatchText(ATarget.Name, cParentMembers) and (ATarget[0].Kind = TSyntaxKind.Identifier) then
  begin
    Result := True;
    if not SameText(ATarget[0].Name, 'Self') then
    begin
      AKey := LowerCase(ATarget[0].Name);
    end;
  end;
end;

procedure TConstructorScan.FindCutoffs;
var
  mNode: TSyntaxNode;
  mCutoff: TParentCutoff;
  mIndex: Integer;
  mKnown: Boolean;
begin
  FCutoffs := nil;
  for mNode in TSyntaxNode.PreOrder(FRoutine) do
  begin
    if (mNode.Kind <> TSyntaxKind.AssignStatement) or not ParentTargetKey(mNode[0], mCutoff.Key) then
    begin
      Continue;
    end;
    mCutoff.Offset := mNode.StartOffset;
    mKnown := False;
    for mIndex := 0 to High(FCutoffs) do
    begin
      mKnown := mKnown or (FCutoffs[mIndex].Key = mCutoff.Key);
    end;
    if not mKnown then
    begin
      FCutoffs := FCutoffs + [mCutoff];
    end;
  end;
end;

function TConstructorScan.BeyondCutoff(const AKey: string; AOffset: Integer): Boolean;
var
  mCutoff: TParentCutoff;
begin
  for mCutoff in FCutoffs do
  begin
    if (mCutoff.Key = AKey) and (AOffset > mCutoff.Offset) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TConstructorScan.ChildNamed(const AName: string; out AChild: TFormChild): Boolean;
var
  mChild: TFormChild;
begin
  for mChild in FChildren do
  begin
    if SameText(mChild.Name, AName) then
    begin
      AChild := mChild;
      Exit(True);
    end;
  end;
  Result := False;
end;

function TConstructorScan.IsLocal(const AName: string; AOffset: Integer): Boolean;
begin
  Result := (TRoutineLocals.IndexOf(FLocals, AName, AOffset) >= 0) or SameText(AName, 'Result');
end;

/// <summary>Steht AUse in einer anonymen oder verschachtelten Routine des Konstruktors? Sie laufen später.</summary>
function TConstructorScan.Skipped(AUse: TSyntaxNode): Boolean;
begin
  Result := TSyntaxNodes.Enclosing(AUse, [TSyntaxKind.AnonymousMethod, TSyntaxKind.RoutineDecl], FRoutine) <> nil;
end;

function TConstructorScan.HitOf(AUse: TSyntaxNode; ABare: Boolean; const AChain: TArray<string>;
  const ADisplay: string; AOwnerData: Boolean; out AHit: TWindowHit): Boolean;
var
  mAccess: TAccessChain;
  mMember: string;
begin
  mAccess := TAccessChain.Of_(AUse, ABare);
  Result := (Length(mAccess.Names) > 0) and FControls.Needs(AChain, mAccess, AOwnerData, mMember);
  if Result then
  begin
    AHit := Default(TWindowHit);
    AHit.Range := TTextRange.Create(AUse.StartPos, mAccess.Member.EndPos);
    AHit.Member := ADisplay + '.' + mAccess.Names[0];
    AHit.Receiver := FClassName;
    AHit.InConstructor := True;
  end;
end;

function TConstructorScan.Find: TArray<TWindowHit>;
var
  mNode: TSyntaxNode;
  mChild: TFormChild;
  mHit: TWindowHit;
  mFound: Boolean;
begin
  Result := nil;
  for mNode in TSyntaxNode.PreOrder(FRoutine.FindChild(TSyntaxKind.Block)) do
  begin
    if (mNode.Kind <> TSyntaxKind.Identifier) or Skipped(mNode) then
    begin
      Continue;
    end;
    if SameText(mNode.Name, 'Self') then
    begin
      mFound := not BeyondCutoff('', mNode.StartOffset) and
        HitOf(mNode, False, FSelfChain, FClassName, False, mHit);
    end
    else if ChildNamed(mNode.Name, mChild) and not IsLocal(mNode.Name, mNode.StartOffset) then
    begin
      // Das Fenster des Kindes hängt am Fenster des Rahmens: Auch ein Parent des Rahmens zählt.
      mFound := not BeyondCutoff(LowerCase(mChild.Name), mNode.StartOffset) and
        not BeyondCutoff('', mNode.StartOffset) and HitOf(mNode, False, mChild.Chain, mChild.ClassName, mChild.OwnerData, mHit);
    end
    else
    begin
      mFound := not IsLocal(mNode.Name, mNode.StartOffset) and not BeyondCutoff('', mNode.StartOffset) and
        HitOf(mNode, True, FSelfChain, FClassName, False, mHit);
    end;
    if mFound then
    begin
      Result := Result + [mHit];
    end;
  end;
end;

class function TConstructorScan.OverridesCreateParams(const AContext: TRuleContext;
  const AClassName: string): Boolean;
var
  mDecl, mNode: TSyntaxNode;
begin
  for mDecl in AContext.Tree.TypeDeclsNamed(AClassName) do
  begin
    for mNode in TSyntaxNode.PreOrder(mDecl) do
    begin
      if (mNode.Kind = TSyntaxKind.RoutineHeader) and SameText(mNode.Name, 'CreateParams') then
      begin
        Exit(True);
      end;
    end;
  end;
  Result := False;
end;

end.
