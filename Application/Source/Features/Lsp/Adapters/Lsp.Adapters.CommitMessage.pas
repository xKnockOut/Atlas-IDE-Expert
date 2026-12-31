/// <summary>Vorschlag einer Commit-Nachricht (#2587) für das Plugin.</summary>
/// <remarks>
/// Befehl atlas.server.commitMessage, nebenläufig im Arbeitsthread; derselbe Vorschlag wie das MCP-Werkzeug
/// suggest_commit_message. Den Text bildet der Host (Methodenreferenz aus der Shell).
///
///   Argument: {"uri": Datei oder Ordner in der Arbeitskopie, "title": erste Zeile, leer = zum Ausfüllen}
///   Antwort: {"vcs": true, "text": Nachricht mit LF als Zeilentrenner, "empty": true, wenn außer dem Titel nichts
///     darin steht, "files": Dateien, aus denen der Vorschlag entstand, umbenannte auch mit dem alten Namen; das
///     Plugin prüft sie vor einer KI-Anfrage gegen assistants.exclude}; ohne Arbeitskopie oder wenn git bzw. svn
///     scheitert {"vcs": false, "message": Grund}; dauert es länger, der Stand mit einer Kennung zum Weiterfragen
///     (Aufträge des Hosts, Core.CommitJobs)</remarks>
unit Lsp.Adapters.CommitMessage;

interface

uses
  System.JSON,
  Atlas.Common.CommitMessage.Progress,
  Atlas.Common.JsonRpc.Contract.Commands;

type
  /// <summary>Argument des Befehls.</summary>
  TLspCommitRequest = record
    /// <summary>Datei oder Ordner in der Arbeitskopie.</summary>
    FileName: string;
    /// <summary>Erste Zeile der Nachricht; '' zum Ausfüllen.</summary>
    Title: string;
  end;

  /// <summary>Vorschlag des Hosts oder warum es keinen gibt.</summary>
  TLspCommitSuggestion = record
    /// <summary>Nachricht mit LF als Zeilentrenner.</summary>
    Text: string;
    /// <summary>Dateien, aus denen die Nachricht entstand; umbenannte auch mit dem alten Namen.</summary>
    Files: TArray<string>;
    /// <summary>Grund, wenn es keinen Vorschlag gibt.</summary>
    Error: string;
  end;

  /// <summary>Nachricht zu den nicht übertragenen Änderungen der Arbeitskopie zu ARequest, mit dem Fortschritt an
  /// AStep; False mit dem Grund in ASuggestion ohne Arbeitskopie.</summary>
  TLspCommitMessageSource = reference to function(const ARequest: TLspCommitRequest; const AStep: TCommitStep;
    out ASuggestion: TLspCommitSuggestion): Boolean;

  /// <summary>Der Befehl atlas.server.commitMessage.</summary>
  TLspCommitMessage = class(TInterfacedObject, IServerCommandFeature)
  public const
    /// <summary>Name des Befehls.</summary>
    cCommand = 'atlas.server.commitMessage';
  private
    FJobs: TServerCommandHandler;
  public
    /// <summary>AJobs beantwortet den Befehl als Auftrag des Hosts; die Rechnung bildet er mit RequestOf und
    /// Answer.</summary>
    constructor Create(const AJobs: TServerCommandHandler);
    /// <summary>Meldet den Befehl nebenläufig an: git bzw. svn läuft im Thread des Auftrags.</summary>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
    /// <summary>Liest das Argument AArgument (nil erlaubt).</summary>
    class function RequestOf(AArgument: TJSONObject): TLspCommitRequest; static;
    /// <summary>Antwort auf ARequest mit dem Vorschlag aus ASource; sie gehört dem Aufrufer. AStep (nil erlaubt) hört
    /// den Fortschritt.</summary>
    class function Answer(const ARequest: TLspCommitRequest; const ASource: TLspCommitMessageSource;
      const AStep: TCommitStep): TJSONObject; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Uris,
  Atlas.Text.Json;

{ TLspCommitMessage }

constructor TLspCommitMessage.Create(const AJobs: TServerCommandHandler);
begin
  inherited Create;
  FJobs := AJobs;
end;

procedure TLspCommitMessage.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  ARegistrar.RegisterConcurrent(cCommand, FJobs);
end;

class function TLspCommitMessage.RequestOf(AArgument: TJSONObject): TLspCommitRequest;
begin
  Result.FileName := TDocumentUris.PathOrSelf(TJsonRead.Text(AArgument, 'uri'));
  Result.Title := TJsonRead.Text(AArgument, 'title');
end;

class function TLspCommitMessage.Answer(const ARequest: TLspCommitRequest; const ASource: TLspCommitMessageSource;
  const AStep: TCommitStep): TJSONObject;
var
  mFound: Boolean;
  mSuggestion: TLspCommitSuggestion;
begin
  // Vor dem Anlegen der Antwort: Ein Abbruch kommt als Ausnahme aus ASource.
  mFound := ASource(ARequest, AStep, mSuggestion);
  Result := TJSONObject.Create;
  Result.AddPair('vcs', TJSONBool.Create(mFound));
  if not mFound then
  begin
    TJsonBuild.AddText(Result, 'message', mSuggestion.Error);
    Exit;
  end;
  TJsonBuild.AddText(Result, 'text', mSuggestion.Text);
  TJsonBuild.AddFlag(Result, 'empty', Trim(mSuggestion.Text) = Trim(ARequest.Title));
  if mSuggestion.Files <> nil then
  begin
    Result.AddPair('files', TJsonBuild.Strings(mSuggestion.Files));
  end;
end;

end.
