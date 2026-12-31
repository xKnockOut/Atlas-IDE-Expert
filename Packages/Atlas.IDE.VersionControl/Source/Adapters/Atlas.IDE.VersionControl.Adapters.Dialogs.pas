/// <summary>Dialoge der Versionsverwaltung für Base: IAtlasVcsDialogs über „Branch anlegen“ und
/// „Arbeitskopien“.</summary>
/// <remarks>
/// Dialoge der Versionsverwaltung für Base (#1891): TAtlasVcsDialogsAdapter erfüllt IAtlasVcsDialogs
/// (Atlas.IDE.Base.Foundation.VersionControl) über IAtlasVcsBranchingDialogs (Branch anlegen) und den Dialog
/// „Arbeitskopien“, den die Shell hereinreicht. Die Composition setzt ihn bei TAtlasIdeVcs ein, solange der Teil „Vcs“
/// läuft.</remarks>
unit Atlas.IDE.VersionControl.Adapters.Dialogs;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Base.Foundation.VersionControl,
  Atlas.IDE.VersionControl.Branching.Contract;

type
  /// <summary>Zeigt den Dialog „Arbeitskopien“ für AProject; ADone nach Änderungen.</summary>
  TAtlasVcsShowWorkingCopies = reference to procedure(const AProject: string; const ADone: TProc);

  /// <summary>IAtlasVcsDialogs über die Dialoge der Features Branching und WorkingCopies.</summary>
  TAtlasVcsDialogsAdapter = class(TInterfacedObject, IAtlasVcsDialogs)
  private
    FBranching: IAtlasVcsBranchingDialogs;
    FWorkingCopies: TAtlasVcsShowWorkingCopies;
  public
    /// <summary>ABranching: Dialoge zu „Branch anlegen“, AWorkingCopies: Dialog „Arbeitskopien“.</summary>
    constructor Create(const ABranching: IAtlasVcsBranchingDialogs; const AWorkingCopies: TAtlasVcsShowWorkingCopies);
    /// <inheritdoc/>
    procedure CreateBranchFor(const AProject: string; const ADone: TProc);
    /// <inheritdoc/>
    procedure ShowWorkingCopies(const AProject: string; const ADone: TProc);
    /// <inheritdoc/>
    function AskBranch(const AAsk: TAtlasVcsBranchAsk; out ARequest: TAtlasVcsBranchRequest;
      out ANeverAsk: Boolean): Boolean;
    /// <inheritdoc/>
    function SvnOptions(const AProject: string): TAtlasVcsSvnBranchOptions;
    /// <inheritdoc/>
    function GitOptions: TAtlasVcsGitBranchOptions;
    /// <inheritdoc/>
    procedure OfferOpen(const AProject, ARoot, AFolder: string);
    /// <inheritdoc/>
    function ServerState(AOutcome: TAtlasVcsOutcome): string;
    /// <inheritdoc/>
    function AskLocal(const AFacts: TAtlasVcsBranchFacts; const ARequest: TAtlasVcsBranchRequest;
      const ASteps: TArray<TAtlasVcsBranchStep>; const ARun: TAtlasVcsBranchRun;
      out AFallback: TAtlasVcsBranchRequest): Boolean;
    /// <inheritdoc/>
    function AskUncommitted(AChanges: Integer; const AName: string; out AStash: Boolean): Boolean;
    /// <inheritdoc/>
    function WorktreeProject(const AProject, ARoot, AFolder: string): string;
    /// <inheritdoc/>
    function OfferWorktree(const AName, AFolder, ATarget: string): Boolean;
    /// <inheritdoc/>
    procedure StopAsking;
    /// <inheritdoc/>
    procedure RebuildIndex;
    /// <inheritdoc/>
    function Progress(AKind: TAtlasVcsKind): TAtlasVcsBranchProgress;
    /// <inheritdoc/>
    function FailureText(AKind: TAtlasVcsKind; const ASteps: TArray<TAtlasVcsBranchStep>;
      const ARun: TAtlasVcsBranchRun): string;
  end;

implementation

{ TAtlasVcsDialogsAdapter }

constructor TAtlasVcsDialogsAdapter.Create(const ABranching: IAtlasVcsBranchingDialogs;
  const AWorkingCopies: TAtlasVcsShowWorkingCopies);
begin
  inherited Create;
  FBranching := ABranching;
  FWorkingCopies := AWorkingCopies;
end;

procedure TAtlasVcsDialogsAdapter.CreateBranchFor(const AProject: string; const ADone: TProc);
begin
  FBranching.CreateBranchFor(AProject, ADone);
end;

procedure TAtlasVcsDialogsAdapter.ShowWorkingCopies(const AProject: string; const ADone: TProc);
begin
  FWorkingCopies(AProject, ADone);
end;

function TAtlasVcsDialogsAdapter.AskBranch(const AAsk: TAtlasVcsBranchAsk; out ARequest: TAtlasVcsBranchRequest;
  out ANeverAsk: Boolean): Boolean;
begin
  Result := FBranching.AskBranch(AAsk, ARequest, ANeverAsk);
end;

function TAtlasVcsDialogsAdapter.SvnOptions(const AProject: string): TAtlasVcsSvnBranchOptions;
begin
  Result := FBranching.SvnOptions(AProject);
end;

function TAtlasVcsDialogsAdapter.GitOptions: TAtlasVcsGitBranchOptions;
begin
  Result := FBranching.GitOptions;
end;

procedure TAtlasVcsDialogsAdapter.OfferOpen(const AProject, ARoot, AFolder: string);
begin
  FBranching.OfferOpen(AProject, ARoot, AFolder);
end;

function TAtlasVcsDialogsAdapter.ServerState(AOutcome: TAtlasVcsOutcome): string;
begin
  Result := FBranching.ServerState(AOutcome);
end;

function TAtlasVcsDialogsAdapter.AskLocal(const AFacts: TAtlasVcsBranchFacts; const ARequest: TAtlasVcsBranchRequest;
  const ASteps: TArray<TAtlasVcsBranchStep>; const ARun: TAtlasVcsBranchRun;
  out AFallback: TAtlasVcsBranchRequest): Boolean;
begin
  Result := FBranching.AskLocal(AFacts, ARequest, ASteps, ARun, AFallback);
end;

function TAtlasVcsDialogsAdapter.AskUncommitted(AChanges: Integer; const AName: string; out AStash: Boolean): Boolean;
begin
  Result := FBranching.AskUncommitted(AChanges, AName, AStash);
end;

function TAtlasVcsDialogsAdapter.WorktreeProject(const AProject, ARoot, AFolder: string): string;
begin
  Result := FBranching.WorktreeProject(AProject, ARoot, AFolder);
end;

function TAtlasVcsDialogsAdapter.OfferWorktree(const AName, AFolder, ATarget: string): Boolean;
begin
  Result := FBranching.OfferWorktree(AName, AFolder, ATarget);
end;

procedure TAtlasVcsDialogsAdapter.StopAsking;
begin
  FBranching.StopAsking;
end;

procedure TAtlasVcsDialogsAdapter.RebuildIndex;
begin
  FBranching.RebuildIndex;
end;

function TAtlasVcsDialogsAdapter.Progress(AKind: TAtlasVcsKind): TAtlasVcsBranchProgress;
begin
  Result := FBranching.Progress(AKind);
end;

function TAtlasVcsDialogsAdapter.FailureText(AKind: TAtlasVcsKind; const ASteps: TArray<TAtlasVcsBranchStep>;
  const ARun: TAtlasVcsBranchRun): string;
begin
  Result := FBranching.FailureText(AKind, ASteps, ARun);
end;

end.
