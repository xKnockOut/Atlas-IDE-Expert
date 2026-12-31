unit Lsp.Adapters.Hover.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Lsp.Adapters.Hover;

type
  [TestFixture]
  TLspHoverTests = class
  private
    FIndex: ISymbolIndex;
    FResolver: TNameResolver;
    function InfoAt(const AMarker: string): THoverInfo; overload;
    function InfoAt(const AMarker: string; AOccurrence: Integer): THoverInfo; overload;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ShowsDeclarationAndDocumentation;
    [Test]
    procedure ShowsMembersFromOtherUnits;
    [Test]
    procedure ShowsLocals;
    [Test]
    procedure ShowsUnitNames;
    [Test]
    procedure NothingForUnknownNames;
    [Test]
    procedure FormatsParameterDocumentation;
    [Test]
    procedure KeepsCrefNamesInDocumentation;
    [Test]
    procedure InheritsDocumentationFromAncestor;
    [Test]
    procedure ReadsEachFileOnceForAClassHover;
    [Test]
    procedure WritesMarkdown;
    [Test]
    procedure WritesPlainText;
    [Test]
    procedure WritesPlainTextWithValueAndDeprecation;
    [Test]
    procedure PlainTextKeepsLiteralAsterisks;
    [Test]
    procedure AtlasPartsForTooltip;
    [Test]
    procedure DetectsMarkdownSupport;
    [Test]
    procedure LinksLibrarySymbolsToDocWiki;
    [Test]
    procedure ShowsNumberNotations;
    [Test]
    procedure ShowsConstantAndEnumValues;
    /// <summary>Ausdrücklich zugewiesene Werte gelten, die folgenden zählen von dort weiter (#4584).</summary>
    [Test]
    procedure CountsOnFromFixedEnumValues;
    [Test]
    procedure ShowsDeprecation;
    [Test]
    procedure KeepsMemberDeprecationAtMember;
    /// <summary>#38: Elemente von Mengenkonstanten, Basistyp und Anzahl bei Mengentypen, Text von
    /// Resourcestrings auch an der Verwendungsstelle.</summary>
    [Test]
    procedure ShowsSetsAndResourceStrings;
    [Test]
    procedure HintsUnknownDataFieldNames;
    /// <summary>#1123: Begründung über der Deklaration und im Rumpf der Implementierung.</summary>
    [Test]
    procedure ShowsRationaleOfDeclarationAndBody;
    [Test]
    procedure ShowsRationaleOfUnit;
    [Test]
    procedure WritesRationale;
    /// <summary>Neu zugewiesene Namen nennen Ziel, Zahl und Zeilen der Zuweisungen (#712).</summary>
    [Test]
    procedure ReassignedNamesInAtlasPart;
    /// <summary>Die Neu-Zuweisung rechnet nur, was die Art des Symbols braucht: lokale Namen und Parameter nur in
    /// der Routine an der Stelle, Felder über die Datei, Typen und Routinen gar nicht. Vorher lief bei jedem Hover
    /// die ganze Datei mit Namensauflösung (große Units: Sekunden).</summary>
    [Test]
    procedure ReassignedScopeFollowsSymbolKind;
    /// <summary>Lokaler Name mit Art „variable“ zählt im engen Ausschnitt dieselben Zuweisungen.</summary>
    [Test]
    procedure ReassignedLocalWithKindVariable;
    /// <summary>Mehrere Namen in einer Deklaration (A, B: Integer) zeigen nur den gehoverten Namen mit seinem
    /// Typ: Variablen, Felder, Parameter, lokale Variablen, an der Deklaration und an der Verwendung.</summary>
    [Test]
    procedure ShowsOnlyHoveredNameOfGroup;
    /// <summary>Aufzählung über mehrere Zeilen mit Kommentar je Wert: der Hover zeigt alle Werte.</summary>
    [Test]
    procedure ShowsAllValuesOfMultilineEnumeration;
    /// <summary>#2426: Doku nur über dem Rumpf zeigt der Hover an Deklaration, Rumpf und Aufruf.</summary>
    [Test]
    procedure HoverOnDeclarationShowsBodyDoc;
    [Test]
    procedure HoverOnBodyShowsBodyDoc;
    [Test]
    procedure HoverOnCallShowsBodyDoc;
    /// <summary>#2426: Mit hints.xmlDocAtBody = false bleibt die Doku am Rumpf aus.</summary>
    [Test]
    procedure HoverWithoutAtBodyIgnoresBodyDoc;
    /// <summary>#3076: Mitglieder im Hover über Records, nach der Hover-Stelle gefiltert.</summary>
    [Test]
    procedure RecordShowsMemberTable;
    [Test]
    procedure RoutineShowsRaises;
    [Test]
    procedure RoutineShowsEffects;
    [Test]
    procedure EffectsCanBeSwitchedOff;
  end;

implementation

uses
  System.Generics.Collections,
  System.SysUtils,
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Parser,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Pascal.XmlDoc,
  Atlas.Common.Rationale.Contract,
  Lsp.Internals.Hover.DocWiki,
  Atlas.Common.Semantics.RoutineEffects,
  Atlas.Common.Semantics.Reassigned,
  Atlas.Tests.SourceText;

const
  // Formulardatei für die Feldnamen (#461).
  cOrdersForm =
    'object frmOrders: TfrmOrders'#13#10 +
    '  object qryOrders: TSQLQuery'#13#10 +
    '    SQL.Strings = ('#13#10 +
    '      ''select CUSTOMER_ID, CURRENCY from ORDERS where ID = :Id'')'#13#10 +
    '  end'#13#10 +
    '  object qryAll: TSQLQuery'#13#10 +
    '    SQL.Strings = ('#13#10 +
    '      ''select * from ORDERS'')'#13#10 +
    '  end'#13#10 +
    'end'#13#10;

  cWerkzeugFile = 'C:\P\Werkzeug.pas';

  cUnitWerkzeug =
    '/// <summary>Werkzeuge zum Rechnen.</summary>'#10 +
    'unit Werkzeug;'#10 +
    '// NOTE: Nur fuer die Tests.'#10 +
    'interface'#10 +
    'type'#10 +
    '  TRechner = class'#10 +
    '    // WHY: Ganzzahlen genuegen, siehe #312.'#10 +
    '    /// <summary>Addiert zwei Zahlen.</summary>'#10 +
    '    /// <param name="A">Erster Wert</param>'#10 +
    '    function Summe(A, B: Integer): Integer;'#10 +
    '  end;'#10 +
    '  TFarbe = (Rot, Gruen, Blau);'#10 +
    '  TDBGridFilter = class'#10 +
    '  end;'#10 +
    '  TDBGridFilterColumns = class'#10 +
    '    /// <summary>'#10 +
    '    ///   Erstellt die Collection und bindet sie an den besitzenden'#10 +
    '    ///   <see cref="TDBGridFilter"/>.'#10 +
    '    /// </summary>'#10 +
    '    /// <param name="AOwner">Der besitzende TDBGridFilter.</param>'#10 +
    '    constructor Create(AOwner: TDBGridFilter);'#10 +
    '  end;'#10 +
    '  EZeichnen = class'#10 +
    '  end;'#10 +
    '  TBasis = class'#10 +
    '    /// <summary>Zeichnet <paramref name="X"/>.</summary>'#10 +
    '    /// <param name="X">Breite</param>'#10 +
    '    /// <exception cref="EZeichnen">Bei Fehlern.</exception>'#10 +
    '    procedure Zeichne(X: Integer); virtual;'#10 +
    '  end;'#10 +
    '  TAbgeleitet = class(TBasis)'#10 +
    '    /// <inheritdoc/>'#10 +
    '    /// <remarks>Eigene Bemerkung.</remarks>'#10 +
    '    procedure Zeichne(X: Integer); override;'#10 +
    '  end;'#10 +
    'const'#10 +
    '  Grenze = $10;'#10 +
    'procedure Alt; deprecated ''Neu verwenden'';'#10 +
    'implementation'#10 +
    'procedure Alt;'#10 +
    'begin'#10 +
    'end;'#10 +
    'function TRechner.Summe(A, B: Integer): Integer;'#10 +
    'begin'#10 +
    '  // HACK: Ueberlauf wird nicht geprueft.'#10 +
    '  Result := A + B;'#10 +
    'end;'#10 +
    'end.';

  cUnitHaupt =
    'unit Haupt;'#10 +
    'interface'#10 +
    'uses Werkzeug;'#10 +
    'implementation'#10 +
    '/// Zählt die Aufrufe.'#10 +
    'var Zaehler: Integer;'#10 +
    'procedure Lauf;'#10 +
    'var'#10 +
    '  R: TRechner;'#10 +
    '  F: TDBGridFilterColumns;'#10 +
    '  D: TAbgeleitet;'#10 +
    'begin'#10 +
    '  Zaehler := R.Summe(1, 2);'#10 +
    '  F := TDBGridFilterColumns.Create(nil);'#10 +
    '  D.Zeichne(1);'#10 +
    '  Zaehler := Grenze + Ord(Blau) + Ord(Gruen) + 255;'#10 +
    '  Alt;'#10 +
    '  Unbekannt;'#10 +
    'end;'#10 +
    'end.';

