unit Lsp.Internals.Documentation.Tests;

// Tests für XMLDoc in Hover, Parameter-Hint und Vervollständigung (#654,
// #415): Load mit <inheritdoc/> über Vorfahr, Interface, Vorfahrtyp und cref,
// fehlende Abschnitte vom Vorfahren, Locate für Typ, Typ.Mitglied, eigenes
// Mitglied und globale Namen, Targets, ToJson, HintsJson, Reader und
// SplitLines.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Pascal.XmlDoc,
  Atlas.Common.Documents.Contract;

type
  [TestFixture]
  TLspDocumentationTests = class
  private
    FIndex: ISymbolIndex;
    FResolver: TNameResolver;
    function MainUnit: TUnitIndex;
    function Member(const AType, AName: string): TResolvedSymbol;
    function BodyMember(const AName: string): TResolvedSymbol;
    function LoadBody(const ASymbol: TResolvedSymbol; AAtBody: Boolean;
      const AReadText: TDocumentReadText): TXmlDoc;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure LoadsCommentWithoutInheritDoc;
    [Test]
    procedure InheritsFromAncestorMember;
    [Test]
    procedure OwnSectionsWinMissingComeFromAncestor;
    [Test]
    procedure InheritsFromInterface;
    [Test]
    procedure InheritsTypeDocFromAncestorType;
    [Test]
    procedure InheritsFromCref;
    [Test]
    procedure WithoutSymbolKeepsOwnDoc;
    [Test]
    procedure UsesBodyDocWhenDeclarationHasNone;
    [Test]
    procedure DeclarationWinsBodyBecomesNote;
    [Test]
    procedure InheritDocAtBodyResolves;
    [Test]
    procedure OverloadsGetTheirOwnBody;
    [Test]
    procedure FreeRoutineUnchanged;
    [Test]
    procedure AtBodyOffKeepsOldBehaviour;
    [Test]
    procedure MissingFileNoBodyDoc;
    [Test]
    procedure LocatesTypesMembersAndGlobals;
    [Test]
    procedure TargetsResolveRefsAndExceptions;
    [Test]
    procedure ToJsonCarriesSectionsRunsAndLocations;
    [Test]
    procedure ToJsonOmitsLocationsInIdeUnits;
    /// <summary>#2426: Doku vom Rumpf trägt ihre Herkunft (Zeile 1-basiert).</summary>
    [Test]
    procedure ToJsonWritesOrigin;
    [Test]
    procedure ToJsonWritesImplementationNote;
    [Test]
    procedure HintsJsonPassesSettings;
    [Test]
    procedure ReaderPrefersOwnText;
    [Test]
    procedure SplitLinesHandlesAllLineBreaks;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Lsp.Internals.Documentation,
  Atlas.Common.Semantics.Hints.Settings;

