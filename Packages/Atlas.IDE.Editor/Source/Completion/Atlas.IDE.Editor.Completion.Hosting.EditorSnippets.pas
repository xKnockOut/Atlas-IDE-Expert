unit Atlas.IDE.Editor.Completion.Hosting.EditorSnippets;

// Vervollständigung im Editor (#410), Stufe Code-Vorlagen (#51): übernimmt die Vorlagen des Features
// Atlas.IDE.Snippets.Collection in die Liste, sobald es neu gelesen hat; eigene Postfix-Vorlagen (#188) gehen an den
// Server. Kette: Atlas.IDE.Editor.Completion.Hosting.EditorState.

interface

uses
  Atlas.IDE.Editor.Completion.Hosting.EditorState;

type
  TAtlasEditorCompletionSnippets = class(TAtlasEditorCompletionState)
  protected
    /// <summary>Vorlagenordner prüfen und neu gelesene Vorlagen in die Liste übernehmen.</summary>
    procedure RefreshSnippets;
    /// <summary>Eigene Postfix-Vorlagen (#188) an den Server schicken (atlas/postfixTemplates).</summary>
    procedure SendPostfixTemplates;
  end;

implementation

uses
  System.Classes,
  Atlas.Plugin.Completion.SnippetFormat,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Snippets.Collection;

const
  /// <summary>Postfix-Vorlagen spätestens nach einer Minute erneut an denselben Server.</summary>
  cPostfixResendMs = 60000;

{ TAtlasEditorCompletionSnippets }

procedure TAtlasEditorCompletionSnippets.RefreshSnippets;
begin
  TAtlasIdeSnippets.Refresh;
  if TAtlasIdeSnippets.Version = FSnippets.Version then
  begin
    Exit;
  end;
  FSnippets.Version := TAtlasIdeSnippets.Version;
  // Neue Postfix-Vorlagen gleich an den Server.
  FSnippets.PostfixSession := nil;
  FSources.SetSnippetList(TAtlasIdeSnippets.All);
end;

procedure TAtlasEditorCompletionSnippets.SendPostfixTemplates;
var
  mSession: TLspSession;
begin
  if not Assigned(FSession) then
  begin
    Exit;
  end;
  mSession := FSession();
  if (mSession = nil) or not mSession.Initialized then
  begin
    Exit;
  end;
  if (mSession = FSnippets.PostfixSession) and (TThread.GetTickCount64 - FSnippets.PostfixSent < cPostfixResendMs) then
  begin
    Exit;
  end;
  FSnippets.PostfixSession := mSession;
  FSnippets.PostfixSent := TThread.GetTickCount64;
  // Auch eine leere Liste: Gelöschte Vorlagen verschwinden beim Server.
  mSession.Notify('atlas/postfixTemplates', TAtlasSnippets.PostfixParams(TAtlasIdeSnippets.Postfix));
end;

end.
