unit Core.CommitMessage.Tests;

// Tests des Vorschlags einer Commit-Nachricht mit echtem git und svn (#2587): geänderte Unit gegenüber dem letzten
// Commit, neue Dateien (nicht übernommen) samt Changelog-Fragment, umbenannte und verschobene Units, Kodierung des
// alten Stands; bei svn dazu Ordner, die svn status nur als Ganzes nennt. Außerhalb einer Arbeitskopie ein Fehler.
// Fehlt git bzw. svn, enden die Tests damit ohne Prüfung. Den Text prüft Atlas.Common.CommitMessage.Text.Tests.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Localization.Texts;

type
  [TestFixture]
  TCoreCommitMessageTests = class
  private
    FFolder: string;
    /// <summary>Ablage der Tests mit svn neben dem Testordner.</summary>
    FRepository: string;
    FLanguage: TTextLanguage;
    function Path(const AName: string): string;
    procedure WriteFile(const AName, AText: string);
    /// <summary>Unit AName mit einer Klasse AClass und deren Methode Drucke.</summary>
    procedure WriteUnit(const AName, AClass: string);
    /// <summary>Vorschlag mit der ersten Zeile „Titel“ zum Testordner, ohne sie und die Leerzeile.</summary>
    function Suggested: string;
    /// <summary>Übernimmt Kasse.Drucken.pas in ein neues git-Repository; False ohne git.</summary>
    function CommitUnit: Boolean;
    /// <summary>git im Testordner; nach CommitUnit.</summary>
    procedure Git(const AArguments: TArray<string>);
    /// <summary>Macht den Testordner zur SVN-Arbeitskopie mit den Units Alt/Eins.pas, Alt/Zwei.pas und Drei.pas;
    /// False ohne svn oder svnadmin.</summary>
    function CommitSvnUnits: Boolean;
    /// <summary>svn im Testordner; nach CommitSvnUnits.</summary>
    procedure Svn(const AArguments: TArray<string>);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ChangedAndNewFilesSinceLastCommit;
    /// <summary>Gelöschte Unit: ihre Typen als entfernt.</summary>
    [Test]
    procedure DeletedUnitIsRemoved;
    [Test]
    procedure OutsideWorkingCopyFails;
    /// <summary>Aufteilen (#2589): die Änderung samt Changelog-Fragment ist ein Commit mit Blöcken und Nachricht.
    /// </summary>
    [Test]
    procedure SplitProposesCommitsOfWorkingCopy;
    /// <summary>Alter Stand in UTF-8 mit BOM und in ANSI: Zeilen mit Umlauten gelten nicht als geändert.</summary>
    [Test]
    procedure EncodingOfOldStandGivesNoChange;
    /// <summary>Umbenannte Unit mit geänderter Methode: alter Name und Änderung statt entfernt und neu.</summary>
    [Test]
    procedure RenamedUnitNamesOldUnit;
    /// <summary>Zum Vorschlag gehören die Dateien, aus denen er entsteht, umbenannte auch mit dem alten Namen.
    /// </summary>
    [Test]
    procedure SuggestNamesFiles;
    /// <summary>Verschobener Ordner: seine Units stehen in einer Zeile.</summary>
    [Test]
    procedure MovedFolderIsOneLine;
    /// <summary>svn status nennt einen nicht versionierten Ordner nur als Ganzes: seine Units sind neu.</summary>
    [Test]
    procedure SvnUnversionedFolderIsAdded;
    /// <summary>svn status nennt einen gelöschten Ordner nur als Ganzes: seine Units sind entfernt.</summary>
    [Test]
    procedure SvnDeletedFolderIsRemoved;
    /// <summary>svn move einer Unit und eines Ordners, in dem sich eine Unit geändert hat.</summary>
    [Test]
    procedure SvnMovedUnitAndFolder;
    /// <summary>svn move eines Ordners, in dem sich nichts geändert hat (#4304).</summary>
    [Test]
    procedure SvnMovedFolderAlone;
    /// <summary>svn copy: die Kopie ist neu, auch wenn sie ihrer Vorlage gleicht.</summary>
    [Test]
    procedure SvnCopiedUnitIsAdded;
    /// <summary>svn delete und svn add derselben Datei: svn kennt keinen Stand davor, die Unit ist neu.</summary>
    [Test]
    procedure SvnReplacedUnitIsAdded;
    /// <summary>Scheitert git show, fehlt die Unit im Vorschlag, statt als neu dazustehen.</summary>
    [Test]
    procedure UnreadableOldStandIsNotNew;
    /// <summary>Vor dem ersten Commit ist alles neu, im Index und daneben.</summary>
    [Test]
    procedure FirstCommitListsNewUnits;
    /// <summary>Viele geänderte Units kommen mit wenigen Aufrufen von git; die Nachricht nennt nur, was sich
    /// geändert hat.</summary>
    [Test]
    procedure ManyUnitsNeedFewCalls;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  Atlas.Tests.VcsTools,
  Atlas.Common.Configuration.Contract,
  Atlas.VersionControl.Repository.Contract,
  Core.CommitMessage,
  Core.VersionControl.TestSupport,
  Core.VersionControlChanges,
  Shell.Composition.Platform,
  Atlas.VersionControl.Repository.TestSupport;

