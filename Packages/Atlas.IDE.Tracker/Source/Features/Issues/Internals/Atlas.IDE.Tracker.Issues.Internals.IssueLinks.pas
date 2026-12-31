/// <summary>Issue-Adressen der laufenden Sitzung hinter IAtlasTrackerIssueLinks.</summary>
/// <remarks>
/// Issue-Links in Begründungen (#1123). Eine gezeigte Doku oder die Registry kann den Dienst noch halten, wenn die
/// Sitzung endet: Nach Detach antwortet er leer. Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssueLinks;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.IssueLinks,
  Atlas.IDE.Tracker.Issues.Internals.IssueCommands;

type
  /// <summary>Adressen aus den Befehlen der Sitzung.</summary>
  TAtlasTrackerIssueLinks = class(TInterfacedObject, IAtlasTrackerIssueLinks)
  private
    /// <summary>Befehle der Sitzung; nil nach Detach.</summary>
    FCommands: TAtlasIdeIssueCommands;
  public
    /// <summary>ACommands gehört der Sitzung und lebt bis Detach.</summary>
    constructor Create(ACommands: TAtlasIdeIssueCommands);
    /// <inheritdoc/>
    function Url(const AKey: string): string;
    /// <summary>Löst von der Sitzung; danach antwortet Url leer.</summary>
    procedure Detach;
  end;

implementation

{ TAtlasTrackerIssueLinks }

constructor TAtlasTrackerIssueLinks.Create(ACommands: TAtlasIdeIssueCommands);
begin
  inherited Create;
  FCommands := ACommands;
end;

function TAtlasTrackerIssueLinks.Url(const AKey: string): string;
begin
  Result := '';
  if FCommands <> nil then
  begin
    Result := FCommands.IssueUrl(AKey);
  end;
end;

procedure TAtlasTrackerIssueLinks.Detach;
begin
  FCommands := nil;
end;

end.
