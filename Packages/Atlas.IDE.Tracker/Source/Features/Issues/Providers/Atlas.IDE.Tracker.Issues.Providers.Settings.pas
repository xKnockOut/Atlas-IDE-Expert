/// <summary>Einstellungen für Issues und Tracker hinter dem Vertrag der Oberfläche.</summary>
/// <remarks>
/// Setzt IAtlasIssuesSettings über TAtlasTrackerIssuesSettings um.</remarks>
unit Atlas.IDE.Tracker.Issues.Providers.Settings;

interface

uses
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Settings;

type
  /// <summary>Setzt IAtlasIssuesSettings um.</summary>
  TAtlasIssuesSettingsAccess = class(TInterfacedObject, IAtlasIssuesSettings)
  public
    /// <summary>Einstellungen des Moduls; jeder Aufruf liest den aktuellen Stand.</summary>
    class function Settings: IAtlasIssuesSettings; static;
    /// <inheritdoc/>
    function AddRule: IAtlasRegistration;
    /// <inheritdoc/>
    function LoginOffered: Boolean;
    /// <inheritdoc/>
    function PreviewOffered: Boolean;
    /// <inheritdoc/>
    function TimeTrackingOffered: Boolean;
    /// <inheritdoc/>
    function BoardOffered: Boolean;
    /// <inheritdoc/>
    function FlowMapOffered: Boolean;
    /// <inheritdoc/>
    function AttachOffered: Boolean;
    /// <inheritdoc/>
    function CreateIssueKey: Integer;
    /// <inheritdoc/>
    function CommitPattern: string;
    /// <inheritdoc/>
    function CiProvider: string;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Internals.Settings;

{ TAtlasIssuesSettingsAccess }

class function TAtlasIssuesSettingsAccess.Settings: IAtlasIssuesSettings;
begin
  Result := TAtlasIssuesSettingsAccess.Create;
end;

function TAtlasIssuesSettingsAccess.AddRule: IAtlasRegistration;
begin
  Result := TAtlasTrackerIssuesSettings.AddRule;
end;

function TAtlasIssuesSettingsAccess.LoginOffered: Boolean;
begin
  Result := TAtlasTrackerIssuesSettings.Current.TrackerLogin;
end;

function TAtlasIssuesSettingsAccess.PreviewOffered: Boolean;
begin
  Result := TAtlasTrackerIssuesSettings.Current.IssuesPreview;
end;

function TAtlasIssuesSettingsAccess.TimeTrackingOffered: Boolean;
begin
  Result := TAtlasTrackerIssuesSettings.Current.IssuesTimeTracking;
end;

function TAtlasIssuesSettingsAccess.BoardOffered: Boolean;
begin
  Result := TAtlasTrackerIssuesSettings.Current.IssuesBoard;
end;

function TAtlasIssuesSettingsAccess.FlowMapOffered: Boolean;
begin
  Result := TAtlasTrackerIssuesSettings.Current.IssuesFlowMap;
end;

function TAtlasIssuesSettingsAccess.AttachOffered: Boolean;
begin
  Result := TAtlasTrackerIssuesSettings.Current.IssuesAttach;
end;

function TAtlasIssuesSettingsAccess.CreateIssueKey: Integer;
begin
  Result := TAtlasTrackerIssuesSettings.Shared.CreateIssueKey;
end;

function TAtlasIssuesSettingsAccess.CommitPattern: string;
begin
  Result := TAtlasTrackerIssuesSettings.Current.IssuesCommitPattern;
end;

function TAtlasIssuesSettingsAccess.CiProvider: string;
begin
  Result := TAtlasTrackerIssuesSettings.Current.WelcomePageTestsCiProvider;
end;

end.
