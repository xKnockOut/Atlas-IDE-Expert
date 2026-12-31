/// <summary>„Einfügen als Delphi-Typen …“ im Editor: Zwischenablage, Name des Wurzeltyps und Einfügen.</summary>
/// <remarks>
/// „Einfügen als Delphi-Typen …“ (#2558) im Editor: liest die Zwischenablage, fragt nach dem Namen des Wurzeltyps
/// (vorbelegt TRoot bzw. der zuletzt gewählte), lässt den Server JSON oder Tabelle in Typen übersetzen und setzt den
/// Code an den Anfang der Zeile der Einfügemarke, als einen Rückgängig-Schritt. Nichts erkannt, zu groß oder kein
/// Server: eine Meldung, kein Einfügen. Gerechnet wird in Atlas.IDE.Editor.Typing.Internals.PasteAs. Nur im
/// Hauptthread.
/// </remarks>
unit Atlas.IDE.Editor.Typing.Hosting.PasteAs;

interface

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Editor.Typing.Contract.PasteAs;

type
  TAtlasIdePasteAs = class
  private class var
    FSessionOf: TFunc<TLspSession>;
    FWarning: TProc<string>;
    FRules: IAtlasPasteAsRules;
    /// <summary>Zuletzt gewählter Wurzelname, solange das Feature läuft.</summary>
    FRootName: string;
  private
    /// <summary>AText als Warnung melden.</summary>
    class procedure Say(const AText: string); static;
    /// <summary>Zwischenablage und Wurzelname für AView; False, wenn es nichts zu tun gibt (Meldung schon gezeigt).
    /// </summary>
    class function Prepare(const AView: IOTAEditView; out ARequest: TAtlasPasteAsRequest): Boolean; static;
    /// <summary>Antwort AAnswer auf ARequest in AView umsetzen: einfügen oder melden.</summary>
    class procedure Apply(const AView: IOTAEditView; const AText: string; const ARequest: TAtlasPasteAsRequest;
      const AAnswer: TAtlasPasteAsAnswer; const AError: string); static;
  public
    /// <summary>ASessionOf: Sitzung, bei Bedarf gestartet; AWarning zeigt eine Meldung; ARules rechnet.</summary>
    class procedure Install(const ASessionOf: TFunc<TLspSession>; const AWarning: TProc<string>;
      const ARules: IAtlasPasteAsRules); static;
    /// <summary>Vergisst Sitzung, Meldung, Regeln und den zuletzt gewählten Namen.</summary>
    class procedure Uninstall; static;
    /// <summary>Angemeldet?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Fügt die Zwischenablage als Delphi-Typen im oberen Editor ein.</summary>
    class procedure Run; static;
  end;

implementation

uses
  System.JSON,
  Vcl.Clipbrd,
  Vcl.Dialogs,
  Winapi.Windows,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Localization.Strings,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Snapshot,
  Atlas.IDE.Editor.Typing.Hosting.Settings,
  Atlas.IDE.Editor.Typing.Hosting.Texts;

/// <summary>Text der Zwischenablage; '' ohne Text oder wenn sie gesperrt ist.</summary>
function ClipboardText: string;
begin
  Result := '';
  try
    if Clipboard.HasFormat(CF_UNICODETEXT) then
    begin
      Result := Clipboard.AsText;
    end;
  except
    // Gerade von einem anderen Programm gesperrt: wie leer.
    on EClipboardException do
    begin
      Result := '';
    end;
  end;
end;

/// <summary>Antwort des Servers auf ARequest; Kind Invalid ohne Server oder bei einem Fehler (Meldung in AError).
/// </summary>
function Ask(const ASession: TLspSession; const ARules: IAtlasPasteAsRules; const AFileName, AText: string;
  const ARequest: TAtlasPasteAsRequest; out AError: string): TAtlasPasteAsAnswer;
var
  mValue: TJSONValue;
begin
  Result := Default(TAtlasPasteAsAnswer);
  AError := '';
  ASession.Sync(AFileName, AText);
  try
    mValue := ASession.RunCommand(cAtlasPasteAsCommand, ARules.Arguments(ARequest), cAtlasPasteAsTimeoutMs);
  except
    on E: ELspClientError do
    begin
      AError := E.Message;
      Exit;
    end;
  end;
  try
    Result := ARules.ReadAnswer(mValue);
  finally
    mValue.Free;
  end;
end;

/// <summary>Hat AView einen beschreibbaren Puffer?</summary>
function Writable(const AView: IOTAEditView): Boolean;
begin
  Result := (AView <> nil) and (AView.Buffer <> nil) and not AView.Buffer.IsReadOnly;
