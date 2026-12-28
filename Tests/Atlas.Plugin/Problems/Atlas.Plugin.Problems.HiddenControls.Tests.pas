unit Atlas.Plugin.Problems.HiddenControls.Tests;

// Wirkung ausgeblendeter Elemente der Leiste im Fenster „Atlas-Prüfung“ (#3541): Ein ausgeblendeter Filter filtert
// nicht (Art wieder an, alle Kategorien, kein Textfilter, Quelle „Atlas und IDE“); Bereich und Rest bleiben.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasProblemsHiddenControlsTests = class
  public
    [Test]
    procedure KindIdsMatchTheBar;
    [Test]
    procedure HiddenFiltersAreNeutral;
    [Test]
    procedure VisibleFiltersStay;
    /// <summary>Ausgeblendet gilt „Nur neu“ nicht, auch wenn der Schalter an ist.</summary>
    [Test]
    procedure NewCodeNeedsItsSwitch;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Problems.Findings,
  Atlas.Plugin.Problems.NewCode,
  Atlas.Plugin.Settings.ProblemsBar,
  Atlas.Plugin.Problems.HiddenControls;

function Narrow: TAtlasFindingFilter;
begin
  Result := TAtlasFindingFilter.Create;
  Result.Kinds := [TAtlasFindingKind.Error];
  Result.OneCategory := True;
  Result.Category := TAtlasFindingCategory.Bug;
  Result.Text := 'except';
  Result.Origin := TAtlasFindingOrigin.IdeOnly;
  Result.Scope := TAtlasFindingScope.CurrentFile;
  Result.NewCode := TAtlasNewCodeLines.Create(Default(TAtlasChangedAnswer));
end;

/// <summary>Arten der Menge in Aufzählungsreihenfolge, durch Leerzeichen getrennt.</summary>
function KindsText(AKinds: TAtlasFindingKinds): string;
const
  cNames: array[TAtlasFindingKind] of string = ('Error', 'Warning', 'Info');
var
  mKind: TAtlasFindingKind;
begin
  Result := '';
  for mKind := Low(TAtlasFindingKind) to High(TAtlasFindingKind) do
  begin
    if mKind in AKinds then
    begin
      Result := Trim(Result + ' ' + cNames[mKind]);
    end;
  end;
end;

{ TAtlasProblemsHiddenControlsTests }

procedure TAtlasProblemsHiddenControlsTests.KindIdsMatchTheBar;
begin
  Assert.AreEqual(TAtlasProblemsBar.cError, TAtlasProblemsHiddenControls.KindId(TAtlasFindingKind.Error));
  Assert.AreEqual(TAtlasProblemsBar.cWarning, TAtlasProblemsHiddenControls.KindId(TAtlasFindingKind.Warning));
  Assert.AreEqual(TAtlasProblemsBar.cInfo, TAtlasProblemsHiddenControls.KindId(TAtlasFindingKind.Info));
end;

procedure TAtlasProblemsHiddenControlsTests.HiddenFiltersAreNeutral;
var
  mFilter: TAtlasFindingFilter;
begin
  mFilter := TAtlasProblemsHiddenControls.Effective(Narrow,
    TAtlasProblemsBar.Parse('scope,newCode,warning,info,category,filter,source'));
  Assert.AreEqual('Error Warning Info', KindsText(mFilter.Kinds));
  Assert.IsFalse(mFilter.OneCategory);
  Assert.AreEqual('', mFilter.Text);
  Assert.AreEqual(Ord(TAtlasFindingOrigin.All), Ord(mFilter.Origin));
  Assert.IsTrue(mFilter.NewCode = nil, '„Nur neu“ filtert nicht');
  Assert.AreEqual(Ord(TAtlasFindingScope.CurrentFile), Ord(mFilter.Scope), 'ausgeblendeter Bereich bleibt, wie er ist');
end;

procedure TAtlasProblemsHiddenControlsTests.VisibleFiltersStay;
var
  mFilter: TAtlasFindingFilter;
begin
  mFilter := TAtlasProblemsHiddenControls.Effective(Narrow, TAtlasProblemsBar.Parse('live,status'));
  Assert.AreEqual('Error', KindsText(mFilter.Kinds));
  Assert.IsTrue(mFilter.OneCategory);
  Assert.AreEqual('except', mFilter.Text);
  Assert.AreEqual(Ord(TAtlasFindingOrigin.IdeOnly), Ord(mFilter.Origin));
  Assert.IsTrue(mFilter.NewCode <> nil);
end;

procedure TAtlasProblemsHiddenControlsTests.NewCodeNeedsItsSwitch;
begin
  Assert.IsTrue(TAtlasProblemsHiddenControls.NewCodeOn(True, ''));
  Assert.IsTrue(TAtlasProblemsHiddenControls.NewCodeOn(True, 'scope,status'));
  Assert.IsFalse(TAtlasProblemsHiddenControls.NewCodeOn(True, 'scope,newCode'));
  Assert.IsFalse(TAtlasProblemsHiddenControls.NewCodeOn(False, ''));
end;

end.
