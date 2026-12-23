/// <summary>Tests von Core.BreakingChange.Format: Unterschied der Formate und ob er sich trennen lässt.</summary>
unit Core.BreakingChange.Format.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Common.Localization.Texts,
  Core.BreakingChange.Format;

type
  /// <summary>Tests des Records TBreakingChangeFormats.</summary>
  [TestFixture]
  TBreakingChangeFormatsTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TTextLanguage;
    /// <summary>Formate von AOld nach ANew als „alt → neu“; '=' ohne Unterschied.</summary>
    function Difference(const AOld, ANew: TBytes): string;
  public
    /// <summary>Deutsche Texte.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Stellt die Sprache wieder her.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Kodierung, BOM, Zeilenenden und gemischte Zeilenenden zählen jeweils.</summary>
    [Test]
    procedure NamesEveryDifference;
    /// <summary>Reines ASCII ist keine andere Kodierung, nur ein BOM kann fehlen.</summary>
    [Test]
    procedure AsciiFollowsTheOtherState;
    /// <summary>Eine einzelne Zeile hat kein eigenes Zeilenende.</summary>
    [Test]
    procedure SingleLineHasNoLineBreak;
    /// <summary>Binäre Formulare haben kein Textformat.</summary>
    [Test]
    procedure BinaryFormsHaveNoFormat;
    /// <summary>Trennen lässt sich das Format nur, wenn beide Texte in beide Kodierungen passen.</summary>
    [Test]
    procedure SeparatesOnlyWithoutLoss;
    /// <summary>Nur gemischte Zeilenenden lassen sich nicht trennen.</summary>
    [Test]
    procedure MixedLineBreaksAreNotSeparable;
    /// <summary>Die Texte folgen der Sprache.</summary>
    [Test]
    procedure TextFollowsLanguage;
  end;

implementation

const
  /// <summary>Zwei Zeilen mit einem Umlaut.</summary>
  cText = 'a'#10'ä'#10;

/// <summary>AText in UTF-8 ohne BOM.</summary>
function Utf8(const AText: string): TBytes;
begin
  Result := TEncoding.UTF8.GetBytes(AText);
end;

/// <summary>AText in UTF-8 mit BOM.</summary>
function Utf8Bom(const AText: string): TBytes;
begin
  Result := TBytes.Create($EF, $BB, $BF) + Utf8(AText);
end;

/// <summary>cText in Windows-1252.</summary>
function AnsiText: TBytes;
begin
  Result := TBytes.Create(Ord('a'), 10, $E4, 10);
end;

procedure TBreakingChangeFormatsTests.Setup;
begin
  FLanguage := TAtlasLocale.Language;
  TAtlasLocale.Use(TTextLanguage.German);
end;

procedure TBreakingChangeFormatsTests.TearDown;
begin
  TAtlasLocale.Use(FLanguage);
end;

function TBreakingChangeFormatsTests.Difference(const AOld, ANew: TBytes): string;
var
  mFormats: TBreakingChangeFormats;
begin
  mFormats := TBreakingChangeFormats.Between(AOld, ANew);
  Result := '=';
  if mFormats.Changed then
  begin
    Result := TBreakingChangeFormats.Text(mFormats.Old) + ' → ' + TBreakingChangeFormats.Text(mFormats.New);
  end;
end;