const
  cBaseFile = 'C:\P\Basis.pas';
  cMainFile = 'C:\P\Haupt.pas';

  cUnitBase =
    'unit Basis;'#10 +
    'interface'#10 +
    'type'#10 +
    '  ELaufFehler = class(Exception);'#10 +
    '  /// <summary>Etwas Laufendes.</summary>'#10 +
    '  ILauf = interface'#10 +
    '    /// <summary>Läuft los.</summary>'#10 +
    '    procedure Lauf;'#10 +
    '  end;'#10 +
    '  /// <summary>Die Basis aller Formen.</summary>'#10 +
    '  TBasis = class'#10 +
    '    /// <summary>Zeichnet die Form.</summary>'#10 +
    '    /// <param name="AFarbe">Füllfarbe</param>'#10 +
    '    /// <remarks>Vorher <see cref="Breite"/> setzen.</remarks>'#10 +
    '    procedure Paint(AFarbe: Integer); virtual;'#10 +
    '    Breite: Integer;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'procedure TBasis.Paint(AFarbe: Integer);'#10 +
    'begin'#10 +
    'end;'#10 +
    'end.';

  cUnitMain =
    'unit Haupt;'#10 +
    'interface'#10 +
    'uses Basis;'#10 +
    'type'#10 +
    '  /// <inheritdoc/>'#10 +
    '  TKreis = class(TBasis)'#10 +
    '    /// <inheritdoc/>'#10 +
    '    procedure Paint(AFarbe: Integer); override;'#10 +
    '  end;'#10 +
    '  TQuadrat = class(TBasis)'#10 +
    '    /// <summary>Zeichnet vier Ecken.</summary>'#10 +
    '    /// <inheritdoc/>'#10 +
    '    procedure Paint(AFarbe: Integer); override;'#10 +
    '  end;'#10 +
    '  TLaeufer = class(TInterfacedObject, ILauf)'#10 +
    '    /// <inheritdoc/>'#10 +
    '    procedure Lauf;'#10 +
    '  end;'#10 +
    '/// <inheritdoc cref="TBasis.Paint"/>'#10 +
    'procedure Male(AFarbe: Integer);'#10 +
    '/// <summary>Zählt mit.</summary>'#10 +
    'var Zaehler: Integer;'#10 +
    'implementation'#10 +
    'procedure TKreis.Paint(AFarbe: Integer);'#10 +
    'begin'#10 +
    'end;'#10 +
    'procedure TQuadrat.Paint(AFarbe: Integer);'#10 +
    'begin'#10 +
    'end;'#10 +
    'procedure TLaeufer.Lauf;'#10 +
    'begin'#10 +
    'end;'#10 +
    'procedure Male(AFarbe: Integer);'#10 +
    'begin'#10 +
    'end;'#10 +
    'end.';

  cBodyFile = 'C:\P\Rumpf.pas';

  // Doku über den Rümpfen (#2426).
  cUnitBody =
    'unit Rumpf;'#10 +
    'interface'#10 +
    'uses Basis;'#10 +
    'type'#10 +
    '  TWerk = class(TBasis)'#10 +
    '    procedure Leer;'#10 +
    '    /// <summary>Von der Deklaration.</summary>'#10 +
    '    procedure Beide;'#10 +
    '    procedure Paint(AFarbe: Integer); override;'#10 +
    '    procedure Ueber(A: Integer); overload;'#10 +
    '    procedure Ueber(const S: string); overload;'#10 +
    '  end;'#10 +
    'procedure Frei;'#10 +
    'implementation'#10 +
    '/// <summary>Vom Rumpf.</summary>'#10 +
    'procedure TWerk.Leer;'#10 +
    'begin'#10 +
    'end;'#10 +
    '/// <summary>Rumpf von Beide.</summary>'#10 +
    'procedure TWerk.Beide;'#10 +
    'begin'#10 +
    'end;'#10 +
    '/// <inheritdoc/>'#10 +
    'procedure TWerk.Paint(AFarbe: Integer);'#10 +
    'begin'#10 +
    'end;'#10 +
    '/// <summary>Mit Zahl.</summary>'#10 +
    'procedure TWerk.Ueber(A: Integer);'#10 +
    'begin'#10 +
    'end;'#10 +
    '/// <summary>Mit Text.</summary>'#10 +
    'procedure TWerk.Ueber(const S: string);'#10 +
    'begin'#10 +
    'end;'#10 +
    '/// <summary>Freier Rumpf.</summary>'#10 +
    'procedure Frei;'#10 +
    'begin'#10 +
    'end;'#10 +
    'end.';

function ReadFiles: TDocumentReadText;
begin
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := True;
      if SameText(AFileName, cBaseFile) then
      begin
        AText := cUnitBase;
      end
      else if SameText(AFileName, cMainFile) then
      begin
        AText := cUnitMain;
      end
      else if SameText(AFileName, cBodyFile) then
      begin
        AText := cUnitBody;
      end
      else
      begin
        Result := False;
      end;
    end;
