unit Core.CoChange.Tests;

// Begleitänderungen (coChange, #3921) der nicht eingecheckten Änderungen: womit verglichen wird, welche Befunde aus den
// Regeln entstehen, wann die Versionsverwaltung gar nicht erst gefragt wird und was ohne Arbeitskopie herauskommt. Ein
// nachgestelltes TVcsChanges ersetzt git und svn.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TCoreCoChangeTests = class
  public
    /// <summary>Verglichen wird mit dem letzten Commit, samt neuer Dateien, ohne geänderte Zeilen.</summary>
    [Test]
    procedure ComparesUncommittedFilesWithHead;
    /// <summary>SVN: Vorgabebasis, damit die Dateien aus svn status kommen.</summary>
    [Test]
    procedure SvnUsesItsDefaultBase;
    /// <summary>Fehlt der Partner, entsteht der Befund an der geänderten Datei.</summary>
    [Test]
    procedure MissingPartnerIsReported;
    /// <summary>Ist der Partner mitgeändert, gibt es keinen Befund.</summary>
    [Test]
    procedure ChangedPartnerIsQuiet;
    /// <summary>Ein im Editor geänderter, noch nicht gespeicherter Partner zählt als mitgeändert (#4320).</summary>
    [Test]
    procedure UnsavedPartnerIsQuiet;
    /// <summary>Ist dieselbe Datei geändert und ungespeichert, auch anders geschrieben, gibt es einen Befund, nicht
    /// zwei (#4320).</summary>
    [Test]
    procedure UnsavedAndChangedFileCountsOnce;
    /// <summary>Ohne Regeln und mit co-change-missing = off wird die Versionsverwaltung nicht gefragt.</summary>
    [Test]
    procedure NothingToCheckAsksNoVersionControl;
    /// <summary>Ohne Arbeitskopie: keine Befunde, aber der Grund.</summary>
    [Test]
    procedure NoWorkingCopyGivesTheReason;
    /// <summary>Ein Lauf ohne Regeln, mit Regel off oder mit --rules ohne co-change-missing braucht keinen Abgleich
    /// und keinen Hinweis dazu.</summary>
    [Test]
    procedure WantedHonoursSettingsAndFilter;
    /// <summary>AddTo: angehängt an die geprüfte Datei (mit Fingerabdruck), neuer Eintrag nur im geprüften Ordner und
    /// nicht bei einer einzelnen Datei.</summary>
    [Test]
    procedure AddToStaysInTheTarget;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Findings.Contract.Baseline,
  Atlas.Common.Severity.Contract,
  Atlas.Common.Findings.Filter,
  Atlas.Common.Findings.Output,
  Atlas.Tests.VcsChangesFake,
  Core.CoChange,
  Core.VersionControlChanges,
  Atlas.Common.History.Internals.CoChange.Settings;

function Root: string;
begin
  Result := TPath.Combine(TPath.GetTempPath, 'corecochange3921');
end;

function InRoot(const AName: string): string;
begin
  Result := TPath.Combine(Root, AName);
end;

/// <summary>Einstellungen mit der Regel README.md ⇒ README_DE.md und dem Schweregrad ASeverity der Regel.</summary>
function ReadmeSettings(ASeverity: TRuleSeverity): TServerSettings;
var
  mCoChange: TCoChangeSettings;
  mRule: TCoChangeRule;
  mSetting: TRuleSetting;
begin
  mRule := Default(TCoChangeRule);
  mRule.When := 'README.md';
  mRule.Partners := ['README_DE.md'];
  Result := TServerSettings.Default;
  mCoChange := TCoChangeSettings.From(Result);
  mCoChange.Rules := [mRule];
  mCoChange.StoreIn(Result);
  mSetting := Default(TRuleSetting);
  mSetting.Id := 'co-change-missing';
  mSetting.Severity := ASeverity;
  Result.Rules := [mSetting];
end;

