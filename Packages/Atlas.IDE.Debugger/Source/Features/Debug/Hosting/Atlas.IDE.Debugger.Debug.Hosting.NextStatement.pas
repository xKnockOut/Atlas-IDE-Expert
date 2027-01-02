/// <summary>Nächste Anweisung setzen (#871) in der IDE ohne Oberfläche: Zielzeile prüfen, Folge nennen und den
/// Befehlszeiger des angehaltenen Threads umsetzen.</summary>
/// <remarks>
/// Nächste Anweisung setzen (#871) in der IDE, ohne Oberfläche (die Spalte mit dem ziehbaren Pfeil liegt in
/// Atlas.IDE.Debugger.Debug.Hosting.NextStatementColumn):
/// - Prüfen: TAtlasNextStatement auf dem Text der Datei des Ausführungspunkts; Folge bzw. Grund als Text.
/// - Setzen: Die IDE beantwortet nur „welche Zeile hat diese Adresse“ (IOTAProcess.SourceLocationFromAddress);
///   TAtlasNextStatement.FindAddress sucht damit vom Befehlszähler aus die Adresse der Zielzeile. Der
///   Befehlszähler wird im Thread-Kontext der IDE geschrieben (IOTAThread.OTAThreadContextEx, win32.Eip bzw.
///   win64.Rip) und zur Kontrolle wieder gelesen. Andere Plattformen lehnt Atlas ab.
/// - Beim ersten Setzen ein Hinweis auf die Folgen (experimentell); bestätigt wird er gemerkt.
/// - Bis zum nächsten Halt gilt die gesetzte Zeile als Ausführungspunkt (die IDE zeichnet ihren Pfeil erst beim
///   nächsten Schritt neu).
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.NextStatement;

interface

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.IDE.Debugger.Debug.Contract.NextStatement,
  Atlas.Plugin.Notifications.MessageSink,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  TAtlasIdeNextStatement = class
  private
    FDebug: TAtlasDebugContext;
    FMessage: TAtlasMessageSink;
    FStarted: Boolean;
    FCheck: IAtlasNextStatementCheck;
    FCheckText: string;
    FMovedFile: string;
    FMovedLine: Integer;
    FMovedStop: Integer;
    /// <summary>Thread, dessen Ausführungspunkt verschoben wurde.</summary>
    FMovedThread: Cardinal;
    /// <summary>Prüfung für AText, nur bei geändertem Text neu gelesen.</summary>
    function CheckFor(const AText: string): IAtlasNextStatementCheck;
    /// <summary>Datei und Zeile (0-basiert) des Ziels: Zeile am Rand, sonst die Schreibmarke im aktiven Editor; ohne
    /// Editor Meldung und False.</summary>
    function TargetLine(out AFileName: string; out ALine: Integer): Boolean;
    /// <summary>Hinweis vor dem ersten Setzen bestätigt? Nach „Ja“ wird er nicht mehr gezeigt.</summary>
    class function Confirmed: Boolean; static;
    /// <summary>Liest den Befehlszeiger des Threads (Rip unter Win64, sonst Eip); False bei Adresse 0.</summary>
    function ReadAddress(const AThread: IOTAThread; out AAddress: UInt64): Boolean;
    /// <summary>Schreibt den Befehlszeiger des Threads; True nur, wenn der Debugger den Wert übernommen hat.</summary>
    function WriteAddress(const AThread: IOTAThread; AAddress: UInt64): Boolean;
    /// <summary>Plattform des Starts ist Win32 oder Win64? Sonst Meldung und False.</summary>
    function Supported: Boolean;
    /// <summary>Folge des Sprungs von Zeile AFrom nach ATo als Text (gleiche Zeile, übersprungene oder erneut laufende
    /// Zeilen).</summary>
    function EffectText(AFrom, ATo: Integer): string;
    /// <summary>Angehalten, Ziel erlaubt, Plattform passt, Hinweis bestätigt? AText: Folge; sonst Meldung.</summary>
    function Prepare(const AFileName: string; ALine: Integer; out AThread: IOTAThread;
      out AText: string): Boolean;
    /// <summary>Adresse der Zielzeile über die IDE; sonst Meldung.</summary>
    function Locate(const AThread: IOTAThread; const AFileName: string; ALine: Integer;
      out AAddress: UInt64): Boolean;
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext);
    /// <summary>Teil starten; AMessage schreibt eine Zeile in die Meldungsansicht.</summary>
    procedure Start(const AMessage: TProc<string>);
    /// <summary>Beendet den Teil und vergisst Prüfung, Meldung und zuletzt gesetzte Stelle.</summary>
    procedure Release;
    /// <summary>Teil gestartet?</summary>
    function Started: Boolean;
    /// <summary>debug.dragNextStatement an (und Atlas an) und Teil gestartet?</summary>
    function Enabled: Boolean;
    /// <summary>Ausführungspunkt (Zeile ab 0): nach eigenem Setzen die gesetzte Zeile bis zum nächsten Halt,
    /// sonst die des angehaltenen Threads. False, wenn das Programm nicht angehalten ist.</summary>
    function Current(out AFileName: string; out ALine: Integer): Boolean;
    /// <summary>Darf die nächste Anweisung auf ALine (ab 0) von AFileName? AText: Folge („Zeilen 117–119 laufen
    /// erneut“) bzw. Grund der Sperre.</summary>
    function Preview(const AFileName: string; ALine: Integer; out AText: string): Boolean;
    /// <summary>Nächste Anweisung auf ALine (ab 0) von AFileName setzen; False mit Meldung.</summary>
    function MoveTo(const AFileName: string; ALine: Integer): Boolean;
    /// <summary>Befehl Atlas.DebugSetNextStatement: Zeile des letzten Rechtsklicks in den Rand, sonst die Zeile der
    /// Schreibmarke.</summary>
    procedure SetHere;
  end;

