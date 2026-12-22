/// <summary>Tests der gemerkten Verknüpfungen zwischen Checklisten-Punkten und Tests je Tracker und Issue.</summary>
/// <remarks>Gespeichert wird im Abschnitt "issues" der Projekt-Zusammenfassung.</remarks>
unit Atlas.IDE.Tracker.Issues.ChecklistTestStore.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.ChecklistTestStore,
  Atlas.IDE.Tracker.Issues.Contract.ChecklistTestLinks;

type
  /// <summary>Tests von TAtlasChecklistTestStore.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasChecklistTestStoreTests = class
  private
    FStore: TArray<TAtlasIssueTestLinks>;
    /// <summary>Eine Verknüpfung des Punkts AItem mit dem Test ATest.</summary>
    class function Links(const AItem, ATest: string): TArray<TAtlasChecklistTestLink>; static;
  public
    /// <summary>Leert den Speicher.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Jeder Tracker und jedes Issue hat eigene Verknüpfungen.</summary>
    [Test]
    procedure KeepsTrackersAndIssuesApart;
    /// <summary>Ohne Verknüpfungen entfällt der Eintrag.</summary>
    [Test]
    procedure PutWithoutLinksRemoves;
    /// <summary>Über der Grenze fällt das am längsten unveränderte Issue weg.</summary>
    [Test]
    procedure OldestIssueDropsOut;
    /// <summary>Liegen die Verknüpfungen schon bei einem Projekt der Gruppe, gilt das, auch wenn inzwischen ein
    /// anderes aktiv ist.</summary>
    [Test]
    procedure HomeIsTheProjectWithTheLinks;
    /// <summary>Der Abschnitt "issues" der Zusammenfassung behält die Verknüpfungen.</summary>
    [Test]
    procedure SurvivesTheProjectSummary;
    /// <summary>Unvollständige Einträge entfallen; ohne Einträge steht nichts in der Datei.</summary>
    [Test]
    procedure JsonToleratesGarbage;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.IDE.Tracker.Issues.ChecklistTestLinks,
  Atlas.IDE.Tracker.Issues.MyIssues;

class function TAtlasChecklistTestStoreTests.Links(const AItem, ATest: string): TArray<TAtlasChecklistTestLink>;
begin
  Result := TAtlasChecklistTestLinks.Link(nil, TAtlasChecklistItemRef.Create(AItem, 0), ATest);
end;

procedure TAtlasChecklistTestStoreTests.TearDown;
begin
  FStore := nil;
end;

procedure TAtlasChecklistTestStoreTests.KeepsTrackersAndIssuesApart;
begin
  TAtlasChecklistTestStore.Put(FStore, 't1', '#1', Links('eins', 'A.T.X'));
  TAtlasChecklistTestStore.Put(FStore, 't2', '#1', Links('eins', 'A.T.Y'));
  TAtlasChecklistTestStore.Put(FStore, 't1', '#1', Links('zwei', 'A.T.Z'));
  Assert.AreEqual(2, Integer(Length(FStore)));
  Assert.AreEqual('A.T.Z', TAtlasChecklistTestStore.LinksOf(FStore, 't1', '#1')[0].Tests[0]);
  Assert.AreEqual('A.T.Y', TAtlasChecklistTestStore.LinksOf(FStore, 't2', '#1')[0].Tests[0]);
  Assert.AreEqual(0, Integer(Length(TAtlasChecklistTestStore.LinksOf(FStore, 't1', '#2'))));
end;

procedure TAtlasChecklistTestStoreTests.PutWithoutLinksRemoves;
begin
  TAtlasChecklistTestStore.Put(FStore, 't1', '#1', Links('eins', 'A.T.X'));
  TAtlasChecklistTestStore.Put(FStore, 't1', '#2', Links('eins', 'A.T.Y'));
  TAtlasChecklistTestStore.Put(FStore, 't1', '#1', nil);
  Assert.AreEqual(1, Integer(Length(FStore)));
  Assert.AreEqual('#2', FStore[0].Key);
