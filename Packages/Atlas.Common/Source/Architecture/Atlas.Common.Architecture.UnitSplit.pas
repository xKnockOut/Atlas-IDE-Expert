/// <summary>Schlägt vor, wie sich eine große Unit nach Zusammenhang aufteilen lässt (#2154), für das MCP-Werkzeug
/// split_unit.</summary>
/// <remarks>
/// Unit aufteilen nach Zusammenhang (#2154, Stufe 1): Vorschlag, wie sich eine große Unit in mehrere schneiden
/// lässt, für das MCP-Werkzeug split_unit.
///
/// - Knoten sind die Teile oberster Ebene (Atlas.Common.Pascal.DeclarationParts): ein Typ samt Methodenrümpfen,
///   freie Routinen, Konstanten, Variablen, initialization. Kanten entstehen aus Bezeichnern, die den Namen
///   eines anderen Knotens tragen (nicht hinter einem Punkt); jedes Vorkommen zählt 1, Vererbung zusätzlich 3.
/// - Eine Kante ist eine Deklarationskante, wenn der Bezeichner in einer Deklaration steht (Typ, Konstante,
///   Variable, Kopf einer Routine), sonst eine Rumpfkante. Steht die Quelle nach dem Schnitt im interface (weil
///   sie schon dort steht oder eine andere Gruppe sie verwendet), braucht die Kante ein uses im interface.
/// - Knoten, die sehr viele andere verwenden (Texttabellen, gemeinsame Hilfstypen), gehen nicht in den
///   Louvain-Lauf ein, sondern in eine eigene Gruppe ….Internals; sonst kleben sie alles zu einer Gruppe.
/// - Gruppen bildet TLouvain; zu kleine Gruppen gehen in die Gruppe, mit der sie am stärksten verbunden sind.
///   Bleibt eine Gruppe über der Grenze, läuft Louvain feiner (Auflösung bis 3).
/// - Zyklen sind nur im interface verboten: Gruppen auf einem Zyklus aus interface-Kanten verschmelzen. Kanten
///   aus Rümpfen dürfen in beide Richtungen laufen (zyklische uses im implementation-Teil erlaubt Delphi).
/// - Die größte Gruppe behält den Namen der Unit, die anderen heißen Unit + Hauptmitglied ohne T-Präfix.
/// - Evaluate (Stufe 2, Fenster „Unit aufteilen …“): rechnet eine vom Benutzer festgelegte Zuordnung durch, ohne
///   Louvain und ohne Verschmelzen. Gruppen auf einem Zyklus im interface sind markiert (OnCycle); Knoten, die
///   viele Gruppen verwenden, stehen in WidelyUsed.</remarks>
unit Atlas.Common.Architecture.UnitSplit;

interface

uses
  Atlas.Common.Pascal.SyntaxTree;

type
  /// <summary>Knoten der Unit (Teil oberster Ebene) für die Anzeige.</summary>
  TUnitSplitNode = record
    Name: string;
    Lines: Integer;
    InInterface: Boolean;
    IsType: Boolean;
  end;

  /// <summary>Vom Benutzer festgelegte Gruppe für Evaluate: Name der Unit und Knoten.</summary>
  TUnitSplitPlanGroup = record
    UnitName: string;
    Members: TArray<string>;
  end;

  /// <summary>uses einer Gruppe auf eine andere.</summary>
  TUnitSplitUse = record
    /// <summary>Stelle der verwendeten Gruppe in TUnitSplitProposal.Groups.</summary>
    Target: Integer;
    /// <summary>Braucht ein uses im interface (sonst reicht implementation).</summary>
    InInterface: Boolean;
    /// <summary>Verwendete Knoten der Zielgruppe in Quelltextreihenfolge.</summary>
    Names: TArray<string>;
  end;

  TUnitSplitGroup = record
    UnitName: string;
    /// <summary>Behält den Namen und die Datei der Ausgangsunit.</summary>
    Keeps: Boolean;
    /// <summary>Gemeinsam genutzte Knoten (….Internals).</summary>
    Shared: Boolean;
    Lines: Integer;
    /// <summary>Knoten in Quelltextreihenfolge.</summary>
    Members: TArray<string>;
    /// <summary>Knoten aus dem implementation-Teil, die andere Gruppen verwenden und deshalb ins interface
    /// müssen.</summary>
    ToInterface: TArray<string>;
    Uses_: TArray<TUnitSplitUse>;
    /// <summary>Liegt auf einem Zyklus aus uses im interface (nur Evaluate; Propose verschmilzt solche Gruppen).
    /// </summary>
    OnCycle: Boolean;
  end;

  TUnitSplitProposal = record
    UnitName: string;
    /// <summary>Codezeilen der Unit wie bei metric-unit-length (ohne Kommentare, XML-Doku und Leerzeilen, #4158);
    /// Lines der Knoten und Gruppen zählen ebenso.</summary>
    TotalLines: Integer;
    MaxLines: Integer;
    NodeCount: Integer;
    Groups: TArray<TUnitSplitGroup>;
    /// <summary>So viele Gruppen gingen wegen eines Zyklus im interface in einer anderen auf.</summary>
    MergedForCycles: Integer;
    /// <summary>Gruppenpaare, die sich gegenseitig verwenden (nur über implementation möglich).</summary>
    BackEdges: Integer;
    /// <summary>Mitglieder (TFoo.Bar) mit private oder protected, die eine andere Gruppe vermutlich verwendet
    /// und die deshalb public werden müssten.</summary>
    MemberVisibility: TArray<string>;
    /// <summary>Alle Knoten in Quelltextreihenfolge.</summary>
    Nodes: TArray<TUnitSplitNode>;
    /// <summary>Knoten, die mindestens cWidelyUsedGroups andere Gruppen verwenden.</summary>
    WidelyUsed: TArray<string>;
    /// <summary>Anzahl der Gruppen mit OnCycle.</summary>
    function CycleCount: Integer;
  end;

  TUnitSplitter = class
  public const
    /// <summary>Ab so vielen Deklarationen, die ins interface müssen, schlägt der Bericht eine Internals-Unit
    /// vor.</summary>
    cInternalsThreshold = 10;
    /// <summary>Gewicht einer Vererbungskante zusätzlich zum Vorkommen des Namens.</summary>
    cInheritanceWeight = 3;
    /// <summary>Ein Typ im interface mit mehr als max(cMinLargeInterfaceLines, Grenze div
    /// cLargeInterfaceDivisor) Zeilen kommt nie nach Internals: Er ist die Schnittstelle der Unit.</summary>
    cMinLargeInterfaceLines = 20;
    cLargeInterfaceDivisor = 10;
    /// <summary>Ein Knoten, den so viele andere Gruppen verwenden, steht in WidelyUsed.</summary>
    cWidelyUsedGroups = 3;
  public
    /// <summary>Vorschlag für die Unit AUnitName aus ATree; AMaxLines ist die Zielgröße je Unit.</summary>
    class function Propose(ATree: TSyntaxTree; const AUnitName: string; AMaxLines: Integer): TUnitSplitProposal;
      static;
    /// <summary>Zuordnung AGroups für die Unit AUnitName aus ATree durchrechnen: uses, Sichtbarkeit, Zyklen im
    /// interface (markiert, nicht verschmolzen). Knoten ohne Gruppe kommen in die Gruppe mit dem Namen der Unit
    /// (sonst die erste); unbekannte Namen zählen nicht. Ohne Gruppen eine Gruppe mit allen Knoten.</summary>
    class function Evaluate(ATree: TSyntaxTree; const AUnitName: string; AMaxLines: Integer;
      const AGroups: TArray<TUnitSplitPlanGroup>): TUnitSplitProposal; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  System.Generics.Collections,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.DeclarationParts,
  Atlas.Common.Architecture.Internals.Louvain,
  Atlas.Text.Names;

