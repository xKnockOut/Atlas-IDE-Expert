unit Atlas.Common.Architecture.UnitSplit.Tests;

// Tests von „Unit aufteilen“ (#2154): getrennte Gruppen, Vererbungskette mit uses im interface, gemeinsame
// Hilfsroutine in ….Internals, Zyklus im interface verschmilzt, Rumpfkanten in beide Richtungen bleiben,
// Deklarationen ins interface, private Mitglieder, Namen der Gruppen.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Architecture.UnitSplit;

type
  [TestFixture]
  TUnitSplitTests = class
  private
    FProposal: TUnitSplitProposal;
    procedure Propose(const AText: string; AMaxLines: Integer);
    function GroupOf(const AMember: string): Integer;
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SeparatesUnconnectedClusters;
    [Test]
    procedure LargestGroupKeepsUnitName;
    [Test]
    procedure OtherGroupsAreNamedAfterMainMember;
    [Test]
    procedure InheritanceAcrossGroupsNeedsInterfaceUses;
    [Test]
    procedure SharedHelperGoesToInternals;
    [Test]
    procedure LargeInterfaceTypeStaysOutOfInternals;
    [Test]
    procedure ConstantPrefixIsDroppedFromName;
    [Test]
    procedure InterfaceCycleMergesGroups;
    [Test]
    procedure BodyCycleKeepsGroupsAndCountsBackEdge;
    [Test]
    procedure ImplementationOnlyRoutineUsedElsewhereMustMoveToInterface;
    [Test]
    procedure PrivateMemberUsedByOtherGroupKeepsGroupsTogether;
    [Test]
    procedure SmallUnitStaysOneGroup;
    [Test]
    procedure EmptyTreeGivesNoGroups;
    /// <summary>#4158: Größen zählen nur Codezeilen wie metric-unit-length; XML-Doku, Kommentare und Leerzeilen
    /// ändern weder die Gesamtgröße noch die Größe der Deklarationen.</summary>
    [Test]
    procedure SizesCountOnlyCode;
    /// <summary>Eine Routine mit dem Namen eines Aufzählungswerts ist ein eigenes Mitglied (#4623).</summary>
    [Test]
    procedure RoutineNamedLikeEnumValueIsOwnMember;
  end;

  /// <summary>Zuordnung des Benutzers durchrechnen (Fenster „Unit aufteilen …“, #2154 Stufe 2).</summary>
  [TestFixture]
  TUnitSplitEvaluateTests = class
  private
    FProposal: TUnitSplitProposal;
    procedure Evaluate(const AText: string; const AGroups: TArray<TUnitSplitPlanGroup>);
    function GroupOf(const AMember: string): Integer;
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure KeepsTheGivenAssignment;
    [Test]
    procedure UnassignedNodesGoToTheKeeper;
    [Test]
    procedure InterfaceCycleIsMarkedNotMerged;
    [Test]
    procedure EmptyGroupStaysInPlace;
    [Test]
    procedure WithoutGroupsAllNodesStayTogether;
    [Test]
    procedure ListsNodesWithLines;
    [Test]
    procedure PrivateMemberUsedByOtherGroupIsReported;
    [Test]
    procedure WidelyUsedNodeIsReported;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache;

/// <summary>Deklaration einer Klasse mit einer Methode Run und optionalen Zeilen davor (Felder).</summary>
function ClassDecl(const AName, AAncestor, AFields: string): string;
begin
  Result := '  ' + AName + ' = class';
  if AAncestor <> '' then
  begin
    Result := Result + '(' + AAncestor + ')';
  end;
  Result := Result + sLineBreak + AFields + '  public' + sLineBreak + '    procedure Run;' + sLineBreak +
    '  end;' + sLineBreak;
end;

/// <summary>ALines Füllzeilen für einen Rumpf mit der Variablen mCount.</summary>
function Filler(ALines: Integer): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 1 to ALines do
  begin
    Result := Result + '  Inc(mCount);' + sLineBreak;
  end;
end;

/// <summary>Rumpf von AOwner.Run mit ALines Füllzeilen und je einem Verweis auf jeden Namen in AUses.</summary>
function RunBody(const AOwner: string; const AUses: array of string; ALines: Integer): string;
var
  mName: string;
