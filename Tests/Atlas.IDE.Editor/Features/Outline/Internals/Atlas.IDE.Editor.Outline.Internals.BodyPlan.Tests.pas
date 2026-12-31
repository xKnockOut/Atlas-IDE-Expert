unit Atlas.IDE.Editor.Outline.Internals.BodyPlan.Tests;

// Fehlende Rümpfe aus der Gliederung (#2577): Einträge (einzeln, Typ, nichts offen, abstrakt), Bereich für
// den Server und Sprungziel im neuen Rumpf.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasOutlineBodyPlanTests = class
  public
    [Test]
    procedure MissingSkipsAbstractAndImplemented;
    [Test]
    procedure MemberRequestsItsDeclaration;
    [Test]
    procedure TypeRequestsAllMissing;
    [Test]
    procedure NothingOpenGivesEmptyRequest;
    [Test]
    procedure OverloadsAreSeparate;
    [Test]
    procedure CursorAfterFirstBegin;
    [Test]
    procedure FindsBodyByHeader;
  end;

implementation

uses
  Atlas.Plugin.Outline.Model,
  Atlas.IDE.Editor.Outline.Contract.Bodies,
  Atlas.IDE.Editor.Outline.Internals.BodyPlan,
  Atlas.Plugin.Outline.TestSupport;

const
  cCode =
    'unit U;'#13#10 +                                     // 0
    'interface'#13#10 +                                   // 1
    'type'#13#10 +                                        // 2
    '  TFoo = class'#13#10 +                              // 3
    '    procedure Eins;'#13#10 +                         // 4
    '    procedure Zwei;'#13#10 +                         // 5
    '    procedure Drei;'#13#10 +                         // 6
    '    procedure Vier; virtual; abstract;'#13#10 +      // 7
    '    procedure Lade(A: Integer); overload;'#13#10 +   // 8
    '    procedure Lade(const A: string); overload;'#13#10 + // 9
    '  end;'#13#10 +                                      // 10
    '  TBar = class'#13#10 +                              // 11
    '    procedure Fertig;'#13#10 +                       // 12
    '  end;'#13#10 +                                      // 13
    'implementation'#13#10 +                              // 14
    'procedure TFoo.Zwei;'#13#10 +                        // 15
    'begin'#13#10 +                                       // 16
    'end;'#13#10 +                                        // 17
    'procedure TFoo.Lade(A: Integer);'#13#10 +            // 18
    'begin'#13#10 +                                       // 19
    'end;'#13#10 +                                        // 20
    'procedure TBar.Fertig;'#13#10 +                      // 21
    'begin'#13#10 +                                       // 22
    'end;'#13#10 +                                        // 23
    'end.';                                               // 24

/// <summary>Der geprüfte Plan über seinen Vertrag.</summary>
function Plan: IAtlasOutlineBodyPlan;
begin
  Result := TAtlasOutlineBodyPlan.Create;
end;

{ TAtlasOutlineBodyPlanTests }

procedure TAtlasOutlineBodyPlanTests.MissingSkipsAbstractAndImplemented;
var
  mNodes: TAtlasOutlineNodes;
begin
  mNodes := TOutlineTest.NodesOf(cCode);
  Assert.IsFalse(Plan.ForMember(mNodes, TOutlineTest.NodeAt(mNodes, 'Eins', 4)).IsEmpty);
  Assert.IsTrue(Plan.ForMember(mNodes, TOutlineTest.NodeAt(mNodes, 'Zwei', 5)).IsEmpty);
  Assert.IsTrue(Plan.ForMember(mNodes, TOutlineTest.NodeAt(mNodes, 'Vier', 7)).IsEmpty);
  Assert.IsTrue(Plan.ForMember(mNodes, TOutlineTest.Find(mNodes, 'TFoo')).IsEmpty);
  Assert.AreEqual('Eins,Drei,Lade', TOutlineTest.NamesOf(mNodes,
    Plan.ForType(mNodes, TOutlineTest.Find(mNodes, 'TFoo')).Nodes));
end;

procedure TAtlasOutlineBodyPlanTests.MemberRequestsItsDeclaration;
var
  mNodes: TAtlasOutlineNodes;
  mRequest: TAtlasOutlineBodyRequest;
