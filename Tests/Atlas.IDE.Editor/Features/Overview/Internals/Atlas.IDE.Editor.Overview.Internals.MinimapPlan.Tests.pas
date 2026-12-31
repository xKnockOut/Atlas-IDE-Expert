unit Atlas.IDE.Editor.Overview.Internals.MinimapPlan.Tests;

// Rechnung der Minimap (#873) aus Quelltext und Gliederung: Strecken je Wort,
// Überschriften und die Routine am Cursor.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasMinimapPlanTests = class
  public
    [Test]
    procedure RunsPerWord;
    /// <summary>Jede Art der Syntaxfärbung bekommt ihre eigene Art der Strecke.</summary>
    [Test]
    procedure RunKindsFollowSyntax;
    /// <summary>Überschriften bekommen Typen und Routinen außerhalb von Typen, keine Deklarationen, Aufzählungen und
    /// lokalen Routinen.</summary>
    [Test]
    procedure HeadingsForTypesAndRoutines;
    /// <summary>Überschriften stehen nach Anfangszeile, auch wenn die Gliederung sie anders liefert.</summary>
    [Test]
    procedure HeadingsSortedByLine;
    [Test]
    procedure CurrentMethodRange;
    /// <summary>Zwei Routinen mit gleichem Anfang: die mit dem kürzeren Ende ist die aktuelle.</summary>
    [Test]
    procedure CurrentMethodWithSameStartIsShorter;
  end;

implementation

uses
  Atlas.Plugin.Outline.Contract,
  Atlas.IDE.Editor.Overview.Contract.MinimapPlan,
  Atlas.IDE.Editor.Overview.Internals.MinimapPlan;

function Node(const AName: string; AKind: Integer; ACategory: TAtlasOutlineCategory;
  AStart, AStop, AParent: Integer): TAtlasOutlineNode;
begin
  Result := Default(TAtlasOutlineNode);
  Result.Name := AName;
  Result.Kind := AKind;
  Result.Category := ACategory;
  Result.StartLine := AStart;
  Result.NameLine := AStart;
  Result.EndLine := AStop;
  Result.Parent := AParent;
  Result.Declaration := -1;
  Result.Body := -1;
end;

{ TAtlasMinimapPlanTests }

procedure TAtlasMinimapPlanTests.RunsPerWord;
var
  mLine: TAtlasMinimapLine;
  mLines: TAtlasMinimapLines;