type
  TSplitNode = record
    Name: string;
    Lines: Integer;
    InInterface: Boolean;
    IsType: Boolean;
    Members: TArray<string>;
    UnitVisible: TArray<string>;
  end;

  TSplitEdge = record
    Source: Integer;
    Target: Integer;
    Weight: Double;
    /// <summary>Mindestens ein Vorkommen in einer Deklaration.</summary>
    Declaration: Boolean;
  end;

  /// <summary>Ein Lauf von Propose oder Evaluate.</summary>
  TSplitRun = class
  private const
    cResolutions: array[0..3] of Double = (1.0, 1.5, 2.0, 3.0);
  private
    FTree: TSyntaxTree;
    FParts: TArray<TDeclarationPart>;
    FPartNode: TArray<Integer>;
    FNodes: TArray<TSplitNode>;
    FNames: TDictionary<string, Integer>;
    FEdges: TDictionary<Int64, TSplitEdge>;
    FEdgeList: TArray<TSplitEdge>;
    FShared: TArray<Boolean>;
    FGroup: TArray<Integer>;
    FMaxLines: Integer;
    FMerged: Integer;
    FMemberUses: TArray<string>;
    /// <summary>Gruppen (Nutzer, Besitzer) des ersten Zugriffs auf private/protected Mitglieder; leer ohne.
    /// </summary>
    FMemberPair: TArray<Integer>;
    /// <summary>Je Knoten: steht nach dem Schnitt im interface (RefreshExported).</summary>
    FExported: TArray<Boolean>;
    /// <summary>Knoten des Besitzers AOwner aus AOwners; legt ihn beim ersten Mal an.</summary>
    function OwnerNode(AOwners: TDictionary<string, Integer>; const AOwner: string): Integer;
    procedure BuildNodes;
    procedure AddEdge(ASource, ATarget: Integer; AWeight: Double; ADeclaration: Boolean);
    procedure ScanTokens;
    procedure AddInheritance;
    procedure FindShared;
    function GroupLines(AGroup: Integer): Integer;
    function IsSharedGroup(AGroup: Integer): Boolean;
    function GroupCount: Integer;
    procedure RunLouvain(AResolution: Double);
    function Connection(AFrom, ATo: Integer): Double;
    procedure MergeSmallGroups;
    procedure Renumber;
    procedure Group;
    procedure RefreshExported;
    function Exported(ANode: Integer): Boolean;
    function InterfaceEdge(const AEdge: TSplitEdge): Boolean;
    procedure MergeInterfaceCycles;
    function CheckMember(APart: Integer; const AName: string): Boolean;
    procedure ScanMemberUses;
    /// <summary>Gruppen zusammenlegen, die auf private oder protected Mitglieder der anderen zugreifen (sonst
    /// übersetzen die neuen Units nicht).</summary>
    procedure MergeMemberUses;
    function Keeper: Integer;
    function LargestOther(AGroup: Integer): Integer;
    function GroupName(const AUnitName: string; AGroup, AKeeper: Integer): string;
    function BuildGroup(AGroup: Integer): TUnitSplitGroup;
    procedure AddUses(var AGroups: TArray<TUnitSplitGroup>; const AOrder: TArray<Integer>);
    function BackEdges: Integer;
    function HasEdge(AFrom, ATo: Integer): Boolean;
    function GroupOrder: TArray<Integer>;
    procedure CollectEdges;
    function Prepare(const AUnitName: string; out AProposal: TUnitSplitProposal): Boolean;
    procedure AssignPlan(const AUnitName: string; const AGroups: TArray<TUnitSplitPlanGroup>; out AKeeper: Integer);
    function CycleGroups(ACount: Integer): TArray<Boolean>;
    function WidelyUsed(AGroupCount: Integer): TArray<string>;
  public
    constructor Create(ATree: TSyntaxTree; AMaxLines: Integer);
    destructor Destroy; override;
    function Proposal(const AUnitName: string): TUnitSplitProposal;
    function Evaluation(const AUnitName: string; const AGroups: TArray<TUnitSplitPlanGroup>): TUnitSplitProposal;
  end;

