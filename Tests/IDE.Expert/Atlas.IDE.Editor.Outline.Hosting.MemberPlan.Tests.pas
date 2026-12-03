unit Atlas.IDE.Editor.Outline.Hosting.MemberPlan.Tests;

// Mehrfachauswahl und Umbauten in der Gliederung (#2578): Auswahl bleibt in einer Klasse, Mitglieder mit Stelle
// des Namens, Umbauten aus den Code-Aktionen des Servers in der Reihenfolge des Menüs, Argumente für „Sicher
// löschen“ mit allen Mitgliedern.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasOutlineMemberPlanTests = class
  public
    [Test]
    procedure RestrictKeepsOneClass;
    [Test]
    procedure RestrictStartsOverInOtherClass;
    [Test]
    procedure RestrictSingleForNonMembers;
    [Test]
    procedure MembersWithNamePosition;
    [Test]
    procedure RecognizesRefactorings;
    [Test]
    procedure OrdersAndDropsDuplicates;
    [Test]
    procedure SafeDeleteWithAllMembers;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Outline.Model,
  Atlas.IDE.Editor.Outline.Hosting.MemberPlan,
  Atlas.Core.Outline.TestSupport;

const
  cCode =
    'unit U;'#13#10 +                           // 0
    'interface'#13#10 +                         // 1
    'type'#13#10 +                              // 2
    '  TEins = class'#13#10 +                   // 3
    '  public'#13#10 +                          // 4
    '    procedure Laden;'#13#10 +              // 5
    '    procedure Speichern;'#13#10 +          // 6
    '    property Wert: Integer read FWert;'#13#10 + // 7
    '  end;'#13#10 +                            // 8
    '  TZwei = class'#13#10 +                   // 9
    '  public'#13#10 +                          // 10
    '    procedure Zeichnen;'#13#10 +           // 11
    '  end;'#13#10 +                            // 12
    '  TPunkt = record'#13#10 +                 // 13
    '    X: Integer;'#13#10 +                   // 14
    '  end;'#13#10 +                            // 15
    'implementation'#13#10 +
    'procedure TEins.Laden;'#13#10'begin'#13#10'end;'#13#10 +
    'procedure TEins.Speichern;'#13#10'begin'#13#10'end;'#13#10 +
    'procedure TZwei.Zeichnen;'#13#10'begin'#13#10'end;'#13#10 +
    'end.';

