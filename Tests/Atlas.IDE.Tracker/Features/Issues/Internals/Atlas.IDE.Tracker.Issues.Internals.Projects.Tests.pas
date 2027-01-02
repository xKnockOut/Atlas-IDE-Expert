unit Atlas.IDE.Tracker.Issues.Internals.Projects.Tests;

// Tests der Zuordnung Delphi-Projekt → Tracker-Projekt (#1261) ohne Netz und
// ohne Dateien: Liste lesen und schreiben, Art der Zeile, Vergleich der Pfade
// (Groß-/Kleinschreibung, „/“, Laufwerk, UNC), Reihenfolge der Auflösung
// (.atlas → .dproj → .groupproj → längster Ordner), überdeckte Zeilen und das
// Ziel für „Meine Issues“. Dazu Arbeitskopien je Zeile (#1926) und die
// Einträge der Klappliste „Tracker-Projekt“ (#1927).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerProjectsTests = class
  public
    [Test]
    procedure ReadAndWriteRoundTrip;
    [Test]
    procedure ReadSkipsIncompleteAndDuplicateRows;
    [Test]
    procedure KindFollowsExtension;
    /// <summary>Abnahme: Pfade ohne Groß-/Kleinschreibung, mit „/“, Laufwerk und UNC.</summary>
    [Test]
    procedure PathsCompareCaseInsensitiveWithUnc;
    /// <summary>Abnahme: Reihenfolge .atlas → .dproj → .groupproj → längster Ordner.</summary>
    [Test]
    procedure ResolveFollowsOrder;
    /// <summary>Abnahme: Eine Zeile für Kasse.groupproj gilt für jedes Projekt der Gruppe, ohne .atlas.</summary>
    [Test]
    procedure GroupRowAppliesToEveryProjectOfTheGroup;
    /// <summary>Ordner nur als ganzer Ordner: C:\Projekte\Kasse gilt nicht für C:\Projekte\Kassenbuch.</summary>
    [Test]
    procedure FolderMatchesWholeFoldersOnly;
    [Test]
    procedure RowWithoutConnectionDoesNotCount;
    /// <summary>Abnahme: Mit .atlas gilt diese; die persönliche Zeile ist überdeckt.</summary>
    [Test]
    procedure TeamFileWinsAndCoversPersonalRows;
    [Test]
    procedure CurrentMatchPrefersOpenGroup;
    /// <summary>Ziel für „Meine Issues“: Anbieter und Adresse der Verbindung, Tracker-Projekt der Zeile.</summary>
    [Test]
    procedure TargetForMyIssues;
    /// <summary>"paths" lesen und schreiben; die erste ist die Haupt-Arbeitskopie, ohne gilt „Gilt für“.</summary>
    [Test]
    procedure PathsRoundTripAndMainFolder;
    /// <summary>Gruppe für Kommentare (#2436): gelesen ohne Leerraum, geschrieben nur, wenn gesetzt.</summary>
    [Test]
    procedure CommentVisibilityRoundTrip;
    /// <summary>"versionField" lesen und schreiben; ohne Angabe fehlt der Schlüssel.</summary>
    [Test]
    procedure VersionFieldRoundTrip;
    /// <summary>Versionsfeld zum Tracker-Projekt, gleich über welchen Pfad; auch für einen Tracker aus der .atlas.
    /// </summary>
    [Test]
    procedure VersionFieldOfTrackerProject;
    /// <summary>Zwei Tracker unter einer Adresse: Versionsfeld und Gruppe der Kommentare gehören zum selben.</summary>
    [Test]
    procedure TrackersUnderOneServerStayApart;
    [Test]
    procedure SplitPathsTrimsAndDropsDuplicates;
    /// <summary>„Beginnen“ arbeitet im ersten Pfad der geltenden Zeile, sonst im Ordner des Projekts.</summary>
    [Test]
    procedure WorkingFolderPrefersPaths;
    /// <summary>Je Paar aus Verbindung und Tracker-Projekt ein Eintrag; ohne Verbindung keiner.</summary>
    [Test]
    procedure ChoicesOnePerTrackerProject;
    /// <summary>Gewählt: Der Pfad der Zeile (.groupproj oder Ordner) löst genau diese Zeile auf.</summary>
    [Test]
    procedure ResolveTakesExactRow;
    /// <summary>Wahl in „Meine Issues“: gemerkte Zeile nur mit Klappliste und solange es sie gibt, „Alle“ nur mit
    /// issues.allProjects; das Projekt der Wahl bzw. die zuletzt bediente Gruppe.</summary>
    [Test]
    procedure PickFollowsSettings;
    [Test]
    procedure PickTargetsAndPages;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.Connections,
  Atlas.IDE.Tracker.Issues.Internals.Projects,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Internals.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.Connections,
  Atlas.IDE.Tracker.Issues.Contract.Projects,
  Atlas.Text.ProjectMatching;

const
  cKassePath = 'C:\Projekte\Kasse';
  cKasseGroup = 'C:\Projekte\Kasse\Kasse.groupproj';
  cKasseProject = 'C:\Projekte\Kasse\Kasse.dproj';
  cBonProject = 'C:\Projekte\Kasse\Bon\Bon.dproj';

