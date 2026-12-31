unit Atlas.IDE.Editor.Outline.Hosting.InheritedPlan.Tests;

// Geerbte Mitglieder in der Gliederung (#2581): Gruppen unter dem Typ nach seinen eigenen Mitgliedern,
// abstrakte offene zuerst, überschriebene gekennzeichnet, Bibliotheken zugeklappt, abgebrochene Kette, Antwort
// des Servers, Deklaration und Stelle für „Überschreiben“.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasOutlineInheritedPlanTests = class
  public
    [Test]
    procedure GroupsAfterOwnMembers;
    [Test]
    procedure OpenAbstractFirst;
    [Test]
    procedure LibraryStartsCollapsed;
    [Test]
    procedure MissingAncestorRow;
    [Test]
    procedure ReadsServerAnswer;
    [Test]
    procedure TypesOfClassesAndInterfaces;
    [Test]
    procedure OverrideDeclarationKeepsOverload;
    [Test]
    procedure OverrideEditBeforeEnd;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Outline.Model,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.IDE.Editor.Outline.Hosting.ExtraRows,
  Atlas.IDE.Editor.Outline.Hosting.InheritedPlan,
  Atlas.IDE.Editor.Outline.Hosting.Texts,
  Atlas.Plugin.Outline.TestSupport;

const
  cCode =
    'unit U;'#13#10 +
    'interface'#13#10 +
    'type'#13#10 +
    '  TKind = class(TBasis)'#13#10 +
    '  protected'#13#10 +
    '    procedure Zeichnen; override;'#13#10 +
    '  end;'#13#10 +
    '  TPunkt = record'#13#10 +
    '    X: Integer;'#13#10 +
    '  end;'#13#10 +
    '  IKind = interface(IBasis)'#13#10 +
    '  end;'#13#10 +
    'implementation'#13#10 +
    'procedure TKind.Zeichnen;'#13#10'begin'#13#10'end;'#13#10 +
    'end.';
  cAnswer = '{"found": true, "missing": "", "ancestors": [' +
    '{"name": "TBasis", "unit": "Basis", "uri": "file:///C:/P/Basis.pas", "depth": 1, "library": false,' +
    ' "members": [' +
    '{"name": "Speichern", "kind": "method", "visibility": "public", "signature": "procedure Speichern;",' +
    ' "uri": "file:///C:/P/Basis.pas", "line": 7, "character": 14, "abstract": false, "overridden": false},' +
    '{"name": "Zeichnen", "kind": "method", "visibility": "protected",' +
    ' "signature": "procedure Zeichnen; virtual;", "uri": "file:///C:/P/Basis.pas", "line": 8, "character": 14,' +
    ' "abstract": false, "overridden": true},' +
    '{"name": "Laden", "kind": "method", "visibility": "protected",' +
    ' "signature": "procedure Laden(A: Integer; B: string); virtual; abstract;", "uri": "file:///C:/P/Basis.pas",' +
    ' "line": 9, "character": 14, "abstract": true, "overridden": false}]},' +
    '{"name": "TComponent", "unit": "System.Classes", "uri": "file:///C:/RTL/System.Classes.pas", "depth": 2,' +
    ' "library": true, "members": [{"name": "Loaded", "kind": "method", "visibility": "protected",' +
    ' "signature": "procedure Loaded; virtual;", "uri": "file:///C:/RTL/System.Classes.pas", "line": 3,' +
    ' "character": 14, "abstract": false, "overridden": false}]}]}';

function InheritedOf(const AText: string): TAtlasOutlineInheritedSet;
var
  mItem: TAtlasOutlineInherited;
begin
  Assert.IsTrue(TAtlasOutlineInheritedPlan.FromJson('TKind', AText, mItem));
  Result := [mItem];
end;

/// <summary>Zeilen als Text: Einrückung je Tiefe, geerbte mit ihrem Text, Detail in Klammern.</summary>
function RowsText(const AText: string; out AExtras: TAtlasOutlineExtraRows): string;
var
  mNodes: TAtlasOutlineNodes;
  mRow: TAtlasOutlineRow;
begin
  mNodes := TOutlineTest.NodesOf(cCode);
  Result := '';
  for mRow in TAtlasOutlineInheritedPlan.Rows(mNodes, TAtlasOutline.Rows(mNodes, TAtlasOutlineFilter.All,
    TAtlasOutlineSort.Source), InheritedOf(AText), AExtras) do
  begin
    Result := Result + StringOfChar(' ', mRow.Depth);
    if mRow.Kind = TAtlasOutlineRowKind.Extra then
    begin
      Result := Result + AExtras[mRow.Extra].Text;
    end
    else
    begin
      Result := Result + mNodes[mRow.Node].Name;
    end;
    Result := Result + '|';
  end;
end;

function GroupText(const AName: string): string;
begin
  Result := TAtlasOutlineWindowStrings.Fmt(TAtlasOutlineWindowTextId.OutlineInheritedFrom, [AName]);
end;

{ TAtlasOutlineInheritedPlanTests }

procedure TAtlasOutlineInheritedPlanTests.GroupsAfterOwnMembers;
var
  mExtras: TAtlasOutlineExtraRows;
  mText: string;
begin
  mText := RowsText(cAnswer, mExtras);
  Assert.Contains(mText, '| TKind|  Zeichnen|  ' + GroupText('TBasis') + '|', False);
  Assert.Contains(mText, '|  ' + GroupText('TComponent') + '|   # Loaded| TPunkt|', False);
end;

procedure TAtlasOutlineInheritedPlanTests.OpenAbstractFirst;
var
  mExtras: TAtlasOutlineExtraRows;
  mText: string;
