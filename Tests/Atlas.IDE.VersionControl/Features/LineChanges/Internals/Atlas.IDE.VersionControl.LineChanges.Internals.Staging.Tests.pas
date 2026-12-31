unit Atlas.IDE.VersionControl.LineChanges.Internals.Staging.Tests;

// Block stagen (#898): Patch eines Blocks gegenüber dem Staging-Bereich in dessen Kodierung und Zeilenenden, und
// welche Blöcke schon ganz im Staging-Bereich stehen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasHunkStagingTests = class
  public
    /// <summary>Nur der gewählte Block kommt in den Patch, nicht der zweite.</summary>
    [Test]
    procedure PatchHoldsOnlyTheBlock;
    /// <summary>Große Unit, eine Änderung oben und eine weit unten: Der Patch des unteren Blocks bringt nur
    /// ihn.</summary>
    [Test]
    procedure PatchOfLargeUnitHoldsOnlyTheBlock;
    /// <summary>Staging-Bereich noch ohne Umbruch (leer nach „git add -N“, eine Zeile): Neue Zeilen bekommen den
    /// Umbruch des Puffers.</summary>
    [Test]
    procedure IndexWithoutLineBreakTakesThatOfTheBuffer;
    /// <summary>CRLF im Staging-Bereich bleibt CRLF, auch in den neuen Zeilen.</summary>
    [Test]
    procedure PatchKeepsLineBreaksOfTheIndex;
    /// <summary>UTF-8 mit BOM: Die erste Zeile trägt das BOM, sonst passt sie nicht.</summary>
    [Test]
    procedure PatchKeepsTheBom;
    /// <summary>ANSI-Datei: Umlaute stehen im Patch in ihrer Codepage.</summary>
    [Test]
    procedure PatchUsesTheCodePageOfTheIndex;
    /// <summary>Zeichen, das die Codepage nicht kennt: kein Patch statt „?“ im Staging-Bereich.</summary>
    [Test]
    procedure UnknownCharacterGivesNoPatch;
    /// <summary>Ohne Umbruch am Dateiende steht der Vermerk, den git erwartet.</summary>
    [Test]
    procedure MissingLastLineBreakIsMarked;
    /// <summary>Entfernter Umbruch am Dateiende.</summary>
    [Test]
    procedure RemovedLastLineBreakIsStaged;
    /// <summary>Letzte Zeilen gelöscht, die neue letzte hat keinen Umbruch mehr.</summary>
    [Test]
    procedure DeletedEndLosesTheLastLineBreak;
    /// <summary>CR LF und LF gemischt: Unberührte Zeilen behalten ihren Umbruch.</summary>
    [Test]
    procedure OtherLinesKeepTheirBreaks;
    /// <summary>Gestaged ist mehr als der Block: kein Patch.</summary>
    [Test]
    procedure MixedPlaceGivesNoPatch;
    /// <summary>Gelöschte und hinzugefügte Zeilen.</summary>
    [Test]
    procedure PatchOfDeletedAndAddedBlock;
    /// <summary>Block steht schon im Staging-Bereich: nichts zu tun.</summary>
    [Test]
    procedure StagedBlockGivesNothing;
    /// <summary>Teil des Blocks schon gestaged: Der Patch bringt nur den Rest.</summary>
    [Test]
    procedure PartlyStagedBlockBringsTheRest;
    /// <summary>Je Block, ob er ganz im Staging-Bereich steht.</summary>
    [Test]
    procedure StagedFlags;
    /// <summary>Gelöschter Block im Staging-Bereich.</summary>
    [Test]
    procedure StagedDeletion;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Editor.LineChanges,
  Atlas.IDE.VersionControl.LineChanges.Internals.Staging;

const
  cPath = 'src/A.pas';
  cHeader = '--- a/src/A.pas'#10'+++ b/src/A.pas'#10;
  /// <summary>Codepage der ANSI-Datei.</summary>
  cAnsi = 1252;

