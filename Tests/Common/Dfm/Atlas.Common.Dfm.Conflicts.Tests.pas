/// <summary>Tests zu Konflikten in Formulardateien: Objektpfad, beteiligte Objekte, Lesbarkeit danach (#1892).</summary>
unit Atlas.Common.Dfm.Conflicts.Tests;

// Tests für Merge-Konflikte in Formulardateien, objektweise (#1892).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TDfmConflictsTests = class
  public
    [Test]
    procedure NamesEnclosingObjectPath;
    [Test]
    procedure SkipsCollectionItemsInPath;
    [Test]
    procedure ListsObjectsDeclaredInBlock;
    [Test]
    procedure ChecksFormAfterChoice;
    /// <summary>Der Formularleser nimmt je Block die eigene Fassung und meldet den Block an seiner ersten Marke
    /// statt der Folgefehler.</summary>
    [Test]
    procedure ParserReadsOwnVersion;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.ConflictMarkers.Contract,
  Atlas.Text.ConflictMarkers,
  Atlas.Common.Dfm.Conflicts,
  Atlas.Common.Dfm.Contract,
  Atlas.Common.Dfm.Parser;

const
  cForm = 'object Form1: TForm1'#13#10 +
    '  Caption = ''Test'''#13#10 +
    '  object Panel1: TPanel'#13#10 +
    '<<<<<<< .mine'#13#10 +
    '    Caption = ''Mine'''#13#10 +
    '    object Edit1: TEdit'#13#10 +
    '    end'#13#10 +
    '======='#13#10 +
    '    Caption = ''Other'''#13#10 +
    '    object Edit2: TEdit'#13#10 +
    '      object Inner: TLabel'#13#10 +
    '      end'#13#10 +
    '>>>>>>> .r12'#13#10 +
    '    object Button1: TButton'#13#10 +
    '    end'#13#10 +
    '  end'#13#10 +
    '  object Panel2: TPanel'#13#10 +
    '<<<<<<< .mine'#13#10 +
    '    Width = 100'#13#10 +
    '======='#13#10 +
    '    Width = 200'#13#10 +
    '>>>>>>> .r12'#13#10 +
    '  end'#13#10 +
    'end'#13#10;

function Joined(const AItems: TArray<string>): string;
begin
  Result := string.Join('|', AItems);
end;

{ TDfmConflictsTests }

procedure TDfmConflictsTests.NamesEnclosingObjectPath;
var
  mBlocks: TArray<TConflictBlock>;
begin
  mBlocks := TConflictMarkers.Find(cForm);
  Assert.AreEqual(2, Integer(Length(mBlocks)));
  Assert.AreEqual('Form1.Panel1', TDfmConflicts.OwnerPath(cForm, mBlocks[0]));
  Assert.AreEqual('Form1.Panel2', TDfmConflicts.OwnerPath(cForm, mBlocks[1]));
end;

procedure TDfmConflictsTests.SkipsCollectionItemsInPath;
const
  cItems = 'object Form1: TForm1'#10 +
    '  object Grid: TDBGrid'#10 +
    '    Columns = <'#10 +
    '      item'#10 +
    '        FieldName = ''A'''#10 +
    '      end'#10 +
    '      item'#10 +
    '        FieldName = ''B'''#10 +
    '      end>'#10 +
    '  end'#10 +
    '  inherited Frame1: TFrame1'#10 +
    '<<<<<<< HEAD'#10 +
    '    Left = 1'#10 +
    '======='#10 +
    '    Left = 2'#10 +
    '>>>>>>> x'#10 +
    '  end'#10 +
    'end'#10;
begin
  Assert.AreEqual('Form1.Frame1', TDfmConflicts.OwnerPath(cItems, TConflictMarkers.Find(cItems)[0]));
end;

procedure TDfmConflictsTests.ListsObjectsDeclaredInBlock;
begin
  Assert.AreEqual('Edit1|Edit2|Inner', Joined(TDfmConflicts.DeclaredObjects(TConflictMarkers.Find(cForm)[0])));
  Assert.AreEqual('', Joined(TDfmConflicts.DeclaredObjects(TConflictMarkers.Find(cForm)[1])));
end;

procedure TDfmConflictsTests.ChecksFormAfterChoice;
begin
  Assert.IsTrue(TDfmConflicts.ParsesAfter(cForm, TConflictChoice.Mine));
  // Andere und Beide: Edit2 bleibt offen, am Ende fehlt ein "end".
  Assert.IsFalse(TDfmConflicts.ParsesAfter(cForm, TConflictChoice.Theirs));
  Assert.IsFalse(TDfmConflicts.ParsesAfter(cForm, TConflictChoice.Both));
end;

procedure TDfmConflictsTests.ParserReadsOwnVersion;
var
  mDocument: TDfmDocument;
begin
  mDocument := TDfmParser.Parse(cForm);
  try
    Assert.IsNotNull(mDocument.Root.FindNamed('Edit1'));
    Assert.IsNull(mDocument.Root.FindNamed('Edit2'));
    Assert.AreEqual(2, Integer(Length(mDocument.Errors)));
    Assert.AreEqual(3, mDocument.Errors[0].Position.Line);
    Assert.AreEqual(17, mDocument.Errors[1].Position.Line);
    Assert.Contains(mDocument.Errors[0].Message, '.mine');
  finally
    mDocument.Free;
  end;
end;

end.
