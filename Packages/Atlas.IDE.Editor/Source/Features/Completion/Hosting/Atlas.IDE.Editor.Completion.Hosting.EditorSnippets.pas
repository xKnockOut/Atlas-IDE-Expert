/// <summary>Vervollständigung im Editor, Stufe Code-Vorlagen: Vorlagen aus der Bibliothek in die Liste, Postfix an den
/// Server.</summary>
/// <remarks>
/// Vervollständigung im Editor (#410), Stufe Code-Vorlagen (#51): übernimmt die Vorlagen aus der Vorlagenbibliothek
/// (TAtlasCompletionSnippetLibrary, von der Shell eingesetzt) in die Liste, sobald sie neu gelesen hat; eigene
/// Postfix-Vorlagen (#188) gehen an den Server. Kette: Atlas.IDE.Editor.Completion.Hosting.EditorState.</remarks>
unit Atlas.IDE.Editor.Completion.Hosting.EditorSnippets;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Completion.Snippets,
  Atlas.IDE.Editor.Completion.Hosting.EditorState;

type
  /// <summary>Vorlagenbibliothek der IDE (Vorlagenordner und eigene Postfix-Vorlagen); setzt die Shell ein.</summary>
  TAtlasCompletionSnippetLibrary = record
    /// <summary>Vorlagenordner prüfen und bei Änderung neu lesen.</summary>
    Refresh: TProc;
    /// <summary>Wächst mit jedem neuen Lesen.</summary>
    Version: TFunc<Integer>;
    All: TFunc<TAtlasSnippetList>;
    Postfix: TFunc<TAtlasSnippetList>;
  end;

  TAtlasEditorCompletionSnippets = class(TAtlasEditorCompletionState)
  private
    FLibrary: TAtlasCompletionSnippetLibrary;
  public
    /// <summary>Vorlagenbibliothek; ohne sie keine Vorlagen.</summary>
    property SnippetLibrary: TAtlasCompletionSnippetLibrary read FLibrary write FLibrary;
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
  Atlas.Plugin.Lsp.Session;

const
  /// <summary>Postfix-Vorlagen spätestens nach einer Minute erneut an denselben Server.</summary>
  cPostfixResendMs = 60000;

{ TAtlasEditorCompletionSnippets }

procedure TAtlasEditorCompletionSnippets.RefreshSnippets;
begin
  if not Assigned(FLibrary.Refresh) then
  begin
    Exit;
  end;
  FLibrary.Refresh();
  if FLibrary.Version() = FSnippets.Version then
  begin
    Exit;
  end;
  FSnippets.Version := FLibrary.Version();
  // Neue Postfix-Vorlagen gleich an den Server.
  FSnippets.PostfixSession := nil;
  FSources.SetSnippetList(FLibrary.All());
end;

procedure TAtlasEditorCompletionSnippets.SendPostfixTemplates;
var
  mSession: TLspSession;
begin
  if not Assigned(FSession) or not Assigned(FLibrary.Postfix) then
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
  mSession.Notify('atlas/postfixTemplates', TAtlasSnippets.PostfixParams(FLibrary.Postfix()));
end;

end.
