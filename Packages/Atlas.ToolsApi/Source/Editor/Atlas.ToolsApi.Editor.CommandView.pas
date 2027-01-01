/// <summary>Zugang der Editorbefehle zur oberen Ansicht: Sitzung, Meldungszeile, Text, Auswahl und
/// Schreibmarke.</summary>
/// <remarks>
/// Gemeinsame Hilfen für Befehle im Editor (#399): laufende Sitzung und Meldungszeile, die obere Editoransicht samt
/// abgeglichenem Text und Auswahl, Umrechnung der Positionen und Markieren. Jeder Befehl bekommt den Zugang über
/// seinen Konstruktor. Nur im Hauptthread.</remarks>
unit Atlas.ToolsApi.Editor.CommandView;

interface

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.Lsp.TextChanges,
  Atlas.Plugin.Lsp.Session;

type
  /// <summary>Die obere Editoransicht mit ihren Zeilen und der Schreibmarke als Zeichenindex.</summary>
  TAtlasEditorCaret = record
    View: IOTAEditView;
    Text: string;
    Lines: TArray<string>;
    TabWidth: Integer;
    /// <summary>Zeile der Schreibmarke, 0-basiert.</summary>
    Row: Integer;
    /// <summary>Zeichenindex der Schreibmarke in ihrer Zeile.</summary>
    Character: Integer;
  end;

  /// <summary>Sitzung, Meldungszeile und obere Ansicht für Befehle im Editor.</summary>
  TAtlasEditorCommandView = record
  private
    FSessionOf: TFunc<TLspSession>;
    FMessage: TProc<string>;
  public
    /// <summary>ASessionOf: laufende Sitzung (Server bei Bedarf gestartet) oder nil; AMessage: Zeile für die
    /// Meldungsansicht.</summary>
    class function Create(const ASessionOf: TFunc<TLspSession>;
      const AMessage: TProc<string>): TAtlasEditorCommandView; static;
    /// <summary>Laufende Sitzung des Servers; nil ohne.</summary>
    function Session: TLspSession;
    /// <summary>AText als Zeile in die Meldungsansicht schreiben.</summary>
    procedure Say(const AText: string);
    /// <summary>Oberste Editoransicht, ihr Text (an den Server abgeglichen) und die Auswahl als Bereich
    /// (leer am Cursor ohne Auswahl). False mit Meldung ohne Server oder Editor.</summary>
    function Current(out AView: IOTAEditView; out AFileName: string; out ALines: TArray<string>;
      out ASelection: TLspRange): Boolean;
    /// <summary>Oberste Editoransicht mit Schreibmarke, ohne Server; False ohne Editor.</summary>
    class function Caret(out ACaret: TAtlasEditorCaret): Boolean; static;
    /// <summary>Position APosition des Servers in ALines als Position des Editors (1-basiert, Tabs zu ATabWidth
    /// aufgelöst).</summary>
    class function EditPos(const ALines: TArray<string>; const APosition: TLspTextPosition;
      ATabWidth: Integer): TOTAEditPos; static;
    /// <summary>ARange in AView markieren; der Cursor steht danach am Ende.</summary>
    class procedure Select(const AView: IOTAEditView; const ALines: TArray<string>; const ARange: TLspRange); static;
    /// <summary>Schreibmarke auf APosition setzen und zeigen.</summary>
    class procedure MoveCaret(const ACaret: TAtlasEditorCaret; const APosition: TLspTextPosition); static;
  end;

implementation

uses
  Atlas.Text.Lines,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Notifications.MessageSink,
  Atlas.ToolsApi.Editor.Buffer;

/// <summary>Zeile und Spalte des Editors (1-basiert) als Position des Servers.</summary>
function LspPosition(const ALines: TArray<string>; ARow, AColumn, ATabWidth: Integer): TLspTextPosition;
begin
  Result := TLspTextPosition.Create(ARow - 1,
    TLspSession.ColumnToIndex(TTextLines.LineAt(ALines, ARow - 1), AColumn, ATabWidth));
end;

{ TAtlasEditorCommandView }

class function TAtlasEditorCommandView.Create(const ASessionOf: TFunc<TLspSession>;
  const AMessage: TProc<string>): TAtlasEditorCommandView;
begin
  Result.FSessionOf := ASessionOf;
  Result.FMessage := AMessage;
end;

function TAtlasEditorCommandView.Session: TLspSession;
begin
  Result := TLspSession.From(FSessionOf);
