unit Atlas.Plugin.Localization.Strings.Tests;

// Tests für die Oberflächentexte (#446). Dazu die Prüfungen, die die Texttests der Module teilen: AssertTextPair
// für ein Textpaar, AssertTablesInBothLanguages und AssertTablesFollowLanguage für die Tabellen je Feature,
// AssertModuleName für den Namen eines Moduls in beiden Sprachen.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasStringsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguagesWithSamePlaceholders;
    [Test]
    procedure SwitchesLanguage;
    [Test]
    procedure ConfidenceLineForRuleFindings;
    [Test]
    procedure TypeArgHeadingAndFooter;
    [Test]
    procedure UsesFooterAndCycle;
    /// <summary>Abnahme #530: ein Hinweis H2164 zeigt „1 Hinweis“ in der Zusammenfassung.</summary>
    [Test]
    procedure BuildCountsSingularAndPlural;
    [Test]
    procedure GroupedNumbersFollowTheLanguage;
    /// <summary>Einzahl nur bei genau einem, auch 0 steht in der Mehrzahl.</summary>
    [Test]
    procedure CountedTakesTheSingularForOne;
  end;

/// <summary>Ein Text eines Moduls (#1455) in beiden Sprachen: nicht leer, gleiche Platzhalter in gleicher Folge.
/// AIndex ist die Ordnungszahl der Id für die Meldung.</summary>
procedure AssertTextPair(const AGerman, AEnglish: string; AIndex: Integer);

type
  /// <summary>Text zur Id mit der Ordnungszahl AIndex in der aktuellen Sprache.</summary>
  TAtlasTextTableText = reference to function(AIndex: Integer): string;

  /// <summary>Texttabelle eines Features: Name für Meldungen, Zahl der Ids, Text je Ordnungszahl.</summary>
  TAtlasTextTable = record
    Name: string;
    Count: Integer;
    Text: TAtlasTextTableText;
  end;

function TextTable(const AName: string; ACount: Integer; const AText: TAtlasTextTableText): TAtlasTextTable;
/// <summary>Jede Tabelle hat Texte, und jeder Text besteht AssertTextPair.</summary>
procedure AssertTablesInBothLanguages(const ATables: TArray<TAtlasTextTable>);
/// <summary>Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort für jede Tabelle (mindestens ein Text
/// je Tabelle unterscheidet sich zwischen Deutsch und Englisch).</summary>
procedure AssertTablesFollowLanguage(const ATables: TArray<TAtlasTextTable>);
/// <summary>Name eines Moduls (Seite unter Optionen › Atlas › Module, #3569): AText liefert ihn auf Deutsch
/// AGerman und auf Englisch AEnglish.</summary>
procedure AssertModuleName(const AGerman, AEnglish: string; const AText: TFunc<string>);
/// <summary>AText liefert in Base auf Deutsch AGerman und auf Englisch AEnglish (z. B. Fmt einer Texttabelle mit
/// eingesetzten Werten); die Sprache von Base ist danach wieder die vorige.</summary>
procedure AssertInBothLanguages(const AGerman, AEnglish: string; const AText: TFunc<string>);

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Editor.Completion.Hosting.Texts;

function Placeholders(const AText: string): string;
var
  mIndex: Integer;
begin
  // %d und %s in Reihenfolge, z. B. "ds".
  Result := '';
  for mIndex := 1 to Length(AText) - 1 do
  begin
    if AText[mIndex] = '%' then
    begin
      Result := Result + AText[mIndex + 1];
    end;
  end;
end;

procedure AssertTextPair(const AGerman, AEnglish: string; AIndex: Integer);
begin
  Assert.IsTrue((AGerman <> '') and (AEnglish <> ''), AIndex.ToString);
  Assert.AreEqual(Placeholders(AGerman), Placeholders(AEnglish), AGerman + ' / ' + AEnglish);
end;

procedure AssertModuleName(const AGerman, AEnglish: string; const AText: TFunc<string>);
begin
  AssertInBothLanguages(AGerman, AEnglish, AText);
end;

procedure AssertInBothLanguages(const AGerman, AEnglish: string; const AText: TFunc<string>);
var
  mSaved: TAtlasLanguage;
  mGerman: string;
  mEnglish: string;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    mGerman := AText();
    TAtlasStrings.Language := TAtlasLanguage.English;
    mEnglish := AText();
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.AreEqual(AGerman, mGerman);
  Assert.AreEqual(AEnglish, mEnglish);
