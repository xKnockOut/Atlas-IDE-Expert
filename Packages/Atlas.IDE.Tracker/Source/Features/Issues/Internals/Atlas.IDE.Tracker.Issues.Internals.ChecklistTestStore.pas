/// <summary>Gemerkte Tests je Checklisten-Punkt, je Tracker und Issue (#2644), ohne VCL.</summary>
/// <remarks>
/// Lokaler Speicher der Verknüpfungen zwischen den Punkten einer Checkliste und Tests (#2644), ohne VCL und Open
/// Tools API. Er steht im Abschnitt "issues" der Projekt-Zusammenfassung (Atlas.IDE.Tracker.Issues.Internals.MyIssues):
///   "tests": [{"tracker": "9f1c…", "key": "#753", "links": [{"item": "…", "tests": ["Unit.TFixture.Methode"]}]}]
/// - "tracker" ist die Kennung aus TrackerOf, nie eine Adresse. Bei YouTrack steht sie nur für den Server, denn dort
///   nennt die Kennung des Issues das Projekt, und das Projekt im Ziel hängt davon ab, wie das Issue geöffnet wurde.
/// - Mehrere Projekte einer Gruppe teilen sich oft einen Tracker: Es gilt das Projekt, das zu dem Issue schon
///   Verknüpfungen hat (HomeOf), nicht das gerade aktive.
/// - Höchstens cMaxIssues Issues; das am längsten unveränderte fällt zuerst weg.
/// - Der Tracker selbst erfährt nichts von den Verknüpfungen.
/// </remarks>
unit Atlas.IDE.Tracker.Issues.Internals.ChecklistTestStore;

interface

uses
  System.JSON,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.ChecklistTestLinks;

type
  /// <summary>Verknüpfungen eines Issues.</summary>
  TAtlasIssueTestLinks = record
    /// <summary>Kennung des Trackers (TAtlasChecklistTestStore.TrackerOf).</summary>
    Tracker: string;
    /// <summary>Kennung des Issues ("#753", "ATL-12").</summary>
    Key: string;
    /// <summary>Punkte mit ihren Tests.</summary>
    Links: TArray<TAtlasChecklistTestLink>;
  end;

  /// <summary>Speicher des Projekts AProject.</summary>
  TAtlasIssueTestStoreOf = reference to function(const AProject: string): TArray<TAtlasIssueTestLinks>;

  /// <summary>Liest, ändert und speichert die Verknüpfungen aller Issues.</summary>
  TAtlasChecklistTestStore = class
  public const
    /// <summary>So viele Issues behält der Speicher.</summary>
    cMaxIssues = 200;
  private const
    cSectionKey = 'tests';
    cTrackerKey = 'tracker';
    cIssueKey = 'key';
  private
    /// <summary>Index des Issues AKey im Tracker ATracker; -1 ohne.</summary>
    class function IndexOf(const AStore: TArray<TAtlasIssueTestLinks>; const ATracker, AKey: string): Integer; static;
  public
    /// <summary>Kennung für ATracker zum Ziel ATarget: Server, bei GitHub dazu das Repository ("#12" gilt nur
    /// dort). Das Projekt eines YouTrack-Ziels zählt nicht.</summary>
    class function TrackerOf(const ATarget: TAtlasTrackerTarget): string; static;
    /// <summary>Verknüpfungen des Issues AKey im Tracker ATracker; leer ohne.</summary>
    class function LinksOf(const AStore: TArray<TAtlasIssueTestLinks>; const ATracker, AKey: string):
      TArray<TAtlasChecklistTestLink>; static;
    /// <summary>Erstes Projekt aus AProjects, dessen Speicher (AStoreOf) Verknüpfungen des Issues AKey hat; ''
    /// ohne.</summary>
    class function HomeOf(const AProjects: TArray<string>; const AStoreOf: TAtlasIssueTestStoreOf; const ATracker,
      AKey: string): string; static;
    /// <summary>Merkt ALinks für das Issue AKey; ohne Verknüpfungen entfällt der Eintrag.</summary>
    class procedure Put(var AStore: TArray<TAtlasIssueTestLinks>; const ATracker, AKey: string;
      const ALinks: TArray<TAtlasChecklistTestLink>); static;
    /// <summary>Schreibt AStore in den Abschnitt ASection; nichts, wenn er leer ist.</summary>
    class procedure WriteJson(ASection: TJSONObject; const AStore: TArray<TAtlasIssueTestLinks>); static;
    /// <summary>Speicher aus dem Abschnitt ASection (nil erlaubt); unvollständige Einträge entfallen.</summary>
    class function ReadJson(ASection: TJSONObject): TArray<TAtlasIssueTestLinks>; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Json,
  Atlas.IDE.Tracker.Issues.Internals.Notify,
  Atlas.IDE.Tracker.Issues.Internals.IssueCache,
  Atlas.IDE.Tracker.Issues.Internals.ChecklistTestLinks;

