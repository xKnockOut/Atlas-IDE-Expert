/// <summary>Unterpunkt „Versionsverwaltung“ des Issue-Trackers im Optionsdialog: Beginnen, Branch-Muster, Basis,
/// Commit-Präfix.</summary>
/// <remarks>
/// Unterpunkt „Versionsverwaltung“ des Issue-Trackers im Optionsdialog (#1903): „Beginnen“, Branch-Muster, Basis des
/// Branchs und Commit-Präfix (issues.*, x-node issues.vcs). Sie gehören zur Arbeit an einem Issue, wirken aber nur
/// mit der Versionsverwaltung. Ob es sie gibt, prüft Atlas.IDE.Tracker.Shell.SettingsBranches, das den Abschnitt
/// anlegt: Fehlt sie, fällt der Unterpunkt weg, die Werte bleiben gespeichert.
/// </remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.SettingsBranches;

interface

uses
  Vcl.StdCtrls,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.Vcl.Options.Section;

type
  TAtlasTrackerBranchSection = class(TAtlasOptionsSection)
  public const
    cCommitPatternKey = 'issues.commitPattern';
  private
    FCommitPattern: TEdit;
  protected
    procedure BuildRows; override;
  public
    function AreaId: string; override;
    procedure Save(const AValues: IAtlasSettingsValues); override;
    procedure Close; override;
    /// <summary>Feld für das Commit-Präfix (issues.commitPattern); nil nach Close.</summary>
    property CommitPattern: TEdit read FCommitPattern;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Hosting.SettingsSection,
  Atlas.IDE.Tracker.Issues.Hosting.SettingsTexts,
  Atlas.IDE.Tracker.Issues.Contract.Settings;

{ TAtlasTrackerBranchSection }

procedure TAtlasTrackerBranchSection.BuildRows;
begin
  Choice('issues.start', TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesStart),
    TArray<string>.Create(TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesStartBranch),
    TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesStartRemember)),
    TArray<string>.Create(TAtlasIssuesOptionNames.cIssuesStartBranch,
      TAtlasIssuesOptionNames.cIssuesStartRemember));
  Line('issues.branchPattern', TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesBranchPattern));
  Line('issues.branchBase', TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesBranchBase));
  FCommitPattern := Line(cCommitPatternKey, TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesCommitPattern));
end;

function TAtlasTrackerBranchSection.AreaId: string;
begin
  Result := TAtlasTrackerSettingsSection.cAreaId;
end;

procedure TAtlasTrackerBranchSection.Save(const AValues: IAtlasSettingsValues);
begin
  // Nicht gekürzt: Das Leerzeichen am Ende von "{kennung} " trennt Kennung und Nachricht.
  if not Closed and (FCommitPattern <> nil) then
  begin
    AValues.WriteString(cCommitPatternKey, FCommitPattern.Text);
  end;
end;

procedure TAtlasTrackerBranchSection.Close;
begin
  FCommitPattern := nil;
  inherited Close;
end;

end.
