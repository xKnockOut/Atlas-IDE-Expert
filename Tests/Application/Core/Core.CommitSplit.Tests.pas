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
    /// <summary>Gruppen zu AFiles (Blöcke über TBreakingChangeBlocks.Split).</summary>
    function Propose(const AFiles: TArray<TBreakingChangeFile>): TArray<TCommitSplitGroup>;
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
    /// <summary>Eine Änderung nur am Leerraum ist eine eigene Gruppe Formatierung am Ende.</summary>
    [Test]
    procedure WhitespaceOnlyIsFormatting;
    /// <summary>Die Änderung der Testunit gehört zur Gruppe der geprüften Unit.</summary>
    [Test]
    procedure TestUnitJoinsTestedUnit;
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
    /// <summary>Ohne Änderungen gibt es keine Gruppe.</summary>
    [Test]
    procedure NoChangesNoGroups;
    /// <summary>Der Text nennt je Commit Titel, Grund, Blöcke relativ zum Wurzelordner und die Nachricht.</summary>
    [Test]
    procedure TextListsCommitsWithBlocksAndMessage;
    /// <summary>Ohne Gruppen sagt der Text, dass es keine Änderungen gibt.</summary>
    [Test]
    procedure TextWithoutGroups;
  end;

implementation

uses
  System.SysUtils;

/// <summary>Geänderte Datei APath; die Zeilen der Stände sind durch | getrennt, '' = Datei fehlt dort.</summary>
function Changed(const APath, AOld, ANew: string): TBreakingChangeFile;
begin
  Result := Default(TBreakingChangeFile);
  Result.Path := APath;
  if AOld <> '' then
  begin
    Result.OldLines := AOld.Split(['|']);
  end;
  if ANew <> '' then
  begin
    Result.NewLines := ANew.Split(['|']);
  end;
end;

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
  Result := TCommitSplit.Propose(AFiles, TBreakingChangeBlocks.Split(AFiles));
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

procedure TCommitSplitTests.NoChangesNoGroups;
begin
  Assert.AreEqual(0, Integer(Length(Propose([Changed('A.pas', 'unit A;|end.', 'unit A;|end.')]))));
end;

procedure TCommitSplitTests.TextListsCommitsWithBlocksAndMessage;
var
  mFiles: TArray<TBreakingChangeFile>;
  mBlocks: TArray<TBreakingChangeBlock>;
  mText: string;
begin
  mFiles := [RenamedConstant, RenamedUseAndFix];
  mBlocks := TBreakingChangeBlocks.Split(mFiles);
  mText := TCommitSplit.Text(TCommitSplit.Propose(mFiles, mBlocks), mFiles, mBlocks, 'src');
  // german-ok: erwarteter Text auf Deutsch
  Assert.StartsWith('Vorgeschlagene Commits: 2, übernommen wird nichts.'#10#10, mText);
  Assert.Contains(mText, 'Commit 1 von 2: Umbenennung cTimeout → cTimeoutMs'#10); // german-ok: erwarteter Text
  Assert.Contains(mText, 'Grund: dieselbe Ersetzung in 2 Blöcken'#10); // german-ok: erwarteter Text
  Assert.Contains(mText, 'Blöcke: Kasse.Konst.pas:4, Kasse.Drucken.pas:4'#10); // german-ok: erwarteter Text
  Assert.Contains(mText, 'Commit 2 von 2: '); // german-ok: erwarteter Text
  Assert.Contains(mText, 'Blöcke: Kasse.Drucken.pas:9'#10); // german-ok: erwarteter Text
  Assert.Contains(mText, #10'- Kasse.Konst: ');
end;

procedure TCommitSplitTests.TextWithoutGroups;
begin
  Assert.AreEqual('Keine Änderungen.', TCommitSplit.Text(nil, nil, nil, '')); // german-ok: erwarteter Text
end;

initialization
  TDUnitX.RegisterTestFixture(TCommitSplitTests);

end.