end;

function SymbolLine(const ASymbol: TResolvedSymbol): Integer;
begin
  Result := ASymbol.Range.StartPos.Line;
end;

{ TLspDocumentationTests }

function TLspDocumentationTests.MainUnit: TUnitIndex;
begin
  Assert.IsTrue(FIndex.FindUnit('Haupt', Result));
end;

function TLspDocumentationTests.Member(const AType, AName: string): TResolvedSymbol;
var
  mOwner: TResolvedSymbol;
begin
  Assert.IsTrue(FResolver.ResolveTypeFrom(MainUnit, AType, mOwner), AType);
  Assert.IsTrue(FResolver.DeclaredMember(mOwner, AName, Result), AType + '.' + AName);
end;

procedure TLspDocumentationTests.Setup;
begin
  FIndex := TSymbolIndex.Create;
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnitBase, cBaseFile, nil));
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnitMain, cMainFile, nil));
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnitBody, cBodyFile, nil));
  FResolver := TNameResolver.Create(FIndex);
end;

procedure TLspDocumentationTests.TearDown;
begin
  FResolver.Free;
  FIndex := nil;
end;

procedure TLspDocumentationTests.LoadsCommentWithoutInheritDoc;
var
  mDoc: TXmlDoc;
  mLines: TArray<string>;
begin
  mLines := TLspDocumentation.SplitLines(cUnitBase);
  // Zeile 14: procedure Paint im TBasis.
  mDoc := TLspDocumentation.Load(nil, Default(TResolvedSymbol), mLines, 14, nil);
  Assert.AreEqual('Zeichnet die Form.', mDoc.Summary);
  Assert.AreEqual(1, Integer(Length(mDoc.Params)));
  Assert.AreEqual('AFarbe', mDoc.Params[0].Name);
  Assert.IsFalse(mDoc.InheritDoc);
end;

procedure TLspDocumentationTests.InheritsFromAncestorMember;
var
  mSymbol: TResolvedSymbol;
  mDoc: TXmlDoc;
begin
  mSymbol := Member('TKreis', 'Paint');
  mDoc := TLspDocumentation.Load(FResolver, mSymbol, TLspDocumentation.SplitLines(cUnitMain), SymbolLine(mSymbol),
    ReadFiles());
  Assert.AreEqual('Zeichnet die Form.', mDoc.Summary);
  Assert.AreEqual(1, Integer(Length(mDoc.Params)));
  Assert.IsTrue(Pos('Breite', mDoc.Remarks) > 0, mDoc.Remarks);
end;

procedure TLspDocumentationTests.OwnSectionsWinMissingComeFromAncestor;
var
  mSymbol: TResolvedSymbol;
  mDoc: TXmlDoc;
begin
  mSymbol := Member('TQuadrat', 'Paint');
  mDoc := TLspDocumentation.Load(FResolver, mSymbol, TLspDocumentation.SplitLines(cUnitMain), SymbolLine(mSymbol),
    ReadFiles());
  Assert.AreEqual('Zeichnet vier Ecken.', mDoc.Summary);
  Assert.AreEqual(1, Integer(Length(mDoc.Params)), 'Parameter vom Vorfahren');
  Assert.AreEqual('Füllfarbe', mDoc.Params[0].Text);
end;

procedure TLspDocumentationTests.InheritsFromInterface;
var
  mSymbol: TResolvedSymbol;
  mDoc: TXmlDoc;
begin
  mSymbol := Member('TLaeufer', 'Lauf');
  mDoc := TLspDocumentation.Load(FResolver, mSymbol, TLspDocumentation.SplitLines(cUnitMain), SymbolLine(mSymbol),
    ReadFiles());
  Assert.AreEqual('Läuft los.', mDoc.Summary);
end;

procedure TLspDocumentationTests.InheritsTypeDocFromAncestorType;
var
  mSymbol: TResolvedSymbol;
  mDoc: TXmlDoc;