function EdgeKey(ASource, ATarget: Integer): Int64;
begin
  Result := Int64(ASource) shl 32 or Int64(ATarget);
end;

function InNames(const AList: TArray<string>; const AName: string): Boolean;
var
  mItem: string;
begin
  for mItem in AList do
  begin
    if SameText(mItem, AName) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

{ TSplitRun }

constructor TSplitRun.Create(ATree: TSyntaxTree; AMaxLines: Integer);
begin
  inherited Create;
  FTree := ATree;
  FMaxLines := AMaxLines;
  FNames := TDictionary<string, Integer>.Create;
  FEdges := TDictionary<Int64, TSplitEdge>.Create;
end;

destructor TSplitRun.Destroy;
begin
  FEdges.Free;
  FNames.Free;
  inherited Destroy;
end;

function TSplitRun.OwnerNode(AOwners: TDictionary<string, Integer>; const AOwner: string): Integer;
begin
  if not AOwners.TryGetValue(LowerCase(AOwner), Result) then
  begin
    Result := Length(FNodes);
    SetLength(FNodes, Result + 1);
    FNodes[Result] := Default(TSplitNode);
    FNodes[Result].Name := AOwner;
    AOwners.Add(LowerCase(AOwner), Result);
    FNames.AddOrSetValue(LowerCase(AOwner), Result);
  end;
end;

procedure TSplitRun.BuildNodes;
var
  mIndex, mNode: Integer;
  mName: string;
  mPart: TDeclarationPart;
  mOwners: TDictionary<string, Integer>;
begin
  SetLength(FPartNode, Length(FParts));
  // Eigene Liste der Besitzer: Ein gleichnamiger Aufzählungswert eines anderen Typs steht auch in FNames.
  mOwners := TDictionary<string, Integer>.Create;
  try
    for mIndex := 0 to High(FParts) do
    begin
      mPart := FParts[mIndex];
      mNode := OwnerNode(mOwners, mPart.Owner);
      FPartNode[mIndex] := mNode;
      Inc(FNodes[mNode].Lines, mPart.CodeLines);
      FNodes[mNode].InInterface := FNodes[mNode].InInterface or mPart.InInterface;
      if mPart.Kind = TDeclarationPartKind.TypeDecl then
      begin
        FNodes[mNode].IsType := True;
        FNodes[mNode].Members := FNodes[mNode].Members + mPart.Members;
        FNodes[mNode].UnitVisible := FNodes[mNode].UnitVisible + mPart.UnitVisibleMembers;
      end;
      for mName in mPart.Names do
      begin
        FNames.TryAdd(LowerCase(mName), mNode);
      end;
    end;
  finally
    mOwners.Free;
  end;
end;

procedure TSplitRun.AddEdge(ASource, ATarget: Integer; AWeight: Double; ADeclaration: Boolean);
var
  mEdge: TSplitEdge;
  mKey: Int64;
begin
  if ASource = ATarget then
  begin
    Exit;
  end;
  mKey := EdgeKey(ASource, ATarget);
  if not FEdges.TryGetValue(mKey, mEdge) then
  begin
    mEdge := Default(TSplitEdge);
    mEdge.Source := ASource;
    mEdge.Target := ATarget;
  end;
  mEdge.Weight := mEdge.Weight + AWeight;
  mEdge.Declaration := mEdge.Declaration or ADeclaration;
  FEdges.AddOrSetValue(mKey, mEdge);
end;

function TSplitRun.CheckMember(APart: Integer; const AName: string): Boolean;
var
  mNode, mGroup: Integer;
begin
  // Mitglied hinter einem Punkt: private/protected eines Typs einer anderen Gruppe, den kein Typ der eigenen
  // Gruppe gleich benennt (dann gehört der Name wahrscheinlich zum eigenen Typ).
  Result := False;
  mGroup := FGroup[FPartNode[APart]];
  for mNode := 0 to High(FNodes) do
  begin
    if (FGroup[mNode] = mGroup) and InNames(FNodes[mNode].Members, AName) then
    begin
      Exit(False);
    end;
  end;
  for mNode := 0 to High(FNodes) do
  begin
    if (FGroup[mNode] <> mGroup) and InNames(FNodes[mNode].UnitVisible, AName) then
    begin
      if Length(FMemberPair) = 0 then
      begin
        SetLength(FMemberPair, 2);
        FMemberPair[0] := mGroup;
        FMemberPair[1] := FGroup[mNode];
      end;
      if not InNames(FMemberUses, FNodes[mNode].Name + '.' + AName) then
      begin
        FMemberUses := FMemberUses + [FNodes[mNode].Name + '.' + AName];
        Result := True;
      end;
    end;
  end;
