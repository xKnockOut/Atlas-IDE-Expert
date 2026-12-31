/// <summary>„Meine Issues“ auf ein Tag eingrenzen: Klick auf einen Tag-Chip (#3803).</summary>
/// <remarks>
/// Ein Weg für die Kachel und das Fenster „Atlas-Issue“. Zeigt die Kachel „Alle zusammen“, gilt der Filter der
/// gemeinsamen Liste, der keinen Tracker fragt. Sonst kommt der Suchtext des Tags zum zusätzlichen Filter (#2438)
/// des Projekts; „Alle“ oder ein anderes Tracker-Projekt schaltet dafür um wie die Klappliste „Tracker-Projekt“.
/// Abfragen muss der Aufrufer. Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IdeTagFilter;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Tags,
  Atlas.IDE.Tracker.Issues.Internals.IssuesContext;

type
  /// <summary>Filter nach einem Tag.</summary>
  TAtlasIdeTagFilter = class
  public
    /// <summary>„Meine Issues“ von AContext auf Issues mit dem Tag ATag des Trackers ATarget eingrenzen; ein Filter
    /// der Sprint-Kachel fällt weg, der übrige zusätzliche Filter bleibt. False, wenn die Kachel diesen Tracker nicht
    /// zeigen kann oder er keine Tags kennt; dann ist nichts geändert.</summary>
    class function ApplyTo(AContext: TAtlasIdeIssuesContext; const ATarget: TAtlasTrackerTarget;
      const ATag: TAtlasIssueTag): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.TagAccess,
  Atlas.IDE.Tracker.Issues.Internals.MyIssuesPlan,
  Atlas.IDE.Tracker.Issues.Internals.QueryNarrowing,
  Atlas.IDE.Tracker.Issues.Internals.Settings;

/// <summary>Gehört eines der Projekte AProjects zum Tracker ATarget?</summary>
function Covers(AContext: TAtlasIdeIssuesContext; const AProjects: TArray<string>;
  const ATarget: TAtlasTrackerTarget): Boolean;
var
  mTargets: TArray<TAtlasTrackerTarget>;
  mIndex: Integer;
begin
  SetLength(mTargets, Length(AProjects));
  for mIndex := 0 to High(AProjects) do
  begin
    mTargets[mIndex] := AContext.TargetOf(AProjects[mIndex]);
  end;
  Result := TAtlasMyIssuesPlan.ProjectOfTracker(AProjects, mTargets, ATarget) <> '';
end;

/// <summary>Zeigt die Kachel genau ein Projekt und gehört es zum Tracker ATarget?</summary>
function ShowsAlone(AContext: TAtlasIdeIssuesContext; const ATarget: TAtlasTrackerTarget): Boolean;
begin
  Result := not AContext.Selection.AllMode and
    Covers(AContext, TArray<string>.Create(AContext.Selection.CurrentProject), ATarget);
end;

/// <summary>Eintrag der Klappliste „Tracker-Projekt“ für ATarget: eine Zeile aus issues.projects, sonst „Automatisch“
/// (''), wenn das Projekt der IDE dazugehört; False ohne beides.</summary>
function FindChoice(AContext: TAtlasIdeIssuesContext; const ATarget: TAtlasTrackerTarget; out AKey: string): Boolean;
var
  mChoice: TAtlasTrackerChoice;
begin
  AKey := '';
  for mChoice in AContext.Selection.Choices do
  begin
    if Covers(AContext, TArray<string>.Create(mChoice.Match), ATarget) then
    begin
      AKey := mChoice.Key;
      Exit(True);
    end;
  end;
  Result := Covers(AContext, TArray<string>.Create(AContext.Selection.AutomaticProject), ATarget);
end;

/// <summary>Kachel auf das Projekt zu ATarget stellen, wenn sie es nicht schon allein zeigt; False, wenn das nicht
/// geht.</summary>
function ShowProject(AContext: TAtlasIdeIssuesContext; const ATarget: TAtlasTrackerTarget): Boolean;
var
  mKey, mBefore: string;
begin
  Result := ShowsAlone(AContext, ATarget);
  // Ohne die Klappliste gilt immer „Automatisch“, eine Wahl bliebe ohne Wirkung.
  if not Result and TAtlasTrackerIssuesSettings.Current.IssuesProjectPicker and FindChoice(AContext, ATarget, mKey) then
  begin
    mBefore := TAtlasTrackerIssuesSettings.Stored.IssuesWelcomeProject;
    AContext.Selection.Choose(mKey);
    Result := ShowsAlone(AContext, ATarget);
    if not Result then
    begin
      // Die Wahl blieb ohne Wirkung, z. B. weil eine .atlas sie vorgibt.
      AContext.Selection.Choose(mBefore);
    end;
  end;
end;

/// <summary>„Alle zusammen“ auf das Label bzw. Tag AName beschränken; die übrigen Filter bleiben.</summary>
procedure FilterTogether(AContext: TAtlasIdeIssuesContext; const AName: string);
var
  mFilter: TAtlasMergeFilter;
begin
  mFilter := AContext.Selection.Filter;
  mFilter.LabelName := AName;
  AContext.Selection.SetTogether(AContext.Selection.Order, mFilter);
end;

{ TAtlasIdeTagFilter }

class function TAtlasIdeTagFilter.ApplyTo(AContext: TAtlasIdeIssuesContext; const ATarget: TAtlasTrackerTarget;
  const ATag: TAtlasIssueTag): Boolean;
var
  mTags: IAtlasTrackerTags;
  mTogether: Boolean;
begin
  if not AContext.Started or not TAtlasIdeIssuesTargets.Active or
    not Supports(AContext.ProviderOf(ATarget.Provider), IAtlasTrackerTags, mTags) then
  begin
    Exit(False);
  end;
  mTogether := AContext.Selection.TogetherMode and Covers(AContext, AContext.Selection.Projects, ATarget);
  Result := mTogether or ShowProject(AContext, ATarget);
  if not Result then
  begin
    Exit;
  end;
  // Der Filter der Sprint-Kachel (#1277) ersetzt die Zeilen und verdeckte den neuen.
  AContext.Filter := Default(TAtlasIssuesFilter);
  if mTogether then
  begin
    FilterTogether(AContext, ATag.Name);
  end
  else
  begin
    AContext.Selection.Narrow(TAtlasQueryNarrowing.Added(ATarget.Provider,
      AContext.Selection.ExtraOf(AContext.Selection.CurrentProject), mTags.TagQuery(ATag)));
  end;
end;

end.
