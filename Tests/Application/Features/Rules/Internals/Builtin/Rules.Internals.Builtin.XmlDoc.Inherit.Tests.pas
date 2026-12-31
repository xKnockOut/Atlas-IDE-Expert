unit Rules.Internals.Builtin.XmlDoc.Inherit.Tests;

// Tests der Regel xmldoc-inheritdoc (#2427): kopierte Doku an override,
// Interface-Umsetzung und Typ mit Vorfahrtyp, Gegenbeispiele, Korrektur mit
// gleichem Hover-Text (TDocLoader wie der Hover) und Option partial.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TXmlDocInheritRuleTests = class
  public
    [Test]
    procedure CopiedOverrideDocIsReported;
    [Test]
    procedure FixKeepsHoverText;
    [Test]
    procedure WhitespaceDoesNotCount;
    [Test]
    procedure DifferentOrExtraSectionIsSilent;
    [Test]
    procedure InheritDocAndMissingDocAreSilent;
    [Test]
    procedure WithoutOverrideIsSilent;
    [Test]
    procedure WithoutIndexIsSilent;
    [Test]
    procedure InterfaceImplementationIsReported;
    [Test]
    procedure CopiedTypeDocIsReported;
    [Test]
    procedure PartialReplacesEqualSections;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.DocLoader,
  Atlas.Common.Documents.Contract,
  Atlas.Text.Lines,
  Rules.Contract,
  Rules.Internals.Builtin.XmlDoc.Inherit,
  Atlas.Tests.RuleAssert,
  Rules.Internals.Profiles,
  Atlas.Tests.TextEdits,
  Atlas.Common.Findings.Contract;

const
  cFileName = 'C:\Projekt\Kunden.pas';
  cMessage = 'Die Doku von Lade wiederholt die von TKundenQuelle.Lade. Mit <inheritdoc/> bleibt sie gleich, ' +
    'wenn sich die Vorlage ändert.';
  cBaseDoc = '    /// <summary>Lädt den Kunden mit der Nummer ANummer.</summary>'#10 +
    '    /// <param name="ANummer">Kundennummer, größer 0.</param>'#10 +
    '    /// <returns>Name des Kunden oder leer.</returns>'#10;

/// <summary>Unit mit TKundenQuelle.Lade (Doku cBaseDoc) und TDbKundenQuelle.Lade mit ADoc und ADirective.</summary>
function Kunden(const ADoc, ADirective: string): string;
begin
  Result := 'unit Kunden;'#10'interface'#10'type'#10'  TKundenQuelle = class'#10'  public'#10 + cBaseDoc +
    '    function Lade(ANummer: Integer): string; virtual;'#10'  end;'#10#10 +
    '  TDbKundenQuelle = class(TKundenQuelle)'#10'  public'#10 + ADoc +
    '    function Lade(ANummer: Integer): string;' + ADirective + #10'  end;'#10'implementation'#10'end.';
end;

/// <summary>Leerer Index; die geprüfte Unit liefert der Regelkontext selbst.</summary>
function EmptyIndex: ISymbolIndex;
begin
  Result := TSymbolIndex.Create;
end;

function Findings(const ASource: string): TArray<TRuleFinding>; overload;
begin
  Result := TRuleAssert.IndexFindings(TXmlDocInheritRule.Create, ASource, EmptyIndex, '', '');
end;

function Findings(const ASource, AConfig: string): TArray<TRuleFinding>; overload;
begin
  Result := TRuleAssert.IndexFindings(TXmlDocInheritRule.Create, ASource, EmptyIndex, AConfig, '');
end;

/// <summary>Hover-Text von TDbKundenQuelle.Lade in ASource wie im Hover (TDocLoader über den Index).</summary>
function HoverText(const ASource: string): string;
var
  mIndex: ISymbolIndex;
  mResolver: TNameResolver;
  mLoader: TDocLoader;
  mUnit: TUnitIndex;
  mOwner, mMember: TResolvedSymbol;
  mReadText: TDocumentReadText;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText(ASource, cFileName, nil));
  Assert.IsTrue(mIndex.FindUnit('Kunden', mUnit));
  mReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := ASource;
      Result := SameText(AFileName, cFileName);
    end;
  mResolver := TNameResolver.Create(mIndex);
  try
    Assert.IsTrue(mResolver.ResolveTypeFrom(mUnit, 'TDbKundenQuelle', mOwner));
    Assert.IsTrue(mResolver.DeclaredMember(mOwner, 'Lade', mMember));
    mLoader := TDocLoader.Create(mResolver, mReadText);
    try
      Result := mLoader.Load(mMember, TTextLines.SplitLines(ASource), mMember.Range.StartPos.Line,
        False).ToPlainText;
    finally
      mLoader.Free;
    end;
  finally
    mResolver.Free;
  end;
