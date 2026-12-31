unit Atlas.IDE.BuildPipeline.Pipeline.Internals.Gate.Tests;

// Tests für die Prüfung vor dem Kompilieren (#529) ohne IDE: wann geprüft
// wird, welche Units als geändert gelten, welche Treffer zählen und die
// Einstellungen. Den Ablauf prüfen die Tests des Teilnehmers (Adapters.Gate).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TAtlasBuildGateTests = class
  public
    /// <summary>off, Syntaxprüfung, Clean, Hintergrundprüfung und Aufträge: keine Prüfung.</summary>
    [Test]
    procedure AppliesOnlyToUserMakeAndBuild;
    [Test]
    procedure SettingsClampTimeout;
    /// <summary>Ohne gemerkten Stand zählt die Ausgabedatei, sonst der Stand.</summary>
    [Test]
    procedure ChangedUnitsByStampOrOutputTime;
    /// <summary>Nur Fehler zählen, keine Warnungen, keine Compilermeldungen, keine inaktiven Bereiche.</summary>
    [Test]
    procedure OnlyErrorsCount;
    /// <summary>Die Einstellung trägt die ermittelte Stufe samt Herkunft.</summary>
    [Test]
    procedure SettingsCarryTheLevel;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Build.PipelineSettings,
  Atlas.Plugin.Build.GateBranches,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Gate,
  Atlas.IDE.BuildPipeline.Pipeline.Internals.Gate;

const
  cProjectFile = 'C:\P\Kasse.dproj';
  cMainUnit = 'C:\P\Main.pas';
  cDataUnit = 'C:\P\Daten.pas';
  cOutcomeNames: array[TAtlasGateOutcome] of string = ('passed', 'reported', 'blocked', 'overridden', 'timedOut');

function Project(AKind: TAtlasCompileKind): TAtlasCompileProject;
begin
  Result := Default(TAtlasCompileProject);
  Result.FileName := cProjectFile;
  Result.Kind := AKind;
  Result.Configuration := 'Debug';
  Result.Platform := 'Win32';
end;

function UnitOf(const AFileName, AStamp: string; AModifiedAt: TDateTime): TAtlasGateUnit;
begin
  Result.FileName := AFileName;
  Result.Stamp := AStamp;
  Result.ModifiedAt := AModifiedAt;
end;

function Problem(ASeverity: TAtlasProblemSeverity; const ACode, ASource: string; ALine: Integer): TAtlasProblem;
begin
  Result := Default(TAtlasProblem);
  Result.Severity := ASeverity;
  Result.Code := ACode;
  Result.Source := ASource;
  Result.StartLine := ALine;
  Result.Message := ACode;
end;

{ TAtlasBuildGateTests }

procedure TAtlasBuildGateTests.AppliesOnlyToUserMakeAndBuild;
var
  mSettings: TAtlasGateSettings;
  mInfo: TAtlasCompileProject;
begin
  mSettings := TAtlasGateSettings.Create('warn', 300);
  Assert.IsTrue(TAtlasBuildGateCheck.Applies(mSettings, Project(TAtlasCompileKind.Make)));
  Assert.IsTrue(TAtlasBuildGateCheck.Applies(mSettings, Project(TAtlasCompileKind.Build)));
  Assert.IsFalse(TAtlasBuildGateCheck.Applies(mSettings, Project(TAtlasCompileKind.Check)), 'Syntaxprüfung');
  Assert.IsFalse(TAtlasBuildGateCheck.Applies(mSettings, Project(TAtlasCompileKind.Clean)), 'Clean');
  Assert.IsFalse(TAtlasBuildGateCheck.Applies(mSettings, Project(TAtlasCompileKind.MakeUnit)), 'eine Unit');
  mInfo := Project(TAtlasCompileKind.Make);
  mInfo.Background := True;
  Assert.IsFalse(TAtlasBuildGateCheck.Applies(mSettings, mInfo), 'Hintergrundprüfung #548');
  mInfo := Project(TAtlasCompileKind.Make);
  mInfo.RequestedBy := 'mcp';
  Assert.IsFalse(TAtlasBuildGateCheck.Applies(mSettings, mInfo), 'Auftrag von Claude Code #261');
  Assert.IsFalse(TAtlasBuildGateCheck.Applies(TAtlasGateSettings.Create('off', 300), Project(TAtlasCompileKind.Make)),
    'build.gate = off');
end;