end;

procedure TAtlasChecklistTestStoreTests.OldestIssueDropsOut;
var
  mIndex: Integer;
begin
  for mIndex := 1 to TAtlasChecklistTestStore.cMaxIssues do
  begin
    TAtlasChecklistTestStore.Put(FStore, 't1', '#' + IntToStr(mIndex), Links('eins', 'A.T.X'));
  end;
  // #1 ist wieder das neueste, #2 damit das älteste.
  TAtlasChecklistTestStore.Put(FStore, 't1', '#1', Links('zwei', 'A.T.X'));
  TAtlasChecklistTestStore.Put(FStore, 't1', '#neu', Links('eins', 'A.T.X'));
  Assert.AreEqual(TAtlasChecklistTestStore.cMaxIssues, Integer(Length(FStore)));
  Assert.AreEqual(1, Integer(Length(TAtlasChecklistTestStore.LinksOf(FStore, 't1', '#1'))));
  Assert.AreEqual(0, Integer(Length(TAtlasChecklistTestStore.LinksOf(FStore, 't1', '#2'))));
end;

procedure TAtlasChecklistTestStoreTests.HomeIsTheProjectWithTheLinks;
var
  mStoreOf: TAtlasIssueTestStoreOf;
begin
  TAtlasChecklistTestStore.Put(FStore, 't1', '#1', Links('eins', 'A.T.X'));
  mStoreOf :=
    function(const AProject: string): TArray<TAtlasIssueTestLinks>
    begin
      Result := nil;
      if AProject = 'B.dproj' then
      begin
        Result := FStore;
      end;
    end;
  Assert.AreEqual('B.dproj', TAtlasChecklistTestStore.HomeOf(['A.dproj', 'B.dproj'], mStoreOf, 't1', '#1'));
  Assert.AreEqual('', TAtlasChecklistTestStore.HomeOf(['A.dproj', 'B.dproj'], mStoreOf, 't1', '#2'), 'noch keine');
  Assert.AreEqual('', TAtlasChecklistTestStore.HomeOf(nil, mStoreOf, 't1', '#1'));
end;

procedure TAtlasChecklistTestStoreTests.SurvivesTheProjectSummary;
var
  mState, mRead: TAtlasIssuesState;
begin
  mState := TAtlasIssuesState.Empty;
  TAtlasChecklistTestStore.Put(mState.Tests, 't1', '#1', Links('Punkt „eins“', 'A.T.X'));
  Assert.IsTrue(TAtlasMyIssues.FromJson(TAtlasMyIssues.ToJson(mState), mRead));
  Assert.AreEqual('Punkt „eins“', TAtlasChecklistTestStore.LinksOf(mRead.Tests, 't1', '#1')[0].ItemText);
  mState := TAtlasIssuesState.Empty;
  mRead := TAtlasIssuesState.Empty;
end;

procedure TAtlasChecklistTestStoreTests.JsonToleratesGarbage;
var
  mSection: TJSONObject;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasChecklistTestStore.ReadJson(nil))));
  mSection := TJsonRead.ParseObject('{"tests":[7,{"key":"#1","links":[{"item":"a","tests":["b"]}]},' +
    '{"tracker":"t","key":"#2","links":[]},{"tracker":"t","key":"#3","links":[{"item":"a","tests":["b"]}]}]}');
  try
    FStore := TAtlasChecklistTestStore.ReadJson(mSection);
  finally
    mSection.Free;
  end;
  Assert.AreEqual(1, Integer(Length(FStore)));
  Assert.AreEqual('#3', FStore[0].Key);
  mSection := TJSONObject.Create;
  try
    TAtlasChecklistTestStore.WriteJson(mSection, nil);
    Assert.AreEqual(0, Integer(mSection.Count));
  finally
    mSection.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasChecklistTestStoreTests);

end.