end;

{ TAtlasIdePasteAs }

class procedure TAtlasIdePasteAs.Install(const ASessionOf: TFunc<TLspSession>; const AWarning: TProc<string>;
  const ARules: IAtlasPasteAsRules);
begin
  FSessionOf := ASessionOf;
  FWarning := AWarning;
  FRules := ARules;
  FRootName := cAtlasPasteAsDefaultRoot;
end;

class procedure TAtlasIdePasteAs.Uninstall;
begin
  FSessionOf := nil;
  FWarning := nil;
  FRules := nil;
  FRootName := '';
end;

class function TAtlasIdePasteAs.Enabled: Boolean;
begin
  Result := FRules <> nil;
end;

class procedure TAtlasIdePasteAs.Say(const AText: string);
begin
  if Assigned(FWarning) then
  begin
    FWarning(AText);
  end;
end;

class function TAtlasIdePasteAs.Prepare(const AView: IOTAEditView; out ARequest: TAtlasPasteAsRequest): Boolean;
var
  mRoot: string;
begin
  ARequest := Default(TAtlasPasteAsRequest);
  ARequest.Text := ClipboardText;
  if Trim(ARequest.Text) = '' then
  begin
    Say(TAtlasTypingUiTexts.Text(TAtlasTypingUiTextId.PasteAsEmpty));
    Exit(False);
  end;
  mRoot := FRootName;
  if not InputQuery(TAtlasStrings.Text(TAtlasTextId.PasteAsCommand),
    TAtlasTypingUiTexts.Text(TAtlasTypingUiTextId.PasteAsRootName), mRoot) then
  begin
    Exit(False);
  end;
  FRootName := Trim(mRoot);
  ARequest.Uri := TLspSession.PathToUri(AView.Buffer.FileName);
  ARequest.Line := AView.CursorPos.Line - 1;
  ARequest.RootName := FRootName;
  ARequest.ObjectKind := TAtlasTypingSettings.Current.PasteAsObjectKind;
  ARequest.TabSize := TAtlasEditorBuffer.BlockIndent(AView.Buffer);
  ARequest.InsertSpaces := True;
  Result := True;
end;

class procedure TAtlasIdePasteAs.Apply(const AView: IOTAEditView; const AText: string;
  const ARequest: TAtlasPasteAsRequest; const AAnswer: TAtlasPasteAsAnswer; const AError: string);
var
  mCursor: TOTAEditPos;
begin
  case AAnswer.Kind of
    TAtlasPasteAsKind.Json, TAtlasPasteAsKind.Table:
      begin
        TAtlasEditorSnapshots.WriteDifference(AView.Buffer, AText, FRules.Inserted(AText, ARequest.Line,
          AAnswer.Code));
        // Einfügemarke hinter den eingefügten Code, an den Anfang der Zeile, in der sie stand.
        mCursor.Line := ARequest.Line + 1 + FRules.LineCount(AAnswer.Code);
        mCursor.Col := 1;
        AView.CursorPos := mCursor;
        AView.MoveViewToCursor;
        AView.Paint;
      end;
    TAtlasPasteAsKind.TooLarge:
      Say(TAtlasTypingUiTexts.Text(TAtlasTypingUiTextId.PasteAsTooLarge));
  else
    if AError <> '' then
    begin
      Say(TAtlasStrings.Fmt(TAtlasTextId.EditorFailed, [TAtlasGuard.MessageText(AError)]));
    end
    else
    begin
      Say(TAtlasTypingUiTexts.Text(TAtlasTypingUiTextId.PasteAsNothing));
    end;
  end;
end;

class procedure TAtlasIdePasteAs.Run;
var
  mView: IOTAEditView;
  mSession: TLspSession;
  mRequest: TAtlasPasteAsRequest;
  mText, mError: string;
  mAnswer: TAtlasPasteAsAnswer;
begin
  mView := TAtlasEditorBuffer.ActiveView;
  if not Enabled or not Writable(mView) or not FRules.Handles(mView.Buffer.FileName) or
    not Prepare(mView, mRequest) then
  begin
    Exit;
  end;
  mSession := nil;
  if Assigned(FSessionOf) then
  begin
    mSession := FSessionOf();
  end;
  if mSession = nil then
  begin
    Say(TAtlasTypingUiTexts.Text(TAtlasTypingUiTextId.PasteAsNoServer));
    Exit;
  end;
  mText := TAtlasEditorBuffer.Text(mView.Buffer);
  mAnswer := Ask(mSession, FRules, mView.Buffer.FileName, mText, mRequest, mError);
  Apply(mView, mText, mRequest, mAnswer, mError);
end;

end.