begin
  Assert.IsTrue(FResolver.ResolveTypeFrom(MainUnit, 'TKreis', mSymbol));
  mDoc := TLspDocumentation.Load(FResolver, mSymbol, TLspDocumentation.SplitLines(cUnitMain), SymbolLine(mSymbol),
    ReadFiles());
  Assert.AreEqual('Die Basis aller Formen.', mDoc.Summary);
end;

procedure TLspDocumentationTests.InheritsFromCref;
var
  mSymbol: TResolvedSymbol;
  mDoc: TXmlDoc;
begin
  Assert.IsTrue(FResolver.ResolveNameFrom(MainUnit, 'Male', mSymbol));
  mDoc := TLspDocumentation.Load(FResolver, mSymbol, TLspDocumentation.SplitLines(cUnitMain), SymbolLine(mSymbol),
    ReadFiles());
  Assert.AreEqual('Zeichnet die Form.', mDoc.Summary);
end;

procedure TLspDocumentationTests.WithoutSymbolKeepsOwnDoc;
var
  mSymbol: TResolvedSymbol;
  mDoc: TXmlDoc;
begin
  mSymbol := Member('TKreis', 'Paint');
  // Ohne Resolver bzw. ohne Lesefunktion bleibt nur der eigene (leere) Kommentar.
  mDoc := TLspDocumentation.Load(nil, mSymbol, TLspDocumentation.SplitLines(cUnitMain), SymbolLine(mSymbol), nil);
  Assert.IsTrue(mDoc.InheritDoc);
  Assert.AreEqual('', mDoc.Summary);
  mDoc := TLspDocumentation.Load(FResolver, mSymbol, TLspDocumentation.SplitLines(cUnitMain), SymbolLine(mSymbol),
    nil);
  Assert.AreEqual('', mDoc.Summary, 'Basis.pas nicht lesbar');
end;

function TLspDocumentationTests.BodyMember(const AName: string): TResolvedSymbol;
var
  mUnit: TUnitIndex;
  mOwner: TResolvedSymbol;
begin
  Assert.IsTrue(FIndex.FindUnit('Rumpf', mUnit));
  Assert.IsTrue(FResolver.ResolveTypeFrom(mUnit, 'TWerk', mOwner));
  Assert.IsTrue(FResolver.DeclaredMember(mOwner, AName, Result), 'TWerk.' + AName);
end;

function TLspDocumentationTests.LoadBody(const ASymbol: TResolvedSymbol; AAtBody: Boolean;
  const AReadText: TDocumentReadText): TXmlDoc;
begin
  Result := TLspDocumentation.Load(FResolver, ASymbol, TLspDocumentation.SplitLines(cUnitBody), SymbolLine(ASymbol),
    AReadText, AAtBody);
end;

procedure TLspDocumentationTests.UsesBodyDocWhenDeclarationHasNone;
var
  mDoc: TXmlDoc;
begin
  mDoc := LoadBody(BodyMember('Leer'), True, ReadFiles());
  Assert.AreEqual('Vom Rumpf.', mDoc.Summary);
  Assert.AreEqual(cBodyFile, mDoc.BodyFile);
  Assert.AreEqual(15, mDoc.BodyLine, 'Zeile von procedure TWerk.Leer');
end;

procedure TLspDocumentationTests.DeclarationWinsBodyBecomesNote;
var
  mDoc: TXmlDoc;
  mIndex: Integer;
begin
  mDoc := LoadBody(BodyMember('Beide'), True, ReadFiles());
  Assert.AreEqual('Von der Deklaration.', mDoc.Summary);
  Assert.AreEqual('', mDoc.BodyFile, 'Doku kommt von der Deklaration');
  mIndex := mDoc.IndexOf(TXmlDocSectionKind.ImplementationNote);
  Assert.IsTrue(mIndex >= 0, 'Anmerkung zur Umsetzung');
  Assert.AreEqual('Rumpf von Beide.', mDoc.Sections[mIndex].Runs[0].Text);