end;

procedure TSplitRun.ScanTokens;
var
  mTokens: TArray<TPascalToken>;
  mIndex, mPart, mTarget: Integer;
  mAfterDot: Boolean;
begin
  mTokens := FTree.Tokens;
  mAfterDot := False;
  for mIndex := 0 to High(mTokens) do
  begin
    case mTokens[mIndex].Kind of
      TPascalTokenKind.Comment, TPascalTokenKind.Directive:
        Continue;
      TPascalTokenKind.Identifier:
        if not mAfterDot and FNames.TryGetValue(LowerCase(TTextNames.WithoutAmpersand(mTokens[mIndex].Text)),
          mTarget) then
        begin
          mPart := TDeclarationParts.PartAt(FParts, mTokens[mIndex].Offset);
          if mPart >= 0 then
          begin
            AddEdge(FPartNode[mPart], mTarget, 1,
              not FParts[mPart].IsBody or (mTokens[mIndex].Offset < FParts[mPart].HeaderEndOffset));
          end;
        end;
    end;
    mAfterDot := mTokens[mIndex].IsSymbol('.');
  end;
end;

procedure TSplitRun.ScanMemberUses;
var
  mTokens: TArray<TPascalToken>;
  mIndex, mPart: Integer;
  mAfterDot: Boolean;
begin
  mTokens := FTree.Tokens;
  mAfterDot := False;
  for mIndex := 0 to High(mTokens) do
  begin
    if mTokens[mIndex].Kind in [TPascalTokenKind.Comment, TPascalTokenKind.Directive] then
    begin
      Continue;
    end;
    if mAfterDot and (mTokens[mIndex].Kind = TPascalTokenKind.Identifier) then
    begin
      mPart := TDeclarationParts.PartAt(FParts, mTokens[mIndex].Offset);
      if (mPart >= 0) and FParts[mPart].IsBody then
      begin
        CheckMember(mPart, TTextNames.WithoutAmpersand(mTokens[mIndex].Text));
      end;
    end;
    mAfterDot := mTokens[mIndex].IsSymbol('.');
  end;
end;

procedure TSplitRun.AddInheritance;
var
  mIndex, mTarget: Integer;
  mAncestor: string;
begin
  for mIndex := 0 to High(FParts) do
  begin
    for mAncestor in FParts[mIndex].Ancestors do
    begin
      if FNames.TryGetValue(LowerCase(mAncestor), mTarget) then
      begin
        AddEdge(FPartNode[mIndex], mTarget, TUnitSplitter.cInheritanceWeight, True);
      end;
    end;
  end;
end;

procedure TSplitRun.FindShared;
var
  mUsers: TArray<Integer>;
  mEdge: TSplitEdge;
  mNode, mLimit, mLarge: Integer;
begin
  // Gemeinsam genutzt: von mindestens 40 % der übrigen Knoten verwendet (mindestens 3), erst ab 6 Knoten. Ein
  // großer Typ im interface ist die Schnittstelle der Unit, kein Hilfsbaustein: Er bleibt draußen (#2154).
  SetLength(FShared, Length(FNodes));
  if Length(FNodes) < 6 then
  begin
    Exit;
  end;
  SetLength(mUsers, Length(FNodes));
  for mEdge in FEdgeList do
  begin
    Inc(mUsers[mEdge.Target]);
  end;
  mLimit := Max(3, Ceil(0.4 * (Length(FNodes) - 1)));
  mLarge := Max(TUnitSplitter.cMinLargeInterfaceLines, FMaxLines div TUnitSplitter.cLargeInterfaceDivisor);
  for mNode := 0 to High(FNodes) do
  begin
    FShared[mNode] := (mUsers[mNode] >= mLimit) and not (FNodes[mNode].InInterface and
      (FNodes[mNode].Lines > mLarge));
  end;
end;

function TSplitRun.GroupLines(AGroup: Integer): Integer;
var
  mNode: Integer;
begin
  Result := 0;
  for mNode := 0 to High(FNodes) do
  begin
    if FGroup[mNode] = AGroup then
    begin
      Inc(Result, FNodes[mNode].Lines);
    end;
  end;
end;

function TSplitRun.GroupCount: Integer;
var
  mNode: Integer;
begin
  Result := 0;
  for mNode := 0 to High(FNodes) do
  begin
    Result := Max(Result, FGroup[mNode] + 1);
  end;
end;

procedure TSplitRun.RunLouvain(AResolution: Double);
var
  mEdges: TArray<TLouvainEdge>;
  mEdge: TSplitEdge;
  mCount, mNode, mSharedGroup: Integer;
begin
  SetLength(mEdges, Length(FEdgeList));
  mCount := 0;
  for mEdge in FEdgeList do
  begin
    if not FShared[mEdge.Source] and not FShared[mEdge.Target] then
    begin
      mEdges[mCount].A := mEdge.Source;
      mEdges[mCount].B := mEdge.Target;
      mEdges[mCount].Weight := mEdge.Weight;
      Inc(mCount);
    end;
  end;
  SetLength(mEdges, mCount);
  FGroup := TLouvain.Communities(Length(FNodes), mEdges, AResolution);
  mSharedGroup := -1;
  for mNode := 0 to High(FNodes) do
  begin
    if FShared[mNode] then
    begin
      if mSharedGroup < 0 then
      begin
        mSharedGroup := FGroup[mNode];
      end;
      FGroup[mNode] := mSharedGroup;
    end;
  end;
end;

function TSplitRun.Connection(AFrom, ATo: Integer): Double;
var
  mEdge: TSplitEdge;