implementation

uses
  Winapi.Windows,
  Vcl.Dialogs,
  System.UITypes,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Files.Service,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.IDE.Debugger.Debug.Hosting.Breakpoints,
  Atlas.IDE.Debugger.Debug.Hosting.NextStatementTexts,
  Atlas.IDE.Debugger.Debug.Hosting.Settings;

const
  cWin32 = 'Win32';
  cWin64 = 'Win64';

type
{$IFDEF CPUX64}
  // ToolsAPI: win32 ist Winapi.Windows.TContext, in der 64-Bit-IDE also der x64-Kontext ohne Eip (E2003 im
  // Win64-Bau). Den Kontext eines 32-Bit-Programms liest die 64-Bit-IDE im WOW64-Aufbau.
  PAtlasWin32Context = PWow64Context;
{$ELSE}
  PAtlasWin32Context = PContext;
{$ENDIF}

/// <summary>Thread-Kontext eines 32-Bit-Programms in AContext, je nach Bitbreite der IDE.</summary>
function Win32Context(var AContext: TOTAThreadContextEx): PAtlasWin32Context;
begin
  Result := PAtlasWin32Context(@AContext.win32);
end;

{ TAtlasIdeNextStatement }

constructor TAtlasIdeNextStatement.Create(ADebug: TAtlasDebugContext);
begin
  inherited Create;
  FDebug := ADebug;
end;

procedure TAtlasIdeNextStatement.Start(const AMessage: TProc<string>);
begin
  FMessage := TAtlasMessageSink.Create(AMessage);
  FMovedStop := -1;
  FStarted := True;
  FDebug.Session.Start;
end;

procedure TAtlasIdeNextStatement.Release;
begin
  FStarted := False;
  FMessage.Clear;
  FCheck := nil;
  FCheckText := '';
  FMovedFile := '';
  FMovedStop := -1;
end;

function TAtlasIdeNextStatement.Started: Boolean;
begin
  Result := FStarted;
end;

function TAtlasIdeNextStatement.Enabled: Boolean;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasSettings.Current;
  Result := FStarted and mSettings.Enabled and TAtlasDebuggerSettings.From(mSettings).DebugDragNextStatement;
end;

function TAtlasIdeNextStatement.CheckFor(const AText: string): IAtlasNextStatementCheck;
begin
  if (FCheck = nil) or (AText <> FCheckText) then
  begin
    FCheck := FDebug.BreakpointLogic.NextStatement.NewCheck(AText);
    FCheckText := AText;
  end;
  Result := FCheck;
end;

function TAtlasIdeNextStatement.Current(out AFileName: string; out ALine: Integer): Boolean;
var
  mProcess: IOTAProcess;
begin
  AFileName := '';
  ALine := -1;
  mProcess := TAtlasIdeBreakpoints.StoppedProcess;
  if mProcess = nil then
  begin
    Exit(False);
  end;
  // Die gemerkte Stelle gilt nur für den verschobenen Thread; nach einem Wechsel zählt die des anderen.
  if (FMovedFile <> '') and (FMovedStop = FDebug.Session.StopCount) and (mProcess.CurrentThread <> nil) and
    (mProcess.CurrentThread.GetOSThreadID = FMovedThread) then
  begin
    AFileName := FMovedFile;
    ALine := FMovedLine;
    Exit(True);
  end;
  Result := TAtlasIdeBreakpoints.Position(mProcess.CurrentThread, AFileName, ALine);
end;

function TAtlasIdeNextStatement.EffectText(AFrom, ATo: Integer): string;
var
  mFirst, mLast: Integer;
  mEffect: TAtlasNextStatementEffect;
  mId: TAtlasNextStatementTextId;