end;

procedure TLspDocumentationTests.InheritDocAtBodyResolves;
var
  mDoc: TXmlDoc;
begin
  mDoc := LoadBody(BodyMember('Paint'), True, ReadFiles());
  Assert.AreEqual('Zeichnet die Form.', mDoc.Summary);
  Assert.AreEqual(1, Integer(Length(mDoc.Params)), 'Parameter vom Vorfahren');
  Assert.AreEqual(23, mDoc.BodyLine);
end;

procedure TLspDocumentationTests.OverloadsGetTheirOwnBody;
var
  mFirst, mSecond: TResolvedSymbol;
begin
  mFirst := BodyMember('Ueber');
  Assert.AreEqual(9, mFirst.SelectionRange.StartPos.Line, 'Erste Überladung');
  Assert.AreEqual('Mit Zahl.', LoadBody(mFirst, True, ReadFiles()).Summary);
  // Zweite Überladung: Zeile 10, Name an derselben Spalte.
  mSecond := mFirst;
  mSecond.Range.StartPos.Line := 10;
  mSecond.SelectionRange.StartPos.Line := 10;
  Assert.AreEqual('Mit Text.', LoadBody(mSecond, True, ReadFiles()).Summary);
end;

procedure TLspDocumentationTests.FreeRoutineUnchanged;
var
  mUnit: TUnitIndex;
  mSymbol: TResolvedSymbol;
begin
  Assert.IsTrue(FIndex.FindUnit('Rumpf', mUnit));
  Assert.IsTrue(FResolver.ResolveNameFrom(mUnit, 'Frei', mSymbol));
  Assert.AreEqual('', LoadBody(mSymbol, True, ReadFiles()).Summary);
end;

procedure TLspDocumentationTests.AtBodyOffKeepsOldBehaviour;
begin
  Assert.IsTrue(LoadBody(BodyMember('Leer'), False, ReadFiles()).IsEmpty);
end;

procedure TLspDocumentationTests.MissingFileNoBodyDoc;
var
  mNone: TDocumentReadText;
begin
  mNone :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := '';
      Result := False;
    end;
  Assert.IsTrue(LoadBody(BodyMember('Leer'), True, mNone).IsEmpty);
end;

procedure TLspDocumentationTests.LocatesTypesMembersAndGlobals;
var
  mFound: TResolvedSymbol;
begin
  Assert.IsTrue(FResolver.LocateCref(MainUnit, '', 'TBasis', mFound));
  Assert.AreEqual('TBasis', mFound.Name);
  Assert.IsTrue(FResolver.LocateCref(MainUnit, '', 'TBasis.Paint(System.Int32)', mFound));
  Assert.AreEqual('Paint', mFound.Name);
  Assert.AreEqual(cBaseFile, mFound.FileName);
  Assert.IsTrue(FResolver.LocateCref(MainUnit, 'TBasis', 'Breite', mFound), 'Eigenes Mitglied');
  Assert.AreEqual('Breite', mFound.Name);
  Assert.IsTrue(FResolver.LocateCref(MainUnit, '', 'Zaehler', mFound), 'Globale Variable');
  Assert.AreEqual(cMainFile, mFound.FileName);
  Assert.IsFalse(FResolver.LocateCref(MainUnit, '', 'Unbekannt', mFound));
  Assert.IsFalse(FResolver.LocateCref(MainUnit, '', '  ', mFound));
  Assert.IsFalse(FResolver.LocateCref(MainUnit, '', 'Integer', mFound), 'Eingebaute Typen nicht');
end;

procedure TLspDocumentationTests.TargetsResolveRefsAndExceptions;
var
  mDoc: TXmlDoc;
  mTargets: TArray<TDocTarget>;
