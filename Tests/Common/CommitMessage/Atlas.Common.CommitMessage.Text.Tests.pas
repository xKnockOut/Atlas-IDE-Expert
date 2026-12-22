unit Atlas.Common.CommitMessage.Text.Tests;

// Tests des Vorschlags einer Commit-Nachricht (#2587): Titel in der ersten Zeile oder leer, je Unit neu, geändert
// und entfernt, Mitglieder gezählt, lange Listen gezählt, Formular, ganze Unit, eigene Zeilen für neue
// Einstellungen, neue Tests und Changelog-Fragmente, nur Kommentar ohne Zeile, englische Wörter.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Localization.Texts,
  Atlas.Common.CommitMessage.Symbols;

type
  [TestFixture]
  TCommitMessageTests = class
  private
    FLanguage: TTextLanguage;
    function UnitFile(const AOldBody, ANewBody: string): TCommitFile;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure TitleAndUnitLine;
    [Test]
    procedure WithoutTitleFirstLineIsEmpty;
    [Test]
    procedure MembersAreCounted;
    [Test]
    procedure LongListIsCounted;
    [Test]
    procedure FormLine;
    [Test]
    procedure WholeUnitLine;
    [Test]
    procedure NewSettingsLine;
    [Test]
    procedure NewTestsLine;
    [Test]
    procedure ChangelogLine;
    [Test]
    procedure CommentOnlyGivesNoLine;
    [Test]
    procedure EnglishWords;
    [Test]
    procedure ConcernsOnlyKnownFiles;
    /// <summary>Gelöschte Dateien stehen als entfernt da; ein gelöschtes Changelog-Fragment gar nicht.</summary>
    [Test]
    procedure RemovedFiles;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.CommitMessage.Text;

const
  cHead =
    'unit Kasse.Drucken;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TBelegDrucker = class'#10 +
    '  public'#10;
  cBody =
    '    procedure Drucke;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'procedure TBelegDrucker.Drucke;'#10 +
    'begin'#10 +
    '  Writeln(1);'#10 +
    'end;'#10;
  cErneut =
    '    procedure Erneut;'#10 +
    '    procedure Drucke;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'procedure TBelegDrucker.Erneut;'#10 +
    'begin'#10 +
    'end;'#10 +
    'procedure TBelegDrucker.Drucke;'#10 +
    'begin'#10 +
    '  Writeln(2);'#10 +
    'end;'#10;
  cTestsOld =
    'unit Kasse.Tests.Drucken;'#10 +
    'interface'#10 +
    'type'#10 +
    '  [TestFixture]'#10 +
    '  TDruckenTests = class'#10 +
    '  public'#10 +
    '    [Test]'#10 +
    '    procedure Eins;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'procedure TDruckenTests.Eins;'#10 +
    'begin'#10 +
    'end;'#10 +
    'end.'#10;

{ TCommitMessageTests }

procedure TCommitMessageTests.Setup;
begin
  FLanguage := TAtlasLocale.Language;
  TAtlasLocale.Use(TTextLanguage.German);
end;

procedure TCommitMessageTests.TearDown;
begin
  TAtlasLocale.Use(FLanguage);
end;

