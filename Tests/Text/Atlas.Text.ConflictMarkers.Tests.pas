unit Atlas.Text.ConflictMarkers.Tests;

// Tests für das Erkennen und Auflösen von Merge-Konfliktblöcken (#1892).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TConflictMarkersTests = class
  public
    [Test]
    procedure FindsGitTwoWayBlock;
    [Test]
    procedure FindsSvnThreeWayBlock;
    [Test]
    procedure KeepsLineEndingsWhenResolving;
    [Test]
    procedure ResolvesMineTheirsAndBoth;
    [Test]
    procedure ResolvesOneBlockOnly;
    [Test]
    procedure ReportsNestedAndOpenMarkersAsStray;
    [Test]
    procedure IgnoresLookalikeLines;
    /// <summary>"=======" in der eigenen Fassung vor der Basismarke ist Inhalt; getrennt wird erst danach.</summary>
    [Test]
    procedure SeparatorLineBeforeBaseIsContent;
    /// <summary>Zwei Trennmarken ohne Basis: kein Block, sondern lauter einzelne Marken.</summary>
    [Test]
    procedure AmbiguousSeparatorsAreStray;
    /// <summary>SVN hängt die Marken an eine letzte Zeile ohne Umbruch; auch ohne die Anfangsmarke gilt die Datei damit
    /// nicht als gelöst.</summary>
    [Test]
    procedure SvnMarkersAtLineEndAreStray;
    /// <summary>Marken, Basis und andere Fassung werden zu Leerzeichen; Länge und Zeilen bleiben.</summary>
    [Test]
    procedure OwnVersionBlanksMarkersAndTheirs;
    /// <summary>Ohne vollständigen Block bleibt der Text, wie er ist.</summary>
    [Test]
    procedure OwnVersionKeepsTextWithoutBlock;
    /// <summary>Zum Auflösen fallen nur ganze Zeilen weg: die Marken und was nicht gewählt ist.</summary>
    [Test]
    procedure RemovesWholeLinesPerChoice;
    /// <summary>Länge der letzten Marke mit und ohne Bezeichnung.</summary>
    [Test]
    procedure MeasuresTheEndMarker;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.ConflictMarkers.Contract,
  Atlas.Text.ConflictMarkers;

const
  cGit = 'unit A;'#10 +
    '<<<<<<< HEAD'#10 +
    'X := 1;'#10 +
    '======='#10 +
    'X := 2;'#10 +
    'Y := 3;'#10 +
    '>>>>>>> feature/x'#10 +
    'end.';
  cSvn = 'a'#13#10 +
    '<<<<<<< .mine'#13#10 +
    'mine'#13#10 +
    '||||||| .r4711'#13#10 +
    'base'#13#10 +
    '======='#13#10 +
    'theirs'#13#10 +
    '>>>>>>> .r4720'#13#10 +
    'b'#13#10;

function Joined(const AItems: TArray<string>): string;
begin
  Result := string.Join('|', AItems);
end;

function Numbers(const AItems: TArray<Integer>): string;
var
  mItem: Integer;
begin
  Result := '';
  for mItem in AItems do
  begin
    if Result <> '' then
    begin
      Result := Result + '|';
    end;
    Result := Result + IntToStr(mItem);
  end;
end;

{ TConflictMarkersTests }

procedure TConflictMarkersTests.FindsGitTwoWayBlock;
var
  mBlocks: TArray<TConflictBlock>;
