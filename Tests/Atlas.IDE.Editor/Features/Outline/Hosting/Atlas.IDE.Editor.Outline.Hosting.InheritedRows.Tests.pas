unit Atlas.IDE.Editor.Outline.Hosting.InheritedRows.Tests;

// Zeilen der geerbten Mitglieder (#2581): Gruppen unter dem Typ nach seinen eigenen Mitgliedern, abstrakte offene
// zuerst, überschriebene gekennzeichnet, Bibliotheken zugeklappt, abgebrochene Kette, nur unter den genannten Typen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasOutlineInheritedRowsTests = class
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
    procedure OnlyBelowGivenTypes;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Outline.Model,
  Atlas.IDE.Editor.Outline.Contract.Ancestors,
  Atlas.IDE.Editor.Outline.Hosting.ExtraRows,
  Atlas.IDE.Editor.Outline.Hosting.InheritedRows,
  Atlas.IDE.Editor.Outline.Hosting.Texts,
  Atlas.IDE.Editor.Outline.TestSupport,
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
  Assert.IsTrue(OutlinePlans.Inheritance.FromJson('TKind', AText, mItem));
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
  for mRow in TAtlasOutlineInheritedRows.Build(mNodes, TAtlasOutline.Rows(mNodes, TAtlasOutlineFilter.All,
    TAtlasOutlineSort.Source), [TOutlineTest.Find(mNodes, 'TKind')], InheritedOf(AText), AExtras) do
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

{ TAtlasOutlineInheritedRowsTests }

procedure TAtlasOutlineInheritedRowsTests.GroupsAfterOwnMembers;
var
  mExtras: TAtlasOutlineExtraRows;
  mText: string;
begin
  mText := RowsText(cAnswer, mExtras);
  Assert.Contains(mText, '| TKind|  Zeichnen|  ' + GroupText('TBasis') + '|', False);
  Assert.Contains(mText, '|  ' + GroupText('TComponent') + '|   # Loaded| TPunkt|', False);
end;

procedure TAtlasOutlineInheritedRowsTests.OpenAbstractFirst;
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

procedure TAtlasOutlineInheritedRowsTests.LibraryStartsCollapsed;
var
  mExtras: TAtlasOutlineExtraRows;
begin
  RowsText(cAnswer, mExtras);
  Assert.IsFalse(mExtras[0].StartsCollapsed);
  Assert.IsTrue(mExtras[4].StartsCollapsed);
  Assert.Contains(mExtras[4].Detail, 'System.Classes', False);
  Assert.AreNotEqual(mExtras[0].Path, mExtras[4].Path);
end;

procedure TAtlasOutlineInheritedRowsTests.MissingAncestorRow;
var
  mExtras: TAtlasOutlineExtraRows;
  mText: string;
begin
  mText := RowsText('{"found": true, "missing": "TUnbekannt", "ancestors": []}', mExtras);
  Assert.Contains(mText, '|  ' + TAtlasOutlineWindowStrings.Fmt(TAtlasOutlineWindowTextId.OutlineInheritedMissing,
    ['TUnbekannt']) + '|', False);
  Assert.AreEqual(Ord(TAtlasOutlineExtraStyle.Missing), Ord(mExtras[0].Style));
end;

procedure TAtlasOutlineInheritedRowsTests.OnlyBelowGivenTypes;
var
  mNodes: TAtlasOutlineNodes;
  mRows: TArray<TAtlasOutlineRow>;
  mExtras: TAtlasOutlineExtraRows;
begin
  mNodes := TOutlineTest.NodesOf(cCode);
  mRows := TAtlasOutline.Rows(mNodes, TAtlasOutlineFilter.All, TAtlasOutlineSort.Source);
  Assert.AreEqual(Integer(Length(mRows)), Integer(Length(TAtlasOutlineInheritedRows.Build(mNodes, mRows, nil,
    InheritedOf(cAnswer), mExtras))));
  Assert.AreEqual(0, Integer(Length(mExtras)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasOutlineInheritedRowsTests);

end.