// Stand der Basis und ohne eigene Änderung auch des Staging-Bereichs.
function Base: TArray<string>;
begin
  Result := ['a', 'b', 'c', 'd', 'e', 'f', 'g', 'h', 'i', 'j', ''];
end;

// Base mit anderem Text in der zweiten und der neunten Zeile.
function Edited: TArray<string>;
begin
  Result := Base;
  Result[1] := 'B';
  Result[8] := 'I';
end;

function DiffOf(const ABase, ANew: TArray<string>): TAtlasLineDiff;
begin
  Result := Default(TAtlasLineDiff);
  Result.Old := ABase;
  Result.New := ANew;
  Result.Changes := TAtlasLineChanges.Compute(ABase, ANew);
end;

function Utf8(const ALines: TArray<string>; const ALineBreak: string): TBytes;
begin
  Result := TEncoding.UTF8.GetBytes(string.Join(ALineBreak, ALines));
end;

// Patch des ersten Blocks zwischen ABase und ANew gegenüber der ANSI-Datei mit den Zeilen von ABase.
function AnsiPatch(const ABase, ANew: TArray<string>; AExpected: TAtlasStageFit): TBytes;
var
  mAnsi: TEncoding;
begin
  mAnsi := TEncoding.GetEncoding(cAnsi);
  try
    Assert.AreEqual<TAtlasStageFit>(AExpected, TAtlasHunkStaging.Patch(cPath,
      mAnsi.GetBytes(string.Join(#10, ABase)), cAnsi, DiffOf(ABase, ANew), 0, Result));
  finally
    mAnsi.Free;
  end;
end;

// Patch des Blocks AIndex zwischen ABase und ANew gegenüber AStaged; leer ohne.
function PatchOf(const AStaged: TBytes; const ABase, ANew: TArray<string>; AIndex: Integer;
  AExpected: TAtlasStageFit): TBytes;
var
  mFit: TAtlasStageFit;
begin
  mFit := TAtlasHunkStaging.Patch(cPath, AStaged, 0, DiffOf(ABase, ANew), AIndex, Result);
  Assert.AreEqual<TAtlasStageFit>(AExpected, mFit);
end;

procedure CheckPatch(const AExpected: string; const APatch: TBytes);
begin
  Assert.AreEqual(cHeader + AExpected, TEncoding.UTF8.GetString(APatch), False);
end;

{ TAtlasHunkStagingTests }

procedure TAtlasHunkStagingTests.PatchHoldsOnlyTheBlock;
begin
  CheckPatch('@@ -1,5 +1,5 @@'#10' a'#10'-b'#10'+B'#10' c'#10' d'#10' e'#10,
    PatchOf(Utf8(Base, #10), Base, Edited, 0, TAtlasStageFit.Ready));
  CheckPatch('@@ -6,5 +6,5 @@'#10' f'#10' g'#10' h'#10'-i'#10'+I'#10' j'#10,
    PatchOf(Utf8(Base, #10), Base, Edited, 1, TAtlasStageFit.Ready));
end;

procedure TAtlasHunkStagingTests.PatchOfLargeUnitHoldsOnlyTheBlock;
const
  cCount = 4500;
  cFirst = 9;
  cLast = 4399;
var
  mBase, mNew: TArray<string>;
  mIndex: Integer;
begin
  mBase := nil;
  SetLength(mBase, cCount);
  for mIndex := 0 to cCount - 1 do
  begin
    mBase[mIndex] := 'L' + IntToStr(mIndex + 1);
  end;
  mNew := Copy(mBase);
  mNew[cFirst] := 'oben';
  mNew[cLast] := 'unten';
  CheckPatch('@@ -4397,7 +4397,7 @@'#10' L4397'#10' L4398'#10' L4399'#10'-L4400'#10'+unten'#10' L4401'#10' L4402'#10 +
    ' L4403'#10, PatchOf(Utf8(mBase, #10), mBase, mNew, 1, TAtlasStageFit.Ready));
end;

procedure TAtlasHunkStagingTests.IndexWithoutLineBreakTakesThatOfTheBuffer;
var
  mDiff: TAtlasLineDiff;
  mPatch: TBytes;
begin
  mDiff := DiffOf([''], ['a', 'b', '']);
  mDiff.LineBreak := #13#10;
  Assert.AreEqual<TAtlasStageFit>(TAtlasStageFit.Ready, TAtlasHunkStaging.Patch(cPath, nil, 0, mDiff, 0, mPatch));
  CheckPatch('@@ -0,0 +1,2 @@'#10'+a'#13#10'+b'#13#10, mPatch);
  // Hat der Staging-Bereich Umbrüche, gelten seine.
  mDiff := DiffOf(['a', ''], ['a', 'b', '']);
  mDiff.LineBreak := #13#10;
  Assert.AreEqual<TAtlasStageFit>(TAtlasStageFit.Ready,
    TAtlasHunkStaging.Patch(cPath, Utf8(['a', ''], #10), 0, mDiff, 0, mPatch));
  CheckPatch('@@ -1 +1,2 @@'#10' a'#10'+b'#10, mPatch);
end;

procedure TAtlasHunkStagingTests.PatchKeepsLineBreaksOfTheIndex;
begin
  CheckPatch('@@ -1,5 +1,5 @@'#10' a'#13#10'-b'#13#10'+B'#13#10' c'#13#10' d'#13#10' e'#13#10,
    PatchOf(Utf8(Base, #13#10), Base, Edited, 0, TAtlasStageFit.Ready));
end;

procedure TAtlasHunkStagingTests.PatchKeepsTheBom;
const
  cBom: array[0..2] of Byte = ($EF, $BB, $BF);
var
  mStaged, mPatch, mPrefix: TBytes;
begin
  SetLength(mPrefix, Length(cBom));
  Move(cBom[0], mPrefix[0], Length(cBom));
  mStaged := mPrefix + Utf8(Base, #10);
  mPatch := PatchOf(mStaged, Base, Edited, 0, TAtlasStageFit.Ready);
  CheckPatch('@@ -1,5 +1,5 @@'#10' ' + #$FEFF + 'a'#10'-b'#10'+B'#10' c'#10' d'#10' e'#10, mPatch);
end;

procedure TAtlasHunkStagingTests.PatchUsesTheCodePageOfTheIndex;
const
  cExpected = cHeader + '@@ -1,2 +1,2 @@'#10' #'#10'-b'#10'+#'#10;
var
  mPatch: TBytes;
  mIndex: Integer;
  mShown: string;
begin
  mPatch := AnsiPatch(['ä', 'b', ''], ['ä', 'ä', ''], TAtlasStageFit.Ready);
  mShown := '';
  for mIndex := 0 to High(mPatch) do
  begin
    // Ein Byte je Umlaut, gezeigt als #.
    if mPatch[mIndex] = $E4 then
    begin
      mShown := mShown + '#';
    end
    else
    begin
      mShown := mShown + Char(mPatch[mIndex]);
    end;
  end;
  Assert.AreEqual(cExpected, mShown, False);
end;

procedure TAtlasHunkStagingTests.UnknownCharacterGivesNoPatch;
begin
  Assert.AreEqual(0, Integer(Length(AnsiPatch(['ä', 'b', ''], ['ä', #$2192, ''], TAtlasStageFit.Unencodable))));
end;

procedure TAtlasHunkStagingTests.MissingLastLineBreakIsMarked;
begin
  CheckPatch('@@ -1,2 +1,2 @@'#10' a'#10'-b'#10'\ No newline at end of file'#10'+B'#10,
    PatchOf(Utf8(['a', 'b'], #10), ['a', 'b'], ['a', 'B', ''], 0, TAtlasStageFit.Ready));
end;

procedure TAtlasHunkStagingTests.RemovedLastLineBreakIsStaged;
begin
  CheckPatch('@@ -1,2 +1,2 @@'#10' a'#10'-end.'#10'+end.'#10'\ No newline at end of file'#10,
    PatchOf(Utf8(['a', 'end.', ''], #10), ['a', 'end.', ''], ['a', 'end.'], 0, TAtlasStageFit.Ready));
end;

procedure TAtlasHunkStagingTests.DeletedEndLosesTheLastLineBreak;
begin
  CheckPatch('@@ -1,2 +1 @@'#10'-a'#13#10'-b'#13#10'+a'#10'\ No newline at end of file'#10,
    PatchOf(Utf8(['a', 'b', ''], #13#10), ['a', 'b', ''], ['a'], 0, TAtlasStageFit.Ready));
end;

procedure TAtlasHunkStagingTests.OtherLinesKeepTheirBreaks;
begin
  CheckPatch('@@ -1,4 +1,4 @@'#10' a'#13#10' b'#10'-c'#13#10'+C'#13#10' d'#13#10,
    PatchOf(TEncoding.UTF8.GetBytes('a'#13#10'b'#10'c'#13#10'd'#13#10), ['a', 'b', 'c', 'd', ''],
    ['a', 'b', 'C', 'd', ''], 0, TAtlasStageFit.Ready));
end;

procedure TAtlasHunkStagingTests.MixedPlaceGivesNoPatch;
begin
  Assert.AreEqual(0, Integer(Length(PatchOf(Utf8(['A', 'B', 'c', ''], #10), ['a', 'b', 'c', ''],
    ['x', 'b', 'c', ''], 0, TAtlasStageFit.Mixed))));
end;

procedure TAtlasHunkStagingTests.PatchOfDeletedAndAddedBlock;
begin
  CheckPatch('@@ -1,3 +1,2 @@'#10' a'#10'-b'#10' c'#10,
    PatchOf(Utf8(['a', 'b', 'c', ''], #10), ['a', 'b', 'c', ''], ['a', 'c', ''], 0, TAtlasStageFit.Ready));
  CheckPatch('@@ -1,2 +1,3 @@'#10' a'#10'+x'#10' b'#10,
    PatchOf(Utf8(['a', 'b', ''], #10), ['a', 'b', ''], ['a', 'x', 'b', ''], 0, TAtlasStageFit.Ready));
end;

procedure TAtlasHunkStagingTests.StagedBlockGivesNothing;
var
  mStaged: TArray<string>;
begin
  mStaged := Base;
  mStaged[1] := 'B';
  Assert.AreEqual(0, Integer(Length(PatchOf(Utf8(mStaged, #10), Base, Edited, 0, TAtlasStageFit.UpToDate))));
end;

procedure TAtlasHunkStagingTests.PartlyStagedBlockBringsTheRest;
begin
  CheckPatch('@@ -1,3 +1,3 @@'#10' a'#10' B'#10'-c'#10'+C'#10,
    PatchOf(Utf8(['a', 'B', 'c', ''], #10), ['a', 'b', 'c', ''], ['a', 'B', 'C', ''], 0, TAtlasStageFit.Ready));
end;

procedure TAtlasHunkStagingTests.StagedFlags;
var
  mStaged: TArray<string>;
  mFlags: TArray<Boolean>;
begin
  mStaged := Base;
  mStaged[1] := 'B';
  mFlags := TAtlasHunkStaging.StagedFlags(DiffOf(Base, Edited), mStaged);
  Assert.AreEqual(2, Integer(Length(mFlags)));
  Assert.IsTrue(mFlags[0]);
  Assert.IsFalse(mFlags[1]);
end;

procedure TAtlasHunkStagingTests.StagedDeletion;
var
  mNew: TArray<string>;
  mFlags: TArray<Boolean>;
begin
  mNew := ['a', 'c', 'd', 'e', 'f', 'g', 'h', 'i', 'j', ''];
  mFlags := TAtlasHunkStaging.StagedFlags(DiffOf(Base, mNew), mNew);
  Assert.IsTrue(mFlags[0], 'gelöscht im Staging-Bereich');
  mFlags := TAtlasHunkStaging.StagedFlags(DiffOf(Base, mNew), Base);
  Assert.IsFalse(mFlags[0], 'noch da');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasHunkStagingTests);

end.
