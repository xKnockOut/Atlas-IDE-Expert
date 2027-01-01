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
    /// <summary>Beide Befehle stehen in executeCommandProvider und laufen nebenläufig.</summary>
    [Test]
    procedure RegistersConcurrentCommand;
    /// <summary>Außerhalb einer Arbeitskopie steht der Grund in der Antwort.</summary>
    [Test]
    procedure OutsideWorkingCopyNamesTheReason;
    /// <summary>Datei und Ordner derselben Arbeitskopie ergeben denselben Vorschlag.</summary>
    [Test]
    procedure FileAndFolderGiveTheSameMessage;
    /// <summary>Lässt sich git nicht starten, steht der Grund in der Antwort, statt dass die Anfrage scheitert.
    /// </summary>
    [Test]
    procedure MissingGitNamesTheReason;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Tools,
  Atlas.Common.JsonRpc.Contract.Commands,
  Core.CommitSplit.Protocol,
  Core.VersionControl.TestSupport,
  Core.VersionControlChanges,
  Lsp.Adapters.Commands,
  Lsp.Adapters.CommitMessage,
  Shell.Composition.CommitCommands,
  Shell.Composition.Platform;

/// <summary>Anfrage zu AFileName mit der ersten Zeile Titel.</summary>
function RequestFor(const AFileName: string): TLspCommitRequest;
begin
  Result.FileName := AFileName;
  Result.Title := 'Titel';
end;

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
  mFeature: IServerCommandFeature;
  mCommands: TLspCommands;
begin
  mCommands := TLspCommands.Create;
  try
    mFeature := TShellCommitCommands.NewMessageFeature(nil, nil, nil);
    mFeature.RegisterCommands(mCommands);
    TShellCommitCommands.AttachSplit(mCommands, nil, nil);
    Assert.IsTrue(mCommands.IsConcurrentCommand(TLspCommitMessage.cCommand));
    Assert.IsTrue(mCommands.IsConcurrentCommand(TCommitSplitProtocol.cCommand));
  finally
    mCommands.Free;
  end;
end;

procedure TShellCommitCommandsTests.OutsideWorkingCopyNamesTheReason;
var
  mSuggestion: TLspCommitSuggestion;
begin
  // Setzt voraus, dass der Temp-Ordner selbst in keiner Arbeitskopie liegt.
  Assert.IsFalse(TShellCommitCommands.Suggest(TServerSettings.Default, nil, RequestFor(FFolder), nil, mSuggestion));
  Assert.AreEqual('', mSuggestion.Text);
  Assert.IsTrue(mSuggestion.Error.Contains(FFolder), mSuggestion.Error);
end;

procedure TShellCommitCommandsTests.FileAndFolderGiveTheSameMessage;
var
  mGit, mFile: string;
  mSuggestion, mOther: TLspCommitSuggestion;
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
  Assert.IsTrue(TShellCommitCommands.Suggest(TServerSettings.Default, nil, RequestFor(mFile), nil, mSuggestion),
    'Datei');
  Assert.IsTrue(TShellCommitCommands.Suggest(TServerSettings.Default, nil, RequestFor(FFolder), nil, mOther), 'Ordner');
  Assert.IsTrue(mSuggestion.Text.Contains('TBeleg'), mSuggestion.Text);
  Assert.AreEqual(mSuggestion.Text, mOther.Text);
  Assert.AreEqual('Neu.pas', ExtractFileName(string.Join('|', mSuggestion.Files)), 'Dateien des Vorschlags');
end;

procedure TShellCommitCommandsTests.MissingGitNamesTheReason;
var
  mFound: TAtlasVcsToolLocation;
  mSuggestion: TLspCommitSuggestion;
begin
  ForceDirectories(TPath.Combine(FFolder, '.git'));
  mFound := TAtlasVcsTools.Where(TAtlasVcsKind.Git);
  TAtlasVcsTools.Preset(TAtlasVcsKind.Git, TPath.Combine(FFolder, 'git-fehlt.exe'));
  try
    Assert.IsFalse(TShellCommitCommands.Suggest(TServerSettings.Default, nil, RequestFor(FFolder), nil, mSuggestion));
  finally
    TAtlasVcsTools.Remember(TAtlasVcsKind.Git, mFound);
  end;
  Assert.AreEqual('', mSuggestion.Text);
  Assert.IsTrue(mSuggestion.Error.Contains('git-fehlt'), mSuggestion.Error);
end;

initialization
  TDUnitX.RegisterTestFixture(TShellCommitCommandsTests);

end.
