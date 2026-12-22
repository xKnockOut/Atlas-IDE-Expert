/// <summary>Adapter: erfüllt IAtlasIssueHandoff für das Modul Lesezeichen über den Tracker.</summary>
/// <remarks>
/// Notiz an ein Issue weitergeben (#3336), Rolle Adapters: TAtlasIssueHandoffAdapter erfüllt IAtlasIssueHandoff aus
/// Atlas.IDE.Base.Foundation.IssueHandoff (Lesezeichen und Tracker kennen sich nicht) und reicht an
/// IAtlasTrackerIssueHandoff (Atlas.IDE.Tracker.Issues.Contract.IssueHandoff) weiter. Anlegen nur in der Shell des
/// Moduls. Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Adapters.IssueHandoff;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.IssueHandoff,
  Atlas.IDE.Tracker.Issues.Contract.IssueHandoff;

type
  /// <summary>Vertrag von Base auf den Vertrag des Features Issues.</summary>
  TAtlasIssueHandoffAdapter = class(TInterfacedObject, IAtlasIssueHandoff)
  private
    /// <summary>Logik des Features.</summary>
    FHandoff: IAtlasTrackerIssueHandoff;
  public
    /// <summary>Adapter, der an AHandoff weiterreicht.</summary>
    constructor Create(const AHandoff: IAtlasTrackerIssueHandoff);
    /// <inheritdoc/>
    function CanCreate(const AProject: string): Boolean;
    /// <inheritdoc/>
    function CanComment(const AProject: string): Boolean;
    /// <inheritdoc/>
    procedure CreateIssue(const ANote: TAtlasIssueHandoffNote; const ACreated: TProc);
    /// <inheritdoc/>
    function KnownIssues(const AProject: string): TArray<TAtlasIssueHandoffIssue>;
    /// <inheritdoc/>
    procedure CommentIssue(const AKey: string; const ANote: TAtlasIssueHandoffNote; const ASent: TProc);
    /// <inheritdoc/>
    procedure Forget;
  end;

implementation

{ TAtlasIssueHandoffAdapter }

constructor TAtlasIssueHandoffAdapter.Create(const AHandoff: IAtlasTrackerIssueHandoff);
begin
  inherited Create;
  FHandoff := AHandoff;
end;

function TAtlasIssueHandoffAdapter.CanCreate(const AProject: string): Boolean;
begin
  Result := FHandoff.CanCreate(AProject);
end;

function TAtlasIssueHandoffAdapter.CanComment(const AProject: string): Boolean;
begin
  Result := FHandoff.CanComment(AProject);
end;

procedure TAtlasIssueHandoffAdapter.CreateIssue(const ANote: TAtlasIssueHandoffNote; const ACreated: TProc);
begin
  FHandoff.CreateIssue(ANote, ACreated);
end;

function TAtlasIssueHandoffAdapter.KnownIssues(const AProject: string): TArray<TAtlasIssueHandoffIssue>;
begin
  Result := FHandoff.KnownIssues(AProject);
end;

procedure TAtlasIssueHandoffAdapter.CommentIssue(const AKey: string; const ANote: TAtlasIssueHandoffNote;
  const ASent: TProc);
begin
  FHandoff.CommentIssue(AKey, ANote, ASent);
end;

procedure TAtlasIssueHandoffAdapter.Forget;
begin
  FHandoff.Forget;
end;

end.