begin
  Result := 'procedure ' + AOwner + '.Run;' + sLineBreak + 'var' + sLineBreak + '  mCount: Integer;' +
    sLineBreak + 'begin' + sLineBreak + '  mCount := 0;' + sLineBreak;
  for mName in AUses do
  begin
    Result := Result + '  ' + mName + '.Create.Free;' + sLineBreak;
    Result := Result + '  ' + mName + '.ClassName;' + sLineBreak;
  end;
  Result := Result + Filler(ALines) + 'end;' + sLineBreak + sLineBreak;
end;

function UnitText(const AInterface, AImplementation: string): string;
begin
  Result := 'unit Probe;' + sLineBreak + sLineBreak + 'interface' + sLineBreak + sLineBreak + 'type' + sLineBreak +
    AInterface + sLineBreak + 'implementation' + sLineBreak + sLineBreak + AImplementation + 'end.' + sLineBreak;
end;

/// <summary>Zwei Paare ohne Verbindung: TAlpha/TBeta und TGamma/TDelta, je etwa 30 Zeilen.</summary>
function TwoClusters: string;
begin
  Result := UnitText(
    ClassDecl('TAlpha', '', '') + ClassDecl('TBeta', '', '') + ClassDecl('TGamma', '', '') +
    ClassDecl('TDelta', '', ''),
    RunBody('TAlpha', ['TBeta', 'TBeta'], 20) + RunBody('TBeta', ['TAlpha'], 22) +
    RunBody('TGamma', ['TDelta', 'TDelta'], 12) + RunBody('TDelta', ['TGamma'], 12));
end;

{ TUnitSplitTests }

procedure TUnitSplitTests.TearDown;
begin
  FProposal := Default(TUnitSplitProposal);
end;

procedure TUnitSplitTests.Propose(const AText: string; AMaxLines: Integer);
var
  mTree: TSyntaxTree;
begin
  mTree := TSyntaxTreeCache.Parse(AText);
  try
    FProposal := TUnitSplitter.Propose(mTree, 'Probe', AMaxLines);
  finally
    mTree.Free;
  end;
end;

function TUnitSplitTests.GroupOf(const AMember: string): Integer;
var
  mGroup: Integer;
  mName: string;
begin
  for mGroup := 0 to High(FProposal.Groups) do
  begin
    for mName in FProposal.Groups[mGroup].Members do
    begin
      if mName = AMember then
      begin
        Exit(mGroup);
      end;
    end;
  end;
  Result := -1;
end;

procedure TUnitSplitTests.SeparatesUnconnectedClusters;
begin
  Propose(TwoClusters, 60);
  Assert.AreEqual(2, Integer(Length(FProposal.Groups)));
  Assert.AreEqual(GroupOf('TAlpha'), GroupOf('TBeta'));
  Assert.AreEqual(GroupOf('TGamma'), GroupOf('TDelta'));
  Assert.AreNotEqual(GroupOf('TAlpha'), GroupOf('TGamma'));
  Assert.AreEqual(0, Integer(Length(FProposal.Groups[0].Uses_)), 'keine Kante zwischen den Gruppen');
end;

procedure TUnitSplitTests.LargestGroupKeepsUnitName;
begin
  Propose(TwoClusters, 60);
  Assert.IsTrue(FProposal.Groups[0].Keeps);
  Assert.AreEqual('Probe', FProposal.Groups[0].UnitName);
  Assert.AreEqual(0, GroupOf('TAlpha'), 'TAlpha/TBeta ist die größere Gruppe');
  Assert.IsTrue(FProposal.Groups[0].Lines > FProposal.Groups[1].Lines);
end;

procedure TUnitSplitTests.OtherGroupsAreNamedAfterMainMember;
begin
  Propose(TwoClusters, 60);
  Assert.IsFalse(FProposal.Groups[1].Keeps);
  // TGamma und TDelta sind gleich lang; Hauptmitglied ist das erste.
  Assert.AreEqual('Probe.Gamma', FProposal.Groups[1].UnitName);
end;

procedure TUnitSplitTests.InheritanceAcrossGroupsNeedsInterfaceUses;
var
  mLeaf, mBase: Integer;
  mUse: TUnitSplitUse;
  mFound: Boolean;
