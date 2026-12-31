/// <summary>Anweisung vervollständigen im Editor (Strg+Umschalt+Enter): Puffer und Cursor (#697).</summary>
/// <remarks>
/// Was fehlt, rechnet IAtlasStatementCompletionRules aus, auch Methodenrumpf und case-Zweige vom Server; hier bleiben
/// Puffer, Cursor und Meldung.
/// - Geschrieben wird erst der fertige Text, mit einem Schreiber (CreateUndoableWriter): Alles ist ein
///   Rückgängig-Schritt. Ohne Server oder Aktion bleibt es beim Gerüst.
/// - tryKind "ask": Vor einem try ohne finally/except fragt eine kleine
///   Auswahl, welches Gerüst es sein soll.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Typing.Hosting.StatementCompletion;

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.Typing.Contract.StatementCompletion;

type
  TAtlasIdeStatementCompletion = class
  private class var
    FMessage: TProc<string>;
    FRules: IAtlasStatementCompletionRules;
  private
    /// <summary>Ergänzt die Anweisung in der aktiven Ansicht; ATryKind bestimmt den try-Block.</summary>
    class procedure RunWith(ATryKind: TAtlasTryKind); static;
  public
    /// <summary>AMessage zeigt eine Zeile in der Meldungsansicht; ARules rechnet die Ergänzung.</summary>
    class procedure Install(const AMessage: TProc<string>; const ARules: IAtlasStatementCompletionRules); static;
    /// <summary>Vergisst Meldung und Regeln.</summary>
    class procedure Uninstall; static;
    /// <summary>editor.completeStatement an (für Palette und Tastenkürzel)?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Vervollständigt die Anweisung am Cursor im oberen Editor.</summary>
    class procedure Run; static;
    /// <summary>Optionen aus den Einstellungen; AIndentWidth ist der Blockeinzug der IDE.</summary>
    class function Options(AIndentWidth: Integer; ATryKind: TAtlasTryKind): TAtlasStatementOptions; static;
  end;

implementation

uses
  System.Types,
  Vcl.Forms,
  ToolsAPI,
  Atlas.Text.Lines,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Commands.Palette,
  Atlas.Plugin.Localization.Strings,
  Atlas.Vcl.Commands.Palette,
  Atlas.Plugin.Editor.Settings,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Theme.Style,
  Atlas.ToolsApi.Editor.Snapshot,
  Atlas.Vcl.Popup.Area,
  Atlas.IDE.Editor.Typing.Hosting.Settings;

/// <summary>Gerüst nach try erfragen und damit vervollständigen.</summary>
procedure ChooseTryKind;
var
  mCommands: TArray<TAtlasCommand>;
  mCommand: TAtlasCommand;
  mWindow: TAtlasPaletteWindow;
begin
  mCommand := Default(TAtlasCommand);
  mCommand.Id := 'finally';
  mCommand.Caption := TAtlasStrings.Text(TAtlasTextId.CompleteStatementTryFinally);
  mCommands := [mCommand];
  mCommand.Id := 'except';
  mCommand.Caption := TAtlasStrings.Text(TAtlasTextId.CompleteStatementTryExcept);
  mCommands := mCommands + [mCommand];
  mWindow := TAtlasPaletteWindow.CreatePalette(Application, mCommands, nil, TAtlasIdeStyle.Colors);
  mWindow.KeepOrder := True;
  mWindow.OnExecute :=
    procedure(AChosen: TAtlasCommand)
    begin
      TAtlasGuard.Run(TAtlasFeature.EditorCommands,
        procedure
        begin
          if AChosen.Id = 'except' then
          begin
            TAtlasIdeStatementCompletion.RunWith(TAtlasTryKind.TryExcept);
          end
          else
          begin
            TAtlasIdeStatementCompletion.RunWith(TAtlasTryKind.TryFinally);
          end;
        end);
    end;
  mWindow.ShowOver(TAtlasPopupArea.Area);
end;

/// <summary>Cursor auf Zeile ALine (ab 0), Zeichen ACharacter in ALines; nichts, wenn es die Zeile nicht gibt.
/// </summary>
procedure PlaceCursor(const AView: IOTAEditView; const ALines: TArray<string>; ALine, ACharacter,
  ATabWidth: Integer);
var
  mTarget: TOTAEditPos;