begin
  mDoc := TXmlDoc.Parse('<summary>Siehe <see cref="TBasis"/> und <see cref="TBasis"/>, nicht ' +
    '<see cref="Gibtsnicht"/>.</summary><exception cref="ELaufFehler">bei Fehler</exception>');
  mTargets := TLspDocumentation.Targets(FResolver, MainUnit, '', mDoc);
  Assert.AreEqual(2, Integer(Length(mTargets)), 'Doppelte einmal, unbekannte fehlen');
  Assert.AreEqual('TBasis', mTargets[0].Cref);
  Assert.AreEqual(cBaseFile, mTargets[0].FileName);
  Assert.AreEqual('Basis', mTargets[0].UnitName);
  Assert.AreEqual(10, mTargets[0].Line);
  Assert.AreEqual(2, mTargets[0].Character);
  Assert.AreEqual('ELaufFehler', mTargets[1].Name);
  Assert.AreEqual(0, Integer(Length(TLspDocumentation.Targets(nil, MainUnit, '', mDoc))));
  mTargets := nil;
end;

procedure TLspDocumentationTests.ToJsonCarriesSectionsRunsAndLocations;
var
  mDoc: TXmlDoc;
  mTarget: TDocTarget;
  mJson: TJSONObject;
  mText: string;
begin
  mDoc := TXmlDoc.Parse('<summary><b>Fett</b> und <see cref="TBasis"/></summary>' +
    '<param name="A">Wert</param><exception cref="ELaufFehler">kaputt</exception>');
  mTarget := Default(TDocTarget);
  mTarget.Cref := 'TBasis';
  mTarget.Name := 'TBasis';
  mTarget.UnitName := 'Basis';
  mTarget.FileName := cBaseFile;
  mTarget.Line := 10;
  mTarget.Character := 2;
  mJson := TLspDocumentation.ToJson(mDoc, [mTarget]);
  try
    mText := mJson.ToJSON;
    Assert.AreEqual(3, (mJson.GetValue('sections') as TJSONArray).Count);
    Assert.Contains(mText, '"kind":"summary"');
    Assert.Contains(mText, '"bold":true');
    Assert.Contains(mText, '"target":"TBasis","name":"TBasis","unit":"Basis"');
    Assert.Contains(mText, '"line":10,"character":2');
    Assert.Contains(mText, '"kind":"param","name":"A"');
    // Exception ohne Fundort: kein "ref".
    Assert.IsFalse(Pos('"ref":{', mText) > 0, mText);
  finally
    mJson.Free;
  end;
  mJson := TLspDocumentation.ToJson(Default(TXmlDoc), nil);
  try
    Assert.AreEqual('{"sections":[]}', mJson.ToJSON);
  finally
    mJson.Free;
  end;
end;

procedure TLspDocumentationTests.ToJsonWritesOrigin;
var
  mDoc: TXmlDoc;
  mJson: TJSONObject;
begin
  mDoc := TXmlDoc.Parse('<summary>Am Rumpf</summary>');
  mDoc.BodyFile := cBaseFile;
  mDoc.BodyLine := 11;
  mJson := TLspDocumentation.ToJson(mDoc, nil);
  try
    Assert.AreEqual(cBaseFile, mJson.GetValue<string>('origin.file'));
    Assert.AreEqual(12, mJson.GetValue<Integer>('origin.line'));
  finally
    mJson.Free;
  end;
  // Doku an der Deklaration: ohne Herkunft.
  mDoc.BodyFile := '';
  mJson := TLspDocumentation.ToJson(mDoc, nil);
  try
    Assert.IsNull(mJson.GetValue('origin'));
  finally
    mJson.Free;
  end;
end;

procedure TLspDocumentationTests.ToJsonWritesImplementationNote;
var
  mDoc: TXmlDoc;
  mJson: TJSONObject;
  mText: string;
