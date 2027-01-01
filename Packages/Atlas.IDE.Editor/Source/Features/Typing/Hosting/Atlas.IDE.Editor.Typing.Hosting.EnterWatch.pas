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
/// aber, dass Atlas nicht einrücken soll. Die Composition legt das Objekt vor den
/// Handlern an und gibt es nach ihnen frei; eine noch eingereihte Runde verfällt
/// dann. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Typing.Hosting.EnterWatch;

interface

uses
  System.SysUtils,
  Winapi.Windows,
  Vcl.AppEvnts,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.MainThread;

type
  /// <summary>Nach einem Zeilenumbruch in AView; True, wenn der Handler die neue Zeile übernommen hat.</summary>
  TAtlasEnterHandler = reference to function(const AView: IOTAEditView): Boolean;

  /// <summary>Beobachtet Enter im Editor für die angemeldeten Handler.</summary>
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
  private
    FHandlers: TArray<THandler>;
    FShifted: Boolean;
    /// <summary>Gilt, solange das Objekt lebt; eine eingereihte Runde prüft es.</summary>
    FAlive: IAtlasRequestAlive;
    FEvents: TApplicationEvents;
    FPendingFile: string;
    FPendingLines: Integer;
    FPendingAt: UInt64;
    FPendingShift: Boolean;
    /// <summary>Enter im Editor (ohne Strg und Alt): Datei und Zeilenzahl merken; die Taste geht weiter an die
    /// IDE.</summary>
    procedure AppMessage(var Msg: TMsg; var Handled: Boolean);
    /// <summary>Ist mindestens ein Handler eingeschaltet?</summary>
    function AnyEnabled: Boolean;
    /// <summary>Ist die Änderung in AView der Umbruch des gemerkten Tastendrucks in AFileName?</summary>
    function IsPendingBreak(const AView: IOTAEditView; const AFileName: string): Boolean;
    /// <summary>Lässt die eingeschalteten Handler nacheinander laufen, bis einer True liefert.</summary>
    procedure Run(const AView: IOTAEditView);
  public
    /// <summary>Hängt sich an die Nachrichten der Anwendung.</summary>
    constructor Create;
    /// <summary>Verwirft eine eingereihte Runde und löst sich von den Nachrichten der Anwendung.</summary>
    destructor Destroy; override;
    /// <summary>Meldet AHandler unter AName an (ein zweites Add mit demselben Namen ersetzt ihn); AEnabled wird
    /// vor jedem Lauf gefragt.</summary>
    procedure Add(const AName: string; const AEnabled: TFunc<Boolean>; const AHandler: TAtlasEnterHandler);
    /// <summary>Meldet AName ab.</summary>
    procedure Remove(const AName: string);
    /// <summary>Aus EditorViewModified: war die Änderung ein Enter, laufen die Handler.</summary>
    procedure EditorModified(const AView: IOTAEditView);
    /// <summary>EditorModified für die Befehle des Moduls (Ansicht als IInterface, sonst nichts).</summary>
    procedure ViewModified(const AView: IInterface);
    /// <summary>Während die Handler laufen: Der Umbruch kam von Shift+Enter (ohne Einrückung durch Atlas, #3327).
    /// </summary>
    property Shifted: Boolean read FShifted;
  end;

implementation

uses
  System.Classes,
  Winapi.Messages,
  Vcl.Forms,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.Session,
  Atlas.ToolsApi.Editor.Buffer;

{ TAtlasEnterWatch }

constructor TAtlasEnterWatch.Create;
begin
  inherited Create;
  FAlive := TAtlasRequestAlive.Create;
  FEvents := TApplicationEvents.Create(nil);
  FEvents.OnMessage := AppMessage;
end;

destructor TAtlasEnterWatch.Destroy;
begin
  if FAlive <> nil then
  begin
    FAlive.Kill;
  end;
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

function TAtlasEnterWatch.AnyEnabled: Boolean;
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

procedure TAtlasEnterWatch.Run(const AView: IOTAEditView);
var
  mHandlers: TArray<THandler>;
  mHandler: THandler;
  mAlive: IAtlasRequestAlive;
begin
  mAlive := FAlive;
  // Eine Kopie: Ein Handler darf sich abmelden.
  mHandlers := Copy(FHandlers);
  for mHandler in mHandlers do
  begin
    if (not Assigned(mHandler.Enabled) or mHandler.Enabled()) and mHandler.Run(AView) then
    begin
      Exit;
    end;
    // Ein Handler hat das Abmelden ausgelöst: Die übrigen gibt es nicht mehr.
    if not mAlive.Alive then
    begin
      Exit;
    end;
  end;
end;

procedure TAtlasEnterWatch.Add(const AName: string; const AEnabled: TFunc<Boolean>;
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
end;

procedure TAtlasEnterWatch.Remove(const AName: string);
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
end;

procedure TAtlasEnterWatch.ViewModified(const AView: IInterface);
begin
  TAtlasEditorBuffer.WithView(AView, EditorModified);
end;

function TAtlasEnterWatch.IsPendingBreak(const AView: IOTAEditView; const AFileName: string): Boolean;
begin
  Result := (AView <> nil) and (AView.Buffer <> nil) and TPathKeys.Same(AFileName, AView.Buffer.FileName) and
    (TThread.GetTickCount64 - FPendingAt <= cPendingMs) and
    (AView.Buffer.GetLinesInBuffer = FPendingLines + 1);
end;

procedure TAtlasEnterWatch.EditorModified(const AView: IOTAEditView);
var
  mFileName, mLineText: string;
  mCursor: TOTAEditPos;
  mView: IOTAEditView;
  mShifted: Boolean;
  mAlive: IAtlasRequestAlive;
begin
  if FPendingFile = '' then
  begin
    Exit;
  end;
  mFileName := FPendingFile;
  // Nur die erste Änderung nach dem Tastendruck zählt.
  FPendingFile := '';
  if not IsPendingBreak(AView, mFileName) then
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
  mShifted := FPendingShift;
  mAlive := FAlive;
  TAtlasMainThread.ForceQueue(TAtlasFeature.ContinueLines,
    procedure
    begin
      if not mAlive.Alive then
      begin
        Exit;
      end;
      TAtlasGuard.Run(TAtlasFeature.ContinueLines,
        procedure
        begin
          FShifted := mShifted;
          try
            Run(mView);
          finally
            if mAlive.Alive then
            begin
              FShifted := False;
            end;
          end;
        end);
    end);
end;

end.
