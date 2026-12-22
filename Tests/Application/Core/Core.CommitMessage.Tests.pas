unit Core.CommitMessage.Tests;

// Tests des Vorschlags einer Commit-Nachricht mit echtem git (#2587): geänderte Unit gegenüber dem letzten Commit,
// neue Dateien (nicht übernommen) samt Changelog-Fragment; außerhalb einer Arbeitskopie ein Fehler. Fehlt git,
// enden die Tests mit git ohne Prüfung. Den Text prüft Atlas.Common.CommitMessage.Text.Tests.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Localization.Texts;

type
  [TestFixture]
  TCoreCommitMessageTests = class
  private
    FFolder: string;
    FLanguage: TTextLanguage;
    function Path(const AName: string): string;
    procedure WriteFile(const AName, AText: string);
    /// <summary>Übernimmt Kasse.Drucken.pas in ein neues git-Repository; False ohne git.</summary>
    function CommitUnit: Boolean;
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
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.VersionControl.Repository.Contract,
  Core.CommitMessage,
  Core.VersionControl.TestSupport,
  Core.VersionControlChanges,
  Shell.Composition.Platform;

const
  cOld = 'unit Kasse.Drucken;'#10'interface'#10'type'#10'  TBelegDrucker = class'#10'  public'#10 +
    '    procedure Drucke;'#10'  end;'#10'implementation'#10 +
    'procedure TBelegDrucker.Drucke;'#10'begin'#10'  Writeln(1);'#10'end;'#10'end.'#10;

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

procedure TCoreCommitMessageTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-Commit-' + TGUID.NewGuid.ToString.Substring(1, 8));
  ForceDirectories(FFolder);
  FLanguage := TAtlasLocale.Language;
  TAtlasLocale.Use(TTextLanguage.German);
end;

procedure TCoreCommitMessageTests.TearDown;
begin
  TAtlasLocale.Use(FLanguage);
  RemoveFolder(FFolder);
  FFolder := '';
end;

function TCoreCommitMessageTests.CommitUnit: Boolean;
var
  mGit: string;
  mRunner: IAtlasVcsRunner;
begin
  mGit := TVcsChanges.ToolFor(TAtlasVcsKind.Git, '');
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
    TCoreCommitMessage.Suggest(TShellPlatformAdapters.VcsAccess, TServerSettings.Default, FFolder, 'Titel'));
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
    TCoreCommitMessage.Suggest(TShellPlatformAdapters.VcsAccess, TServerSettings.Default, FFolder, 'Titel'));
end;

procedure TCoreCommitMessageTests.OutsideWorkingCopyFails;
begin
  Assert.WillRaise(
    procedure
    begin
      TCoreCommitMessage.Suggest(TShellPlatformAdapters.VcsAccess, TServerSettings.Default, FFolder, '');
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
  mText := TCoreCommitMessage.SuggestSplit(TShellPlatformAdapters.VcsAccess, TServerSettings.Default, FFolder);
  Assert.StartsWith('Vorgeschlagene Commits: 1,', mText); // german-ok: erwarteter Text
  Assert.Contains(mText, 'Kasse.Drucken.pas:11');
  Assert.Contains(mText, 'changelog.d/412-belege.md:1');
  Assert.Contains(mText, '- Kasse.Drucken: geändert TBelegDrucker.Drucke'); // german-ok: erwarteter Text
  Assert.Contains(mText, '- Changelog: 412-belege.md');
end;

initialization
  TDUnitX.RegisterTestFixture(TCoreCommitMessageTests);

end.
