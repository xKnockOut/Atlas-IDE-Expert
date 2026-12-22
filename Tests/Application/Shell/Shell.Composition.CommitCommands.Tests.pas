/// <summary>Tests der Befehle rund um den Commit im Server (#2587).</summary>
unit Shell.Composition.CommitCommands.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Anmeldung am Verteiler und Vorschlag aus einer echten Arbeitskopie.</summary>
  [TestFixture]
  TShellCommitCommandsTests = class
  private
    /// <summary>Leerer Ordner des Tests unter dem Temp-Ordner.</summary>
    FFolder: string;
  public
    /// <summary>Legt den Ordner an.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Löscht den Ordner.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Der Befehl steht in executeCommandProvider und läuft nebenläufig.</summary>
    [Test]
    procedure RegistersConcurrentCommand;
    /// <summary>Außerhalb einer Arbeitskopie steht der Grund in der Antwort.</summary>
    [Test]
    procedure OutsideWorkingCopyNamesTheReason;
    /// <summary>Datei und Ordner derselben Arbeitskopie ergeben denselben Vorschlag.</summary>
    [Test]
    procedure FileAndFolderGiveTheSameMessage;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.VersionControl.Repository.Contract,
  Core.VersionControl.TestSupport,
  Core.VersionControlChanges,
  Lsp.Commands,
  Lsp.CommitMessage,
  Shell.Composition.CommitCommands,
  Shell.Composition.Platform;

{ TShellCommitCommandsTests }

procedure TShellCommitCommandsTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-Befehl-' + TGUID.NewGuid.ToString.Substring(1, 8));
  ForceDirectories(FFolder);
end;

procedure TShellCommitCommandsTests.TearDown;
begin
  RemoveFolder(FFolder);
  FFolder := '';
end;

procedure TShellCommitCommandsTests.RegistersConcurrentCommand;
var
  mCommands: TLspCommands;
begin
  mCommands := TLspCommands.Create;
  try
    TShellCommitCommands.Attach(mCommands, nil);
    Assert.IsTrue(mCommands.IsConcurrentCommand(TLspCommitMessage.cCommand));
  finally
    mCommands.Free;
  end;
end;

procedure TShellCommitCommandsTests.OutsideWorkingCopyNamesTheReason;
var
  mText, mError: string;
begin
  // Setzt voraus, dass der Temp-Ordner selbst in keiner Arbeitskopie liegt.
  Assert.IsFalse(TShellCommitCommands.Suggest(TServerSettings.Default, FFolder, 'Titel', mText, mError));
  Assert.AreEqual('', mText);
  Assert.IsTrue(mError.Contains(FFolder), mError);
end;

procedure TShellCommitCommandsTests.FileAndFolderGiveTheSameMessage;
var
  mGit, mFile, mText, mOther, mError: string;
  mRunner: IAtlasVcsRunner;
begin
  mGit := TVcsChanges.ToolFor(TAtlasVcsKind.Git, '');
  // Ohne git keine Prüfung. Exit statt Assert.Pass: Der Leckmonitor zählte die Meldung als Leck.
  if mGit = '' then
  begin
    Exit;
  end;
  mRunner := TShellPlatformAdapters.CreateVcsRunner(True, nil);
  mFile := TPath.Combine(FFolder, 'Start.txt');
  TFile.WriteAllText(mFile, 'x');
  InitGit(mRunner, mGit, FFolder, 'Atlas Test');
  Exec(mRunner, mGit, ['add', '-A'], FFolder);
  Exec(mRunner, mGit, ['commit', '-q', '-m', 'Start'], FFolder);
  TFile.WriteAllText(TPath.Combine(FFolder, 'Neu.pas'),
    'unit Neu;'#10'interface'#10'type'#10'  TBeleg = class'#10'  end;'#10'implementation'#10'end.'#10);
  Assert.IsTrue(TShellCommitCommands.Suggest(TServerSettings.Default, mFile, 'Titel', mText, mError), mError);
  Assert.IsTrue(TShellCommitCommands.Suggest(TServerSettings.Default, FFolder, 'Titel', mOther, mError), mError);
  Assert.IsTrue(mText.Contains('TBeleg'), mText);
  Assert.AreEqual(mText, mOther);
end;

initialization
  TDUnitX.RegisterTestFixture(TShellCommitCommandsTests);

end.