begin
  mNodes := TOutlineTest.NodesOf(cCode);
  mRequest := Plan.ForMember(mNodes, TOutlineTest.NodeAt(mNodes, 'Drei', 6));
  Assert.AreEqual(1, Integer(Length(mRequest.Nodes)));
  Assert.AreEqual(6, mRequest.StartLine);
  Assert.AreEqual(14, mRequest.StartCharacter);
  Assert.AreEqual(6, mRequest.EndLine);
  Assert.AreEqual(TOutlineTest.Find(mNodes, 'TFoo'), mRequest.TypeNode);
  // Mit Rumpf: nichts.
  Assert.IsTrue(Plan.ForMember(mNodes, TOutlineTest.NodeAt(mNodes, 'Zwei', 5)).IsEmpty);
end;

procedure TAtlasOutlineBodyPlanTests.TypeRequestsAllMissing;
var
  mNodes: TAtlasOutlineNodes;
  mRequest: TAtlasOutlineBodyRequest;
begin
  mNodes := TOutlineTest.NodesOf(cCode);
  // Am Typ und an einem seiner Mitglieder: alle fehlenden des Typs, Bereich am Namen des Typs.
  mRequest := Plan.ForType(mNodes, TOutlineTest.NodeAt(mNodes, 'Zwei', 5));
  Assert.AreEqual('Eins,Drei,Lade', TOutlineTest.NamesOf(mNodes, mRequest.Nodes));
  Assert.AreEqual(3, mRequest.StartLine);
  Assert.AreEqual(3, mRequest.EndLine);
end;

procedure TAtlasOutlineBodyPlanTests.NothingOpenGivesEmptyRequest;
var
  mNodes: TAtlasOutlineNodes;
begin
  mNodes := TOutlineTest.NodesOf(cCode);
  Assert.IsTrue(Plan.ForType(mNodes, TOutlineTest.Find(mNodes, 'TBar')).IsEmpty);
  Assert.IsTrue(Plan.ForMember(mNodes, -1).IsEmpty);
end;

procedure TAtlasOutlineBodyPlanTests.OverloadsAreSeparate;
var
  mNodes: TAtlasOutlineNodes;
  mRequest: TAtlasOutlineBodyRequest;
begin
  mNodes := TOutlineTest.NodesOf(cCode);
  // Die erste Überladung hat ihren Rumpf, die zweite nicht.
  Assert.IsTrue(Plan.ForMember(mNodes, TOutlineTest.NodeAt(mNodes, 'Lade', 8)).IsEmpty);
  mRequest := Plan.ForMember(mNodes, TOutlineTest.NodeAt(mNodes, 'Lade', 9));
  Assert.AreEqual(9, mRequest.StartLine);
end;

procedure TAtlasOutlineBodyPlanTests.CursorAfterFirstBegin;
var
  mLine, mCharacter: Integer;
begin
  Assert.IsTrue(Plan.BodyCursor(20, #13#10'procedure TFoo.Eins;'#13#10'begin'#13#10#13#10 +
    'end;'#13#10#13#10'procedure TFoo.Drei;'#13#10'begin'#13#10#13#10'end;'#13#10, mLine, mCharacter));
  Assert.AreEqual(23, mLine);
  Assert.AreEqual(2, mCharacter);
  // Vorbefüllt: Einzug der Zeile nach begin.
  Assert.IsTrue(Plan.BodyCursor(0, 'constructor TFoo.Create;'#10'begin'#10'    inherited;'#10 +
    'end;', mLine, mCharacter));
  Assert.AreEqual(2, mLine);
  Assert.AreEqual(4, mCharacter);
  Assert.IsFalse(Plan.BodyCursor(0, 'nichts', mLine, mCharacter));
end;

procedure TAtlasOutlineBodyPlanTests.FindsBodyByHeader;
var
  mLine, mCharacter: Integer;
  mLines: TArray<string>;
begin
  mLines := TArray<string>.Create('implementation', 'procedure TFoo.Einsatz;', 'begin', 'end;',
    'procedure TFoo.Eins;', 'begin', '', 'end;');
  // TFoo.Einsatz ist nicht TFoo.Eins.
  Assert.IsTrue(Plan.FindBody(mLines, 'TFoo.Eins', 0, mLine, mCharacter));
  Assert.AreEqual(6, mLine);
  Assert.AreEqual(2, mCharacter);
  Assert.IsFalse(Plan.FindBody(mLines, 'TFoo.Drei', 0, mLine, mCharacter));
end;

end.