{ TLspHoverTests }

const
  cUnitGruppen =
    'unit Gruppen;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TPunkt = class'#10 +
    '    FLinks, FOben: Integer; // Ecke'#10 +
    '  end;'#10 +
    'var'#10 +
    '  mTest1, mTest2, mTest3: string;'#10 +
    'implementation'#10 +
    'procedure Teile(A, B: Integer; const C, D: string);'#10 +
    'var'#10 +
    '  mErster, mZweiter: TPunkt;'#10 +
    'begin'#10 +
    '  mTest2 := C + D;'#10 +
    '  mZweiter.FOben := A + B;'#10 +
    'end;'#10 +
    'end.';

  /// <summary>System.pas (Delphi 13): deprecated gehört zu DisposeOf, nicht zu TObject (#2991).</summary>
  cUnitObjekt =
    'unit Objekt;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TObjekt = class'#10 +
    '  public'#10 +
    '    procedure Free;'#10 +
    '    procedure DisposeOf; {$IFNDEF AUTOREFCOUNT} inline; deprecated ''Use Free instead''; {$ENDIF}'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'procedure Lauf(O: TObjekt);'#10 +
    'begin'#10 +
    '  O.DisposeOf;'#10 +
    'end;'#10 +
    'end.';

  cUnitXmlTypes =
    'unit XmlTypes;'#10 +
    'interface'#10 +
    'type'#10 +
    '  { Token-Arten der XML-Syntaxhervorhebung }'#10 +
    '  TXmlTokenKind = ('#10 +
    '    tkText,       // Text zwischen Tags'#10 +
    '    tkTagName,    // Tag-Namen und Attributnamen'#10 +
    '    tkEquals,     // = zwischen Attributname und -wert'#10 +
    '    tkAttrValue,  // Attributwert inkl. Anfuehrungszeichen'#10 +
    '    tkEntity,     // &name; &#123; &#x1F;'#10 +
    '    tkComment,    // <!-- ... --> (inkl. Begrenzer)'#10 +
    '    tkCData,      // <![CDATA[ ... ]]> (inkl. Begrenzer)'#10 +
    '    tkPI,         // <?ziel daten?> inkl. XML-Deklaration'#10 +
    '    tkDocType,    // <!DOCTYPE ...> inkl. interner DTD'#10 +
    '    tkInvalid     // Zeichen, die an dieser Stelle nicht erlaubt sind'#10 +
    '  );'#10 +
    'implementation'#10 +
    'var'#10 +
    '  mKind: TXmlTokenKind;'#10 +
    'end.';

/// <summary>Hover in AText (Datei AFileName, allein im Index).</summary>
function TextInfoAt(const AText, AFileName, AMarker: string; AOccurrence: Integer): THoverInfo;
var
  mIndex: ISymbolIndex;
  mResolver: TNameResolver;
  mTree: TSyntaxTree;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText(AText, AFileName, nil));
  mResolver := TNameResolver.Create(mIndex);
  try
    mTree := TPascalParser.Parse(AText);
    try
      Result := TLspHover.InfoAt(THoverSource.Create(mResolver, mIndex, nil), mTree, AText, AFileName,
        TTestSource.PositionOf(AText, AMarker, AOccurrence));
    finally
      mTree.Free;
    end;
  finally
    mResolver.Free;
  end;
end;

function GroupInfoAt(const AMarker: string; AOccurrence: Integer): THoverInfo;
begin
  Result := TextInfoAt(cUnitGruppen, 'C:\P\Gruppen.pas', AMarker, AOccurrence);
end;

function TLspHoverTests.InfoAt(const AMarker: string): THoverInfo;
begin
  Result := InfoAt(AMarker, 1);
end;

function TLspHoverTests.InfoAt(const AMarker: string; AOccurrence: Integer): THoverInfo;
var
  mTree: TSyntaxTree;
begin
  mTree := TPascalParser.Parse(cUnitHaupt);
  try
    Result := TLspHover.InfoAt(THoverSource.Create(FResolver, FIndex,
      function(const AFileName: string; out AText: string): Boolean
      begin
        Result := SameText(AFileName, cWerkzeugFile);
        AText := cUnitWerkzeug;
      end), mTree, cUnitHaupt, 'C:\P\Haupt.pas', TTestSource.PositionOf(cUnitHaupt, AMarker, AOccurrence));
  finally
    mTree.Free;
  end;
end;

procedure TLspHoverTests.Setup;
begin
  FIndex := TSymbolIndex.Create;
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnitWerkzeug, cWerkzeugFile, nil));
  FResolver := TNameResolver.Create(FIndex);
end;

procedure TLspHoverTests.TearDown;
begin
  FResolver.Free;
  FIndex := nil;
end;

procedure TLspHoverTests.ShowsDeclarationAndDocumentation;
var
  mInfo: THoverInfo;
begin
  mInfo := InfoAt('Zaehler :=');
  Assert.AreEqual('Zaehler: Integer;', mInfo.Declaration);
  Assert.AreEqual('Zählt die Aufrufe.', mInfo.Documentation);
  Assert.AreEqual('', mInfo.UnitName);
end;

procedure TLspHoverTests.ShowsMembersFromOtherUnits;
var
  mInfo: THoverInfo;
