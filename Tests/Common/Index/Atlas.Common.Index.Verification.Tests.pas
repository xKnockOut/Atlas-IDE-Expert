unit Atlas.Common.Index.Verification.Tests;

// Tests des Vergleichs Index gegen dcc (#2996): Lesen der XML-Ausgabe (--doc), je Art der Abweichung ein Fall, der
// Fall aus #2991 (Hinweis deprecated an falscher Stelle), Felder varianter Records (#846) und die Berichte.
// Die XML-Texte folgen der Ausgabe von Delphi 13 zur Beispielunit der Probe (Tools/Probe-CompilerXml.ps1).

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Verification,
  Atlas.Common.Index.Verification.Doc,
  Atlas.Common.Localization.Texts;

type
  [TestFixture]
  [Category('Atlas.Common')]
  TIndexVerificationTests = class
  private
    FOldLanguage: TTextLanguage;
    function Compare(const ASource, AXml: string): TIndexVerificationResult;
    function Run(const AResult: TIndexVerificationResult): TIndexVerificationRun;
    function CountOf(const AResult: TIndexVerificationResult; AKind: TIndexDeviationKind): Integer;
    function Without(const AXml, AText: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Wurzel, Plattform, Arten, Sichtbarkeit (class private = strict private), Parametertypen.</summary>
    [Test]
    procedure DocIsReadWithKindsAndVisibility;
    /// <summary>Werte einer Aufzählung gibt dcc auch als Konstante aus; sie werden nicht doppelt gezählt.</summary>
    [Test]
    procedure EnumValuesAreNotCountedTwice;
    /// <summary>Geerbte Mitglieder (methodref, propertyref) gehören nicht zur Unit.</summary>
    [Test]
    procedure InheritedMembersAreIgnored;
    [Test]
    procedure BrokenXmlRaises;
    [Test]
    procedure OtherRootGivesAnEmptyUnit;
    /// <summary>Stimmen Index und Compiler überein, gibt es keine Abweichung.</summary>
    [Test]
    procedure MatchingUnitHasNoDeviations;
    [Test]
    procedure SymbolOnlyInCompilerIsMissingInIndex;
    [Test]
    procedure SymbolOnlyInIndexIsReported;
    [Test]
    procedure RecordDeclaredAsClassIsKindDiffers;
    [Test]
    procedure OtherVisibilityIsReported;
    [Test]
    procedure MissingOverloadIsParamCountDiffers;
    [Test]
    procedure OtherParameterTypeIsReported;
    /// <summary>Der Fall aus #2991: Der Index nennt deprecated, dcc nicht.</summary>
    [Test]
    procedure DeprecatedWhereDccHasNoneIsHintDiffers;
    [Test]
    procedure MissingHintIsReported;
    /// <summary>#846: Felder im varianten Teil eines Records fehlten im Index; hier fehlen sie dem Index.</summary>
    [Test]
    procedure VariantFieldsAreCompared;
    /// <summary>Groß-/Kleinschreibung und die Typparametermarke von dcc (TBox`1) zählen nicht.</summary>
    [Test]
    procedure NamesIgnoreCaseAndGenericMark;
    /// <summary>Variablen und Typabkürzungen gibt dcc nicht aus und sind keine Abweichung.</summary>
    [Test]
    procedure VariablesAndAliasesAreNotCompared;
    [Test]
    procedure ReportsListCountsAndExamples;
    [Test]
    procedure JsonHasAllDeviations;
    [Test]
    procedure CleanRunSaysSo;
    /// <summary>#4608: Zusätzliche Symbole im Index zählen nicht gegen die übereinstimmenden.</summary>
    [Test]
    procedure MatchingCountsSymbolsNotDeviations;
  end;

implementation

uses
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Index.Verification.Report,
  Atlas.Common.Xml.Reader;

const
  cSource =
    'unit ProbeSamples;'#10 +
    'interface'#10 +
    'const cProbeConst = 42;'#10 +
    'type'#10 +
    '  TProbeKind = (pkOne, pkTwo);'#10 +
    '  TProbeBase = class'#10 +
    '  private'#10 +
    '    FHidden: Integer;'#10 +
    '  protected'#10 +
    '    FProtected: string;'#10 +
    '  public'#10 +
    '    procedure Over(AValue: Integer); overload;'#10 +
    '    procedure Over(const AValue: string); overload;'#10 +
    '    procedure Old; deprecated;'#10 +
    '  end;'#10 +
    '  TProbeRec = record'#10 +
    '    case Integer of'#10 +
    '      0: (AsInt: Integer);'#10 +
    '      1: (AsDouble: Double);'#10 +
    '  end;'#10 +
    '  TProbeBox<T> = class'#10 +
    '  end;'#10 +
    'var GProbe: Integer;'#10 +
    'function ProbeFree(const AValue: string): Integer;'#10 +
    'implementation'#10 +
    'procedure TProbeBase.Over(AValue: Integer); begin end;'#10 +
    'procedure TProbeBase.Over(const AValue: string); begin end;'#10 +
    'procedure TProbeBase.Old; begin end;'#10 +
    'function ProbeFree(const AValue: string): Integer; begin Result := 0; end;'#10 +
    'end.'#10;

  cXml =
    '<?xml version="1.0"?>'#10 +
    '<namespace name="ProbeSamples" platform="Win32">'#10 +
    '  <const name="cProbeConst" type="Integer" file="ProbeSamples.pas" line="3"><value>$2A</value></const>'#10 +
    '  <enum name="TProbeKind" file="ProbeSamples.pas" line="5">'#10 +
    '    <element name="pkOne" file="ProbeSamples.pas" line="5" value="0"/>'#10 +
    '    <element name="pkTwo" file="ProbeSamples.pas" line="5" value="1"/>'#10 +
    '  </enum>'#10 +
    '  <const name="pkOne" type="TProbeKind" file="ProbeSamples.pas" line="5"><value>pkOne</value></const>'#10 +
    '  <const name="pkTwo" type="TProbeKind" file="ProbeSamples.pas" line="5"><value>pkTwo</value></const>'#10 +
    '  <class name="TProbeBase" file="ProbeSamples.pas" line="6">'#10 +
    '    <ancestor name="TObject" namespace="System"/>'#10 +
    '    <members>'#10 +
    '      <field name="FHidden" type="Integer" visibility="private" size="4" offset="4" line="8"/>'#10 +
    '      <field name="FProtected" type="string" visibility="protected" size="4" offset="8" line="10"/>'#10 +
    '      <procedure name="Over" visibility="public" procflags="overload" line="12">'#10 +
    '        <parameters><parameter name="AValue" type="Integer"/></parameters></procedure>'#10 +
    '      <procedure name="Over" visibility="public" procflags="overload" line="13">'#10 +
    '        <parameters><parameter name="AValue" type="string" paramflags="const"/></parameters></procedure>'#10 +
    '      <procedure name="Old" visibility="public" symflags="deprecated" line="14"/>'#10 +
    '      <methodref name="Free" visibility="public" procflags="static"/>'#10 +
    '      <propertyref name="X" visibility="public"/>'#10 +
    '    </members>'#10 +
    '  </class>'#10 +
    '  <struct name="TProbeRec" size="8" file="ProbeSamples.pas" line="16">'#10 +
    '    <field name="AsInt" type="Integer" visibility="public" variant="true" size="4" offset="0" line="18"/>'#10 +
    '    <field name="AsDouble" type="Double" visibility="public" variant="true" size="8" offset="0" line="19"/>'#10 +
    '  </struct>'#10 +
    '  <class name="TProbeBox`1" file="ProbeSamples.pas" line="21"/>'#10 +
    '  <function name="ProbeFree" visibility="public" line="24">'#10 +
    '    <parameters><parameter name="AValue" type="string" paramflags="const"/></parameters>'#10 +
    '    <retval type="Integer"/></function>'#10 +
    '</namespace>'#10;

procedure TIndexVerificationTests.Setup;
begin
  FOldLanguage := TAtlasLocale.Language;
end;

procedure TIndexVerificationTests.TearDown;
begin
  TAtlasLocale.Use(FOldLanguage);
end;

function TIndexVerificationTests.Compare(const ASource, AXml: string): TIndexVerificationResult;
begin
  Result := TIndexVerification.Compare(TIndexExtractor.ExtractText(ASource, 'ProbeSamples.pas', nil),
    TCompilerDoc.Parse(AXml));
end;

function TIndexVerificationTests.Run(const AResult: TIndexVerificationResult): TIndexVerificationRun;
begin
  Result := Default(TIndexVerificationRun);
  Result.Results := [AResult];
end;

function TIndexVerificationTests.CountOf(const AResult: TIndexVerificationResult;
  AKind: TIndexDeviationKind): Integer;
begin
  Result := Run(AResult).CountOf(AKind);
end;

function TIndexVerificationTests.Without(const AXml, AText: string): string;
begin
  Assert.IsTrue(Pos(AText, AXml) > 0, 'Text fehlt im Beispiel: ' + AText);
  Result := StringReplace(AXml, AText, '', []);
end;

procedure TIndexVerificationTests.DocIsReadWithKindsAndVisibility;
var
  mUnit: TCompilerUnit;
  mSymbol: TCompilerSymbol;
  mFound: Boolean;
begin
  mUnit := TCompilerDoc.Parse(cXml);
  Assert.AreEqual('ProbeSamples', mUnit.UnitName);
  Assert.AreEqual('Win32', mUnit.Platform_);
  mFound := False;
  for mSymbol in mUnit.Symbols do
  begin
    if (mSymbol.Name = 'FHidden') and (mSymbol.Container = 'TProbeBase') then
    begin
      mFound := True;
      Assert.IsTrue(mSymbol.Kind = TCompilerSymbolKind.Field);
      Assert.IsTrue(mSymbol.Visibility = TIndexVisibility.Private);
      Assert.AreEqual('Integer', mSymbol.TypeName);
    end;
  end;
  Assert.IsTrue(mFound, 'FHidden nicht gelesen');
  Assert.IsTrue(TCompilerDoc.ParseVisibility('class private', mSymbol.Visibility));
  Assert.IsTrue(mSymbol.Visibility = TIndexVisibility.StrictPrivate);
  Assert.IsFalse(TCompilerDoc.ParseVisibility('unbekannt', mSymbol.Visibility));
end;

procedure TIndexVerificationTests.EnumValuesAreNotCountedTwice;
var
  mUnit: TCompilerUnit;
  mSymbol: TCompilerSymbol;
  mCount: Integer;
begin
  mUnit := TCompilerDoc.Parse(cXml);
  mCount := 0;
  for mSymbol in mUnit.Symbols do
  begin
    if (mSymbol.Kind = TCompilerSymbolKind.EnumMember) and (mSymbol.Name = 'pkTwo') then
    begin
      Inc(mCount);
      Assert.AreEqual('TProbeKind', mSymbol.Container);
    end;
  end;
  // einmal als element, einmal als const des Aufzählungstyps; beide mit Umgebung TProbeKind (gleicher Schlüssel)
  Assert.AreEqual(2, mCount);
  Assert.AreEqual(0, Integer(Length(Compare(cSource, cXml).Deviations)));
end;

procedure TIndexVerificationTests.InheritedMembersAreIgnored;
var
  mUnit: TCompilerUnit;
  mSymbol: TCompilerSymbol;
begin
  mUnit := TCompilerDoc.Parse(cXml);
  for mSymbol in mUnit.Symbols do
  begin
    Assert.AreNotEqual('Free', mSymbol.Name);
    Assert.AreNotEqual('X', mSymbol.Name);
  end;
end;

procedure TIndexVerificationTests.BrokenXmlRaises;
begin
  Assert.WillRaise(
    procedure
    begin
      TCompilerDoc.Parse('<namespace name="A"><const></namespace>');
    end, EXmlError);
end;

procedure TIndexVerificationTests.OtherRootGivesAnEmptyUnit;
var
  mUnit: TCompilerUnit;
begin
  mUnit := TCompilerDoc.Parse('<symbols><uses name="System"/></symbols>');
  Assert.AreEqual('', mUnit.UnitName);
  Assert.AreEqual(0, Integer(Length(mUnit.Symbols)));
end;

procedure TIndexVerificationTests.MatchingUnitHasNoDeviations;
var
  mResult: TIndexVerificationResult;
begin
  mResult := Compare(cSource, cXml);
  Assert.AreEqual(0, Integer(Length(mResult.Deviations)), 'Abweichungen: ' + IntToStr(Length(mResult.Deviations)));
  Assert.AreEqual('ProbeSamples', mResult.UnitName);
  Assert.IsTrue(mResult.Compared >= 10);
end;

procedure TIndexVerificationTests.SymbolOnlyInCompilerIsMissingInIndex;
var
  mXml: string;
  mResult: TIndexVerificationResult;
begin
  mXml := StringReplace(cXml, '</namespace>', '  <const name="cNew" type="Integer" line="30"/></namespace>', []);
  mResult := Compare(cSource, mXml);
  Assert.AreEqual(1, CountOf(mResult, TIndexDeviationKind.MissingInIndex));
  Assert.AreEqual('cNew', mResult.Deviations[0].Symbol);
  Assert.AreEqual(30, mResult.Deviations[0].Line);
end;

procedure TIndexVerificationTests.SymbolOnlyInIndexIsReported;
var
  mResult: TIndexVerificationResult;
begin
  mResult := Compare(StringReplace(cSource, 'const cProbeConst = 42;', 'const cProbeConst = 42; cExtra = 1;', []),
    cXml);
  Assert.AreEqual(1, CountOf(mResult, TIndexDeviationKind.OnlyInIndex));
  Assert.AreEqual('cExtra', mResult.Deviations[0].Symbol);
end;

procedure TIndexVerificationTests.RecordDeclaredAsClassIsKindDiffers;
var
  mResult: TIndexVerificationResult;
begin
  mResult := Compare(cSource, StringReplace(StringReplace(cXml, '<struct name="TProbeBase"', '', []),
    '<class name="TProbeBox`1"', '<struct name="TProbeBox`1"', []));
  Assert.AreEqual(1, CountOf(mResult, TIndexDeviationKind.KindDiffers));
  Assert.AreEqual('TProbeBox', mResult.Deviations[0].Symbol);
end;

procedure TIndexVerificationTests.OtherVisibilityIsReported;
var
  mResult: TIndexVerificationResult;
begin
  mResult := Compare(cSource, StringReplace(cXml, 'name="FProtected" type="string" visibility="protected"',
    'name="FProtected" type="string" visibility="public"', []));
  Assert.AreEqual(1, CountOf(mResult, TIndexDeviationKind.VisibilityDiffers));
  Assert.AreEqual('TProbeBase.FProtected', mResult.Deviations[0].Symbol);
  Assert.AreEqual('public', mResult.Deviations[0].Compiler);
  Assert.AreEqual('protected', mResult.Deviations[0].Index);
end;

procedure TIndexVerificationTests.MissingOverloadIsParamCountDiffers;
var
  mResult: TIndexVerificationResult;
  mXml: string;
begin
  // dcc kennt eine Überladung mit zwei Parametern mehr: Parameterzahlen {1, 1, 2} gegen {1, 1}
  mXml := StringReplace(cXml, '<procedure name="Old"',
    '<procedure name="Over" visibility="public" procflags="overload" line="15"><parameters>' +
    '<parameter name="A" type="Integer"/><parameter name="B" type="Integer"/></parameters></procedure>' +
    '<procedure name="Old"', []);
  mResult := Compare(cSource, mXml);
  Assert.AreEqual(1, CountOf(mResult, TIndexDeviationKind.ParamCountDiffers));
  Assert.AreEqual('1, 1, 2', mResult.Deviations[0].Compiler);
  Assert.AreEqual('1, 1', mResult.Deviations[0].Index);
end;

procedure TIndexVerificationTests.OtherParameterTypeIsReported;
var
  mResult: TIndexVerificationResult;
begin
  mResult := Compare(cSource, StringReplace(cXml, '<parameter name="AValue" type="string" paramflags="const"/>' +
    '</parameters>'#10 + '    <retval', '<parameter name="AValue" type="Integer" paramflags="const"/>' +
    '</parameters>'#10 + '    <retval', []));
  Assert.AreEqual(1, CountOf(mResult, TIndexDeviationKind.ParamTypesDiffer));
  Assert.AreEqual('ProbeFree', mResult.Deviations[0].Symbol);
end;

procedure TIndexVerificationTests.DeprecatedWhereDccHasNoneIsHintDiffers;
var
  mSource: string;
  mResult: TIndexVerificationResult;
begin
  // der Index meldet deprecated an der Klasse, dcc nicht (#2991)
  mSource := StringReplace(cSource, 'TProbeBox<T> = class'#10 + '  end;', 'TProbeBox<T> = class'#10 +
    '  end deprecated ''Use Free instead'';', []);
  mResult := Compare(mSource, cXml);
  Assert.AreEqual(1, CountOf(mResult, TIndexDeviationKind.HintDiffers));
  Assert.AreEqual('TProbeBox', mResult.Deviations[0].Symbol);
  Assert.AreEqual('-', mResult.Deviations[0].Compiler);
  Assert.AreEqual('deprecated', mResult.Deviations[0].Index);
end;

procedure TIndexVerificationTests.MissingHintIsReported;
var
  mResult: TIndexVerificationResult;
begin
  mResult := Compare(cSource, StringReplace(cXml, ' symflags="deprecated"', ' symflags="platform"', []));
  Assert.AreEqual(1, CountOf(mResult, TIndexDeviationKind.HintDiffers));
  Assert.AreEqual('TProbeBase.Old', mResult.Deviations[0].Symbol);
  Assert.AreEqual('platform', mResult.Deviations[0].Compiler);
  Assert.AreEqual('deprecated', mResult.Deviations[0].Index);
end;

procedure TIndexVerificationTests.VariantFieldsAreCompared;
var
  mResult: TIndexVerificationResult;
begin
  mResult := Compare(StringReplace(cSource, '      1: (AsDouble: Double);'#10, '', []), cXml);
  Assert.AreEqual(1, CountOf(mResult, TIndexDeviationKind.MissingInIndex));
  Assert.AreEqual('TProbeRec.AsDouble', mResult.Deviations[0].Symbol);
end;

procedure TIndexVerificationTests.NamesIgnoreCaseAndGenericMark;
var
  mResult: TIndexVerificationResult;
begin
  mResult := Compare(StringReplace(cSource, 'TProbeBox<T>', 'tprobebox<T>', []), cXml);
  Assert.AreEqual(0, Integer(Length(mResult.Deviations)));
end;

procedure TIndexVerificationTests.VariablesAndAliasesAreNotCompared;
var
  mResult: TIndexVerificationResult;
begin
  // GProbe (var) steht nur im Index; ohne die Ausnahme wäre es eine Abweichung
  Assert.IsTrue(Pos('GProbe', cSource) > 0);
  mResult := Compare(StringReplace(cSource, 'var GProbe: Integer;', 'type TAlias = Integer; var GProbe: Integer;',
    []), cXml);
  Assert.AreEqual(0, Integer(Length(mResult.Deviations)));
end;

procedure TIndexVerificationTests.ReportsListCountsAndExamples;
var
  mRun: TIndexVerificationRun;
  mText: string;
  mXml: string;
begin
  TAtlasLocale.Use(TTextLanguage.German);
  mXml := StringReplace(cXml, ' symflags="deprecated"', '', []);
  mRun := Run(Compare(cSource, mXml));
  mText := TIndexVerificationReport.Markdown(mRun);
  Assert.IsTrue(Pos('1 Units', mText) > 0, mText);
  Assert.IsTrue(Pos('1 Abweichungen', mText) > 0, mText);
  Assert.IsTrue(Pos('anderer Hinweis: 1, z. B. ProbeSamples.TProbeBase.Old', mText) > 0, mText);
  Assert.IsTrue(Pos('| ProbeSamples | TProbeBase.Old |', mText) > 0, mText);
end;

procedure TIndexVerificationTests.JsonHasAllDeviations;
var
  mRun: TIndexVerificationRun;
  mRoot: TJSONObject;
  mItems: TJSONArray;
begin
  mRun := Run(Compare(cSource, Without(cXml, ' symflags="deprecated"')));
  mRun.NotInIndex := ['Foo'];
  mRoot := TJSONObject.ParseJSONValue(TIndexVerificationReport.Json(mRun)) as TJSONObject;
  try
    Assert.AreEqual(1, mRoot.GetValue<Integer>('format'));
    Assert.AreEqual(1, mRoot.GetValue<Integer>('deviationCount'));
    Assert.AreEqual(1, mRoot.GetValue<Integer>('counts.hintDiffers'));
    mItems := mRoot.GetValue<TJSONArray>('deviations');
    Assert.AreEqual(1, Integer(mItems.Count));
    Assert.AreEqual('hintDiffers', (mItems.Items[0] as TJSONObject).GetValue<string>('kind'));
    Assert.AreEqual('Foo', mRoot.GetValue<TJSONArray>('notInIndex').Items[0].Value);
  finally
    mRoot.Free;
  end;
end;

procedure TIndexVerificationTests.CleanRunSaysSo;
var
  mText: string;
begin
  TAtlasLocale.Use(TTextLanguage.German);
  mText := TIndexVerificationReport.Markdown(Run(Compare(cSource, cXml)));
  Assert.IsTrue(Pos('0 Abweichungen', mText) > 0, mText);
  Assert.IsTrue(Pos('Keine Abweichungen.', mText) > 0, mText);
end;

procedure TIndexVerificationTests.MatchingCountsSymbolsNotDeviations;
var
  mRun: TIndexVerificationRun;
  mText: string;
begin
  TAtlasLocale.Use(TTextLanguage.German);
  // Der Compiler nennt nur eine Routine, der Index viele Symbole: mehr Abweichungen als verglichene Symbole.
  mRun := Run(Compare(cSource, '<?xml version="1.0"?><namespace name="ProbeSamples">' +
    '<function name="ProbeFree" visibility="public" line="24">' +
    '<parameters><parameter name="AValue" type="string" paramflags="const"/></parameters>' +
    '<retval type="Integer"/></function></namespace>'));
  Assert.IsTrue(mRun.DeviationCount > mRun.ComparedCount, 'mehr Abweichungen als Symbole');
  mText := TIndexVerificationReport.Markdown(mRun);
  Assert.IsTrue(Pos('übereinstimmend: 1 Symbole', mText) > 0, mText);
end;

end.
