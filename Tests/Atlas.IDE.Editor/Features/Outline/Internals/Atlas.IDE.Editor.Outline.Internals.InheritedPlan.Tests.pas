unit Atlas.IDE.Editor.Outline.Internals.InheritedPlan.Tests;

// Geerbte Mitglieder in der Gliederung (#2581): Typen mit Vorfahren, Antwort des Servers, Deklaration und Stelle für
// „Überschreiben“.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasOutlineInheritedPlanTests = class
  public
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
  Atlas.Plugin.Lsp.Contract.WorkspaceEdits,
  Atlas.IDE.Editor.Outline.Contract.Ancestors,
  Atlas.IDE.Editor.Outline.Internals.InheritedPlan,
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

/// <summary>Der geprüfte Plan über seinen Vertrag.</summary>
function Plan: IAtlasOutlineInheritedPlan;
begin
  Result := TAtlasOutlineInheritedPlan.Create;
end;

{ TAtlasOutlineInheritedPlanTests }

procedure TAtlasOutlineInheritedPlanTests.ReadsServerAnswer;
var
  mItem: TAtlasOutlineInherited;
begin
  Assert.IsTrue(Plan.FromJson('TKind', cAnswer, mItem));
  Assert.AreEqual('TKind', mItem.TypeName);
  Assert.AreEqual(2, Integer(Length(mItem.Ancestors)));
  Assert.AreEqual('Basis', mItem.Ancestors[0].UnitName);
  Assert.AreEqual(3, Integer(Length(mItem.Ancestors[0].Members)));
  Assert.IsTrue(mItem.Ancestors[0].Members[2].IsAbstract);
  Assert.IsTrue(mItem.Ancestors[1].Library_);
  Assert.IsFalse(Plan.FromJson('TKind', '{"found": false}', mItem));
  Assert.IsFalse(Plan.FromJson('TKind', '', mItem));
end;

procedure TAtlasOutlineInheritedPlanTests.TypesOfClassesAndInterfaces;
var
  mNodes: TAtlasOutlineNodes;
begin
  mNodes := TOutlineTest.NodesOf(cCode);
  Assert.AreEqual('TKind,IKind', TOutlineTest.NamesOf(mNodes, Plan.TypesOf(mNodes)));
  Assert.AreEqual('TKind,IKind', string.Join(',', Plan.TypeNames(mNodes)));
  // Der Server kennt den Typ ohne seine Typparameter.
  mNodes[Plan.TypesOf(mNodes)[0]].Name := 'TKind<T>';
  Assert.AreEqual('TKind,IKind', string.Join(',', Plan.TypeNames(mNodes)));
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
  mTarget: TAtlasOutlineOverride;
  mEdit: TLspWorkspaceEdit;
  mLine: Integer;
begin
  mNodes := TOutlineTest.NodesOf(cCode);
  mTarget.TypeNode := TOutlineTest.Find(mNodes, 'TKind');
  mTarget.Signature := 'procedure Laden(A: Integer; B: string); virtual; abstract;';
  mTarget.Visibility := 'protected';
  Assert.IsTrue(Plan.OverrideEdit(mNodes, mTarget, 'C:\P\U.pas', cCode, mEdit, mLine));
  Assert.AreEqual(7, mLine);
  Assert.AreEqual('C:\P\U.pas', mEdit.Files[0].FileName);
  Assert.AreEqual(6, mEdit.Files[0].Edits[0].StartPos.Line);
  Assert.AreEqual(0, mEdit.Files[0].Edits[0].StartPos.Character);
  Assert.AreEqual('  protected'#13#10'    procedure Laden(A: Integer; B: string); override;'#13#10,
    mEdit.Files[0].Edits[0].NewText);
  // Puffer mit einfachem Zeilenvorschub: die Änderung ebenso.
  Assert.IsTrue(Plan.OverrideEdit(mNodes, mTarget, 'C:\P\U.pas', cCode.Replace(#13#10, #10), mEdit, mLine));
  Assert.AreEqual('  protected'#10'    procedure Laden(A: Integer; B: string); override;'#10,
    mEdit.Files[0].Edits[0].NewText);
  mTarget.TypeNode := -1;
  Assert.IsFalse(Plan.OverrideEdit(mNodes, mTarget, 'C:\P\U.pas', cCode, mEdit, mLine));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasOutlineInheritedPlanTests);

end.
