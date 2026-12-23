unit Atlas.Common.History.StructuredRenames.Tests;

// Durchweg ersetzte Bezeichner: zwischen zwei Texten und zwischen den Teilen zweier Stände.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TStructuredRenamesTests = class
  private
    /// <summary>Was zwischen AOld und ANew nur umbenannt ist: „FA&gt;FB 2“, mit Komma getrennt.</summary>
    function Between(const AOld, ANew: string): string;
    /// <summary>Was an den Teilen einer Klasse mit den Mitgliedern AOld bzw. ANew und den Zeilen AOldBodies bzw.
    /// ANewBodies nur umbenannt ist: „Name: FA&gt;FB 1“, mit Semikolon getrennt.</summary>
    function Renamed(const AOld, AOldBodies, ANew, ANewBodies: TArray<string>): string;
  public
    [Test]
    procedure EveryPlaceIsReplaced;
    /// <summary>Bleibt der alte Name stehen, gab es den neuen schon oder ist etwas anderes geändert, ist es keine.
    /// </summary>
    [Test]
    procedure OtherChangesAreNoRename;
    [Test]
    procedure SeveralNamesAtOnce;
    [Test]
    procedure CommentsMayFollow;
    /// <summary>Zwei gleich gebaute Felder auf einmal: Der Rumpf sagt, welches welches ist.</summary>
    [Test]
    procedure UseTellsFieldsApart;
    /// <summary>Ein Feld, das sonst nirgends steht, gilt nur dann als umbenannt, wenn im Typ alles andere passt.
    /// </summary>
    [Test]
    procedure UnusedFieldOnlyWhenAlone;
    /// <summary>Ein ausgetauschter Bezeichner, dessen Deklaration geblieben ist, ist keine Umbenennung.</summary>
    [Test]
    procedure DeclarationHasToFollow;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.History.ComparedStands,
  Atlas.Common.History.StructuredRenames;

/// <summary>„FA&gt;FB 2“ je Umbenennung.</summary>
function TextOf(const ARenames: TArray<TIdentifierRename>): string;
var
  mRename: TIdentifierRename;
  mLines: TArray<string>;
begin
  mLines := nil;
  for mRename in ARenames do
  begin
    mLines := mLines + [Format('%s>%s %d', [mRename.OldName, mRename.NewName, mRename.Places])];
  end;
  Result := string.Join(', ', mLines);
end;

/// <summary>Klasse T mit den Mitgliedern AMembers und den Zeilen ABodies hinter implementation.</summary>
function UnitOf(const AMembers, ABodies: TArray<string>): string;
begin
  Result := string.Join(#10, TArray<string>.Create('unit U;', 'interface', 'type', '  T = class') + AMembers +
    TArray<string>.Create('  end;', 'implementation') + ABodies + TArray<string>.Create('end.'));
end;

{ TStructuredRenamesTests }

function TStructuredRenamesTests.Between(const AOld, ANew: string): string;
begin
  Result := TextOf(TIdentifierRename.Between(AOld, ANew));
end;

function TStructuredRenamesTests.Renamed(const AOld, AOldBodies, ANew, ANewBodies: TArray<string>): string;
var
  mStands: TComparedStands;
  mIndex: Integer;
  mText: string;
  mLines: TArray<string>;
begin
  mLines := nil;
  mStands := TComparedStands.Create(UnitOf(AOld, AOldBodies), UnitOf(ANew, ANewBodies));
  try
    Assert.IsTrue(mStands.Parsed);
    for mIndex := 0 to High(mStands.New.Parts) do
    begin
      mText := TextOf(mStands.Renames.OnlyRenamed(mIndex));
      if mText <> '' then
      begin
        mLines := mLines + [mStands.New.Parts[mIndex].Name + ': ' + mText];
      end;
    end;
  finally
    mStands.Free;
  end;
  Result := string.Join('; ', mLines);
end;

procedure TStructuredRenamesTests.EveryPlaceIsReplaced;
begin
  Assert.AreEqual('FA>FB 3', Between('if FA > 0 then FA := fa;', 'if FB > 0 then FB := FB;'));
  Assert.AreEqual('', Between('FA := 1;', 'FA := 1;'));
end;

procedure TStructuredRenamesTests.OtherChangesAreNoRename;
begin
  Assert.AreEqual('', Between('FA := FA;', 'FB := FA;'), 'nicht überall');
  Assert.AreEqual('', Between('FA := FB;', 'FB := FB;'), 'den neuen gab es schon');
  Assert.AreEqual('', Between('A := B;', 'B := A;'), 'vertauscht');
  Assert.AreEqual('', Between('A := B;', 'C := C;'), 'zwei werden eins');
  Assert.AreEqual('', Between('FA := 1;', 'FB := 2;'));
  Assert.AreEqual('', Between('FA := 1;', 'FB := 1; Run;'));
  Assert.AreEqual('', Between('FA := 1;', 'fa := 1;'), 'nur die Schreibweise');
end;

procedure TStructuredRenamesTests.SeveralNamesAtOnce;
begin
  Assert.AreEqual('A>C 2, B>D 1', Between('A := A + B;', 'C := C + D;'));
end;

procedure TStructuredRenamesTests.CommentsMayFollow;
begin
  Assert.AreEqual('FA>FB 1', Between('FA := 1; // FA', 'FB := 1; // FB'));
  Assert.AreEqual('FA>FB 1', Between('FA := 1; // FA', 'FB := 1; // FA'));
  Assert.AreEqual('', Between('FA := 1; // FA', 'FB := 1; // Summe'));
end;

procedure TStructuredRenamesTests.UseTellsFieldsApart;
begin
  Assert.AreEqual('FY: FB>FY 1; FX: FA>FX 1; Run: FA>FX 1, FB>FY 1',
    Renamed(['    FA: Integer;', '    FB: Integer;', '    procedure Run;'],
    ['procedure T.Run;', 'begin', '  FA := FB;', 'end;'],
    ['    FY: Integer;', '    FX: Integer;', '    procedure Run;'],
    ['procedure T.Run;', 'begin', '  FX := FY;', 'end;']));
end;

procedure TStructuredRenamesTests.UnusedFieldOnlyWhenAlone;
begin
  Assert.AreEqual('FB: FA>FB 1', Renamed(['    FA: Integer;', '    FC: string;'], [], ['    FB: Integer;',
    '    FC: string;'], []));
  Assert.AreEqual('', Renamed(['    FA: Integer;'], [], ['    FB: Integer;', '    FC: Integer;'], []));
  Assert.AreEqual('', Renamed(['    FA: Integer;'], [], ['    FB: string;'], []));
end;

procedure TStructuredRenamesTests.DeclarationHasToFollow;
begin
  Assert.AreEqual('', Renamed(['    FA, FB: Integer;', '    procedure Run;'],
    ['procedure T.Run;', 'begin', '  FA := 1;', 'end;'], ['    FA, FB: Integer;', '    procedure Run;'],
    ['procedure T.Run;', 'begin', '  FB := 1;', 'end;']));
  Assert.AreEqual('Run: mA>mB 2', Renamed(['    procedure Run;'],
    ['procedure T.Run;', 'var', '  mA: Integer;', 'begin', '  mA := 1;', 'end;'], ['    procedure Run;'],
    ['procedure T.Run;', 'var', '  mB: Integer;', 'begin', '  mB := 1;', 'end;']), 'eigene Variable');
end;

initialization
  TDUnitX.RegisterTestFixture(TStructuredRenamesTests);

end.