end;

function TextTable(const AName: string; ACount: Integer; const AText: TAtlasTextTableText): TAtlasTextTable;
begin
  Result.Name := AName;
  Result.Count := ACount;
  Result.Text := AText;
end;

procedure AssertTablesInBothLanguages(const ATables: TArray<TAtlasTextTable>);
var
  mTable: TAtlasTextTable;
  mIndex: Integer;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mTable in ATables do
    begin
      Assert.IsTrue(mTable.Count > 0, mTable.Name);
      for mIndex := 0 to mTable.Count - 1 do
      begin
        TAtlasStrings.Language := TAtlasLanguage.German;
        mGerman := mTable.Text(mIndex);
        TAtlasStrings.Language := TAtlasLanguage.English;
        AssertTextPair(mGerman, mTable.Text(mIndex), mIndex);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure AssertTablesFollowLanguage(const ATables: TArray<TAtlasTextTable>);
var
  mTable: TAtlasTextTable;
  mIndex: Integer;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mTable in ATables do
    begin
      mDiffers := 0;
      for mIndex := 0 to mTable.Count - 1 do
      begin
        TAtlasStrings.Language := TAtlasLanguage.German;
        mGerman := mTable.Text(mIndex);
        TAtlasStrings.Language := TAtlasLanguage.English;
        if mGerman <> mTable.Text(mIndex) then
        begin
          Inc(mDiffers);
        end;
      end;
      Assert.IsTrue(mDiffers > 0, mTable.Name + ': kein Text folgt der Sprache von Base');
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

{ TAtlasStringsTests }

