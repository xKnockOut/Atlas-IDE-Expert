/// <summary>Unterpunkt „Versionsverwaltung“ des Issue-Trackers im Optionsdialog: Beginnen, Branch-Muster, Basis,
/// Commit-Präfix.</summary>
/// <remarks>
/// Unterpunkt „Versionsverwaltung“ des Issue-Trackers im Optionsdialog (#1903): „Beginnen“, Branch-Muster, Basis des
/// Branchs und Commit-Präfix (issues.*, x-node issues.vcs). Sie gehören zur Arbeit an einem Issue, wirken aber nur
/// mit der Versionsverwaltung. Fehlt sie, legt der Anbieter keinen Abschnitt an: Der Unterpunkt fällt weg, die
/// Werte bleiben gespeichert. Ob sie da ist, fragt Available; das setzt die Composition über den Vertrag der
/// Versionsverwaltung (Atlas.UI.* bindet keine Atlas.IDE-Units ein). Den Namen des Moduls kennt der Tracker nicht.
/// Angemeldet wird der Abschnitt über TAtlasIdeTrackerBranchSettings (Atlas.IDE.Tracker.Shell.SettingsProvider).
/// </remarks>
unit Atlas.IDE.Tracker.Shell.SettingsBranches;

interface

uses
  System.SysUtils,
  Vcl.StdCtrls,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.IDE.Base.Core.SettingsSection;

type
  TAtlasTrackerBranchSection = class(TAtlasSettingsSection)
  public const
    cCommitPatternKey = 'issues.commitPattern';
  public class var
    /// <summary>Ist die Versionsverwaltung da? Setzt die Composition; nil = nein.</summary>
    Available: TFunc<Boolean>;
  private
    FCommitPattern: TEdit;
  protected
    procedure BuildRows; override;
  public
    function OwnerId: string; override;
    function AreaId: string; override;
    procedure Save(const AValues: IAtlasSettingsValues); override;
    procedure Close; override;
    /// <summary>Ist die Versionsverwaltung da (Available gesetzt und True)?</summary>
    class function IsAvailable: Boolean;
    /// <summary>Feld für das Commit-Präfix (issues.commitPattern); nil nach Close.</summary>
    property CommitPattern: TEdit read FCommitPattern;
  end;

implementation

uses
  Atlas.IDE.Tracker.Shell.SettingsSection,
  Atlas.IDE.Tracker.Shell.Texts,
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

function TAtlasTrackerBranchSection.OwnerId: string;
begin
  Result := TAtlasTrackerSettingsSection.cOwnerId;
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

class function TAtlasTrackerBranchSection.IsAvailable: Boolean;
begin
  Result := Assigned(Available) and Available();
end;

end.