begin
  Result := 0;
  for mEdge in FEdgeList do
  begin
    if ((FGroup[mEdge.Source] = AFrom) and (FGroup[mEdge.Target] = ATo)) or
      ((FGroup[mEdge.Source] = ATo) and (FGroup[mEdge.Target] = AFrom)) then
    begin
      Result := Result + mEdge.Weight;
    end;
  end;
end;

function TSplitRun.IsSharedGroup(AGroup: Integer): Boolean;
var
  mNode: Integer;
begin
  for mNode := 0 to High(FNodes) do
  begin
    if (FGroup[mNode] = AGroup) and FShared[mNode] then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TSplitRun.Keeper: Integer;
var
  mGroup, mLines, mBest: Integer;
begin
  // Größte Gruppe ohne gemeinsam genutzte Knoten; bei Gleichstand die kleinere Nummer.
  Result := 0;
  mBest := -1;
  for mGroup := 0 to GroupCount - 1 do
  begin
    mLines := GroupLines(mGroup);
    if (mLines > mBest) and not IsSharedGroup(mGroup) then
    begin
      mBest := mLines;
      Result := mGroup;
    end;
  end;
end;

procedure TSplitRun.Renumber;
var
  mMap: TDictionary<Integer, Integer>;
  mNode, mNumber: Integer;
begin
  // Fortlaufend in der Reihenfolge des ersten Knotens.
  mMap := TDictionary<Integer, Integer>.Create;
  try
    for mNode := 0 to High(FNodes) do
    begin
      if not mMap.TryGetValue(FGroup[mNode], mNumber) then
      begin
        mNumber := mMap.Count;
        mMap.Add(FGroup[mNode], mNumber);
      end;
      FGroup[mNode] := mNumber;
    end;
  finally
    mMap.Free;
  end;
end;

/// <summary>Alle Knoten der Gruppe AFrom in die Gruppe ATo.</summary>
procedure MoveGroup(var AGroups: TArray<Integer>; AFrom, ATo: Integer);
var
  mNode: Integer;
begin
  for mNode := 0 to High(AGroups) do
  begin
    if AGroups[mNode] = AFrom then
    begin
      AGroups[mNode] := ATo;
    end;
  end;
end;

function TSplitRun.LargestOther(AGroup: Integer): Integer;
var
  mGroup: Integer;
begin
  Result := -1;
  for mGroup := 0 to GroupCount - 1 do
  begin
    if (mGroup <> AGroup) and not IsSharedGroup(mGroup) and
      ((Result < 0) or (GroupLines(mGroup) > GroupLines(Result))) then
    begin
      Result := mGroup;
    end;
  end;
end;

procedure TSplitRun.MergeSmallGroups;
var
  mMinLines, mGroup, mSmall, mTarget, mOther: Integer;
  mWeight, mBest: Double;
begin
  // Kleinste Gruppe unter der Mindestgröße zuerst, in die am stärksten verbundene (sonst in die größte).
  mMinLines := Max(20, FMaxLines div 20);
  while GroupCount > 1 do
  begin
    mSmall := -1;
    for mGroup := 0 to GroupCount - 1 do
    begin
      if not IsSharedGroup(mGroup) and (GroupLines(mGroup) < mMinLines) and
        ((mSmall < 0) or (GroupLines(mGroup) < GroupLines(mSmall))) then
      begin
        mSmall := mGroup;
      end;
    end;
    if mSmall < 0 then
    begin
      Break;
    end;
    mTarget := -1;
    mBest := 0;
    for mOther := 0 to GroupCount - 1 do
    begin
      mWeight := Connection(mSmall, mOther);
      if (mOther <> mSmall) and not IsSharedGroup(mOther) and (mWeight > mBest) then
      begin
        mBest := mWeight;
        mTarget := mOther;
      end;
    end;
    if mTarget < 0 then
    begin
      mTarget := LargestOther(mSmall);
    end;
    if mTarget < 0 then
    begin
      Break;
    end;
    MoveGroup(FGroup, mSmall, mTarget);
    Renumber;
  end;
end;

procedure TSplitRun.RefreshExported;
var
  mEdge: TSplitEdge;
  mNode: Integer;
  mChanged: Boolean;
begin
  // Im interface steht, was schon dort steht oder eine andere Gruppe verwendet; dazu, was eine solche Deklaration
  // in ihrer eigenen Gruppe nennt (Typ eines Parameters im Kopf einer Routine, die ins interface kommt).
  SetLength(FExported, Length(FNodes));
  for mNode := 0 to High(FNodes) do
  begin
    FExported[mNode] := FNodes[mNode].InInterface;
  end;
  for mEdge in FEdgeList do
  begin
    if FGroup[mEdge.Source] <> FGroup[mEdge.Target] then
    begin
      FExported[mEdge.Target] := True;
    end;
  end;
  repeat
    mChanged := False;
    for mEdge in FEdgeList do
    begin
      if mEdge.Declaration and FExported[mEdge.Source] and not FExported[mEdge.Target] and
        (FGroup[mEdge.Source] = FGroup[mEdge.Target]) then
      begin
        FExported[mEdge.Target] := True;
        mChanged := True;
      end;
    end;
  until not mChanged;
end;

function TSplitRun.Exported(ANode: Integer): Boolean;
begin
  Result := FExported[ANode];
end;

function TSplitRun.InterfaceEdge(const AEdge: TSplitEdge): Boolean;
begin
  Result := AEdge.Declaration and (FGroup[AEdge.Source] <> FGroup[AEdge.Target]) and Exported(AEdge.Source);
