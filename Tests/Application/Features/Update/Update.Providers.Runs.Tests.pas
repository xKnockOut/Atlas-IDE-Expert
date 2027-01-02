unit Update.Providers.Runs.Tests;

// Tests für TUpdateRuns (#1519): Befehle prepare und apply mit Attrappen des Update-Systems und der Konsole.

interface

uses
  DUnitX.TestFramework,
  Atlas.Text.UpdateRun,
  Atlas.Tests.UpdateFakes,
  Update.Contract;

type
  [TestFixture]
  TUpdateRunsTests = class
  private
    FFakes: TFakeUpdateSystem;
    FConsole: IUpdateConsole;
    FLogFile: string;
    /// <summary>Die Befehle für das Update im Ordner cStaging; der Pfad des Protokolls landet in FLogFile.</summary>
    function Runs: IUpdateRuns;
    /// <summary>Legt state.json mit der Phase APhase an.</summary>
    procedure WriteStage(APhase: TUpdatePhase);
    /// <summary>Inhalt von result.json.</summary>
    function Outcome: TUpdateOutcome;
    /// <summary>Alles, was die Konsole gefragt hat.</summary>
    function Asked: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne vorbereiteten Stand bleibt der Atlas-Ordner unberührt, result.json nennt den Grund, und
    /// das Fenster wartet auf die Eingabetaste (#4616).</summary>
    [Test]
    procedure ApplyNeedsPreparedStage;
    /// <summary>Ohne Schreibrecht ist das Ergebnis elevation, und das Fenster wartet auf die Eingabetaste.</summary>
    [Test]
    procedure ApplyWithoutWriteAccessReportsElevation;
    [Test]
    procedure ApplyInstallsPreparedStage;
    /// <summary>Ein Fehler beim Vorbereiten steht in state.json, das Protokoll liegt im Ordner des Updates.</summary>
    [Test]
    procedure PrepareWritesStage;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Updates.Contract,
  Update.Providers.Runs;

const
  cRoot = 'C:\Local\Atlas\Updates';
  cStaging = cRoot + '\2.0.1';
  cTarget = 'C:\Atlas';

type
  /// <summary>Konsole, die Fragen mitschreibt und leer beantwortet.</summary>
  TFakeConsole = class(TInterfacedObject, IUpdateConsole)
  private
    FAsked: string;
  public
    procedure Say(const AText: string);
    function Ask(const APrompt: string): string;
  end;

{ TFakeConsole }

procedure TFakeConsole.Say(const AText: string);
begin
  FAsked := FAsked + AText + #10;
end;

function TFakeConsole.Ask(const APrompt: string): string;
begin
  Say(APrompt);
  Result := '';
end;

{ TUpdateRunsTests }

procedure TUpdateRunsTests.Setup;
begin
  FFakes := TFakeUpdateSystem.Create;
  FConsole := TFakeConsole.Create;
  FFakes.Files.WriteText(cStaging + '\files\AtlasServer.exe', 'server 2.0.1');
  FFakes.Files.WriteText(cStaging + '\files\Win32\Atlas.IDE.Base370.bpl', 'base 2.0.1');
  FFakes.Files.WriteText(cTarget + '\AtlasServer.exe', 'server 2.0.0');
end;

procedure TUpdateRunsTests.TearDown;
begin
  FConsole := nil;
  FLogFile := '';
  FreeAndNil(FFakes);
end;

function TUpdateRunsTests.Runs: IUpdateRuns;
var
  mArgs: TUpdateArguments;
  mHost: TUpdateHostAccess;
begin
  mArgs := Default(TUpdateArguments);
  mArgs.Ide := '37.0';
  mArgs.Platform := 'Win32';
  mArgs.RegistryKey := 'Software\Embarcadero\BDS\37.0';
  mArgs.Target := cTarget;
  mArgs.Staging := cStaging;
  mArgs.Version := '2.0.1';
  mArgs.ManifestUrl := 'https://github.com/atlas-latest.json';
  mHost.NewSystem :=
    function(const ALogFile: string): TUpdateSystem
    begin
      FLogFile := ALogFile;
      Result := FFakes.System;
    end;
  mHost.Console := FConsole;
  mHost.ProgramFile := 'C:\Paket\AtlasUpdate.exe';
  Result := TUpdateRuns.Create(mArgs, mHost);
end;

procedure TUpdateRunsTests.WriteStage(APhase: TUpdatePhase);
var
  mStage: TUpdateStage;
begin
  mStage := Default(TUpdateStage);
  mStage.Phase := APhase;
  mStage.Version := '2.0.1';
  mStage.Previous := '2.0.0';
  SetLength(mStage.Candidates, 1);
  mStage.Candidates[0].Name := 'Atlas.IDE.Base';
  mStage.Candidates[0].Required := True;
  mStage.Candidates[0].Selected := True;
  FFakes.Files.WriteText(cStaging + '\state.json', mStage.ToJson);
end;

function TUpdateRunsTests.Outcome: TUpdateOutcome;
begin
  Result := TUpdateOutcome.FromJson(FFakes.Files.ReadText(cRoot + '\result.json'));
end;

function TUpdateRunsTests.Asked: string;
begin
  Result := (FConsole as TFakeConsole).FAsked;
end;

procedure TUpdateRunsTests.ApplyNeedsPreparedStage;
begin
  WriteStage(TUpdatePhase.Failed);
  Assert.AreEqual(1, Runs.Apply);
  Assert.AreEqual('unexpected', Outcome.Reason);
  Assert.AreEqual('state.json', Outcome.Detail);
  Assert.AreEqual('2.0.1', Outcome.Version);
  Assert.AreEqual('server 2.0.0', FFakes.Files.ReadText(cTarget + '\AtlasServer.exe'));
  Assert.IsTrue(Asked.Contains('Eingabetaste'), Asked);
end;

procedure TUpdateRunsTests.ApplyWithoutWriteAccessReportsElevation;
begin
  WriteStage(TUpdatePhase.Ready);
  FFakes.Files.DenyWrite(cTarget);
  Assert.AreEqual(1, Runs.Apply);
  Assert.AreEqual('elevation', Outcome.Reason);
  Assert.AreEqual(cTarget, Outcome.Detail);
  Assert.AreEqual('server 2.0.0', FFakes.Files.ReadText(cTarget + '\AtlasServer.exe'));
  Assert.IsTrue(Asked.Contains('Eingabetaste'), Asked);
end;

procedure TUpdateRunsTests.ApplyInstallsPreparedStage;
begin
  WriteStage(TUpdatePhase.Ready);
  Assert.AreEqual(0, Runs.Apply, FFakes.LogText);
  Assert.AreEqual('installed', TUpdateNames.OutcomeName(Outcome.Kind));
  Assert.AreEqual('2.0.0', Outcome.Previous);
  Assert.AreEqual('server 2.0.1', FFakes.Files.ReadText(cTarget + '\AtlasServer.exe'));
  Assert.AreEqual('base 2.0.1', FFakes.Files.ReadText(cTarget + '\Win32\Atlas.IDE.Base370.bpl'));
  Assert.AreEqual('', Asked);
end;

procedure TUpdateRunsTests.PrepareWritesStage;
var
  mStage: TUpdateStage;
begin
  Assert.AreEqual(1, Runs.Prepare);
  mStage := TUpdateStage.FromJson(FFakes.Files.ReadText(cStaging + '\state.json'));
  Assert.IsTrue(mStage.Phase = TUpdatePhase.Failed);
  Assert.AreEqual('download', mStage.Error);
  Assert.AreEqual(cStaging + '\update.log', FLogFile);
end;

end.
