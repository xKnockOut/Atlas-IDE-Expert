/// <summary>Tasten für den Selbsttest: gibt dem obersten Editor den Fokus und drückt ein Tastenkürzel über
/// SendInput.</summary>
/// <remarks>
/// Tasten für den Selbsttest (#3638): Ein Szenario drückt Tastenkürzel („Ctrl+Space“), wie es ein Mensch täte. Dazu
/// bekommt der oberste Editor den Fokus, dann gehen die Ereignisse der Taste über SendInput an Windows und kommen im
/// normalen Tastenweg der IDE an (Tastenbindungen von Atlas und der IDE, Codevervollständigung). Das klappt nur, wenn
/// die IDE das vorderste Fenster ist; sonst gingen die Tasten in ein fremdes Programm. Das prüft Press und meldet es
/// als Fehler. Nur im Hauptthread.</remarks>
unit Atlas.IDE.SelfTest.Core.KeyInput;

interface

uses
  System.Classes;

type
  TAtlasSelfTestKeyInput = class
  public
    /// <summary>Drückt ACode mit AModifiers im obersten Editor; False mit Grund in AError, wenn kein Editor offen
    /// ist, die IDE nicht vorn steht oder Windows die Eingabe nicht annimmt. Kehrt sofort zurück: Die Taste
    /// verarbeitet die IDE erst danach in ihrer Nachrichtenschleife.</summary>
    class function Press(ACode: Word; AModifiers: TShiftState; out AError: string): Boolean; static;
  end;

implementation

uses
  Winapi.Windows,
  Vcl.Controls,
  Atlas.ToolsApi.Editor.Windows,
  Atlas.IDE.SelfTest.Core.KeyEvents,
  Atlas.IDE.SelfTest.Core.Texts;

type
  TId = TAtlasSelfTestCoreTextId;

/// <summary>Gehört das vorderste Fenster der Oberfläche zu diesem Prozess?</summary>
function OwnWindowInFront: Boolean;
var
  mWindow: HWND;
  mProcess: DWORD;
begin
  mProcess := 0;
  mWindow := GetForegroundWindow;
  if mWindow <> 0 then
  begin
    GetWindowThreadProcessId(mWindow, @mProcess);
  end;
  Result := mProcess = GetCurrentProcessId;
end;

/// <summary>Eingabe von Windows für AEvent.</summary>
function InputOf(const AEvent: TAtlasScenarioKeyEvent): TInput;
begin
  Result := Default(TInput);
  Result.Itype := INPUT_KEYBOARD;
  Result.ki.wVk := AEvent.Code;
  if AEvent.Extended then
  begin
    Result.ki.dwFlags := Result.ki.dwFlags or KEYEVENTF_EXTENDEDKEY;
  end;
  if AEvent.Up then
  begin
    Result.ki.dwFlags := Result.ki.dwFlags or KEYEVENTF_KEYUP;
  end;
end;

/// <summary>Alle Eingaben für die Taste ACode mit den Umschalttasten AModifiers.</summary>
function InputsOf(ACode: Word; AModifiers: TShiftState): TArray<TInput>;
var
  mEvent: TAtlasScenarioKeyEvent;
begin
  Result := nil;
  for mEvent in TAtlasScenarioKeyEvents.ForKey(ACode, AModifiers) do
  begin
    Result := Result + [InputOf(mEvent)];
  end;
end;

{ TAtlasSelfTestKeyInput }

class function TAtlasSelfTestKeyInput.Press(ACode: Word; AModifiers: TShiftState; out AError: string): Boolean;
var
  mEditor: TWinControl;
  mInputs: TArray<TInput>;
begin
  Result := False;
  AError := '';
  mEditor := TAtlasIdeEditorWindows.TopEditor;
  if mEditor = nil then
  begin
    AError := TAtlasSelfTestCoreTexts.Text(TId.KeyNoEditor);
    Exit;
  end;
  if not OwnWindowInFront then
  begin
    AError := TAtlasSelfTestCoreTexts.Text(TId.KeyNotForeground);
    Exit;
  end;
  if mEditor.CanFocus and mEditor.Showing then
  begin
    mEditor.SetFocus;
  end;
  mInputs := InputsOf(ACode, AModifiers);
  Result := SendInput(Length(mInputs), mInputs[0], SizeOf(TInput)) = Cardinal(Length(mInputs));
  if not Result then
  begin
    AError := TAtlasSelfTestCoreTexts.Text(TId.KeySendFailed);
  end;
end;

end.
