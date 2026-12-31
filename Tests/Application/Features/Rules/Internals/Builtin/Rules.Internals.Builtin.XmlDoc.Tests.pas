unit Rules.Internals.Builtin.XmlDoc.Tests;

// Tests der Regel xmldoc-mismatch (#979): Beispiel aus dem Issue samt
// Korrektur, <returns>, nicht wohlgeformtes XML (W1201 bis W1205) mit
// Korrekturen, cref über den Index (W1206), requirePublic, checkReturns,
// Parserprüfung der Optionen und Abschalten. Codes nur, wo dcc meldet (#1383).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TXmlDocRuleTests = class
  public
    [Test]
    procedure IssueExample;
    [Test]
    procedure MatchingDocIsSilent;
    [Test]
    procedure MissingParamsNeedDescribedParams;
    [Test]
    procedure ReturnsChecks;
    [Test]
    procedure MalformedCharacters;
    [Test]
    procedure MalformedTags;
    [Test]
    procedure GenericTypeArgumentsAreText;
    [Test]
    procedure CrefFromIndex;
    [Test]
    procedure RequirePublic;
    [Test]
    procedure RequirePublicAcceptsBodyBlock;
    [Test]
    procedure RequirePublicStillReportsWithoutAnyBlock;
    [Test]
    procedure AtBodyOffReportsAsBefore;
    [Test]
    procedure Options;
    [Test]
    procedure CodesOnlyWhereDccReports;
  end;

  [TestFixture]
  TDocScannerTests = class
  public
    [Test]
    procedure ElementsWithAttributes;
    [Test]
    procedure Entities;
    [Test]
    procedure BrokenStructureStops;
    [Test]
    procedure TypeArgumentsAreText;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Rules.Contract,
  Rules.Internals.Builtin.XmlDoc,
  Rules.Internals.Builtin.XmlDoc.Scanner,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.Parser,
  Atlas.Tests.RuleAssert,
  Rules.Internals.Profiles,
  Atlas.Tests.TextEdits,
  Atlas.Common.Findings.Contract;

/// <summary>Unit mit einer Klasse TKunde aus AMembers.</summary>
function Kunden(const AMembers: string): string;
begin
  Result := 'unit Kunden;'#10'interface'#10'type'#10'  TKunde = class'#10'  public'#10 + AMembers + '  end;'#10 +
    'implementation'#10'end.';
end;

function Findings(const ASource: string): TArray<TRuleFinding>; overload;
begin
  Result := TRuleAssert.Findings(TXmlDocMismatchRule.Create, ASource);
end;

function Findings(const ASource, AConfig: string): TArray<TRuleFinding>; overload;
begin
  Result := TRuleAssert.Findings(TXmlDocMismatchRule.Create, ASource, AConfig);
end;

function OnlyFinding(const ASource: string): TRuleFinding;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := Findings(ASource);
  Assert.AreEqual(1, Integer(Length(mFound)), ASource);
  Result := mFound[0];
end;

/// <summary>Einziger Treffer mit Korrektur; liefert den korrigierten Text.</summary>
function Fixed(const ASource, AMessage, ATitle: string): string;
var
  mFound: TRuleFinding;
begin
  mFound := OnlyFinding(ASource);
  Assert.AreEqual(AMessage, mFound.Message);
  Assert.AreEqual(1, Integer(Length(mFound.Fixes)), AMessage);
  Assert.AreEqual(ATitle, mFound.Fixes[0].Title);
  Result := TTestEdits.ApplyFix(ASource, mFound.Fixes[0]);
end;

{ TXmlDocRuleTests }

procedure TXmlDocRuleTests.IssueExample;
var
  mSource, mExpected: string;
  mFound: TRuleFinding;
