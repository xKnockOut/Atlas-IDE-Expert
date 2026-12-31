/// <summary>Texte der Dialogfenster eines Prozesses für den Leckbericht, Adapter zu Windows.</summary>
/// <remarks>
/// Leckbericht am Ende einer Debug-Sitzung (#1875): ReportMemoryLeaksOnShutdown zeigt ein Meldungsfenster. Gelesen
/// werden die Texte der Kindfenster aller sichtbaren Dialoge des Prozesses (GetWindowText), ohne sie zu
/// bedienen.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.LeakWindows;

interface

type
  /// <summary>Liest die Texte der Dialogfenster eines Prozesses.</summary>
  TAtlasLeakWindows = record
  public
    /// <summary>Texte in den sichtbaren Dialogfenstern des Prozesses AProcessId, ohne leere.</summary>
    class function Texts(AProcessId: Cardinal): TArray<string>; static;
  end;

implementation

uses
  Winapi.Windows,
  System.Math;

const
  cDialogClass = '#32770';
  cMaxText = 8192;

type
  /// <summary>Sammelt die Texte der Dialogfenster eines Prozesses.</summary>
  TWindowTexts = record
    ProcessId: Cardinal;
    Texts: TArray<string>;
  end;
  PWindowTexts = ^TWindowTexts;

/// <summary>Text von AWindow, höchstens cMaxText Zeichen.</summary>
function WindowText(AWindow: HWND): string;
var
  mLength: Integer;
begin
  mLength := GetWindowTextLength(AWindow);
  if mLength <= 0 then
  begin
    Exit('');
  end;
  SetLength(Result, Min(mLength, cMaxText) + 1);
  SetLength(Result, GetWindowText(AWindow, PChar(Result), Length(Result)));
end;

/// <summary>EnumChildWindows: hängt den Text von AWindow an die Sammlung AData an.</summary>
function CollectChild(AWindow: HWND; AData: LPARAM): BOOL; stdcall;
var
  mText: string;
begin
  mText := WindowText(AWindow);
  if mText <> '' then
  begin
    PWindowTexts(AData).Texts := PWindowTexts(AData).Texts + [mText];
  end;
  Result := True;
end;

/// <summary>EnumWindows: sammelt die Kindfenster von AWindow, wenn es ein sichtbarer Dialog des Prozesses
/// ist.</summary>
function CollectWindow(AWindow: HWND; AData: LPARAM): BOOL; stdcall;
var
  mProcessId: DWORD;
  mClass: array[0..255] of Char;
begin
  Result := True;
  mProcessId := 0;
  GetWindowThreadProcessId(AWindow, @mProcessId);
  if (mProcessId <> PWindowTexts(AData).ProcessId) or not IsWindowVisible(AWindow) then
  begin
    Exit;
  end;
  GetClassName(AWindow, mClass, Length(mClass));
  if string(mClass) = cDialogClass then
  begin
    EnumChildWindows(AWindow, @CollectChild, AData);
  end;
end;

{ TAtlasLeakWindows }

class function TAtlasLeakWindows.Texts(AProcessId: Cardinal): TArray<string>;
var
  mTexts: TWindowTexts;
begin
  mTexts := Default(TWindowTexts);
  mTexts.ProcessId := AProcessId;
  EnumWindows(@CollectWindow, LPARAM(@mTexts));
  Result := mTexts.Texts;
end;

end.