end;

{ TXmlDocInheritRuleTests }

procedure TXmlDocInheritRuleTests.CopiedOverrideDocIsReported;
var
  mSource: string;
  mFound: TArray<TRuleFinding>;
begin
  Assert.IsFalse(TRuleProfiles.IsExperimental((TXmlDocInheritRule.Create as IRule).Descriptor.Id), 'Standard an');
  Assert.AreEqual('xmldoc-inheritdoc', (TXmlDocInheritRule.Create as IRule).Descriptor.Id);
  mSource := Kunden(cBaseDoc, ' override;');
  mFound := Findings(mSource);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(cMessage, mFound[0].Message);
  Assert.AreEqual(16, mFound[0].Range.StartPos.Line);
  Assert.AreEqual(13, mFound[0].Range.StartPos.Character);
  Assert.AreEqual(1, Integer(Length(mFound[0].Fixes)));
  Assert.AreEqual('Doku durch <inheritdoc/> ersetzen', mFound[0].Fixes[0].Title);
  Assert.AreEqual(Kunden('    /// <inheritdoc/>'#10, ' override;'), TTestEdits.ApplyFix(mSource, mFound[0].Fixes[0]));
end;

procedure TXmlDocInheritRuleTests.FixKeepsHoverText;
var
  mSource, mFixed: string;
  mFound: TArray<TRuleFinding>;
begin
  mSource := Kunden(cBaseDoc, ' override;');
  mFound := Findings(mSource);
  Assert.AreEqual(1, Integer(Length(mFound)));
  mFixed := TTestEdits.ApplyFix(mSource, mFound[0].Fixes[0]);
  Assert.AreNotEqual(mSource, mFixed);
  Assert.AreEqual(HoverText(mSource), HoverText(mFixed));
  Assert.AreEqual(0, Integer(Length(Findings(mFixed))), 'nach der Korrektur still');
end;

procedure TXmlDocInheritRuleTests.WhitespaceDoesNotCount;
begin
  Assert.AreEqual(1, Integer(Length(Findings(Kunden(
    '    /// <summary>Lädt den Kunden'#10'    ///   mit der Nummer ANummer.</summary>'#10 +
    '    /// <param name="ANummer">Kundennummer,   größer 0.</param>'#10 +
    '    /// <returns>Name des Kunden oder leer.</returns>'#10, ' override;')))));
end;

procedure TXmlDocInheritRuleTests.DifferentOrExtraSectionIsSilent;
begin
  // Abweichende Zusammenfassung.
  Assert.AreEqual(0, Integer(Length(Findings(Kunden(StringReplace(cBaseDoc, 'Lädt den', 'Liest den', []),
    ' override;')))));
  // Eigener zusätzlicher Abschnitt.
  Assert.AreEqual(0, Integer(Length(Findings(Kunden(cBaseDoc + '    /// <remarks>Aus KUNDE.</remarks>'#10,
    ' override;')))));
  // Fehlender Abschnitt: <inheritdoc/> würde ihn ergänzen, der Hover änderte sich.
  Assert.AreEqual(0, Integer(Length(Findings(Kunden('    /// <summary>Lädt den Kunden mit der Nummer ANummer.' +
    '</summary>'#10, ' override;')))));
end;

procedure TXmlDocInheritRuleTests.InheritDocAndMissingDocAreSilent;
begin
  Assert.AreEqual(0, Integer(Length(Findings(Kunden('    /// <inheritdoc/>'#10, ' override;')))));
  Assert.AreEqual(0, Integer(Length(Findings(Kunden('    /// <inheritdoc/>'#10 +
    '    /// <remarks>Liest aus der Tabelle KUNDE.</remarks>'#10, ' override;')))));
  Assert.AreEqual(0, Integer(Length(Findings(Kunden('', ' override;')))));
end;

procedure TXmlDocInheritRuleTests.WithoutOverrideIsSilent;
begin
  Assert.AreEqual(0, Integer(Length(Findings(Kunden(cBaseDoc, ' reintroduce;')))));
end;

procedure TXmlDocInheritRuleTests.WithoutIndexIsSilent;
begin
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TXmlDocInheritRule.Create,
    Kunden(cBaseDoc, ' override;')))));
end;

procedure TXmlDocInheritRuleTests.InterfaceImplementationIsReported;
const
  cQuelle = 'unit Quelle;'#10'interface'#10'type'#10'  IKundenQuelle = interface'#10 +
    '    /// <summary>Lädt den Kunden.</summary>'#10'    function Lade(ANummer: Integer): string;'#10'  end;'#10 +
    'implementation'#10'end.';
  cQuelleFile = 'C:\Projekt\Quelle.pas';
var
  mIndex: ISymbolIndex;
  mContext: TRuleContext;
  mFound: TArray<TRuleFinding>;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText(cQuelle, cQuelleFile, nil));
  mContext := TRuleAssert.EmptyContext;
  mContext.Index := mIndex;
  mContext.FileName := cFileName;
  mContext.Text := 'unit Kunden;'#10'interface'#10'uses'#10'  Quelle;'#10'type'#10 +
    '  TKunden = class(TInterfacedObject, IKundenQuelle)'#10'  public'#10 +
    '    /// <summary>Lädt den   Kunden.</summary>'#10'    function Lade(ANummer: Integer): string;'#10 +
    '  end;'#10'implementation'#10'end.';
  mContext.ReadFile :=
    function(const AFileName: string; out AData: TBytes): Boolean
    begin
      Result := SameText(AFileName, cQuelleFile);
      AData := TEncoding.UTF8.GetBytes(cQuelle);
    end;
  mFound := TRuleAssert.ContextFindings(TXmlDocInheritRule.Create, mContext, '');
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual('Die Doku von Lade wiederholt die von IKundenQuelle.Lade. Mit <inheritdoc/> bleibt sie gleich, ' +
    'wenn sich die Vorlage ändert.', mFound[0].Message);
  // Ohne lesbare Datei des Interfaces still.
  mContext.ReadFile := nil;
  Assert.AreEqual(0, Integer(Length(TRuleAssert.ContextFindings(TXmlDocInheritRule.Create, mContext, ''))));
end;

procedure TXmlDocInheritRuleTests.CopiedTypeDocIsReported;
var
  mSource: string;
  mFound: TArray<TRuleFinding>;
begin
  mSource := 'unit Kunden;'#10'interface'#10'type'#10'  /// <summary>Quelle für Kunden.</summary>'#10 +
    '  TKundenQuelle = class'#10'  end;'#10#10'  /// <summary>Quelle für Kunden.</summary>'#10 +
    '  TDbKundenQuelle = class(TKundenQuelle)'#10'  end;'#10'implementation'#10'end.';
  mFound := Findings(mSource);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual('Die Doku von TDbKundenQuelle wiederholt die von TKundenQuelle. Mit <inheritdoc/> bleibt sie ' +
    'gleich, wenn sich die Vorlage ändert.', mFound[0].Message);
  Assert.AreEqual(StringReplace(mSource, '  /// <summary>Quelle für Kunden.</summary>'#10'  TDbKunden',
    '  /// <inheritdoc/>'#10'  TDbKunden', []), TTestEdits.ApplyFix(mSource, mFound[0].Fixes[0]));
end;

procedure TXmlDocInheritRuleTests.PartialReplacesEqualSections;
const
  cPartial = '{"rules": {"xmldoc-inheritdoc": {"partial": true}}}';
var
  mSource: string;
  mFound: TArray<TRuleFinding>;
begin
  mSource := Kunden(StringReplace(cBaseDoc, 'Name des Kunden oder leer.', 'Name aus der Tabelle.', []),
    ' override;');
  Assert.AreEqual(0, Integer(Length(Findings(mSource))), 'Standard: nur ganz gleiche Blöcke');
  mFound := Findings(mSource, cPartial);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual('Die Doku von Lade wiederholt Abschnitte von TKundenQuelle.Lade (summary, param ANummer). ' +
    'Mit <inheritdoc/> bleiben sie gleich, wenn sich die Vorlage ändert.', mFound[0].Message);
  Assert.AreEqual('Gleiche Abschnitte durch <inheritdoc/> ersetzen', mFound[0].Fixes[0].Title);
  Assert.AreEqual(Kunden('    /// <inheritdoc/>'#10'    /// <returns>Name aus der Tabelle.</returns>'#10, ' override;'),
    TTestEdits.ApplyFix(mSource, mFound[0].Fixes[0]));
  Assert.AreEqual(HoverText(mSource), HoverText(TTestEdits.ApplyFix(mSource, mFound[0].Fixes[0])));
  // Ganz gleicher Block auch mit partial wie ohne.
  Assert.AreEqual(cMessage, Findings(Kunden(cBaseDoc, ' override;'), cPartial)[0].Message);
end;

initialization
  TDUnitX.RegisterTestFixture(TXmlDocInheritRuleTests);

end.
