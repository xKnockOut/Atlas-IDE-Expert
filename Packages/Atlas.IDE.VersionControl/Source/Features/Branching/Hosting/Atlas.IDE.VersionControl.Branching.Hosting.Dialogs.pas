/// <summary>Dialoge zu „Branch anlegen“ als IAtlasVcsBranchingDialogs über TAtlasIdeBranching.</summary>
unit Atlas.IDE.VersionControl.Branching.Hosting.Dialogs;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Base.Foundation.VersionControl,
  Atlas.IDE.VersionControl.Branching.Contract,
  Atlas.IDE.VersionControl.Branching.Hosting.Flow;

type
  /// <summary>IAtlasVcsBranchingDialogs über ein eigenes TAtlasIdeBranching.</summary>
  TAtlasVcsBranchingDialogs = class(TInterfacedObject, IAtlasVcsBranchingDialogs)
  private
    FBranching: TAtlasIdeBranching;
    /// <summary>Hält FBranching.</summary>
    FKeep: IInterface;
  public
    /// <summary>Dialoge mit den Diensten AServices aus der Shell.</summary>
    constructor Create(const AServices: TAtlasVcsBranchingServices);
    /// <inheritdoc/>
    procedure CreateBranchFor(const AProject: string; const ADone: TProc);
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

uses
  Atlas.IDE.VersionControl.Branching.Hosting.Captions;

{ TAtlasVcsBranchingDialogs }

constructor TAtlasVcsBranchingDialogs.Create(const AServices: TAtlasVcsBranchingServices);
begin
  inherited Create;
  FBranching := TAtlasIdeBranching.Create(AServices);
  FKeep := FBranching;
end;

procedure TAtlasVcsBranchingDialogs.CreateBranchFor(const AProject: string; const ADone: TProc);
begin
  FBranching.CreateFor(AProject, ADone);
end;

function TAtlasVcsBranchingDialogs.AskBranch(const AAsk: TAtlasVcsBranchAsk; out ARequest: TAtlasVcsBranchRequest;
  out ANeverAsk: Boolean): Boolean;
begin
  Result := FBranching.Ask(AAsk.Folder, AAsk.Facts, TAtlasIdeBranching.Setup(AAsk.Name, AAsk.Message,
    AAsk.Key, AAsk.Svn, AAsk.OfferNeverAsk), ARequest, ANeverAsk);
end;

function TAtlasVcsBranchingDialogs.SvnOptions(const AProject: string): TAtlasVcsSvnBranchOptions;
begin
  Result := TAtlasIdeBranching.SvnOptions(AProject);
end;

function TAtlasVcsBranchingDialogs.GitOptions: TAtlasVcsGitBranchOptions;
begin
  Result := TAtlasIdeBranching.GitOptions;
end;

procedure TAtlasVcsBranchingDialogs.OfferOpen(const AProject, ARoot, AFolder: string);
begin
  FBranching.OfferOpen(AProject, ARoot, AFolder);
end;

function TAtlasVcsBranchingDialogs.ServerState(AOutcome: TAtlasVcsOutcome): string;
begin
  Result := TAtlasVcsBranchingCaptions.ServerState(AOutcome);
end;

function TAtlasVcsBranchingDialogs.AskLocal(const AFacts: TAtlasVcsBranchFacts; const ARequest: TAtlasVcsBranchRequest;
  const ASteps: TArray<TAtlasVcsBranchStep>; const ARun: TAtlasVcsBranchRun;
  out AFallback: TAtlasVcsBranchRequest): Boolean;
begin
  Result := TAtlasIdeBranching.AskLocal(AFacts, ARequest, ASteps, ARun, AFallback);
end;

function TAtlasVcsBranchingDialogs.AskUncommitted(AChanges: Integer; const AName: string; out AStash: Boolean): Boolean;
begin
  Result := TAtlasIdeBranching.AskUncommitted(AChanges, AName, AStash);
end;

function TAtlasVcsBranchingDialogs.WorktreeProject(const AProject, ARoot, AFolder: string): string;
begin
  Result := TAtlasIdeBranching.WorktreeProject(AProject, ARoot, AFolder);
end;

function TAtlasVcsBranchingDialogs.OfferWorktree(const AName, AFolder, ATarget: string): Boolean;
begin
  Result := TAtlasIdeBranching.OfferWorktree(AName, AFolder, ATarget);
end;

procedure TAtlasVcsBranchingDialogs.StopAsking;
begin
  TAtlasIdeBranching.StopAsking;
end;

procedure TAtlasVcsBranchingDialogs.RebuildIndex;
begin
  FBranching.RebuildIndex;
end;

function TAtlasVcsBranchingDialogs.Progress(AKind: TAtlasVcsKind): TAtlasVcsBranchProgress;
begin
  Result := FBranching.Progress(AKind);
end;

function TAtlasVcsBranchingDialogs.FailureText(AKind: TAtlasVcsKind; const ASteps: TArray<TAtlasVcsBranchStep>;
  const ARun: TAtlasVcsBranchRun): string;
begin
  Result := TAtlasVcsBranchingCaptions.FailureText(AKind, ASteps, ARun);
end;

end.