/// <summary>Befunde zu den geänderten Dateien ANames unter Root und den ungespeicherten AUnsaved (volle
/// Pfade).</summary>
function FindingsOf(const ANames: TArray<string>; const AUnsaved: TArray<string> = nil): TArray<TCheckedFile>;
var
  mStub: TVcsChangesFake;
  mFiles: TArray<string>;
  mName: string;
begin
  mFiles := nil;
  for mName in ANames do
  begin
    mFiles := mFiles + [InRoot(mName)];
  end;
  mStub := TVcsChangesFake.Create(False);
  try
    mStub.SetChanges(Root, mFiles, nil);
    Result := TCoreCoChange.Uncommitted(mStub, ReadmeSettings(TRuleSeverity.Error), Root, AUnsaved);
  finally
    mStub.Free;
  end;
end;

{ TCoreCoChangeTests }

procedure TCoreCoChangeTests.ComparesUncommittedFilesWithHead;
var
  mStub: TVcsChangesFake;
begin
  mStub := TVcsChangesFake.Create(False);
  try
    TCoreCoChange.Uncommitted(mStub, ReadmeSettings(TRuleSeverity.Warning), Root, nil);
    Assert.AreEqual('HEAD', mStub.LoadedRef);
    Assert.IsFalse(mStub.LoadedMergeBase, 'keine Abzweigung');
    Assert.IsFalse(mStub.LoadedDefaultBase);
    Assert.IsTrue(mStub.LoadedUncommitted, 'auch neue Dateien');
    Assert.IsFalse(mStub.LoadedLines, 'Zeilen braucht der Abgleich nicht');
  finally
    mStub.Free;
  end;
end;

procedure TCoreCoChangeTests.SvnUsesItsDefaultBase;
var
  mStub: TVcsChangesFake;
begin
  mStub := TVcsChangesFake.Create(True);
  try
    TCoreCoChange.Uncommitted(mStub, ReadmeSettings(TRuleSeverity.Warning), Root, nil);
    Assert.AreEqual('BASE', mStub.LoadedRef);
    Assert.IsTrue(mStub.LoadedDefaultBase);
  finally
    mStub.Free;
  end;
end;

procedure TCoreCoChangeTests.MissingPartnerIsReported;
var
  mFiles: TArray<TCheckedFile>;
begin
  mFiles := FindingsOf(['README.md', 'A.pas']);
  Assert.AreEqual(1, Integer(Length(mFiles)));
  Assert.AreEqual(InRoot('README.md'), mFiles[0].FullPath);
  Assert.AreEqual('co-change-missing', mFiles[0].Findings[0].RuleId);
  Assert.AreEqual<TRuleSeverity>(TRuleSeverity.Error, mFiles[0].Findings[0].Severity, 'Schweregrad aus rules');
end;

procedure TCoreCoChangeTests.ChangedPartnerIsQuiet;
begin
  Assert.AreEqual(0, Integer(Length(FindingsOf(['README.md', 'README_DE.md']))));
end;

procedure TCoreCoChangeTests.UnsavedPartnerIsQuiet;
begin
  Assert.AreEqual(0, Integer(Length(FindingsOf(['README.md'], [InRoot('README_DE.md')]))), 'Partner ungespeichert');
  Assert.AreEqual(1, Integer(Length(FindingsOf(nil, [InRoot('README.md')]))), 'nur A im Editor geändert');
  Assert.AreEqual(0, Integer(Length(FindingsOf(nil, [TPath.Combine(TPath.GetTempPath, 'README.md')]))),
    'außerhalb des Projekts');
end;

procedure TCoreCoChangeTests.UnsavedAndChangedFileCountsOnce;
var
  mFiles: TArray<TCheckedFile>;
begin
  mFiles := FindingsOf(['README.md'], [InRoot('README.md'), InRoot('readme.MD')]);
  Assert.AreEqual(1, Integer(Length(mFiles)));
  Assert.AreEqual(1, Integer(Length(mFiles[0].Findings)));
end;

procedure TCoreCoChangeTests.NothingToCheckAsksNoVersionControl;
var
  mAccess: TCoreVcsAccess;
  mFiles: TArray<TCheckedFile>;
  mError: string;