begin
  mInfo := InfoAt('Summe');
  Assert.AreEqual('function Summe(A, B: Integer): Integer;', mInfo.Declaration);
  Assert.AreEqual('Addiert zwei Zahlen.'#10#10'*A*: Erster Wert', mInfo.Documentation);
  Assert.AreEqual('Werkzeug', mInfo.UnitName);
  // Eigene Units haben keine DocWiki-Seite.
  Assert.AreEqual('', mInfo.DocWikiUrl);
end;

procedure TLspHoverTests.ShowsLocals;
var
  mInfo: THoverInfo;
begin
  mInfo := InfoAt('R.Summe');
  Assert.AreEqual('R: TRechner;', mInfo.Declaration);
end;

procedure TLspHoverTests.ShowsUnitNames;
var
  mInfo: THoverInfo;
begin
  mInfo := InfoAt('Werkzeug;');
  Assert.AreEqual('unit Werkzeug;', mInfo.Declaration);
  // Doku der Unit aus dem ///-Block über unit (#4023), dahinter weiter die Datei.
  Assert.AreEqual('Werkzeuge zum Rechnen.', mInfo.Doc.Summary);
  Assert.Contains(mInfo.Documentation, 'Werkzeuge zum Rechnen.');
  Assert.Contains(mInfo.Documentation, 'Werkzeug.pas`');
end;

procedure TLspHoverTests.NothingForUnknownNames;
begin
  Assert.IsFalse(InfoAt('Unbekannt').Found);
end;

procedure TLspHoverTests.FormatsParameterDocumentation;
var
  mInfo: THoverInfo;
begin
  mInfo := Default(THoverInfo);
  mInfo.Declaration := 'procedure P(X: Integer);';
  mInfo.Doc := TXmlDoc.Parse(TXmlDoc.CommentAbove(['  /// <summary>Kurz.', '  /// Lang.</summary>',
    '/// <param name="X">Wert</param>', 'procedure P(X: Integer);'], 3));
  mInfo.Documentation := mInfo.Doc.ToMarkdown;
  Assert.AreEqual('Kurz. Lang.'#10#10'*X*: Wert', mInfo.Documentation);
  Assert.AreEqual('procedure P(X: Integer);'#10#10'Kurz. Lang.'#10#10'X: Wert', mInfo.ToPlainText);
  Assert.IsTrue(TXmlDoc.Parse(TXmlDoc.CommentAbove(['// kein Doku-Kommentar', 'procedure P;'], 1)).IsEmpty);
end;

procedure TLspHoverTests.KeepsCrefNamesInDocumentation;
var
  mInfo: THoverInfo;
  mJson, mSection, mRun: TJSONObject;
begin
  // Beispiel aus #654: Der Name aus <see cref> fehlte.
  mInfo := InfoAt('Create(nil)');
  Assert.AreEqual('constructor Create(AOwner: TDBGridFilter);', mInfo.Declaration);
  Assert.AreEqual('Erstellt die Collection und bindet sie an den besitzenden TDBGridFilter.', mInfo.Doc.Summary);
  Assert.AreEqual('Erstellt die Collection und bindet sie an den besitzenden `TDBGridFilter`.'#10#10 +
    '*AOwner*: Der besitzende TDBGridFilter.', mInfo.Documentation);
  Assert.AreEqual(1, Integer(Length(mInfo.DocTargets)));
  Assert.AreEqual('TDBGridFilter', mInfo.DocTargets[0].Name);
  Assert.AreEqual(cWerkzeugFile, mInfo.DocTargets[0].FileName);
  Assert.AreEqual(TTestSource.PositionOf(cUnitWerkzeug, 'TDBGridFilter = class', 1).Line, mInfo.DocTargets[0].Line);
  // Klartext (GetHintText) mit dem Namen.
  Assert.IsTrue(Pos('besitzenden TDBGridFilter.', mInfo.ToPlainText) > 0, mInfo.ToPlainText);
  mJson := TLspHover.AtlasJson(mInfo);
  try
    Assert.AreEqual('Erstellt die Collection und bindet sie an den besitzenden TDBGridFilter.'#10#10 +
      'AOwner: Der besitzende TDBGridFilter.', mJson.GetValue<string>('documentationText'));
    mSection := mJson.GetValue<TJSONArray>('documentation.sections').Items[0] as TJSONObject;
    Assert.AreEqual('summary', mSection.GetValue<string>('kind'));
    mRun := (mSection.GetValue('runs') as TJSONArray).Items[1] as TJSONObject;
    Assert.AreEqual('ref', mRun.GetValue<string>('kind'));
    Assert.AreEqual('TDBGridFilter', mRun.GetValue<string>('text'));
    Assert.AreEqual(cWerkzeugFile, mRun.GetValue<string>('file'));
    Assert.AreEqual(TTestSource.PositionOf(cUnitWerkzeug, 'TDBGridFilter = class', 1).Line, mRun.GetValue<Integer>('line'));
    mSection := mJson.GetValue<TJSONArray>('documentation.sections').Items[1] as TJSONObject;
    Assert.AreEqual('param', mSection.GetValue<string>('kind'));
    Assert.AreEqual('AOwner', mSection.GetValue<string>('name'));
  finally
    mJson.Free;
  end;
end;

const
  cCountBase = 'unit Basis;'#10'interface'#10'type'#10'  TBasis = class(TObject)'#10'  published'#10 +
    '    property Tag: Integer read FTag write FTag;'#10'  end;'#10'implementation'#10'end.';
  cCountDerived = 'unit Knopf;'#10'interface'#10'uses Basis;'#10'type'#10'  TKnopf = class(TBasis)'#10 +
    '  published'#10'    property Caption: string read FCaption write FCaption;'#10'  end;'#10 +
    'implementation'#10'end.';

/// <summary>Leser für zwei Units, der zählt, wie oft jede Datei gelesen wird.</summary>
function CountingReader(AReads: TDictionary<string, Integer>): TDocumentReadText;
begin
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    var
      mSeen: Integer;
    begin
      Result := True;
      if SameText(AFileName, 'C:\P\Basis.pas') then
      begin
        AText := cCountBase;
      end
      else if SameText(AFileName, 'C:\P\Knopf.pas') then
      begin
        AText := cCountDerived;
      end
      else
      begin
        Result := False;
        Exit;
      end;
      mSeen := 0;
      AReads.TryGetValue(UpperCase(AFileName), mSeen);
      AReads.AddOrSetValue(UpperCase(AFileName), mSeen + 1);
    end;
end;

procedure TLspHoverTests.ReadsEachFileOnceForAClassHover;
const
  cMain = 'unit Haupt;'#10'interface'#10'uses Knopf;'#10'type'#10'  TForm1 = class(TObject)'#10 +
    '    btnA: TKnopf;'#10'  end;'#10'implementation'#10'end.';
var
  mIndex: ISymbolIndex;
  mResolver: TNameResolver;
  mTree: TSyntaxTree;
  mReads: TDictionary<string, Integer>;
  mInfo: THoverInfo;
  mName: string;
  mCount: Integer;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText(cCountBase, 'C:\P\Basis.pas', nil));
  mIndex.AddUnit(TIndexExtractor.ExtractText(cCountDerived, 'C:\P\Knopf.pas', nil));
  mResolver := TNameResolver.Create(mIndex);
  mReads := nil;
  mTree := nil;
  try
    mReads := TDictionary<string, Integer>.Create;
    mTree := TPascalParser.Parse(cMain);
    mInfo := TLspHover.InfoAt(THoverSource.Create(mResolver, mIndex, CountingReader(mReads)), mTree, cMain, 'C:\P\Haupt.pas', TTestSource.PositionOf(cMain, 'TKnopf', 1));
    Assert.AreEqual('TKnopf', mInfo.ChainOf);
    Assert.IsTrue(mReads.Count > 0, 'keine Datei gelesen');
    // Mitglieder, Standard-Property und Nachrichten lasen dieselben Dateien bisher je einmal.
    for mName in mReads.Keys do
    begin
      mCount := mReads[mName];
      Assert.AreEqual(1, mCount, mName + ' wurde mehrfach gelesen');
    end;
  finally
    mTree.Free;
    mReads.Free;
    mResolver.Free;
  end;
end;

procedure TLspHoverTests.InheritsDocumentationFromAncestor;
var
  mInfo: THoverInfo;
  mJson, mSection: TJSONObject;
begin
  mInfo := InfoAt('Zeichne(1)');
  Assert.AreEqual('procedure Zeichne(X: Integer); override;', mInfo.Declaration);
  Assert.AreEqual('Zeichnet X.', mInfo.Doc.Summary);
  Assert.AreEqual('Breite', mInfo.Doc.Params[0].Text);
  Assert.AreEqual('EZeichnen', mInfo.Doc.Exceptions[0].Name);
  Assert.AreEqual('Eigene Bemerkung.', mInfo.Doc.Remarks);
  Assert.IsFalse(mInfo.Doc.InheritDoc);
  mJson := TLspHover.AtlasJson(mInfo);
  try
    mSection := mJson.GetValue<TJSONArray>('documentation.sections').Items[2] as TJSONObject;
    Assert.AreEqual('exception', mSection.GetValue<string>('kind'));
    Assert.AreEqual(TTestSource.PositionOf(cUnitWerkzeug, 'EZeichnen = class', 1).Line, mSection.GetValue<Integer>('ref.line'));
  finally
    mJson.Free;
  end;
end;

procedure TLspHoverTests.WritesMarkdown;
var
  mInfo: THoverInfo;
begin
  mInfo := Default(THoverInfo);
  mInfo.Declaration := 'procedure P;';
  mInfo.Documentation := 'Tut etwas.';
  mInfo.UnitName := 'U';
  Assert.AreEqual('```pascal'#10'procedure P;'#10'```'#10#10'Tut etwas.'#10#10'Unit `U`', mInfo.ToMarkdown);
end;

procedure TLspHoverTests.WritesPlainText;
var
  mInfo: THoverInfo;
begin
  mInfo := Default(THoverInfo);
  mInfo.Declaration := 'procedure P(X: Integer);';
  mInfo.Documentation := 'Tut etwas.'#10#10'*X*: Wert';
  mInfo.UnitName := 'U';
  mInfo.DocWikiUrl := 'https://docwiki.example/P';
  Assert.AreEqual('procedure P(X: Integer);'#10#10'Tut etwas.'#10#10'X: Wert'#10#10'Unit U'#10#10 +
    'DocWiki: https://docwiki.example/P', mInfo.ToPlainText);
end;

procedure TLspHoverTests.WritesPlainTextWithValueAndDeprecation;
var
  mInfo: THoverInfo;
begin
  mInfo := Default(THoverInfo);
  mInfo.Declaration := 'Max = 10;';
  mInfo.Deprecation := '**Veraltet**';
  mInfo.Value := '10';
  mInfo.Messages := '`WM_PAINT`';
  Assert.AreEqual('Max = 10;'#10#10'Veraltet'#10#10'Wert: 10'#10#10'WM_PAINT', mInfo.ToPlainText);
end;

procedure TLspHoverTests.PlainTextKeepsLiteralAsterisks;
var
  mInfo: THoverInfo;
begin
  // In der IDE gesehen: "(Gallery.Page.*)" kam als "(Gallery.Page.)" an.
  mInfo := Default(THoverInfo);
  mInfo.Declaration := 'TFrameClass = class of TFrame;';
  mInfo.Deprecation := '**Veraltet**: Stattdessen TNeu';
  mInfo.Documentation := 'Frame einer Seite (Gallery.Page.*), a*b.'#10#10'*AName*: Der Name';
  Assert.AreEqual('TFrameClass = class of TFrame;'#10#10'Veraltet: Stattdessen TNeu'#10#10 +
    'Frame einer Seite (Gallery.Page.*), a*b.'#10#10'AName: Der Name', mInfo.ToPlainText);
end;

procedure TLspHoverTests.AtlasPartsForTooltip;
var
  mInfo: THoverInfo;
  mJson, mMember: TJSONObject;
begin
  mInfo := Default(THoverInfo);
  mInfo.Declaration := 'procedure BeginUpdate;';
  mInfo.UnitName := 'System.Classes';
  mInfo.Documentation := 'Unterdrückt das **Neuzeichnen**.';
  mJson := TLspHover.AtlasJson(mInfo);
  try
    Assert.AreEqual('procedure BeginUpdate;', mJson.GetValue<string>('declaration'));
    Assert.AreEqual('System.Classes', mJson.GetValue<string>('unit'));
    Assert.AreEqual('Unterdrückt das Neuzeichnen.', mJson.GetValue<string>('documentationText'));
    Assert.IsNull(mJson.GetValue('documentation'), 'ohne XMLDoc keine Struktur');
    Assert.IsNull(mJson.GetValue('value'), 'leere Teile entfallen');
    Assert.IsNull(mJson.GetValue('published'), 'ohne Mitglieder kein published');
  finally
    mJson.Free;
  end;
  // published-Mitglieder strukturiert (#110).
  SetLength(mInfo.PublishedItems, 1);
  mInfo.PublishedItems[0].Name := 'Caption';
  mInfo.PublishedItems[0].TypeName := 'TCaption';
  mInfo.PublishedItems[0].DeclaringClass := 'TControl';
  mInfo.DefaultProperty := 'Controls[Index: Integer]: TControl';
  mJson := TLspHover.AtlasJson(mInfo);
  try
    mMember := mJson.GetValue<TJSONArray>('published.members').Items[0] as TJSONObject;
    Assert.AreEqual('Caption', mMember.GetValue<string>('name'));
    Assert.AreEqual('TControl', mMember.GetValue<string>('declaringClass'));
    Assert.AreEqual('Controls[Index: Integer]: TControl', mJson.GetValue<string>('published.defaultProperty'));
  finally
    mJson.Free;
  end;
end;

procedure TLspHoverTests.DetectsMarkdownSupport;

  function Supports(const AJson: string): Boolean;
  var
    mParams: TJSONObject;
  begin
    mParams := TJSONObject.ParseJSONValue(AJson) as TJSONObject;
    try
      Result := TLspHover.ClientSupportsMarkdown(mParams);
    finally
      mParams.Free;
    end;
  end;

begin
  // RAD Studio meldet nur Klartext.
  Assert.IsFalse(Supports('{"capabilities": {"textDocument": {"hover": {"contentFormat": ["plaintext"]}}}}'));
  Assert.IsTrue(Supports('{"capabilities": {"textDocument": {"hover": {"contentFormat": ["markdown", "plaintext"]}}}}'));
  Assert.IsTrue(Supports('{"capabilities": {}}'));
  Assert.IsTrue(TLspHover.ClientSupportsMarkdown(nil));
end;

procedure TLspHoverTests.LinksLibrarySymbolsToDocWiki;
const
  cLibFile = 'C:\Lib\Vcl.Werkzeug.pas';
var
  mIndex: ISymbolIndex;
  mResolver: TNameResolver;
  mTree: TSyntaxTree;
  mLibText, mMainText: string;
  mInfo: THoverInfo;
begin
  mLibText := StringReplace(cUnitWerkzeug, 'unit Werkzeug;', 'unit Vcl.Werkzeug;', []);
  mMainText := StringReplace(cUnitHaupt, 'uses Werkzeug;', 'uses Vcl.Werkzeug;', []);
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText(mLibText, cLibFile, nil));
  mResolver := TNameResolver.Create(mIndex);
  mTree := TPascalParser.Parse(mMainText);
  try
    mInfo := TLspHover.InfoAt(THoverSource.Create(mResolver, mIndex,
      function(const AFileName: string; out AText: string): Boolean
      begin
        Result := SameText(AFileName, cLibFile);
        AText := mLibText;
      end), mTree, mMainText, 'C:\P\Haupt.pas', TTestSource.PositionOf(mMainText, 'Summe', 1), '23.0');
    Assert.AreEqual(TDocWiki.cBaseUri + 'Athens/en/Vcl.Werkzeug.TRechner.Summe', mInfo.DocWikiUrl);
    Assert.IsTrue(Pos('[DocWiki](' + mInfo.DocWikiUrl + ')', mInfo.ToMarkdown) > 0);
    mInfo := TLspHover.InfoAt(THoverSource.Create(mResolver, mIndex, nil), mTree, mMainText, 'C:\P\Haupt.pas',
      TTestSource.PositionOf(mMainText, 'Vcl.Werkzeug;', 1), '');
    Assert.AreEqual(TDocWiki.cBaseUri + 'Florence/en/Vcl.Werkzeug', mInfo.DocWikiUrl);
  finally
    mTree.Free;
    mResolver.Free;
  end;
end;

procedure TLspHoverTests.ShowsNumberNotations;
var
  mInfo: THoverInfo;
begin
  mInfo := InfoAt('255');
  Assert.AreEqual('255', mInfo.Declaration);
  Assert.AreEqual('255 · $FF · %11111111', mInfo.Value);
  Assert.Contains(mInfo.ToMarkdown, 'Wert: `255 · $FF · %11111111`');
end;

procedure TLspHoverTests.ShowsConstantAndEnumValues;
begin
  Assert.AreEqual('16 · $10 · %10000', InfoAt('Grenze +').Value);
  Assert.AreEqual('Ord = 2', InfoAt('Blau)').Value);
  // Nur der gehoverte Wert mit seinem Typ, nicht der Rest der Zeile mit den übrigen Werten und nicht die
  // Deklarationen dahinter (Gruen steht mitten in der Liste, dahinter folgt eine Klammer in einer späteren Zeile).
  Assert.AreEqual('TFarbe.Gruen', InfoAt('Gruen)').Declaration);
  Assert.AreEqual('TFarbe.Blau', InfoAt('Blau)').Declaration);
end;

procedure TLspHoverTests.ShowsDeprecation;
var
  mInfo: THoverInfo;
begin
  mInfo := InfoAt('Alt;');
  Assert.AreEqual('**Veraltet**: Neu verwenden', mInfo.Deprecation);
  Assert.Contains(mInfo.ToMarkdown, '**Veraltet**: Neu verwenden');
end;

procedure TLspHoverTests.KeepsMemberDeprecationAtMember;
begin
  Assert.AreEqual('', TextInfoAt(cUnitObjekt, 'C:\P\Objekt.pas', 'TObjekt)', 1).Deprecation);
  Assert.AreEqual('**Veraltet**: Use Free instead',
    TextInfoAt(cUnitObjekt, 'C:\P\Objekt.pas', 'DisposeOf;', 2).Deprecation);
end;

procedure TLspHoverTests.ShowsSetsAndResourceStrings;
const
  cStilFile = 'C:\P\Stile.pas';
  cUnitStile =
    'unit Stile;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TStil = (sFett, sKursiv, sUnter);'#10 +
    '  TStile = set of TStil;'#10 +
    'const'#10 +
    '  Standard: TStile = [sFett,'#10 +
    '    sKursiv];'#10 +
    'resourcestring'#10 +
    '  SGruss = ''Hallo'' + #13#10 +'#10 +
    '    ''Welt'';'#10 +
    'implementation'#10 +
    'end.';
  cMainText =
    'unit Haupt;'#10 +
    'interface'#10 +
    'uses Stile;'#10 +
    'implementation'#10 +
    'procedure Lauf;'#10 +
    'var'#10 +
    '  S: TStile;'#10 +
    'begin'#10 +
    '  S := Standard;'#10 +
    '  Writeln(SGruss);'#10 +
    'end;'#10 +
    'end.';
var
  mIndex: ISymbolIndex;
  mResolver: TNameResolver;
  mTree: TSyntaxTree;
  mReadText: TDocumentReadText;

  function At(const AMarker: string): THoverInfo;
  begin
    Result := TLspHover.InfoAt(THoverSource.Create(mResolver, mIndex, mReadText), mTree, cMainText, 'C:\P\Haupt.pas',
      TTestSource.PositionOf(cMainText, AMarker, 1), '');
  end;

begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText(cUnitStile, cStilFile, nil));
  mResolver := TNameResolver.Create(mIndex);
  mTree := TPascalParser.Parse(cMainText);
  mReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := SameText(AFileName, cStilFile);
      AText := cUnitStile;
    end;
  try
    Assert.AreEqual('[sFett, sKursiv] · 2 Elemente', At('Standard;').Value);
    Assert.AreEqual('set of TStil · 3 mögliche Elemente', At('TStile;').Value);
    Assert.AreEqual('''Hallo⏎Welt''', At('SGruss)').Value);
    Assert.Contains(At('SGruss)').ToMarkdown, 'Wert: `''Hallo⏎Welt''`');
  finally
    mReadText := nil;
    mTree.Free;
    mResolver.Free;
  end;
end;

procedure TLspHoverTests.HintsUnknownDataFieldNames;

  function Hint(const ALine: string; out AText: string): Boolean;
  begin
    Result := TLspHover.DataNameHint(nil, 'unit Orders;'#13#10'{$R *.dfm}'#13#10 + ALine + #13#10, 'C:\P\Orders.pas',
      TTextPosition.Create(2, Pos('''', ALine) + 1),
      function(const AFileName: string; out AFormText: string): Boolean
      begin
        AFormText := cOrdersForm;
        Result := SameText(ExtractFileExt(AFileName), '.dfm');
      end, AText);
  end;

var
  mText: string;
begin
  Assert.IsTrue(Hint('  qryOrders.FieldByName(''CUSTOMR_ID'').AsInteger;', mText));
  Assert.AreEqual('Feld nicht gefunden in qryOrders', mText);
  Assert.IsTrue(Hint('  qryOrders.ParamByName(''Kunde'').AsInteger := 1;', mText));
  Assert.AreEqual('Parameter nicht gefunden in qryOrders', mText);
  // Bekannte Namen, select * ohne Schema und zur Laufzeit erzeugte Datenmengen: kein Hinweis.
  Assert.IsFalse(Hint('  qryOrders.FieldByName(''currency'').AsString;', mText));
  Assert.IsFalse(Hint('  qryAll.FieldByName(''IRGENDWAS'').AsString;', mText));
  Assert.IsFalse(Hint('  qryLaufzeit.FieldByName(''IRGENDWAS'').AsString;', mText));
end;

procedure TLspHoverTests.ShowsRationaleOfDeclarationAndBody;
var
  mInfo: THoverInfo;
begin
  mInfo := InfoAt('Summe');
  Assert.AreEqual(2, Integer(Length(mInfo.Rationale)));
  Assert.AreEqual('WHY', mInfo.Rationale[0].Marker);
  Assert.AreEqual('Ganzzahlen genuegen, siehe #312.', mInfo.Rationale[0].Text);
  Assert.AreEqual('HACK', mInfo.Rationale[1].Marker);
  Assert.AreEqual(TTestSource.PositionOf(cUnitWerkzeug, '// HACK', 1).Line, mInfo.Rationale[1].Line);
end;

procedure TLspHoverTests.ShowsRationaleOfUnit;
var
  mInfo: THoverInfo;
begin
  mInfo := InfoAt('Werkzeug;');
  Assert.AreEqual(1, Integer(Length(mInfo.Rationale)));
  Assert.AreEqual('NOTE', mInfo.Rationale[0].Marker);
end;

procedure TLspHoverTests.WritesRationale;
var
  mInfo: THoverInfo;
  mAtlas: TJSONObject;
  mSections, mRuns: TJSONArray;
begin
  mInfo := Default(THoverInfo);
  mInfo.Declaration := 'procedure P;';
  mInfo.Rationale := [TRationaleEntry.Create('WHY', 'Siehe ADR-0007 und #312.', 4)];
  mInfo.AdrFiles := ['C:\P\docs\adr\0007-ganzzahlen.md'];
  Assert.AreEqual('```pascal'#10'procedure P;'#10'```'#10#10'**Begründung**'#10#10 +
    '- **WHY:** Siehe ADR-0007 und #312.', mInfo.ToMarkdown);
  Assert.AreEqual('procedure P;'#10#10'Begründung'#10'WHY: Siehe ADR-0007 und #312.', mInfo.ToPlainText);
  mAtlas := TLspHover.AtlasJson(mInfo);
  try
    mSections := mAtlas.GetValue<TJSONArray>('documentation.sections');
    Assert.AreEqual(1, Integer(mSections.Count));
    Assert.AreEqual('rationale', mSections.Items[0].GetValue<string>('kind'));
    Assert.AreEqual('WHY', mSections.Items[0].GetValue<string>('name'));
    mRuns := mSections.Items[0].GetValue<TJSONArray>('runs');
    Assert.AreEqual(5, Integer(mRuns.Count));
    Assert.AreEqual('Siehe ', mRuns.Items[0].GetValue<string>('text'));
    Assert.AreEqual('ref', mRuns.Items[1].GetValue<string>('kind'));
    Assert.AreEqual('C:\P\docs\adr\0007-ganzzahlen.md', mRuns.Items[1].GetValue<string>('file'));
    Assert.AreEqual('link', mRuns.Items[3].GetValue<string>('kind'));
    Assert.AreEqual('issue:312', mRuns.Items[3].GetValue<string>('target'));
    Assert.AreEqual('.', mRuns.Items[4].GetValue<string>('text'));
  finally
    mAtlas.Free;
  end;
end;

procedure TLspHoverTests.ReassignedNamesInAtlasPart;
const
  cSource =
    'unit R;'#10 +
    'interface'#10 +
    'implementation'#10 +
    'procedure P(A: Integer);'#10 +
    'var'#10 +
    '  Total: Integer;'#10 +
    'begin'#10 +
    '  Total := 0;'#10 +
    '  Total := Total + A;'#10 +
    'end;'#10 +
    'end.';
var
  mTree: TSyntaxTree;
  mInfo: THoverInfo;
  mJson, mPart: TJSONObject;
begin
  mTree := TPascalParser.Parse(cSource);
  try
    mInfo := Default(THoverInfo);
    mInfo.Declaration := 'Total: Integer;';
    TLspHover.AddReassigned(FResolver, mTree, 'C:\P\R.pas', cSource, TTextPosition.Create(8, 12), mInfo);
    Assert.AreEqual('locals', mInfo.ReassignedTarget);
    Assert.AreEqual(2, mInfo.ReassignedWrites);
    mJson := TLspHover.AtlasJson(mInfo);
    try
      mPart := mJson.GetValue('reassigned') as TJSONObject;
      Assert.IsNotNull(mPart);
      Assert.AreEqual('locals', mPart.GetValue('target').Value);
      Assert.AreEqual('2', mPart.GetValue('writes').Value);
      Assert.AreEqual('[7,8]', mPart.GetValue('lines').ToJSON);
    finally
      mJson.Free;
    end;
    // A wird nur gelesen: kein Eintrag.
    mInfo := Default(THoverInfo);
    TLspHover.AddReassigned(FResolver, mTree, 'C:\P\R.pas', cSource, TTextPosition.Create(8, 19), mInfo);
    Assert.AreEqual('', mInfo.ReassignedTarget);
    mJson := TLspHover.AtlasJson(mInfo);
    try
      Assert.IsNull(mJson.GetValue('reassigned'));
    finally
      mJson.Free;
    end;
  finally
    mTree.Free;
  end;
end;

procedure TLspHoverTests.ReassignedScopeFollowsSymbolKind;
var
  mScope: TReassignedScope;
  mKind: string;
begin
  for mKind in TArray<string>.Create('class', 'record', 'type', 'enumMember', 'constant', 'property', 'method',
    'constructor', 'routine') do
  begin
    Assert.IsFalse(TLspHover.ReassignedScope(mKind, 12, mScope), mKind);
  end;
  Assert.IsTrue(TLspHover.ReassignedScope('variable', 12, mScope));
  Assert.AreEqual(12, mScope.FirstLine);
  Assert.AreEqual(12, mScope.LastLine);
  Assert.IsFalse(TReassignedTarget.Fields in mScope.Targets);
  Assert.IsTrue(TReassignedTarget.Locals in mScope.Targets);
  Assert.IsTrue(TReassignedTarget.ValueParams in mScope.Targets);
  Assert.IsTrue(TLspHover.ReassignedScope('field', 12, mScope));
  Assert.AreEqual(-1, mScope.FirstLine);
  Assert.IsTrue(TReassignedTarget.Fields in mScope.Targets);
  Assert.IsFalse(TReassignedTarget.Locals in mScope.Targets);
  Assert.IsFalse(TReassignedTarget.ValueParams in mScope.Targets);
  // Unbekannte Art (etwa Default oder ein nicht aufgelöster Name): wie ein lokaler Name nur die Routine der Zeile.
  Assert.IsTrue(TLspHover.ReassignedScope('', 12, mScope));
  Assert.AreEqual(12, mScope.FirstLine);
  Assert.AreEqual(12, mScope.LastLine);
  Assert.IsFalse(TReassignedTarget.Fields in mScope.Targets);
  Assert.IsTrue(TReassignedTarget.Locals in mScope.Targets);
end;

procedure TLspHoverTests.ReassignedLocalWithKindVariable;
const
  cSource =
    'unit R;'#10 +
    'interface'#10 +
    'implementation'#10 +
    'procedure Q;'#10 +
    'var'#10 +
    '  Total: Integer;'#10 +
    'begin'#10 +
    '  Total := 1;'#10 +
    'end;'#10 +
    'procedure P(A: Integer);'#10 +
    'var'#10 +
    '  Total: Integer;'#10 +
    'begin'#10 +
    '  Total := 0;'#10 +
    '  Total := Total + A;'#10 +
    '  Total := Total * 2;'#10 +
    'end;'#10 +
    'end.';
var
  mTree: TSyntaxTree;
  mInfo: THoverInfo;
begin
  mTree := TPascalParser.Parse(cSource);
  try
    mInfo := Default(THoverInfo);
    mInfo.Kind := 'variable';
    TLspHover.AddReassigned(FResolver, mTree, 'C:\P\R.pas', cSource, TTextPosition.Create(14, 4), mInfo);
    Assert.AreEqual('locals', mInfo.ReassignedTarget);
    Assert.AreEqual(3, mInfo.ReassignedWrites);
    // Eine Routine nennt keine Neu-Zuweisung.
    mInfo := Default(THoverInfo);
    mInfo.Kind := 'routine';
    TLspHover.AddReassigned(FResolver, mTree, 'C:\P\R.pas', cSource, TTextPosition.Create(14, 4), mInfo);
    Assert.AreEqual('', mInfo.ReassignedTarget);
  finally
    mTree.Free;
    mInfo := Default(THoverInfo);
  end;
end;

procedure TLspHoverTests.ShowsOnlyHoveredNameOfGroup;
begin
  // Deklaration wie im Editor gehovert (#mTest1 in der Zeile der Deklaration).
  Assert.AreEqual('mTest1: string;', GroupInfoAt('mTest1', 1).Declaration);
  Assert.AreEqual('mTest2: string;', GroupInfoAt('mTest2', 1).Declaration);
  Assert.AreEqual('mTest3: string;', GroupInfoAt('mTest3', 1).Declaration);
  // An der Verwendung.
  Assert.AreEqual('mTest2: string;', GroupInfoAt('mTest2 :=', 1).Declaration);
  // Felder mit Kommentar dahinter.
  Assert.AreEqual('FLinks: Integer; // Ecke', GroupInfoAt('FLinks', 1).Declaration);
  Assert.AreEqual('FOben: Integer; // Ecke', GroupInfoAt('FOben :=', 1).Declaration);
  // Parameter mit und ohne Modifizierer.
  Assert.AreEqual('A: Integer', GroupInfoAt('A + B', 1).Declaration);
  Assert.AreEqual('B: Integer', GroupInfoAt('B;', 1).Declaration);
  Assert.AreEqual('const D: string', GroupInfoAt('D;', 1).Declaration);
  // Lokale Variablen.
  Assert.AreEqual('mZweiter: TPunkt;', GroupInfoAt('mZweiter.', 1).Declaration);
end;

procedure TLspHoverTests.ShowsAllValuesOfMultilineEnumeration;
const
  cExpected = 'TXmlTokenKind = (tkText, tkTagName, tkEquals, tkAttrValue, tkEntity, tkComment, tkCData, tkPI, ' +
    'tkDocType, tkInvalid);';
begin
  // An der Deklaration und an der Verwendung.
  Assert.AreEqual(cExpected, TextInfoAt(cUnitXmlTypes, 'C:\P\XmlTypes.pas', 'TXmlTokenKind', 1).Declaration);
  Assert.AreEqual(cExpected, TextInfoAt(cUnitXmlTypes, 'C:\P\XmlTypes.pas', 'TXmlTokenKind;', 1).Declaration);
end;

const
  cRumpfFile = 'C:\P\Rumpf.pas';
  cUnitRumpf =
    'unit Rumpf;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TRechner = class'#10 +
    '    procedure Rechne(A: Integer);'#10 +
    '  end;'#10 +
    'implementation'#10 +
    '/// <summary>Rechnet am Rumpf.</summary>'#10 +
    'procedure TRechner.Rechne(A: Integer);'#10 +
    'begin'#10 +
    'end;'#10 +
    'procedure Nutze(R: TRechner);'#10 +
    'begin'#10 +
    '  R.Rechne(1);'#10 +
    'end;'#10 +
    'end.';

/// <summary>Hover am AOccurrence-ten "Rechne(" in cUnitRumpf; AAtBody wie hints.xmlDocAtBody.</summary>
function BodyInfoAt(AOccurrence: Integer; AAtBody: Boolean): THoverInfo;
var
  mIndex: ISymbolIndex;
  mResolver: TNameResolver;
  mTree: TSyntaxTree;
  mSource: THoverSource;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText(cUnitRumpf, cRumpfFile, nil));
  mResolver := TNameResolver.Create(mIndex);
  try
    mTree := TSyntaxTreeCache.Parse(cUnitRumpf);
    try
      mSource := THoverSource.Create(mResolver, mIndex, nil);
      mSource.XmlDocAtBody := AAtBody;
      Result := TLspHover.InfoAt(mSource, mTree, cUnitRumpf, cRumpfFile,
        TTestSource.PositionOf(cUnitRumpf, 'Rechne(', AOccurrence));
    finally
      mTree.Free;
    end;
  finally
    mResolver.Free;
  end;
end;

procedure TLspHoverTests.HoverOnDeclarationShowsBodyDoc;
begin
  Assert.AreEqual('Rechnet am Rumpf.', BodyInfoAt(1, True).Documentation);
end;

procedure TLspHoverTests.HoverOnBodyShowsBodyDoc;
begin
  Assert.AreEqual('Rechnet am Rumpf.', BodyInfoAt(2, True).Documentation);
end;

procedure TLspHoverTests.HoverOnCallShowsBodyDoc;
var
  mInfo: THoverInfo;
begin
  mInfo := BodyInfoAt(3, True);
  Assert.AreEqual('Rechnet am Rumpf.', mInfo.Documentation);
  Assert.AreEqual(cRumpfFile, mInfo.Doc.BodyFile);
  Assert.AreEqual(8, mInfo.Doc.BodyLine);
end;

procedure TLspHoverTests.HoverWithoutAtBodyIgnoresBodyDoc;
begin
  Assert.AreEqual('', BodyInfoAt(1, False).Documentation);
  Assert.AreEqual('', BodyInfoAt(3, False).Documentation);
end;

const
  cMemberUnit =
    'unit Mitglieder;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TPunkt = record'#10 +
    '    X, Y: Integer;'#10 +
    '  private'#10 +
    '    FName: string;'#10 +
    '  public'#10 +
    '    function Laenge: Double;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'function TPunkt.Laenge: Double; begin Result := 0; end;'#10 +
    'var'#10 +
    '  P: TPunkt;'#10 +
    'end.';

procedure TLspHoverTests.RecordShowsMemberTable;
var
  mInfo: THoverInfo;
  mJson, mMembers: TJSONObject;
begin
  mInfo := TextInfoAt(cMemberUnit, 'C:\P\Mitglieder.pas', 'TPunkt;', 1);
  Assert.AreEqual('X,Y,FName,Laenge', mInfo.MemberTable.Members[0].Name + ',' + mInfo.MemberTable.Members[1].Name +
    ',' + mInfo.MemberTable.Members[2].Name + ',' + mInfo.MemberTable.Members[3].Name);
  Assert.Contains(mInfo.ToMarkdown, '`FName: string`');
  mJson := mInfo.ToAtlasJson;
  try
    mMembers := mJson.GetValue('members') as TJSONObject;
    Assert.AreEqual('members', mMembers.GetValue<string>('view'));
    Assert.AreEqual('record', mMembers.GetValue<string>('kind'));
  finally
    mJson.Free;
  end;
end;

const
  cRaisesUnit =
    'unit Ausloeser;'#10 +
    'interface'#10 +
    'type'#10 +
    '  EDatei = class(TObject)'#10 +
    '  end;'#10 +
    'procedure Lesen;'#10 +
    'procedure Laden;'#10 +
    'implementation'#10 +
    'procedure Lesen;'#10 +
    'begin'#10 +
    '  raise EDatei.Create;'#10 +
    'end;'#10 +
    'procedure Laden;'#10 +
    'begin'#10 +
    '  Lesen;'#10 +
    'end;'#10 +
    'end.';

procedure TLspHoverTests.RoutineShowsRaises;
var
  mInfo: THoverInfo;
  mSource: THoverSource;
  mIndex: ISymbolIndex;
  mResolver: TNameResolver;
  mTree: TSyntaxTree;
  mJson, mRaises: TJSONObject;
begin
  mInfo := TextInfoAt(cRaisesUnit, 'C:\P\Ausloeser.pas', 'Laden;', 1);
  Assert.AreEqual(1, Integer(Length(mInfo.Raises.Items)));
  Assert.AreEqual('Lesen ← Laden', mInfo.Raises.PathText(mInfo.Raises.Items[0]));
  Assert.IsTrue(Pos('`EDatei`', mInfo.ToMarkdown) > 0);
  mJson := mInfo.ToAtlasJson;
  try
    mRaises := mJson.GetValue('raises') as TJSONObject;
    Assert.AreEqual('EDatei', (mRaises.GetValue<TJSONArray>('items').Items[0] as TJSONObject).GetValue<string>(
      'class'));
  finally
    mJson.Free;
  end;
  // hints.raises aus: kein Abschnitt.
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText(cRaisesUnit, 'C:\P\Ausloeser.pas', nil));
  mResolver := TNameResolver.Create(mIndex);
  try
    mTree := TPascalParser.Parse(cRaisesUnit);
    try
      mSource := THoverSource.Create(mResolver, mIndex, nil);
      mSource.Raises := False;
      mInfo := TLspHover.InfoAt(mSource, mTree, cRaisesUnit, 'C:\P\Ausloeser.pas',
        TTestSource.PositionOf(cRaisesUnit, 'Laden;', 1));
      Assert.IsTrue(mInfo.Raises.IsEmpty);
    finally
      mTree.Free;
    end;
  finally
    mResolver.Free;
  end;
end;

const
  cEffectsUnit =
    'unit Wirkung;'#10 +
    'interface'#10 +
    'procedure Warte;'#10 +
    'procedure Laden;'#10 +
    'implementation'#10 +
    'procedure Warte;'#10 +
    'begin'#10 +
    '  Sleep(10);'#10 +
    'end;'#10 +
    'procedure Laden;'#10 +
    'begin'#10 +
    '  Warte;'#10 +
    'end;'#10 +
    'end.';

procedure TLspHoverTests.RoutineShowsEffects;
var
  mInfo: THoverInfo;
  mSite: TEffectSite;
  mJson: TJSONObject;
begin
  // Wirkungen (#3928) an der Deklaration: blockiert über Warte → Sleep, Link zur Stelle.
  mInfo := TextInfoAt(cEffectsUnit, 'C:\P\Wirkung.pas', 'Laden;', 1);
  Assert.IsTrue(mInfo.Effects.Find(TEffectKind.Wait, mSite));
  Assert.AreEqual('Warte', string.Join(',', mSite.Path));
  Assert.AreEqual(TTestSource.LineOf(cEffectsUnit, 'Sleep(10)'), mSite.Line);
  Assert.IsTrue(Pos('Warte → Sleep', mInfo.ToMarkdown) > 0, mInfo.ToMarkdown);
  Assert.IsTrue(Pos('Wirkung.pas:8](', mInfo.ToMarkdown) > 0, mInfo.ToMarkdown);
  Assert.IsTrue(Pos('Warte → Sleep', mInfo.ToPlainText) > 0, mInfo.ToPlainText);
  mJson := mInfo.ToAtlasJson;
  try
    Assert.IsNotNull(mJson.GetValue('effects'));
  finally
    mJson.Free;
  end;
  // Am Aufruf: dieselbe Zeile für die aufgerufene Routine.
  mInfo := TextInfoAt(cEffectsUnit, 'C:\P\Wirkung.pas', 'Warte;', 3);
  Assert.IsTrue(mInfo.Effects.Find(TEffectKind.Wait, mSite));
  Assert.AreEqual(0, Integer(Length(mSite.Path)));
end;

procedure TLspHoverTests.EffectsCanBeSwitchedOff;
var
  mInfo: THoverInfo;
  mSource: THoverSource;
  mIndex: ISymbolIndex;
  mResolver: TNameResolver;
  mTree: TSyntaxTree;
begin
  // hints.effects aus: keine Zeile.
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText(cEffectsUnit, 'C:\P\Wirkung.pas', nil));
  mResolver := TNameResolver.Create(mIndex);
  try
    mTree := TPascalParser.Parse(cEffectsUnit);
    try
      mSource := THoverSource.Create(mResolver, mIndex, nil);
      Assert.IsTrue(mSource.Effects);
      mSource.Effects := False;
      mInfo := TLspHover.InfoAt(mSource, mTree, cEffectsUnit, 'C:\P\Wirkung.pas',
        TTestSource.PositionOf(cEffectsUnit, 'Laden;', 1));
      Assert.IsTrue(mInfo.Effects.IsEmpty);
      Assert.IsFalse(Pos('Sleep', mInfo.ToMarkdown) > 0, mInfo.ToMarkdown);
    finally
      mTree.Free;
    end;
  finally
    mResolver.Free;
  end;
end;

procedure TLspHoverTests.CountsOnFromFixedEnumValues;
const
  cFile = 'C:\P\Werte.pas';
  cText =
    'unit Werte;'#10 +
    'interface'#10 +
    'const'#10 +
    '  cStart = 7;'#10 +
    'type'#10 +
    '  TStufe = (Null0, Fuenf = 5, Sechs, { = 9 } Sieben, Hex = $10, Danach);'#10 +
    '  TOffen = (Erster = cStart, Zweiter, Fest = 3, Vierter);'#10 +
    'implementation'#10 +
    'end.';
begin
  Assert.AreEqual('Ord = 0', TextInfoAt(cText, cFile, 'Null0', 1).Value);
  Assert.AreEqual('Ord = 5', TextInfoAt(cText, cFile, 'Fuenf', 1).Value);
  Assert.AreEqual('Ord = 6', TextInfoAt(cText, cFile, 'Sechs', 1).Value);
  Assert.AreEqual('Ord = 7', TextInfoAt(cText, cFile, 'Sieben', 1).Value);
  Assert.AreEqual('Ord = 17', TextInfoAt(cText, cFile, 'Danach', 1).Value);
  // Ausdrücke wertet der Hover nicht aus: lieber keine Zahl als eine falsche.
  Assert.AreEqual('', TextInfoAt(cText, cFile, 'Erster', 1).Value);
  Assert.AreEqual('', TextInfoAt(cText, cFile, 'Zweiter', 1).Value);
  Assert.AreEqual('Ord = 4', TextInfoAt(cText, cFile, 'Vierter', 1).Value);
end;

initialization
  TDUnitX.RegisterTestFixture(TLspHoverTests);

end.