end;

procedure TSplitRun.MergeMemberUses;
var
  mChanged: Boolean;
begin
  repeat
    FMemberUses := nil;
    FMemberPair := nil;
    ScanMemberUses;
    mChanged := Length(FMemberPair) = 2;
    if mChanged then
    begin
      MoveGroup(FGroup, Max(FMemberPair[0], FMemberPair[1]), Min(FMemberPair[0], FMemberPair[1]));
      Renumber;
      MergeInterfaceCycles;
    end;
  until not mChanged;
  FMemberUses := nil;
  FMemberPair := nil;
end;

procedure TSplitRun.MergeInterfaceCycles;
var
  mReach: TArray<TArray<Boolean>>;
  mCount, mA, mB, mVia, mBefore: Integer;
  mEdge: TSplitEdge;
  mChanged: Boolean;
begin
  repeat
    RefreshExported;
    mCount := GroupCount;
    SetLength(mReach, 0);
    SetLength(mReach, mCount, mCount);
    for mEdge in FEdgeList do
    begin
      if InterfaceEdge(mEdge) then
      begin
        mReach[FGroup[mEdge.Source]][FGroup[mEdge.Target]] := True;
      end;
    end;
    for mVia := 0 to mCount - 1 do
    begin
      for mA := 0 to mCount - 1 do
      begin
        for mB := 0 to mCount - 1 do
        begin
          mReach[mA][mB] := mReach[mA][mB] or (mReach[mA][mVia] and mReach[mVia][mB]);
        end;
      end;
    end;
    mChanged := False;
    for mA := 0 to mCount - 1 do
    begin
      for mB := mCount - 1 downto mA + 1 do
      begin
        if mReach[mA][mB] and mReach[mB][mA] then
        begin
          MoveGroup(FGroup, mB, mA);
          mChanged := True;
        end;
      end;
    end;
    if mChanged then
    begin
      mBefore := mCount;
      Renumber;
      Inc(FMerged, mBefore - GroupCount);
    end;
  until not mChanged;
end;

procedure TSplitRun.Group;
var
  mResolution: Double;
  mGroup: Integer;
  mFits: Boolean;
begin
  for mResolution in cResolutions do
  begin
    FMerged := 0;
    RunLouvain(mResolution);
    Renumber;
    MergeSmallGroups;
    MergeInterfaceCycles;
    MergeMemberUses;
    mFits := True;
    for mGroup := 0 to GroupCount - 1 do
    begin
      mFits := mFits and (GroupLines(mGroup) <= FMaxLines);
    end;
    if mFits then
    begin
      Break;
    end;
  end;
end;

/// <summary>Name einer neuen Unit nach ihrem größten Teil: ohne Typpräfix (TFoo → Foo) und ohne Präfix c der
/// Konstanten; die Texttabelle cTexts heißt Texts.</summary>
function PartName(const AName: string): string;
begin
  Result := TTextNames.WithoutTypePrefix(AName);
  if (Length(Result) > 1) and (Result[1] = 'c') and CharInSet(Result[2], ['A'..'Z']) then
  begin
    Result := Copy(Result, 2, MaxInt);
  end;
end;

function TSplitRun.GroupName(const AUnitName: string; AGroup, AKeeper: Integer): string;
var
  mNode, mMain: Integer;
begin
  if AGroup = AKeeper then
  begin
    Exit(AUnitName);
  end;
  if IsSharedGroup(AGroup) then
  begin
    Exit(AUnitName + '.Internals');
  end;
  mMain := -1;
  for mNode := 0 to High(FNodes) do
  begin
    if (FGroup[mNode] = AGroup) and ((mMain < 0) or (FNodes[mNode].Lines > FNodes[mMain].Lines)) then
    begin
      mMain := mNode;
    end;
  end;
  Result := AUnitName + '.' + PartName(FNodes[mMain].Name);
end;

function TSplitRun.BuildGroup(AGroup: Integer): TUnitSplitGroup;
var
  mNode: Integer;
begin
  Result := Default(TUnitSplitGroup);
  Result.Shared := IsSharedGroup(AGroup);
  for mNode := 0 to High(FNodes) do
  begin
    if FGroup[mNode] = AGroup then
    begin
      Result.Members := Result.Members + [FNodes[mNode].Name];
      Inc(Result.Lines, FNodes[mNode].Lines);
      if not FNodes[mNode].InInterface and Exported(mNode) then
      begin
        Result.ToInterface := Result.ToInterface + [FNodes[mNode].Name];
      end;
    end;
  end;
end;

procedure TSplitRun.AddUses(var AGroups: TArray<TUnitSplitGroup>; const AOrder: TArray<Integer>);
var
  mFrom, mTo, mNode: Integer;
  mUse: TUnitSplitUse;
  mEdge: TSplitEdge;
  mUsed: TArray<Boolean>;
begin
  for mFrom := 0 to High(AOrder) do
  begin
    for mTo := 0 to High(AOrder) do
    begin
      if mFrom = mTo then
      begin
        Continue;
      end;
      mUse := Default(TUnitSplitUse);
      mUse.Target := mTo;
      mUsed := nil;
      SetLength(mUsed, Length(FNodes));
      for mEdge in FEdgeList do
      begin
        if (FGroup[mEdge.Source] = AOrder[mFrom]) and (FGroup[mEdge.Target] = AOrder[mTo]) then
        begin
          mUsed[mEdge.Target] := True;
          mUse.InInterface := mUse.InInterface or InterfaceEdge(mEdge);
        end;
      end;
      for mNode := 0 to High(FNodes) do
      begin
        if mUsed[mNode] then
        begin
          mUse.Names := mUse.Names + [FNodes[mNode].Name];
        end;
      end;
      if Length(mUse.Names) > 0 then
      begin
        AGroups[mFrom].Uses_ := AGroups[mFrom].Uses_ + [mUse];
      end;
    end;
  end;
