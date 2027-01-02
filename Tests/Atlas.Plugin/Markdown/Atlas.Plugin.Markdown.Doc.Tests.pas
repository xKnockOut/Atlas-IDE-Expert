unit Atlas.Plugin.Markdown.Doc.Tests;

// Markdown der Issue-Vorschau (#1264): Blöcke (Überschrift, Absatz, Listen
// mit Ebenen und Aufgaben, Code mit Sprache, Zitat, Trennlinie, Tabelle,
// Bild mit YouTrack-Attributen und <img>), Fließtext (fett, kursiv, Code,
// Links, nackte Adressen, Entitäten, <br>, snake_case), Doku-Läufe für den
// Renderer der XMLDoc, Stücke um alleinstehende Bilder und Links ohne
// Codeblöcke.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasMarkdownTests = class
  public
    [Test]
    procedure BlocksOfMixedText;
    [Test]
    procedure ListLevelsAndTasks;
    [Test]
    procedure TableRowsAndCells;
    [Test]
    procedure ImageLines;
    [Test]
    procedure IndentedAndUnclosedCode;
    [Test]
    procedure InlineEmphasisCodeAndLinks;
    [Test]
    procedure InlineKeepsSnakeCaseAndLoneStars;
    [Test]
    procedure InlineEntitiesBreaksAndHtml;
    [Test]
    procedure InlinePartDirect;
    [Test]
    procedure DocRunsAndCodeLanguage;
    [Test]
    procedure SegmentsSplitAtImages;
    [Test]
    procedure LinksSkipCode;
    [Test]
    procedure NumberedTasksAndLines;
    [Test]
    procedure TaskModesBoxesPlainClickable;
    /// <summary>A12-1: Eine Adresse mit einem Anfang, den Atlas für Kästchen, Testmarken und Kennungen vergibt, bleibt
    /// im Text des Trackers Text: Ein Klick darauf hakte sonst einen Punkt ab oder startete einen Test.</summary>
    [Test]
    procedure InternalAddressesStayText;
    /// <summary>Mit Tabulator eingerückter Code verliert nur die Einrückung (#4595).</summary>
    [Test]
    procedure TabsIndentCode;
    /// <summary>Nur # hinter einem Leerzeichen schließen die Überschrift (#4595).</summary>
    [Test]
    procedure HeadingKeepsItsOwnHash;
    /// <summary>Ausgeglichene Klammern gehören zur Adresse von Links und Bildern (#4595).</summary>
    [Test]
    procedure AddressesKeepTheirParentheses;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Documentation.Contract,
  Atlas.IDE.Tracker.Issues.Internals.ChecklistTestChips,
  Atlas.IDE.Tracker.Issues.Internals.TextLinks,
  Atlas.Plugin.Markdown.Doc,
  Atlas.Plugin.Markdown.Internals.Spans,
  Atlas.Plugin.Markdown.Contract;