begin
  mEffect := FDebug.BreakpointLogic.NextStatement.Effect(AFrom, ATo, mFirst, mLast);
  if mEffect = TAtlasNextStatementEffect.None then
  begin
    Exit(TAtlasNextStatementStrings.Text(TAtlasNextStatementTextId.SameLine));
  end;
  if mEffect = TAtlasNextStatementEffect.Rerun then
  begin
    mId := TAtlasNextStatementTextId.RerunMany;
    if mFirst = mLast then
    begin
      mId := TAtlasNextStatementTextId.RerunOne;
    end;
  end
  else
  begin
    mId := TAtlasNextStatementTextId.SkipMany;
    if mFirst = mLast then
    begin
      mId := TAtlasNextStatementTextId.SkipOne;
    end;
  end;
  // Eine Zeile: der zweite Wert bleibt ungenutzt.
  Result := TAtlasNextStatementStrings.Fmt(mId, [mFirst + 1, mLast + 1]);
end;

/// <summary>Grund der Sperre als Text.</summary>
function VerdictText(AVerdict: TAtlasNextStatementVerdict): string;
const
  cIds: array[TAtlasNextStatementVerdict] of TAtlasNextStatementTextId = (TAtlasNextStatementTextId.TipTitle,
    TAtlasNextStatementTextId.SameLine, TAtlasNextStatementTextId.OutsideRoutine, TAtlasNextStatementTextId.NoCode,
    TAtlasNextStatementTextId.OtherBlock, TAtlasNextStatementTextId.ForHead);
begin
  Result := TAtlasNextStatementStrings.Text(cIds[AVerdict]);
end;

{ TAtlasIdeNextStatement }

function TAtlasIdeNextStatement.Preview(const AFileName: string; ALine: Integer; out AText: string): Boolean;
var
  mFileName, mSource: string;
  mFrom: Integer;
  mVerdict: TAtlasNextStatementVerdict;
begin
  Result := False;
  if not Current(mFileName, mFrom) then
  begin
    AText := TAtlasNextStatementStrings.Text(TAtlasNextStatementTextId.NotStopped);
    Exit;
  end;
  if not TPathKeys.Same(mFileName, AFileName) or not TAtlasIdeFiles.SourceText(AFileName, mSource) then
  begin
    AText := VerdictText(TAtlasNextStatementVerdict.OutsideRoutine);
    Exit;
  end;
  mVerdict := CheckFor(mSource).Check(mFrom, ALine);
  Result := mVerdict = TAtlasNextStatementVerdict.Allowed;
  if Result then
  begin
    AText := EffectText(mFrom, ALine);
  end
  else
  begin
    AText := VerdictText(mVerdict);
  end;
end;

function TAtlasIdeNextStatement.Supported: Boolean;
var
  mPlatform: string;
begin
  mPlatform := FDebug.Session.Launch.Target;
  Result := SameText(mPlatform, cWin32) or SameText(mPlatform, cWin64);
  if not Result then
  begin
    FMessage.Say(TAtlasNextStatementStrings.Fmt(TAtlasNextStatementTextId.Platform, [mPlatform]));
  end;
end;

function TAtlasIdeNextStatement.ReadAddress(const AThread: IOTAThread; out AAddress: UInt64): Boolean;
var
  mContext: TOTAThreadContextEx;
begin
  AAddress := 0;
  mContext := AThread.GetOTAThreadContextEx;
  if SameText(FDebug.Session.Launch.Target, cWin64) then
  begin
    AAddress := mContext.win64.Rip;
  end
  else
  begin
    AAddress := Win32Context(mContext)^.Eip;
  end;
  Result := AAddress <> 0;
end;

function TAtlasIdeNextStatement.WriteAddress(const AThread: IOTAThread; AAddress: UInt64): Boolean;
var
  mContext: TOTAThreadContextEx;
  mCheck: UInt64;
begin
  mContext := AThread.GetOTAThreadContextEx;
  if SameText(FDebug.Session.Launch.Target, cWin64) then
  begin
    mContext.win64.Rip := AAddress;
  end
  else
  begin
    Win32Context(mContext)^.Eip := Cardinal(AAddress);
  end;
  AThread.SetOTAThreadContextEx(mContext);
  // Nur wenn der Debugger den Wert übernommen hat.
  Result := ReadAddress(AThread, mCheck) and (mCheck = AAddress);
end;

class function TAtlasIdeNextStatement.Confirmed: Boolean;
var
  mSettings: TAtlasDebuggerValues;
begin
  if TAtlasDebuggerSettings.Current.DebugNextStatementNoticeShown then
  begin
    Exit(True);
  end;
  Result := MessageDlg(TAtlasNextStatementStrings.Text(TAtlasNextStatementTextId.NoticeConfirm), mtWarning,
    [mbYes, mbNo], 0) = mrYes;
  if Result then
  begin
    mSettings := TAtlasDebuggerSettings.Stored;
    mSettings.DebugNextStatementNoticeShown := True;
    TAtlasDebuggerSettings.Update(mSettings);
  end;