const
  cOld = 'unit Kasse.Drucken;'#10'interface'#10'type'#10'  TBelegDrucker = class'#10'  public'#10 +
    '    procedure Drucke;'#10'  end;'#10'implementation'#10 +
    'procedure TBelegDrucker.Drucke;'#10'begin'#10'  Writeln(1);'#10'end;'#10'end.'#10;

  cGreeting = 'unit Kasse.Gruss;'#10'interface'#10'procedure Gruss;'#10'procedure Zaehle;'#10'implementation'#10 +
    'procedure Gruss;'#10'begin'#10'  Writeln(''Schöne Grüße'');'#10'end;'#10 +
    'procedure Zaehle;'#10'begin'#10'  Writeln(1);'#10'end;'#10'end.'#10;

type
  /// <summary>git, das bei „show“ scheitert.</summary>
  TNoShowRunner = class(TInterfacedObject, IAtlasVcsRunner)
  private
    /// <summary>Echtes git.</summary>
    FInner: IAtlasVcsRunner;
  public
    /// <summary>Reicht alles andere an AInner weiter.</summary>
    constructor Create(const AInner: IAtlasVcsRunner);
    /// <inheritdoc/>
    function Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
      ATimeoutMs: Cardinal): TAtlasVcsRunResult;
  end;

{ TNoShowRunner }

constructor TNoShowRunner.Create(const AInner: IAtlasVcsRunner);
begin
  inherited Create;
  FInner := AInner;
end;

function TNoShowRunner.Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
  ATimeoutMs: Cardinal): TAtlasVcsRunResult;
begin
  Result := FInner.Run(AExecutable, AArguments, AWorkingDir, ATimeoutMs);
  if MatchStr('show', AArguments) or MatchStr('cat-file', AArguments) then
  begin
    Result.ExitCode := 128;
    Result.Output := nil;
  end;
end;

{ TCoreCommitMessageTests }

function TCoreCommitMessageTests.Path(const AName: string): string;
begin
  Result := TPath.Combine(FFolder, StringReplace(AName, '/', PathDelim, [rfReplaceAll]));
end;

procedure TCoreCommitMessageTests.WriteFile(const AName, AText: string);
begin
  ForceDirectories(ExtractFileDir(Path(AName)));
  TFile.WriteAllText(Path(AName), AText);
end;

procedure TCoreCommitMessageTests.WriteUnit(const AName, AClass: string);
begin
  WriteFile(AName, cOld.Replace('Kasse.Drucken', ChangeFileExt(ExtractFileName(Path(AName)), ''))
    .Replace('TBelegDrucker', AClass));
end;

