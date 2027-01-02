unit Rules.Internals.Builtin.Declarations.TypeSizes.Tests;

// Tests der Teilunit type-too-large: statisches Array ab 2 GB; Ketten verschachtelter Records ohne exponentielle
// Laufzeit; Größen aus Varianten, Mengen, Teilbereichen und dem Symbolindex (mindestens), Bruchteile von GB und
// ein Indexbereich über alle Int64 (#3990).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TDeclarationTypeSizesTests = class
  public
    [Test]
    procedure IsReported;
    [Test]
    procedure IsSilent;
    [Test]
    procedure NestedRecordChainIsReportedOnce;
    /// <summary>Varianter Teil (Selektor plus größter Zweig), Aufzählung, Menge und Teilbereich als Felder, Bruchteil
    /// eines GB und Aufzählung mit zugewiesenen Werten (mindestens); qualifizierte und leere Grenzen bleiben still.
    /// </summary>
    [Test]
    procedure FieldKindsFractionsAndBounds;
    /// <summary>Typen aus anderen Units zählen nach dem Index: Klasse, Aufzählung, Alias und Record (mindestens).
    /// </summary>
    [Test]
    procedure IndexTypesGiveLowerBound;
    /// <summary>Ein Index über alle Int64 läuft beim Zählen nicht über, sondern ist über 1 PB groß.</summary>
    [Test]
    procedure WholeInt64RangeIsReported;
    /// <summary>#4621: Das Dezimalzeichen folgt der Sprache der Oberfläche.</summary>
    [Test]
    procedure EnglishSizeUsesDecimalPoint;
  end;

implementation

uses
  System.SysUtils,
  Rules.Internals.Builtin.Declarations.TypeSizes,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Localization.Texts;

{ TDeclarationTypeSizesTests }

procedure TDeclarationTypeSizesTests.IsReported;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TTypeTooLargeRule.Create, 'unit U;'#10'interface'#10'type'#10'  TPuffer = array[0..High(Integer)] of Int64;'#10 +
    'implementation'#10'end.');
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('type-too-large', mFindings[0].RuleId);
end;