end;

function TSplitRun.BackEdges: Integer;
var
  mA, mB: Integer;
begin
  Result := 0;
  for mA := 0 to GroupCount - 1 do
  begin
    for mB := mA + 1 to GroupCount - 1 do
    begin
      if HasEdge(mA, mB) and HasEdge(mB, mA) then
      begin
        Inc(Result);
      end;
    end;
  end;
end;

function TSplitRun.HasEdge(AFrom, ATo: Integer): Boolean;
var
  mEdge: TSplitEdge;
begin
  for mEdge in FEdgeList do
  begin
    if (FGroup[mEdge.Source] = AFrom) and (FGroup[mEdge.Target] = ATo) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TSplitRun.GroupOrder: TArray<Integer>;
var
  mKeeper, mGroup, mIndex: Integer;
  mOthers: TArray<Integer>;
  mShared: Integer;
  mSwap: Integer;
begin
  // Die bleibende Gruppe zuerst, dann nach Zeilen absteigend (bei Gleichstand nach Nummer), Internals zuletzt.
  mKeeper := Keeper;
  mShared := -1;
  mOthers := nil;
  for mGroup := 0 to GroupCount - 1 do
  begin
    if mGroup = mKeeper then
    begin
      Continue;
    end;
    if IsSharedGroup(mGroup) then
    begin
      mShared := mGroup;
    end
    else
    begin
      mOthers := mOthers + [mGroup];
    end;
  end;
  for mGroup := 1 to High(mOthers) do
  begin
    mIndex := mGroup;
    while (mIndex > 0) and (GroupLines(mOthers[mIndex]) > GroupLines(mOthers[mIndex - 1])) do
    begin
      mSwap := mOthers[mIndex];
      mOthers[mIndex] := mOthers[mIndex - 1];
      mOthers[mIndex - 1] := mSwap;
      Dec(mIndex);
    end;
  end;
  Result := [mKeeper] + mOthers;
  if mShared >= 0 then
  begin
    Result := Result + [mShared];
  end;
end;

procedure TSplitRun.CollectEdges;
var
  mKeys: TArray<Int64>;
  mIndex: Integer;
begin
  // Nach Schlüssel sortiert: Die Reihenfolge des Wörterbuchs ist nicht festgelegt, Louvain aber
  // reihenfolgeabhängig.
  mKeys := FEdges.Keys.ToArray;
  TArray.Sort<Int64>(mKeys);
  SetLength(FEdgeList, Length(mKeys));
  for mIndex := 0 to High(mKeys) do
  begin
    FEdgeList[mIndex] := FEdges[mKeys[mIndex]];
  end;
end;

function TSplitRun.Prepare(const AUnitName: string; out AProposal: TUnitSplitProposal): Boolean;
var
  mNode: Integer;
begin
  AProposal := Default(TUnitSplitProposal);
  AProposal.UnitName := AUnitName;
  AProposal.MaxLines := FMaxLines;
  if (FTree <> nil) and (FTree.Root <> nil) then
  begin
    AProposal.TotalLines := FTree.UnitCodeLines;
  end;
  FParts := TDeclarationParts.Collect(FTree);
  BuildNodes;
  AProposal.NodeCount := Length(FNodes);
  SetLength(AProposal.Nodes, Length(FNodes));
  for mNode := 0 to High(FNodes) do
  begin
    AProposal.Nodes[mNode].Name := FNodes[mNode].Name;
    AProposal.Nodes[mNode].Lines := FNodes[mNode].Lines;
    AProposal.Nodes[mNode].InInterface := FNodes[mNode].InInterface;
    AProposal.Nodes[mNode].IsType := FNodes[mNode].IsType;
  end;
  Result := Length(FNodes) > 0;
  if Result then
  begin
    ScanTokens;
    AddInheritance;
    CollectEdges;
  end;
end;

function TSplitRun.WidelyUsed(AGroupCount: Integer): TArray<string>;
var
  mNode, mCount, mGroup: Integer;
  mUsers: TArray<Boolean>;
  mEdge: TSplitEdge;
begin
  Result := nil;
  for mNode := 0 to High(FNodes) do
  begin
    mUsers := nil;
    SetLength(mUsers, AGroupCount);
    for mEdge in FEdgeList do
    begin
      if (mEdge.Target = mNode) and (FGroup[mEdge.Source] <> FGroup[mNode]) then
      begin
        mUsers[FGroup[mEdge.Source]] := True;
      end;
    end;
    mCount := 0;
    for mGroup := 0 to High(mUsers) do
    begin
      if mUsers[mGroup] then
      begin
        Inc(mCount);
      end;
    end;
    if mCount >= TUnitSplitter.cWidelyUsedGroups then
    begin
      Result := Result + [FNodes[mNode].Name];
    end;
  end;
end;

function TSplitRun.Proposal(const AUnitName: string): TUnitSplitProposal;
var
  mOrder: TArray<Integer>;
  mIndex, mKeeper: Integer;