procedure TAtlasBuildGateTests.SettingsClampTimeout;
begin
  Assert.AreEqual(TAtlasBuildPipelineSettings.cGateMinTimeoutMs, TAtlasGateSettings.Create('block', 0).TimeoutMs);
  Assert.AreEqual(TAtlasBuildPipelineSettings.cGateMaxTimeoutMs, TAtlasGateSettings.Create('block', 999999).TimeoutMs);
  Assert.AreEqual(300, TAtlasGateSettings.Create('block', 300).TimeoutMs);
  Assert.AreEqual<TAtlasBuildGate>(TAtlasBuildGate.Block, TAtlasGateSettings.Create('BLOCK', 300).Gate);
  Assert.AreEqual<TAtlasBuildGate>(TAtlasBuildGate.Off, TAtlasGateSettings.Create('streng', 300).Gate);
end;

procedure TAtlasBuildGateTests.ChangedUnitsByStampOrOutputTime;
var
  mRemembered: TDictionary<string, string>;
  mUnits: TAtlasGateUnits;
  mChanged: TArray<string>;
begin
  mUnits := [UnitOf(cMainUnit, 'd:100', 100), UnitOf(cDataUnit, 'd:50', 50)];
  // Ohne Ausgabedatei: alles geändert.
  mChanged := TAtlasBuildGateCheck.Changed(mUnits, nil, 0);
  Assert.AreEqual(2, Integer(Length(mChanged)));
  // Ausgabedatei von 80: nur Main ist neuer.
  mChanged := TAtlasBuildGateCheck.Changed(mUnits, nil, 80);
  Assert.AreEqual(1, Integer(Length(mChanged)));
  Assert.AreEqual(cMainUnit, mChanged[0]);
  mRemembered := TDictionary<string, string>.Create;
  try
    mRemembered.Add(UpperCase(cMainUnit), 'd:100');
    mRemembered.Add(UpperCase(cDataUnit), 'd:40');
    // Gemerkter Stand gewinnt über die Zeit: Main gleich, Daten anders (auch wenn älter als die Ausgabe).
    mChanged := TAtlasBuildGateCheck.Changed(mUnits, mRemembered, 80);
    Assert.AreEqual(1, Integer(Length(mChanged)));
    Assert.AreEqual(cDataUnit, mChanged[0]);
  finally
    mRemembered.Free;
  end;
end;

procedure TAtlasBuildGateTests.OnlyErrorsCount;
var
  mItem: TAtlasProblem;
begin
  Assert.IsTrue(TAtlasBuildGateCheck.Counts(Problem(TAtlasProblemSeverity.Error, 'syntax', 'Atlas', 1)));
  Assert.IsTrue(TAtlasBuildGateCheck.Counts(Problem(TAtlasProblemSeverity.Error, 'x', TAtlasProblem.cConfirmedSource,
    1)), 'Atlas-Befund, vom Compiler bestätigt');
  Assert.IsFalse(TAtlasBuildGateCheck.Counts(Problem(TAtlasProblemSeverity.Warning, 'x', 'Atlas', 1)));
  Assert.IsFalse(TAtlasBuildGateCheck.Counts(Problem(TAtlasProblemSeverity.Hint, 'x', 'Atlas', 1)));
  Assert.IsFalse(TAtlasBuildGateCheck.Counts(Problem(TAtlasProblemSeverity.Error, 'E2003', 'dcc', 1)),
    'Compilermeldung des vorigen Builds');
  mItem := Problem(TAtlasProblemSeverity.Error, 'x', 'Atlas', 1);
  mItem.Unnecessary := True;
  Assert.IsFalse(TAtlasBuildGateCheck.Counts(mItem), 'inaktiver Bereich');
end;

procedure TAtlasBuildGateTests.SettingsCarryTheLevel;
var
  mSettings: TAtlasGateSettings;
begin
  mSettings := TAtlasGateSettings.Create('off', 300);
  Assert.IsFalse(mSettings.Level.ByBranch, 'ohne Zuordnung');
  Assert.AreEqual<TAtlasBuildGate>(TAtlasBuildGate.Off, mSettings.Level.Gate);
  mSettings := mSettings.WithLevel(TAtlasGateBranches.Resolve(TAtlasGateBranches.Parse('release/*=block'),
    'release/2.0', mSettings.Gate));
  Assert.AreEqual<TAtlasBuildGate>(TAtlasBuildGate.Block, mSettings.Gate);
  Assert.AreEqual('release/2.0', mSettings.Level.Branch);
  Assert.AreEqual(300, mSettings.TimeoutMs, 'das Zeitlimit bleibt');
  Assert.IsTrue(TAtlasBuildGateCheck.Applies(mSettings, Project(TAtlasCompileKind.Make)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBuildGateTests);

end.