begin
  mLines := TAtlasMinimapPlan.Runs(['  if Foo then // x', #9'a', 'abcdefgh', '{ offen', 'zu }', ''], 5, 4);
  Assert.AreEqual(6, Integer(Length(mLines)));
  mLines := TAtlasMinimapPlan.Runs(['  if Foo then // x'], 120, 4);
  mLine := mLines[0];
  Assert.AreEqual(5, Integer(Length(mLine)));
  Assert.AreEqual(2, mLine[0].Start);
  Assert.AreEqual(4, mLine[0].Stop);
  Assert.AreEqual(Ord(TAtlasMinimapRunKind.Keyword), Ord(mLine[0].Kind));
  Assert.AreEqual(5, mLine[1].Start);
  Assert.AreEqual(8, mLine[1].Stop);
  Assert.AreEqual(Ord(TAtlasMinimapRunKind.Plain), Ord(mLine[1].Kind));
  Assert.AreEqual(Ord(TAtlasMinimapRunKind.Keyword), Ord(mLine[2].Kind));
  Assert.AreEqual(Ord(TAtlasMinimapRunKind.Comment), Ord(mLine[3].Kind));
  Assert.AreEqual(14, mLine[3].Start);
  Assert.AreEqual(17, mLine[4].Start);
  Assert.AreEqual(Ord(TAtlasMinimapRunKind.Comment), Ord(mLine[4].Kind));
  // Tabulator klappt auf die nächste Stufe aus.
  mLines := TAtlasMinimapPlan.Runs([#9'a', ' '#9'b'], 120, 4);
  Assert.AreEqual(4, mLines[0][0].Start);
  Assert.AreEqual(4, mLines[1][0].Start);
  // Höchste Spalte schneidet ab.
  mLines := TAtlasMinimapPlan.Runs(['abcdefgh', '      xy'], 5, 4);
  Assert.AreEqual(1, Integer(Length(mLines[0])));
  Assert.AreEqual(5, mLines[0][0].Stop);
  Assert.AreEqual(0, Integer(Length(mLines[1])), 'erst nach der höchsten Spalte');
  // Mehrzeiliger Kommentar bleibt Kommentar.
  mLines := TAtlasMinimapPlan.Runs(['{ offen', 'zu }'], 120, 4);
  Assert.AreEqual(Ord(TAtlasMinimapRunKind.Comment), Ord(mLines[1][0].Kind));
end;

procedure TAtlasMinimapPlanTests.RunKindsFollowSyntax;
var
  mLine: TAtlasMinimapLine;
begin
  mLine := TAtlasMinimapPlan.Runs(['begin Foo 12 ''ab'' // x'], 120, 4)[0];
  Assert.AreEqual(6, Integer(Length(mLine)));
  Assert.AreEqual(Ord(TAtlasMinimapRunKind.Keyword), Ord(mLine[0].Kind));
  Assert.AreEqual(Ord(TAtlasMinimapRunKind.Plain), Ord(mLine[1].Kind));
  Assert.AreEqual(Ord(TAtlasMinimapRunKind.Number), Ord(mLine[2].Kind));
  Assert.AreEqual(Ord(TAtlasMinimapRunKind.StringLiteral), Ord(mLine[3].Kind));
  Assert.AreEqual(Ord(TAtlasMinimapRunKind.Comment), Ord(mLine[4].Kind));
end;

procedure TAtlasMinimapPlanTests.HeadingsForTypesAndRoutines;
var
  mNodes: TAtlasOutlineNodes;
  mHeadings: TAtlasMinimapHeadings;
  mLocal: TAtlasOutlineNode;
begin
  mNodes := [
    Node('TFoo', 5, TAtlasOutlineCategory.TypeDecl, 5, 20, -1),
    Node('Bar', 6, TAtlasOutlineCategory.Method, 7, 7, 0),
    Node('TKind', 10, TAtlasOutlineCategory.TypeDecl, 22, 22, -1),
    Node('TFoo.Bar', 6, TAtlasOutlineCategory.Routine, 30, 40, -1),
    Node('', 12, TAtlasOutlineCategory.Routine, 45, 46, -1)];
  mLocal := Node('Inner', 12, TAtlasOutlineCategory.Routine, 32, 34, 3);
  mLocal.InBody := True;
  mNodes := mNodes + [mLocal];
  mNodes[3].Hidden := True;
  mHeadings := TAtlasMinimapPlan.Headings(mNodes);
  Assert.AreEqual(2, Integer(Length(mHeadings)), 'Deklaration, Aufzählung, namenlose und lokale Routine fallen weg');
  Assert.AreEqual('TFoo', mHeadings[0].Text);
  Assert.AreEqual(5, mHeadings[0].Line);
  Assert.IsTrue(mHeadings[0].IsType);
  Assert.AreEqual('TFoo.Bar', mHeadings[1].Text);
  Assert.AreEqual(30, mHeadings[1].Line);
  Assert.IsFalse(mHeadings[1].IsType);
end;

procedure TAtlasMinimapPlanTests.HeadingsSortedByLine;
var
  mHeadings: TAtlasMinimapHeadings;
begin
  mHeadings := TAtlasMinimapPlan.Headings([
    Node('Free', 12, TAtlasOutlineCategory.Routine, 50, 60, -1),
    Node('Load', 12, TAtlasOutlineCategory.Routine, 30, 40, -1),
    Node('Save', 12, TAtlasOutlineCategory.Routine, 30, 35, -1),
    Node('TFoo', 5, TAtlasOutlineCategory.TypeDecl, 5, 20, -1)]);
  Assert.AreEqual(4, Integer(Length(mHeadings)));
  Assert.AreEqual('TFoo', mHeadings[0].Text, 'erste Zeile zuerst');
  Assert.AreEqual('Load', mHeadings[1].Text, 'gleiche Anfangszeile: Reihenfolge der Gliederung');
  Assert.AreEqual('Save', mHeadings[2].Text);
  Assert.AreEqual('Free', mHeadings[3].Text);
end;

procedure TAtlasMinimapPlanTests.CurrentMethodRange;
var
  mNodes: TAtlasOutlineNodes;
  mLocal: TAtlasOutlineNode;
  mFirst, mLast: Integer;
begin
  mNodes := [
    Node('TFoo', 5, TAtlasOutlineCategory.TypeDecl, 5, 20, -1),
    Node('Bar', 6, TAtlasOutlineCategory.Method, 7, 7, 0),
    Node('TFoo.Bar', 6, TAtlasOutlineCategory.Routine, 30, 40, -1)];
  mLocal := Node('Inner', 12, TAtlasOutlineCategory.Routine, 32, 35, 2);
  mLocal.InBody := True;
  mNodes := mNodes + [mLocal];
  Assert.IsTrue(TAtlasMinimapPlan.MethodAt(mNodes, 33, mFirst, mLast));
  Assert.AreEqual(32, mFirst, 'die innerste');
  Assert.AreEqual(35, mLast);
  Assert.IsTrue(TAtlasMinimapPlan.MethodAt(mNodes, 38, mFirst, mLast));
  Assert.AreEqual(30, mFirst);
  Assert.AreEqual(40, mLast);
  Assert.IsFalse(TAtlasMinimapPlan.MethodAt(mNodes, 7, mFirst, mLast), 'Deklaration in der Klasse');
  Assert.IsFalse(TAtlasMinimapPlan.MethodAt(mNodes, 50, mFirst, mLast));
  Assert.AreEqual(-1, mFirst);
end;

procedure TAtlasMinimapPlanTests.CurrentMethodWithSameStartIsShorter;
var
  mFirst, mLast: Integer;
begin
  Assert.IsTrue(TAtlasMinimapPlan.MethodAt([
    Node('Outer', 12, TAtlasOutlineCategory.Routine, 30, 40, -1),
    Node('Inner', 12, TAtlasOutlineCategory.Routine, 30, 35, -1),
    Node('Late', 12, TAtlasOutlineCategory.Routine, 30, 38, -1)], 33, mFirst, mLast));
  Assert.AreEqual(30, mFirst);
  Assert.AreEqual(35, mLast, 'kürzestes Ende, unabhängig von der Reihenfolge');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasMinimapPlanTests);

end.
