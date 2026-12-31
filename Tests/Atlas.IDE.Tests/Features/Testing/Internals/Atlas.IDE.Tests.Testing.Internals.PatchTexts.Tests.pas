unit Atlas.IDE.Tests.Testing.Internals.PatchTexts.Tests;

// Texte der Abdeckung des geänderten Codes (#2405): jede Id in beiden Sprachen, gleiche Platzhalter, Sprache von
// Base, Überschrift je Basis, Zeile der Unit und die Bereiche als Zeilennummern ab 1.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasPatchStringsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure RangesCountFromOne;
    [Test]
    procedure ManyRangesEndWithDots;
    [Test]
    procedure TitleNamesTheBase;
    [Test]
    procedure UnitLineNamesMissingRanges;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Tests.Testing.Internals.PatchCoverage,
  Atlas.IDE.Tests.Testing.Internals.PatchTexts;

function Span(AFirst, ALast: Integer): TAtlasPatchSpan;
begin
  Result.First := AFirst;
  Result.Last := ALast;
end;

/// <summary>Ergebnis mit 41 Zeilen in 3 Units, 33 abgedeckt.</summary>
function SampleResult: TAtlasPatchResult;
begin
  Result := Default(TAtlasPatchResult);
  SetLength(Result.Units, 3);
  Result.Total := 41;
  Result.Covered := 33;
end;

{ TAtlasPatchStringsTests }

procedure TAtlasPatchStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasPatchTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasPatchTextId) to High(TAtlasPatchTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasPatchStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasPatchStrings.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasPatchStringsTests.RangesCountFromOne;
begin
  // 0-basiert im Datensatz, ab 1 wie im Editor in der Ausgabe.
  Assert.AreEqual('88–91, 95', TAtlasPatchStrings.RangesText(TArray<TAtlasPatchSpan>.Create(Span(87, 90),
    Span(94, 94))));
  Assert.AreEqual('', TAtlasPatchStrings.RangesText(nil));
end;

procedure TAtlasPatchStringsTests.ManyRangesEndWithDots;
var
  mSpans: TArray<TAtlasPatchSpan>;
  mIndex: Integer;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    mSpans := nil;
    for mIndex := 1 to TAtlasPatchStrings.cMaxRanges + 1 do
    begin
      mSpans := mSpans + [Span(mIndex * 10, mIndex * 10)];
    end;
    Assert.AreEqual('11, 21, 31, 41, 51, 61, …', TAtlasPatchStrings.RangesText(mSpans));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasPatchStringsTests.TitleNamesTheBase;
var
  mChanges: TAtlasPatchChanges;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    mChanges := Default(TAtlasPatchChanges);
    mChanges.Base := 'branch';
    mChanges.Ref := 'main';
    Assert.AreEqual('Geänderter Code gegenüber main: 41 Zeilen in 3 Units, 33 abgedeckt (80 %)',
      TAtlasPatchStrings.Title(mChanges, SampleResult));
    mChanges.Base := 'uncommitted';
    Assert.AreEqual('Geänderter Code (nicht übertragen): 41 Zeilen in 3 Units, 33 abgedeckt (80 %)',
      TAtlasPatchStrings.Title(mChanges, SampleResult));
    mChanges.Base := 'days';
    mChanges.Days := 14;
    Assert.AreEqual('Geänderter Code der letzten 14 Tage: 41 Zeilen in 3 Units, 33 abgedeckt (80 %)',
      TAtlasPatchStrings.Title(mChanges, SampleResult));
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('Changed code of the last 14 days: 41 lines in 3 units, 33 covered (80 %)',
      TAtlasPatchStrings.Title(mChanges, SampleResult));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasPatchStringsTests.UnitLineNamesMissingRanges;
var
  mUnit: TAtlasPatchUnit;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    mUnit := Default(TAtlasPatchUnit);
    mUnit.FileName := 'C:\P\Atlas.IDE.Tests.Slowest.pas';
    mUnit.Total := 21;
    mUnit.Covered := 21;
    Assert.AreEqual('  Atlas.IDE.Tests.Slowest.pas   21/21', TAtlasPatchStrings.UnitLine(mUnit));
    mUnit.Covered := 17;
    mUnit.Missing := TArray<TAtlasPatchSpan>.Create(Span(87, 90));
    Assert.AreEqual('  Atlas.IDE.Tests.Slowest.pas   17/21   nicht abgedeckt: 88–91', TAtlasPatchStrings.UnitLine(mUnit));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasPatchStringsTests);

end.