function TCoreCommitMessageTests.Suggested: string;
begin
  Result := TCoreCommitMessage.Suggest(TShellPlatformAdapters.VcsAccess(nil), TServerSettings.Default, FFolder,
    'Titel');
  Assert.StartsWith('Titel'#10#10, Result);
  Result := Result.Substring(Length('Titel'#10#10));
end;

procedure TCoreCommitMessageTests.Git(const AArguments: TArray<string>);
begin
  Exec(TShellPlatformAdapters.CreateVcsRunner(True, nil), TVcsChanges.ToolFor(TAtlasVcsKind.Git, ''), AArguments,
    FFolder);
end;

procedure TCoreCommitMessageTests.Svn(const AArguments: TArray<string>);
begin
  Exec(TShellPlatformAdapters.CreateVcsRunner(True, nil), TVcsChanges.ToolFor(TAtlasVcsKind.Svn, ''), AArguments,
    FFolder);
end;

function TCoreCommitMessageTests.CommitSvnUnits: Boolean;
var
  mSvn: string;
begin
  mSvn := TNeededVcsTools.Svn('Core.CommitMessage.Tests');
  Result := SvnAdminOf(mSvn) <> '';
  if not Result then
  begin
    Exit;
  end;
  CreateSvnWorkingCopy(TShellPlatformAdapters.CreateVcsRunner(True, nil), mSvn, FFolder, FRepository, FFolder);
  WriteUnit('Alt/Eins.pas', 'TEins');
  WriteUnit('Alt/Zwei.pas', 'TZwei');
  WriteUnit('Drei.pas', 'TDrei');
  Svn(['add', '-q', 'Alt', 'Drei.pas']);
  Svn(['commit', '-q', '-m', 'Start', '--non-interactive', '--username', 'atlas']);
end;

procedure TCoreCommitMessageTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-Commit-' + TGUID.NewGuid.ToString.Substring(1, 8));
  ForceDirectories(FFolder);
  FRepository := FFolder + '-svn';
  FLanguage := TAtlasLocale.Language;
  TAtlasLocale.Use(TTextLanguage.German);
end;

procedure TCoreCommitMessageTests.TearDown;
begin
  TAtlasLocale.Use(FLanguage);
  RemoveFolder(FFolder);
  RemoveFolder(FRepository);
  FFolder := '';
  FRepository := '';
end;

function TCoreCommitMessageTests.CommitUnit: Boolean;
var
  mGit: string;
  mRunner: IAtlasVcsRunner;
begin
  mGit := TNeededVcsTools.Git('Core.CommitMessage.Tests');
  Result := mGit <> '';
  if not Result then
  begin
    Exit;
  end;
  WriteFile('Kasse.Drucken.pas', cOld);
  mRunner := TShellPlatformAdapters.CreateVcsRunner(True, nil);
  InitGit(mRunner, mGit, FFolder, 'Atlas Test');
  Exec(mRunner, mGit, ['add', '-A'], FFolder);
  Exec(mRunner, mGit, ['commit', '-q', '-m', 'Start'], FFolder);
end;

procedure TCoreCommitMessageTests.ChangedAndNewFilesSinceLastCommit;
begin
  // Ohne git keine Prüfung. Exit statt Assert.Pass: Der Leckmonitor zählte die Meldung als Leck.
  if not CommitUnit then
  begin
    Exit;
  end;
  WriteFile('Kasse.Drucken.pas', StringReplace(cOld, 'Writeln(1)', 'Writeln(2)', []));
  WriteFile('Kasse.Belege.pas', 'unit Kasse.Belege;'#10'interface'#10'type'#10'  TBelegListe = class'#10 +
    '  end;'#10'implementation'#10'end.'#10);
  WriteFile('changelog.d/412-belege.md', '### Neu'#10);
  Assert.AreEqual('Titel'#10#10'- Kasse.Belege: neu TBelegListe'#10 +
    '- Kasse.Drucken: geändert TBelegDrucker.Drucke'#10'- Changelog: 412-belege.md', // german-ok: erwarteter Text
    TCoreCommitMessage.Suggest(TShellPlatformAdapters.VcsAccess(nil), TServerSettings.Default, FFolder, 'Titel'));
end;

procedure TCoreCommitMessageTests.DeletedUnitIsRemoved;
begin
  // Ohne git keine Prüfung (wie oben).
  if not CommitUnit then
  begin
    Exit;
  end;
  TFile.Delete(Path('Kasse.Drucken.pas'));
  Assert.AreEqual('Titel'#10#10'- Kasse.Drucken: entfernt TBelegDrucker', // german-ok: erwarteter Text
    TCoreCommitMessage.Suggest(TShellPlatformAdapters.VcsAccess(nil), TServerSettings.Default, FFolder, 'Titel'));
end;

procedure TCoreCommitMessageTests.OutsideWorkingCopyFails;
begin
  Assert.WillRaise(
    procedure
    begin
      TCoreCommitMessage.Suggest(TShellPlatformAdapters.VcsAccess(nil), TServerSettings.Default, FFolder, '');
    end, EVcsChanges);
end;

procedure TCoreCommitMessageTests.SplitProposesCommitsOfWorkingCopy;
var
  mText: string;
begin
  // Ohne git keine Prüfung (wie oben).
  if not CommitUnit then
  begin
    Exit;
  end;
  WriteFile('Kasse.Drucken.pas', StringReplace(cOld, 'Writeln(1)', 'Writeln(2)', []));
  WriteFile('changelog.d/412-belege.md', '### Neu'#10);
  mText := TCoreCommitMessage.SuggestSplit(TShellPlatformAdapters.VcsAccess(nil), TServerSettings.Default, FFolder);
  Assert.StartsWith('Vorgeschlagene Commits: 1,', mText); // german-ok: erwarteter Text
  Assert.Contains(mText, 'Kasse.Drucken.pas:11');
  Assert.Contains(mText, 'changelog.d/412-belege.md:1');
  Assert.Contains(mText, '- Kasse.Drucken: geändert TBelegDrucker.Drucke'); // german-ok: erwarteter Text
  Assert.Contains(mText, '- Changelog: 412-belege.md');
end;

procedure TCoreCommitMessageTests.EncodingOfOldStandGivesNoChange;
var
  mAnsi: TEncoding;
begin
  // Ohne git keine Prüfung (wie oben).
  if not CommitUnit then
  begin
    Exit;
  end;
  mAnsi := TEncoding.GetEncoding(1252);
  try
    TFile.WriteAllText(Path('Kasse.Gruss.pas'), cGreeting, TEncoding.UTF8);
    TFile.WriteAllText(Path('Kasse.Ansi.pas'), cGreeting.Replace('Kasse.Gruss', 'Kasse.Ansi'), mAnsi);
    Git(['add', '-A']);
    Git(['commit', '-q', '-m', 'Umlaute']);
    TFile.WriteAllText(Path('Kasse.Gruss.pas'), cGreeting.Replace('(1)', '(2)'), TEncoding.UTF8);
    TFile.WriteAllText(Path('Kasse.Ansi.pas'), cGreeting.Replace('Kasse.Gruss', 'Kasse.Ansi').Replace('(1)', '(2)'),
      mAnsi);
  finally
    mAnsi.Free;
  end;
  Assert.AreEqual('- Kasse.Ansi: geändert Zaehle'#10'- Kasse.Gruss: geändert Zaehle', // german-ok: erwarteter Text
    Suggested);
end;

procedure TCoreCommitMessageTests.RenamedUnitNamesOldUnit;
begin
  // Ohne git keine Prüfung (wie oben).
  if not CommitUnit then
  begin
    Exit;
  end;
  Git(['mv', 'Kasse.Drucken.pas', 'Kasse.Beleg.pas']);
  WriteFile('Kasse.Beleg.pas', cOld.Replace('Kasse.Drucken', 'Kasse.Beleg').Replace('(1)', '(2)'));
  Assert.AreEqual('- Kasse.Beleg: umbenannt aus Kasse.Drucken, ' + // german-ok: erwarteter Text
    'geändert TBelegDrucker.Drucke', Suggested); // german-ok: erwarteter Text
end;

procedure TCoreCommitMessageTests.SuggestNamesFiles;
var
  mFile: string;
  mFiles, mNames: TArray<string>;
begin
  // Ohne git keine Prüfung (wie oben).
  if not CommitUnit then
  begin
    Exit;
  end;
  Git(['mv', 'Kasse.Drucken.pas', 'Kasse.Beleg.pas']);
  WriteFile('Kasse.Beleg.pas', cOld.Replace('Kasse.Drucken', 'Kasse.Beleg').Replace('(1)', '(2)'));
  WriteFile('Notiz.txt', 'zählt nicht'); // german-ok: Inhalt einer Testdatei
  TCoreCommitMessage.Suggest(TShellPlatformAdapters.VcsAccess(nil), TServerSettings.Default, FFolder, 'Titel', mFiles);
  mNames := nil;
  for mFile in mFiles do
  begin
    mNames := mNames + [ExtractFileName(mFile)];
  end;
  Assert.AreEqual('Kasse.Beleg.pas|Kasse.Drucken.pas', string.Join('|', mNames));
  Assert.IsTrue(TFile.Exists(mFiles[0]), 'voller Pfad: ' + mFiles[0]);
end;

procedure TCoreCommitMessageTests.MovedFolderIsOneLine;
begin
  // Ohne git keine Prüfung (wie oben).
  if not CommitUnit then
  begin
    Exit;
  end;
  WriteUnit('Alt/Eins.pas', 'TEins');
  WriteUnit('Alt/Zwei.pas', 'TZwei');
  Git(['add', '-A']);
  Git(['commit', '-q', '-m', 'Ordner']);
  Git(['mv', 'Alt', 'Neu']);
  Assert.AreEqual('- Verschoben: Eins, Zwei', Suggested); // german-ok: erwarteter Text
end;

procedure TCoreCommitMessageTests.SvnUnversionedFolderIsAdded;
begin
  // Ohne svn keine Prüfung (wie oben).
  if not CommitSvnUnits then
  begin
    Exit;
  end;
  WriteUnit('Neu/Tief/Vier.pas', 'TVier');
  WriteUnit('Neu/Fremd/Fuenf.pas', 'TFuenf');
  // Eine andere Arbeitskopie im neuen Ordner gehört nicht dazu.
  ForceDirectories(Path('Neu/Fremd/.git'));
  WriteFile('Drei.pas', TFile.ReadAllText(Path('Drei.pas')).Replace('(1)', '(2)'));
  Assert.AreEqual('- Drei: geändert TDrei.Drucke'#10'- Vier: neu TVier', Suggested); // german-ok: erwarteter Text
end;

procedure TCoreCommitMessageTests.SvnDeletedFolderIsRemoved;
begin
  // Ohne svn keine Prüfung (wie oben).
  if not CommitSvnUnits then
  begin
    Exit;
  end;
  Svn(['delete', '-q', 'Alt']);
  TFile.Delete(Path('Drei.pas'));
  Assert.AreEqual('- Drei: entfernt TDrei'#10'- Eins: entfernt TEins'#10'- Zwei: entfernt TZwei', Suggested);
end;

procedure TCoreCommitMessageTests.SvnMovedUnitAndFolder;
begin
  // Ohne svn keine Prüfung (wie oben).
  if not CommitSvnUnits then
  begin
    Exit;
  end;
  Svn(['move', '-q', 'Alt', 'Neu']);
  Svn(['move', '-q', 'Drei.pas', 'Vier.pas']);
  WriteFile('Neu/Zwei.pas', TFile.ReadAllText(Path('Neu/Zwei.pas')).Replace('(1)', '(2)'));
  WriteFile('Vier.pas', TFile.ReadAllText(Path('Vier.pas')).Replace('unit Drei', 'unit Vier'));
  Assert.AreEqual('- Vier: umbenannt aus Drei'#10 + // german-ok: erwarteter Text
    '- Zwei: verschoben, geändert TZwei.Drucke'#10'- Verschoben: Eins', Suggested); // german-ok: erwarteter Text
end;

procedure TCoreCommitMessageTests.SvnMovedFolderAlone;
begin
  // Ohne svn keine Prüfung (wie oben).
  if not CommitSvnUnits then
  begin
    Exit;
  end;
  Svn(['move', '-q', 'Alt', 'Neu']);
  Assert.AreEqual('- Verschoben: Eins, Zwei', Suggested); // german-ok: erwarteter Text
end;

procedure TCoreCommitMessageTests.SvnCopiedUnitIsAdded;
begin
  // Ohne svn keine Prüfung (wie oben).
  if not CommitSvnUnits then
  begin
    Exit;
  end;
  Svn(['copy', '-q', 'Drei.pas', 'Kopie.pas']);
  Svn(['copy', '-q', 'Alt', 'Neu']);
  Assert.AreEqual('- Drei: neu TDrei'#10'- Eins: neu TEins'#10'- Zwei: neu TZwei', Suggested);
end;

procedure TCoreCommitMessageTests.SvnReplacedUnitIsAdded;
begin
  if not CommitSvnUnits then
  begin
    Exit;
  end;
  Svn(['delete', '-q', 'Drei.pas']);
  WriteUnit('Drei.pas', 'TErsatz');
  Svn(['add', '-q', 'Drei.pas']);
  Assert.AreEqual('- Drei: neu TErsatz', Suggested);
end;

procedure TCoreCommitMessageTests.UnreadableOldStandIsNotNew;
var
  mAccess: TCoreVcsAccess;
  mText: string;
begin
  if not CommitUnit then
  begin
    Exit;
  end;
  WriteFile('Kasse.Drucken.pas', cOld.Replace('Writeln(1)', 'Writeln(2)'));
  WriteUnit('Neu.pas', 'TNeu');
  mAccess := TShellPlatformAdapters.VcsAccess(nil);
  mAccess.Runner := TNoShowRunner.Create(mAccess.Runner);
  mText := TCoreCommitMessage.Suggest(mAccess, TServerSettings.Default, FFolder,
    'Titel');
  Assert.AreEqual('Titel'#10#10'- Neu: neu TNeu', mText);
end;

procedure TCoreCommitMessageTests.FirstCommitListsNewUnits;
var
  mGit: string;
begin
  mGit := TNeededVcsTools.Git('Core.CommitMessage.Tests');
  if mGit = '' then
  begin
    Exit;
  end;
  InitGit(TShellPlatformAdapters.CreateVcsRunner(True, nil), mGit, FFolder, 'Atlas Test');
  WriteUnit('Eins.pas', 'TEins');
  WriteUnit('Zwei.pas', 'TZwei');
  Git(['add', 'Eins.pas']);
  Assert.AreEqual('- Eins: neu TEins'#10'- Zwei: neu TZwei', Suggested);
end;

procedure TCoreCommitMessageTests.ManyUnitsNeedFewCalls;
const
  cUnits = 40;
  /// <summary>Suche der Arbeitskopie, Änderungen und zwei Aufrufe für die Stände; nicht einer je Datei.</summary>
  cMaxCalls = 15;
var
  mAccess: TCoreVcsAccess;
  mRunner: TVcsCountingRunner;
  mUnit: Integer;
  mText: string;
begin
  if not CommitUnit then
  begin
    Exit;
  end;
  for mUnit := 1 to cUnits do
  begin
    WriteFile(Format('Kasse%d.pas', [mUnit]), cOld.Replace('Kasse.Drucken', Format('Kasse%d', [mUnit])));
  end;
  Git(['add', '-A']);
  Git(['commit', '-q', '-m', 'Units']);
  for mUnit := 1 to cUnits do
  begin
    WriteFile(Format('Kasse%d.pas', [mUnit]),
      cOld.Replace('Kasse.Drucken', Format('Kasse%d', [mUnit])).Replace('Writeln(1)', 'Writeln(2)'));
  end;
  mAccess := TShellPlatformAdapters.VcsAccess(nil);
  mRunner := TVcsCountingRunner.Create(mAccess.Runner);
  mAccess.Runner := mRunner;
  mText := TCoreCommitMessage.Suggest(mAccess, TServerSettings.Default, FFolder,
    'Titel');
  Assert.Contains(mText, '- Kasse7: geändert TBelegDrucker.Drucke');
  Assert.AreEqual(cUnits + 1, Integer(Length(mText.Split([': geändert TBelegDrucker.Drucke']))));
  Assert.IsTrue(mRunner.Calls <= cMaxCalls, mRunner.Calls.ToString);
end;

initialization
  TDUnitX.RegisterTestFixture(TCoreCommitMessageTests);

end.