begin
  if not Prepare(AUnitName, Result) then
  begin
    Exit;
  end;
  FindShared;
  Group;
  RefreshExported;
  ScanMemberUses;
  mOrder := GroupOrder;
  mKeeper := Keeper;
  SetLength(Result.Groups, Length(mOrder));
  for mIndex := 0 to High(mOrder) do
  begin
    Result.Groups[mIndex] := BuildGroup(mOrder[mIndex]);
    Result.Groups[mIndex].Keeps := mOrder[mIndex] = mKeeper;
    Result.Groups[mIndex].UnitName := GroupName(AUnitName, mOrder[mIndex], mKeeper);
  end;
  AddUses(Result.Groups, mOrder);
  Result.MergedForCycles := FMerged;
  Result.BackEdges := BackEdges;
  Result.MemberVisibility := FMemberUses;
  Result.WidelyUsed := WidelyUsed(GroupCount);
end;

procedure TSplitRun.AssignPlan(const AUnitName: string; const AGroups: TArray<TUnitSplitPlanGroup>;
  out AKeeper: Integer);
var
  mGroup, mNode: Integer;
  mName: string;
begin
  AKeeper := 0;
  for mGroup := 0 to High(AGroups) do
  begin
    if SameText(AGroups[mGroup].UnitName, AUnitName) then
    begin
      AKeeper := mGroup;
      Break;
    end;
  end;
  SetLength(FShared, Length(FNodes));
  SetLength(FGroup, Length(FNodes));
  for mNode := 0 to High(FGroup) do
  begin
    FGroup[mNode] := AKeeper;
  end;
  for mGroup := 0 to High(AGroups) do
  begin
    for mName in AGroups[mGroup].Members do
    begin
      if FNames.TryGetValue(LowerCase(mName), mNode) and SameText(FNodes[mNode].Name, mName) then
      begin
        FGroup[mNode] := mGroup;
      end;
    end;
  end;
end;

function TSplitRun.CycleGroups(ACount: Integer): TArray<Boolean>;
var
  mReach: TArray<TArray<Boolean>>;
  mA, mB, mVia: Integer;
  mEdge: TSplitEdge;
begin
  SetLength(mReach, ACount, ACount);
  for mEdge in FEdgeList do
  begin
    if InterfaceEdge(mEdge) then
    begin
      mReach[FGroup[mEdge.Source]][FGroup[mEdge.Target]] := True;
    end;
  end;
  for mVia := 0 to ACount - 1 do
  begin
    for mA := 0 to ACount - 1 do
    begin
      for mB := 0 to ACount - 1 do
      begin
        mReach[mA][mB] := mReach[mA][mB] or (mReach[mA][mVia] and mReach[mVia][mB]);
      end;
    end;
  end;
  SetLength(Result, ACount);
  for mA := 0 to ACount - 1 do
  begin
    Result[mA] := mReach[mA][mA];
  end;
end;

function TSplitRun.Evaluation(const AUnitName: string; const AGroups: TArray<TUnitSplitPlanGroup>):
  TUnitSplitProposal;
var
  mGroups: TArray<TUnitSplitPlanGroup>;
  mOrder: TArray<Integer>;
  mCycles: TArray<Boolean>;
  mIndex, mKeeper: Integer;
begin
  if not Prepare(AUnitName, Result) then
  begin
    Exit;
  end;
  mGroups := AGroups;
  if Length(mGroups) = 0 then
  begin
    SetLength(mGroups, 1);
    mGroups[0].UnitName := AUnitName;
  end;
  AssignPlan(AUnitName, mGroups, mKeeper);
  RefreshExported;
  ScanMemberUses;
  SetLength(mOrder, Length(mGroups));
  SetLength(Result.Groups, Length(mGroups));
  mCycles := CycleGroups(Length(mGroups));
  for mIndex := 0 to High(mGroups) do
  begin
    mOrder[mIndex] := mIndex;
    Result.Groups[mIndex] := BuildGroup(mIndex);
    Result.Groups[mIndex].UnitName := mGroups[mIndex].UnitName;
    Result.Groups[mIndex].Keeps := mIndex = mKeeper;
    Result.Groups[mIndex].Shared := EndsText('.Internals', mGroups[mIndex].UnitName);
    Result.Groups[mIndex].OnCycle := mCycles[mIndex];
  end;
  AddUses(Result.Groups, mOrder);
  Result.BackEdges := BackEdges;
  Result.MemberVisibility := FMemberUses;
  Result.WidelyUsed := WidelyUsed(Length(mGroups));
end;

{ TUnitSplitter }

{ TUnitSplitProposal }

function TUnitSplitProposal.CycleCount: Integer;
var
  mGroup: TUnitSplitGroup;
begin
  Result := 0;
  for mGroup in Groups do
  begin
    if mGroup.OnCycle then
    begin
      Inc(Result);
    end;
  end;
end;

class function TUnitSplitter.Evaluate(ATree: TSyntaxTree; const AUnitName: string; AMaxLines: Integer;
  const AGroups: TArray<TUnitSplitPlanGroup>): TUnitSplitProposal;
var
  mRun: TSplitRun;
begin
  mRun := TSplitRun.Create(ATree, Max(1, AMaxLines));
  try
    Result := mRun.Evaluation(AUnitName, AGroups);
  finally
    mRun.Free;
  end;
end;

class function TUnitSplitter.Propose(ATree: TSyntaxTree; const AUnitName: string;
  AMaxLines: Integer): TUnitSplitProposal;
var
  mRun: TSplitRun;
begin
  mRun := TSplitRun.Create(ATree, Max(1, AMaxLines));
  try
    Result := mRun.Proposal(AUnitName);
  finally
    mRun.Free;
  end;
end;

end.
