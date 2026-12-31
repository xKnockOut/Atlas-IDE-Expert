unit Atlas.IDE.Editor.Hover.Internals.Response.Tests;

// Antwort des Servers auf textDocument/hover lesen (Atlas.IDE.Editor.Hover.Internals.Response): Objekt "atlas",
// Rückfall auf den Klartext, Dokumentation, published-Mitglieder und neu zugewiesene Variablen. Die Zusatzabschnitte
// (Typargumente, Handler, Wirkungen, Ausnahmen, Mitglieder) lesen die Tests des Satzes mit.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  THoverResponseTests = class
  public
    [Test]
    procedure ReadsAtlasParts;
    [Test]
    procedure FallsBackToPlainText;
    [Test]
    procedure ReadsStructuredDocumentation;
    /// <summary>#1123: Nur Begründungen strukturiert; die Doku als Klartext bleibt davor.</summary>
    [Test]
    procedure KeepsPlainDocumentationBeforeRationale;
    /// <summary>#1921: Über einem Unit-Namen bleibt der Dateipfad vor dem Inhalt der Unit stehen.</summary>
    [Test]
    procedure KeepsPathBeforeUnitContents;
    /// <summary>#110: atlas.published, Filter und Liste für die Zwischenablage.</summary>
    [Test]
    procedure ReadsPublishedMembers;
    [Test]
    procedure ReadsReassigned;
    /// <summary>„Erste Stelle“ einer Wirkung: Datei ohne Ordner und Zeile ab 1.</summary>
    [Test]
    procedure NamesPlaceOfEffect;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Plugin.Documentation.Contract,
  Atlas.IDE.Editor.Hover.Contract,
  Atlas.IDE.Editor.Hover.Internals.Response;

const
  // TGalleryFrameClass = class of TBFrame; TBFrame = class(TFrame) in Gallery.Types.pas.
  cHoverJson =
    '{"contents": "TBFrame = class(TFrame)", "atlas": {' +
    '"declaration": "TBFrame = class(TFrame)", "unit": "Gallery.Types", "documentation": "Basis aller Seiten.",' +
    '"kind": "class", "file": "C:\\P\\Gallery.Types.pas", "line": 19, "character": 2,' +
    '"docWiki": "https://docwiki/TBFrame",' +
    '"links": [{"name": "TFrame", "unit": "Vcl.Forms", "file": "C:\\RTL\\Vcl.Forms.pas", "line": 500, ' +
    '"character": 2, "start": 16, "length": 6}],' +
    '"chainOf": "TBFrame", "ancestors": [' +
    '{"name": "TBFrame", "file": "C:\\P\\Gallery.Types.pas", "line": 19, "character": 2},' +
    '{"name": "TFrame", "file": "C:\\RTL\\Vcl.Forms.pas", "line": 500, "character": 2},' +
    '{"name": "TObject", "unit": "System", "file": "C:\\RTL\\System.pas", "line": 10, "character": 2}]}}';

function Parse(const AJson: string): TAtlasHoverData;
begin
  // FromResponse liest wie FromHover und gibt die Antwort frei.
  Result := TAtlasHoverResponse.FromResponse(TJSONObject.ParseJSONValue(AJson));
end;

{ THoverResponseTests }

procedure THoverResponseTests.ReadsAtlasParts;
var
  mData: TAtlasHoverData;
begin
  mData := Parse(cHoverJson);
  Assert.IsTrue(mData.Found);
  Assert.AreEqual('TBFrame = class(TFrame)', mData.Declaration);
  Assert.AreEqual('Gallery.Types', mData.UnitName);
  Assert.AreEqual('Basis aller Seiten.', mData.Documentation);
  Assert.AreEqual('class', mData.Kind);
  Assert.AreEqual('https://docwiki/TBFrame', mData.DocWiki);
  Assert.AreEqual('C:\P\Gallery.Types.pas', mData.Location.FileName);
  Assert.AreEqual(19, mData.Location.Line);
  Assert.AreEqual('TBFrame', mData.Location.Name, 'aus dem ersten Kettenglied');
  Assert.AreEqual(1, Integer(Length(mData.Links)));
  Assert.AreEqual(16, mData.Links[0].Start);
  Assert.AreEqual('TFrame', mData.Links[0].Target.Name);
  Assert.AreEqual(500, mData.Links[0].Target.Line);
  Assert.AreEqual('TBFrame', mData.ChainOf);
  Assert.AreEqual(3, Integer(Length(mData.Ancestors)));
  Assert.AreEqual('System', mData.Ancestors[2].UnitName);
end;

procedure THoverResponseTests.FallsBackToPlainText;
var
  mData: TAtlasHoverData;