{ TAtlasChecklistTestStore }

class function TAtlasChecklistTestStore.TrackerOf(const ATarget: TAtlasTrackerTarget): string;
var
  mTarget: TAtlasTrackerTarget;
begin
  mTarget := ATarget;
  mTarget.Project := TAtlasTrackerNotify.UnseenProject(ATarget);
  Result := TAtlasTrackerIssueCache.TrackerId(mTarget);
end;

class function TAtlasChecklistTestStore.IndexOf(const AStore: TArray<TAtlasIssueTestLinks>;
  const ATracker, AKey: string): Integer;
begin
  for Result := 0 to High(AStore) do
  begin
    if SameText(AStore[Result].Tracker, ATracker) and SameText(AStore[Result].Key, AKey) then
    begin
      Exit;
    end;
  end;
  Result := -1;
end;

class function TAtlasChecklistTestStore.LinksOf(const AStore: TArray<TAtlasIssueTestLinks>;
  const ATracker, AKey: string): TArray<TAtlasChecklistTestLink>;
var
  mIndex: Integer;
begin
  Result := nil;
  mIndex := IndexOf(AStore, ATracker, AKey);
  if mIndex >= 0 then
  begin
    Result := AStore[mIndex].Links;
  end;
end;

class function TAtlasChecklistTestStore.HomeOf(const AProjects: TArray<string>;
  const AStoreOf: TAtlasIssueTestStoreOf; const ATracker, AKey: string): string;
var
  mProject: string;
begin
  Result := '';
  for mProject in AProjects do
  begin
    if IndexOf(AStoreOf(mProject), ATracker, AKey) >= 0 then
    begin
      Exit(mProject);
    end;
  end;
end;

class procedure TAtlasChecklistTestStore.Put(var AStore: TArray<TAtlasIssueTestLinks>; const ATracker, AKey: string;
  const ALinks: TArray<TAtlasChecklistTestLink>);
var
  mIndex: Integer;
  mEntry: TAtlasIssueTestLinks;
begin
  mIndex := IndexOf(AStore, ATracker, AKey);
  if mIndex >= 0 then
  begin
    Delete(AStore, mIndex, 1);
  end;
  if Length(ALinks) = 0 then
  begin
    Exit;
  end;
  mEntry.Tracker := ATracker;
  mEntry.Key := AKey;
  mEntry.Links := ALinks;
  AStore := AStore + [mEntry];
  if Length(AStore) > cMaxIssues then
  begin
    // Das zuletzt geänderte steht hinten.
    AStore := Copy(AStore, Length(AStore) - cMaxIssues, cMaxIssues);
  end;
end;

class procedure TAtlasChecklistTestStore.WriteJson(ASection: TJSONObject;
  const AStore: TArray<TAtlasIssueTestLinks>);
var
  mList: TJSONArray;
  mItem: TJSONObject;
  mEntry: TAtlasIssueTestLinks;
begin
  if Length(AStore) = 0 then
  begin
    Exit;
  end;
  mList := TJSONArray.Create;
  ASection.AddPair(cSectionKey, mList);
  for mEntry in AStore do
  begin
    mItem := TJSONObject.Create;
    mList.AddElement(mItem);
    mItem.AddPair(cTrackerKey, mEntry.Tracker);
    mItem.AddPair(cIssueKey, mEntry.Key);
    TAtlasChecklistTestLinks.WriteJson(mItem, mEntry.Links);
  end;
end;

class function TAtlasChecklistTestStore.ReadJson(ASection: TJSONObject): TArray<TAtlasIssueTestLinks>;
var
  mItem: TJSONObject;
  mTracker: string;
begin
  Result := nil;
  if ASection = nil then
  begin
    Exit;
  end;
  for mItem in TJsonRead.Objects(ASection, cSectionKey) do
  begin
    mTracker := TJsonRead.TrimmedText(mItem, cTrackerKey);
    if (mTracker <> '') and (TJsonRead.TrimmedText(mItem, cIssueKey) <> '') then
    begin
      Put(Result, mTracker, TJsonRead.TrimmedText(mItem, cIssueKey), TAtlasChecklistTestLinks.ReadJson(mItem));
    end;
  end;
end;

end.
