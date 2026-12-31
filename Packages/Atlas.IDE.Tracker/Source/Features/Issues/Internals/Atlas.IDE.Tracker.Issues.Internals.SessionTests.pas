/// <summary>Testläufe an die laufende Sitzung hinter IAtlasIssuesTests.</summary>
/// <remarks>
/// Die Shell meldet hier das Ende der Läufe und das Kommen und Gehen des Moduls Tests.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.SessionTests;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.Session,
  Atlas.IDE.Tracker.Issues.Contract.Review,
  Atlas.IDE.Tracker.Issues.Internals.IdeMyIssues;

type
  /// <summary>Ziele der Testläufe; hält die Sitzung.</summary>
  TAtlasIssuesSessionTests = class(TInterfacedObject, IAtlasIssuesTests)
  private
    FIssues: TAtlasIdeIssues;
    /// <summary>Hält FIssues.</summary>
    FKeep: IInterface;
  public
    /// <summary>Teil der Sitzung AIssues.</summary>
    constructor Create(AIssues: TAtlasIdeIssues);
    /// <inheritdoc/>
    procedure Refresh;
    /// <inheritdoc/>
    procedure ChecklistFinished;
    /// <inheritdoc/>
    procedure FinishCheckFinished;
    /// <inheritdoc/>
    function Review: IAtlasReviewTests;
  end;

implementation

{ TAtlasIssuesSessionTests }

constructor TAtlasIssuesSessionTests.Create(AIssues: TAtlasIdeIssues);
begin
  inherited Create;
  FIssues := AIssues;
  FKeep := AIssues;
end;

procedure TAtlasIssuesSessionTests.Refresh;
begin
  FIssues.Services.Preview.Parts.Tests.Refresh;
end;

procedure TAtlasIssuesSessionTests.ChecklistFinished;
begin
  FIssues.Services.Preview.Parts.Tests.TestsFinished;
end;

procedure TAtlasIssuesSessionTests.FinishCheckFinished;
begin
  FIssues.Services.Finish.TestsFinished;
end;

function TAtlasIssuesSessionTests.Review: IAtlasReviewTests;
begin
  Result := nil;
  if FIssues.Services.Tracking.Review <> nil then
  begin
    Result := FIssues.Services.Tracking.Review;
  end;
end;

end.
