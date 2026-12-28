/// <summary>Anweisung vervollständigen im Editor (Strg+Umschalt+Enter): Puffer, Server und Cursor.</summary>
/// <remarks>
/// Anweisung vervollständigen (#697) im Editor: Strg+Umschalt+Enter. Was
/// fehlt, rechnet Atlas.IDE.Editor.Typing.StatementCompletion aus; hier bleiben
/// Puffer, Server und Cursor.
/// - Methodenrumpf und case-Zweige kommen vom Server (Code-Aktionen mit den
///   Kennungen class.bodies bzw. case.complete). Atlas schickt ihm dafür den
///   ergänzten Text, holt die Aktion, wendet ihre Änderungen auf diesen Text an
///   und schreibt erst dann, mit einem Schreiber (CreateUndoableWriter): Alles
///   ist ein Rückgängig-Schritt. Ohne Server oder Aktion bleibt es beim Gerüst.
/// - tryKind "ask": Vor einem try ohne finally/except fragt eine kleine
///   Auswahl, welches Gerüst es sein soll.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Typing.Hosting.StatementCompletion;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Editor.Typing.Contract.StatementCompletion;

type
  TAtlasIdeStatementCompletion = class
  private class var
    FSessionOf: TFunc<TLspSession>;
    FMessage: TProc<string>;
    FRules: IAtlasStatementCompletionRules;
  private
    /// <summary>Ergänzt die Anweisung in der aktiven Ansicht; ATryKind bestimmt den try-Block.</summary>
    class procedure RunWith(ATryKind: TAtlasTryKind); static;
    class function Followed(const AFileName, ANewText, ALineBreak: string; const AEdit: TAtlasStatementEdit;
      var ACursorLine, ACursorCharacter: Integer): string; static;
  public
    /// <summary>ASessionOf: laufende Sitzung oder nil; AMessage zeigt eine Zeile in der Meldungsansicht; ARules
    /// rechnet die Ergänzung.</summary>
    class procedure Install(const ASessionOf: TFunc<TLspSession>; const AMessage: TProc<string>;
      const ARules: IAtlasStatementCompletionRules); static;
    /// <summary>Vergisst Sitzung, Meldung und Regeln.</summary>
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
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.TextChanges,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Lsp.Client,
  Atlas.Plugin.Commands.Palette,
  Atlas.Plugin.Localization.Strings,
  Atlas.Vcl.Commands.Palette,
  Atlas.Plugin.Editor.Settings,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Theme.Style,
  Atlas.ToolsApi.Editor.Snapshot,
  Atlas.Vcl.Popup.Area,
  Atlas.IDE.Editor.Typing.Hosting.Settings;

const
  // Wie ClassBodiesTag und CaseCompleteTag des Servers (Editing.CodeActions).
  cClassBodiesTag = 'class.bodies';
  cCaseCompleteTag = 'case.complete';

function LineCount(const AText: string): Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  for mIndex := 1 to Length(AText) do
  begin
    if AText[mIndex] = #10 then
    begin
      Inc(Result);
    end;
  end;
end;

type
  /// <summary>Code-Aktion mit Tag an Position für Text (dem Server vorher geschickt) in FileName; Zeilenumbrüche
  /// wie LineBreak.</summary>
  TActionRequest = record
    FileName: string;
    Text: string;
    LineBreak: string;
    Tag: string;
    Position: TLspTextPosition;
  end;

/// <summary>Änderungen der ersten nutzbaren Code-Aktion von ARequest in ihrer Datei; False ohne.</summary>
function ActionEdits(const ASession: TLspSession; const ARequest: TActionRequest;
  out AEdits: TArray<TLspTextEdit>): Boolean;
var
  mAction: TLspCodeAction;
  mFiles: TLspFileEdits;
begin
  AEdits := nil;
  ASession.Sync(ARequest.FileName, ARequest.Text);
  for mAction in ASession.CodeActions(ARequest.FileName, TLspRange.Create(ARequest.Position.Line,
    ARequest.Position.Character, ARequest.Position.Line, ARequest.Position.Character)) do
  begin
    if SameText(mAction.Tag, ARequest.Tag) and (mAction.Disabled = '') then
    begin
      for mFiles in mAction.Edit.Files do
      begin
        if SameText(mFiles.FileName, ARequest.FileName) then
        begin
          AEdits := AEdits + mFiles.Edits;
        end;
      end;
      Break;
    end;
  end;
  Result := Length(AEdits) > 0;
end;

/// <summary>Code-Aktion von ARequest angewandt; False ohne Aktion. ACursorLine verschiebt sich um die Zeilen, die
/// vor ihr dazukommen.</summary>
function WithServerAction(const ASession: TLspSession; const ARequest: TActionRequest; var ACursorLine: Integer;
  out AResult: string): Boolean;
var
  mEdits: TArray<TLspTextEdit>;
  mIndex, mShift: Integer;
