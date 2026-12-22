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
    /// <summary>Ohne Regeln und mit co-change-missing = off wird die Versionsverwaltung nicht gefragt.</summary>
    [Test]
    procedure NothingToCheckAsksNoVersionControl;
    /// <summary>Ohne Arbeitskopie: keine Befunde, aber der Grund.</summary>
    [Test]
    procedure NoWorkingCopyGivesTheReason;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Findings.Output,
  Atlas.Tests.VcsChangesFake,
  Core.CoChange,
  Core.VersionControlChanges;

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
  mRule: TCoChangeRule;
  mSetting: TRuleSetting;
begin
  mRule := Default(TCoChangeRule);
  mRule.When := 'README.md';
  mRule.Partners := ['README_DE.md'];
  Result := TServerSettings.Default;
  Result.CoChange := [mRule];
  mSetting := Default(TRuleSetting);
  mSetting.Id := 'co-change-missing';
  mSetting.Severity := ASeverity;
  Result.Rules := [mSetting];
end;

/// <summary>Befunde zu den geänderten Dateien ANames unter Root.</summary>
function FindingsOf(const ANames: TArray<string>): TArray<TCheckedFile>;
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
    Result := TCoreCoChange.Uncommitted(mStub, ReadmeSettings(TRuleSeverity.Error), Root);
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
    TCoreCoChange.Uncommitted(mStub, ReadmeSettings(TRuleSeverity.Warning), Root);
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
    TCoreCoChange.Uncommitted(mStub, ReadmeSettings(TRuleSeverity.Warning), Root);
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

procedure TCoreCoChangeTests.NothingToCheckAsksNoVersionControl;
var
  mAccess: TCoreVcsAccess;
  mFiles: TArray<TCheckedFile>;
  mError: string;
begin
  // Der leere Zugang ließe jede Frage an die Versionsverwaltung scheitern.
  mAccess := Default(TCoreVcsAccess);
  Assert.IsTrue(TCoreCoChange.Run(mAccess, TServerSettings.Default, Root, mFiles, mError), 'ohne Regeln');
  Assert.AreEqual('', mError);
  Assert.AreEqual(0, Integer(Length(mFiles)));
  Assert.IsTrue(TCoreCoChange.Run(mAccess, ReadmeSettings(TRuleSeverity.Off), Root, mFiles, mError), 'Regel aus');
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
  Assert.IsFalse(TCoreCoChange.Run(mAccess, mSettings, Root, mFiles, mError));
  Assert.AreNotEqual('', mError);
  Assert.AreEqual(0, Integer(Length(mFiles)));
end;

initialization
  TDUnitX.RegisterTestFixture(TCoreCoChangeTests);

end.