function Connections: TArray<TAtlasTrackerConnection>;
begin
  Result := TAtlasTrackerConnections.Read('[{"name": "Firma", "provider": "youtrack", ' +
    '"url": "https://youtrack.firma.local"}, {"name": "GitHub", "provider": "github", "url": "https://github.com"}]');
end;

function NoTeam: TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create('', '', '', '');
end;

{ TAtlasTrackerProjectsTests }

procedure TAtlasTrackerProjectsTests.ReadAndWriteRoundTrip;
var
  mItems, mAgain: TArray<TAtlasTrackerProjectMapping>;
  mJson: string;
begin
  mItems := TAtlasTrackerProjects.Read('[{"match": "C:\\Projekte\\Kasse\\Kasse.groupproj", "connection": "Firma", ' +
    '"project": "KASSE"}, {"match": "C:\\Projekte\\Atlas", "connection": "GitHub", "project": "owner/repo"}]');
  Assert.AreEqual(2, Integer(Length(mItems)));
  Assert.AreEqual(cKasseGroup, mItems[0].Match);
  Assert.AreEqual('Firma', mItems[0].Connection);
  Assert.AreEqual('KASSE', mItems[0].Project);
  Assert.IsFalse(mItems[0].ReadOnly);
  mJson := TAtlasTrackerProjects.ToJson(mItems);
  mAgain := TAtlasTrackerProjects.Read(mJson);
  Assert.AreEqual(2, Integer(Length(mAgain)));
  Assert.AreEqual('C:\Projekte\Atlas', mAgain[1].Match);
  Assert.AreEqual('owner/repo', mAgain[1].Project);
  // Die Zeile aus der .atlas bleibt dort.
  mItems := mItems + [TAtlasTrackerProjectMapping.FromTeamFile(cBonProject, 'Bon', 'BON')];
  Assert.IsTrue(mItems[2].ReadOnly);
  Assert.IsFalse(TAtlasTrackerProjects.ToJson(mItems).Contains('BON'));
  Assert.AreEqual('[]', TAtlasTrackerProjects.ToJson(nil));
  mItems := nil;
  mAgain := nil;
end;

procedure TAtlasTrackerProjectsTests.ReadSkipsIncompleteAndDuplicateRows;
var
  mItems: TArray<TAtlasTrackerProjectMapping>;
begin
  // Ohne match, ohne connection, kein Objekt; derselbe Pfad mit anderer Schreibweise nur einmal.
  mItems := TAtlasTrackerProjects.Read('[{"connection": "Firma"}, {"match": "C:\\A"}, 3, ' +
    '{"match": "C:\\Projekte\\Kasse", "connection": "Firma"}, {"match": "c:/projekte/kasse/", "connection": "GitHub"}]');
  Assert.AreEqual(1, Integer(Length(mItems)));
  Assert.AreEqual('Firma', mItems[0].Connection);
  Assert.AreEqual('', mItems[0].Project, 'Tracker-Projekt darf fehlen');
  Assert.AreEqual(0, Integer(Length(TAtlasTrackerProjects.Read('{"match": "x"}'))), 'keine Liste');
  Assert.AreEqual(0, Integer(Length(TAtlasTrackerProjects.Read('[{"match": '))), 'kaputt');
  Assert.AreEqual(0, Integer(Length(TAtlasTrackerProjects.Read(''))));
  mItems := nil;
end;

/// <summary>Art der Zuordnung mit „Gilt für“ AMatch.</summary>
function KindOf(const AMatch: string): TAtlasTrackerMatch;
begin
  Result := TAtlasProjectMatching.KindOf(TAtlasTrackerProjectMapping.Create(AMatch, 'Firma', '').Match);
end;

