unit Core.Workspace.IndexGaps.Tests;

// Gründe fehlender Units im Index (#2993): index.exclude gilt auch für Units, die nur eine uses-Liste erreicht, und die
// Probe trennt „ausgeschlossen“, „nur als .dcu vorhanden“ und „auf keinem Pfad“.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Gaps,
  Atlas.Common.Projects.UnitResolver;

type
  [TestFixture]
  TCoreIndexGapsTests = class
  private
    FResolver: TUnitResolver;
    FExisting: TArray<string>;
    function NewResolver(const ANamespaces: TArray<string>): TUnitResolver;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure FirstMatchingPatternIsReported;
    [Test]
    procedure WithoutPatternsTheResolverIsUnchanged;
    /// <summary>Eine Datei, die ein Muster trifft, gilt als nicht gefunden; sonst bleibt sie.</summary>
    [Test]
    procedure ExcludedFileIsNotResolved;
    /// <summary>Projektdateien bleiben auch unter einem Muster erhalten.</summary>
    [Test]
    procedure ProjectFilesAreNeverExcluded;
    [Test]
    procedure ProbeNamesTheExcludingPattern;
    [Test]
    procedure ProbeFindsCompiledOnlyUnits;
    [Test]
    procedure ProbeFallsBackToNotOnPaths;
    /// <summary>Resolver.CompiledUnit sucht wie Resolve mit Namespaces, nur nach .dcu.</summary>
    [Test]
    procedure CompiledUnitUsesNamespaces;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Common.Projects.Contract,
  Core.Workspace.IndexGaps;

/// <summary>Endet der Pfad (Trenner vereinheitlicht, klein) auf eine der vorhandenen Dateien?</summary>
function ExistsIn(const AFiles: TArray<string>; const AFileName: string): Boolean;
var
  mPath, mFile: string;
begin
  mPath := LowerCase(StringReplace(AFileName, '\', '/', [rfReplaceAll]));
  Result := False;
  for mFile in AFiles do
  begin
    Result := Result or EndsStr(mFile, mPath);
  end;
end;

{ TCoreIndexGapsTests }

procedure TCoreIndexGapsTests.Setup;
begin
  FExisting := ['/lib/legacy/legacyunit.pas', '/lib/good/goodunit.pas', '/lib/good/vcl.forms.dcu',
    '/lib/good/vendor.dcu'];
  FResolver := NewResolver(['Vcl']);
end;

procedure TCoreIndexGapsTests.TearDown;
begin
  FResolver.Free;
  FExisting := nil;
end;

function TCoreIndexGapsTests.NewResolver(const ANamespaces: TArray<string>): TUnitResolver;
var
  mProject: TProjectInfo;
  mExisting: TArray<string>;
begin
  mProject := Default(TProjectInfo);
  mProject.Namespaces := ANamespaces;
  mExisting := FExisting;
  Result := TUnitResolver.Create(mProject, ['/lib/Legacy', '/lib/Good'],
    function(AFileName: string): Boolean
    begin
      Result := ExistsIn(mExisting, AFileName);
    end);
end;

procedure TCoreIndexGapsTests.FirstMatchingPatternIsReported;
begin
  Assert.AreEqual('**/Legacy/**', TCoreIndexGaps.ExcludingPattern(['**/Test/**', '**/Legacy/**', '*'],
    '/lib/Legacy/LegacyUnit.pas'));
  Assert.AreEqual('', TCoreIndexGaps.ExcludingPattern(['**/Test/**'], '/lib/Good/GoodUnit.pas'));
  Assert.AreEqual('', TCoreIndexGaps.ExcludingPattern(nil, '/lib/Good/GoodUnit.pas'));
end;

procedure TCoreIndexGapsTests.WithoutPatternsTheResolverIsUnchanged;
var
  mResolve: TUnitFileResolver;
begin
  mResolve := TCoreIndexGaps.ResolverOf(FResolver, nil, nil);
  Assert.AreNotEqual('', mResolve('LegacyUnit'));
  Assert.AreEqual(FResolver.Resolve('LegacyUnit'), mResolve('LegacyUnit'));
  Assert.AreEqual('', mResolve('Nowhere'));
end;

procedure TCoreIndexGapsTests.ExcludedFileIsNotResolved;
var
  mResolve: TUnitFileResolver;
begin
  mResolve := TCoreIndexGaps.ResolverOf(FResolver, ['**/Legacy/**'], nil);
  Assert.AreEqual('', mResolve('LegacyUnit'));
  Assert.AreNotEqual('', mResolve('GoodUnit'), 'andere Ordner bleiben');
end;

procedure TCoreIndexGapsTests.ProjectFilesAreNeverExcluded;
var
  mResolve: TUnitFileResolver;
  mFile: string;
begin
  mFile := FResolver.Resolve('LegacyUnit');
  mResolve := TCoreIndexGaps.ResolverOf(FResolver, ['**/Legacy/**'], [UpperCase(mFile)]);
  Assert.AreEqual(mFile, mResolve('LegacyUnit'));
end;

procedure TCoreIndexGapsTests.ProbeNamesTheExcludingPattern;
var
  mGap: TIndexGap;
begin
  mGap := TCoreIndexGaps.ProbeOf(FResolver, ['**/Legacy/**'])('LegacyUnit');
  Assert.AreEqual<TIndexGapReason>(TIndexGapReason.Excluded, mGap.Reason);
  Assert.AreEqual('**/Legacy/**', mGap.Detail);
  Assert.AreEqual('LegacyUnit', mGap.UnitName);
end;

procedure TCoreIndexGapsTests.ProbeFindsCompiledOnlyUnits;
var
  mGap: TIndexGap;
begin
  mGap := TCoreIndexGaps.ProbeOf(FResolver, nil)('Vendor');
  Assert.AreEqual<TIndexGapReason>(TIndexGapReason.CompiledOnly, mGap.Reason);
  Assert.AreEqual('.dcu', mGap.Detail);
  mGap := TCoreIndexGaps.ProbeOf(FResolver, nil)('Forms');
  Assert.AreEqual<TIndexGapReason>(TIndexGapReason.CompiledOnly, mGap.Reason, 'Namespace Vcl');
end;

procedure TCoreIndexGapsTests.ProbeFallsBackToNotOnPaths;
var
  mGap: TIndexGap;
begin
  mGap := TCoreIndexGaps.ProbeOf(FResolver, ['**/Legacy/**'])('Nowhere');
  Assert.AreEqual<TIndexGapReason>(TIndexGapReason.NotOnPaths, mGap.Reason);
  Assert.AreEqual('', mGap.Detail);
end;

procedure TCoreIndexGapsTests.CompiledUnitUsesNamespaces;
var
  mPlain: TUnitResolver;
begin
  Assert.AreNotEqual('', FResolver.CompiledUnit('Forms'));
  Assert.AreEqual('', FResolver.CompiledUnit('Nowhere'));
  Assert.AreEqual('', FResolver.CompiledUnit(''));
  mPlain := NewResolver(nil);
  try
    Assert.AreEqual('', mPlain.CompiledUnit('Forms'), 'ohne Namespace kein Treffer');
    Assert.AreNotEqual('', mPlain.CompiledUnit('Vendor'));
  finally
    mPlain.Free;
  end;
end;

end.