begin
  AResult := ARequest.Text;
  Result := ActionEdits(ASession, ARequest, mEdits);
  if not Result then
  begin
    Exit;
  end;
  mShift := 0;
  for mIndex := 0 to High(mEdits) do
  begin
    // Zeilenumbrüche wie im Puffer.
    mEdits[mIndex].NewText := StringReplace(StringReplace(mEdits[mIndex].NewText, #13#10, #10, [rfReplaceAll]),
      #10, ARequest.LineBreak, [rfReplaceAll]);
    if mEdits[mIndex].EndPos.Line < ACursorLine then
    begin
      Inc(mShift, LineCount(mEdits[mIndex].NewText) - (mEdits[mIndex].EndPos.Line - mEdits[mIndex].StartPos.Line));
    end;
  end;
  AResult := TLspEdits.Apply(ARequest.Text, mEdits);
  Inc(ACursorLine, mShift);
end;

/// <summary>Kennung der Code-Aktion, die AFollowUp nachliefert ('' ohne).</summary>
function FollowUpTag(AFollowUp: TAtlasStatementFollowUp): string;
begin
  Result := '';
  if AFollowUp = TAtlasStatementFollowUp.MethodBody then
  begin
    Result := cClassBodiesTag;
  end
  else if AFollowUp = TAtlasStatementFollowUp.CaseBranches then
  begin
    Result := cCaseCompleteTag;
  end;
end;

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
  mText, mLineBreak, mFinal: string;
  mEdit: TAtlasStatementEdit;
  mCursorLine, mCursorCharacter: Integer;
begin
  mView := TAtlasEditorBuffer.ActiveView;
  if not Enabled or (mView = nil) or (mView.Buffer = nil) or mView.Buffer.IsReadOnly then
  begin
    Exit;
  end;
  mText := TAtlasEditorBuffer.Text(mView.Buffer);
  mLineBreak := #10;
  if Pos(#13#10, mText) > 0 then
  begin
    mLineBreak := #13#10;
  end;
  if not FRules.Complete(mText, mView.CursorPos.Line - 1,
    Options(TAtlasEditorBuffer.BlockIndent(mView.Buffer), ATryKind), mEdit) then
  begin
    Exit;
  end;
  mCursorLine := mEdit.CursorLine;
  mCursorCharacter := mEdit.CursorCharacter;
  mFinal := Followed(mView.Buffer.FileName, string.Join(mLineBreak,
    FRules.Apply(mText.Split([#13#10, #10]), mEdit)), mLineBreak, mEdit, mCursorLine,
    mCursorCharacter);
  TAtlasEditorSnapshots.WriteDifference(mView.Buffer, mText, mFinal);
  PlaceCursor(mView, mFinal.Split([#13#10, #10]), mCursorLine, mCursorCharacter,
    TAtlasEditorBuffer.TabWidth(mView.Buffer));
end;

/// <summary>Rumpf bzw. Zweige vom Server, auf den ergänzten Text ANewText; ohne Server oder Antwort bleibt es beim
/// Gerüst.</summary>
class function TAtlasIdeStatementCompletion.Followed(const AFileName, ANewText, ALineBreak: string;
  const AEdit: TAtlasStatementEdit; var ACursorLine, ACursorCharacter: Integer): string;
var
  mRequest: TActionRequest;
  mSession: TLspSession;
  mLines: TArray<string>;
begin
  Result := ANewText;
  mRequest.FileName := AFileName;
  mRequest.Text := ANewText;
  mRequest.LineBreak := ALineBreak;
  mRequest.Tag := FollowUpTag(AEdit.FollowUp);
  mRequest.Position := TLspTextPosition.Create(AEdit.FollowLine, AEdit.FollowCharacter);
  mSession := nil;
  if (mRequest.Tag <> '') and Assigned(FSessionOf) then
  begin
    mSession := FSessionOf();
  end;
  if mSession = nil then
  begin
    Exit;
  end;
  try
    if WithServerAction(mSession, mRequest, ACursorLine, Result) and
      (AEdit.FollowUp = TAtlasStatementFollowUp.CaseBranches) then
    begin
      mLines := Result.Split([#13#10, #10]);
      if FRules.AfterCaseBranches(mLines, ACursorLine, ACursorCharacter) then
      begin
        Result := string.Join(ALineBreak, mLines);
      end;
    end;
  except
    on E: ELspClientError do
      if Assigned(FMessage) then
      begin
        FMessage(TAtlasStrings.Fmt(TAtlasTextId.EditorFailed, [E.Message]));
      end;
    on E: ELspEditError do
      if Assigned(FMessage) then
      begin
        FMessage(TAtlasStrings.Fmt(TAtlasTextId.EditorFailed, [E.Message]));
      end;
  end;
end;

class procedure TAtlasIdeStatementCompletion.Install(const ASessionOf: TFunc<TLspSession>;
  const AMessage: TProc<string>; const ARules: IAtlasStatementCompletionRules);
begin
  FSessionOf := ASessionOf;
  FMessage := AMessage;
  FRules := ARules;
end;

class procedure TAtlasIdeStatementCompletion.Uninstall;
begin
  FSessionOf := nil;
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