begin
  mBlocks := TConflictMarkers.Find(cGit);
  Assert.AreEqual(1, Integer(Length(mBlocks)));
  Assert.AreEqual(1, mBlocks[0].StartLine);
  Assert.AreEqual(-1, mBlocks[0].BaseLine);
  Assert.AreEqual(3, mBlocks[0].SeparatorLine);
  Assert.AreEqual(6, mBlocks[0].EndLine);
  Assert.AreEqual('HEAD', mBlocks[0].MineLabel);
  Assert.AreEqual('feature/x', mBlocks[0].TheirsLabel);
  Assert.AreEqual('X := 1;', Joined(mBlocks[0].Mine));
  Assert.AreEqual('X := 2;|Y := 3;', Joined(mBlocks[0].Theirs));
  Assert.AreEqual(0, Integer(Length(mBlocks[0].Base)));
  Assert.IsTrue(TConflictMarkers.HasMarkers(cGit));
  Assert.IsFalse(TConflictMarkers.HasMarkers('unit A;'#10'end.'));
end;

procedure TConflictMarkersTests.FindsSvnThreeWayBlock;
var
  mBlocks: TArray<TConflictBlock>;
begin
  mBlocks := TConflictMarkers.Find(cSvn);
  Assert.AreEqual(1, Integer(Length(mBlocks)));
  Assert.AreEqual(3, mBlocks[0].BaseLine);
  Assert.AreEqual('.mine', mBlocks[0].MineLabel);
  Assert.AreEqual('.r4711', mBlocks[0].BaseLabel);
  Assert.AreEqual('.r4720', mBlocks[0].TheirsLabel);
  Assert.AreEqual('mine', Joined(mBlocks[0].Mine));
  Assert.AreEqual('base', Joined(mBlocks[0].Base));
  Assert.AreEqual('theirs', Joined(mBlocks[0].Theirs));
end;

procedure TConflictMarkersTests.KeepsLineEndingsWhenResolving;
begin
  Assert.AreEqual('a'#13#10'theirs'#13#10'b'#13#10,
    TConflictMarkers.ResolveAll(cSvn, TConflictChoice.Theirs));
end;

procedure TConflictMarkersTests.ResolvesMineTheirsAndBoth;
begin
  Assert.AreEqual('unit A;'#10'X := 1;'#10'end.', TConflictMarkers.ResolveAll(cGit, TConflictChoice.Mine));
  Assert.AreEqual('unit A;'#10'X := 2;'#10'Y := 3;'#10'end.',
    TConflictMarkers.ResolveAll(cGit, TConflictChoice.Theirs));
  Assert.AreEqual('unit A;'#10'X := 1;'#10'X := 2;'#10'Y := 3;'#10'end.',
    TConflictMarkers.ResolveAll(cGit, TConflictChoice.Both));
  // Beide ohne Basis auch bei Dreiwege.
  Assert.AreEqual('a'#13#10'mine'#13#10'theirs'#13#10'b'#13#10, TConflictMarkers.ResolveAll(cSvn, TConflictChoice.Both));
end;

procedure TConflictMarkersTests.ResolvesOneBlockOnly;
const
  cTwo = '<<<<<<< HEAD'#10'1'#10'======='#10'2'#10'>>>>>>> b'#10 +
    'middle'#10 +
    '<<<<<<< HEAD'#10'3'#10'======='#10'4'#10'>>>>>>> b'#10;
var
  mText: string;
begin
  mText := TConflictMarkers.Resolve(cTwo, 1, TConflictChoice.Theirs);
  Assert.AreEqual('<<<<<<< HEAD'#10'1'#10'======='#10'2'#10'>>>>>>> b'#10'middle'#10'4'#10, mText);
  Assert.AreEqual(1, Integer(Length(TConflictMarkers.Find(mText))));
  // Außerhalb: Text unverändert.
  Assert.AreEqual(cTwo, TConflictMarkers.Resolve(cTwo, 2, TConflictChoice.Mine));
end;

procedure TConflictMarkersTests.ReportsNestedAndOpenMarkersAsStray;
const
  cNested = '<<<<<<< HEAD'#10'a'#10'<<<<<<< HEAD'#10'b'#10'======='#10'c'#10'>>>>>>> x'#10;
  cOpen = 'a'#10'<<<<<<< HEAD'#10'b'#10'======='#10'c'#10;
begin
  // Der äußere Block ist nicht geschlossen und verschachtelt unzulässig; der innere ist gültig.
  Assert.AreEqual(1, Integer(Length(TConflictMarkers.Find(cNested))));
  Assert.AreEqual(2, TConflictMarkers.Find(cNested)[0].StartLine);
  Assert.AreEqual('0', Numbers(TConflictMarkers.StrayLines(cNested)));
  Assert.AreEqual(0, Integer(Length(TConflictMarkers.Find(cOpen))));
  Assert.AreEqual('1|3', Numbers(TConflictMarkers.StrayLines(cOpen)));
  Assert.IsTrue(TConflictMarkers.HasMarkers(cOpen));
end;

procedure TConflictMarkersTests.IgnoresLookalikeLines;
const
  cText = '// <<<<<<< HEAD'#10'<<<<<<<< eight'#10'=========='#10'  ======='#10'>>>>>>>x'#10 +
    'X := ''a>>>>>>> .r2'';'#10'// >>>>>>> feature'#10'Y := ''||||||| .r1''#10;'#10;
begin
  Assert.AreEqual(0, Integer(Length(TConflictMarkers.Find(cText))));
  Assert.AreEqual(0, Integer(Length(TConflictMarkers.StrayLines(cText))));
  Assert.IsFalse(TConflictMarkers.HasMarkers(cText));
end;

procedure TConflictMarkersTests.SeparatorLineBeforeBaseIsContent;
const
  cText = 'eins'#10'<<<<<<< ours'#10'ZWEI'#10'Changes'#10'======='#10'mehr'#10'||||||| base'#10'zwei'#10'======='#10 +
    'zwei F'#10'>>>>>>> theirs'#10'drei'#10;
begin
  Assert.AreEqual('eins'#10'zwei F'#10'drei'#10, TConflictMarkers.Resolve(cText, 0, TConflictChoice.Theirs));
  Assert.AreEqual('eins'#10'ZWEI'#10'Changes'#10'======='#10'mehr'#10'drei'#10,
    TConflictMarkers.Resolve(cText, 0, TConflictChoice.Mine));
  Assert.AreEqual('', Numbers(TConflictMarkers.StrayLines(cText)));
end;

procedure TConflictMarkersTests.AmbiguousSeparatorsAreStray;
const
  cText = 'eins'#10'<<<<<<< ours'#10'ZWEI'#10'======='#10'mehr'#10'======='#10'zwei F'#10'>>>>>>> theirs'#10'drei'#10;
begin
  Assert.AreEqual(0, Integer(Length(TConflictMarkers.Find(cText))));
  Assert.AreEqual('1|3|5|7', Numbers(TConflictMarkers.StrayLines(cText)));
  // Der nächste Block ist davon nicht betroffen.
  Assert.AreEqual(1, Integer(Length(TConflictMarkers.Find(cText + cGit))));
end;

procedure TConflictMarkersTests.SvnMarkersAtLineEndAreStray;
const
  cRest = 'zwei M||||||| .r1'#13#10'zwei======='#13#10'zwei F>>>>>>> .merge-right.r2'#13#10;
begin
  Assert.AreEqual('1|2|4', Numbers(TConflictMarkers.StrayLines('eins'#13#10'<<<<<<< .mine'#13#10 + cRest)));
  Assert.IsTrue(TConflictMarkers.HasMarkers(cRest));
  Assert.IsFalse(TConflictMarkers.HasMarkers('zwei M||||||| .r1'), 'ohne Endmarke');
end;

procedure TConflictMarkersTests.OwnVersionBlanksMarkersAndTheirs;
var
  mBlocks: TArray<TConflictBlock>;
begin
  Assert.AreEqual('unit A;'#10 + StringOfChar(' ', 12) + #10'X := 1;'#10 + StringOfChar(' ', 7) + #10 +
    StringOfChar(' ', 7) + #10 + StringOfChar(' ', 7) + #10 + StringOfChar(' ', 17) + #10'end.',
    TConflictMarkers.OwnVersion(cGit, mBlocks));
  Assert.AreEqual(1, Integer(Length(mBlocks)));
  // Dreiwege: auch die Basis entfällt; CRLF bleibt.
  Assert.AreEqual('a'#13#10 + StringOfChar(' ', 13) + #13#10'mine'#13#10 + StringOfChar(' ', 14) + #13#10 +
    StringOfChar(' ', 4) + #13#10 + StringOfChar(' ', 7) + #13#10 + StringOfChar(' ', 6) + #13#10 +
    StringOfChar(' ', 14) + #13#10'b'#13#10, TConflictMarkers.OwnVersion(cSvn, mBlocks));
end;

procedure TConflictMarkersTests.OwnVersionKeepsTextWithoutBlock;
const
  cOpen = 'a'#10'<<<<<<< HEAD'#10'b'#10;
var
  mBlocks: TArray<TConflictBlock>;
begin
  Assert.AreEqual('unit A;'#10'end.', TConflictMarkers.OwnVersion('unit A;'#10'end.', mBlocks));
  Assert.AreEqual(0, Integer(Length(mBlocks)));
  Assert.AreEqual(cOpen, TConflictMarkers.OwnVersion(cOpen, mBlocks));
  Assert.AreEqual(0, Integer(Length(mBlocks)));
end;

/// <summary>Zeilen zum Auflösen des ersten Blocks von AText als „First-Next“, mit | getrennt.</summary>
function Removed(const AText: string; AChoice: TConflictChoice): string;
var
  mLines: TConflictLines;
  mParts: TArray<string>;
begin
  mParts := nil;
  for mLines in TConflictMarkers.LinesToRemove(TConflictMarkers.Find(AText)[0], AChoice) do
  begin
    mParts := mParts + [Format('%d-%d', [mLines.First, mLines.Next])];
  end;
  Result := Joined(mParts);
end;

procedure TConflictMarkersTests.RemovesWholeLinesPerChoice;
begin
  Assert.AreEqual('1-2|3-7', Removed(cGit, TConflictChoice.Mine));
  Assert.AreEqual('1-4|6-7', Removed(cGit, TConflictChoice.Theirs));
  Assert.AreEqual('1-2|3-4|6-7', Removed(cGit, TConflictChoice.Both));
  // Dreiwege: Die Basis fällt immer weg.
  Assert.AreEqual('1-2|3-8', Removed(cSvn, TConflictChoice.Mine));
  Assert.AreEqual('1-6|7-8', Removed(cSvn, TConflictChoice.Theirs));
  Assert.AreEqual('1-2|3-6|7-8', Removed(cSvn, TConflictChoice.Both));
end;

procedure TConflictMarkersTests.MeasuresTheEndMarker;
begin
  Assert.AreEqual(Integer(Length('>>>>>>> feature/x')), TConflictMarkers.EndLength(TConflictMarkers.Find(cGit)[0]));
  Assert.AreEqual(Integer(Length('>>>>>>>')),
    TConflictMarkers.EndLength(TConflictMarkers.Find('<<<<<<<'#10'======='#10'>>>>>>>'#10)[0]));
end;

end.
