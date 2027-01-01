/// <summary>Formatieren der oberen Datei über den Server (#43).</summary>
/// <remarks>
/// Ganze Datei (textDocument/formatting) bzw. die Zeilen der Auswahl (textDocument/rangeFormatting), ein
/// Rückgängig-Schritt. Meldungen nur als Zeile in der Meldungsansicht, nie als Dialog. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Formatting.Hosting.Commands;

interface

uses
  ToolsAPI,
  Atlas.Plugin.Lsp.Contract,
  Atlas.ToolsApi.Editor.CommandView,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Editor.Formatting.Contract;

type
  /// <summary>Befehl „Formatieren“ am oberen Editor.</summary>
  TAtlasIdeFormatCommand = class
  private
    FView: TAtlasEditorCommandView;
    FEdits: IAtlasCodeEdits;
    FLog: IAtlasFormatLog;
    /// <summary>Protokoll vor der Anfrage (anonym): Block der IDE und gesendeter Bereich.</summary>
    procedure LogRequest(const AView: IOTAEditView; const ASelection: TLspRange);
  public
    /// <summary>AView: Sitzung, Meldungszeile und obere Ansicht; AEdits übernimmt die Änderungen, ALog schreibt die
    /// Protokollzeilen.</summary>
    constructor Create(const AView: TAtlasEditorCommandView; const AEdits: IAtlasCodeEdits;
      const ALog: IAtlasFormatLog);
    /// <summary>Obere Datei formatieren: mit Auswahl nur deren Zeilen. Ausgeschaltet oder ohne Änderung eine Zeile
    /// in der Meldungsansicht.</summary>
    procedure Run;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Editor.Settings,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.IDE.Editor.Formatting.Hosting.Texts;

const
  cCommandTimeoutMs = 30000;

{ TAtlasIdeFormatCommand }

constructor TAtlasIdeFormatCommand.Create(const AView: TAtlasEditorCommandView; const AEdits: IAtlasCodeEdits;
  const ALog: IAtlasFormatLog);
begin
  inherited Create;
  FView := AView;
  FEdits := AEdits;
  FLog := ALog;
end;

procedure TAtlasIdeFormatCommand.LogRequest(const AView: IOTAEditView; const ASelection: TLspRange);
var
  mBlock: IOTAEditBlock;
  mValid: Boolean;
  mSize: Integer;
begin
  mBlock := AView.Block;
  mValid := (mBlock <> nil) and mBlock.IsValid;
  mSize := 0;
  if mValid then
  begin
    mSize := mBlock.Size;
  end;
  TAtlasGuard.Log(FLog.Request(mValid, mSize, ASelection));
end;

procedure TAtlasIdeFormatCommand.Run;
var
  mView: IOTAEditView;
  mFileName, mError: string;
  mLines: TArray<string>;
  mSelection: TLspRange;
  mIndent: Integer;
  mEdits: TArray<TLspTextEdit>;
begin
  if not TAtlasEditorSettings.Current.FormatCode then
  begin
    FView.Say(TAtlasFormattingTexts.Text(TAtlasFormattingTextId.FormatCodeOff));
    Exit;
  end;
  if not FView.Current(mView, mFileName, mLines, mSelection) then
  begin
    Exit;
  end;
  LogRequest(mView, mSelection);
  // Breite einer Ebene aus dem Editor; .editorconfig und atlas.json gehen beim Server vor.
  mIndent := TAtlasEditorBuffer.BlockIndent(mView.Buffer);
  try
    if mSelection.IsEmpty then
    begin
      mEdits := FView.Session.Formatting(mFileName, mIndent, True, cCommandTimeoutMs);
    end
    else
    begin
      mEdits := FView.Session.Formatting(mFileName, mSelection, mIndent, True, cCommandTimeoutMs);
    end;
  except
    on E: ELspClientError do
    begin
      FView.Say(TAtlasStrings.Fmt(TAtlasTextId.EditorFailed, [E.Message]));
      Exit;
    end;
  end;
  TAtlasGuard.Log(FLog.Answer(mEdits, mSelection));
  if Length(mEdits) = 0 then
  begin
    FView.Say(TAtlasFormattingTexts.Text(TAtlasFormattingTextId.FormatCodeNothing));
    Exit;
  end;
  mError := FEdits.Apply(TLspEdits.ForFile(mFileName, mEdits), TAtlasUnopenedPolicy.WriteToDisk,
    TAtlasFormattingTexts.Text(TAtlasFormattingTextId.UndoActionFormat)).Error;
  if mError <> '' then
  begin
    FView.Say(TAtlasStrings.Fmt(TAtlasTextId.EditFailed, [mError]));
  end;
end;

end.