end;

/// <summary>Zeile (ab 0) zu einer Adresse über die IDE; Dateien gelten als gleich, wenn der Name gleich ist
/// (die IDE nennt sie je nach Debug-Information mit oder ohne Pfad).</summary>
function LineLookup(const AProcess: IOTAProcess; const AFileName: string): TAtlasLineAtAddress;
begin
  Result :=
    function(AAddress: UInt64; out AName: string; out ALine: Integer): Boolean
    var
      mLine: Integer;
    begin
      AName := '';
      mLine := 0;
      AProcess.SourceLocationFromAddress(TOTAAddress(AAddress), AName, mLine);
      if SameText(ExtractFileName(AName), ExtractFileName(AFileName)) then
      begin
        AName := AFileName;
      end;
      ALine := mLine - 1;
      Result := (AName <> '') and (mLine > 0);
    end;
end;

{ TAtlasIdeNextStatement }

function TAtlasIdeNextStatement.Prepare(const AFileName: string; ALine: Integer; out AThread: IOTAThread;
  out AText: string): Boolean;
var
  mFileName: string;
  mFrom: Integer;
begin
  AThread := nil;
  AText := '';
  if not Current(mFileName, mFrom) then
  begin
    FMessage.Say(TAtlasNextStatementStrings.Text(TAtlasNextStatementTextId.NotStopped));
    Exit(False);
  end;
  if not Preview(AFileName, ALine, AText) then
  begin
    FMessage.Say(TAtlasNextStatementStrings.Text(TAtlasNextStatementTextId.TipTitle) + ': ' + AText);
    Exit(False);
  end;
  AThread := TAtlasIdeBreakpoints.StoppedProcess.CurrentThread;
  Result := (AThread <> nil) and Supported and Confirmed;
end;

function TAtlasIdeNextStatement.Locate(const AThread: IOTAThread; const AFileName: string; ALine: Integer;
  out AAddress: UInt64): Boolean;
var
  mTarget: TAtlasNextStatementTarget;
  mCurrent: UInt64;
begin
  AAddress := 0;
  mTarget := Default(TAtlasNextStatementTarget);
  mTarget.FileName := AFileName;
  mTarget.Line := ALine;
  Result := ReadAddress(AThread, mCurrent) and FCheck.RoutineAt(ALine, mTarget.FirstLine, mTarget.LastLine) and
    FDebug.BreakpointLogic.NextStatement.FindAddress(mCurrent, mTarget, LineLookup(TAtlasIdeBreakpoints.StoppedProcess,
      AFileName),
    AAddress);
  if not Result then
  begin
    FMessage.Say(TAtlasNextStatementStrings.Fmt(TAtlasNextStatementTextId.NoAddress, [ALine + 1]));
  end;
end;

function TAtlasIdeNextStatement.MoveTo(const AFileName: string; ALine: Integer): Boolean;
var
  mThread: IOTAThread;
  mText: string;
  mAddress: UInt64;
begin
  Result := Prepare(AFileName, ALine, mThread, mText) and Locate(mThread, AFileName, ALine, mAddress);
  if not Result then
  begin
    Exit;
  end;
  Result := WriteAddress(mThread, mAddress);
  if not Result then
  begin
    FMessage.Say(TAtlasNextStatementStrings.Text(TAtlasNextStatementTextId.Failed));
    Exit;
  end;
  FMovedFile := AFileName;
  FMovedLine := ALine;
  FMovedStop := FDebug.Session.StopCount;
  FMovedThread := mThread.GetOSThreadID;
  FMessage.Say(TAtlasNextStatementStrings.Fmt(TAtlasNextStatementTextId.Moved, [ALine + 1, mText]));
end;

function TAtlasIdeNextStatement.TargetLine(out AFileName: string; out ALine: Integer): Boolean;
var
  mView: IOTAEditView;
begin
  AFileName := '';
  ALine := -1;
  mView := TAtlasEditorBuffer.ActiveView;
  Result := (mView <> nil) and (mView.Buffer <> nil);
  if not Result then
  begin
    FMessage.Say(TAtlasNextStatementStrings.Text(TAtlasNextStatementTextId.NoEditor));
    Exit;
  end;
  AFileName := mView.Buffer.FileName;
  if not FDebug.Host.TakeGutterLine(AFileName, ALine) then
  begin
    ALine := mView.CursorPos.Line - 1;
  end;
end;

procedure TAtlasIdeNextStatement.SetHere;
var
  mFileName: string;
  mLine: Integer;
begin
  if TargetLine(mFileName, mLine) then
  begin
    MoveTo(mFileName, mLine);
  end;
end;

end.