procedure TAtlasTrackerProjectsTests.KindFollowsExtension;
begin
  Assert.AreEqual<TAtlasTrackerMatch>(TAtlasTrackerMatch.Project,
    KindOf(cKasseProject));
  Assert.AreEqual<TAtlasTrackerMatch>(TAtlasTrackerMatch.Group,
    KindOf('C:\Projekte\Kasse\KASSE.GROUPPROJ'));
  Assert.AreEqual<TAtlasTrackerMatch>(TAtlasTrackerMatch.Folder,
    KindOf(cKassePath + '\'));
  Assert.AreEqual<TAtlasTrackerMatch>(TAtlasTrackerMatch.None,
    KindOf('  '));
end;

procedure TAtlasTrackerProjectsTests.PathsCompareCaseInsensitiveWithUnc;
begin
  Assert.AreEqual('c:\projekte\kasse', TAtlasTrackerProjects.NormalizedPath('C:/Projekte//Kasse/'));
  Assert.AreEqual('c:', TAtlasTrackerProjects.NormalizedPath('C:\'));
  Assert.AreEqual('\\server\freigabe\kasse', TAtlasTrackerProjects.NormalizedPath('\\Server\Freigabe\\Kasse\'));
  Assert.AreEqual('\\server\freigabe', TAtlasTrackerProjects.NormalizedPath('//server/freigabe'));
  Assert.AreEqual('', TAtlasTrackerProjects.NormalizedPath('  '));
  // Projekt auf einer Freigabe, Zeile als Ordner der Freigabe; Laufwerk als Ordner.
  Assert.AreEqual<TAtlasTrackerMatch>(TAtlasTrackerMatch.Folder,
    TAtlasTrackerProjects.Matches(TAtlasTrackerProjectMapping.Create('\\SERVER\Freigabe', 'Firma', ''),
    '\\server\freigabe\Kasse\Kasse.dproj', ''));
  Assert.AreEqual<TAtlasTrackerMatch>(TAtlasTrackerMatch.Folder,
    TAtlasTrackerProjects.Matches(TAtlasTrackerProjectMapping.Create('D:\', 'Firma', ''),
    'd:\x\y.dproj', ''));
  Assert.AreEqual<TAtlasTrackerMatch>(TAtlasTrackerMatch.None,
    TAtlasTrackerProjects.Matches(TAtlasTrackerProjectMapping.Create('D:\', 'Firma', ''),
    'C:\x\y.dproj', ''), 'anderes Laufwerk');
  Assert.AreEqual<TAtlasTrackerMatch>(TAtlasTrackerMatch.Project,
    TAtlasTrackerProjects.Matches(TAtlasTrackerProjectMapping.Create('c:/projekte/kasse/KASSE.dproj',
    'Firma', ''), cKasseProject, ''));
end;

procedure TAtlasTrackerProjectsTests.ResolveFollowsOrder;
var
  mRows: TArray<TAtlasTrackerProjectMapping>;
  mResult: TAtlasTrackerResolution;
begin
  mRows := [TAtlasTrackerProjectMapping.Create('C:\Projekte', 'GitHub', 'owner/alle'),
    TAtlasTrackerProjectMapping.Create(cKassePath, 'Firma', 'ORDNER'),
    TAtlasTrackerProjectMapping.Create(cKasseGroup, 'Firma', 'KASSE'),
    TAtlasTrackerProjectMapping.Create(cBonProject, 'Firma', 'BON')];
  // .dproj vor .groupproj vor Ordner.
  mResult := TAtlasTrackerProjects.Resolve(NoTeam, mRows, Connections, cBonProject, cKasseGroup);
  Assert.AreEqual<TAtlasTrackerMatch>(TAtlasTrackerMatch.Project, mResult.Match);
  Assert.AreEqual(3, mResult.Index);
  Assert.AreEqual('BON', mResult.Project);
  Assert.AreEqual('Firma', mResult.Connection.Name);
  mResult := TAtlasTrackerProjects.Resolve(NoTeam, mRows, Connections, cKasseProject, cKasseGroup);
  Assert.AreEqual<TAtlasTrackerMatch>(TAtlasTrackerMatch.Group, mResult.Match);
  Assert.AreEqual('KASSE', mResult.Project);
  // Ohne geöffnete Gruppe: der längste Ordner (C:\Projekte\Kasse vor C:\Projekte).
  mResult := TAtlasTrackerProjects.Resolve(NoTeam, mRows, Connections, cKasseProject, '');
  Assert.AreEqual<TAtlasTrackerMatch>(TAtlasTrackerMatch.Folder, mResult.Match);
  Assert.AreEqual('ORDNER', mResult.Project);
  mResult := TAtlasTrackerProjects.Resolve(NoTeam, mRows, Connections, 'C:\Projekte\Lager\Lager.dproj', '');
  Assert.AreEqual('owner/alle', mResult.Project);
  Assert.AreEqual('github', mResult.Connection.Provider);
  // Außerhalb aller Zeilen: nichts.
  mResult := TAtlasTrackerProjects.Resolve(NoTeam, mRows, Connections, 'D:\Anderes\X.dproj', '');
  Assert.IsFalse(mResult.Found);
  Assert.AreEqual(-1, mResult.Index);
  mRows := nil;
end;

procedure TAtlasTrackerProjectsTests.GroupRowAppliesToEveryProjectOfTheGroup;
var
  mRows: TArray<TAtlasTrackerProjectMapping>;
  mProject: string;
  mResult: TAtlasTrackerResolution;
begin
  mRows := [TAtlasTrackerProjectMapping.Create(cKasseGroup, 'Firma', 'KASSE')];
  // Auch ein Projekt der Gruppe außerhalb ihres Ordners.
  for mProject in TArray<string>.Create(cKasseProject, cBonProject, 'D:\Gemeinsam\Basis.dproj') do
  begin
    mResult := TAtlasTrackerProjects.Resolve(NoTeam, mRows, Connections, mProject, cKasseGroup);
    Assert.IsTrue(mResult.Found, mProject);
    Assert.AreEqual('KASSE', mResult.Project, mProject);
    Assert.AreEqual('https://youtrack.firma.local', mResult.Connection.Url);
  end;
  // Ist die Gruppe nicht geöffnet (oder das Projekt nicht darin), gilt die Zeile nicht.
  Assert.IsFalse(TAtlasTrackerProjects.Resolve(NoTeam, mRows, Connections, cKasseProject, '').Found);
  Assert.IsFalse(TAtlasTrackerProjects.Resolve(NoTeam, mRows, Connections, cKasseProject,
    'C:\Projekte\Andere.groupproj').Found);
  mRows := nil;
end;

procedure TAtlasTrackerProjectsTests.FolderMatchesWholeFoldersOnly;
var
  mRow: TAtlasTrackerProjectMapping;
begin
  mRow := TAtlasTrackerProjectMapping.Create(cKassePath, 'Firma', 'KASSE');
  Assert.AreEqual<TAtlasTrackerMatch>(TAtlasTrackerMatch.Folder, TAtlasTrackerProjects.Matches(mRow, cBonProject, ''));
  Assert.AreEqual<TAtlasTrackerMatch>(TAtlasTrackerMatch.None,
    TAtlasTrackerProjects.Matches(mRow, 'C:\Projekte\Kassenbuch\X.dproj', ''));
  Assert.AreEqual<TAtlasTrackerMatch>(TAtlasTrackerMatch.None, TAtlasTrackerProjects.Matches(mRow, '', ''));
end;

procedure TAtlasTrackerProjectsTests.RowWithoutConnectionDoesNotCount;
var
  mRows: TArray<TAtlasTrackerProjectMapping>;
  mResult: TAtlasTrackerResolution;
begin
  // Die genauere Zeile verweist auf eine gelöschte Verbindung: die nächste passende gilt.
  mRows := [TAtlasTrackerProjectMapping.Create(cKasseProject, 'Gelöscht', 'ALT'),
    TAtlasTrackerProjectMapping.Create(cKassePath, 'firma', 'KASSE')];
  mResult := TAtlasTrackerProjects.Resolve(NoTeam, mRows, Connections, cKasseProject, '');
  Assert.AreEqual<TAtlasTrackerMatch>(TAtlasTrackerMatch.Folder, mResult.Match);
  Assert.AreEqual('KASSE', mResult.Project);
  Assert.AreEqual('Firma', mResult.Connection.Name, 'Name ohne Groß-/Kleinschreibung');
  Assert.IsFalse(TAtlasTrackerProjects.Resolve(NoTeam, mRows, nil, cKasseProject, '').Found, 'keine Verbindungen');
  mRows := nil;
end;

procedure TAtlasTrackerProjectsTests.TeamFileWinsAndCoversPersonalRows;
var
  mRows: TArray<TAtlasTrackerProjectMapping>;
  mTeam: TAtlasTrackerTarget;
  mResult: TAtlasTrackerResolution;
begin
  mRows := [TAtlasTrackerProjectMapping.Create(cKasseProject, 'Firma', 'KASSE'),
    TAtlasTrackerProjectMapping.Create('D:\Anderes', 'Firma', 'X')];
  mTeam := TAtlasTrackerTarget.Create('youtrack', 'https://yt.team.local/', 'TEAM', '');
  mResult := TAtlasTrackerProjects.Resolve(mTeam, mRows, Connections, cKasseProject, '');
  Assert.AreEqual<TAtlasTrackerMatch>(TAtlasTrackerMatch.TeamFile, mResult.Match);
  Assert.AreEqual(-1, mResult.Index);
  Assert.AreEqual('TEAM', mResult.Project);
  Assert.AreEqual('https://yt.team.local', mResult.Connection.Url);
  Assert.AreEqual('Kasse', mResult.Connection.Name, 'Name wie die Verbindung aus der .atlas auf der Seite');
  Assert.IsTrue(mResult.Connection.ReadOnly);
  // Die Zeile für dasselbe Projekt ist überdeckt, eine fremde nicht; ohne .atlas keine.
  Assert.IsTrue(TAtlasTrackerProjects.Covered(mRows[0], True, cKasseProject, ''));
  Assert.IsFalse(TAtlasTrackerProjects.Covered(mRows[1], True, cKasseProject, ''));
  Assert.IsFalse(TAtlasTrackerProjects.Covered(mRows[0], False, cKasseProject, ''));
  Assert.IsFalse(TAtlasTrackerProjects.Covered(TAtlasTrackerProjectMapping.FromTeamFile(cKasseProject, 'Kasse',
    'TEAM'), True, cKasseProject, ''), 'die Zeile der .atlas selbst');
  // Tracker in der .atlas ohne Adresse zählt nicht: die persönliche Zeile gilt.
  mTeam := TAtlasTrackerTarget.Create('youtrack', '', 'TEAM', '');
  Assert.AreEqual<TAtlasTrackerMatch>(TAtlasTrackerMatch.Project,
    TAtlasTrackerProjects.Resolve(mTeam, mRows, Connections, cKasseProject, '').Match);
  mRows := nil;
end;

procedure TAtlasTrackerProjectsTests.CurrentMatchPrefersOpenGroup;
begin
  Assert.AreEqual(cKasseGroup, TAtlasTrackerProjects.CurrentMatch(cKasseProject, cKasseGroup));
  Assert.AreEqual(cKasseProject, TAtlasTrackerProjects.CurrentMatch(cKasseProject, ''));
  Assert.AreEqual('', TAtlasTrackerProjects.CurrentMatch('', ''));
  Assert.AreEqual(1, TAtlasTrackerProjects.IndexOfMatch([TAtlasTrackerProjectMapping.Create('C:\A', 'Firma', ''),
    TAtlasTrackerProjectMapping.Create(cKassePath, 'Firma', '')], 'c:/projekte/kasse/'));
end;

procedure TAtlasTrackerProjectsTests.TargetForMyIssues;
var
  mRows: TArray<TAtlasTrackerProjectMapping>;
  mResult: TAtlasTrackerResolution;
  mTarget: TAtlasTrackerTarget;
begin
  mRows := [TAtlasTrackerProjectMapping.Create(cKasseGroup, 'Firma', 'KASSE'),
    TAtlasTrackerProjectMapping.Create('C:\Projekte\Atlas', 'GitHub', 'xKnockOut/Atlas-IDE-Expert')];
  // Persönlich: Anbieter der Verbindung; issues.tracker ändert ihn nicht.
  mResult := TAtlasTrackerProjects.Resolve(NoTeam, mRows, Connections, cKasseProject, cKasseGroup);
  mTarget := TAtlasMyIssues.TargetFor(mResult, 'github', 'assignee: meine #Ungelöst');
  Assert.AreEqual('youtrack', mTarget.Provider);
  Assert.AreEqual('https://youtrack.firma.local', mTarget.Server);
  Assert.AreEqual('KASSE', mTarget.Project);
  Assert.AreEqual('assignee: meine #Ungelöst', mTarget.Query);
  Assert.IsTrue(mTarget.Configured);
  mResult := TAtlasTrackerProjects.Resolve(NoTeam, mRows, Connections, 'C:\Projekte\Atlas\Atlas.dproj', '');
  mTarget := TAtlasMyIssues.TargetFor(mResult, '', '');
  Assert.AreEqual('github', mTarget.Provider);
  Assert.AreEqual('xKnockOut/Atlas-IDE-Expert', mTarget.Project);
  Assert.IsTrue(mTarget.Configured);
  // .atlas: wie bisher, issues.tracker ersetzt den Anbieter.
  mResult := TAtlasTrackerProjects.Resolve(TAtlasTrackerTarget.Create('github', 'https://github.com',
    'owner/repo', ''), mRows, Connections, cKasseProject, cKasseGroup);
  Assert.AreEqual('github', TAtlasMyIssues.TargetFor(mResult, '', '').Provider);
  Assert.AreEqual('owner/repo', TAtlasMyIssues.TargetFor(mResult, '', '').Project);
  // Ohne Treffer: kein Ziel, „Meine Issues“ bietet „zuordnen …“ an.
  mResult := TAtlasTrackerProjects.Resolve(NoTeam, mRows, Connections, 'D:\X\X.dproj', '');
  Assert.IsFalse(TAtlasMyIssues.TargetFor(mResult, '', '').Configured);
  mRows := nil;
end;

procedure TAtlasTrackerProjectsTests.VersionFieldRoundTrip;
var
  mItems: TArray<TAtlasTrackerProjectMapping>;
  mJson: string;
begin
  mItems := TAtlasTrackerProjects.Read('[{"match": "C:\\A", "connection": "Firma", "project": "KASSE", ' +
    '"versionField": " Beheben in "}, {"match": "C:\\B", "connection": "Firma", "project": "LAGER"}]');
  Assert.AreEqual('Beheben in', mItems[0].VersionField);
  Assert.AreEqual('', mItems[1].VersionField);
  mJson := TAtlasTrackerProjects.ToJson(mItems);
  Assert.AreEqual('Beheben in', TAtlasTrackerProjects.Read(mJson)[0].VersionField);
  mItems := Copy(mItems, 1, 1);
  Assert.IsFalse(TAtlasTrackerProjects.ToJson(mItems).Contains('versionField'), 'ohne Angabe kein Schlüssel');
end;

procedure TAtlasTrackerProjectsTests.TrackersUnderOneServerStayApart;
var
  mConnections: TArray<TAtlasTrackerConnection>;
  mRows: TArray<TAtlasTrackerProjectMapping>;
  mTarget: TAtlasTrackerTarget;
begin
  mConnections := TAtlasTrackerConnections.Read('[{"name": "Eins", "provider": "youtrack", ' +
    '"url": "https://firma.local/eins"}, {"name": "Zwei", "provider": "youtrack", ' +
    '"url": "https://firma.local/zwei"}]');
  mRows := TAtlasTrackerProjects.Read('[{"match": "C:\\A", "connection": "Eins", "project": "KASSE", ' +
    '"versionField": "Feld 1", "commentVisibility": "Gruppe 1"}, {"match": "C:\\B", "connection": "Zwei", ' +
    '"project": "KASSE", "versionField": "Feld 2", "commentVisibility": "Gruppe 2"}]');
  mTarget := TAtlasTrackerTarget.Create('youtrack', 'https://firma.local/zwei', 'KASSE', '');
  Assert.AreEqual('Gruppe 2', TAtlasTrackerProjects.CommentGroup(mRows, mConnections, mTarget, 'KASSE'));
  Assert.AreEqual('Feld 2', TAtlasTrackerProjects.VersionFieldOf(mRows, mConnections, mTarget));
end;

procedure TAtlasTrackerProjectsTests.VersionFieldOfTrackerProject;
var
  mRows: TArray<TAtlasTrackerProjectMapping>;

  function FieldOf(const AProvider, AUrl, AProject: string): string;
  begin
    Result := TAtlasTrackerProjects.VersionFieldOf(mRows, Connections,
      TAtlasTrackerTarget.Create(AProvider, AUrl, AProject, ''));
  end;

begin
  mRows := TAtlasTrackerProjects.Read('[{"match": "C:\\X", "connection": "weg", "project": "KASSE", ' +
    '"versionField": "Alt"}, {"match": "C:\\A", "connection": "Firma", "project": "KASSE"}, ' +
    '{"match": "C:\\B", "connection": "firma", "project": "kasse", "versionField": "Release"}, ' +
    '{"match": "C:\\C", "connection": "Firma", "project": "LAGER", "versionField": "Beheben in"}]');
  mRows := mRows + [TAtlasTrackerProjectMapping.FromTeamFile(cBonProject, 'Firma', 'BON')];
  mRows[High(mRows)].VersionField := 'Team';
  // Der Tracker darf aus der .atlas kommen (Adresse mit „/“ am Ende); die Zeile ohne Angabe verdeckt die andere nicht.
  Assert.AreEqual('Release', FieldOf('youtrack', 'https://youtrack.firma.local/', 'KASSE'));
  Assert.AreEqual('Beheben in', FieldOf('YouTrack', 'https://YouTrack.firma.local', 'lager'));
  Assert.AreEqual('', FieldOf('youtrack', 'https://youtrack.firma.local', 'BON'), 'nur persönliche Zeilen');
  Assert.AreEqual('', FieldOf('youtrack', 'https://anderer.server', 'KASSE'));
  Assert.AreEqual('', FieldOf('github', 'https://youtrack.firma.local', 'KASSE'), 'anderer Anbieter');
  Assert.AreEqual('', FieldOf('', '', ''));
end;

procedure TAtlasTrackerProjectsTests.PathsRoundTripAndMainFolder;
var
  mItems, mAgain: TArray<TAtlasTrackerProjectMapping>;
  mJson: string;
begin
  mItems := TAtlasTrackerProjects.Read('[{"match": "C:\\Projekte\\Kasse\\Kasse.groupproj", "connection": "Firma", ' +
    '"project": "KASSE", "paths": ["D:\\SVN\\Kasse\\trunk", "D:\\SVN\\Basis\\trunk"]}, ' +
    '{"match": "C:\\Projekte\\Atlas", "connection": "GitHub", "project": "owner/repo"}]');
  Assert.AreEqual(2, Integer(Length(mItems)));
  Assert.AreEqual(2, Integer(Length(mItems[0].Paths)));
  Assert.AreEqual('D:\SVN\Kasse\trunk', mItems[0].MainFolder);
  Assert.AreEqual(cKassePath, mItems[0].MatchFolder);
  Assert.AreEqual(2, Integer(Length(mItems[0].Folders)));
  // Ohne "paths": der Ordner aus „Gilt für“.
  Assert.AreEqual('C:\Projekte\Atlas', mItems[1].MainFolder);
  Assert.AreEqual(1, Integer(Length(mItems[1].Folders)));
  mJson := TAtlasTrackerProjects.ToJson(mItems);
  Assert.IsTrue(mJson.Contains('"paths"'));
  mAgain := TAtlasTrackerProjects.Read(mJson);
  Assert.AreEqual('D:\SVN\Basis\trunk', mAgain[0].Paths[1]);
  // Leere Liste wird nicht geschrieben.
  Assert.IsFalse(TAtlasTrackerProjects.ToJson([mItems[1]]).Contains('"paths"'));
  mItems := nil;
  mAgain := nil;
end;

procedure TAtlasTrackerProjectsTests.CommentVisibilityRoundTrip;
var
  mItems: TArray<TAtlasTrackerProjectMapping>;
  mJson: string;
begin
  mItems := TAtlasTrackerProjects.Read('[{"match": "C:\\A", "connection": "Firma", "project": "KASSE", ' +
    '"commentVisibility": " Nur Entwicklung "}, {"match": "C:\\B", "connection": "Firma", "project": "WEB"}]');
  Assert.AreEqual('Nur Entwicklung', mItems[0].CommentVisibility);
  Assert.AreEqual('', mItems[1].CommentVisibility);
  mJson := TAtlasTrackerProjects.ToJson(mItems);
  Assert.AreEqual('Nur Entwicklung', TAtlasTrackerProjects.Read(mJson)[0].CommentVisibility);
  Assert.IsFalse(TAtlasTrackerProjects.ToJson([mItems[1]]).Contains('commentVisibility'), 'ohne Gruppe nicht genannt');
  mItems := nil;
end;

procedure TAtlasTrackerProjectsTests.SplitPathsTrimsAndDropsDuplicates;
var
  mPaths: TArray<string>;
begin
  mPaths := TAtlasTrackerProjects.SplitPaths('  D:\SVN\Kasse\trunk\ '#13#10#13#10'd:/svn/kasse/trunk;D:\Lib');
  Assert.AreEqual(2, Integer(Length(mPaths)));
  Assert.AreEqual('D:\SVN\Kasse\trunk', mPaths[0]);
  Assert.AreEqual('D:\Lib', mPaths[1]);
  Assert.AreEqual(0, Integer(Length(TAtlasTrackerProjects.SplitPaths(' '#13#10))));
  mPaths := nil;
end;

procedure TAtlasTrackerProjectsTests.WorkingFolderPrefersPaths;
var
  mRows: TArray<TAtlasTrackerProjectMapping>;
begin
  mRows := TAtlasTrackerProjects.Read('[{"match": "C:\\Projekte\\Kasse\\Kasse.groupproj", "connection": "Firma", ' +
    '"project": "KASSE", "paths": ["D:\\SVN\\Kasse\\trunk"]}]');
  Assert.AreEqual('D:\SVN\Kasse\trunk', TAtlasTrackerProjects.WorkingFolder(mRows, Connections, cBonProject,
    cKasseGroup));
  // Ohne geltende Zeile: der Ordner des Projekts.
  Assert.AreEqual('D:\X', TAtlasTrackerProjects.WorkingFolder(mRows, Connections, 'D:\X\X.dproj', ''));
  Assert.AreEqual('', TAtlasTrackerProjects.WorkingFolder(mRows, Connections, '', ''));
  mRows := nil;
end;

procedure TAtlasTrackerProjectsTests.ChoicesOnePerTrackerProject;
var
  mRows: TArray<TAtlasTrackerProjectMapping>;
  mChoices: TArray<TAtlasTrackerChoice>;
begin
  mRows := TAtlasTrackerProjects.Read('[{"match": "C:\\Projekte\\Kasse\\Kasse.groupproj", "connection": "Firma", ' +
    '"project": "KASSE"}, {"match": "C:\\Projekte\\Kasse\\Bon", "connection": "Firma", "project": "KASSE"}, ' +
    '{"match": "C:\\Projekte\\Atlas", "connection": "GitHub", "project": "owner/repo"}, ' +
    '{"match": "C:\\Alt", "connection": "Weg", "project": "ALT"}]');
  mChoices := TAtlasTrackerProjects.Choices(mRows, Connections);
  Assert.AreEqual(2, Integer(Length(mChoices)));
  Assert.AreEqual('KASSE@Firma', mChoices[0].Key);
  Assert.AreEqual(cKasseGroup, mChoices[0].Match);
  Assert.AreEqual('Firma · KASSE', mChoices[0].Caption);
  Assert.AreEqual(1, TAtlasTrackerProjects.IndexOfChoice(mChoices, 'OWNER/REPO@github'));
  Assert.AreEqual(-1, TAtlasTrackerProjects.IndexOfChoice(mChoices, 'ALT@Weg'));
  Assert.AreEqual(-1, TAtlasTrackerProjects.IndexOfChoice(mChoices, ''));
  mRows := nil;
  mChoices := nil;
end;

procedure TAtlasTrackerProjectsTests.ResolveTakesExactRow;
var
  mRows: TArray<TAtlasTrackerProjectMapping>;
  mResult: TAtlasTrackerResolution;
begin
  mRows := TAtlasTrackerProjects.Read('[{"match": "C:\\Projekte\\Kasse\\Kasse.groupproj", "connection": "Firma", ' +
    '"project": "KASSE"}, {"match": "C:\\Projekte", "connection": "GitHub", "project": "owner/repo"}]');
  // Die .groupproj selbst als Projekt (gewählt in „Meine Issues“): genau ihre Zeile, ohne geöffnete Gruppe.
  mResult := TAtlasTrackerProjects.Resolve(NoTeam, mRows, Connections, cKasseGroup, '');
  Assert.AreEqual(0, mResult.Index);
  // Der Ordner einer Zeile: diese Zeile, nicht eine tiefere.
  mResult := TAtlasTrackerProjects.Resolve(NoTeam, mRows, Connections, 'C:\Projekte', '');
  Assert.AreEqual(1, mResult.Index);
  mRows := nil;
end;

procedure TAtlasTrackerProjectsTests.PickFollowsSettings;
var
  mChoices: TArray<TAtlasTrackerChoice>;
  mProject: string;
begin
  mChoices := TAtlasTrackerProjects.Choices(TAtlasTrackerProjects.Read('[{"match": ' +
    '"C:\\Projekte\\Kasse\\Kasse.groupproj", "connection": "Firma", "project": "KASSE"}, {"match": ' +
    '"C:\\Projekte\\Atlas", "connection": "GitHub", "project": "owner/repo"}]'), Connections);
  Assert.AreEqual('KASSE@Firma', TAtlasTrackerProjectPick.ChosenKey(True, 'KASSE@Firma', False, False, mChoices));
  Assert.AreEqual('', TAtlasTrackerProjectPick.ChosenKey(False, 'KASSE@Firma', False, False, mChoices),
    'ohne Klappliste');
  Assert.AreEqual('', TAtlasTrackerProjectPick.ChosenKey(True, 'ALT@Weg', False, False, mChoices), 'Zeile entfernt');
  Assert.AreEqual('', TAtlasTrackerProjectPick.ChosenKey(True, TAtlasTrackerProjects.cAllKey, False, True, mChoices));
  Assert.AreEqual(TAtlasTrackerProjects.cAllKey, TAtlasTrackerProjectPick.ChosenKey(True,
    TAtlasTrackerProjects.cAllKey, True, False, nil));
  Assert.AreEqual('', TAtlasTrackerProjectPick.ChosenKey(True, TAtlasTrackerProjects.cTogetherKey, True, False,
    mChoices), '„Alle zusammen“ ausgeschaltet');
  Assert.AreEqual(TAtlasTrackerProjects.cTogetherKey, TAtlasTrackerProjectPick.ChosenKey(True,
    TAtlasTrackerProjects.cTogetherKey, False, True, nil));
  Assert.IsFalse(TAtlasTrackerProjectPick.ChosenProject(mChoices, TAtlasTrackerProjects.cTogetherKey, mProject));
  Assert.IsTrue(TAtlasTrackerProjectPick.ChosenProject(mChoices, 'KASSE@Firma', mProject));
  Assert.AreEqual(cKasseGroup, mProject);
  Assert.IsFalse(TAtlasTrackerProjectPick.ChosenProject(mChoices, TAtlasTrackerProjects.cAllKey, mProject));
  Assert.IsFalse(TAtlasTrackerProjectPick.ChosenProject(mChoices, '', mProject), 'automatisch');
  Assert.AreEqual('', mProject);
  Assert.AreEqual(cKasseGroup + '|C:\Projekte\Atlas', string.Join('|', TAtlasTrackerProjectPick.Projects(
    TAtlasTrackerProjects.cAllKey, 'C:\anderes.dproj', mChoices)));
  Assert.AreEqual(cBonProject, string.Join('|', TAtlasTrackerProjectPick.Projects('', cBonProject, mChoices)));
  Assert.AreEqual(Integer(0), Integer(Length(TAtlasTrackerProjectPick.Projects('', '', mChoices))));
  Assert.AreEqual('C:\Projekte\Atlas', TAtlasTrackerProjectPick.FocusedProject(TArray<string>.Create(cKasseGroup,
    'C:\Projekte\Atlas'), 'c:\projekte\atlas'), 'zuletzt bediente Gruppe');
  Assert.AreEqual(cKasseGroup, TAtlasTrackerProjectPick.FocusedProject(TArray<string>.Create(cKasseGroup,
    'C:\Projekte\Atlas'), ''), 'sonst die erste');
  Assert.AreEqual('', TAtlasTrackerProjectPick.FocusedProject(nil, cKasseGroup));
  mChoices := nil;
end;

procedure TAtlasTrackerProjectsTests.PickTargetsAndPages;
var
  mTargets: TArray<TAtlasTrackerTarget>;
  mConnections: TArray<TAtlasTrackerConnection>;
begin
  mConnections := Connections;
  SetLength(mConnections, Length(mConnections) + 1);
  mConnections[High(mConnections)] := Default(TAtlasTrackerConnection);
  mConnections[High(mConnections)].Name := 'Leer';
  mTargets := TAtlasTrackerProjectPick.ServerTargets(mConnections);
  Assert.AreEqual(Integer(Length(Connections)), Integer(Length(mTargets)), 'ohne Server kein Ziel');
  // Für Kennungen im Text (#2645): je Zuordnung mit bekannter Verbindung ihr Projekt, dann die Verbindungen.
  mTargets := TAtlasTrackerProjectPick.LinkTargets([TAtlasTrackerProjectMapping.Create('C:\A', 'Leer', 'X'),
    TAtlasTrackerProjectMapping.Create('C:\A', 'gibt es nicht', 'Y'),
    TAtlasTrackerProjectMapping.Create('C:\A', mConnections[0].Name, 'KASSE')], mConnections);
  Assert.AreEqual(Integer(Length(Connections)) + 1, Integer(Length(mTargets)), 'eine Zuordnung zählt');
  Assert.AreEqual('KASSE', mTargets[0].Project);
  Assert.AreEqual(mConnections[0].Target.Server, mTargets[0].Server);
  Assert.IsTrue(TAtlasTrackerProjectPick.IsWebPage('https://youtrack.example/issue/ATL-1'));
  Assert.IsTrue(TAtlasTrackerProjectPick.IsWebPage('HTTPS://intranet/issue'));
  Assert.IsFalse(TAtlasTrackerProjectPick.IsWebPage('file:///C:/Windows/calc.exe'));
  Assert.IsFalse(TAtlasTrackerProjectPick.IsWebPage(''));
  mTargets := nil;
  mConnections := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerProjectsTests);

end.