function TCommitMessageTests.UnitFile(const AOldBody, ANewBody: string): TCommitFile;
begin
  Result := TCommitFile.Changed('C:\Kasse\Kasse.Drucken.pas', cHead + AOldBody + 'end.'#10,
    cHead + ANewBody + 'end.'#10);
end;

procedure TCommitMessageTests.TitleAndUnitLine;
begin
  Assert.AreEqual('Kasse: Belege erneut drucken (#412)'#10#10 +
    '- Kasse.Drucken: neu TBelegDrucker.Erneut, geändert TBelegDrucker.Drucke', // german-ok: erwarteter Text
    TCommitMessage.Build('Kasse: Belege erneut drucken (#412)', [UnitFile(cBody, cErneut)]));
end;

procedure TCommitMessageTests.WithoutTitleFirstLineIsEmpty;
begin
  Assert.AreEqual(#10#10'- Kasse.Drucken: neu TBelegDrucker.Erneut, geändert TBelegDrucker.Drucke', // german-ok: erwarteter Text
    TCommitMessage.Build('', [UnitFile(cBody, cErneut)]));
end;

procedure TCommitMessageTests.MembersAreCounted;
begin
  Assert.AreEqual(#10#10'- Kasse.Drucken: neu 2 Felder/Konstanten', // german-ok: erwarteter Text
    TCommitMessage.Build('', [UnitFile(cBody, '    FA: Integer;'#10'    FB: Integer;'#10 + cBody)]));
end;

procedure TCommitMessageTests.LongListIsCounted;
var
  mNames, mBodies: string;
  mIndex: Integer;
begin
  mNames := '';
  mBodies := '';
  for mIndex := 1 to TCommitMessage.cMaxNames + 1 do
  begin
    mNames := mNames + Format('    procedure P%d;'#10, [mIndex]);
    mBodies := mBodies + Format('procedure TBelegDrucker.P%d;'#10'begin'#10'end;'#10, [mIndex]);
  end;
  Assert.AreEqual(Format(#10#10'- Kasse.Drucken: neu %d Symbole', [TCommitMessage.cMaxNames + 1]),
    TCommitMessage.Build('', [UnitFile(cBody, mNames + cBody + mBodies)]));
end;

procedure TCommitMessageTests.FormLine;
begin
  Assert.AreEqual(#10#10'- Kasse.Main (Formular): geändert TMainForm', // german-ok: erwarteter Text
    TCommitMessage.Build('', [TCommitFile.Changed('C:\Kasse\Kasse.Main.dfm', 'object MainForm: TMainForm'#10'end'#10,
    'object MainForm: TMainForm'#10'  Tag = 1'#10'end'#10)]));
end;

procedure TCommitMessageTests.WholeUnitLine;
begin
  Assert.AreEqual(#10#10'- Kasse.Drucken: geändert', // german-ok: erwarteter Text
    TCommitMessage.Build('', [UnitFile(cBody, StringReplace(cBody, 'implementation'#10,
    'implementation'#10'uses'#10'  SysUtils;'#10, []))]));
end;

procedure TCommitMessageTests.NewSettingsLine;
const
  cOld = '{ "properties": { "A": { "x-key": "kasse.a" } } }';
  cNew = '{ "properties": { "A": { "x-key": "kasse.a" }, "B": { "x-key" : "kasse.druck.kopien" } } }';
begin
  Assert.AreEqual(#10#10'- Einstellungen: neu kasse.druck.kopien',
    TCommitMessage.Build('', [TCommitFile.Changed('C:\Kasse\schemas\kasse.schema.json', cOld, cNew)]));
end;

procedure TCommitMessageTests.NewTestsLine;
var
  mNew: string;
begin
  mNew := StringReplace(cTestsOld, '    procedure Eins;'#10,
    '    procedure Eins;'#10'    [Test]'#10'    procedure Zwei;'#10'    [Test]'#10'    procedure Drei;'#10, []);
  mNew := StringReplace(mNew, 'end.',
    'procedure TDruckenTests.Zwei;'#10'begin'#10'end;'#10'procedure TDruckenTests.Drei;'#10'begin'#10'end;'#10'end.',
    []);
  Assert.AreEqual(#10#10'- Kasse.Tests.Drucken: neu TDruckenTests.Zwei, TDruckenTests.Drei'#10 +
    '- Tests: neu Kasse.Tests.Drucken (2 Tests)',
    TCommitMessage.Build('', [TCommitFile.Changed('C:\Kasse\Kasse.Tests.Drucken.pas', cTestsOld, mNew)]));
end;

procedure TCommitMessageTests.ChangelogLine;
begin
  Assert.AreEqual(#10#10'- Changelog: 412-belege.md',
    TCommitMessage.Build('', [TCommitFile.Added('C:\Kasse\changelog.d\412-belege.md', '### Neu'#10)]));
end;

procedure TCommitMessageTests.CommentOnlyGivesNoLine;
begin
  Assert.AreEqual('Titel', TCommitMessage.Build('Titel',
    [UnitFile(cBody, StringReplace(cBody, 'Writeln(1);', 'Writeln(1); // Kopie', []))]));
end;

procedure TCommitMessageTests.EnglishWords;
begin
  TAtlasLocale.Use(TTextLanguage.English);
  Assert.AreEqual(#10#10'- Kasse.Drucken: new TBelegDrucker.Erneut, changed TBelegDrucker.Drucke',
    TCommitMessage.Build('', [UnitFile(cBody, cErneut)]));
end;

procedure TCommitMessageTests.ConcernsOnlyKnownFiles;
begin
  Assert.IsTrue(TCommitMessage.Concerns('C:\Kasse\Kasse.Drucken.PAS'));
  Assert.IsTrue(TCommitMessage.Concerns('C:\Kasse\Kasse.Main.dfm'));
  Assert.IsTrue(TCommitMessage.Concerns('C:\Kasse\Kasse.Defs.inc'));
  Assert.IsTrue(TCommitMessage.Concerns('/kasse/schemas/kasse.schema.json'));
  Assert.IsTrue(TCommitMessage.Concerns('C:\Kasse\changelog.d\412-belege.md'));
  Assert.IsFalse(TCommitMessage.Concerns('C:\Kasse\README.md'));
  Assert.IsFalse(TCommitMessage.Concerns('C:\Kasse\Kasse.res'));
  Assert.IsFalse(TCommitMessage.Concerns('C:\Kasse\atlas.json'));
end;

procedure TCommitMessageTests.RemovedFiles;
begin
  Assert.AreEqual('T'#10#10'- Defs.inc: entfernt'#10'- Kasse.Drucken: entfernt TBelegDrucker',
    TCommitMessage.Build('T', [TCommitFile.Removed('C:\Kasse\Kasse.Drucken.pas',
    'unit Kasse.Drucken;'#10'interface'#10'type'#10'  TBelegDrucker = class'#10'  end;'#10'implementation'#10'end.'#10),
    TCommitFile.Removed('C:\Kasse\Defs.inc', '{$DEFINE X}'),
    TCommitFile.Removed('C:\Kasse\changelog.d\412-belege.md', '### Neu')]));
end;

initialization
  TDUnitX.RegisterTestFixture(TCommitMessageTests);

end.
