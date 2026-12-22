/// <summary>Adapter: erfüllt IAtlasIssueDrafts des Debuggers über „Issue anlegen“ des Trackers.</summary>
/// <remarks>
/// Fehler-Issue aus einer Exception, einem Absturz- oder Leckbericht (#2643), Rolle Adapters:
/// TAtlasIssueDraftsAdapter erfüllt IAtlasIssueDrafts aus Atlas.IDE.Base.Foundation.IssueDrafts (Debugger und Tracker
/// kennen sich nicht) und reicht an IAtlasNewIssueEntry (Atlas.IDE.Tracker.Issues.Contract.NewIssue) weiter. Anlegen
/// nur in der Shell des Moduls. Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Adapters.IssueDrafts;

interface

uses
  Atlas.Plugin.IssueDrafts.Contract,
  Atlas.IDE.Base.Foundation.IssueDrafts,
  Atlas.IDE.Tracker.Issues.Contract.NewIssue;

type
  TAtlasIssueDraftsAdapter = class(TInterfacedObject, IAtlasIssueDrafts)
  private
    FEntry: IAtlasNewIssueEntry;
  public
    /// <summary>Adapter, der an AEntry weiterreicht.</summary>
    constructor Create(const AEntry: IAtlasNewIssueEntry);
    /// <inheritdoc/>
    function Enabled: Boolean;
    /// <inheritdoc/>
    procedure OpenBugDraft(const ASource: TAtlasIssueDraftSource);
  end;

implementation

{ TAtlasIssueDraftsAdapter }

constructor TAtlasIssueDraftsAdapter.Create(const AEntry: IAtlasNewIssueEntry);
begin
  inherited Create;
  FEntry := AEntry;
end;

function TAtlasIssueDraftsAdapter.Enabled: Boolean;
begin
  Result := FEntry.BugsEnabled;
end;

procedure TAtlasIssueDraftsAdapter.OpenBugDraft(const ASource: TAtlasIssueDraftSource);
begin
  if Enabled then
  begin
    FEntry.FromBug(ASource);
  end;
end;

end.
