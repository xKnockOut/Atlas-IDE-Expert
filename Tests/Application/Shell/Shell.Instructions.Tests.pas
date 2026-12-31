unit Shell.Instructions.Tests;

// Anweisungsdateien für KI-Assistenten auf der Platte (#2615): TShellInstructions legt die Datei an und meldet
// danach „aktuell“; die Kommandozeile prüft mit --check-instructions (Exit-Code 1 bei veraltetem Abschnitt) und
// schreibt mit --write-instructions.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TShellInstructionsTests = class
  private
    FFolder: string;
    function Agents: string;
    function RunLinter(const AFlag: string): Integer;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Erster Lauf legt AGENTS.md mit Abschnitt an, der zweite meldet ihn als aktuell.</summary>
    [Test]
    procedure WritesThenCurrent;
    /// <summary>mcp.promptLanguage bestimmt auch die Sprache des Abschnitts.</summary>
    [Test]
    procedure SectionFollowsPromptLanguage;
    /// <summary>Ohne Schreiben bleibt die Platte unberührt, der Stand ist „fehlt“.</summary>
    [Test]
    procedure ReadOnlyLeavesDisk;
    /// <summary>--check-instructions: 1 vor dem Schreiben, 0 danach; --write-instructions schreibt mit 0.</summary>
    [Test]
    procedure CommandLineExitCodes;
  end;

implementation

uses
  Mcp.Internals.Settings,
  Atlas.Tests.Files,
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Configuration.Contract,
  Rules.Internals.Instructions,
  Rules.Contract.Instructions,
  Core.CommandLine,
  Shell.Composition.Instructions,
  Core.Linter.Instructions,
  Core.Linter.Settings,
  Shell.Linter;

{ TShellInstructionsTests }

procedure TShellInstructionsTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasInstructions' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(FFolder);
  TFile.WriteAllText(TPath.Combine(FFolder, 'atlas.json'), '{}');
end;

procedure TShellInstructionsTests.TearDown;
begin
  TTestData.DeleteFolder(FFolder);
  FFolder := '';
end;

function TShellInstructionsTests.Agents: string;
begin
  Result := TPath.Combine(FFolder, 'AGENTS.md');
end;

function TShellInstructionsTests.RunLinter(const AFlag: string): Integer;
begin
  Result := TLinterInstructions.Run(TCommandLineOptions.Parse(['--check', FFolder, AFlag]), TLinterShell.Host);
end;

procedure TShellInstructionsTests.WritesThenCurrent;
var
  mSettings: TServerSettings;
  mFiles: TArray<TInstructionsFile>;
begin
  mSettings := TLinterSettings.Load(FFolder);
  mFiles := TShellInstructions.Run(FFolder, mSettings, True);
  Assert.AreEqual(1, Integer(Length(mFiles)));
  Assert.IsTrue(mFiles[0].Written, 'geschrieben');
  Assert.AreEqual('', mFiles[0].Error);
  Assert.IsTrue(TFile.Exists(Agents), 'AGENTS.md angelegt');
  Assert.IsTrue(TFile.ReadAllText(Agents, TEncoding.UTF8).Contains(TRuleInstructions.cEndMarker), 'Endmarke');
  mFiles := TShellInstructions.Run(FFolder, mSettings, False);
  Assert.AreEqual(Ord(TInstructionsState.Current), Ord(mFiles[0].State), 'zweiter Lauf aktuell');
  Assert.AreEqual(1, Integer(Length(mFiles)));
end;

procedure TShellInstructionsTests.SectionFollowsPromptLanguage;
var
  mSettings: TServerSettings;
  mMcp: TMcpSettings;
begin
  mSettings := TLinterSettings.Load(FFolder);
  Assert.Contains(TShellInstructions.Run(FFolder, mSettings, False)[0].NewSection, '## Prüfregeln');
  mMcp := TMcpSettings.From(mSettings);
  mMcp.PromptLanguage := 'en';
  mMcp.StoreIn(mSettings);
  Assert.Contains(TShellInstructions.Run(FFolder, mSettings, False)[0].NewSection, '## Code rules');
end;

procedure TShellInstructionsTests.ReadOnlyLeavesDisk;
var
  mFiles: TArray<TInstructionsFile>;
begin
  mFiles := TShellInstructions.Run(FFolder, TLinterSettings.Load(FFolder), False);
  Assert.AreEqual(1, Integer(Length(mFiles)));
  Assert.AreEqual(Ord(TInstructionsState.Missing), Ord(mFiles[0].State), 'fehlt');
  Assert.IsFalse(mFiles[0].Written, 'nicht geschrieben');
  Assert.IsFalse(TFile.Exists(Agents), 'keine Datei angelegt');
end;

procedure TShellInstructionsTests.CommandLineExitCodes;
begin
  Assert.AreEqual(1, RunLinter('--check-instructions'), 'fehlt');
  Assert.IsFalse(TFile.Exists(Agents), 'Prüfen schreibt nicht');
  Assert.AreEqual(0, RunLinter('--write-instructions'), 'geschrieben');
  Assert.IsTrue(TFile.Exists(Agents), 'Datei da');
  Assert.AreEqual(0, RunLinter('--check-instructions'), 'aktuell');
end;

end.
