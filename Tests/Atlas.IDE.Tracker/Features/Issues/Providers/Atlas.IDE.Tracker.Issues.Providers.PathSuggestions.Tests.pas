unit Atlas.IDE.Tracker.Issues.Providers.PathSuggestions.Tests;

// Vorschläge für Arbeitskopien über den Vertrag: Funde sammeln und Repositorys mit passendem origin.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TTrackerPathSuggesterTests = class
  public
    /// <summary>Schon hinterlegte und schon gefundene Ordner kommen nicht noch einmal.</summary>
    [Test]
    procedure KnownFoldersAreSkipped;
    /// <summary>Nur ein Repository mit passendem origin wird vorgeschlagen, mit der Adresse als Beleg.</summary>
    [Test]
    procedure OriginMustMatchRepository;
    /// <summary>Gruppe, Liste „Wieder öffnen“ und "owner/repo" lesen.</summary>
    [Test]
    procedure ProjectsAndRecentEntries;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.IDE.Tracker.Issues.Contract.Paths,
  Atlas.IDE.Tracker.Issues.Providers.PathSuggestions;

/// <summary>Vorschläge über den Vertrag, wie die Seite sie nutzt.</summary>
function Suggestions: IAtlasTrackerPathSuggestions;
begin
  Result := TAtlasTrackerPathSuggester.Create;
end;

procedure TTrackerPathSuggesterTests.KnownFoldersAreSkipped;
var
  mList: TArray<TAtlasTrackerPathSuggestion>;
begin
  mList := nil;
  Suggestions.Add(mList, 'C:\A\', 'git', TAtlasTrackerPathReason.Project, 'A.dproj', ['C:\B']);
  Suggestions.Add(mList, 'c:\a', 'git', TAtlasTrackerPathReason.Group, 'G.groupproj', ['C:\B']);
  Suggestions.Add(mList, 'C:\B', 'git', TAtlasTrackerPathReason.Group, 'G.groupproj', ['C:\B']);
  Assert.AreEqual(1, Integer(Length(mList)));
  Assert.AreEqual('C:\A', mList[0].Folder);
  Assert.AreEqual('A.dproj', mList[0].Detail);
  Assert.IsTrue(mList[0].Checked);
end;

procedure TTrackerPathSuggesterTests.OriginMustMatchRepository;
const
  cUrl = 'https://github.com/firma/kasse.git';
var
  mFolder, mProject: string;
  mList: TArray<TAtlasTrackerPathSuggestion>;
begin
  mFolder := TPath.Combine(TPath.GetTempPath, 'AtlasOrigin-' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(TPath.Combine(mFolder, '.git'));
  try
    TFile.WriteAllText(TPath.Combine(TPath.Combine(mFolder, '.git'), 'config'), '[remote "origin"]' + #10 + #9 +
      'url = ' + cUrl + #10);
    mProject := TPath.Combine(mFolder, 'Kasse.dproj');
    mList := nil;
    Suggestions.AddOrigin(mList, mProject, 'firma/lager', 'git', nil);
    Assert.AreEqual(0, Integer(Length(mList)), 'anderes Repository');
    Suggestions.AddOrigin(mList, mProject, 'Firma/Kasse', 'git', nil);
    Assert.AreEqual(1, Integer(Length(mList)));
    Assert.AreEqual(cUrl, mList[0].Detail);
    Assert.AreEqual(Integer(Ord(TAtlasTrackerPathReason.Remote)), Integer(Ord(mList[0].Reason)));
    mList := nil;
  finally
    TDirectory.Delete(mFolder, True);
  end;
end;

procedure TTrackerPathSuggesterTests.ProjectsAndRecentEntries;
begin
  Assert.AreEqual(1, Integer(Length(Suggestions.GroupProjects('C:\G\Alle.groupproj',
    '<Projects Include="..\A\A.dproj">'))));
  Assert.AreEqual('C:\A\A.dproj', Suggestions.RecentProjectOf('1,''C:\A\A.dproj'''));
  Assert.IsTrue(Suggestions.IsOwnerRepo('firma/kasse'));
  Assert.IsFalse(Suggestions.IsOwnerRepo('KASSE'));
end;

initialization
  TDUnitX.RegisterTestFixture(TTrackerPathSuggesterTests);

end.