begin
  if (ALine < 0) or (ALine > High(ALines)) then
  begin
    Exit;
  end;
  mTarget.Line := ALine + 1;
  mTarget.Col := TLspSession.IndexToColumn(ALines[ALine], ACharacter, ATabWidth);
  AView.CursorPos := mTarget;
  AView.MoveViewToCursor;
  AView.Paint;
end;

{ TAtlasIdeStatementCompletion }

class procedure TAtlasIdeStatementCompletion.RunWith(ATryKind: TAtlasTryKind);
var
  mView: IOTAEditView;
  mText, mError: string;
  mEdit: TAtlasStatementEdit;
  mNew: TAtlasStatementText;
begin
  mView := TAtlasEditorBuffer.ActiveView;
  if not Enabled or (mView = nil) or (mView.Buffer = nil) or mView.Buffer.IsReadOnly then
  begin
    Exit;
  end;
  mText := TAtlasEditorBuffer.Text(mView.Buffer);
  if not FRules.Complete(mText, mView.CursorPos.Line - 1,
    Options(TAtlasEditorBuffer.BlockIndent(mView.Buffer), ATryKind), mEdit) then
  begin
    Exit;
  end;
  mNew.FileName := mView.Buffer.FileName;
  mNew.LineBreak := TTextLines.LineBreakOf(mText);
  mNew.Text := string.Join(mNew.LineBreak, FRules.Apply(mText.Split([#13#10, #10]), mEdit));
  mNew.CursorLine := mEdit.CursorLine;
  mNew.CursorCharacter := mEdit.CursorCharacter;
  FRules.FollowUp(mEdit, mNew, mError);
  if (mError <> '') and Assigned(FMessage) then
  begin
    FMessage(TAtlasStrings.Fmt(TAtlasTextId.EditorFailed, [mError]));
  end;
  TAtlasEditorSnapshots.WriteDifference(mView.Buffer, mText, mNew.Text);
  PlaceCursor(mView, mNew.Text.Split([#13#10, #10]), mNew.CursorLine, mNew.CursorCharacter,
    TAtlasEditorBuffer.TabWidth(mView.Buffer));
end;

class procedure TAtlasIdeStatementCompletion.Install(const AMessage: TProc<string>;
  const ARules: IAtlasStatementCompletionRules);
begin
  FMessage := AMessage;
  FRules := ARules;
end;

class procedure TAtlasIdeStatementCompletion.Uninstall;
begin
  FMessage := nil;
  FRules := nil;
end;

class function TAtlasIdeStatementCompletion.Enabled: Boolean;
begin
  Result := (FRules <> nil) and TAtlasEditorSettings.Current.CompleteStatement;
end;

class procedure TAtlasIdeStatementCompletion.Run;
var
  mView: IOTAEditView;
begin
  mView := TAtlasEditorBuffer.ActiveView;
  if not Enabled or (mView = nil) or (mView.Buffer = nil) or mView.Buffer.IsReadOnly then
  begin
    Exit;
  end;
  if TAtlasTypingSettings.Current.CompleteStatementTryKind = TAtlasTypingSettings.cTryKindExcept then
  begin
    RunWith(TAtlasTryKind.TryExcept);
  end
  else if (TAtlasTypingSettings.Current.CompleteStatementTryKind <> TAtlasTypingSettings.cTryKindAsk) or
    not FRules.NeedsTryKind(TAtlasEditorBuffer.Text(mView.Buffer), mView.CursorPos.Line - 1) then
  begin
    RunWith(TAtlasTryKind.TryFinally);
  end
  else
  begin
    ChooseTryKind;
  end;
end;

class function TAtlasIdeStatementCompletion.Options(AIndentWidth: Integer;
  ATryKind: TAtlasTryKind): TAtlasStatementOptions;
begin
  Result := TAtlasStatementOptions.Defaults;
  if TAtlasTypingSettings.Current.CompleteStatementBeginEnd = TAtlasTypingSettings.cBeginEndAlways then
  begin
    Result.BeginEnd := TAtlasBeginEndMode.Always;
  end
  else if TAtlasTypingSettings.Current.CompleteStatementBeginEnd = TAtlasTypingSettings.cBeginEndNever then
  begin
    Result.BeginEnd := TAtlasBeginEndMode.Never;
  end;
  Result.TryKind := ATryKind;
  Result.IndentWidth := AIndentWidth;
  Result.MethodBody := TAtlasTypingSettings.Current.CompleteStatementMethodBody;
end;

end.