end;

procedure TAtlasEditorCommandView.Say(const AText: string);
begin
  TAtlasMessageSink.Create(FMessage).Say(AText);
end;

function TAtlasEditorCommandView.Current(out AView: IOTAEditView; out AFileName: string;
  out ALines: TArray<string>; out ASelection: TLspRange): Boolean;
var
  mRunning: TLspSession;
  mText: string;
  mBlock: IOTAEditBlock;
  mCursor: TOTAEditPos;
  mTabWidth: Integer;
begin
  Result := False;
  AFileName := '';
  ALines := nil;
  ASelection := Default(TLspRange);
  AView := nil;
  mRunning := Session;
  if mRunning = nil then
  begin
    Say(TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer));
    Exit;
  end;
  AView := TAtlasEditorBuffer.TopSourceView;
  if AView = nil then
  begin
    Say(TAtlasStrings.Text(TAtlasTextId.ResultsNothing));
    Exit;
  end;
  AFileName := AView.Buffer.FileName;
  mText := TAtlasEditorBuffer.Text(AView.Buffer);
  mRunning.Sync(AFileName, mText);
  ALines := mText.Split([#13#10, #10]);
  mTabWidth := TAtlasEditorBuffer.TabWidth(AView.Buffer);
  mCursor := AView.CursorPos;
  ASelection.StartPos := LspPosition(ALines, mCursor.Line, mCursor.Col, mTabWidth);
  ASelection.EndPos := ASelection.StartPos;
  mBlock := AView.Block;
  if (mBlock <> nil) and mBlock.IsValid and (mBlock.Size > 0) then
  begin
    ASelection.StartPos := LspPosition(ALines, mBlock.StartingRow, mBlock.StartingColumn, mTabWidth);
    ASelection.EndPos := LspPosition(ALines, mBlock.EndingRow, mBlock.EndingColumn, mTabWidth);
  end;
  Result := True;
end;

class function TAtlasEditorCommandView.Caret(out ACaret: TAtlasEditorCaret): Boolean;
var
  mCursor: TOTAEditPos;
begin
  ACaret := Default(TAtlasEditorCaret);
  ACaret.View := TAtlasEditorBuffer.TopSourceView;
  Result := ACaret.View <> nil;
  if not Result then
  begin
    Exit;
  end;
  ACaret.Text := TAtlasEditorBuffer.Text(ACaret.View.Buffer);
  ACaret.Lines := ACaret.Text.Split([#13#10, #10]);
  ACaret.TabWidth := TAtlasEditorBuffer.TabWidth(ACaret.View.Buffer);
  mCursor := ACaret.View.CursorPos;
  ACaret.Row := mCursor.Line - 1;
  ACaret.Character := TLspSession.ColumnToIndex(TTextLines.LineAt(ACaret.Lines, mCursor.Line - 1), mCursor.Col,
    ACaret.TabWidth);
end;

class function TAtlasEditorCommandView.EditPos(const ALines: TArray<string>; const APosition: TLspTextPosition;
  ATabWidth: Integer): TOTAEditPos;
begin
  Result.Line := APosition.Line + 1;
  Result.Col := TLspSession.IndexToColumn(TTextLines.LineAt(ALines, APosition.Line), APosition.Character, ATabWidth);
end;

class procedure TAtlasEditorCommandView.Select(const AView: IOTAEditView; const ALines: TArray<string>;
  const ARange: TLspRange);
var
  mTabWidth: Integer;
begin
  mTabWidth := TAtlasEditorBuffer.TabWidth(AView.Buffer);
  AView.Block.Style := btNonInclusive;
  AView.CursorPos := EditPos(ALines, ARange.StartPos, mTabWidth);
  // Anfang markieren, Cursor ans Ende, Ende markieren: Der Cursor steht danach am Ende der Auswahl.
  AView.Block.BeginBlock;
  AView.CursorPos := EditPos(ALines, ARange.EndPos, mTabWidth);
  AView.Block.EndBlock;
  AView.MoveViewToCursor;
  AView.Paint;
end;

class procedure TAtlasEditorCommandView.MoveCaret(const ACaret: TAtlasEditorCaret;
  const APosition: TLspTextPosition);
begin
  ACaret.View.CursorPos := EditPos(ACaret.Lines, APosition, ACaret.TabWidth);
  ACaret.View.MoveViewToCursor;
  ACaret.View.Paint;
end;

end.
