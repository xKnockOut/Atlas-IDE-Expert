unit Atlas.Plugin.Build.GateBranches.Tests;

// Tests der Stufe der Prüfung vor dem Compile je Branch (#2634): Zuordnung Muster → Stufe lesen, Branch-Namen von
// Git und SVN angleichen, die erste passende Zeile auswählen, Rückfall auf build.gate, Zuordnung aus atlas.json.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasGateBranchesTests = class
  public
    /// <summary>Zeilen "Muster=Stufe" durch Semikolon, Komma oder Zeilenwechsel getrennt; Leerraum zählt
    /// nicht.</summary>
    [Test]
    procedure ParsesSeparatorsAndBlanks;
    /// <summary>Unbekannte Stufe, leeres Muster und Zeilen ohne "=" entfallen, die Stufe ist Groß-/Kleinschreibung-
    /// unabhängig.</summary>
    [Test]
    procedure DropsInvalidLines;
    /// <summary>Normalisiert: "Muster=stufe; Muster=stufe" in der Reihenfolge der Eingabe.</summary>
    [Test]
    procedure NormalizesText;
    /// <summary>Die erste passende Zeile gilt, nicht die genaueste.</summary>
    [Test]
    procedure FirstMatchingLineWins;
    /// <summary>Muster mit * wie bei issues.branchPattern; ohne * muss der Name ganz passen.</summary>
    [Test]
    procedure PatternsWithStar;
    /// <summary>Ohne Treffer, ohne Branch oder ohne Zuordnung gilt build.gate.</summary>
    [Test]
    procedure FallsBackToGate;
    /// <summary>Git: Name unverändert; SVN: trunk, Ordner unter branches/ und tags/.</summary>
    [Test]
    procedure BranchNamesOfGitAndSvn;
    /// <summary>Git und SVN liefern denselben Branch-Namen für dieselbe Zuordnung.</summary>
    [Test]
    procedure GitAndSvnShareTheMapping;
    /// <summary>Zuordnung aus atlas.json: Objekt unter build.gateByBranch in der Reihenfolge der Datei.</summary>
    [Test]
    procedure ReadsMappingFromProjectFile;
    /// <summary>Datei ohne Zuordnung, ohne build-Abschnitt oder kaputt: '' (es gilt die persönliche).</summary>
    [Test]
    procedure ProjectFileWithoutMapping;
    /// <summary>Die Zuordnung des Projekts überdeckt die persönliche, auch wenn sie leer ist nicht: ohne Zeilen im
    /// Projekt gilt die persönliche.</summary>
    [Test]
    procedure ProjectMappingOverridesPersonal;
    /// <summary>Alle Quellen zusammen: Zuordnung des Projekts, persönliche, Branch von Git oder SVN, build.gate.
    /// </summary>
    [Test]
    procedure LevelCombinesAllSources;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Build.PipelineSettings,
  Atlas.Plugin.Build.GateBranches;

procedure TAtlasGateBranchesTests.ParsesSeparatorsAndBlanks;
var
  mRules: TAtlasGateBranchRules;
