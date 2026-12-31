/// <summary>Merge-Risiken (#3637) für andere Module: IAtlasMergeRisks über das Feature MergeRisks.</summary>
unit Atlas.IDE.VersionControl.Adapters.MergeRisks;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.MergeRisks;

type
  /// <summary>IAtlasMergeRisks; solange der Teil „Vcs“ nicht läuft, tut das Feature nichts.</summary>
  TAtlasMergeRisksAdapter = class(TInterfacedObject, IAtlasMergeRisks)
  private
    FIssueEnded: TProc<string>;
  public
    /// <summary>AIssueEnded bekommt die Projektdatei eines beendeten Issues.</summary>
    constructor Create(const AIssueEnded: TProc<string>);
    /// <inheritdoc/>
    procedure IssueEnded(const AProject: string);
  end;

implementation

{ TAtlasMergeRisksAdapter }

constructor TAtlasMergeRisksAdapter.Create(const AIssueEnded: TProc<string>);
begin
  inherited Create;
  FIssueEnded := AIssueEnded;
end;

procedure TAtlasMergeRisksAdapter.IssueEnded(const AProject: string);
begin
  FIssueEnded(AProject);
end;

end.
