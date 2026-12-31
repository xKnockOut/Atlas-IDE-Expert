unit Atlas.IDE.BuildPipeline.Pipeline.Providers.Plan.Tests;

// Tests für die Entscheidungen der Build-Pipeline in der IDE (#528, #533):
// Ablehnung eines Auftrags, Quelltextdateien, Regel-IDs und Konfiguration
// für „Release prüfen“.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TAtlasBuildPipelinePlanTests = class
  public
    /// <summary>Ablehnung in fester Reihenfolge; nur Make, Build und Check werden gebaut.</summary>
    [Test]
    procedure RefusalInOrder;
    /// <summary>Quelltext sind .pas, .dpr und .dpk.</summary>
    [Test]
    procedure PascalFiles;
    /// <summary>Regel-IDs ohne Doppelte in der Reihenfolge des ersten Auftretens.</summary>
    [Test]
    procedure RulesUnique;
    /// <summary>Aktive Release-Konfiguration, sonst „Release“, sonst die erste Release-Konfiguration.</summary>
    [Test]
    procedure ConfigurationForCheck;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Build.Events,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Runner,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Plan,
  Atlas.IDE.BuildPipeline.Pipeline.Providers.Plan;

/// <summary>Der geprüfte Provider hinter seinem Vertrag.</summary>
function Decisions: IAtlasBuildPipelinePlan;
begin
  Result := TAtlasBuildPipelinePlan.Create;
end;

function IsFinal(AName: string): Boolean;
begin
  Result := SameText(AName, 'Final') or SameText(AName, 'Release');
end;

{ TAtlasBuildPipelinePlanTests }

procedure TAtlasBuildPipelinePlanTests.RefusalInOrder;
begin
  Assert.AreEqual(Ord(TAtlasBuildRefusal.None),
    Ord(Decisions.Refusal(False, False, False, TAtlasCompileKind.Build)));
  Assert.AreEqual(Ord(TAtlasBuildRefusal.Busy),
    Ord(Decisions.Refusal(True, True, True, TAtlasCompileKind.Clean)));
  Assert.AreEqual(Ord(TAtlasBuildRefusal.ForeignBuild),
    Ord(Decisions.Refusal(False, True, True, TAtlasCompileKind.Clean)));
  Assert.AreEqual(Ord(TAtlasBuildRefusal.Debugging),
    Ord(Decisions.Refusal(False, False, True, TAtlasCompileKind.Clean)));
  Assert.AreEqual(Ord(TAtlasBuildRefusal.Kind),
    Ord(Decisions.Refusal(False, False, False, TAtlasCompileKind.Clean)));
  Assert.AreEqual(Ord(TAtlasBuildRefusal.None),
    Ord(Decisions.Refusal(False, False, False, TAtlasCompileKind.Check)));
  Assert.AreEqual(Ord(TAtlasBuildRefusal.None),
    Ord(Decisions.Refusal(False, False, False, TAtlasCompileKind.Make)));
end;

procedure TAtlasBuildPipelinePlanTests.PascalFiles;
begin
  Assert.IsTrue(Decisions.IsPascalFile('C:\P\A.PAS'));
  Assert.IsTrue(Decisions.IsPascalFile('C:\P\App.dpr'));
  Assert.IsTrue(Decisions.IsPascalFile('C:\P\Pkg.dpk'));
  Assert.IsFalse(Decisions.IsPascalFile('C:\P\Main.dfm'));
end;

procedure TAtlasBuildPipelinePlanTests.RulesUnique;
var
  mRules: TArray<string>;
begin
  mRules := Decisions.UniqueRules(TArray<string>.Create('b', 'a', 'b', 'c', 'a'));
  Assert.AreEqual('b,a,c', string.Join(',', mRules));
  Assert.AreEqual(0, Integer(Length(Decisions.UniqueRules(nil))));
  mRules := nil;
end;

procedure TAtlasBuildPipelinePlanTests.ConfigurationForCheck;
var
  mConfigurations: TArray<string>;
begin
  mConfigurations := TArray<string>.Create('Debug', 'Final', 'Release');
  Assert.AreEqual('Final', Decisions.CheckConfiguration('Final', mConfigurations, 'Release', IsFinal),
    'aktive ist Release');
  Assert.AreEqual('Release', Decisions.CheckConfiguration('Debug', mConfigurations, 'Release',
    IsFinal), '„Release“ vor anderen');
  mConfigurations := TArray<string>.Create('Debug', 'Final');
  Assert.AreEqual('Final', Decisions.CheckConfiguration('Debug', mConfigurations, 'Release', IsFinal));
  mConfigurations := TArray<string>.Create('Debug');
  Assert.AreEqual('', Decisions.CheckConfiguration('Debug', mConfigurations, 'Release', IsFinal));
  mConfigurations := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBuildPipelinePlanTests);

end.
