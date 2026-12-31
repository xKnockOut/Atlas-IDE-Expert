/// <summary>Tests der Vorschläge für Arbeitskopien über den Vertrag.</summary>
unit Atlas.IDE.Tracker.Issues.Providers.PathSuggestions.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Vertrag, wie die Seite ihn nutzt.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TTrackerPathSuggesterTests = class
  public
    /// <summary>Liste „Wieder öffnen“ und "owner/repo" lesen.</summary>
    [Test]
    procedure RecentEntriesAndOwnerRepo;
    /// <summary>Ohne Arbeitskopie meldet „Prüfen“ den Ordner und die Art None; gesucht wird nichts.</summary>
    [Test]
    procedure WithoutWorkingCopyNothingIsFound;
  end;

implementation

uses
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Paths,
  Atlas.IDE.Tracker.Issues.Contract.Projects,
  Atlas.IDE.Tracker.Issues.Providers.PathSuggestions;

/// <summary>Vorschläge über den Vertrag, wie die Seite sie nutzt.</summary>
function Suggestions: IAtlasTrackerPathSuggestions;
begin
  Result := TAtlasTrackerPathSuggester.Create;
end;

/// <summary>Keine Versionsverwaltung.</summary>
function NoVcs: TAtlasTrackerVcsLookup;
begin
  Result :=
    function(const AFolder: string): IAtlasVersionControl
    begin
      Result := nil;
    end;
end;

procedure TTrackerPathSuggesterTests.RecentEntriesAndOwnerRepo;
begin
  Assert.AreEqual('C:\A\A.dproj', Suggestions.RecentProjectOf('1,''C:\A\A.dproj'''));
  Assert.IsTrue(Suggestions.IsOwnerRepo('firma/kasse'));
  Assert.IsFalse(Suggestions.IsOwnerRepo('KASSE'));
end;

procedure TTrackerPathSuggesterTests.WithoutWorkingCopyNothingIsFound;
var
  mState: TAtlasTrackerPathState;
  mFound: TArray<TAtlasTrackerPathSuggestion>;
begin
  mState := Suggestions.Check('/gibt/es/nicht', NoVcs());
  Assert.AreEqual('/gibt/es/nicht', mState.Folder);
  Assert.IsTrue(mState.Kind = TAtlasVcsKind.None);
  mFound := nil;
  Suggestions.Search(Default(TAtlasTrackerProjectMapping), nil, NoVcs(), mFound);
  Assert.AreEqual(0, Integer(Length(mFound)));
end;

initialization
  TDUnitX.RegisterTestFixture(TTrackerPathSuggesterTests);

end.
