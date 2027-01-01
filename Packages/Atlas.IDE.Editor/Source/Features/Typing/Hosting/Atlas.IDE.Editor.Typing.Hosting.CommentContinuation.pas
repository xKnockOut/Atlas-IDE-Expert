/// <summary>Kommentar beim Enter fortsetzen im Editor: Puffer und Cursor (#696).</summary>
/// <remarks>Was sich ändert, rechnet Atlas.IDE.Editor.Typing.Internals.CommentContinuation aus; hier bleiben Puffer und
/// Cursor.
/// - Den Zeilenumbruch erkennt Atlas.IDE.Editor.Typing.Hosting.EnterWatch, ohne Enter zu
///   binden; dieser Handler läuft dort als erster.
/// - Atlas schreibt das Präfix als eigenen Schreiber (CreateUndoableWriter):
///   Strg+Z nimmt nur das Präfix zurück, der Zeilenumbruch bleibt.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Typing.Hosting.CommentContinuation;

interface

uses
  ToolsAPI,
  Atlas.IDE.Editor.Typing.Contract.CommentContinuation,
  Atlas.IDE.Editor.Typing.Hosting.EnterWatch;

type
  /// <summary>Handler nach Enter, der einen Kommentar fortsetzt.</summary>
  TAtlasIdeCommentContinuation = class
  private
    FWatch: TAtlasEnterWatch;
    FRules: IAtlasCommentContinuationRules;
    /// <summary>True, wenn Atlas die neue Zeile fortgesetzt hat.</summary>
    function Run(const AView: IOTAEditView): Boolean;
  public
    /// <summary>Meldet den Handler bei AWatch an, das länger lebt; ARules rechnet die Fortsetzung.</summary>
    constructor Create(AWatch: TAtlasEnterWatch; const ARules: IAtlasCommentContinuationRules);
    /// <summary>Meldet den Handler nach Enter ab.</summary>
    destructor Destroy; override;
    /// <summary>editor.continueComments an (und Atlas an)?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Optionen aus den Einstellungen (auch für „Neue Zeile ober-/unterhalb“, #700).</summary>
    class function Options: TAtlasCommentOptions; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Editor.Settings,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Snapshot,
  Atlas.IDE.Editor.Typing.Hosting.Settings,
  Atlas.Text.Lines;

const
  cHandlerName = 'CommentContinuation';

/// <summary>ALines mit den Zeilen von AEdit an Stelle der ersetzten.</summary>
function ReplacedLines(const ALines: TArray<string>; const AEdit: TAtlasCommentEdit): TArray<string>;
begin
  Result := TTextLines.ReplaceRange(ALines, AEdit.StartLine, AEdit.OldCount, AEdit.Lines);
end;

/// <summary>Schreibt nur den Unterschied von AText zu ANewText in den Puffer von AView.</summary>
procedure WriteLines(const AView: IOTAEditView; const AText, ANewText: string);
begin
  TAtlasEditorSnapshots.WriteDifference(AView.Buffer, AText, ANewText);
end;

{ TAtlasIdeCommentContinuation }

function TAtlasIdeCommentContinuation.Run(const AView: IOTAEditView): Boolean;
var
  mBuffer: IOTAEditBuffer;
  mText, mLineBreak: string;
  mLines, mNewLines: TArray<string>;
  mCursor, mTarget: TOTAEditPos;
  mTabWidth, mLine, mCharacter: Integer;
  mEdit: TAtlasCommentEdit;
begin
  Result := False;
  if not Enabled or (AView = nil) or (AView.Buffer = nil) then
  begin
    Exit;
  end;
  mBuffer := AView.Buffer;
  if mBuffer.IsReadOnly then
  begin
    Exit;
  end;
  mText := TAtlasEditorBuffer.Text(mBuffer);
  mLineBreak := TTextLines.LineBreakOf(mText);
  mLines := mText.Split([#13#10, #10]);
  mTabWidth := TAtlasEditorBuffer.TabWidth(mBuffer);
  mCursor := AView.CursorPos;
  mLine := mCursor.Line - 1;
  if (mLine < 1) or (mLine > High(mLines)) then
  begin
    Exit;
  end;
  mCharacter := TLspSession.ColumnToIndex(mLines[mLine], mCursor.Col, mTabWidth);
  if (FRules = nil) or not FRules.OnEnter(mText, mLine, mCharacter, Options, mEdit) then
  begin
    Exit;
  end;
  mNewLines := ReplacedLines(mLines, mEdit);
  WriteLines(AView, mText, string.Join(mLineBreak, mNewLines));
  mTarget.Line := mEdit.CursorLine + 1;
  mTarget.Col := TLspSession.IndexToColumn(mNewLines[mEdit.CursorLine], mEdit.CursorCharacter, mTabWidth);
  AView.CursorPos := mTarget;
  AView.MoveViewToCursor;
  AView.Paint;
  Result := True;
end;

constructor TAtlasIdeCommentContinuation.Create(AWatch: TAtlasEnterWatch;
  const ARules: IAtlasCommentContinuationRules);
begin
  inherited Create;
  FWatch := AWatch;
  FRules := ARules;
  FWatch.Add(cHandlerName,
    function: Boolean
    begin
      Result := Enabled;
    end,
    function(const AView: IOTAEditView): Boolean
    begin
      Result := Run(AView);
    end);
end;

destructor TAtlasIdeCommentContinuation.Destroy;
begin
  if FWatch <> nil then
  begin
    FWatch.Remove(cHandlerName);
  end;
  inherited;
end;

class function TAtlasIdeCommentContinuation.Enabled: Boolean;
begin
  Result := TAtlasEditorSettings.Current.Enabled and TAtlasTypingSettings.Current.ContinueComments;
end;

class function TAtlasIdeCommentContinuation.Options: TAtlasCommentOptions;
begin
  Result := TAtlasCommentOptions.Defaults;
  Result.LineComments := TAtlasTypingSettings.Current.ContinueCommentsLineComments;
  Result.Lists := TAtlasTypingSettings.Current.ContinueCommentsLists;
  Result.BlockPrefix := TAtlasTypingSettings.Current.ContinueCommentsBlockPrefix;
end;

end.
