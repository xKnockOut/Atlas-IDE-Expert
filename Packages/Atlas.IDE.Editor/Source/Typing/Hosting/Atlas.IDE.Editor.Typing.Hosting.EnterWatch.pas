/// <summary>Zeilenumbruch im Editor erkennen, ohne Enter zu binden, und die angemeldeten Handler laufen
/// lassen.</summary>
/// <remarks>
/// Zeilenumbruch im Editor erkennen (#696, #671), ohne Enter zu binden: Die
/// Taste gehört der IDE (Vervollständigung, Vorlagen, Einzug).
/// Application.OnMessage sieht das WM_KEYDOWN, bevor die IDE es verarbeitet,
/// lässt es durch und merkt sich Datei und Zeilenzahl. Kommt die nächste
/// Änderung derselben Datei kurz danach mit genau einer Zeile mehr und steht der
/// Cursor am Zeilenanfang (davor nur Leerraum), war es ein Zeilenumbruch.
/// Einfügen aus der Zwischenablage zählt so nicht.
/// Danach (in der Warteschlange des Hauptthreads, nie im Notifier) laufen die
/// angemeldeten Handler in der Reihenfolge der Anmeldung; der erste, der die
/// Zeile übernimmt (True), beendet die Runde: Kommentar fortsetzen vor Muster
/// fortsetzen. Shift+Enter (#3327) läuft wie Enter, Shifted sagt den Handlern
/// aber, dass Atlas nicht einrücken soll. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Typing.Hosting.EnterWatch;

interface

uses
  System.SysUtils,
  Winapi.Windows,
  Vcl.AppEvnts,
  ToolsAPI;

type
  /// <summary>Nach einem Zeilenumbruch in AView; True, wenn der Handler die neue Zeile übernommen hat.</summary>
  TAtlasEnterHandler = reference to function(const AView: IOTAEditView): Boolean;

  TAtlasEnterWatch = class
  private const
    /// <summary>So lange nach dem Tastendruck gilt eine Änderung als sein Zeilenumbruch.</summary>
    cPendingMs = 1000;
  private type
    THandler = record
      Name: string;
      Enabled: TFunc<Boolean>;
      Run: TAtlasEnterHandler;
    end;
  private class var
    FInstance: TAtlasEnterWatch;
    FHandlers: TArray<THandler>;
    FShifted: Boolean;
  private
    FEvents: TApplicationEvents;
    FPendingFile: string;
    FPendingLines: Integer;
    FPendingAt: UInt64;
    FPendingShift: Boolean;
    /// <summary>Enter im Editor (ohne Strg und Alt): Datei und Zeilenzahl merken; die Taste geht weiter an die
    /// IDE.</summary>
    procedure AppMessage(var Msg: TMsg; var Handled: Boolean);
    /// <summary>Ist mindestens ein Handler eingeschaltet?</summary>
    class function AnyEnabled: Boolean; static;
    /// <summary>Lässt die eingeschalteten Handler nacheinander laufen, bis einer True liefert.</summary>
    class procedure Run(const AView: IOTAEditView); static;
  public
    /// <summary>Hängt sich an die Nachrichten der Anwendung.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Meldet AHandler unter AName an (ein zweites Add mit demselben Namen ersetzt ihn); AEnabled wird
    /// vor jedem Lauf gefragt.</summary>
    class procedure Add(const AName: string; const AEnabled: TFunc<Boolean>; const AHandler: TAtlasEnterHandler);
      static;
    /// <summary>Meldet AName ab; mit dem letzten Handler endet die Beobachtung.</summary>
    class procedure Remove(const AName: string); static;
    /// <summary>Aus EditorViewModified: war die Änderung ein Enter, laufen die Handler.</summary>
    class procedure EditorModified(const AView: IOTAEditView); static;
    /// <summary>EditorModified für die Befehle des Moduls (Ansicht als IInterface, sonst nichts).</summary>
    class procedure ViewModified(const AView: IInterface); static;
    /// <summary>Während die Handler laufen: Der Umbruch kam von Shift+Enter (ohne Einrückung durch Atlas, #3327).
    /// </summary>
    class property Shifted: Boolean read FShifted;
  end;

implementation

uses
  System.Classes,
  Winapi.Messages,
  Vcl.Forms,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Lsp.Session,
  Atlas.ToolsApi.Editor.Buffer;

{ TAtlasEnterWatch }

constructor TAtlasEnterWatch.Create;
begin
  inherited Create;
  FEvents := TApplicationEvents.Create(nil);
  FEvents.OnMessage := AppMessage;
end;

destructor TAtlasEnterWatch.Destroy;
begin
  // Erst abmelden, dann freigeben (#493).
  FreeAndNil(FEvents);
  inherited;
end;

procedure TAtlasEnterWatch.AppMessage(var Msg: TMsg; var Handled: Boolean);
var
  mView: IOTAEditView;
