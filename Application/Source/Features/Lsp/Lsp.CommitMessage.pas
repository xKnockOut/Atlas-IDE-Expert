/// <summary>Vorschlag einer Commit-Nachricht (#2587) für das Plugin.</summary>
/// <remarks>
/// Befehl atlas.server.commitMessage, nebenläufig im Arbeitsthread; derselbe Vorschlag wie das MCP-Werkzeug
/// suggest_commit_message. Den Text bildet der Host (Methodenreferenz aus der Shell).
///
///   Argument: {"uri": Datei oder Ordner in der Arbeitskopie, "title": erste Zeile, leer = zum Ausfüllen}
///   Antwort: {"vcs": true, "text": Nachricht mit LF als Zeilentrenner, "empty": true, wenn außer dem Titel nichts
///     darin steht, "files": Dateien, aus denen der Vorschlag entstand, umbenannte auch mit dem alten Namen; das
///     Plugin prüft sie vor einer KI-Anfrage gegen assistants.exclude}; ohne Arbeitskopie oder wenn git bzw. svn
///     scheitert {"vcs": false, "message": Grund}</remarks>
unit Lsp.CommitMessage;

interface

uses
  System.JSON;

type
  /// <summary>Vorschlag des Hosts oder warum es keinen gibt.</summary>
  TLspCommitSuggestion = record
    /// <summary>Nachricht mit LF als Zeilentrenner.</summary>
    Text: string;
    /// <summary>Dateien, aus denen die Nachricht entstand; umbenannte auch mit dem alten Namen.</summary>
    Files: TArray<string>;
    /// <summary>Grund, wenn es keinen Vorschlag gibt.</summary>
    Error: string;
  end;

  /// <summary>Nachricht zu den nicht übertragenen Änderungen der Arbeitskopie von AFileName mit der ersten Zeile
  /// ATitle; False mit dem Grund in ASuggestion ohne Arbeitskopie.</summary>
  TLspCommitMessageSource = reference to function(const AFileName, ATitle: string;
    out ASuggestion: TLspCommitSuggestion): Boolean;

  /// <summary>Der Befehl atlas.server.commitMessage.</summary>
  TLspCommitMessage = class
  public const
    /// <summary>Name des Befehls.</summary>
    cCommand = 'atlas.server.commitMessage';
  public
    /// <summary>Antwort auf die Argumente AArguments mit dem Vorschlag aus ASource; sie gehört dem Aufrufer.</summary>
    class function Execute(const AArguments: TJSONArray; const ASource: TLspCommitMessageSource): TJSONValue; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.Common.Documents.Uris,
  Atlas.Text.Json;

{ TLspCommitMessage }

class function TLspCommitMessage.Execute(const AArguments: TJSONArray;
  const ASource: TLspCommitMessageSource): TJSONValue;
var
  mArgument, mAnswer: TJSONObject;
  mTitle: string;
  mSuggestion: TLspCommitSuggestion;
begin
  mArgument := nil;
  if (AArguments <> nil) and (AArguments.Count > 0) then
  begin
    mArgument := TJsonRead.AsObject(AArguments.Items[0]);
  end;
  mTitle := TJsonRead.Text(mArgument, 'title');
  mAnswer := TJSONObject.Create;
  Result := mAnswer;
  if ASource(TDocumentUris.PathOrSelf(TJsonRead.Text(mArgument, 'uri')), mTitle, mSuggestion) then
  begin
    mAnswer.AddPair('vcs', TJSONBool.Create(True));
    TJsonBuild.AddText(mAnswer, 'text', mSuggestion.Text);
    TJsonBuild.AddFlag(mAnswer, 'empty', Trim(mSuggestion.Text) = Trim(mTitle));
    if mSuggestion.Files <> nil then
    begin
      mAnswer.AddPair('files', TJsonBuild.Strings(mSuggestion.Files));
    end;
  end
  else
  begin
    mAnswer.AddPair('vcs', TJSONBool.Create(False));
    TJsonBuild.AddText(mAnswer, 'message', mSuggestion.Error);
  end;
end;

end.