procedure TAtlasStringsTests.EveryTextExistsInBothLanguagesWithSamePlaceholders;
var
  mId: TAtlasTextId;
  mGerman, mEnglish: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasTextId) to High(TAtlasTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      mEnglish := TAtlasStrings.Text(mId);
      Assert.IsTrue((mGerman <> '') and (mEnglish <> ''), Ord(mId).ToString);
      Assert.AreEqual(Placeholders(mGerman), Placeholders(mEnglish), mGerman + ' / ' + mEnglish);
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasStringsTests.SwitchesLanguage;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    Assert.AreEqual('Enter übernehmen · Esc schließen',
      TAtlasCompletionStrings.Text(TAtlasCompletionTextId.FooterKeys));
    Assert.AreEqual('3 von 84', TAtlasCompletionStrings.Fmt(TAtlasCompletionTextId.CountOf, [3, 84]));
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('Enter to accept · Esc to close', TAtlasCompletionStrings.Text(TAtlasCompletionTextId.FooterKeys));
    Assert.AreEqual('3 of 84', TAtlasCompletionStrings.Fmt(TAtlasCompletionTextId.CountOf, [3, 84]));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasStringsTests.ConfidenceLineForRuleFindings;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    Assert.AreEqual('Konfidenz: mittel', TAtlasStrings.Confidence('medium'));
    Assert.AreEqual('Konfidenz: hoch', TAtlasStrings.Confidence('high'));
    Assert.AreEqual('', TAtlasStrings.Confidence(''), 'Syntax- und Compilermeldungen ohne Konfidenz');
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('Confidence: low', TAtlasStrings.Confidence('low'));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasStringsTests.TypeArgHeadingAndFooter;
var
  mSaved: TAtlasLanguage;
begin
  // Typargumente (#450).
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    Assert.AreEqual('T: class · nur Klassen', TAtlasStrings.TypeArgHeading('T', 'class', 'classes'));
    Assert.AreEqual('T: record · nur Records und Grundtypen', TAtlasStrings.TypeArgHeading('T', 'record', 'values'));
    Assert.AreEqual('T: class, constructor · nur Klassen mit parameterlosem Konstruktor',
      TAtlasStrings.TypeArgHeading('T', 'class, constructor', 'constructible'));
    Assert.AreEqual('T: IVergleich · nur Typen, die IVergleich implementieren',
      TAtlasStrings.TypeArgHeading('T', 'IVergleich', 'implements:IVergleich'));
    Assert.AreEqual('T: TBasis · nur Typen, die von TBasis abgeleitet sind',
      TAtlasStrings.TypeArgHeading('T', 'TBasis', 'descends:TBasis'));
    Assert.AreEqual('Typargument V', TAtlasStrings.TypeArgHeading('V', '', ''));
    Assert.AreEqual('Ausgeblendet: Records, Aufzählungen, Grundtypen',
      TAtlasStrings.TypeArgHidden('records,enums,basic'));
    Assert.AreEqual('', TAtlasStrings.TypeArgHidden(''));
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('T: class · classes only', TAtlasStrings.TypeArgHeading('T', 'class', 'classes'));
    Assert.AreEqual('Hidden: interfaces', TAtlasStrings.TypeArgHidden('interfaces'));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasStringsTests.UsesFooterAndCycle;
var
  mSaved: TAtlasLanguage;
begin
  // uses-Abschnitt (#469): Fußzeile zu schon eingebundenen Units, Zirkelbezug im Detailpanel.
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    Assert.AreEqual('', TAtlasStrings.UsesHidden(nil));
    Assert.AreEqual('System.SysUtils ist schon eingebunden und fehlt hier',
      TAtlasStrings.UsesHidden(['System.SysUtils']));
    Assert.AreEqual('System.SysUtils, System.Classes sind schon eingebunden und fehlen hier',
      TAtlasStrings.UsesHidden(['System.SysUtils', 'System.Classes']));
    Assert.AreEqual('A, B und 2 weitere sind schon eingebunden und fehlen hier',
      TAtlasStrings.UsesHidden(['A', 'B', 'C', 'D']));
    Assert.AreEqual('uGeneratorBeleg bindet diese Unit im interface-Teil ein',
      TAtlasStrings.UsesCycle('uGeneratorBeleg → Haupt'));
    Assert.AreEqual('uMitte bindet diese Unit über uZwei, uDrei im interface-Teil ein',
      TAtlasStrings.UsesCycle('uMitte → uZwei → uDrei → Haupt'));
    Assert.AreEqual('', TAtlasStrings.UsesCycle(''));
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('A is already used and not listed', TAtlasStrings.UsesHidden(['A']));
    Assert.AreEqual('uA uses this unit in its interface section', TAtlasStrings.UsesCycle('uA → Haupt'));
    // Nach "inherited " (#482): ausgelassene abstrakte Vorfahrmethoden.
    Assert.AreEqual('TBasis.Zeichnen is abstract and not listed', TAtlasStrings.InheritedAbstract(['TBasis.Zeichnen']));
    TAtlasStrings.Language := TAtlasLanguage.German;
    Assert.AreEqual('', TAtlasStrings.InheritedAbstract(nil));
    Assert.AreEqual('TBasis.Zeichnen ist abstrakt und fehlt', TAtlasStrings.InheritedAbstract(['TBasis.Zeichnen']));
    Assert.AreEqual('Abstrakte Vorfahrmethoden fehlen: A.X, A.Y, B.Z, …',
      TAtlasStrings.InheritedAbstract(['A.X', 'A.Y', 'B.Z', 'B.W']));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasStringsTests.BuildCountsSingularAndPlural;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    Assert.AreEqual('1 Hinweis', TAtlasStrings.BuildCounts(0, 1));
    Assert.AreEqual('2 Warnungen, 1 Hinweis', TAtlasStrings.BuildCounts(2, 1));
    Assert.AreEqual('1 Warnung, 3 Hinweise', TAtlasStrings.BuildCounts(1, 3));
    Assert.AreEqual('', TAtlasStrings.BuildCounts(0, 0));
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('2 warnings, 1 hint', TAtlasStrings.BuildCounts(2, 1));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasStringsTests.GroupedNumbersFollowTheLanguage;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    Assert.AreEqual('8.914', TAtlasStrings.Grouped(8914));
    Assert.AreEqual('914', TAtlasStrings.Grouped(914));
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('1,234,567', TAtlasStrings.Grouped(1234567));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasStringsTests.CountedTakesTheSingularForOne;
begin
  Assert.AreEqual('1 Issue', TAtlasStrings.Counted('1 Issue', '%d Issues', 1));
  Assert.AreEqual('0 Issues', TAtlasStrings.Counted('1 Issue', '%d Issues', 0));
  Assert.AreEqual('3 Issues', TAtlasStrings.Counted('1 Issue', '%d Issues', 3));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasStringsTests);

end.