begin
  if (Msg.message <> WM_KEYDOWN) or (Msg.wParam <> VK_RETURN) then
  begin
    Exit;
  end;
  try
    FPendingFile := '';
    // Strg+Enter und Alt+Enter sind Befehle, kein Zeilenumbruch; nur im Editor selbst.
    if not AnyEnabled or (GetKeyState(VK_CONTROL) < 0) or (GetKeyState(VK_MENU) < 0) or
      (Screen.ActiveControl = nil) or not Screen.ActiveControl.ClassNameIs('TEditControl') then
    begin
      Exit;
    end;
    mView := TAtlasEditorBuffer.ActiveView;
    if (mView = nil) or (mView.Buffer = nil) then
    begin
      Exit;
    end;
    FPendingFile := mView.Buffer.FileName;
    FPendingLines := mView.Buffer.GetLinesInBuffer;
    FPendingAt := TThread.GetTickCount64;
    FPendingShift := GetKeyState(VK_SHIFT) < 0;
  except
    // Die Taste geht in jedem Fall an die IDE (Handled bleibt False).
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.ContinueLines, E);
  end;
end;

class function TAtlasEnterWatch.AnyEnabled: Boolean;
var
  mHandler: THandler;
begin
  Result := False;
  for mHandler in FHandlers do
  begin
    if not Assigned(mHandler.Enabled) or mHandler.Enabled() then
    begin
      Exit(True);
    end;
  end;
end;

class procedure TAtlasEnterWatch.Run(const AView: IOTAEditView);
var
  mHandlers: TArray<THandler>;
  mHandler: THandler;
begin
  // Eine Kopie: Ein Handler darf sich abmelden.
  mHandlers := Copy(FHandlers);
  for mHandler in mHandlers do
  begin
    if (not Assigned(mHandler.Enabled) or mHandler.Enabled()) and mHandler.Run(AView) then
    begin
      Exit;
    end;
  end;
end;

class procedure TAtlasEnterWatch.Add(const AName: string; const AEnabled: TFunc<Boolean>;
  const AHandler: TAtlasEnterHandler);
var
  mHandler: THandler;
  mIndex: Integer;
begin
  mHandler.Name := AName;
  mHandler.Enabled := AEnabled;
  mHandler.Run := AHandler;
  for mIndex := 0 to High(FHandlers) do
  begin
    if SameText(FHandlers[mIndex].Name, AName) then
    begin
      FHandlers[mIndex] := mHandler;
      Exit;
    end;
  end;
  FHandlers := FHandlers + [mHandler];
  if FInstance = nil then
  begin
    FInstance := TAtlasEnterWatch.Create;
  end;
end;

class procedure TAtlasEnterWatch.Remove(const AName: string);
var
  mIndex: Integer;
begin
  for mIndex := High(FHandlers) downto 0 do
  begin
    if SameText(FHandlers[mIndex].Name, AName) then
    begin
      Delete(FHandlers, mIndex, 1);
    end;
  end;
  if Length(FHandlers) = 0 then
  begin
    FHandlers := nil;
    FreeAndNil(FInstance);
  end;
end;

class procedure TAtlasEnterWatch.ViewModified(const AView: IInterface);
begin
  TAtlasEditorBuffer.WithView(AView, EditorModified);
end;

class procedure TAtlasEnterWatch.EditorModified(const AView: IOTAEditView);
var
  mFileName, mLineText: string;
  mCursor: TOTAEditPos;
  mView: IOTAEditView;
  mShifted: Boolean;
begin
  if (FInstance = nil) or (FInstance.FPendingFile = '') then
  begin
    Exit;
  end;
  mFileName := FInstance.FPendingFile;
  // Nur die erste Änderung nach dem Tastendruck zählt.
  FInstance.FPendingFile := '';
  if (AView = nil) or (AView.Buffer = nil) or not TPathKeys.Same(mFileName, AView.Buffer.FileName) or
    (TThread.GetTickCount64 - FInstance.FPendingAt > cPendingMs) or
    (AView.Buffer.GetLinesInBuffer <> FInstance.FPendingLines + 1) then
  begin
    Exit;
  end;
  mCursor := AView.CursorPos;
  if mCursor.Line <= 1 then
  begin
    Exit;
  end;
  mLineText := TAtlasEditorBuffer.LineText(AView, mCursor.Line);
  if Trim(Copy(mLineText, 1, TLspSession.ColumnToIndex(mLineText, mCursor.Col,
    TAtlasEditorBuffer.TabWidth(AView.Buffer)))) <> '' then
  begin
    Exit;
  end;
  // Erst nach der Änderung, wenn die IDE den Cursor gesetzt hat.
  mView := AView;
  mShifted := FInstance.FPendingShift;
  TAtlasMainThread.ForceQueue(TAtlasFeature.ContinueLines,
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.ContinueLines,
        procedure
        begin
          FShifted := mShifted;
          try
            Run(mView);
          finally
            FShifted := False;
          end;
        end);
    end);
end;

end.
