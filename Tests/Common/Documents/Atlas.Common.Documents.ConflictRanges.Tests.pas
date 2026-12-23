/// <summary>Konfliktblöcke von Git und SVN (#1892) als Bereich, Änderungen für den Editor und Meldung.</summary>
unit Atlas.Common.Documents.ConflictRanges.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests von TConflictRanges.</summary>
  [TestFixture]
  TConflictRangesTests = class
  public
    /// <summary>Bereich vom Anfang der ersten bis zum Ende der letzten Marke.</summary>
    [Test]
    procedure RangeSpansWholeBlock;
    /// <summary>Die Änderungen für den Editor ergeben denselben Text wie Resolve.</summary>
    [Test]
    procedure EditsMatchResolve;
    /// <summary>Endet der Text mit der letzten Marke, zeigt keine Änderung auf eine Zeile dahinter.</summary>
    [Test]
    procedure EditsStayInsideTheText;
    /// <summary>Die Beschreibung nennt beide Bezeichnungen, ohne Bezeichnung die Seite.</summary>
    [Test]
    procedure DescribeNamesBothSides;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Lines,
  Atlas.Text.ConflictMarkers.Contract,
  Atlas.Text.ConflictMarkers,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.TextChanges,
  Atlas.Common.Documents.ConflictRanges;

const
  /// <summary>Block von Git ohne Basis.</summary>
  cGit = 'unit A;'#10'<<<<<<< HEAD'#10'X := 1;'#10'======='#10'X := 2;'#10'Y := 3;'#10'>>>>>>> feature/x'#10'end.';
  /// <summary>Block von SVN mit Basis.</summary>
  cSvn = 'a'#13#10'<<<<<<< .mine'#13#10'mine'#13#10'||||||| .r4711'#13#10'base'#13#10'======='#13#10 +
    'theirs'#13#10'>>>>>>> .r4720'#13#10'b'#13#10;
  /// <summary>Marken ohne Bezeichnung.</summary>
  cUnnamed = '<<<<<<<'#10'======='#10'>>>>>>>'#10;
  /// <summary>Block mit Basis; die letzte Marke endet ohne Umbruch.</summary>
  cAtEnd = 'a'#10'<<<<<<< HEAD'#10'1'#10'||||||| base'#10'0'#10'======='#10'2'#10'>>>>>>> b';

/// <summary>Änderungen, die den ersten Block von AText nach AChoice auflösen.</summary>
function FirstEdits(const AText: string; AChoice: TConflictChoice): TArray<TTextEdit>;
begin
  Result := TConflictRanges.EditsFor(TConflictMarkers.Find(AText)[0], AChoice,
    Length(TTextLines.SplitLines(AText)));
end;

{ TConflictRangesTests }

procedure TConflictRangesTests.RangeSpansWholeBlock;
var
  mRange: TTextRange;
begin
  mRange := TConflictRanges.RangeOf(TConflictMarkers.Find(cGit)[0]);
  Assert.IsTrue(mRange = TTextRange.Create(1, 0, 6, Length('>>>>>>> feature/x')));
  mRange := TConflictRanges.RangeOf(TConflictMarkers.Find(cUnnamed)[0]);
  Assert.IsTrue(mRange = TTextRange.Create(0, 0, 2, Length('>>>>>>>')));
end;

procedure TConflictRangesTests.EditsMatchResolve;
var
  mText: string;
  mChoice: TConflictChoice;
begin
  for mText in TArray<string>.Create(cGit, cSvn, cAtEnd) do
  begin
    for mChoice := Low(TConflictChoice) to High(TConflictChoice) do
    begin
      Assert.AreEqual(TConflictMarkers.Resolve(mText, 0, mChoice),
        TTextChanges.Apply(mText, FirstEdits(mText, mChoice)));
    end;
  end;
end;

procedure TConflictRangesTests.EditsStayInsideTheText;
var
  mChoice: TConflictChoice;
  mEdit: TTextEdit;
begin
  for mChoice := Low(TConflictChoice) to High(TConflictChoice) do
  begin
    for mEdit in FirstEdits(cAtEnd, mChoice) do
    begin
      Assert.IsTrue(mEdit.Range.EndPos.Line <= 7, mEdit.Range.EndPos.Line.ToString);
    end;
  end;
end;

procedure TConflictRangesTests.DescribeNamesBothSides;
var
  mLanguage: TTextLanguage;
begin
  mLanguage := TAtlasLocale.Language;
  try
    TAtlasLocale.Use(TTextLanguage.German);
    Assert.AreEqual('Ungelöster Merge-Konflikt: "HEAD" gegen "feature/x"',
      TConflictRanges.Describe(TConflictMarkers.Find(cGit)[0]));
    Assert.AreEqual('Ungelöster Merge-Konflikt: eigene Fassung gegen andere Fassung',
      TConflictRanges.Describe(TConflictMarkers.Find(cUnnamed)[0]));
  finally
    TAtlasLocale.Use(mLanguage);
  end;
end;

end.
