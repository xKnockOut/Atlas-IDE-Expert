/// <summary>Tests von Core.CommitSplit.</summary>
unit Core.CommitSplit.Tests;

// Tests des Vorschlags, lokale Änderungen in Commits aufzuteilen (#2589): Umbenennung über mehrere Dateien als eine
// Gruppe, reine Leerraumänderung als Formatierung, Test zur geänderten Unit in derselben Gruppe, ein Block in zwei
// Symbolen koppelt beide, Changelog-Fragment zur einzigen Änderungsgruppe oder als eigene Gruppe, und je Gruppe eine
// Nachricht im Aufbau von suggest_commit_message, berechnet auf dem Stand nach den Gruppen davor.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Localization.Texts,
  Core.BreakingChange.Blocks,
  Core.CommitSplit;

type
  [TestFixture]
  TCommitSplitTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FSaved: TTextLanguage;
    /// <summary>Gruppen zu AFiles (nichts davon gestagt).</summary>
    function Propose(const AFiles: TArray<TBreakingChangeFile>): TArray<TCommitSplitGroup>;
    /// <summary>Prüft, dass dieselbe Änderung von AOld nach ANew in zwei Units keine Umbenennung ist.</summary>
    procedure CheckNoRename(const AOld, ANew: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Dieselbe Umbenennung in zwei Units ist eine Gruppe vor der übrigen Änderung.</summary>
    [Test]
    procedure RenameAcrossFilesIsOneGroup;
    /// <summary>Eine einzelne Ersetzung eines Namens ist keine Umbenennung, sondern eine Änderung.</summary>
    [Test]
    procedure SingleReplacementIsNoRename;
    /// <summary>Eine geänderte Zahl ist keine Umbenennung.</summary>
    [Test]
    procedure ChangedNumberIsNoRename;
    /// <summary>Zwei verschiedene Ersetzungen in einer Zeile sind keine Umbenennung.</summary>
    [Test]
    procedure TwoReplacementsInOneLineAreNoRename;
    /// <summary>Die Begründung zählt nur Blöcke, die zusammen übersetzen müssen.</summary>
    [Test]
    procedure ReasonFitsSingleBlock;
    /// <summary>Beigelegte Doku zählt nicht zu den gekoppelten Blöcken.</summary>
    [Test]
    procedure ReasonLeavesDocsOut;
    /// <summary>Nur Doku: Die Begründung nennt keine anderen Gruppen.</summary>
    [Test]
    procedure ReasonOfDocsAlone;
    /// <summary>Einzelne Datei und einzelner formatierter Block stehen im Singular.</summary>
    [Test]
    procedure ReasonOfOneFileOrFormattedBlock;
    /// <summary>Eine Änderung nur am Leerraum ist eine eigene Gruppe Formatierung am Ende.</summary>
    [Test]
    procedure WhitespaceOnlyIsFormatting;
    /// <summary>Die Änderung der Testunit gehört zur Gruppe der geprüften Unit.</summary>
    [Test]
    procedure TestUnitJoinsTestedUnit;
    /// <summary>Bei vielen Units findet jede Testunit ihre geprüfte, auch wenn sie davor steht, und das in kurzer Zeit.
    /// </summary>
    [Test]
    procedure ManyTestUnitsJoinTheirUnits;
    /// <summary>Eine Datei ohne Namen vor dem Punkt (.gitignore) zieht keine fremden Units an.</summary>
    [Test]
    procedure DotFileStaysAlone;
    /// <summary>Ein Block, der zwei Routinen deklariert, koppelt beide Implementierungen in eine Gruppe.</summary>
    [Test]
    procedure BlockInTwoSymbolsCouplesBoth;
    /// <summary>Das Changelog-Fragment gehört zur einzigen Änderungsgruppe.</summary>
    [Test]
    procedure ChangelogJoinsOnlyChangeGroup;
    /// <summary>Bei mehreren Änderungsgruppen sind Changelog und Doku eine eigene Gruppe.</summary>
    [Test]
    procedure ChangelogIsOwnGroupBesideSeveralChanges;
    /// <summary>Jede Gruppe hat eine Nachricht mit Titel und den Symbolen ihrer Blöcke.</summary>
    [Test]
    procedure MessageListsSymbolsOfGroup;
    /// <summary>Die Nachricht einer späteren Gruppe sieht die Umbenennung davor schon als gegeben.</summary>
    [Test]
    procedure MessageBuildsOnEarlierGroups;
    /// <summary>Eine gelöschte Unit ist ein Block, gehört zu ihrer Verwendung und steht in der Nachricht.</summary>
    [Test]
    procedure RemovedUnitIsPartOfItsChange;
    /// <summary>Dateien ohne Zeilen (Bilder, nur verschoben) gehören zur einzigen Änderung, sonst zusammen in eine
    /// eigene Gruppe.</summary>
    [Test]
    procedure WholeFilesJoinOnlyChangeOrShareGroup;
    /// <summary>Schon Gestagtes ist die erste Gruppe und wird nicht weiter zerlegt.</summary>
    [Test]
    procedure StagedFilesAreFirstGroup;
    /// <summary>Eine umbenannte Unit steht in der Nachricht mit altem und neuem Namen.</summary>
    [Test]
    procedure MovedUnitIsNamedInMessage;
    /// <summary>Nur Zeilenenden geändert: trotzdem ein Block, sonst bliebe die Datei übrig.</summary>
    [Test]
    procedure OnlyLineEndsIsFormatting;
    /// <summary>Eigene Aufteilung: Titel und Blöcke bleiben, Nachricht und Abhängigkeiten rechnet Atlas.</summary>
    [Test]
    procedure ArrangeKeepsGroupsOfUser;
    /// <summary>Die feste Gruppe „Schon ausgewählt“ bleibt in einer eigenen Aufteilung vorn, ihre Blöcke auch.
    /// </summary>
    [Test]
    procedure ArrangeKeepsStagedGroup;
    /// <summary>Eine Aufteilung muss jeden Block höchstens einmal und nur vorhandene nennen.</summary>
    [Test]
    procedure ArrangeRejectsUnknownAndDoubleBlocks;
    /// <summary>Ohne Änderungen gibt es keine Gruppe.</summary>
    [Test]
    procedure NoChangesNoGroups;
    /// <summary>Der Text nennt je Commit Titel, Grund, Blöcke relativ zum Wurzelordner und die Nachricht.</summary>
    [Test]
    procedure TextListsCommitsWithBlocksAndMessage;
    /// <summary>Der Text warnt vor einem Bezeichner, den erst ein späterer Commit einführt.</summary>
    [Test]
    procedure TextNamesNeededGroup;
    /// <summary>Ohne Gruppen sagt der Text, dass es keine Änderungen gibt.</summary>
    [Test]
    procedure TextWithoutGroups;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Tests.ChangedFile;

/// <summary>Unit A mit der Konstante cTimeout und einer Verwendung, umbenannt in cTimeoutMs.</summary>
function RenamedConstant: TBreakingChangeFile;
begin
  Result := Changed('Src\Kasse.Konst.pas',
    'unit Kasse.Konst;|interface|const|  cTimeout = 5;|implementation|end.',
    'unit Kasse.Konst;|interface|const|  cTimeoutMs = 5;|implementation|end.');
end;

/// <summary>Unit B: Verwendung umbenannt (Zeile 3) und eine Fehlerbehebung weiter unten (Zeile 8).</summary>
function RenamedUseAndFix: TBreakingChangeFile;
begin
  Result := Changed('Src\Kasse.Drucken.pas',
    'unit Kasse.Drucken;|interface|implementation|procedure Warte; begin Sleep(cTimeout); end;|x|x|x|' +
    'procedure Vorschau;|begin Zeige(1); end;|end.',
    'unit Kasse.Drucken;|interface|implementation|procedure Warte; begin Sleep(cTimeoutMs); end;|x|x|x|' +
    'procedure Vorschau;|begin Zeige(2); end;|end.');
end;

{ TCommitSplitTests }

procedure TCommitSplitTests.Setup;
begin
  FSaved := TAtlasLocale.Language;
  TAtlasLocale.Use(TTextLanguage.German);
end;

procedure TCommitSplitTests.TearDown;
begin
  TAtlasLocale.Use(FSaved);
end;

function TCommitSplitTests.Propose(const AFiles: TArray<TBreakingChangeFile>): TArray<TCommitSplitGroup>;
begin
  Result := TCommitSplit.Propose(TCommitSplitInput.Create(AFiles, 0));
end;

procedure TCommitSplitTests.RenameAcrossFilesIsOneGroup;
var
  mGroups: TArray<TCommitSplitGroup>;
begin
  mGroups := Propose([RenamedConstant, RenamedUseAndFix]);
  Assert.AreEqual(2, Integer(Length(mGroups)));
  Assert.IsTrue(mGroups[0].Kind = TCommitSplitKind.Rename);
  Assert.AreEqual(2, Integer(Length(mGroups[0].Blocks)));
  Assert.Contains(mGroups[0].Title, 'cTimeout → cTimeoutMs');
  Assert.Contains(mGroups[0].Reason, '2');
  Assert.IsTrue(mGroups[1].Kind = TCommitSplitKind.Change);
  Assert.AreEqual(1, Integer(Length(mGroups[1].Blocks)));
end;

procedure TCommitSplitTests.SingleReplacementIsNoRename;
var
  mGroups: TArray<TCommitSplitGroup>;
begin
  mGroups := Propose([RenamedConstant]);
  Assert.AreEqual(1, Integer(Length(mGroups)));
  Assert.IsTrue(mGroups[0].Kind = TCommitSplitKind.Change);
end;

procedure TCommitSplitTests.CheckNoRename(const AOld, ANew: string);
var
  mGroup: TCommitSplitGroup;
begin
  for mGroup in Propose([Changed('A.pas', 'unit A;|' + AOld + '|end.', 'unit A;|' + ANew + '|end.'),
    Changed('B.pas', 'unit B;|' + AOld + '|end.', 'unit B;|' + ANew + '|end.')]) do
  begin
    Assert.IsTrue(mGroup.Kind = TCommitSplitKind.Change, mGroup.Title);
  end;
end;

procedure TCommitSplitTests.ChangedNumberIsNoRename;
begin
  CheckNoRename('a := 5;', 'a := 7;');
end;

procedure TCommitSplitTests.TwoReplacementsInOneLineAreNoRename;
begin
  CheckNoRename('Foo(Bar);', 'Fox(Baz);');
end;

procedure TCommitSplitTests.ReasonFitsSingleBlock;
begin
  Assert.AreEqual('eine zusammenhängende Änderung', // german-ok: erwarteter Text
    Propose([RenamedConstant])[0].Reason);
end;

procedure TCommitSplitTests.ReasonLeavesDocsOut;
begin
  Assert.AreEqual('eine zusammenhängende Änderung, dazu Doku und Changelog', // german-ok: erwarteter Text
    Propose([RenamedConstant, Changed('docs\Kasse.md', 'Alt', 'Neu')])[0].Reason);
end;

procedure TCommitSplitTests.ReasonOfDocsAlone;
begin
  Assert.AreEqual('nur Doku und Changelog-Fragmente', // german-ok: erwarteter Text
    Propose([Changed('docs\Kasse.md', 'Alt', 'Neu')])[0].Reason);
end;

procedure TCommitSplitTests.ReasonOfOneFileOrFormattedBlock;
begin
  Assert.StartsWith('eine Datei ohne Text', Propose([Changed('Logo.png', '', '')])[0].Reason);
  Assert.AreEqual('nur Leerraum in einem Block', // german-ok: erwarteter Text
    Propose([Changed('A.pas', 'unit A;|a:=1;|end.', 'unit A;|a := 1;|end.')])[0].Reason);
end;

procedure TCommitSplitTests.WhitespaceOnlyIsFormatting;
var
  mGroups: TArray<TCommitSplitGroup>;
begin
  mGroups := Propose([Changed('A.pas', 'unit A;|begin|a:=1;|x|x|x|b := 2;|end.',
    'unit A;|begin|  a := 1;|x|x|x|b := 3;|end.')]);
  Assert.AreEqual(2, Integer(Length(mGroups)));
  Assert.IsTrue(mGroups[0].Kind = TCommitSplitKind.Change);
  Assert.IsTrue(mGroups[1].Kind = TCommitSplitKind.Formatting);
  Assert.AreEqual(0, mGroups[1].Blocks[0]);
end;

procedure TCommitSplitTests.TestUnitJoinsTestedUnit;
var
  mGroups: TArray<TCommitSplitGroup>;
begin
  mGroups := Propose([Changed('Src\Kasse.Belege.pas', 'unit Kasse.Belege;|begin Zeige(1); end;|end.',
    'unit Kasse.Belege;|begin Zeige(2); end;|end.'),
    Changed('Tests\Kasse.Belege.Tests.pas', 'unit Kasse.Belege.Tests;|end.',
    'unit Kasse.Belege.Tests;|procedure ZeigtZwei; begin Pruefe(2); end;|end.'),
    Changed('Src\Kasse.Andere.pas', 'unit Kasse.Andere;|a := 1;|end.', 'unit Kasse.Andere;|a := 7;|end.')]);
  Assert.AreEqual(2, Integer(Length(mGroups)));
  Assert.AreEqual(2, Integer(Length(mGroups[0].Blocks)));
  Assert.AreEqual(0, mGroups[0].Blocks[0]);
  Assert.AreEqual(1, mGroups[0].Blocks[1]);
  Assert.AreEqual(2, mGroups[1].Blocks[0]);
end;

procedure TCommitSplitTests.ManyTestUnitsJoinTheirUnits;
const
  cUnits = 40;
var
  mFiles: TArray<TBreakingChangeFile>;
  mGroup: TCommitSplitGroup;
  mGroups: TArray<TCommitSplitGroup>;
  mIndex: Integer;
begin
  mFiles := nil;
  SetLength(mFiles, 2 * cUnits);
  for mIndex := 0 to cUnits - 1 do
  begin
    mFiles[mIndex] := Changed(Format('Tests\U%d.Tests.pas', [mIndex]),
      Format('unit U%0:d.Tests;|Pruefe%0:d(1);', [mIndex]), Format('unit U%0:d.Tests;|Pruefe%0:d(2);', [mIndex]));
    mFiles[cUnits + mIndex] := Changed(Format('Src\U%d.pas', [mIndex]), Format('unit U%0:d;|Zeige%0:d(1);', [mIndex]),
      Format('unit U%0:d;|Zeige%0:d(2);', [mIndex]));
  end;
  mGroups := Propose(mFiles);
  Assert.AreEqual(cUnits, Integer(Length(mGroups)));
  for mGroup in mGroups do
  begin
    Assert.AreEqual(2, Integer(Length(mGroup.Blocks)));
    // Je Datei ein Block; die Testunit liegt genau cUnits Dateien davor.
    Assert.AreEqual(cUnits, Abs(mGroup.Blocks[0] - mGroup.Blocks[1]));
  end;
end;

procedure TCommitSplitTests.DotFileStaysAlone;
begin
  Assert.AreEqual(3, Integer(Length(Propose([Changed('.gitignore', 'a|b', 'a|c'),
    Changed('Src\A.pas', 'unit A;|Zeige(1);', 'unit A;|Zeige(2);'),
    Changed('Src\B.pas', 'unit B;|Melde(1);', 'unit B;|Melde(2);')]))));
end;

procedure TCommitSplitTests.BlockInTwoSymbolsCouplesBoth;
var
  mGroups: TArray<TCommitSplitGroup>;
begin
  mGroups := Propose([Changed('A.pas',
    'unit A;|interface|procedure Foo;|procedure Bar;|implementation|x|procedure Foo; begin end;|x|x|x|' +
    'procedure Bar; begin end;|end.',
    'unit A;|interface|procedure Foo(X: Integer);|procedure Bar(X: Integer);|implementation|x|' +
    'procedure Foo(X: Integer); begin end;|x|x|x|procedure Bar(X: Integer); begin end;|end.')]);
  Assert.AreEqual(1, Integer(Length(mGroups)));
  Assert.AreEqual(3, Integer(Length(mGroups[0].Blocks)));
end;

procedure TCommitSplitTests.ChangelogJoinsOnlyChangeGroup;
var
  mGroups: TArray<TCommitSplitGroup>;
begin
  mGroups := Propose([Changed('Src\Kasse.Andere.pas', 'unit Kasse.Andere;|a := 1;|end.',
    'unit Kasse.Andere;|a := 7;|end.'), Changed('C:\Kasse\changelog.d\412-belege.md', '', '## Behoben|- Belege')]);
  Assert.AreEqual(1, Integer(Length(mGroups)));
  Assert.AreEqual(2, Integer(Length(mGroups[0].Blocks)));
  Assert.Contains(mGroups[0].Message, '412-belege.md');
end;

procedure TCommitSplitTests.ChangelogIsOwnGroupBesideSeveralChanges;
var
  mGroups: TArray<TCommitSplitGroup>;
begin
  mGroups := Propose([Changed('Src\Kasse.Andere.pas', 'unit Kasse.Andere;|a := 1;|end.',
    'unit Kasse.Andere;|a := 7;|end.'), Changed('Src\Kasse.Dritte.pas', 'unit Kasse.Dritte;|b := 1;|end.',
    'unit Kasse.Dritte;|b := 7;|end.'), Changed('docs\Kasse.md', 'Alt', 'Neu')]);
  Assert.AreEqual(3, Integer(Length(mGroups)));
  Assert.IsTrue(mGroups[2].Kind = TCommitSplitKind.Docs);
  Assert.AreEqual(2, mGroups[2].Blocks[0]);
end;

procedure TCommitSplitTests.MessageListsSymbolsOfGroup;
var
  mGroups: TArray<TCommitSplitGroup>;
begin
  mGroups := Propose([Changed('Src\Kasse.Drucken.pas',
    'unit Kasse.Drucken;|interface|implementation|procedure Vorschau;|begin|  Zeige(1);|end;|end.',
    'unit Kasse.Drucken;|interface|implementation|procedure Vorschau;|begin|  Zeige(2);|end;|end.')]);
  Assert.AreEqual(1, Integer(Length(mGroups)));
  Assert.StartsWith(mGroups[0].Title + #10, mGroups[0].Message);
  Assert.Contains(mGroups[0].Message, 'Kasse.Drucken');
  Assert.Contains(mGroups[0].Message, 'Vorschau');
end;

procedure TCommitSplitTests.MessageBuildsOnEarlierGroups;
var
  mGroups: TArray<TCommitSplitGroup>;
begin
  mGroups := Propose([RenamedConstant, RenamedUseAndFix]);
  Assert.Contains(mGroups[0].Message, 'Kasse.Konst');
  Assert.Contains(mGroups[0].Message, 'Warte');
  // Nach der Umbenennung ändert die Fehlerbehebung nur noch Vorschau.
  Assert.Contains(mGroups[1].Message, 'Vorschau');
  Assert.DoesNotContain(mGroups[1].Message, 'Warte');
end;

procedure TCommitSplitTests.RemovedUnitIsPartOfItsChange;
var
  mGroups: TArray<TCommitSplitGroup>;
begin
  mGroups := Propose([Changed('Alt.pas', 'unit Alt;|interface|type|  TAlt = class end;|implementation|end.', ''),
    Changed('Neu.pas', 'unit Neu;|interface|uses Alt;|var X: TAlt;|implementation|end.',
    'unit Neu;|interface|implementation|end.')]);
  Assert.AreEqual(1, Integer(Length(mGroups)));
  Assert.AreEqual(2, Integer(Length(mGroups[0].Blocks)));
  Assert.Contains(mGroups[0].Message, #10'- Alt: ');
end;

procedure TCommitSplitTests.WholeFilesJoinOnlyChangeOrShareGroup;
var
  mInput: TCommitSplitInput;
  mGroups: TArray<TCommitSplitGroup>;
begin
  mInput := TCommitSplitInput.Create([Changed('A.pas', 'unit A;|interface|const cA = 1;|end.',
    'unit A;|interface|const cA = 2;|end.'), Changed('Logo.png', '', '')], 0);
  Assert.AreEqual(2, Integer(Length(mInput.Blocks)));
  mGroups := TCommitSplit.Propose(mInput);
  Assert.AreEqual(1, Integer(Length(mGroups)));
  Assert.AreEqual(2, Integer(Length(mGroups[0].Blocks)));
  mGroups := Propose([Changed('Logo.png', '', ''), Changed('Alt.ico', '', '')]);
  Assert.AreEqual(1, Integer(Length(mGroups)));
  Assert.IsTrue(mGroups[0].Kind = TCommitSplitKind.Files);
  Assert.AreEqual(2, Integer(Length(mGroups[0].Blocks)));
end;

procedure TCommitSplitTests.StagedFilesAreFirstGroup;
var
  mFiles: TArray<TBreakingChangeFile>;
  mGroups: TArray<TCommitSplitGroup>;
begin
  // Dieselbe Datei: erst HEAD → Index, dann Index → Platte.
  mFiles := [Changed('A.pas', 'unit A;|interface|const cA = 1;|const cB = 1;|end.',
    'unit A;|interface|const cA = 2;|const cB = 1;|end.'),
    Changed('B.pas', 'unit B;|interface|  const cC = 1;|end.', 'unit B;|interface|const cC = 1;|end.'),
    Changed('A.pas', 'unit A;|interface|const cA = 2;|const cB = 1;|end.',
    'unit A;|interface|const cA = 2;|const cB = 2;|end.')];
  mGroups := TCommitSplit.Propose(TCommitSplitInput.Create(mFiles, 2));
  Assert.AreEqual(2, Integer(Length(mGroups)));
  Assert.IsTrue(mGroups[0].Kind = TCommitSplitKind.Staged);
  Assert.AreEqual(2, Integer(Length(mGroups[0].Blocks)));
  Assert.AreEqual('Schon ausgewählt', mGroups[0].Title); // german-ok: erwarteter Text
  Assert.IsTrue(mGroups[1].Kind = TCommitSplitKind.Change);
  Assert.AreEqual(2, mGroups[1].Blocks[0]);
end;

procedure TCommitSplitTests.OnlyLineEndsIsFormatting;
var
  mGroups: TArray<TCommitSplitGroup>;
begin
  mGroups := Propose([Changed('Kasse.pas', 'unit Kasse;|end.', 'unit Kasse;|end.')]);
  Assert.AreEqual(1, Integer(Length(mGroups)));
  Assert.IsTrue(mGroups[0].Kind = TCommitSplitKind.Formatting);
end;

procedure TCommitSplitTests.MovedUnitIsNamedInMessage;
var
  mFile: TBreakingChangeFile;
  mGroups: TArray<TCommitSplitGroup>;
begin
  mFile := Changed('Neu.pas', '', '');
  mFile.OldPath := 'Alt.pas';
  mGroups := Propose([mFile]);
  Assert.AreEqual(1, Integer(Length(mGroups)));
  Assert.Contains(mGroups[0].Message, '- Verschoben: Neu'); // german-ok: erwarteter Text
end;

procedure TCommitSplitTests.ArrangeKeepsGroupsOfUser;
var
  mGroups: TArray<TCommitSplitGroup>;
begin
  SetLength(mGroups, 2);
  mGroups[0].Title := 'Warten';
  mGroups[0].Blocks := [1, 2];
  mGroups[1].Title := 'Name';
  mGroups[1].Blocks := [0];
  mGroups := TCommitSplit.Arrange(TCommitSplitInput.Create([RenamedConstant, RenamedUseAndFix], 0), mGroups);
  Assert.AreEqual(2, Integer(Length(mGroups)));
  Assert.StartsWith('Warten'#10, mGroups[0].Message);
  Assert.Contains(mGroups[0].Message, 'Kasse.Drucken');
  Assert.StartsWith('Name'#10, mGroups[1].Message);
  Assert.AreEqual(1, Integer(Length(mGroups[0].Needs)));
  Assert.AreEqual('cTimeoutMs', mGroups[0].Needs[0].Name);
  Assert.AreEqual(1, mGroups[0].Needs[0].Group);
end;

procedure TCommitSplitTests.ArrangeKeepsStagedGroup;
var
  mInput: TCommitSplitInput;
  mGroups: TArray<TCommitSplitGroup>;
begin
  mInput := TCommitSplitInput.Create([RenamedConstant, RenamedUseAndFix], 1);
  SetLength(mGroups, 1);
  mGroups[0].Title := 'Rest';
  mGroups[0].Blocks := [0, 1, 2];
  mGroups := TCommitSplit.Arrange(mInput, mGroups);
  Assert.AreEqual(2, Integer(Length(mGroups)), 'fehlt sie, kommt sie dazu');
  Assert.IsTrue(mGroups[0].Kind = TCommitSplitKind.Staged);
  Assert.AreEqual(1, Integer(Length(mGroups[0].Blocks)));
  Assert.AreEqual(2, Integer(Length(mGroups[1].Blocks)));
  mGroups[0].Title := 'Vorab';
  mGroups[0].Blocks := nil;
  mGroups := TCommitSplit.Arrange(mInput, mGroups);
  Assert.AreEqual(2, Integer(Length(mGroups)));
  Assert.StartsWith('Vorab'#10, mGroups[0].Message);
  Assert.AreEqual(1, Integer(Length(mGroups[0].Blocks)));
end;

procedure TCommitSplitTests.ArrangeRejectsUnknownAndDoubleBlocks;
var
  mGroups: TArray<TCommitSplitGroup>;
begin
  SetLength(mGroups, 2);
  mGroups[0].Blocks := [0, 7];
  mGroups[1].Blocks := [1, 0, -1];
  mGroups := TCommitSplit.Arrange(TCommitSplitInput.Create([RenamedConstant, RenamedUseAndFix], 0), mGroups);
  Assert.AreEqual(1, Integer(Length(mGroups[0].Blocks)));
  Assert.AreEqual(0, mGroups[0].Blocks[0]);
  Assert.AreEqual(1, Integer(Length(mGroups[1].Blocks)));
  Assert.AreEqual(1, mGroups[1].Blocks[0]);
end;

procedure TCommitSplitTests.NoChangesNoGroups;
begin
  Assert.AreEqual(0, Integer(Length(Propose(nil))));
end;

procedure TCommitSplitTests.TextListsCommitsWithBlocksAndMessage;
var
  mInput: TCommitSplitInput;
  mText: string;
begin
  mInput := TCommitSplitInput.Create([RenamedConstant, RenamedUseAndFix], 0);
  mText := TCommitSplit.Text(TCommitSplit.Propose(mInput), mInput, 'src');
  // german-ok: erwarteter Text auf Deutsch
  Assert.StartsWith('Vorgeschlagene Commits: 2, übernommen wird nichts.'#10#10, mText);
  Assert.Contains(mText, 'Commit 1 von 2: Umbenennung cTimeout → cTimeoutMs'#10); // german-ok: erwarteter Text
  Assert.Contains(mText, 'Grund: dieselbe Ersetzung in 2 Blöcken'#10); // german-ok: erwarteter Text
  Assert.Contains(mText, 'Blöcke: Kasse.Konst.pas:4, Kasse.Drucken.pas:4'#10); // german-ok: erwarteter Text
  Assert.Contains(mText, 'Commit 2 von 2: '); // german-ok: erwarteter Text
  Assert.Contains(mText, 'Blöcke: Kasse.Drucken.pas:9'#10); // german-ok: erwarteter Text
  Assert.Contains(mText, #10'- Kasse.Konst: ');
end;

procedure TCommitSplitTests.TextNamesNeededGroup;
var
  mInput: TCommitSplitInput;
  mGroups: TArray<TCommitSplitGroup>;
  mText: string;
begin
  mInput := TCommitSplitInput.Create([RenamedConstant, RenamedUseAndFix], 0);
  SetLength(mGroups, 2);
  mGroups[0].Blocks := [1, 2];
  mGroups[1].Blocks := [0];
  mText := TCommitSplit.Text(TCommitSplit.Arrange(mInput, mGroups), mInput, 'src');
  // german-ok: erwarteter Text auf Deutsch
  Assert.Contains(mText, 'Achtung: verwendet cTimeoutMs, eingeführt erst in Commit 2'#10);
  mGroups[0].Blocks := [0];
  mGroups[1].Blocks := [1, 2];
  mText := TCommitSplit.Text(TCommitSplit.Arrange(mInput, mGroups), mInput, 'src');
  Assert.Contains(mText, 'Verwendet cTimeoutMs aus Commit 1'#10); // german-ok: erwarteter Text
end;

procedure TCommitSplitTests.TextWithoutGroups;
begin
  Assert.AreEqual('Keine Änderungen.', // german-ok: erwarteter Text
    TCommitSplit.Text(nil, Default(TCommitSplitInput), ''));
end;

initialization
  TDUnitX.RegisterTestFixture(TCommitSplitTests);

end.