begin
  mData := Parse('{"contents": {"kind": "markdown", "value": "```pascal\nprocedure Lauf;\n```\n\nStartet."}}');
  Assert.AreEqual('procedure Lauf;', mData.Declaration);
  Assert.AreEqual('Startet.', mData.Documentation);
  Assert.AreEqual(0, Integer(Length(mData.Links)));
  Assert.IsFalse(mData.Location.HasLocation);
  Assert.IsFalse(TAtlasHoverResponse.FromHover(nil).Found);
  Assert.IsFalse(TAtlasHoverResponse.FromResponse(nil).Found);
end;

procedure THoverResponseTests.ReadsStructuredDocumentation;
var
  mData: TAtlasHoverData;
begin
  // #654: documentation als Abschnitte, Klartext in documentationText, Anzeige in xmlDoc.
  mData := Parse('{"contents": "x", "atlas": {"declaration": "constructor Create(AOwner: TComponent);",' +
    '"documentationText": "Legt an.\nAOwner: Besitzer", "documentation": {"sections": [' +
    '{"kind": "summary", "runs": [{"kind": "text", "text": "Legt an."}]},' +
    '{"kind": "param", "name": "AOwner", "runs": [{"kind": "text", "text": "Besitzer"}]}]},' +
    '"xmlDoc": {"expand": "collapsed", "maxLines": 8}}}');
  Assert.AreEqual('Legt an.'#10'AOwner: Besitzer', mData.Documentation);
  Assert.AreEqual(2, Integer(Length(mData.Doc.Sections)));
  Assert.AreEqual('AOwner', mData.Doc.Sections[1].Name);
  Assert.IsTrue(mData.Display.Known);
  Assert.AreEqual(Ord(TAtlasDocExpand.Collapsed), Ord(mData.Display.Expand));
  Assert.AreEqual(8, mData.Display.MaxLines);
  // Ältere Server: documentation als Text, keine Anzeige-Angabe.
  mData := Parse(cHoverJson);
  Assert.IsTrue(mData.Doc.IsEmpty);
  Assert.IsFalse(mData.Display.Known);
end;

procedure THoverResponseTests.KeepsPlainDocumentationBeforeRationale;
var
  mData: TAtlasHoverData;
begin
  mData := Parse('{"contents": "x", "atlas": {"declaration": "var Zaehler: Integer;",' +
    '"documentationText": "Zaehlt.", "documentation": {"sections": [' +
    '{"kind": "rationale", "name": "WHY", "runs": [{"kind": "text", "text": "Schnell."}]}]}}}');
  Assert.AreEqual(2, Integer(Length(mData.Doc.Sections)));
  Assert.AreEqual(Ord(TAtlasDocSectionKind.Summary), Ord(mData.Doc.Sections[0].Kind));
  Assert.AreEqual('Zaehlt.', mData.Doc.Sections[0].Text);
  Assert.AreEqual(Ord(TAtlasDocSectionKind.Rationale), Ord(mData.Doc.Sections[1].Kind));
end;

procedure THoverResponseTests.KeepsPathBeforeUnitContents;
var
  mData: TAtlasHoverData;
begin
  mData := Parse('{"contents": "x", "atlas": {"declaration": "unit Werk;",' +
    '"documentationText": "C:\\P\\Werk.pas", "documentation": {"sections": [' +
    '{"kind": "unitContents", "heading": "TYPEN (1)", "name": "Klassen", "runs": [' +
    '{"kind": "ref", "text": "TKunde", "target": "TKunde", "file": "C:\\P\\Werk.pas", "line": 3}]}]}}}');
  Assert.AreEqual(2, Integer(Length(mData.Doc.Sections)));
  Assert.AreEqual('C:\P\Werk.pas', mData.Doc.Sections[0].Text);
  Assert.AreEqual(Ord(TAtlasDocSectionKind.UnitContents), Ord(mData.Doc.Sections[1].Kind));
  Assert.AreEqual('TYPEN (1)', mData.Doc.Sections[1].Heading);
  Assert.AreEqual('Klassen', mData.Doc.Sections[1].Name);
  Assert.AreEqual(3, mData.Doc.Sections[1].Runs[0].Location.Line);
end;

procedure THoverResponseTests.ReadsPublishedMembers;
var
  mData: TAtlasHoverData;
begin
  mData := Parse('{"contents": "x", "atlas": {"declaration": "TKnopf = class(TBasis)", "file": "C:\\P\\K.pas",' +
    '"line": 3, "character": 2, "ancestors": [{"name": "TKnopf", "file": "C:\\P\\K.pas", "line": 3,' +
    '"character": 2}], "published": {"defaultProperty": "Items[I: Integer]: string", "members": [' +
    '{"name": "Aktiv", "type": "Boolean", "default": "False", "defaultKind": "implicit", "declaringClass": "TKnopf"},' +
    '{"name": "Titel", "type": "string", "stored": "False", "declaringClass": "TBasis"},' +
    '{"name": "Zahl", "type": "Integer", "defaultKind": "nodefault", "declaringClass": "TBasis"},' +
    '{"name": "OnKlick", "type": "TKlickEvent", "declaringClass": "TBasis", "event": true}]}}}');
  Assert.AreEqual(4, Integer(Length(mData.Members)));
  Assert.AreEqual('Items[I: Integer]: string', mData.DefaultProperty);
  Assert.AreEqual<TAtlasHoverDefaultKind>(hdImplicit, mData.Members[0].DefaultKind);
  Assert.AreEqual<TAtlasHoverDefaultKind>(hdNoDefault, mData.Members[2].DefaultKind);
  Assert.IsTrue(mData.Members[3].IsEvent);
  Assert.AreEqual(3, mData.MemberCount(False));
  Assert.AreEqual(1, mData.MemberCount(True));
  Assert.AreEqual('False (implizit)', mData.Members[0].DefaultText('implizit'));
  Assert.AreEqual('stored False', mData.Members[1].DefaultText('implizit'));
  // Eigene (TKnopf) bzw. nur mit Vorgabe.
  Assert.AreEqual(1, Integer(Length(mData.VisibleMembers(False, False, False))));
  Assert.AreEqual(1, Integer(Length(mData.VisibleMembers(False, True, True))));
  Assert.AreEqual(0, Integer(Length(mData.VisibleMembers(True, False, False))));
  Assert.AreEqual('TKnopf' + sLineBreak + 'Aktiv'#9'Boolean'#9'False (implizit)'#9'TKnopf' + sLineBreak +
    'Titel'#9'string'#9'stored False'#9'TBasis' + sLineBreak + 'Zahl'#9'Integer'#9'nodefault'#9'TBasis' + sLineBreak +
    'OnKlick'#9'TKlickEvent'#9#9'TBasis' + sLineBreak + 'Items[I: Integer]: string'#9'default',
    mData.MembersText(True, False, 'implizit'));
  Assert.AreEqual(0, Integer(Length(Parse(cHoverJson).Members)));
end;

procedure THoverResponseTests.ReadsReassigned;
var
  mData: TAtlasHoverData;
  mBefore, mAfter: string;
begin
  mData := Parse('{"contents": "x", "atlas": {"declaration": "Summe: Integer", "kind": "variable",' +
    '"reassigned": {"target": "locals", "writes": 3, "lines": [4, 6, 8]}}}');
  Assert.AreEqual('locals', mData.ReassignedTarget);
  Assert.AreEqual(3, mData.ReassignedWrites);
  Assert.AreEqual(3, Integer(Length(mData.ReassignedLines)));
  // Zeilen 1-basiert.
  Assert.AreEqual('3 x 5, 7, 9', mData.ReassignedText('eins %s', '%d x %s'));
  mData.ReassignedWrites := 1;
  mData.ReassignedLines := TArray<Integer>.Create(11);
  Assert.AreEqual('eins 12', mData.ReassignedText('eins %s', '%d x %s'));
  // Mehr als fünf Zeilen werden gekürzt.
  mData.ReassignedWrites := 7;
  mData.ReassignedLines := TArray<Integer>.Create(0, 1, 2, 3, 4, 5, 6);
  Assert.AreEqual('7 x 1, 2, 3, 4, 5, ' + #$2026, mData.ReassignedText('eins %s', '%d x %s'));
  // Für Verweise (#3331): Text vor und nach der Zeilenliste.
  Assert.IsTrue(mData.ReassignedSplit('eins (Zeile %s)', '%d x (Zeilen %s)', mBefore, mAfter));
  Assert.AreEqual('7 x (Zeilen ', mBefore);
  Assert.AreEqual(')', mAfter);
  // Ausgeblendet (Einstellung aus oder Art nicht gewaehlt).
  mData.ClearReassigned;
  Assert.AreEqual('', mData.ReassignedTarget);
  Assert.AreEqual('', mData.ReassignedText('eins %s', '%d x %s'));
  Assert.IsFalse(mData.ReassignedSplit('eins %s', '%d x %s', mBefore, mAfter));
  // Ohne Angabe nichts.
  mData := Parse(cHoverJson);
  Assert.AreEqual('', mData.ReassignedTarget);
  Assert.AreEqual(0, Integer(Length(mData.ReassignedLines)));
end;

procedure THoverResponseTests.NamesPlaceOfEffect;
var
  mData: TAtlasHoverData;
begin
  mData := Parse('{"contents": "x", "atlas": {"declaration": "procedure X", "effects": {"summary": "blockiert",' +
    '"sites": [{"call": "Sleep", "file": "C:/P/Cache.pas", "line": 143}]}}}');
  Assert.AreEqual('Cache.pas:144', mData.Facts.Effects.Place);
  Assert.AreEqual('Cache.pas:144', mData.Facts.Jumps[mData.Facts.Effects.Jump].PlaceText);
end;

initialization
  TDUnitX.RegisterTestFixture(THoverResponseTests);

end.