procedure TBreakingChangeFormatsTests.NamesEveryDifference;
begin
  Assert.AreEqual('=', Difference(Utf8(cText), Utf8(cText + 'b'#10)));
  Assert.AreEqual('UTF-8 mit BOM, LF → UTF-8 ohne BOM, LF', Difference(Utf8Bom(cText), Utf8(cText)));
  Assert.AreEqual('ANSI, LF → UTF-8 ohne BOM, LF', Difference(AnsiText, Utf8(cText)));
  Assert.AreEqual('UTF-8 ohne BOM, LF → UTF-8 ohne BOM, CRLF', Difference(Utf8(cText), Utf8('a'#13#10'ä'#13#10)));
  Assert.AreEqual('UTF-8 ohne BOM, LF → UTF-8 ohne BOM, gemischte Zeilenenden',
    Difference(Utf8(cText), Utf8(cText + 'b'#13#10)));
  Assert.AreEqual('UTF-16 LE, LF → UTF-16 BE, LF', Difference(TBytes.Create($FF, $FE, Ord('a'), 0, 10, 0),
    TBytes.Create($FE, $FF, 0, Ord('a'), 0, 10)));
end;

procedure TBreakingChangeFormatsTests.AsciiFollowsTheOtherState;
begin
  Assert.AreEqual('=', Difference(Utf8('a'#10'b'#10), AnsiText));
  Assert.AreEqual('=', Difference(AnsiText, Utf8('a'#10'b'#10)));
  Assert.AreEqual('=', Difference(Utf8(cText), Utf8('a'#10'b'#10)));
  Assert.AreEqual('UTF-8 mit BOM, LF → UTF-8 ohne BOM, LF', Difference(Utf8Bom(cText), Utf8('a'#10'b'#10)));
end;

procedure TBreakingChangeFormatsTests.SingleLineHasNoLineBreak;
begin
  Assert.AreEqual('=', Difference(Utf8('a'), Utf8(cText)));
  Assert.AreEqual('=', Difference(Utf8(cText), Utf8('a')));
  Assert.AreEqual('=', Difference(Utf8('a'), Utf8('b')));
end;

procedure TBreakingChangeFormatsTests.BinaryFormsHaveNoFormat;
var
  mForm: TBytes;
begin
  mForm := TBytes.Create(Ord('T'), Ord('P'), Ord('F'), Ord('0'), 13, 200);
  Assert.AreEqual('=', Difference(mForm, Utf8Bom(cText)));
  Assert.AreEqual('=', Difference(Utf8Bom(cText), mForm));
end;

procedure TBreakingChangeFormatsTests.SeparatesOnlyWithoutLoss;
var
  mFormats: TBreakingChangeFormats;
begin
  mFormats := TBreakingChangeFormats.Between(AnsiText, Utf8(cText));
  Assert.IsTrue(mFormats.Separable(['a', 'ä', ''], ['a', 'ö', '']));
  Assert.IsFalse(mFormats.Separable(['a', 'ä', ''], ['a', #$03A9, '']), 'neue Zeile passt nicht in ANSI');
  mFormats := TBreakingChangeFormats.Between(Utf8(cText), AnsiText);
  Assert.IsFalse(mFormats.Separable([#$03A9], ['ä']), 'alte Zeile passt nicht in ANSI');
  mFormats := TBreakingChangeFormats.Between(Utf8Bom(cText), Utf8(cText));
  Assert.IsTrue(mFormats.Separable([#$03A9], [#$03A9]));
  mFormats := TBreakingChangeFormats.Between(Utf8(cText), Utf8(cText));
  Assert.IsFalse(mFormats.Separable(['a'], ['a']), 'kein Unterschied');
end;

procedure TBreakingChangeFormatsTests.MixedLineBreaksAreNotSeparable;
var
  mFormats: TBreakingChangeFormats;
begin
  mFormats := TBreakingChangeFormats.Between(Utf8(cText), Utf8(cText + 'b'#13#10));
  Assert.IsTrue(mFormats.Changed);
  Assert.IsFalse(mFormats.Separable(['a', 'ä', ''], ['a', 'ä', 'b', '']));
end;

procedure TBreakingChangeFormatsTests.TextFollowsLanguage;
begin
  TAtlasLocale.Use(TTextLanguage.English);
  Assert.AreEqual('UTF-8 with BOM, LF → UTF-8 without BOM, LF', Difference(Utf8Bom(cText), Utf8(cText)));
end;

initialization
  TDUnitX.RegisterTestFixture(TBreakingChangeFormatsTests);

end.
