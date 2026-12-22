unit Atlas.Common.Documents.ConflictMarkers.Tests;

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
    /// <summary>Marken, Basis und andere Fassung werden zu Leerzeichen; Länge und Zeilen bleiben.</summary>
    [Test]
    procedure OwnVersionBlanksMarkersAndTheirs;
    /// <summary>Ohne vollständigen Block bleibt der Text, wie er ist.</summary>
    [Test]
    procedure OwnVersionKeepsTextWithoutBlock;
    /// <summary>Bereich vom Anfang der ersten bis zum Ende der letzten Marke.</summary>
    [Test]
    procedure RangeSpansWholeBlock;
    /// <summary>Die Änderungen für den Editor ergeben denselben Text wie Resolve.</summary>
    [Test]
    procedure EditsMatchResolve;
    /// <summary>Die Beschreibung nennt beide Bezeichnungen, ohne Bezeichnung die Seite.</summary>
    [Test]
    procedure DescribeNamesBothSides;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.TextChanges,
  Atlas.Common.Documents.ConflictMarkers;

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
  Assert.AreEqual(1, Length(mBlocks));
  Assert.AreEqual(1, mBlocks[0].StartLine);
  Assert.AreEqual(-1, mBlocks[0].BaseLine);
  Assert.AreEqual(3, mBlocks[0].SeparatorLine);
  Assert.AreEqual(6, mBlocks[0].EndLine);
  Assert.AreEqual('HEAD', mBlocks[0].MineLabel);
  Assert.AreEqual('feature/x', mBlocks[0].TheirsLabel);
  Assert.AreEqual('X := 1;', Joined(mBlocks[0].Mine));
  Assert.AreEqual('X := 2;|Y := 3;', Joined(mBlocks[0].Theirs));
  Assert.AreEqual(0, Length(mBlocks[0].Base));
  Assert.IsTrue(TConflictMarkers.HasMarkers(cGit));
  Assert.IsFalse(TConflictMarkers.HasMarkers('unit A;'#10'end.'));
end;

procedure TConflictMarkersTests.FindsSvnThreeWayBlock;
var
  mBlocks: TArray<TConflictBlock>;
begin
  mBlocks := TConflictMarkers.Find(cSvn);
  Assert.AreEqual(1, Length(mBlocks));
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
  Assert.AreEqual(1, Length(TConflictMarkers.Find(mText)));
  // Außerhalb: Text unverändert.
  Assert.AreEqual(cTwo, TConflictMarkers.Resolve(cTwo, 2, TConflictChoice.Mine));
end;

procedure TConflictMarkersTests.ReportsNestedAndOpenMarkersAsStray;
const
  cNested = '<<<<<<< HEAD'#10'a'#10'<<<<<<< HEAD'#10'b'#10'======='#10'c'#10'>>>>>>> x'#10;
  cOpen = 'a'#10'<<<<<<< HEAD'#10'b'#10'======='#10'c'#10;
begin
  // Der äußere Block ist nicht geschlossen und verschachtelt unzulässig; der innere ist gültig.
  Assert.AreEqual(1, Length(TConflictMarkers.Find(cNested)));
  Assert.AreEqual(2, TConflictMarkers.Find(cNested)[0].StartLine);
  Assert.AreEqual('0', Numbers(TConflictMarkers.StrayLines(cNested)));
  Assert.AreEqual(0, Length(TConflictMarkers.Find(cOpen)));
  Assert.AreEqual('1|3', Numbers(TConflictMarkers.StrayLines(cOpen)));
  Assert.IsTrue(TConflictMarkers.HasMarkers(cOpen));
end;

procedure TConflictMarkersTests.IgnoresLookalikeLines;
const
  cText = '// <<<<<<< HEAD'#10'<<<<<<<< eight'#10'=========='#10'  ======='#10'>>>>>>>x'#10;
begin
  Assert.AreEqual(0, Length(TConflictMarkers.Find(cText)));
  Assert.AreEqual(0, Length(TConflictMarkers.StrayLines(cText)));
  Assert.IsFalse(TConflictMarkers.HasMarkers(cText));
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

procedure TConflictMarkersTests.RangeSpansWholeBlock;
var
  mRange: TTextRange;
begin
  mRange := TConflictMarkers.RangeOf(TConflictMarkers.Find(cGit)[0]);
  Assert.IsTrue(mRange = TTextRange.Create(1, 0, 6, Length('>>>>>>> feature/x')));
  mRange := TConflictMarkers.RangeOf(TConflictMarkers.Find('<<<<<<<'#10'======='#10'>>>>>>>'#10)[0]);
  Assert.IsTrue(mRange = TTextRange.Create(0, 0, 2, Length('>>>>>>>')));
end;

procedure TConflictMarkersTests.EditsMatchResolve;
const
  cAtEnd = 'a'#10'<<<<<<< HEAD'#10'1'#10'||||||| base'#10'0'#10'======='#10'2'#10'>>>>>>> b';
var
  mText: string;
  mChoice: TConflictChoice;
begin
  for mText in TArray<string>.Create(cGit, cSvn, cAtEnd) do
  begin
    for mChoice := Low(TConflictChoice) to High(TConflictChoice) do
    begin
      Assert.AreEqual(TConflictMarkers.Resolve(mText, 0, mChoice),
        TTextChanges.Apply(mText, TConflictMarkers.EditsFor(TConflictMarkers.Find(mText)[0], mChoice)));
    end;
  end;
end;

procedure TConflictMarkersTests.DescribeNamesBothSides;
var
  mLanguage: TTextLanguage;
begin
  mLanguage := TAtlasLocale.Language;
  try
    TAtlasLocale.Use(TTextLanguage.German);
    Assert.AreEqual('Ungelöster Merge-Konflikt: "HEAD" gegen "feature/x"',
      TConflictMarkers.Describe(TConflictMarkers.Find(cGit)[0]));
    Assert.AreEqual('Ungelöster Merge-Konflikt: eigene Fassung gegen andere Fassung',
      TConflictMarkers.Describe(TConflictMarkers.Find('<<<<<<<'#10'======='#10'>>>>>>>'#10)[0]));
  finally
    TAtlasLocale.Use(mLanguage);
  end;
end;

end.