function NodeNamed(const ANodes: TAtlasOutlineNodes; const AName: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(ANodes) do
  begin
    if SameText(ANodes[mIndex].Name, AName) and not ANodes[mIndex].Hidden then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

function NamesOf(const ANodes: TAtlasOutlineNodes; const ASelected: TArray<Integer>): string;
var
  mNode: Integer;
begin
  Result := '';
  for mNode in ASelected do
  begin
    Result := Result + ANodes[mNode].Name + '|';
  end;
end;

{ TAtlasOutlineMemberPlanTests }

procedure TAtlasOutlineMemberPlanTests.RestrictKeepsOneClass;
var
  mNodes: TAtlasOutlineNodes;
begin
  mNodes := TOutlineTest.NodesOf(cCode);
  Assert.AreEqual('Laden|Speichern|Wert|', NamesOf(mNodes, TAtlasOutlineMemberPlan.Restrict(mNodes,
    NodeNamed(mNodes, 'Wert'), [NodeNamed(mNodes, 'Laden'), NodeNamed(mNodes, 'Speichern'),
    NodeNamed(mNodes, 'Wert')])));
  // Die Klasse selbst zählt nicht als Mitglied.
  Assert.AreEqual('Laden|', NamesOf(mNodes, TAtlasOutlineMemberPlan.Restrict(mNodes, NodeNamed(mNodes, 'Laden'),
    [NodeNamed(mNodes, 'TEins'), NodeNamed(mNodes, 'Laden')])));
end;

procedure TAtlasOutlineMemberPlanTests.RestrictStartsOverInOtherClass;
var
  mNodes: TAtlasOutlineNodes;
begin
  mNodes := TOutlineTest.NodesOf(cCode);
  // Strg+Klick auf Zeichnen nach Laden und Speichern: neue Auswahl in TZwei.
  Assert.AreEqual('Zeichnen|', NamesOf(mNodes, TAtlasOutlineMemberPlan.Restrict(mNodes,
    NodeNamed(mNodes, 'Zeichnen'), [NodeNamed(mNodes, 'Laden'), NodeNamed(mNodes, 'Speichern'),
    NodeNamed(mNodes, 'Zeichnen')])));
  Assert.AreEqual(0, Integer(Length(TAtlasOutlineMemberPlan.Restrict(mNodes, -1, [NodeNamed(mNodes, 'Laden')]))));
  Assert.IsTrue(TAtlasOutlineMemberPlan.Contains([3, 5], 5));
  Assert.IsFalse(TAtlasOutlineMemberPlan.Contains([3, 5], 4));
end;

procedure TAtlasOutlineMemberPlanTests.RestrictSingleForNonMembers;
var
  mNodes: TAtlasOutlineNodes;
begin
  mNodes := TOutlineTest.NodesOf(cCode);
  // Feld eines Records und Typen: nur die geklickte Zeile.
  Assert.AreEqual('X|', NamesOf(mNodes, TAtlasOutlineMemberPlan.Restrict(mNodes, NodeNamed(mNodes, 'X'),
    [NodeNamed(mNodes, 'Laden'), NodeNamed(mNodes, 'X')])));
  Assert.AreEqual(-1, TAtlasOutlineMemberPlan.OwnerOf(mNodes, NodeNamed(mNodes, 'TZwei')));
  Assert.AreEqual(NodeNamed(mNodes, 'TZwei'), TAtlasOutlineMemberPlan.OwnerOf(mNodes, NodeNamed(mNodes, 'Zeichnen')));
end;

procedure TAtlasOutlineMemberPlanTests.MembersWithNamePosition;
var
  mNodes: TAtlasOutlineNodes;
  mMembers: TAtlasOutlineMembers;
begin
  mNodes := TOutlineTest.NodesOf(cCode);
  mMembers := TAtlasOutlineMemberPlan.Members(mNodes, [NodeNamed(mNodes, 'TEins'), NodeNamed(mNodes, 'Speichern')]);
  Assert.AreEqual(1, Integer(Length(mMembers)));
  Assert.AreEqual('Speichern', mMembers[0].Name);
  Assert.AreEqual(6, mMembers[0].Line);
  Assert.AreEqual(14, mMembers[0].Character);
  Assert.AreEqual('Speichern', string.Join(',', TAtlasOutlineMemberPlan.Names(mMembers)));
end;

procedure TAtlasOutlineMemberPlanTests.RecognizesRefactorings;
var
  mAction: TAtlasOutlineRefactorAction;
begin
  Assert.IsTrue(TAtlasOutlineMemberPlan.ActionOf('atlas.moveMember', '["file:///a.pas", {"line": 5}, "down"]',
    mAction));
  Assert.AreEqual(Integer(Ord(TAtlasOutlineRefactoring.MoveDown)), Integer(Ord(mAction.Refactoring)), 'nach unten');
  Assert.IsTrue(TAtlasOutlineMemberPlan.ActionOf('atlas.moveMember', '["file:///a.pas", {"line": 5}, "up"]',
    mAction));
  Assert.AreEqual(Integer(Ord(TAtlasOutlineRefactoring.MoveUp)), Integer(Ord(mAction.Refactoring)), 'nach oben');
  Assert.IsTrue(TAtlasOutlineMemberPlan.ActionOf('atlas.safeDelete', '[]', mAction));
  Assert.AreEqual(Integer(Ord(TAtlasOutlineRefactoring.SafeDelete)), Integer(Ord(mAction.Refactoring)), 'löschen');
  Assert.IsTrue(TAtlasOutlineMemberPlan.ActionOf('atlas.extractSuperclass', '[]', mAction));
  Assert.IsFalse(TAtlasOutlineMemberPlan.ActionOf('atlas.rename', '[]', mAction));
  Assert.IsFalse(TAtlasOutlineMemberPlan.ActionOf('atlas.moveMember', '["file:///a.pas"]', mAction),
    'ohne Richtung');
end;

procedure TAtlasOutlineMemberPlanTests.OrdersAndDropsDuplicates;
var
  mActions: TAtlasOutlineRefactorActions;
  mAction: TAtlasOutlineRefactorAction;
begin
  mActions := nil;
  Assert.IsTrue(TAtlasOutlineMemberPlan.ActionOf('atlas.safeDelete', '[1]', mAction));
  mActions := mActions + [mAction];
  Assert.IsTrue(TAtlasOutlineMemberPlan.ActionOf('atlas.extractInterface', '[2]', mAction));
  mActions := mActions + [mAction];
  Assert.IsTrue(TAtlasOutlineMemberPlan.ActionOf('atlas.safeDelete', '[3]', mAction));
  mActions := mActions + [mAction];
  Assert.IsTrue(TAtlasOutlineMemberPlan.ActionOf('atlas.moveMember', '["u", {}, "up"]', mAction));
  mActions := mActions + [mAction];
  mActions := TAtlasOutlineMemberPlan.Ordered(mActions);
  Assert.AreEqual(3, Integer(Length(mActions)));
  Assert.AreEqual('atlas.moveMember', mActions[0].Command);
  Assert.AreEqual('atlas.extractInterface', mActions[1].Command);
  Assert.AreEqual('[1]', mActions[2].ArgumentsJson, 'der erste gewinnt');
end;

procedure TAtlasOutlineMemberPlanTests.SafeDeleteWithAllMembers;
var
  mNodes: TAtlasOutlineNodes;
  mMembers: TAtlasOutlineMembers;
begin
  mNodes := TOutlineTest.NodesOf(cCode);
  mMembers := TAtlasOutlineMemberPlan.Members(mNodes, [NodeNamed(mNodes, 'Laden'), NodeNamed(mNodes, 'Speichern')]);
  Assert.AreEqual('["file:///a.pas",[{"line":5,"character":14},{"line":6,"character":14}]]',
    TAtlasOutlineMemberPlan.SafeDeleteArguments('["file:///a.pas", {"line": 5, "character": 14}]', mMembers));
  Assert.AreEqual('{}', TAtlasOutlineMemberPlan.SafeDeleteArguments('{}', mMembers), 'kein Array');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasOutlineMemberPlanTests);

end.