begin
  // Der leere Zugang ließe jede Frage an die Versionsverwaltung scheitern.
  mAccess := Default(TCoreVcsAccess);
  Assert.IsTrue(TCoreCoChange.Run(mAccess, TServerSettings.Default, Root, nil, mFiles, mError), 'ohne Regeln');
  Assert.AreEqual('', mError);
  Assert.AreEqual(0, Integer(Length(mFiles)));
  Assert.IsTrue(TCoreCoChange.Run(mAccess, ReadmeSettings(TRuleSeverity.Off), Root, nil, mFiles, mError), 'Regel aus');
  Assert.AreEqual('', mError);
end;

procedure TCoreCoChangeTests.NoWorkingCopyGivesTheReason;
var
  mAccess: TCoreVcsAccess;
  mSettings: TServerSettings;
  mFiles: TArray<TCheckedFile>;
  mError: string;
begin
  mAccess := Default(TCoreVcsAccess);
  mSettings := ReadmeSettings(TRuleSeverity.Warning);
  mSettings.VcsProvider := 'off';
  Assert.IsFalse(TCoreCoChange.Run(mAccess, mSettings, Root, nil, mFiles, mError));
  Assert.AreNotEqual('', mError);
  Assert.AreEqual(0, Integer(Length(mFiles)));
end;

procedure TCoreCoChangeTests.WantedHonoursSettingsAndFilter;
var
  mFilter: TFindingFilter;
begin
  mFilter := Default(TFindingFilter);
  Assert.IsTrue(TCoreCoChange.Wanted(ReadmeSettings(TRuleSeverity.Warning), mFilter));
  Assert.IsFalse(TCoreCoChange.Wanted(TServerSettings.Default, mFilter), 'ohne Regeln');
  Assert.IsFalse(TCoreCoChange.Wanted(ReadmeSettings(TRuleSeverity.Off), mFilter), 'Regel aus');
  mFilter.Rules := TArray<string>.Create('empty-except');
  Assert.IsFalse(TCoreCoChange.Wanted(ReadmeSettings(TRuleSeverity.Warning), mFilter), '--rules');
end;

procedure TCoreCoChangeTests.AddToStaysInTheTarget;
var
  mScope: TCoChangeScope;
  mChecked: TCheckedFile;
  mFound, mFiles: TArray<TCheckedFile>;
begin
  mFound := FindingsOf(['README.md']);
  mScope := Default(TCoChangeScope);
  mScope.Root := Root;
  mScope.WithMarks := True;
  mScope.State := TBaselineState.New;
  mChecked := Default(TCheckedFile);
  mChecked.Path := 'README.md';
  mChecked.FullPath := InRoot('README.md');
  mFiles := TCoreCoChange.AddTo([mChecked], mFound, mScope);
  Assert.AreEqual(1, Integer(Length(mFiles)), 'angehängt');
  Assert.AreEqual(1, Integer(Length(mFiles[0].Findings)));
  Assert.AreEqual(1, Integer(Length(mFiles[0].Marks)));
  Assert.AreEqual<TBaselineState>(TBaselineState.New, mFiles[0].Marks[0].State);
  mFiles := TCoreCoChange.AddTo(nil, mFound, mScope);
  Assert.AreEqual(1, Integer(Length(mFiles)), 'neuer Eintrag');
  Assert.AreEqual('README.md', mFiles[0].Path);
  mScope.SingleFile := True;
  Assert.AreEqual(0, Integer(Length(TCoreCoChange.AddTo(nil, mFound, mScope))), 'andere einzelne Datei geprüft');
  mScope.SingleFile := False;
  mScope.Root := InRoot('Sub');
  Assert.AreEqual(0, Integer(Length(TCoreCoChange.AddTo(nil, mFound, mScope))), 'außerhalb des Prüfziels');
end;

initialization
  TDUnitX.RegisterTestFixture(TCoreCoChangeTests);

end.