begin
  mRules := TAtlasGateBranches.Parse(' main = block ; release/* = block,claude/*=off' + #13#10 + 'dev=warn');
  Assert.AreEqual(4, Integer(Length(mRules)));
  Assert.AreEqual('main', mRules[0].Pattern);
  Assert.AreEqual<TAtlasBuildGate>(TAtlasBuildGate.Block, mRules[0].Gate);
  Assert.AreEqual('release/*', mRules[1].Pattern);
  Assert.AreEqual('claude/*', mRules[2].Pattern);
  Assert.AreEqual<TAtlasBuildGate>(TAtlasBuildGate.Off, mRules[2].Gate);
  Assert.AreEqual('dev', mRules[3].Pattern);
  Assert.AreEqual<TAtlasBuildGate>(TAtlasBuildGate.Warn, mRules[3].Gate);
end;

procedure TAtlasGateBranchesTests.DropsInvalidLines;
var
  mRules: TAtlasGateBranchRules;
begin
  mRules := TAtlasGateBranches.Parse('a=streng; =block; ohne-gleich; b=BLOCK; c=');
  Assert.AreEqual(1, Integer(Length(mRules)));
  Assert.AreEqual('b', mRules[0].Pattern);
  Assert.AreEqual<TAtlasBuildGate>(TAtlasBuildGate.Block, mRules[0].Gate);
  Assert.AreEqual(0, Integer(Length(TAtlasGateBranches.Parse(''))));
end;

procedure TAtlasGateBranchesTests.NormalizesText;
begin
  Assert.AreEqual('main=block; release/*=block; claude/*=off',
    TAtlasGateBranches.Normalized('main = BLOCK,release/*=block' + #10 + 'claude/*=off; unsinn=x'));
  Assert.AreEqual('', TAtlasGateBranches.Normalized('  ;  '));
end;

procedure TAtlasGateBranchesTests.FirstMatchingLineWins;
var
  mRules: TAtlasGateBranchRules;
  mLevel: TAtlasGateLevel;
begin
  mRules := TAtlasGateBranches.Parse('release/*=block; release/1.0=off; *=warn');
  mLevel := TAtlasGateBranches.Resolve(mRules, 'release/1.0', TAtlasBuildGate.Off);
  Assert.AreEqual<TAtlasBuildGate>(TAtlasBuildGate.Block, mLevel.Gate);
  Assert.AreEqual('release/*', mLevel.Pattern);
  Assert.AreEqual('release/1.0', mLevel.Branch);
  Assert.IsTrue(mLevel.ByBranch);
  mLevel := TAtlasGateBranches.Resolve(mRules, 'feature/x', TAtlasBuildGate.Block);
  Assert.AreEqual<TAtlasBuildGate>(TAtlasBuildGate.Warn, mLevel.Gate);
  Assert.AreEqual('*', mLevel.Pattern);
end;

procedure TAtlasGateBranchesTests.PatternsWithStar;
var
  mRules: TAtlasGateBranchRules;

  function GateOf(const ABranch: string; ADefault: TAtlasBuildGate): TAtlasBuildGate;
  begin
    Result := TAtlasGateBranches.Resolve(mRules, ABranch, ADefault).Gate;
  end;

begin
  mRules := TAtlasGateBranches.Parse('main=block; claude/*=off; *-fix=warn');
  Assert.AreEqual<TAtlasBuildGate>(TAtlasBuildGate.Block, GateOf('main', TAtlasBuildGate.Warn));
  Assert.IsFalse(TAtlasGateBranches.Resolve(mRules, 'main-merging', TAtlasBuildGate.Warn).ByBranch,
    'ohne * muss der ganze Name passen');
  Assert.IsTrue(TAtlasGateBranches.Resolve(mRules, 'claude/project-thread-1', TAtlasBuildGate.Block).ByBranch);
  Assert.AreEqual<TAtlasBuildGate>(TAtlasBuildGate.Off, GateOf('claude/a/b', TAtlasBuildGate.Block));
  Assert.AreEqual<TAtlasBuildGate>(TAtlasBuildGate.Warn, GateOf('hot-fix', TAtlasBuildGate.Block));
  Assert.AreEqual<TAtlasBuildGate>(TAtlasBuildGate.Block, GateOf('MAIN', TAtlasBuildGate.Off),
    'Groß-/Kleinschreibung egal wie bei Git unter Windows');
end;

procedure TAtlasGateBranchesTests.FallsBackToGate;
var
  mRules: TAtlasGateBranchRules;
  mLevel: TAtlasGateLevel;
begin
  mRules := TAtlasGateBranches.Parse('main=block');
  mLevel := TAtlasGateBranches.Resolve(mRules, 'dev', TAtlasBuildGate.Warn);
  Assert.AreEqual<TAtlasBuildGate>(TAtlasBuildGate.Warn, mLevel.Gate);
  Assert.IsFalse(mLevel.ByBranch);
  Assert.AreEqual('', mLevel.Pattern);
  // Abgehängter HEAD (kein Branch): build.gate.
  mLevel := TAtlasGateBranches.Resolve(mRules, '', TAtlasBuildGate.Block);
  Assert.AreEqual<TAtlasBuildGate>(TAtlasBuildGate.Block, mLevel.Gate);
  Assert.IsFalse(mLevel.ByBranch);
  // Ohne Zuordnung.
  mLevel := TAtlasGateBranches.Resolve(nil, 'main', TAtlasBuildGate.Off);
  Assert.AreEqual<TAtlasBuildGate>(TAtlasBuildGate.Off, mLevel.Gate);
  Assert.IsFalse(mLevel.ByBranch);
end;

procedure TAtlasGateBranchesTests.BranchNamesOfGitAndSvn;
begin
  Assert.AreEqual('feature/x', TAtlasGateBranches.BranchName('git', 'feature/x'));
  Assert.AreEqual('branches/alt', TAtlasGateBranches.BranchName('git', 'branches/alt'));
  Assert.AreEqual('trunk', TAtlasGateBranches.BranchName('svn', 'trunk'));
  Assert.AreEqual('trunk', TAtlasGateBranches.BranchName('svn', '/trunk/'));
  Assert.AreEqual('release-1', TAtlasGateBranches.BranchName('svn', 'branches/release-1'));
  Assert.AreEqual('rel/1.0', TAtlasGateBranches.BranchName('svn', 'branches/rel/1.0'));
  Assert.AreEqual('v1', TAtlasGateBranches.BranchName('svn', 'tags/v1'));
  Assert.AreEqual('Shop/trunk', TAtlasGateBranches.BranchName('svn', 'Shop/trunk'),
    'Projekt unter einem Unterordner: der Pfad bleibt');
  Assert.AreEqual('', TAtlasGateBranches.BranchName('none', 'main'));
  Assert.AreEqual('', TAtlasGateBranches.BranchName('git', ''));
end;

procedure TAtlasGateBranchesTests.GitAndSvnShareTheMapping;
var
  mRules: TAtlasGateBranchRules;
begin
  mRules := TAtlasGateBranches.Parse('trunk=block; release-*=block; *=warn');
  Assert.AreEqual('trunk', TAtlasGateBranches.Resolve(mRules, TAtlasGateBranches.BranchName('svn', 'trunk'),
    TAtlasBuildGate.Off).Pattern);
  Assert.AreEqual('release-*', TAtlasGateBranches.Resolve(mRules,
    TAtlasGateBranches.BranchName('svn', 'branches/release-2'), TAtlasBuildGate.Off).Pattern);
  Assert.AreEqual('release-*', TAtlasGateBranches.Resolve(mRules,
    TAtlasGateBranches.BranchName('git', 'release-2'), TAtlasBuildGate.Off).Pattern);
end;

procedure TAtlasGateBranchesTests.ReadsMappingFromProjectFile;
const
  cFile = '{' + #10 + '  // Team' + #10 + '  "build": {' + #10 + '    "gate": "warn",' + #10 +
    '    "gateByBranch": { "main": "block", "release/*": "block", "claude/*": "off", },' + #10 + '  }' + #10 + '}';
begin
  Assert.AreEqual('main=block; release/*=block; claude/*=off', TAtlasGateBranches.FromProjectFile(cFile));
end;

procedure TAtlasGateBranchesTests.ProjectFileWithoutMapping;
begin
  Assert.AreEqual('', TAtlasGateBranches.FromProjectFile(''));
  Assert.AreEqual('', TAtlasGateBranches.FromProjectFile('{ "language": "de" }'));
  Assert.AreEqual('', TAtlasGateBranches.FromProjectFile('{ "build": { "gateByBranch": [1] } }'));
  Assert.AreEqual('', TAtlasGateBranches.FromProjectFile('{ "build": { "gateByBranch": { "main": "streng" } } }'));
  Assert.AreEqual('', TAtlasGateBranches.FromProjectFile('kein json'));
end;

procedure TAtlasGateBranchesTests.ProjectMappingOverridesPersonal;
begin
  Assert.AreEqual('main=block', TAtlasGateBranches.Effective('main=block', 'main=off; *=warn'));
  Assert.AreEqual('main=off; *=warn', TAtlasGateBranches.Effective('', 'main=off; *=warn'));
  Assert.AreEqual('main=off', TAtlasGateBranches.Effective('unsinn', 'main=off'),
    'ein Projektwert ohne gültige Zeile zählt nicht');
  Assert.AreEqual('', TAtlasGateBranches.Effective('', ''));
end;

procedure TAtlasGateBranchesTests.LevelCombinesAllSources;
var
  mLevel: TAtlasGateLevel;
begin
  // Projekt überdeckt persönlich.
  mLevel := TAtlasGateBranches.LevelFor('trunk=block', 'trunk=off', 'svn', 'trunk', TAtlasBuildGate.Warn);
  Assert.AreEqual<TAtlasBuildGate>(TAtlasBuildGate.Block, mLevel.Gate);
  Assert.AreEqual('trunk', mLevel.Branch);
  // Ohne Projektwert gilt die persönliche, SVN-Pfad wird zum Namen.
  mLevel := TAtlasGateBranches.LevelFor('', 'release-*=block', 'svn', 'branches/release-3', TAtlasBuildGate.Off);
  Assert.AreEqual<TAtlasBuildGate>(TAtlasBuildGate.Block, mLevel.Gate);
  Assert.AreEqual('release-3', mLevel.Branch);
  // Keine Versionsverwaltung oder abgehängter HEAD: build.gate.
  mLevel := TAtlasGateBranches.LevelFor('main=block', '', 'none', '', TAtlasBuildGate.Warn);
  Assert.AreEqual<TAtlasBuildGate>(TAtlasBuildGate.Warn, mLevel.Gate);
  Assert.IsFalse(mLevel.ByBranch);
  mLevel := TAtlasGateBranches.LevelFor('main=block', '', 'git', '', TAtlasBuildGate.Warn);
  Assert.IsFalse(mLevel.ByBranch, 'abgehängter HEAD');
  // Keine Zuordnung: build.gate.
  mLevel := TAtlasGateBranches.LevelFor('', '', 'git', 'main', TAtlasBuildGate.Block);
  Assert.AreEqual<TAtlasBuildGate>(TAtlasBuildGate.Block, mLevel.Gate);
  Assert.IsFalse(mLevel.ByBranch);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasGateBranchesTests);

end.