function Lines(const AParts: TArray<string>): string;
begin
  Result := string.Join(#10, AParts);
end;

{ TAtlasMarkdownTests }

procedure TAtlasMarkdownTests.BlocksOfMixedText;
var
  mBlocks: TArray<TAtlasMarkdownBlock>;
begin
  mBlocks := TAtlasMarkdown.Blocks(Lines(TArray<string>.Create('## Ziel ##', '', 'Erste Zeile',
    'zweite Zeile', '', '```js', 'var x = 1;', '```', '', '> Zitat', '> weiter', '', '---', '',
    '<!-- Kommentar -->', 'Ende')));
  Assert.AreEqual(Integer(6), Integer(Length(mBlocks)));
  Assert.AreEqual<TAtlasMarkdownBlockKind>(TAtlasMarkdownBlockKind.Heading, mBlocks[0].Kind);
  Assert.AreEqual(Integer(2), mBlocks[0].Level);
  Assert.AreEqual('Ziel', mBlocks[0].Text);
  Assert.AreEqual<TAtlasMarkdownBlockKind>(TAtlasMarkdownBlockKind.Paragraph, mBlocks[1].Kind);
  Assert.AreEqual('Erste Zeile'#10'zweite Zeile', mBlocks[1].Text, 'Umbruch bleibt');
  Assert.AreEqual<TAtlasMarkdownBlockKind>(TAtlasMarkdownBlockKind.Code, mBlocks[2].Kind);
  Assert.AreEqual('js', mBlocks[2].Info);
  Assert.AreEqual('var x = 1;', mBlocks[2].Text);
  Assert.AreEqual<TAtlasMarkdownBlockKind>(TAtlasMarkdownBlockKind.Quote, mBlocks[3].Kind);
  Assert.AreEqual('Zitat'#10'weiter', mBlocks[3].Text);
  Assert.AreEqual<TAtlasMarkdownBlockKind>(TAtlasMarkdownBlockKind.Rule, mBlocks[4].Kind);
  Assert.AreEqual<TAtlasMarkdownBlockKind>(TAtlasMarkdownBlockKind.Paragraph,
    mBlocks[5].Kind, 'HTML-Kommentar entfällt');
  Assert.AreEqual('Ende', mBlocks[5].Text);
end;

procedure TAtlasMarkdownTests.ListLevelsAndTasks;
var
  mBlocks: TArray<TAtlasMarkdownBlock>;
begin
  mBlocks := TAtlasMarkdown.Blocks(Lines(TArray<string>.Create('- eins', '  Fortsetzung', '  - zwei',
    '    - drei', '      - vier', '        - fünf', '- [ ] offen', '- [x] erledigt', '1. Nummer', '2) Klammer',
    '-kein Punkt')));
  Assert.AreEqual(Integer(10), Integer(Length(mBlocks)));
  Assert.AreEqual('•', mBlocks[0].Marker);
  Assert.AreEqual(Integer(1), mBlocks[0].Level);
  Assert.AreEqual('eins'#10'Fortsetzung', mBlocks[0].Text);
  Assert.AreEqual(Integer(2), mBlocks[1].Level);
  Assert.AreEqual(Integer(3), mBlocks[2].Level);
  Assert.AreEqual(Integer(4), mBlocks[3].Level);
  Assert.AreEqual(Integer(TAtlasMarkdown.cMaxListLevel), mBlocks[4].Level, 'tiefer bleibt auf der letzten Ebene');
  Assert.AreEqual('☐', mBlocks[5].Marker);
  Assert.AreEqual('offen', mBlocks[5].Text);
  Assert.AreEqual(Integer(1), mBlocks[5].Level);
  Assert.AreEqual('☑', mBlocks[6].Marker);
  Assert.AreEqual('1.', mBlocks[7].Marker);
  Assert.AreEqual('2.', mBlocks[8].Marker);
  Assert.AreEqual('Klammer', mBlocks[8].Text);
  Assert.AreEqual<TAtlasMarkdownBlockKind>(TAtlasMarkdownBlockKind.Paragraph, mBlocks[9].Kind);
end;

procedure TAtlasMarkdownTests.TableRowsAndCells;
var
  mBlocks: TArray<TAtlasMarkdownBlock>;
begin
  mBlocks := TAtlasMarkdown.Blocks(Lines(TArray<string>.Create('| Feld | Wert |', '|:---|---:|',
    '| a \| b | `x|y` |', '| c | d |', '', 'danach')));
  Assert.AreEqual(Integer(2), Integer(Length(mBlocks)));
  Assert.AreEqual<TAtlasMarkdownBlockKind>(TAtlasMarkdownBlockKind.Table, mBlocks[0].Kind);
  Assert.AreEqual(Integer(3), Integer(Length(mBlocks[0].Rows)));
  Assert.AreEqual('Feld', mBlocks[0].Rows[0][0]);
  Assert.AreEqual('Wert', mBlocks[0].Rows[0][1]);
  Assert.AreEqual('a | b', mBlocks[0].Rows[1][0], 'maskierter Trenner');
  Assert.AreEqual('`x|y`', mBlocks[0].Rows[1][1], 'Trenner im Code');
  Assert.AreEqual('d', mBlocks[0].Rows[2][1]);
end;

procedure TAtlasMarkdownTests.ImageLines;
var
  mBlocks: TArray<TAtlasMarkdownBlock>;
begin
  mBlocks := TAtlasMarkdown.Blocks(Lines(TArray<string>.Create('![Skizze](skizze.png){width=70%}', '',
    '![](https://h.de/a.png "Titel")', '', '<img src="b.png" alt="B &amp; C">', '',
    'Text mit ![inline](c.png) bleibt Absatz')));
  Assert.AreEqual(Integer(4), Integer(Length(mBlocks)));
  Assert.AreEqual<TAtlasMarkdownBlockKind>(TAtlasMarkdownBlockKind.Image, mBlocks[0].Kind);
  Assert.AreEqual('Skizze', mBlocks[0].Text);
  Assert.AreEqual('skizze.png', mBlocks[0].Info);
  Assert.AreEqual('https://h.de/a.png', mBlocks[1].Info, 'ohne Titel');
  Assert.AreEqual('b.png', mBlocks[2].Info);
  Assert.AreEqual('B & C', mBlocks[2].Text);
  Assert.AreEqual<TAtlasMarkdownBlockKind>(TAtlasMarkdownBlockKind.Paragraph, mBlocks[3].Kind);
end;

procedure TAtlasMarkdownTests.IndentedAndUnclosedCode;
var
  mBlocks: TArray<TAtlasMarkdownBlock>;
begin
  mBlocks := TAtlasMarkdown.Blocks(Lines(TArray<string>.Create('    begin', '      x := 1;', '    end;', '',
    '~~~', 'offen bis zum Ende')));
  Assert.AreEqual(Integer(2), Integer(Length(mBlocks)));
  Assert.AreEqual<TAtlasMarkdownBlockKind>(TAtlasMarkdownBlockKind.Code, mBlocks[0].Kind);
  Assert.AreEqual('begin'#10'  x := 1;'#10'end;', mBlocks[0].Text);
  Assert.AreEqual<TAtlasMarkdownBlockKind>(TAtlasMarkdownBlockKind.Code, mBlocks[1].Kind);
  Assert.AreEqual('offen bis zum Ende', mBlocks[1].Text);
  Assert.AreEqual('', mBlocks[1].Info);
end;

procedure TAtlasMarkdownTests.InlineEmphasisCodeAndLinks;
var
  mRuns: TAtlasDocRuns;
begin
  mRuns := TAtlasMarkdown.InlineRuns('**fett** und *kursiv* mit `code` und [Link](https://x.de/a "T") ' +
    'oder https://y.de/b.');
  Assert.AreEqual(Integer(10), Integer(Length(mRuns)));
  Assert.AreEqual('fett', mRuns[0].Text);
  Assert.IsTrue(mRuns[0].Bold);
  Assert.AreEqual(' und ', mRuns[1].Text);
  Assert.IsFalse(mRuns[1].Bold);
  Assert.AreEqual('kursiv', mRuns[2].Text);
  Assert.IsTrue(mRuns[2].Italic);
  Assert.AreEqual<TAtlasDocRunKind>(TAtlasDocRunKind.Code, mRuns[4].Kind);
  Assert.AreEqual('code', mRuns[4].Text);
  Assert.AreEqual<TAtlasDocRunKind>(TAtlasDocRunKind.Link, mRuns[6].Kind);
  Assert.AreEqual('Link', mRuns[6].Text);
  Assert.AreEqual('https://x.de/a', mRuns[6].Target);
  Assert.AreEqual<TAtlasDocRunKind>(TAtlasDocRunKind.Link, mRuns[8].Kind, 'nackte Adresse');
  Assert.AreEqual('https://y.de/b', mRuns[8].Target, 'Punkt am Ende gehört nicht dazu');
  Assert.AreEqual('.', mRuns[9].Text);
end;

procedure TAtlasMarkdownTests.InlineKeepsSnakeCaseAndLoneStars;
var
  mRuns: TAtlasDocRuns;
begin
  mRuns := TAtlasMarkdown.InlineRuns('my_var_name * 2 und ~~alt~~ \*kein\*');
  Assert.AreEqual(Integer(1), Integer(Length(mRuns)));
  Assert.AreEqual('my_var_name * 2 und alt *kein*', mRuns[0].Text);
  Assert.IsFalse(mRuns[0].Italic);
  mRuns := TAtlasMarkdown.InlineRuns('Titel', True, False);
  Assert.IsTrue(mRuns[0].Bold, 'Überschrift fett');
end;

procedure TAtlasMarkdownTests.InlineEntitiesBreaksAndHtml;
var
  mRuns: TAtlasDocRuns;
begin
  mRuns := TAtlasMarkdown.InlineRuns('a &amp; b &#65;<br>c'#10'<a href="https://z.de">Z</a> <https://w.de>');
  Assert.AreEqual(Integer(7), Integer(Length(mRuns)));
  Assert.AreEqual('a & b A', mRuns[0].Text);
  Assert.AreEqual<TAtlasDocRunKind>(TAtlasDocRunKind.LineBreak, mRuns[1].Kind);
  Assert.AreEqual('c', mRuns[2].Text);
  Assert.AreEqual<TAtlasDocRunKind>(TAtlasDocRunKind.LineBreak, mRuns[3].Kind);
  Assert.AreEqual<TAtlasDocRunKind>(TAtlasDocRunKind.Link, mRuns[4].Kind);
  Assert.AreEqual('Z', mRuns[4].Text);
  Assert.AreEqual('https://z.de', mRuns[4].Target);
  Assert.AreEqual('https://w.de', mRuns[6].Target);
  Assert.AreEqual('<b> & "x"', TAtlasMarkdown.DecodeHtml('&lt;b&gt; &amp; &quot;x&quot;'));
  Assert.AreEqual('a b ''c'' &nbsp;', TAtlasMarkdown.DecodeHtml('a&nbsp;b &#39;c&#39; &amp;nbsp;'));
end;

procedure TAtlasMarkdownTests.InlinePartDirect;
var
  mRuns: TAtlasDocRuns;
begin
  // Der Fließtext-Teil allein: kursiv als Grundlage, Bild im Text als Link, Attribute in beiden Anführungen.
  mRuns := TAtlasMarkdownInline.Runs('x <img alt=''A'' src="https://b.de/i.png">', False, True);
  Assert.AreEqual(Integer(2), Integer(Length(mRuns)));
  Assert.IsTrue(mRuns[0].Italic);
  Assert.AreEqual<TAtlasDocRunKind>(TAtlasDocRunKind.Link, mRuns[1].Kind);
  Assert.AreEqual('A', mRuns[1].Text);
  Assert.AreEqual('https://b.de/i.png', mRuns[1].Target);
  Assert.AreEqual('3', TAtlasMarkdownInline.HtmlAttribute('<td colspan=3>', 'colspan'));
  Assert.AreEqual('', TAtlasMarkdownInline.HtmlAttribute('<td>', 'colspan'));
  // #4630: Ohne Anführungszeichen endet der Wert an Leerraum und am Ende des Tags, nicht an einem Schrägstrich.
  Assert.AreEqual('https://h.de/a.png', TAtlasMarkdownInline.HtmlAttribute('<img src=https://h.de/a.png>', 'src'));
  Assert.AreEqual('https://h.de/a.png', TAtlasMarkdownInline.HtmlAttribute('<img src=https://h.de/a.png'#9'alt=A>',
    'src'));
  Assert.AreEqual('a.png', TAtlasMarkdownInline.HtmlAttribute('<img src=a.png/>', 'src'), 'leeres Element');
  mRuns := TAtlasMarkdownInline.Runs('x <img src=https://b.de/i.png/>', False, False);
  Assert.AreEqual('https://b.de/i.png', mRuns[1].Target, 'leeres Element im Fließtext');
end;

procedure TAtlasMarkdownTests.DocRunsAndCodeLanguage;
var
  mDoc: TAtlasDoc;
  mRuns: TAtlasDocRuns;
begin
  mDoc := TAtlasMarkdown.ToDoc(Lines(TArray<string>.Create('# Kopf', '', '- a', '- b', '', '```json',
    '{}', '```', '', '```pascal', 'begin end;', '```')));
  Assert.AreEqual(Integer(1), Integer(Length(mDoc.Sections)));
  mRuns := mDoc.Sections[0].Runs;
  Assert.AreEqual('Kopf', mRuns[0].Text);
  Assert.IsTrue(mRuns[0].Bold);
  Assert.AreEqual<TAtlasDocRunKind>(TAtlasDocRunKind.Paragraph, mRuns[1].Kind);
  Assert.AreEqual<TAtlasDocRunKind>(TAtlasDocRunKind.Bullet, mRuns[2].Kind);
  Assert.AreEqual(Integer(1), mRuns[2].Level);
  Assert.AreEqual<TAtlasDocRunKind>(TAtlasDocRunKind.Bullet, mRuns[4].Kind, 'kein Absatz zwischen Punkten');
  Assert.AreEqual<TAtlasDocRunKind>(TAtlasDocRunKind.Paragraph, mRuns[6].Kind, 'Absatz nach der Liste');
  Assert.AreEqual<TAtlasDocRunKind>(TAtlasDocRunKind.CodeBlock, mRuns[7].Kind);
  Assert.AreEqual('json', mRuns[7].Target);
  Assert.IsFalse(mRuns[7].IsDelphiCode, 'JSON nicht als Delphi einfärben');
  Assert.AreEqual<TAtlasDocRunKind>(TAtlasDocRunKind.CodeBlock, mRuns[8].Kind);
  Assert.IsTrue(mRuns[8].IsDelphiCode);
  Assert.AreEqual(Integer(9), Integer(Length(mRuns)), 'kein Absatz am Ende');
  Assert.IsTrue(TAtlasMarkdown.ToDoc('   ').IsEmpty);
end;

procedure TAtlasMarkdownTests.SegmentsSplitAtImages;
var
  mSegments: TArray<TAtlasMarkdownSegment>;
begin
  mSegments := TAtlasMarkdown.Segments(Lines(TArray<string>.Create('Vorher', '', '![s](bilder/skizze.png)',
    '', 'Nachher')));
  Assert.AreEqual(Integer(3), Integer(Length(mSegments)));
  Assert.AreEqual<TAtlasMarkdownSegmentKind>(TAtlasMarkdownSegmentKind.Doc, mSegments[0].Kind);
  Assert.AreEqual<TAtlasMarkdownSegmentKind>(TAtlasMarkdownSegmentKind.Image, mSegments[1].Kind);
  Assert.AreEqual('bilder/skizze.png', mSegments[1].Image.Url);
  Assert.AreEqual('s', mSegments[1].Image.Text);
  Assert.AreEqual<TAtlasMarkdownSegmentKind>(TAtlasMarkdownSegmentKind.Doc, mSegments[2].Kind);
  // In einer Doku ohne Bildfläche wird das Bild zum Link mit dem Dateinamen.
  Assert.AreEqual('skizze.png', TAtlasMarkdown.ToDoc('![](bilder/skizze.png)').Sections[0].Runs[0].Text);
end;

procedure TAtlasMarkdownTests.LinksSkipCode;
var
  mLinks: TArray<TAtlasMarkdownLink>;
begin
  mLinks := TAtlasMarkdown.Links(Lines(TArray<string>.Create('[a](https://h.de/1) ![b](c.png)', '',
    '```', '[x](https://nicht.de)', '```', '', '`[y](https://auch-nicht.de)`', '', '| [t](https://t.de) |', '|---|',
    '', '![d](d.png)')));
  Assert.AreEqual(Integer(4), Integer(Length(mLinks)));
  Assert.AreEqual('https://h.de/1', mLinks[0].Url);
  Assert.AreEqual('c.png', mLinks[1].Url);
  Assert.AreEqual('b', mLinks[1].Text);
  Assert.AreEqual('https://t.de', mLinks[2].Url);
  Assert.AreEqual('d.png', mLinks[3].Url);
end;

procedure TAtlasMarkdownTests.NumberedTasksAndLines;
var
  mBlocks: TArray<TAtlasMarkdownBlock>;
begin
  mBlocks := TAtlasMarkdown.Blocks(Lines(TArray<string>.Create('Vorher', '', '1. [ ] eins', '   weiter',
    '2) [X] zwei', '- [x]')));
  Assert.AreEqual(Integer(4), Integer(Length(mBlocks)));
  Assert.AreEqual<TAtlasMarkdownTask>(TAtlasMarkdownTask.Open, mBlocks[1].Task);
  Assert.AreEqual('☐', mBlocks[1].Marker);
  Assert.AreEqual('1.', mBlocks[1].ListMarker);
  Assert.AreEqual('eins'#10'weiter', mBlocks[1].Text);
  Assert.AreEqual(Integer(2), mBlocks[1].Line);
  Assert.AreEqual(Integer(3), mBlocks[1].LastLine);
  Assert.AreEqual<TAtlasMarkdownTask>(TAtlasMarkdownTask.Done, mBlocks[2].Task, 'großes X');
  Assert.AreEqual('2.', mBlocks[2].ListMarker);
  Assert.AreEqual<TAtlasMarkdownTask>(TAtlasMarkdownTask.Done, mBlocks[3].Task, 'ohne Text');
  Assert.AreEqual('', mBlocks[3].Text);
  Assert.AreEqual(Integer(-1), mBlocks[0].Line, 'nur Listenpunkte tragen die Zeile');
end;

procedure TAtlasMarkdownTests.TaskModesBoxesPlainClickable;
const
  cText = '- [ ] a'#10'- b'#10'1. [x] c';
var
  mRuns: TAtlasDocRuns;
  mIndex: Integer;
begin
  mRuns := TAtlasMarkdown.ToDoc(cText).Sections[0].Runs;
  Assert.AreEqual('☐', mRuns[0].Text);
  Assert.AreEqual('', mRuns[0].Target, 'Kästchen ohne Ziel');
  // Plain (Checklisten aus): Listenmarke und das Kästchen als Text.
  mRuns := TAtlasMarkdown.ToDoc(cText, TAtlasMarkdownTasks.Plain).Sections[0].Runs;
  Assert.AreEqual<TAtlasDocRunKind>(TAtlasDocRunKind.Bullet, mRuns[0].Kind);
  Assert.AreEqual('•', mRuns[0].Text);
  Assert.AreEqual('[ ] a', mRuns[1].Text);
  Assert.AreEqual('1.', mRuns[4].Text);
  Assert.AreEqual('[x] c', mRuns[5].Text);
  // Clickable: Kästchen mit Ziel, gezählt nur über Aufgaben.
  mRuns := TAtlasMarkdown.ToDoc(cText, TAtlasMarkdownTasks.Clickable).Sections[0].Runs;
  Assert.AreEqual(TAtlasMarkdown.TaskTarget(0), mRuns[0].Target);
  Assert.AreEqual('', mRuns[2].Target, 'Punkt ohne Kästchen');
  Assert.AreEqual('☑', mRuns[4].Text);
  Assert.IsTrue(TAtlasMarkdown.TaskIndexOf(mRuns[4].Target, mIndex));
  Assert.AreEqual(Integer(1), mIndex);
  // Über Bilder hinweg weiter gezählt.
  Assert.AreEqual(TAtlasMarkdown.TaskTarget(1), TAtlasMarkdown.Segments('- [ ] a'#10#10'![](b.png)'#10#10 +
    '- [ ] c', TAtlasMarkdownTasks.Clickable)[2].Doc.Sections[0].Runs[0].Target);
end;

procedure TAtlasMarkdownTests.InternalAddressesStayText;
var
  mTarget, mText: string;
  mRuns: TAtlasDocRuns;
  mSegments: TArray<TAtlasMarkdownSegment>;
begin
  for mTarget in TArray<string>.Create(TAtlasMarkdown.TaskTarget(0),
    TAtlasChecklistTestChips.TargetOf(0, 'Lauf.Tests.TLauf.Grenze'), TAtlasIssueTextLinks.cPrefix + '#42',
    TAtlasMarkdown.TaskTarget(0).ToUpper) do
  begin
    for mText in TArray<string>.Create('[Log](' + mTarget + ')', '![Log](' + mTarget + ')',
      '<a href="' + mTarget + '">Log</a>', '<img alt="Log" src="' + mTarget + '">') do
    begin
      mRuns := TAtlasMarkdown.InlineRuns('Siehe ' + mText + ' dort.');
      Assert.AreEqual(Integer(1), Integer(Length(mRuns)), mText);
      Assert.AreEqual<TAtlasDocRunKind>(TAtlasDocRunKind.Text, mRuns[0].Kind, mText);
      Assert.AreEqual('Siehe Log dort.', mRuns[0].Text, mText);
    end;
  end;
  mRuns := TAtlasMarkdown.InlineRuns('[](atlas-task:0)');
  Assert.AreEqual('atlas-task:0', mRuns[0].Text, 'ohne Text steht die Adresse da');
  Assert.AreEqual<TAtlasDocRunKind>(TAtlasDocRunKind.Text, mRuns[0].Kind);
  mRuns := TAtlasMarkdown.InlineRuns('[Plan](atlas-plan.md)');
  Assert.AreEqual<TAtlasDocRunKind>(TAtlasDocRunKind.Link, mRuns[0].Kind, 'eine Datei ist keine interne Adresse');
  // Das eigene Ziel steht am Kästchen, nicht am Text dahinter.
  mSegments := TAtlasMarkdown.Segments('- [ ] [Log](atlas-task:0)', TAtlasMarkdownTasks.Clickable);
  mRuns := mSegments[0].Doc.Sections[0].Runs;
  Assert.AreEqual(TAtlasMarkdown.TaskTarget(0), mRuns[0].Target);
  Assert.AreEqual<TAtlasDocRunKind>(TAtlasDocRunKind.Text, mRuns[1].Kind);
end;

procedure TAtlasMarkdownTests.TabsIndentCode;
var
  mBlocks: TArray<TAtlasMarkdownBlock>;
begin
  mBlocks := TAtlasMarkdown.Blocks(Lines(TArray<string>.Create(#9'begin', #9'  Lauf;', '  '#9'end;', #9#9'tief')));
  Assert.AreEqual(1, Integer(Length(mBlocks)));
  Assert.AreEqual('begin'#10'  Lauf;'#10'end;'#10#9'tief', mBlocks[0].Text);
end;

procedure TAtlasMarkdownTests.HeadingKeepsItsOwnHash;
begin
  Assert.AreEqual('Umstieg auf C#', TAtlasMarkdown.Blocks('# Umstieg auf C#')[0].Text);
  Assert.AreEqual('C#', TAtlasMarkdown.Blocks('## C# ##')[0].Text);
  Assert.AreEqual('', TAtlasMarkdown.Blocks('# ##')[0].Text);
end;

procedure TAtlasMarkdownTests.AddressesKeepTheirParentheses;
var
  mRuns: TAtlasDocRuns;
  mBlocks: TArray<TAtlasMarkdownBlock>;
begin
  mRuns := TAtlasMarkdown.InlineRuns('[Wiki](https://de.wikipedia.org/wiki/Delphi_(IDE)) dort');
  Assert.AreEqual(2, Integer(Length(mRuns)));
  Assert.AreEqual('https://de.wikipedia.org/wiki/Delphi_(IDE)', mRuns[0].Target);
  Assert.AreEqual(' dort', mRuns[1].Text);
  mBlocks := TAtlasMarkdown.Blocks('![Bild](bild_(1).png)');
  Assert.AreEqual<TAtlasMarkdownBlockKind>(TAtlasMarkdownBlockKind.Image, mBlocks[0].Kind);
  Assert.AreEqual('bild_(1).png', mBlocks[0].Info);
  // Nicht ausgeglichen: wie bisher bis zur ersten schließenden Klammer.
  Assert.AreEqual('a(b', TAtlasMarkdown.InlineRuns('[x](a(b)')[0].Target);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasMarkdownTests);

end.
