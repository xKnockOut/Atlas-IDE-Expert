/// <summary>Adapter: erfüllt IAtlasIssueLinks für die Doku-Ansichten über den Tracker.</summary>
/// <remarks>
/// Issue-Links in Begründungen (#1123), Rolle Adapters: TAtlasIssueLinksAdapter erfüllt IAtlasIssueLinks aus
/// Atlas.IDE.Base.Foundation.IssueLinks (Editor, Hilfe und Tracker kennen sich nicht) und reicht an
/// IAtlasTrackerIssueLinks (Atlas.IDE.Tracker.Issues.Contract.IssueLinks) weiter. Anlegen nur in der Shell des Moduls.
/// Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Adapters.IssueLinks;

interface

uses
  Atlas.IDE.Base.Foundation.IssueLinks,
  Atlas.IDE.Tracker.Issues.Contract.IssueLinks;

type
  /// <summary>Vertrag von Base auf den Vertrag des Features Issues.</summary>
  TAtlasIssueLinksAdapter = class(TInterfacedObject, IAtlasIssueLinks)
  private
    /// <summary>Logik des Features.</summary>
    FLinks: IAtlasTrackerIssueLinks;
  public
    /// <summary>Adapter, der an ALinks weiterreicht.</summary>
    constructor Create(const ALinks: IAtlasTrackerIssueLinks);
    /// <inheritdoc/>
    function Url(const AKey: string): string;
  end;

implementation

{ TAtlasIssueLinksAdapter }

constructor TAtlasIssueLinksAdapter.Create(const ALinks: IAtlasTrackerIssueLinks);
begin
  inherited Create;
  FLinks := ALinks;
end;

function TAtlasIssueLinksAdapter.Url(const AKey: string): string;
begin
  Result := FLinks.Url(AKey);
end;

end.