begin
  Assert.IsFalse(TRuleProfiles.IsExperimental((TXmlDocMismatchRule.Create as IRule).Descriptor.Id), 'Standard an');
  mSource := Kunden('    /// <summary>Sucht einen Kunden.</summary>'#10 +
    '    /// <param name="Nummer">Kundennummer</param>'#10 +
    '    function Suchen(const Id: Integer; Aktive: Boolean): TKunde;'#10);
  mFound := OnlyFinding(mSource);
  Assert.AreEqual('<param name="Nummer"> gibt es nicht (wie W1207); Id und Aktive sind nicht beschrieben ' +
    '(wie W1208).', mFound.Message);
  Assert.AreEqual(6, mFound.Range.StartPos.Line);
  Assert.AreEqual(8, mFound.Range.StartPos.Character);
  mExpected := Kunden('    /// <summary>Sucht einen Kunden.</summary>'#10 +
    '    /// <param name="Id">Kundennummer</param>'#10 +
    '    /// <param name="Aktive"></param>'#10 +
    '    function Suchen(const Id: Integer; Aktive: Boolean): TKunde;'#10);
  Assert.AreEqual(mExpected, Fixed(mSource, mFound.Message, 'Doku an die Signatur anpassen'));
  TRuleAssert.Silent(TXmlDocMismatchRule.Create, mExpected);
end;

procedure TXmlDocRuleTests.MatchingDocIsSilent;
begin
  // Passende Doku, nur Zusammenfassung, <inheritdoc/>, Typen, Properties, Groß-/Kleinschreibung, Entitäten,
  // CDATA, Kommentare, //// als Trennlinie und /// hinter Code.
  TRuleAssert.Silent(TXmlDocMismatchRule.Create, Kunden(
    '    /// <summary>A &lt; B &amp;&amp; C &gt; D, &#169; &#xA9;</summary>'#10 +
    '    /// <param name="id">Nummer</param>'#10 +
    '    /// <param name="Aktive"><c>True</c>: nur aktive<br/></param>'#10 +
    '    /// <returns>Kunde oder <see langword="nil"/></returns>'#10 +
    '    function Suchen(const Id: Integer; Aktive: Boolean): TKunde;'#10 +
    '    /// <summary>Nur Zusammenfassung.</summary>'#10 +
    '    procedure Speichern(const Pfad: string);'#10 +
    '    /// <inheritdoc/>'#10 +
    '    /// <param name="A">A</param>'#10 +
    '    function Laden(const A, B: string): Boolean;'#10 +
    '    /// <summary><![CDATA[a < b]]><!-- x < y --></summary>'#10 +
    '    [Weak]'#10 +
    '    /// <value>Name</value>'#10 +
    '    property Name: string read FName;'#10 +
    '    //////////////////////////////'#10 +
    '    procedure Leer; /// a < b'#10));
end;

procedure TXmlDocRuleTests.MissingParamsNeedDescribedParams;
var
  mSource: string;
begin
  // Ohne <param> im Block fehlt nichts (W1208 meldet erst, wenn andere Parameter beschrieben sind).
  TRuleAssert.Silent(TXmlDocMismatchRule.Create, Kunden('    /// <summary>Speichert.</summary>'#10 +
    '    procedure Speichern(const Pfad: string; Neu: Boolean);'#10));
  // Mittlerer Parameter fehlt: an seiner Stelle ergänzt.
  mSource := Kunden('    /// <summary>Kopiert.</summary>'#10 +
    '    /// <param name="Quelle">von</param>'#10 +
    '    /// <param name="Ziel">nach</param>'#10 +
    '    procedure Kopieren(const Quelle: string; Anzahl: Integer; const Ziel: string);'#10);
  Assert.AreEqual(Kunden('    /// <summary>Kopiert.</summary>'#10 +
    '    /// <param name="Quelle">von</param>'#10 +
    '    /// <param name="Anzahl"></param>'#10 +
    '    /// <param name="Ziel">nach</param>'#10 +
    '    procedure Kopieren(const Quelle: string; Anzahl: Integer; const Ziel: string);'#10),
    Fixed(mSource, 'Anzahl ist nicht beschrieben (wie W1208).', 'Doku an die Signatur anpassen'));
  // Mehr unbekannte als fehlende: die übrigen entfallen samt Zeile.
  mSource := Kunden('    /// <summary>Löscht.</summary>'#10 +
    '    /// <param name="Nummer">Kundennummer</param>'#10 +
    '    /// <param name="Grund">warum</param>'#10 +
    '    procedure Loeschen(const Id: Integer);'#10);
  Assert.AreEqual(Kunden('    /// <summary>Löscht.</summary>'#10 +
    '    /// <param name="Id">Kundennummer</param>'#10 +
    '    procedure Loeschen(const Id: Integer);'#10),
    Fixed(mSource, '<param name="Nummer"> und <param name="Grund"> gibt es nicht (wie W1207); Id ist nicht ' +
    'beschrieben (wie W1208).',
    'Doku an die Signatur anpassen'));
end;

procedure TXmlDocRuleTests.ReturnsChecks;
var
  mSource, mConfig: string;
  mFound: TArray<TRuleFinding>;
begin
  mSource := Kunden('    /// <summary>Speichert.</summary>'#10 +
    '    /// <param name="Pfad">Datei</param>'#10 +
    '    /// <returns>nichts</returns>'#10 +
    '    procedure Speichern(const Pfad: string);'#10);
  Assert.AreEqual(Kunden('    /// <summary>Speichert.</summary>'#10 +
    '    /// <param name="Pfad">Datei</param>'#10 +
    '    procedure Speichern(const Pfad: string);'#10),
    Fixed(mSource, '<returns> steht an einer Routine ohne Ergebnis.', 'Doku an die Signatur anpassen'));
  // Auch am Konstruktor und ohne <param>.
  Assert.AreEqual(1, Integer(Length(Findings(Kunden('    /// <returns>Objekt</returns>'#10 +
    '    constructor Create;'#10)))));
  // Fehlendes <returns> nur mit requirePublic; sonst gilt die korrigierte Form aus dem Issue als passend.
  mSource := Kunden('    /// <summary>Lädt.</summary>'#10 +
    '    /// <param name="Pfad">Datei</param>'#10 +
    '    function Laden(const Pfad: string): Boolean;'#10);
  TRuleAssert.Silent(TXmlDocMismatchRule.Create, mSource);
  mConfig := '{"rules": {"xmldoc-mismatch": {"requirePublic": true}}}';
  mFound := Findings(mSource, mConfig);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual('<returns> fehlt.', mFound[0].Message);
  Assert.AreEqual(Kunden('    /// <summary>Lädt.</summary>'#10 +
    '    /// <param name="Pfad">Datei</param>'#10 +
    '    /// <returns></returns>'#10 +
    '    function Laden(const Pfad: string): Boolean;'#10), TTestEdits.ApplyFix(mSource, mFound[0].Fixes[0]));
  mFound := Findings(Kunden('    /// <summary>Zählt.</summary>'#10'    function Anzahl: Integer;'#10), mConfig);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(Kunden('    /// <summary>Zählt.</summary>'#10'    /// <returns></returns>'#10 +
    '    function Anzahl: Integer;'#10), TTestEdits.ApplyFix(Kunden('    /// <summary>Zählt.</summary>'#10 +
    '    function Anzahl: Integer;'#10), mFound[0].Fixes[0]));
  // checkReturns aus: beides still.
  Assert.AreEqual(0, Integer(Length(Findings(mSource,
    '{"rules": {"xmldoc-mismatch": {"requirePublic": true, "checkReturns": false}}}'))));
  Assert.AreEqual(0, Integer(Length(Findings(Kunden('    /// <returns>Objekt</returns>'#10 +
    '    constructor Create;'#10), '{"rules": {"xmldoc-mismatch": {"checkReturns": false}}}'))));
end;

procedure TXmlDocRuleTests.MalformedCharacters;
var
  mSource: string;
begin
  mSource := Kunden('    /// <summary>Liefert True, wenn A < B.</summary>'#10'    function Kleiner: Boolean;'#10);
  Assert.AreEqual(StringReplace(mSource, 'A < B', 'A &lt; B', []), Fixed(mSource,
    'Doku-Kommentar ist kein wohlgeformtes XML: ''<'' muss &lt; heißen.', '''<'' als &lt; schreiben'));
  mSource := Kunden('    /// <summary>Wahr bei 1<2.</summary>'#10'    function Kleiner: Boolean;'#10);
  Assert.AreEqual(StringReplace(mSource, '1<2', '1&lt;2', []), Fixed(mSource,
    'Doku-Kommentar ist kein wohlgeformtes XML: ''<'' muss &lt; heißen.', '''<'' als &lt; schreiben'));
  mSource := Kunden('    /// <summary>Wahr bei a<b).</summary>'#10'    function Kleiner: Boolean;'#10);
  Assert.AreEqual(StringReplace(mSource, 'a<b)', 'a&lt;b)', []), Fixed(mSource,
    'Doku-Kommentar ist kein wohlgeformtes XML: ''<'' muss &lt; heißen (wie W1205).', '''<'' als &lt; schreiben'));
  mSource := Kunden('    /// <summary>Müller & Söhne</summary>'#10'    procedure Firma;'#10);
  Assert.AreEqual(StringReplace(mSource, ' & ', ' &amp; ', []), Fixed(mSource,
    'Doku-Kommentar ist kein wohlgeformtes XML: ''&'' muss &amp; heißen.', '''&'' als &amp; schreiben'));
  mSource := Kunden('    /// <summary>A&B Firma</summary>'#10'    procedure Firma;'#10);
  Assert.AreEqual('Doku-Kommentar ist kein wohlgeformtes XML: ''&'' muss &amp; heißen.',
    OnlyFinding(mSource).Message);
  mSource := Kunden('    /// <summary>A&nbsp;B</summary>'#10'    procedure Firma;'#10);
  Assert.AreEqual(StringReplace(mSource, '&nbsp;', '&amp;nbsp;', []), Fixed(mSource,
    'Doku-Kommentar ist kein wohlgeformtes XML: &nbsp; ist in XML nicht definiert.',
    '''&'' als &amp; schreiben'));
  mSource := Kunden('    /// <summary>Sucht.</summary>'#10'    /// <param name=Id>Nummer</param>'#10 +
    '    procedure Suchen(Id: Integer);'#10);
  Assert.AreEqual(StringReplace(mSource, 'name=Id', 'name="Id"', []), Fixed(mSource,
    'Doku-Kommentar ist kein wohlgeformtes XML: Wert von name ohne Anführungszeichen.',
    'Anführungszeichen setzen'));
  // Mehrere Zeichenfehler in einem Block: jeder für sich.
  Assert.AreEqual(2, Integer(Length(Findings(Kunden('    /// <summary>a < b und c < d</summary>'#10 +
    '    procedure Vergleich;'#10)))));
end;

procedure TXmlDocRuleTests.MalformedTags;
var
  mSource: string;
begin
  // Fremdes Tag ohne Inhalt, nicht an einem Bezeichner: gemeint ist Text.
  mSource := Kunden('    /// <summary>Liefert <T> zurück.</summary>'#10'    function Liste: TObject;'#10);
  Assert.AreEqual(StringReplace(mSource, '<T>', '&lt;T&gt;', []), Fixed(mSource,
    'Doku-Kommentar ist kein wohlgeformtes XML: <T> wird nicht geschlossen.', '<T> als Text schreiben'));
  // Tag ohne sein Attribut ist Text; '…' beginnt keinen Namen.
  mSource := Kunden('    /// <summary>Ohne <param> nicht dokumentiert.</summary>'#10'    procedure Laden;'#10);
  Assert.AreEqual(StringReplace(mSource, '<param>', '&lt;param&gt;', []), Fixed(mSource,
    'Doku-Kommentar ist kein wohlgeformtes XML: <param> wird nicht geschlossen.', '<param> als Text schreiben'));
  Assert.AreEqual('Doku-Kommentar ist kein wohlgeformtes XML: ''<'' muss &lt; heißen.',
    OnlyFinding(Kunden('    /// <summary>Name <…> =</summary>'#10'    procedure Laden;'#10)).Message);
  // Vergessenes Endtag.
  mSource := Kunden('    /// <summary>Lädt'#10'    /// <param name="A">Pfad</param>'#10 +
    '    procedure Laden(A: string);'#10);
  Assert.AreEqual(StringReplace(mSource, '/// <summary>Lädt', '/// <summary>Lädt</summary>', []), Fixed(mSource,
    'Doku-Kommentar ist kein wohlgeformtes XML: <summary> wird nicht geschlossen.', '</summary> ergänzen'));
  mSource := Kunden('    /// <summary>Text<para>mehr</summary>'#10'    procedure Laden;'#10);
  Assert.AreEqual(StringReplace(mSource, 'mehr</summary>', 'mehr</para></summary>', []), Fixed(mSource,
    'Doku-Kommentar ist kein wohlgeformtes XML: <para> wird nicht geschlossen.', '</para> ergänzen'));
  mSource := Kunden('    /// <summary>Zeile<br>Zeile</summary>'#10'    procedure Laden;'#10);
  Assert.AreEqual(StringReplace(mSource, '<br>', '<br/>', []), Fixed(mSource,
    'Doku-Kommentar ist kein wohlgeformtes XML: <br> wird nicht geschlossen.', '<br/> schreiben'));
  mSource := Kunden('    /// <summary>Text</summary></b>'#10'    procedure Laden;'#10);
  Assert.AreEqual(StringReplace(mSource, '</b>', '', []), Fixed(mSource,
    'Doku-Kommentar ist kein wohlgeformtes XML: </b> hat kein öffnendes Tag.', '</b> entfernen'));
  // Nach einem Fehler im Aufbau keine Signaturprüfung (Folgefehler).
  Assert.AreEqual(1, Integer(Length(Findings(Kunden('    /// <summary>Text<para></summary>'#10 +
    '    /// <param name="X">gibt es nicht</param>'#10'    procedure Laden(A: string);'#10)))));
end;

procedure TXmlDocRuleTests.GenericTypeArgumentsAreText;
var
  mSource: string;
begin
  // Typargumente direkt hinter einem Bezeichner sind Text, auch geschachtelt und mit mehreren Parametern.
  Assert.AreEqual(0, Integer(Length(Findings(Kunden('    ///<summary> TMyGeneric<TAbc> blablabla </summary>'#10 +
    '    procedure Laden;'#10)))));
  Assert.AreEqual(0, Integer(Length(Findings(Kunden('    /// <summary>Liefert eine TList<T>.</summary>'#10 +
    '    function Liste: TObject;'#10)))));
  Assert.AreEqual(0, Integer(Length(Findings(Kunden('    /// IList<> Methode zum Löschen'#10 +
    '    procedure Loeschen;'#10)))));
  Assert.AreEqual(0, Integer(Length(Findings(Kunden(
    '    /// <summary>Füllt TDictionary<string, TList<Integer>> und System.Generics.Collections.TPair<K,V>.'#10 +
    '    /// </summary>'#10'    /// <param name="A">Ziel vom Typ TArray<TArray<Byte>></param>'#10 +
    '    procedure Laden(A: Integer);'#10)))));
  // Echte Fehler bleiben: Vergleich im Text, <summary> nicht geschlossen, falsch geschachtelte Tags.
  Assert.AreEqual('Doku-Kommentar ist kein wohlgeformtes XML: ''<'' muss &lt; heißen.',
    OnlyFinding(Kunden('    /// Nur wenn Wert<>nil'#10'    procedure Laden;'#10)).Message);
  mSource := Kunden('    /// <summary>TMyGeneric<TAbc> lädt'#10'    procedure Laden;'#10);
  Assert.AreEqual(StringReplace(mSource, 'lädt', 'lädt</summary>', []), Fixed(mSource,
    'Doku-Kommentar ist kein wohlgeformtes XML: <summary> wird nicht geschlossen.', '</summary> ergänzen'));
  Assert.AreEqual('Doku-Kommentar ist kein wohlgeformtes XML: <i> wird nicht geschlossen.',
    OnlyFinding(Kunden('    /// <summary>TList<T> <b>fett<i>kursiv</b></i></summary>'#10 +
    '    procedure Laden;'#10)).Message);
  // Ein Tag der XML-Dokumentation direkt hinter einem Wort bleibt ein Tag.
  Assert.AreEqual('Doku-Kommentar ist kein wohlgeformtes XML: <c> wird nicht geschlossen.',
    OnlyFinding(Kunden('    /// <summary>Wert<c>nil</summary>'#10'    procedure Laden;'#10)).Message);
end;

procedure TXmlDocRuleTests.CrefFromIndex;
var
  mIndex: ISymbolIndex;
  mFound: TArray<TRuleFinding>;
  mSource: string;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText('unit System;'#10'interface'#10'type'#10'  TObject = class'#10 +
    '  end;'#10'implementation'#10'end.', 'C:\BDS\source\System.pas', nil));
  mIndex.AddUnit(TIndexExtractor.ExtractText('unit Vergleich;'#10'interface'#10'type'#10 +
    '  TVergleicher = class'#10'    function Vergleiche(A, B: Integer): Integer;'#10'  end;'#10 +
    'implementation'#10'end.', 'C:\Projekt\Vergleich.pas', nil));
  mSource := 'unit Kunden;'#10'interface'#10'uses'#10'  Vergleich;'#10'type'#10'  TKunde = class'#10 +
    '    /// <summary>Wie <see cref="TVergleicher.Vergleich"/>.</summary>'#10 +
    '    /// <seealso cref="TVergleicher.Vergleiche"/>'#10 +
    '    /// <seealso cref="M:TVergleicher.Vergleiche(System.Int32,System.Int32)"/>'#10 +
    '    /// <seealso cref="T:TVergleicher"/>'#10 +
    '    /// <seealso cref="Speichern"/>'#10 +
    '    /// <seealso cref="Vergleich.TVergleicher"/>'#10 +
    '    /// <seealso cref="TList{T}"/>'#10 +
    '    /// <exception cref="EGibtsNicht">nie</exception>'#10 +
    '    procedure Laden;'#10'    procedure Speichern;'#10'  end;'#10'implementation'#10'end.';
  mFound := TRuleAssert.IndexFindings(TXmlDocMismatchRule.Create, mSource, mIndex, '', '');
  Assert.AreEqual(2, Integer(Length(mFound)));
  Assert.AreEqual('cref "TVergleicher.Vergleich" zeigt auf kein Symbol (wie W1206). ' +
    'Gemeint ist wohl TVergleicher.Vergleiche.', mFound[0].Message);
  Assert.AreEqual(1, Integer(Length(mFound[0].Fixes)));
  Assert.AreEqual('cref auf TVergleicher.Vergleiche setzen', mFound[0].Fixes[0].Title);
  Assert.AreEqual(StringReplace(mSource, '"TVergleicher.Vergleich"', '"TVergleicher.Vergleiche"', []),
    TTestEdits.ApplyFix(mSource, mFound[0].Fixes[0]));
  Assert.AreEqual('cref "EGibtsNicht" zeigt auf kein Symbol (wie W1206).', mFound[1].Message);
  Assert.AreEqual(0, Integer(Length(mFound[1].Fixes)));
  // Ohne Index und mit unbekannter Unit in uses still.
  Assert.AreEqual(0, Integer(Length(Findings(mSource))));
  mFound := TRuleAssert.IndexFindings(TXmlDocMismatchRule.Create, StringReplace(mSource, '  Vergleich;',
    '  Vergleich, Fremd;', []), mIndex, '', '');
  Assert.AreEqual(0, Integer(Length(mFound)));
end;

procedure TXmlDocRuleTests.RequirePublic;
var
  mSource, mConfig: string;
  mFound: TArray<TRuleFinding>;
begin
  mConfig := '{"rules": {"xmldoc-mismatch": {"requirePublic": true}}}';
  mSource := 'unit Kunden;'#10'interface'#10'type'#10'  TKunde = class(TBasis)'#10'  private'#10 +
    '    procedure Intern;'#10'  public'#10'    /// <summary>Lädt.</summary>'#10'    procedure Laden;'#10 +
    '    [Weak]'#10'    function Suchen(const Id: Integer): TKunde;'#10'    procedure Paint; override;'#10 +
    '    property Tag;'#10'  published'#10'    property Name: string read FName;'#10'  end;'#10 +
    'implementation'#10'type'#10'  TIntern = class'#10'  public'#10'    procedure Lokal;'#10'  end;'#10'end.';
  Assert.AreEqual(0, Integer(Length(Findings(mSource))), 'Standard aus');
  mFound := Findings(mSource, mConfig);
  Assert.AreEqual(2, Integer(Length(mFound)));
  Assert.AreEqual('Öffentliches Mitglied Suchen hat keinen Doku-Kommentar.', mFound[0].Message);
  Assert.AreEqual(10, mFound[0].Range.StartPos.Line);
  Assert.AreEqual('Öffentliches Mitglied Name hat keinen Doku-Kommentar.', mFound[1].Message);
  Assert.AreEqual('Doku-Kommentar erzeugen', mFound[0].Fixes[0].Title);
  Assert.AreEqual(StringReplace(mSource, '    [Weak]'#10, '    /// <summary></summary>'#10 +
    '    /// <param name="Id"></param>'#10'    /// <returns></returns>'#10'    [Weak]'#10, []),
    TTestEdits.ApplyFix(mSource, mFound[0].Fixes[0]));
end;

const
  cRequirePublic = '{"rules": {"xmldoc-mismatch": {"requirePublic": true}}}';
  cAtBodyOff = '{"hints": {"xmlDocAtBody": false}, "rules": {"xmldoc-mismatch": {"requirePublic": true}}}';

/// <summary>Unit mit TKunde.Laden (überladen) und Suchen; über dem ersten Rumpf von Laden ALadenDoc, über Suchen ASuchenDoc (#2426).</summary>
function Ruempfe(const ALadenDoc, ASuchenDoc: string): string;
begin
  Result := 'unit Kunden;'#10'interface'#10'type'#10'  TKunde = class'#10'  public'#10 +
    '    procedure Laden(Id: Integer); overload;'#10'    procedure Laden(const Name: string); overload;'#10 +
    '    function Suchen: Boolean;'#10'  end;'#10'implementation'#10 + ALadenDoc +
    'procedure TKunde.Laden(Id: Integer);'#10'begin'#10'end;'#10#10 +
    'procedure TKunde.Laden(const Name: string);'#10'begin'#10'end;'#10#10 + ASuchenDoc +
    'function TKunde.Suchen: Boolean;'#10'begin'#10'  Result := True;'#10'end;'#10#10'end.';
end;

procedure TXmlDocRuleTests.RequirePublicAcceptsBodyBlock;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := Findings(Ruempfe('/// <summary>Lädt nach Nummer.</summary>'#10,
    '/// <summary>Sucht.</summary>'#10'/// <returns>Gefunden.</returns>'#10), cRequirePublic);
  // Nur die Überladung mit Name hat weder an der Deklaration noch am Rumpf Doku.
  Assert.AreEqual(1, Integer(Length(mFound)), TRuleAssert.LineMessages(mFound));
  Assert.AreEqual('Öffentliches Mitglied Laden hat keinen Doku-Kommentar.', mFound[0].Message);
  Assert.AreEqual(6, mFound[0].Range.StartPos.Line);
end;

procedure TXmlDocRuleTests.RequirePublicStillReportsWithoutAnyBlock;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := Findings(Ruempfe('', '// <summary>Kein Doku-Kommentar.</summary>'#10), cRequirePublic);
  Assert.AreEqual(3, Integer(Length(mFound)), TRuleAssert.LineMessages(mFound));
end;

procedure TXmlDocRuleTests.AtBodyOffReportsAsBefore;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := Findings(Ruempfe('/// <summary>Lädt nach Nummer.</summary>'#10,
    '/// <summary>Sucht.</summary>'#10'/// <returns>Gefunden.</returns>'#10), cAtBodyOff);
  Assert.AreEqual(3, Integer(Length(mFound)), TRuleAssert.LineMessages(mFound));
end;

procedure TXmlDocRuleTests.Options;
var
  mSource: string;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSource := Kunden('    /// <param name="Nummer">Kundennummer</param>'#10'    procedure Suchen(Id: Integer);'#10);
  Assert.AreEqual(1, Integer(Length(Findings(mSource))));
  Assert.AreEqual(0, Integer(Length(Findings(mSource, '{"rules": {"xmldoc-mismatch": "off"}}'))));
  Assert.AreEqual(0, Integer(Length(Findings(mSource, '{"rules": {"group:style": "off"}}'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TXmlDocMismatchRule.Create, mSource,
    '{"rules": {"xmldoc-mismatch": {"exclude": ["Alt/**"]}}}', 'Alt/Kunden.pas'))));
  TConfigurationParser.Parse('{"rules": {"xmldoc-mismatch": {"requirePublic": "ja", "checkReturns": 1}}}', mIssues);
  Assert.AreEqual(2, Integer(Length(mIssues)));
end;

/// <summary>Meldungen aller Befunde, je Zeile eine (für Fehlermeldungen der Tests).</summary>
function Messages(const AFound: TArray<TRuleFinding>): string;
var
  mFinding: TRuleFinding;
begin
  Result := '';
  for mFinding in AFound do
  begin
    Result := Result + mFinding.Message + sLineBreak;
  end;
end;

procedure TXmlDocRuleTests.CodesOnlyWhereDccReports;
const
  // Formen aus Tests/Compilermeldungen (Cm.W1201 bis Cm.W1205), die Delphi 13 mit --doc still übersetzt.
  cSilent: array[0..3] of string = ('<summary>Offenes Element', '<summary>A &unbekannt; B</summary>',
    '<summary>A < B</summary>', '<summary a=>Text</summary>');
var
  mFound: TArray<TRuleFinding>;
  mFinding: TRuleFinding;
  mText: string;
  mSource: string;
begin
  for mText in cSilent do
  begin
    mFound := Findings('unit U;'#10'interface'#10'/// ' + mText + #10'procedure Machen;'#10'implementation'#10 +
      'procedure Machen;'#10'begin'#10'end;'#10'end.');
    Assert.IsTrue(Length(mFound) > 0, mText);
    for mFinding in mFound do
    begin
      Assert.IsFalse(Pos('(wie ', mFinding.Message) > 0, mText + ': ' + mFinding.Message);
    end;
  end;
  // Cm.W1204: dcc meldet W1205 einmal je Kommentar; das Endtag dahinter bleibt ohne Code.
  mFound := Findings('unit U;'#10'interface'#10'/// <sum(mary>Text</sum(mary>'#10'procedure Machen;'#10 +
    'implementation'#10'procedure Machen;'#10'begin'#10'end;'#10'end.');
  Assert.AreEqual(2, Integer(Length(mFound)), Messages(mFound));
  Assert.AreEqual('Doku-Kommentar ist kein wohlgeformtes XML: ''<'' muss &lt; heißen (wie W1205).', mFound[0].Message);
  Assert.AreEqual('Doku-Kommentar ist kein wohlgeformtes XML: ''<'' muss &lt; heißen.', mFound[1].Message);
  // Nur im implementation-Teil dokumentiert dcc nichts: Befund ohne Code.
  mSource := 'unit U;'#10'interface'#10'implementation'#10'/// <summary>Macht.</summary>'#10 +
    '/// <param name="AFalsch">x</param>'#10'procedure Machen(AWert: Integer);'#10'begin'#10'end;'#10 +
    '/// <sum(mary>Text</sum(mary>'#10'procedure Lassen;'#10'begin'#10'end;'#10'end.';
  mFound := Findings(mSource);
  Assert.AreEqual(3, Integer(Length(mFound)), Messages(mFound));
  Assert.AreEqual('<param name="AFalsch"> gibt es nicht; AWert ist nicht beschrieben.', mFound[0].Message);
  Assert.AreEqual('Doku-Kommentar ist kein wohlgeformtes XML: ''<'' muss &lt; heißen.', mFound[1].Message);
end;

{ TDocScannerTests }

/// <summary>Verstöße des Scanners für AXml.</summary>
function ScanFlaws(const AXml: string; out ABroken: Boolean): TArray<TDocFlaw>;
var
  mScanner: TDocScanner;
begin
  mScanner := TDocScanner.Create(AXml);
  try
    mScanner.Scan;
    ABroken := mScanner.Broken;
    Result := mScanner.Flaws;
  finally
    mScanner.Free;
  end;
end;

{ TDocScannerTests }

procedure TDocScannerTests.ElementsWithAttributes;
var
  mScanner: TDocScanner;
  mElements: TArray<TDocElement>;
  mAttribute: TDocAttribute;
begin
  mScanner := TDocScanner.Create('<summary>Text<see cref=''TFoo''/></summary><param name="A">x</param>');
  try
    mScanner.Scan;
    Assert.IsFalse(mScanner.Broken);
    Assert.AreEqual(0, Integer(Length(mScanner.Flaws)));
    mElements := mScanner.Elements;
  finally
    mScanner.Free;
  end;
  Assert.AreEqual(3, Integer(Length(mElements)));
  Assert.AreEqual('summary', mElements[0].Name);
  Assert.IsTrue(mElements[0].HasChildren);
  Assert.AreEqual('see', mElements[1].Name);
  Assert.AreEqual(1, mElements[1].Depth);
  Assert.IsTrue(mElements[1].Attribute('cref', mAttribute));
  Assert.AreEqual('TFoo', mAttribute.Value);
  // Leeres Element: Endtag fällt mit dem Starttag zusammen.
  Assert.AreEqual(mElements[1].OpenStop, mElements[1].Stop);
  Assert.IsTrue(mElements[2].Attribute('name', mAttribute));
  Assert.AreEqual('A', mAttribute.Value);
  Assert.AreEqual(0, mElements[2].Depth);
end;

procedure TDocScannerTests.Entities;
var
  mFlaws: TArray<TDocFlaw>;
  mBroken: Boolean;
begin
  Assert.AreEqual(0, Integer(Length(ScanFlaws('a &lt; b &#60; &#x3C; &amp;', mBroken))));
  mFlaws := ScanFlaws('&# &#x; &nbsp; A&B', mBroken);
  Assert.IsFalse(mBroken);
  Assert.AreEqual(4, Integer(Length(mFlaws)));
  Assert.AreEqual('Doku-Kommentar ist kein wohlgeformtes XML: &nbsp; ist in XML nicht definiert.', mFlaws[2].Message);
  Assert.AreEqual(17, mFlaws[3].Start);
end;

procedure TDocScannerTests.TypeArgumentsAreText;
var
  mScanner: TDocScanner;
  mElements: TArray<TDocElement>;
begin
  mScanner := TDocScanner.Create('<summary>TDictionary<string, TList<Integer>> und TMyGeneric<TAbc></summary>');
  try
    mScanner.Scan;
    Assert.IsFalse(mScanner.Broken);
    Assert.AreEqual(0, Integer(Length(mScanner.Flaws)));
    mElements := mScanner.Elements;
  finally
    mScanner.Free;
  end;
  Assert.AreEqual(1, Integer(Length(mElements)));
  Assert.AreEqual('summary', mElements[0].Name);
  Assert.IsFalse(mElements[0].HasChildren);
end;

procedure TDocScannerTests.BrokenStructureStops;
var
  mFlaws: TArray<TDocFlaw>;
  mBroken: Boolean;
begin
  mFlaws := ScanFlaws('<summary a="x>Text</summary> & ', mBroken);
  Assert.IsTrue(mBroken);
  Assert.AreEqual(1, Integer(Length(mFlaws)));
  Assert.AreEqual('Doku-Kommentar ist kein wohlgeformtes XML: Anführungszeichen hinter a fehlt.', mFlaws[0].Message);
  mFlaws := ScanFlaws('<b>x<!-- offen', mBroken);
  Assert.IsTrue(mBroken);
  Assert.AreEqual('Doku-Kommentar ist kein wohlgeformtes XML: <!-- wird nicht mit --> geschlossen.', mFlaws[0].Message);
  mFlaws := ScanFlaws('<summary>Text<b x=1>fett</b>', mBroken);
  Assert.IsTrue(mBroken);
  Assert.AreEqual(2, Integer(Length(mFlaws)));
  Assert.AreEqual('Doku-Kommentar ist kein wohlgeformtes XML: Wert von x ohne Anführungszeichen.', mFlaws[0].Message);
  Assert.AreEqual('</summary> ergänzen', mFlaws[1].FixTitle);
end;

initialization
  TDUnitX.RegisterTestFixture(TXmlDocRuleTests);
  TDUnitX.RegisterTestFixture(TDocScannerTests);

end.