begin
  // TBase mit Helfer TBaseData, TLeaf(TBase) mit Helfer TLeafData: zwei Gruppen, die Kindgruppe braucht die
  // Basisgruppe im interface, umgekehrt gibt es keine Kante.
  Propose(UnitText(
    ClassDecl('TBase', '', '') + ClassDecl('TBaseData', '', '') + ClassDecl('TLeaf', 'TBase', '') +
    ClassDecl('TLeafData', '', ''),
    RunBody('TBase', ['TBaseData', 'TBaseData', 'TBaseData'], 25) + RunBody('TBaseData', ['TBase'], 20) +
    RunBody('TLeaf', ['TLeafData', 'TLeafData', 'TLeafData'], 25) + RunBody('TLeafData', ['TLeaf'], 20)), 70);
  mLeaf := GroupOf('TLeaf');
  mBase := GroupOf('TBase');
  Assert.AreNotEqual(mLeaf, mBase);
  mFound := False;
  for mUse in FProposal.Groups[mLeaf].Uses_ do
  begin
    if mUse.Target = mBase then
    begin
      mFound := True;
      Assert.IsTrue(mUse.InInterface, 'Vererbung braucht uses im interface');
      Assert.AreEqual('TBase', mUse.Names[0]);
    end;
  end;
  Assert.IsTrue(mFound);
  Assert.AreEqual(0, Integer(Length(FProposal.Groups[mBase].Uses_)));
end;

procedure TUnitSplitTests.SharedHelperGoesToInternals;
var
  mHelper: Integer;
begin
  // Text wird von allen sechs Klassen verwendet: eigene Gruppe Probe.Internals am Ende.
  Propose(UnitText(
    ClassDecl('TA1', '', '') + ClassDecl('TA2', '', '') + ClassDecl('TA3', '', '') + ClassDecl('TB1', '', '') +
    ClassDecl('TB2', '', '') + ClassDecl('TB3', '', '') + '  Text = class' + sLineBreak + '  end;' + sLineBreak,
    RunBody('TA1', ['TA2', 'TA3', 'Text'], 10) + RunBody('TA2', ['TA1', 'TA3', 'Text'], 10) +
    RunBody('TA3', ['TA1', 'TA2', 'Text'], 10) + RunBody('TB1', ['TB2', 'TB3', 'Text'], 10) +
    RunBody('TB2', ['TB1', 'TB3', 'Text'], 10) + RunBody('TB3', ['TB1', 'TB2', 'Text'], 10)), 70);
  mHelper := GroupOf('Text');
  Assert.AreEqual(Integer(High(FProposal.Groups)), mHelper);
  Assert.IsTrue(FProposal.Groups[mHelper].Shared);
  Assert.AreEqual('Probe.Internals', FProposal.Groups[mHelper].UnitName);
  Assert.AreEqual(1, Integer(Length(FProposal.Groups[mHelper].Members)));
  Assert.AreNotEqual(GroupOf('TA1'), GroupOf('TB1'));
end;

procedure TUnitSplitTests.LargeInterfaceTypeStaysOutOfInternals;
var
  mFields: string;
  mIndex: Integer;
begin
  // Wie SharedHelperGoesToInternals, nur ist Text ein großer Typ im interface (40 Felder): Er ist die
  // Schnittstelle der Unit und kommt nicht nach Probe.Internals (#2154).
  mFields := '';
  for mIndex := 1 to 40 do
  begin
    mFields := mFields + '    FWert' + IntToStr(mIndex) + ': Integer;' + sLineBreak;
  end;
  Propose(UnitText(
    ClassDecl('TA1', '', '') + ClassDecl('TA2', '', '') + ClassDecl('TA3', '', '') + ClassDecl('TB1', '', '') +
    ClassDecl('TB2', '', '') + ClassDecl('TB3', '', '') + '  Text = class' + sLineBreak + mFields + '  end;' +
    sLineBreak,
    RunBody('TA1', ['TA2', 'TA3', 'Text'], 10) + RunBody('TA2', ['TA1', 'TA3', 'Text'], 10) +
    RunBody('TA3', ['TA1', 'TA2', 'Text'], 10) + RunBody('TB1', ['TB2', 'TB3', 'Text'], 10) +
    RunBody('TB2', ['TB1', 'TB3', 'Text'], 10) + RunBody('TB3', ['TB1', 'TB2', 'Text'], 10)), 70);
  Assert.IsFalse(FProposal.Groups[GroupOf('Text')].Shared);
  Assert.AreNotEqual('Probe.Internals', FProposal.Groups[GroupOf('Text')].UnitName);
