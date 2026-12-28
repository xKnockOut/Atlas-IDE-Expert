unit Atlas.IDE.BuildPipeline.Pipeline.Hosting.GateOverride.Tests;

// Tests für die Texte des Dialogs „Build blockiert“ und seiner Vermerke (#2639): deutsch und englisch, ohne IDE.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TAtlasGateOverrideTextsTests = class
  public
    [TearDown]
    procedure BackToGerman;
    /// <summary>Befundarten mit Zahl, durch Komma getrennt; ohne Befunde nichts.</summary>
    [Test]
    procedure KindsListRulesWithTheirCount;
    /// <summary>Titel nennt die Zahl und wer blockiert hat; englisch mit eigenen Wörtern.</summary>
    [Test]
    procedure TitleNamesTheCountAndTheSource;
    /// <summary>Vermerk im Meldungsfenster: Projekt ohne Pfad und Endung, der Grund in Klammern.</summary>
    [Test]
    procedure NoteNamesTheProjectAndTheReason;
    /// <summary>Protokoll: Projekt, Quelle und Zahl, nie ein Grund (er kann Namen enthalten).</summary>
    [Test]
    procedure LogLineHasNoReason;
    /// <summary>Meldung zum Abbruch: ohne Frage mit dem Hinweis auf den zweiten Build binnen 10 s, mit Frage ohne,
    /// je mit Branch, wenn die Stufe daher kommt.</summary>
    [Test]
    procedure BlockedTextNamesTheWayOutOnlyWithoutQuestion;
    /// <summary>Die Meldungen der beiden Quellen unterscheiden sich im Namen und nennen den Branch.</summary>
    [Test]
    procedure BlockedTextNamesTheBranchOfTheLevel;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.GateBranches,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.GateOverride,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.GateOverride;

function Ask(ASource: TAtlasGateOverrideSource; ACount: Integer): TAtlasGateOverrideAsk;
begin
  Result := Default(TAtlasGateOverrideAsk);
  Result.Source := ASource;
  Result.Project.FileName := 'C:\Projekte\Kasse.dproj';
  Result.Count := ACount;
  Result.Kinds := [TAtlasProjectGateKind.Create('metric-method-length', 2),
    TAtlasProjectGateKind.Create('unused-uses', 1)];
end;

procedure TAtlasGateOverrideTextsTests.BackToGerman;
begin
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasGateOverrideTextsTests.KindsListRulesWithTheirCount;
begin
  Assert.AreEqual('metric-method-length (2), unused-uses (1)',
    TAtlasGateOverrideTexts.KindsText(Ask(TAtlasGateOverrideSource.Gate, 3).Kinds));
  Assert.AreEqual('', TAtlasGateOverrideTexts.KindsText(nil));
end;

procedure TAtlasGateOverrideTextsTests.TitleNamesTheCountAndTheSource;
begin
  Assert.AreEqual('Build blockiert · 3 Befund(e) vor dem Compile',
    TAtlasGateOverrideTexts.Title(Ask(TAtlasGateOverrideSource.Gate, 3)));
  Assert.AreEqual('Build blockiert · 2 Befund(e) des Release-Wächters',
    TAtlasGateOverrideTexts.Title(Ask(TAtlasGateOverrideSource.Release, 2)));
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('Build blocked · 3 finding(s) before the compile',
    TAtlasGateOverrideTexts.Title(Ask(TAtlasGateOverrideSource.Gate, 3)));
end;

procedure TAtlasGateOverrideTextsTests.NoteNamesTheProjectAndTheReason;
begin
  Assert.AreEqual('Build Kasse übersteuert (Grund: Probe für den Absturz beim Speichern)',
    TAtlasGateOverrideTexts.Note('C:\Projekte\Kasse.dproj', 'Probe für den Absturz beim Speichern'));
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('Build Kasse overridden (reason: Notfall)',
    TAtlasGateOverrideTexts.Note('C:/Projekte/Kasse.dproj', 'Notfall'));
end;

procedure TAtlasGateOverrideTextsTests.LogLineHasNoReason;
begin
  Assert.AreEqual('Build blockiert und einmal übersteuert: Kasse (Prüfung vor dem Compile, 3 Befund(e))',
    TAtlasGateOverrideTexts.LogLine(Ask(TAtlasGateOverrideSource.Gate, 3)));
  Assert.AreEqual('Build blockiert und einmal übersteuert: Kasse (Release-Wächter, 2 Befund(e))',
    TAtlasGateOverrideTexts.LogLine(Ask(TAtlasGateOverrideSource.Release, 2)));
end;

procedure TAtlasGateOverrideTextsTests.BlockedTextNamesTheWayOutOnlyWithoutQuestion;
begin
  Assert.AreEqual(
    'Prüfung vor dem Compile: Compile abgebrochen (build.gate = block). Ein zweiter Compile ohne Änderung binnen ' +
    '10 s läuft trotzdem.',
    TAtlasGateOverrideTexts.BlockedText(TAtlasGateOverrideSource.Gate, Default(TAtlasGateLevel), False));
  Assert.AreEqual('Prüfung vor dem Compile: Compile abgebrochen (build.gate = block).',
    TAtlasGateOverrideTexts.BlockedText(TAtlasGateOverrideSource.Gate, Default(TAtlasGateLevel), True));
  Assert.AreEqual('Release-Wächter: Build abgebrochen (build.gate = block).',
    TAtlasGateOverrideTexts.BlockedText(TAtlasGateOverrideSource.Release, Default(TAtlasGateLevel), True));
  Assert.AreEqual('Release-Wächter: Build abgebrochen (build.gate = block). Ein zweiter Build binnen 10 s läuft ' +
    'trotzdem.', TAtlasGateOverrideTexts.BlockedText(TAtlasGateOverrideSource.Release,
    Default(TAtlasGateLevel), False));
end;

procedure TAtlasGateOverrideTextsTests.BlockedTextNamesTheBranchOfTheLevel;
var
  mLevel: TAtlasGateLevel;
begin
  mLevel := Default(TAtlasGateLevel);
  mLevel.Branch := 'release/2.5';
  Assert.IsTrue(mLevel.ByBranch);
  Assert.AreEqual('Release-Wächter: Build abgebrochen (build.gate = block für Branch release/2.5).',
    TAtlasGateOverrideTexts.BlockedText(TAtlasGateOverrideSource.Release, mLevel, True));
  Assert.AreEqual('Prüfung vor dem Compile: Compile abgebrochen (build.gate = block für Branch release/2.5).',
    TAtlasGateOverrideTexts.BlockedText(TAtlasGateOverrideSource.Gate, mLevel, True));
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('Check before compiling: compile cancelled (build.gate = block for branch release/2.5).',
    TAtlasGateOverrideTexts.BlockedText(TAtlasGateOverrideSource.Gate, mLevel, True));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasGateOverrideTextsTests);

end.
