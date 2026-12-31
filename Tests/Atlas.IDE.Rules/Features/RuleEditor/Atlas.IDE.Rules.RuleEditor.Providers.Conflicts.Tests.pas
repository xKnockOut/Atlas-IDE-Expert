unit Atlas.IDE.Rules.RuleEditor.Providers.Conflicts.Tests;

// Tests der Widersprüche mit Einstellungen samt Ablage der ignorierten (#2612).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Rules')]
  TAtlasRuleConflictProviderTests = class
  private
    FFolder: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure FindsTheConflictWithTheSetting;
    [Test]
    procedure IgnoredConflictIsGoneOnlyForThatFile;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Plugin.Files.DataFile,
  Atlas.IDE.Rules.RuleEditor.Contract,
  Atlas.IDE.Rules.RuleEditor.Providers.Conflicts;

const
  cProject = 'C:\Projekte\App\atlas.json';
  cGlobal = 'C:\Atlas\settings.json';

/// <summary>Eingeschaltete Regel method-order mit placement = grouped.</summary>
function MethodOrder: TAtlasRuleRow;
begin
  Result := Default(TAtlasRuleRow);
  Result.Id := 'method-order';
  Result.DefaultSeverity := 'warning';
  SetLength(Result.Options, 1);
  Result.Options[0].Name := 'placement';
  Result.Options[0].ValueJson := '"grouped"';
end;

/// <summary>Die Einstellung editor.methodPlacement steht auf "alphabetical".</summary>
function Alphabetical(const AKey: string; out AValue: string): Boolean;
begin
  AValue := 'alphabetical';
  Result := AKey = 'editor.methodPlacement';
end;

{ TAtlasRuleConflictProviderTests }

procedure TAtlasRuleConflictProviderTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasRuleConflicts' + TGUID.NewGuid.ToString);
end;

procedure TAtlasRuleConflictProviderTests.TearDown;
begin
  // Der Ordner entsteht erst mit dem ersten übergangenen Konflikt.
  if TDirectory.Exists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  TAtlasDataFile.ForgetReports;
  FFolder := '';
end;

procedure TAtlasRuleConflictProviderTests.FindsTheConflictWithTheSetting;
var
  mConflicts: IAtlasRuleConflicts;
  mFound: TAtlasRuleConflict;
begin
  mConflicts := TAtlasRuleConflictProvider.Create(FFolder);
  mFound := mConflicts.Find(MethodOrder, cProject, Alphabetical);
  Assert.IsTrue(mFound.Present);
  Assert.AreEqual('method-order.placement', mFound.Id);
  Assert.AreEqual('alphabetical', mFound.SuggestedText);
end;

procedure TAtlasRuleConflictProviderTests.IgnoredConflictIsGoneOnlyForThatFile;
var
  mConflicts: IAtlasRuleConflicts;
begin
  mConflicts := TAtlasRuleConflictProvider.Create(FFolder);
  Assert.IsTrue(mConflicts.Ignore(mConflicts.Find(MethodOrder, cProject, Alphabetical), cProject), 'gemerkt');
  Assert.IsFalse(mConflicts.Find(MethodOrder, cProject, Alphabetical).Present, 'diese Datei');
  Assert.IsTrue(mConflicts.Find(MethodOrder, cGlobal, Alphabetical).Present, 'andere Datei');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasRuleConflictProviderTests);

end.
