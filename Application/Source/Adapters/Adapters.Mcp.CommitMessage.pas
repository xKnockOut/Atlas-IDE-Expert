/// <summary>Adapter zwischen Mcp und dem Host: suggest_commit_message schlägt eine Commit-Nachricht vor.</summary>
/// <remarks>
/// Host-Adapter zwischen Mcp und dem Host: suggest_commit_message (#2587) fragt den Vorschlag über
/// IMcpCommitMessage, der Host bildet ihn wie TCoreCommitMessage aus den nicht übertragenen Änderungen laut Git oder
/// SVN nach vcs.* des Arbeitsbereichs, mit split die Aufteilung in Commits (#2589, TCoreCommitMessage.SuggestSplit).
/// Erzeugt nur in Shell.* und in Tests; kennt nur die Mcp-Contracts und den Host.</remarks>
unit Adapters.Mcp.CommitMessage;

interface

uses
  System.SysUtils,
  Atlas.Common.Logging.Contract,
  Mcp.Contract.CommitMessage,
  Mcp.Contract.Workspace,
  Core.VersionControlChanges;

type
  /// <summary>Vorschlag einer Commit-Nachricht über TCoreCommitMessage.</summary>
  TMcpCommitMessageAdapter = class(TInterfacedObject, IMcpCommitMessage)
  private
    /// <summary>Arbeitsbereich mit den Einstellungen vcs.*.</summary>
    FWorkspace: IMcpWorkspace;
    /// <summary>Neuer Zugang zur Versionsverwaltung je Anfrage.</summary>
    FAccess: TFunc<TCoreVcsAccess>;
    /// <summary>Protokoll für Dateien, die im Vorschlag fehlen; nil ohne.</summary>
    FLogger: ILogger;
  public
    /// <summary>AWorkspace liefert die Einstellungen vcs.*; AAccess für jede Anfrage einen neuen Zugang zur
    /// Versionsverwaltung; ALogger nennt Dateien, die sich nicht lesen ließen.</summary>
    constructor Create(const AWorkspace: IMcpWorkspace; const AAccess: TFunc<TCoreVcsAccess>;
      const ALogger: ILogger = nil);
    /// <summary>Neuer Adapter als Interface (ohne Leck bei direkter Übergabe).</summary>
    class function New(const AWorkspace: IMcpWorkspace; const AAccess: TFunc<TCoreVcsAccess>;
      const ALogger: ILogger = nil): IMcpCommitMessage; static;
    /// <inheritdoc/>
    function Suggest(const AQuery: TMcpCommitMessageQuery; out AText, AError: string): Boolean;
  end;

implementation

uses
  Core.CommitMessage;

{ TMcpCommitMessageAdapter }

constructor TMcpCommitMessageAdapter.Create(const AWorkspace: IMcpWorkspace; const AAccess: TFunc<TCoreVcsAccess>;
  const ALogger: ILogger);
begin
  inherited Create;
  FWorkspace := AWorkspace;
  FAccess := AAccess;
  FLogger := ALogger;
end;

class function TMcpCommitMessageAdapter.New(const AWorkspace: IMcpWorkspace;
  const AAccess: TFunc<TCoreVcsAccess>; const ALogger: ILogger): IMcpCommitMessage;
begin
  Result := TMcpCommitMessageAdapter.Create(AWorkspace, AAccess, ALogger);
end;

function TMcpCommitMessageAdapter.Suggest(const AQuery: TMcpCommitMessageQuery; out AText, AError: string): Boolean;
var
  mAccess: TCoreVcsAccess;
begin
  AText := '';
  AError := '';
  // Über eine Variable halten: als const-Argument würde der Probelauf nie freigegeben.
  mAccess := FAccess();
  try
    if AQuery.Split then
    begin
      AText := TCoreCommitMessage.SuggestSplit(mAccess, FWorkspace.Settings, AQuery.Root);
    end
    else
    begin
      AText := TCoreCommitMessage.Suggest(mAccess, FWorkspace.Settings, AQuery.Root, AQuery.Title, FLogger);
    end;
    Result := True;
  except
    on E: EVcsChanges do
    begin
      AError := E.Message;
      Result := False;
    end;
  end;
end;

end.