begin
  mText := RowsText(cAnswer, mExtras);
  Assert.Contains(mText, GroupText('TBasis') + '|   # Laden|   + Speichern|   # Zeichnen|', False);
  Assert.AreEqual(Ord(TAtlasOutlineExtraStyle.Open), Ord(mExtras[1].Style));
  Assert.AreEqual(Ord(TAtlasOutlineExtraStyle.Member), Ord(mExtras[2].Style));
  Assert.AreEqual(Ord(TAtlasOutlineExtraStyle.Overridden), Ord(mExtras[3].Style));
  Assert.AreEqual('file:///C:/P/Basis.pas', mExtras[1].FileName);
  Assert.AreEqual(9, mExtras[1].Line);
end;

procedure TAtlasOutlineInheritedPlanTests.LibraryStartsCollapsed;
var
  mExtras: TAtlasOutlineExtraRows;
begin
  RowsText(cAnswer, mExtras);
  Assert.IsFalse(mExtras[0].StartsCollapsed);
  Assert.IsTrue(mExtras[4].StartsCollapsed);
  Assert.Contains(mExtras[4].Detail, 'System.Classes', False);
  Assert.AreNotEqual(mExtras[0].Path, mExtras[4].Path);
end;

procedure TAtlasOutlineInheritedPlanTests.MissingAncestorRow;
var
  mExtras: TAtlasOutlineExtraRows;
  mText: string;
begin
  mText := RowsText('{"found": true, "missing": "TUnbekannt", "ancestors": []}', mExtras);
  Assert.Contains(mText, '|  ' + TAtlasOutlineWindowStrings.Fmt(TAtlasOutlineWindowTextId.OutlineInheritedMissing,
    ['TUnbekannt']) + '|', False);
  Assert.AreEqual(Ord(TAtlasOutlineExtraStyle.Missing), Ord(mExtras[0].Style));
end;

procedure TAtlasOutlineInheritedPlanTests.ReadsServerAnswer;
var
  mItem: TAtlasOutlineInherited;
begin
  Assert.IsTrue(TAtlasOutlineInheritedPlan.FromJson('TKind', cAnswer, mItem));
  Assert.AreEqual('TKind', mItem.TypeName);
  Assert.AreEqual(2, Integer(Length(mItem.Ancestors)));
  Assert.AreEqual('Basis', mItem.Ancestors[0].UnitName);
  Assert.AreEqual(3, Integer(Length(mItem.Ancestors[0].Members)));
  Assert.IsTrue(mItem.Ancestors[0].Members[2].IsAbstract);
  Assert.IsTrue(mItem.Ancestors[1].Library_);
  Assert.IsFalse(TAtlasOutlineInheritedPlan.FromJson('TKind', '{"found": false}', mItem));
  Assert.IsFalse(TAtlasOutlineInheritedPlan.FromJson('TKind', '', mItem));
end;

procedure TAtlasOutlineInheritedPlanTests.TypesOfClassesAndInterfaces;
var
  mNodes: TAtlasOutlineNodes;
begin
  mNodes := TOutlineTest.NodesOf(cCode);
  Assert.AreEqual('TKind,IKind', TOutlineTest.NamesOf(mNodes, TAtlasOutlineInheritedPlan.TypesOf(mNodes)));
  Assert.AreEqual('TKind,IKind', string.Join(',', TAtlasOutlineInheritedPlan.TypeNames(mNodes)));
  // Der Server kennt den Typ ohne seine Typparameter.
  mNodes[TAtlasOutlineInheritedPlan.TypesOf(mNodes)[0]].Name := 'TKind<T>';
  Assert.AreEqual('TKind,IKind', string.Join(',', TAtlasOutlineInheritedPlan.TypeNames(mNodes)));
end;

procedure TAtlasOutlineInheritedPlanTests.OverrideDeclarationKeepsOverload;
begin
  Assert.AreEqual('procedure Laden(A: Integer; B: string); override;',
    TAtlasOutlineInheritedPlan.OverrideDeclaration('procedure Laden(A: Integer; B: string); virtual; abstract;'));
  Assert.AreEqual('function Wert: Integer; overload; override;',
    TAtlasOutlineInheritedPlan.OverrideDeclaration('function Wert: Integer; overload; virtual; abstract;'));
  Assert.AreEqual('procedure Laden; override;', TAtlasOutlineInheritedPlan.OverrideDeclaration('procedure Laden'));
end;

procedure TAtlasOutlineInheritedPlanTests.OverrideEditBeforeEnd;
var
  mNodes: TAtlasOutlineNodes;
  mExtras: TAtlasOutlineExtraRows;
  mEdit: TLspWorkspaceEdit;
  mLine: Integer;
begin
  mNodes := TOutlineTest.NodesOf(cCode);
  RowsText(cAnswer, mExtras);
  Assert.IsTrue(TAtlasOutlineInheritedPlan.OverrideEdit(mNodes, mExtras[1], 'C:\P\U.pas', cCode, mEdit, mLine));
  Assert.AreEqual(7, mLine);
  Assert.AreEqual('C:\P\U.pas', mEdit.Files[0].FileName);
  Assert.AreEqual(6, mEdit.Files[0].Edits[0].StartPos.Line);
  Assert.AreEqual(0, mEdit.Files[0].Edits[0].StartPos.Character);
  Assert.AreEqual('  protected'#13#10'    procedure Laden(A: Integer; B: string); override;'#13#10,
    mEdit.Files[0].Edits[0].NewText);
  mExtras[1].TypeNode := -1;
  Assert.IsFalse(TAtlasOutlineInheritedPlan.OverrideEdit(mNodes, mExtras[1], 'C:\P\U.pas', cCode, mEdit, mLine));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasOutlineInheritedPlanTests);

end.
