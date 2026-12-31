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
  TAtlasIdeNewLine = class
  private class var
    FRules: IAtlasNewLineRules;
  public
    /// <summary>ARules rechnet Zeile und Einzug.</summary>
    class procedure Install(const ARules: IAtlasNewLineRules); static;
    /// <summary>Vergisst die Regeln.</summary>
    class procedure Uninstall; static;
    /// <summary>keys.newLineAround an (für Palette und Tastenkürzel)?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Optionen aus den Einstellungen; AIndentWidth ist der Blockeinzug der IDE.</summary>
    class function Options(AIndentWidth: Integer): TAtlasNewLineOptions; static;
    /// <summary>Fügt im oberen Editor unter bzw. über der Cursorzeile eine Zeile ein.</summary>
    class procedure Run(ADirection: TAtlasNewLineDirection); static;
  end;

implementation

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.Editor.Settings,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Snapshot,
  Atlas.IDE.Editor.Typing.Hosting.CommentContinuation,
  Atlas.IDE.Editor.Typing.Hosting.Settings,
  Atlas.ToolsApi.Editor.Navigation;

{ TAtlasIdeNewLine }

class procedure TAtlasIdeNewLine.Install(const ARules: IAtlasNewLineRules);
begin
  FRules := ARules;
end;

class procedure TAtlasIdeNewLine.Uninstall;
begin
  FRules := nil;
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

class procedure TAtlasIdeNewLine.Run(ADirection: TAtlasNewLineDirection);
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
  mLineBreak := #10;
  if Pos(#13#10, mText) > 0 then
  begin
    mLineBreak := #13#10;
  end;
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
