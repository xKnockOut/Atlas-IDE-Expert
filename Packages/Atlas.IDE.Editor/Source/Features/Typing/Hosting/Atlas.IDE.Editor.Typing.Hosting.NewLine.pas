/// <summary>Neue Zeile ober- oder unterhalb im Editor: Puffer und Cursor.</summary>
/// <remarks>
/// Neue Zeile ober- oder unterhalb (#700) im Editor: Umschalt+Enter darunter,
/// Strg+Alt+Enter darüber, ohne die Cursorzeile zu teilen. Zeile und Einzug
/// berechnet Atlas.IDE.Editor.Typing.Internals.NewLine (über IAtlasNewLineRules); hier bleiben Puffer und Cursor.
/// - Eine Änderung ist ein Schreiber der IDE (CreateUndoableWriter), also ein
///   Rückgängig-Schritt; die Cursorzeile bleibt Byte für Byte gleich.
/// - Einzugsebene: Blockeinzug der IDE. Kommentare setzt Atlas fort, solange
///   editor.continueComments (#696) an ist, mit dessen Optionen.
/// - keys.newLineAround aus: Befehle und Kürzel fehlen, die Tasten gehören der
///   IDE.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Typing.Hosting.NewLine;

interface

uses
  Atlas.IDE.Editor.Typing.Contract.NewLine;

type
  /// <summary>Befehle „Neue Zeile oberhalb“ und „unterhalb“.</summary>
  TAtlasIdeNewLine = class
  private
    FRules: IAtlasNewLineRules;
  public
    /// <summary>ARules rechnet Zeile und Einzug.</summary>
    constructor Create(const ARules: IAtlasNewLineRules);
    /// <summary>keys.newLineAround an (für Palette und Tastenkürzel)?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Optionen aus den Einstellungen; AIndentWidth ist der Blockeinzug der IDE.</summary>
    class function Options(AIndentWidth: Integer): TAtlasNewLineOptions; static;
    /// <summary>Fügt im oberen Editor unter bzw. über der Cursorzeile eine Zeile ein.</summary>
    procedure Run(ADirection: TAtlasNewLineDirection);
  end;

implementation

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Text.Lines,
  Atlas.Plugin.Editor.Settings,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Snapshot,
  Atlas.IDE.Editor.Typing.Hosting.CommentContinuation,
  Atlas.IDE.Editor.Typing.Hosting.Settings,
  Atlas.ToolsApi.Editor.Navigation;

{ TAtlasIdeNewLine }

constructor TAtlasIdeNewLine.Create(const ARules: IAtlasNewLineRules);
begin
  inherited Create;
  FRules := ARules;
end;

class function TAtlasIdeNewLine.Enabled: Boolean;
begin
  Result := TAtlasEditorSettings.Current.NewLineAround;
end;

class function TAtlasIdeNewLine.Options(AIndentWidth: Integer): TAtlasNewLineOptions;
begin
  Result := TAtlasNewLineOptions.Defaults;
  Result.IndentWidth := AIndentWidth;
  Result.StatementAware := TAtlasTypingSettings.Current.NewLineAroundStatementAware;
  Result.ContinueComments := TAtlasIdeCommentContinuation.Enabled;
  Result.Comments := TAtlasIdeCommentContinuation.Options;
end;

procedure TAtlasIdeNewLine.Run(ADirection: TAtlasNewLineDirection);
var
  mView: IOTAEditView;
  mBuffer: IOTAEditBuffer;
  mText, mNewText, mLineBreak: string;
  mLines: TArray<string>;
  mTabWidth: Integer;
  mDone: TAtlasNewLineResult;
begin
  if not Enabled or (FRules = nil) then
  begin
    Exit;
  end;
  mView := TAtlasEditorBuffer.ActiveView;
  if (mView = nil) or (mView.Buffer = nil) then
  begin
    Exit;
  end;
  mBuffer := mView.Buffer;
  if mBuffer.IsReadOnly then
  begin
    Exit;
  end;
  mText := TAtlasEditorBuffer.Text(mBuffer);
  mLineBreak := TTextLines.LineBreakOf(mText);
  mLines := mText.Split([#13#10, #10]);
  mTabWidth := TAtlasEditorBuffer.TabWidth(mBuffer);
  mDone := FRules.Insert(mLines, mView.CursorPos.Line - 1, ADirection,
    Options(TAtlasEditorBuffer.BlockIndent(mBuffer)));
  mNewText := string.Join(mLineBreak, mDone.Lines);
  TAtlasEditorSnapshots.WriteDifference(mBuffer, mText, mNewText);
  mView.CursorPos := TAtlasIdeNavigation.EditPosOf(mDone.Lines, mDone.Cursor, mTabWidth);
  mView.MoveViewToCursor;
  mView.Paint;
end;

end.