begin
  mDoc := TXmlDoc.Parse('<summary>Oben</summary>').WithImplementationNote(TXmlDoc.Parse('<summary>Unten</summary>'));
  mJson := TLspDocumentation.ToJson(mDoc, nil);
  try
    mText := mJson.ToJSON;
    Assert.Contains(mText, '"kind":"implementationNote"');
    Assert.Contains(mText, '"text":"Unten"');
    Assert.IsNull(mJson.GetValue('origin'));
  finally
    mJson.Free;
  end;
end;

procedure TLspDocumentationTests.ToJsonOmitsLocationsInIdeUnits;
var
  mDoc: TXmlDoc;
  mTarget: TDocTarget;
  mJson: TJSONObject;
  mText: string;
begin
  mDoc := TXmlDoc.Parse('<summary>Wie <see cref="TForm"/></summary><exception cref="EFormFehler">x</exception>');
  mTarget := Default(TDocTarget);
  mTarget.Cref := 'TForm';
  mTarget.Name := 'TForm';
  mTarget.UnitName := 'Vcl.Forms';
  mTarget.FileName := 'atlas-ide:Vcl.Forms.pas';
  mTarget.Line := 3;
  mTarget.Character := 2;
  mJson := TLspDocumentation.ToJson(mDoc, [mTarget]);
  try
    mText := mJson.ToJSON;
    // Name und Unit bleiben, ein Fundort (und damit ein Sprungziel) fehlt.
    Assert.Contains(mText, '"target":"TForm","name":"TForm","unit":"Vcl.Forms"');
    Assert.IsFalse(Pos('atlas-ide:', mText) > 0, mText);
    Assert.IsFalse(Pos('"file"', mText) > 0, mText);
  finally
    mJson.Free;
  end;
end;

procedure TLspDocumentationTests.HintsJsonPassesSettings;
var
  mHints: THintSettings;
  mJson: TJSONObject;
begin
  mHints := THintSettings.Default;
  mHints.XmlDocExpand := THintSettings.cExpandExpanded;
  mHints.XmlDocMaxLines := 12;
  mJson := TLspDocumentation.HintsJson(mHints);
  try
    Assert.AreEqual('{"expand":"expanded","maxLines":12,"xmlDocAtBody":true}', mJson.ToJSON);
  finally
    mJson.Free;
  end;
  mHints.XmlDocExpand := THintSettings.cExpandCollapsed;
  mHints.XmlDocMaxLines := 0;
  mHints.XmlDocAtBody := False;
  mJson := TLspDocumentation.HintsJson(mHints);
  try
    Assert.AreEqual('{"expand":"collapsed","maxLines":0,"xmlDocAtBody":false}', mJson.ToJSON);
  finally
    mJson.Free;
  end;
end;

procedure TLspDocumentationTests.ReaderPrefersOwnText;
var
  mReader: TDocumentReadText;
  mText: string;
begin
  mReader := TLspDocumentation.Reader(cMainFile, 'ungespeichert', ReadFiles());
  Assert.IsTrue(mReader('c:\p\haupt.pas', mText));
  Assert.AreEqual('ungespeichert', mText, 'Editorinhalt vor der Datei');
  Assert.IsTrue(mReader(cBaseFile, mText));
  Assert.AreEqual(cUnitBase, mText);
  Assert.IsFalse(mReader('C:\P\Fehlt.pas', mText));
  mReader := TLspDocumentation.Reader(cMainFile, 'x', nil);
  Assert.IsFalse(mReader(cBaseFile, mText), 'Ohne Lesefunktion nur die eigene Datei');
  mReader := nil;
end;

procedure TLspDocumentationTests.SplitLinesHandlesAllLineBreaks;
var
  mLines: TArray<string>;
begin
  mLines := TLspDocumentation.SplitLines('a'#13#10'b'#10'c'#13'd');
  Assert.AreEqual(4, Integer(Length(mLines)));
  Assert.AreEqual('a', mLines[0]);
  Assert.AreEqual('d', mLines[3]);
  mLines := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TLspDocumentationTests);

end.
