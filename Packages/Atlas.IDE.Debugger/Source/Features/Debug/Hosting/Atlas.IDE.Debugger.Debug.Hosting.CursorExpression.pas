/// <summary>Ausdruck unter dem Cursor des obersten Editors für das Fenster „Auswerten“.</summary>
/// <remarks>
/// Ausdruck unter dem Cursor des obersten Editors für das Fenster „Auswerten“
/// (Strg+F7, #784): eine einzeilige Markierung, sonst der Ausdruck an der
/// Schreibmarke (TAtlasEvalText.ExpressionAt), dazu Datei und Stelle seines
/// ersten Zeichens für die Frage nach der with-Variable (#3491). Nur im
/// Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.CursorExpression;

interface

uses
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  /// <summary>Ausdruck unter dem Cursor und wo er steht.</summary>
  TAtlasCursorExpression = record
    Expression: string;
    FileName: string;
    /// <summary>Zeile und Zeichen (ab 0) des ersten Zeichens; Character -1, wenn die Stelle unbekannt ist.</summary>
    Line: Integer;
    Character: Integer;
  end;

  TAtlasIdeDebugCursorExpression = class
  public
    /// <summary>Markierung bzw. Ausdruck unter dem Cursor; Expression '' ohne Editor.</summary>
    class function Current(ADebug: TAtlasDebugContext): TAtlasCursorExpression; static;
  end;

implementation

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.Lsp.Session,
  Atlas.ToolsApi.Editor.Buffer;

/// <summary>Einzeilige Markierung von AView in AResult; False ohne.</summary>
function FromBlock(const AView: IOTAEditView; var AResult: TAtlasCursorExpression): Boolean;
var
  mBlock: IOTAEditBlock;
  mText, mLine: string;
begin
  Result := False;
  mBlock := AView.Block;
  if (mBlock = nil) or not mBlock.IsValid or (mBlock.Size <= 0) or (mBlock.StartingRow <> mBlock.EndingRow) then
  begin
    Exit;
  end;
  mText := mBlock.Text;
  AResult.Expression := Trim(mText);
  if AResult.Expression = '' then
  begin
    Exit;
  end;
  AResult.Line := mBlock.StartingRow - 1;
  mLine := TAtlasEditorBuffer.LineText(AView, mBlock.StartingRow);
  // Leerzeichen vorn in der Markierung verschieben den Anfang des Ausdrucks.
  AResult.Character := TLspSession.ColumnToIndex(mLine, mBlock.StartingColumn,
    TAtlasEditorBuffer.TabWidth(AView.Buffer)) + Length(mText) - Length(TrimLeft(mText));
  Result := True;
end;

{ TAtlasIdeDebugCursorExpression }

class function TAtlasIdeDebugCursorExpression.Current(ADebug: TAtlasDebugContext): TAtlasCursorExpression;
var
  mView: IOTAEditView;
  mCursor: TOTAEditPos;
  mLine: string;
  mIndex: Integer;
begin
  Result := Default(TAtlasCursorExpression);
  Result.Character := -1;
  mView := TAtlasEditorBuffer.ActiveView;
  if mView = nil then
  begin
    Exit;
  end;
  if mView.Buffer <> nil then
  begin
    Result.FileName := mView.Buffer.FileName;
  end;
  if FromBlock(mView, Result) then
  begin
    Exit;
  end;
  mCursor := mView.CursorPos;
  mLine := TAtlasEditorBuffer.LineText(mView, mCursor.Line);
  mIndex := TLspSession.ColumnToIndex(mLine, mCursor.Col, TAtlasEditorBuffer.TabWidth(mView.Buffer));
  Result.Expression := ADebug.ValueLogic.Evaluate.ExpressionAt(mLine, mIndex);
  Result.Line := mCursor.Line - 1;
  Result.Character := ADebug.ValueLogic.Evaluate.ExpressionStartAt(mLine, mIndex);
end;

end.