end;

procedure TUnitSplitTests.ConstantPrefixIsDroppedFromName;
var
  mLines: string;
  mIndex: Integer;
begin
  // Eine Gruppe, deren größter Teil die Konstante cTexts ist, heißt Probe.Texts, nicht Probe.cTexts.
  mLines := '';
  for mIndex := 1 to 30 do
  begin
    mLines := mLines + '    ''Zeile ' + IntToStr(mIndex) + ''',' + sLineBreak;
  end;
  Propose(UnitText(ClassDecl('TAlpha', '', '') + ClassDecl('TBeta', '', ''),
    'const' + sLineBreak + '  cTexts: array[0..30] of string = (' + sLineBreak + mLines + '    ''Ende'');' +
    sLineBreak + sLineBreak + RunBody('TAlpha', ['TBeta', 'TBeta'], 30) + RunBody('TBeta', ['TAlpha'], 30)), 40);
  Assert.AreEqual('Probe.Texts', FProposal.Groups[GroupOf('cTexts')].UnitName);
end;

procedure TUnitSplitTests.InterfaceCycleMergesGroups;
begin
  // TAlpha hat ein Feld vom Typ TGamma, TGamma eins vom Typ TAlpha: Zyklus im interface.
  Propose(UnitText(
    ClassDecl('TAlpha', '', '    FOther: TGamma;' + sLineBreak) + ClassDecl('TBeta', '', '') +
    ClassDecl('TGamma', '', '    FOther: TAlpha;' + sLineBreak) + ClassDecl('TDelta', '', ''),
    RunBody('TAlpha', ['TBeta', 'TBeta', 'TBeta'], 20) + RunBody('TBeta', ['TAlpha', 'TAlpha'], 22) +
    RunBody('TGamma', ['TDelta', 'TDelta', 'TDelta'], 20) + RunBody('TDelta', ['TGamma', 'TGamma'], 22)), 60);
  Assert.AreEqual(1, Integer(Length(FProposal.Groups)));
  Assert.IsTrue(FProposal.MergedForCycles >= 1);
end;

procedure TUnitSplitTests.BodyCycleKeepsGroupsAndCountsBackEdge;
begin
  // Dieselben Verweise nur in den Rümpfen: zwei Gruppen, die sich im implementation-Teil gegenseitig verwenden.
  Propose(UnitText(
    ClassDecl('TAlpha', '', '') + ClassDecl('TBeta', '', '') + ClassDecl('TGamma', '', '') +
    ClassDecl('TDelta', '', ''),
    RunBody('TAlpha', ['TBeta', 'TBeta', 'TBeta', 'TGamma'], 20) + RunBody('TBeta', ['TAlpha', 'TAlpha'], 22) +
    RunBody('TGamma', ['TDelta', 'TDelta', 'TDelta', 'TAlpha'], 20) + RunBody('TDelta', ['TGamma', 'TGamma'], 22)),
    60);
  Assert.AreEqual(2, Integer(Length(FProposal.Groups)));
  Assert.AreEqual(0, FProposal.MergedForCycles);
  Assert.AreEqual(1, FProposal.BackEdges);
  Assert.IsFalse(FProposal.Groups[0].Uses_[0].InInterface);
end;

procedure TUnitSplitTests.ImplementationOnlyRoutineUsedElsewhereMustMoveToInterface;
var
  mGroup: Integer;
begin
  // GammaCount steht nur im implementation-Teil, gehört zu TGamma und wird von TAlpha verwendet.
  Propose(UnitText(
    ClassDecl('TAlpha', '', '') + ClassDecl('TBeta', '', '') + ClassDecl('TGamma', '', '') +
    ClassDecl('TDelta', '', ''),
    'function GammaCount: Integer;' + sLineBreak + 'begin' + sLineBreak + '  Result := TGamma.InstanceSize;' +
    sLineBreak + '  Result := TGamma.InstanceSize + TDelta.InstanceSize;' + sLineBreak + 'end;' + sLineBreak +
    sLineBreak + RunBody('TAlpha', ['TBeta', 'TBeta', 'GammaCount'], 20) + RunBody('TBeta', ['TAlpha'], 22) +
    RunBody('TGamma', ['TDelta', 'TDelta', 'GammaCount'], 12) + RunBody('TDelta', ['TGamma', 'GammaCount'], 12)),
    60);
  mGroup := GroupOf('GammaCount');
  Assert.AreEqual(GroupOf('TGamma'), mGroup);
  Assert.AreEqual(1, Integer(Length(FProposal.Groups[mGroup].ToInterface)));
  Assert.AreEqual('GammaCount', FProposal.Groups[mGroup].ToInterface[0]);
end;

procedure TUnitSplitTests.PrivateMemberUsedByOtherGroupKeepsGroupsTogether;
begin
  // TAlpha.Secret ist private; TGamma ruft es über eine Variable auf. Getrennt übersetzte TGamma nicht mehr.
  Propose(UnitText(
    ClassDecl('TAlpha', '', '  private' + sLineBreak + '    procedure Secret;' + sLineBreak) +
    ClassDecl('TBeta', '', '') + ClassDecl('TGamma', '', '') + ClassDecl('TDelta', '', ''),
    'procedure TAlpha.Secret;' + sLineBreak + 'begin' + sLineBreak + 'end;' + sLineBreak + sLineBreak +
    RunBody('TAlpha', ['TBeta', 'TBeta', 'TBeta'], 20) + RunBody('TBeta', ['TAlpha', 'TAlpha'], 22) +
    'procedure TGamma.Run;' + sLineBreak + 'var' + sLineBreak + '  mA: TObject;' + sLineBreak + '  mCount: Integer;' + sLineBreak + 'begin' +
    sLineBreak + '  TAlpha(mA).Secret;' + sLineBreak + '  TDelta.Create.Free;' + sLineBreak +
    '  TDelta.Create.Free;' + sLineBreak + '  TDelta.Create.Free;' + sLineBreak + Filler(20) + 'end;' + sLineBreak +
    sLineBreak + RunBody('TDelta', ['TGamma', 'TGamma'], 22)), 60);
  Assert.AreEqual(GroupOf('TAlpha'), GroupOf('TGamma'));
  Assert.AreEqual(0, Integer(Length(FProposal.MemberVisibility)));
end;

procedure TUnitSplitTests.SmallUnitStaysOneGroup;
begin
  Propose(UnitText(ClassDecl('TAlpha', '', '') + ClassDecl('TGamma', '', ''),
    RunBody('TAlpha', [], 2) + RunBody('TGamma', [], 2)), 2000);
  Assert.AreEqual(1, Integer(Length(FProposal.Groups)));
  Assert.AreEqual(2, Integer(Length(FProposal.Groups[0].Members)));
  Assert.AreEqual(2000, FProposal.MaxLines);
end;

procedure TUnitSplitTests.SizesCountOnlyCode;
var
  mPlain: TUnitSplitProposal;
  mDocumented: string;
  mNode: Integer;
begin
  Propose(TwoClusters, 40);
  mPlain := FProposal;
  mDocumented := StringReplace(TwoClusters, '  public' + sLineBreak, '  /// <summary>Doku.</summary>' + sLineBreak +
    '  { Kommentar }' + sLineBreak + sLineBreak + '  public' + sLineBreak, [rfReplaceAll]);
  mDocumented := StringReplace(mDocumented, 'begin' + sLineBreak, 'begin' + sLineBreak + '  // Kommentar' +
    sLineBreak + sLineBreak, [rfReplaceAll]);
  Propose(mDocumented, 40);
  Assert.AreEqual(mPlain.TotalLines, FProposal.TotalLines);
  Assert.AreEqual(Integer(Length(mPlain.Nodes)), Integer(Length(FProposal.Nodes)));
  for mNode := 0 to High(FProposal.Nodes) do
  begin
    Assert.AreEqual(mPlain.Nodes[mNode].Lines, FProposal.Nodes[mNode].Lines, FProposal.Nodes[mNode].Name);
  end;
  Assert.IsTrue(FProposal.TotalLines < Length(mDocumented.Split([sLineBreak])) - 20, 'kleiner als die Zeilenzahl');
end;

procedure TUnitSplitTests.EmptyTreeGivesNoGroups;
begin
  FProposal := TUnitSplitter.Propose(nil, 'Probe', 100);
  Assert.AreEqual(0, Integer(Length(FProposal.Groups)));
  Assert.AreEqual(0, FProposal.NodeCount);
end;

procedure TUnitSplitTests.RoutineNamedLikeEnumValueIsOwnMember;
begin
  Propose(UnitText('  TTeil = (Kopf, Rumpf);' + sLineBreak + sLineBreak + 'function Kopf: Integer;' + sLineBreak,
    'function Kopf: Integer;' + sLineBreak + 'begin' + sLineBreak + '  Result := 1;' + sLineBreak + 'end;' +
    sLineBreak + sLineBreak), 500);
  Assert.AreEqual(2, FProposal.NodeCount);
  Assert.AreEqual(0, GroupOf('Kopf'));
  Assert.AreEqual(0, GroupOf('TTeil'));
end;

function PlanGroup(const AUnitName: string; const AMembers: TArray<string>): TUnitSplitPlanGroup;
begin
  Result.UnitName := AUnitName;
  Result.Members := AMembers;
end;

{ TUnitSplitEvaluateTests }

procedure TUnitSplitEvaluateTests.TearDown;
begin
  FProposal := Default(TUnitSplitProposal);
end;

procedure TUnitSplitEvaluateTests.Evaluate(const AText: string; const AGroups: TArray<TUnitSplitPlanGroup>);
var
  mTree: TSyntaxTree;
begin
  mTree := TSyntaxTreeCache.Parse(AText);
  try
    FProposal := TUnitSplitter.Evaluate(mTree, 'Probe', 60, AGroups);
  finally
    mTree.Free;
  end;
end;

function TUnitSplitEvaluateTests.GroupOf(const AMember: string): Integer;
var
  mGroup: Integer;
  mName: string;
begin
  for mGroup := 0 to High(FProposal.Groups) do
  begin
    for mName in FProposal.Groups[mGroup].Members do
    begin
      if mName = AMember then
      begin
        Exit(mGroup);
      end;
    end;
  end;
  Result := -1;
end;

procedure TUnitSplitEvaluateTests.KeepsTheGivenAssignment;
begin
  // Louvain würde TAlpha/TBeta und TGamma/TDelta trennen; der Benutzer legt TBeta zu TGamma.
  Evaluate(TwoClusters, [PlanGroup('Probe', ['TAlpha', 'TDelta']), PlanGroup('Probe.Beta', ['TBeta', 'TGamma'])]);
  Assert.AreEqual(2, Integer(Length(FProposal.Groups)));
  Assert.AreEqual(0, GroupOf('TAlpha'));
  Assert.AreEqual(0, GroupOf('TDelta'));
  Assert.AreEqual(1, GroupOf('TBeta'));
  Assert.AreEqual(1, GroupOf('TGamma'));
  Assert.AreEqual('Probe.Beta', FProposal.Groups[1].UnitName);
  Assert.IsTrue(FProposal.Groups[0].Keeps);
  Assert.IsFalse(FProposal.Groups[1].Keeps);
  Assert.AreEqual(0, FProposal.MergedForCycles);
  // Beide verwenden sich gegenseitig nur in Rümpfen.
  Assert.AreEqual(1, FProposal.BackEdges);
end;

procedure TUnitSplitEvaluateTests.UnassignedNodesGoToTheKeeper;
begin
  Evaluate(TwoClusters, [PlanGroup('Probe.Gamma', ['TGamma']), PlanGroup('Probe', ['TAlpha'])]);
  Assert.AreEqual(1, GroupOf('TBeta'));
  Assert.AreEqual(1, GroupOf('TDelta'));
  Assert.IsTrue(FProposal.Groups[1].Keeps);
end;

procedure TUnitSplitEvaluateTests.InterfaceCycleIsMarkedNotMerged;
begin
  // TA nennt TB im interface und umgekehrt: getrennt ergibt das einen Zyklus im interface.
  Evaluate(UnitText(
    '  TB = class;' + sLineBreak + '  TA = class' + sLineBreak + '    FB: TB;' + sLineBreak + '  end;' + sLineBreak +
    '  TB = class' + sLineBreak + '    FA: TA;' + sLineBreak + '  end;' + sLineBreak, ''),
    [PlanGroup('Probe', ['TA']), PlanGroup('Probe.B', ['TB'])]);
  Assert.AreEqual(2, Integer(Length(FProposal.Groups)));
  Assert.IsTrue(FProposal.Groups[0].OnCycle);
  Assert.IsTrue(FProposal.Groups[1].OnCycle);
  Assert.AreEqual(2, FProposal.CycleCount);
end;

procedure TUnitSplitEvaluateTests.EmptyGroupStaysInPlace;
begin
  Evaluate(TwoClusters, [PlanGroup('Probe', []), PlanGroup('Probe.Leer', [])]);
  Assert.AreEqual(2, Integer(Length(FProposal.Groups)));
  Assert.AreEqual(4, Integer(Length(FProposal.Groups[0].Members)));
  Assert.AreEqual(0, Integer(Length(FProposal.Groups[1].Members)));
  Assert.AreEqual(0, FProposal.Groups[1].Lines);
end;

procedure TUnitSplitEvaluateTests.WithoutGroupsAllNodesStayTogether;
begin
  Evaluate(TwoClusters, nil);
  Assert.AreEqual(1, Integer(Length(FProposal.Groups)));
  Assert.AreEqual('Probe', FProposal.Groups[0].UnitName);
  Assert.AreEqual(4, Integer(Length(FProposal.Groups[0].Members)));
end;

procedure TUnitSplitEvaluateTests.ListsNodesWithLines;
begin
  Evaluate(TwoClusters, nil);
  Assert.AreEqual(4, Integer(Length(FProposal.Nodes)));
  Assert.AreEqual('TAlpha', FProposal.Nodes[0].Name);
  Assert.IsTrue(FProposal.Nodes[0].IsType);
  Assert.IsTrue(FProposal.Nodes[0].InInterface);
  Assert.IsTrue(FProposal.Nodes[0].Lines > 20);
end;

procedure TUnitSplitEvaluateTests.WidelyUsedNodeIsReported;
begin
  // TAlpha wird von drei anderen Gruppen verwendet.
  Evaluate(UnitText(ClassDecl('TAlpha', '', '') + ClassDecl('TB', '', '') + ClassDecl('TC', '', '') +
    ClassDecl('TD', '', ''), RunBody('TAlpha', [], 2) + RunBody('TB', ['TAlpha'], 2) + RunBody('TC', ['TAlpha'], 2) +
    RunBody('TD', ['TAlpha'], 2)),
    [PlanGroup('Probe', ['TAlpha']), PlanGroup('Probe.B', ['TB']), PlanGroup('Probe.C', ['TC']),
    PlanGroup('Probe.D', ['TD'])]);
  Assert.AreEqual(1, Integer(Length(FProposal.WidelyUsed)));
  Assert.AreEqual('TAlpha', FProposal.WidelyUsed[0]);
end;

procedure TUnitSplitEvaluateTests.PrivateMemberUsedByOtherGroupIsReported;
begin
  // Die Zuordnung des Benutzers bleibt; der Zugriff auf TAlpha.Secret wird gemeldet.
  Evaluate(UnitText(ClassDecl('TAlpha', '', '  private' + sLineBreak + '    procedure Secret;' + sLineBreak) +
    ClassDecl('TGamma', '', ''),
    'procedure TAlpha.Secret;' + sLineBreak + 'begin' + sLineBreak + 'end;' + sLineBreak + sLineBreak +
    'procedure TGamma.Run;' + sLineBreak + 'var' + sLineBreak + '  mA: TObject;' + sLineBreak + 'begin' + sLineBreak +
    '  TAlpha(mA).Secret;' + sLineBreak + 'end;' + sLineBreak + sLineBreak),
    [PlanGroup('Probe', ['TAlpha']), PlanGroup('Probe.Gamma', ['TGamma'])]);
  Assert.AreNotEqual(GroupOf('TAlpha'), GroupOf('TGamma'));
  Assert.AreEqual(1, Integer(Length(FProposal.MemberVisibility)));
  Assert.AreEqual('TAlpha.Secret', FProposal.MemberVisibility[0]);
end;

initialization
  TDUnitX.RegisterTestFixture(TUnitSplitTests);
  TDUnitX.RegisterTestFixture(TUnitSplitEvaluateTests);

end.