procedure TDeclarationTypeSizesTests.IsSilent;
begin
  TRuleAssert.Silent(TTypeTooLargeRule.Create, 'unit U;'#10'interface'#10'type'#10'  TPuffer = array[0..9] of Int64;'#10'implementation'#10'end.');
end;

procedure TDeclarationTypeSizesTests.NestedRecordChainIsReportedOnce;
var
  mSource: string;
  mIndex: Integer;
  mFindings: TArray<TRuleFinding>;
begin
  // 40 Records mit je vier Feldern des vorigen: ohne Zwischenspeicher je Name 4^Tiefe Rechnungen (Hänger in
  // Header-Übersetzungen mit tief verschachtelten Strukturen). TR16 hat als erster 4 GB.
  // Der äußerste Record steht vorn, damit die Rechnung von oben beginnt.
  mSource := 'unit U;'#10'interface'#10'type'#10'  TOben = record A: TR40; B: TR40; end;'#10 +
    '  TR0 = record A: Byte; end;'#10;
  for mIndex := 1 to 40 do
  begin
    mSource := mSource + Format('  TR%0:d = record A: TR%1:d; B: TR%1:d; C: TR%1:d; D: TR%1:d; end;'#10,
      [mIndex, mIndex - 1]);
  end;
  mFindings := TRuleAssert.Findings(TTypeTooLargeRule.Create, mSource + 'implementation'#10'end.');
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.IsTrue(Pos('TR16', mFindings[0].Message) > 0, mFindings[0].Message);
  mSource := '';
end;

procedure TDeclarationTypeSizesTests.FieldKindsFractionsAndBounds;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TTypeTooLargeRule.Create, 'unit Gross;'#10'interface'#10'type'#10 +
    '  TFarbe = (Rot = 1, Gruen, Blau);'#10'  TV = record'#10'    case Art: Byte of'#10 +
    '      0: (A: array[0..High(Integer)] of Byte);'#10'      1: (B: Int64);'#10'  end;'#10 +
    '  THalb = array[0..2684354559] of Byte;'#10'  TMenge = record'#10'    F: TFarbe;'#10'    S: set of TFarbe;'#10 +
    '    T: 1..5;'#10'    G: array[0..High(Integer)] of Byte;'#10'  end;'#10 +
    '  TLeer = array[5..1] of Byte;'#10'  TFarbFeld = array[TFarbe, 0..High(Integer)] of Byte;'#10 +
    '  TFremd = array[0..System.MaxInt] of Int64;'#10'implementation'#10'end.');
  // Gemeldet wird der innerste Typ über der Grenze: das Feld A bzw. G, nicht der Record.
  Assert.AreEqual('6: A ist 2 GB groß; erlaubt sind 2 GB (wie E2100).|' +
    '9: THalb ist 2,5 GB groß; erlaubt sind 2 GB (wie E2100).|' +
    '14: G ist 2 GB groß; erlaubt sind 2 GB (wie E2100).|' +
    '17: TFarbFeld ist mindestens 6 GB groß; erlaubt sind 2 GB (wie E2100).|',
    TRuleAssert.LineMessages(mFindings));
end;

procedure TDeclarationTypeSizesTests.IndexTypesGiveLowerBound;
var
  mIndex: ISymbolIndex;
  mFindings: TArray<TRuleFinding>;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText('unit Fremd;'#10'interface'#10'type'#10'  TKlasse = class'#10 +
    '  end;'#10'  TFarbe = (Rot, Gruen, Blau);'#10'  TBlock = record'#10'    A, B: Int64;'#10'  end;'#10 +
    '  TAlias = TBlock;'#10'implementation'#10'end.', 'C:\Projekt\Fremd.pas', nil));
  mFindings := TRuleAssert.IndexFindings(TTypeTooLargeRule.Create, 'unit Nutzer;'#10'interface'#10'uses'#10 +
    '  Fremd;'#10'type'#10'  TK = array[0..High(Integer) div 2] of TKlasse;'#10 +
    '  TE = array[0..High(Integer)] of TFarbe;'#10'  TB = array[0..High(Integer) div 8] of TBlock;'#10 +
    '  TA = array[0..High(Integer) div 8] of TAlias;'#10'  TU = array[0..High(Integer)] of TUnbekannt;'#10 +
    'implementation'#10'end.', mIndex, '', 'Nutzer.pas');
  Assert.AreEqual('5: TK ist mindestens 4 GB groß; erlaubt sind 2 GB (wie E2100).|' +
    '6: TE ist mindestens 2 GB groß; erlaubt sind 2 GB (wie E2100).|' +
    '7: TB ist mindestens 4 GB groß; erlaubt sind 2 GB (wie E2100).|' +
    '8: TA ist mindestens 4 GB groß; erlaubt sind 2 GB (wie E2100).|',
    TRuleAssert.LineMessages(mFindings));
end;

procedure TDeclarationTypeSizesTests.WholeInt64RangeIsReported;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TTypeTooLargeRule.Create, 'unit U;'#10'interface'#10'type'#10 +
    '  TRiesig = array[0..High(Int64)] of Int64;'#10'  TVoll = array[Low(Int64)..High(Int64)] of Byte;'#10 +
    'implementation'#10'end.');
  Assert.AreEqual('3: TRiesig ist über 1 PB groß; erlaubt sind 2 GB (wie E2100).|' +
    '4: TVoll ist über 1 PB groß; erlaubt sind 2 GB (wie E2100).|', TRuleAssert.LineMessages(mFindings));
end;

procedure TDeclarationTypeSizesTests.EnglishSizeUsesDecimalPoint;
var
  mFindings: TArray<TRuleFinding>;
  mLanguage: TTextLanguage;
begin
  mLanguage := TAtlasLocale.Language;
  TAtlasLocale.Use(TTextLanguage.English);
  try
    mFindings := TRuleAssert.Findings(TTypeTooLargeRule.Create, 'unit Gross;'#10'interface'#10'type'#10 +
      '  THalb = array[0..2684354559] of Byte;'#10'implementation'#10'end.');
  finally
    TAtlasLocale.Use(mLanguage);
  end;
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.IsTrue(Pos('2.5 GB', mFindings[0].Message) > 0, mFindings[0].Message);
end;

initialization
  TDUnitX.RegisterTestFixture(TDeclarationTypeSizesTests);

end.
