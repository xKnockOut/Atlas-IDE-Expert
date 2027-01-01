/// <summary>Befehle an die laufende Sitzung hinter IAtlasIssuesCommands.</summary>
/// <remarks>
/// Reicht an TAtlasIdeIssueCommands, die Dienste der Sitzung und „Issue anlegen“ weiter.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.SessionCommands;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Session,
  Atlas.IDE.Tracker.Issues.Internals.IdeMyIssues,
  Atlas.IDE.Tracker.Issues.Internals.IdeNewIssue,
  Atlas.IDE.Tracker.Issues.Contract.Tags;

type
  /// <summary>Befehle; hält die Sitzung.</summary>
  TAtlasIssuesSessionCommands = class(TInterfacedObject, IAtlasIssuesCommands)
  private
    FIssues: TAtlasIdeIssues;
    /// <summary>Hält FIssues.</summary>
    FKeep: IInterface;
    FNewIssue: TAtlasIdeNewIssue;
    /// <summary>Hält FNewIssue.</summary>
    FNewIssueRef: IInterface;
  public
    /// <summary>Teil der Sitzung AIssues; ANewIssue: ihr „Issue anlegen“.</summary>
    constructor Create(AIssues: TAtlasIdeIssues; ANewIssue: TAtlasIdeNewIssue);
    /// <inheritdoc/>
    procedure ShowIssue(const ATarget: TAtlasTrackerTarget; const AKey: string);
    /// <inheritdoc/>
    procedure BrowseIssue(const ATarget: TAtlasTrackerTarget; const AKey: string);
    /// <inheritdoc/>
    procedure StartIssue(const ATarget: TAtlasTrackerTarget; const AKey: string);
    /// <inheritdoc/>
    procedure SetFilter(const ACaption: string; const AIssues: TArray<TAtlasTrackerIssue>);
    /// <inheritdoc/>
    function FilterTag(const ATarget: TAtlasTrackerTarget; const ATag: TAtlasIssueTag): Boolean;
    /// <inheritdoc/>
    procedure ShowPreviewPrompt;
    /// <inheritdoc/>
    procedure AttachPrompt;
    /// <inheritdoc/>
    procedure ShowBoard;
    /// <inheritdoc/>
    procedure ShowFlowMap;
    /// <inheritdoc/>
    procedure ShowTimeOpen;
    /// <inheritdoc/>
    procedure EnterCredentials;
    /// <inheritdoc/>
    function CanCreateIssue: Boolean;
    /// <inheritdoc/>
    procedure CreateIssue;
  end;

implementation

{ TAtlasIssuesSessionCommands }

constructor TAtlasIssuesSessionCommands.Create(AIssues: TAtlasIdeIssues; ANewIssue: TAtlasIdeNewIssue);
begin
  inherited Create;
  FIssues := AIssues;
  FKeep := AIssues;
  FNewIssue := ANewIssue;
  FNewIssueRef := ANewIssue;
end;

procedure TAtlasIssuesSessionCommands.ShowIssue(const ATarget: TAtlasTrackerTarget; const AKey: string);
begin
  FIssues.Commands.ShowIssue(ATarget, AKey);
end;

procedure TAtlasIssuesSessionCommands.BrowseIssue(const ATarget: TAtlasTrackerTarget; const AKey: string);
begin
  FIssues.Commands.BrowseIssue(ATarget, AKey);
end;

procedure TAtlasIssuesSessionCommands.StartIssue(const ATarget: TAtlasTrackerTarget; const AKey: string);
begin
  FIssues.Commands.StartIssue(ATarget, AKey);
end;

procedure TAtlasIssuesSessionCommands.SetFilter(const ACaption: string; const AIssues: TArray<TAtlasTrackerIssue>);
begin
  FIssues.Commands.SetFilter(ACaption, AIssues);
end;

function TAtlasIssuesSessionCommands.FilterTag(const ATarget: TAtlasTrackerTarget; const ATag: TAtlasIssueTag): Boolean;
begin
  Result := FIssues.Tools.FilterTag(ATarget, ATag);
end;

procedure TAtlasIssuesSessionCommands.ShowPreviewPrompt;
begin
  FIssues.Commands.ShowPreviewPrompt;
end;

procedure TAtlasIssuesSessionCommands.AttachPrompt;
begin
  FIssues.Commands.AttachPrompt;
end;

procedure TAtlasIssuesSessionCommands.ShowBoard;
begin
  if FIssues.Services.Board <> nil then
  begin
    FIssues.Services.Board.Show;
  end;
end;

procedure TAtlasIssuesSessionCommands.ShowFlowMap;
begin
  if FIssues.Services.FlowMap <> nil then
  begin
    FIssues.Services.FlowMap.Show;
  end;
end;

procedure TAtlasIssuesSessionCommands.ShowTimeOpen;
begin
  FIssues.Services.Tracking.ShowTimeOpen;
end;

procedure TAtlasIssuesSessionCommands.EnterCredentials;
begin
  FIssues.Query.EnterCredentialsForActive;
end;

function TAtlasIssuesSessionCommands.CanCreateIssue: Boolean;
begin
  Result := FNewIssue.Enabled;
end;

procedure TAtlasIssuesSessionCommands.CreateIssue;
begin
  FNewIssue.FromEditor;
end;

end.
