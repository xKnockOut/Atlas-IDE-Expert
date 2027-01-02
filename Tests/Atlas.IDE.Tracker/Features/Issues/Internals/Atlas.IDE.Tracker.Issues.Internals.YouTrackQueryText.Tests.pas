/// <summary>Tests für das Zusammensetzen von Suchtexten für YouTrack (#2439, #2438).</summary>
unit Atlas.IDE.Tracker.Issues.Internals.YouTrackQueryText.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Projekt davor, „or“ geklammert, Filter dazu, Sortierung erhalten.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasYouTrackQueryTextTests = class
  public
    /// <summary>Das Projekt steht vor der Abfrage, mit Leerzeichen in geschweiften Klammern.</summary>
    [Test]
    procedure ProjectComesFirst;
    /// <summary>Eine Abfrage, die selbst ein Projekt nennt, bleibt unverändert.</summary>
    [Test]
    procedure OwnProjectStays;
    /// <summary>Anführungszeichen, Klammern und längere Wörter nennen kein Projekt.</summary>
    [Test]
    procedure OtherTextsNameNoProject;
    /// <summary>Ein ausgeschlossenes Projekt legt keines fest: Die Abfrage bleibt im zugeordneten.</summary>
    [Test]
    procedure ExcludedProjectNamesNone;
    /// <summary>„or“ auf oberster Ebene käme sonst aus dem Projekt heraus.</summary>
    [Test]
    procedure OrIsBracketed;
    /// <summary>In Zitaten und Gruppen ist „or“ kein Operator der obersten Ebene.</summary>
    [Test]
    procedure InnerOrNeedsNoBrackets;
    /// <summary>Die Sortierung am Ende steht vor den Klammern, eine in der Mitte bleibt.</summary>
    [Test]
    procedure SortLeavesTheBrackets;
    /// <summary>Ein Filter schränkt ein, auch bei gleichem Feld.</summary>
    [Test]
    procedure FilterNarrows;
    /// <summary>Beim Filtern bleibt die Sortierung der Abfrage.</summary>
    [Test]
    procedure FilterKeepsSort;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Internals.YouTrackQueryText;

/// <summary>AQuery mit AFilter im Projekt ATL.</summary>
function Filtered(const AQuery, AFilter: string): string;
begin
  Result := TAtlasYouTrackQueryText.InProject('ATL', TAtlasYouTrackQueryText.Narrowed(AQuery, AFilter));
end;

{ TAtlasYouTrackQueryTextTests }

procedure TAtlasYouTrackQueryTextTests.ProjectComesFirst;
begin
  Assert.AreEqual('project: ATL for: me #Unresolved', TAtlasYouTrackQueryText.InProject('ATL', 'for: me #Unresolved'));
  Assert.AreEqual('project: {Atlas IDE} for: me', TAtlasYouTrackQueryText.InProject('Atlas IDE', 'for: me'));
  Assert.AreEqual('for: me', TAtlasYouTrackQueryText.InProject('', 'for: me'));
end;

procedure TAtlasYouTrackQueryTextTests.OwnProjectStays;
var
  mQuery: string;
begin
  for mQuery in TArray<string>.Create('project: KTR State: Open', 'State: Offen Projekt: KTR', 'in: Kotlin #Major',
    '#Unresolved in: KTR', 'for: me in: KTR', '#{In Arbeit} in: KTR', '-project: ATL in: KTR',
    'tag: a, b in: KTR', 'for: me and in: KTR', '(for: me) in: KTR', '(project: KTR for: me) or (project: ATL)') do
  begin
    Assert.IsTrue(TAtlasYouTrackQueryText.NamesProject(mQuery), mQuery);
    Assert.AreEqual(mQuery, TAtlasYouTrackQueryText.InProject('ATL', mQuery));
  end;
end;

procedure TAtlasYouTrackQueryTextTests.OtherTextsNameNoProject;
var
  mQuery: string;
begin
  for mQuery in TArray<string>.Create('"project: KTR"', 'tag: {project: alt}', 'subproject: KTR',
    'Gefunden in: 3.2 #Unresolved', 'State: Open Fixed in: 2.0', '#Unresolved gefunden in: 3.2') do
  begin
    Assert.IsFalse(TAtlasYouTrackQueryText.NamesProject(mQuery), mQuery);
    Assert.AreEqual('project: ATL ' + mQuery, TAtlasYouTrackQueryText.InProject('ATL', mQuery));
  end;
end;

procedure TAtlasYouTrackQueryTextTests.ExcludedProjectNamesNone;
begin
  Assert.AreEqual('project: ATL for: me -project: KTR',
    TAtlasYouTrackQueryText.InProject('ATL', 'for: me -project: KTR'));
  Assert.AreEqual('project: ATL -in: KTR', TAtlasYouTrackQueryText.InProject('ATL', '-in: KTR'));
  Assert.IsFalse(TAtlasYouTrackQueryText.NamesProject('-Projekt: KTR'));
end;

procedure TAtlasYouTrackQueryTextTests.OrIsBracketed;
begin
  Assert.AreEqual('project: ATL and (for: me or #Critical)',
    TAtlasYouTrackQueryText.InProject('ATL', 'for: me or #Critical'));
  Assert.AreEqual('project: ATL and (für: ich ODER #Kritisch)',
    TAtlasYouTrackQueryText.InProject('ATL', 'für: ich ODER #Kritisch'));
end;

procedure TAtlasYouTrackQueryTextTests.InnerOrNeedsNoBrackets;
begin
  Assert.AreEqual('project: ATL "dies or das"', TAtlasYouTrackQueryText.InProject('ATL', '"dies or das"'));
  Assert.AreEqual('project: ATL and (#A or #B) for: me', TAtlasYouTrackQueryText.InProject('ATL',
    '(#A or #B) for: me'));
end;

procedure TAtlasYouTrackQueryTextTests.SortLeavesTheBrackets;
begin
  Assert.AreEqual('project: ATL sort by: updated desc and (for: me or #A)',
    TAtlasYouTrackQueryText.InProject('ATL', 'for: me or #A sort by: updated desc'));
  Assert.AreEqual('project: ATL and (sort by: updated #A or #B)',
    TAtlasYouTrackQueryText.InProject('ATL', 'sort by: updated #A or #B'));
end;

procedure TAtlasYouTrackQueryTextTests.FilterNarrows;
begin
  Assert.AreEqual('project: ATL and (tag: A) and (tag: B)', Filtered('tag: A', 'tag: B'));
  Assert.AreEqual('project: ATL tag: A', Filtered('tag: A', ' '));
  Assert.AreEqual('(for: me) and (project: KTR)', Filtered('for: me', 'project: KTR'));
end;

procedure TAtlasYouTrackQueryTextTests.FilterKeepsSort;
begin
  Assert.AreEqual('project: ATL sort by: updated and (for: me) and (tag: B)',
    Filtered('for: me sort by: updated', 'tag: B'));
  Assert.AreEqual('project: ATL sort by: updated and (tag: B)', Filtered('sort by: updated', 'tag: B'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasYouTrackQueryTextTests);

end.
