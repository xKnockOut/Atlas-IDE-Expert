/// <summary>Objektzählung im Fenster „Atlas: Speicher“ (#858, experimentell): zählt im angehaltenen Programm lebende
/// Objekte je Klasse.</summary>
/// <remarks>
/// Objektzählung im Fenster „Atlas: Speicher“ (#858, experimentell, debug.memoryTimeline.objectCount):
/// „Objekte zählen“ liest im angehaltenen Programm den Speicher (IAtlasDebugObjectCountLogic.OpenMemory) und
/// zählt lebende Objekte je Klasse. Jede Zählung wird mit der vorigen derselben Sitzung verglichen; eine neue
/// Sitzung beginnt ohne Basis. Gezählt wird im Hauptthread, während das Programm steht; das dauert je nach
/// Speicher Bruchteile einer Sekunde bis wenige Sekunden (Sanduhr). Kein Zeitgeber, kein Thread: Nach Release
/// erreicht nichts mehr das Modul. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.ObjectCount;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.ObjectCount,
  Atlas.IDE.Debugger.Debug.Hosting.ObjectCountPanel,
  Atlas.IDE.Debugger.Debug.Hosting.Context,
  Atlas.IDE.Debugger.Debug.Hosting.MemoryWindow;

type
  TAtlasIdeDebugObjectCount = class
  private
    FDebug: TAtlasDebugContext;
    FMemoryWindow: TAtlasIdeDebugMemoryWindow;
  private type
    TCounts = record
      Base: TAtlasObjectCount;
      Current: TAtlasObjectCount;
      HasBase: Boolean;
      HasCurrent: Boolean;
    end;
  private
    FCounts: TCounts;
    /// <summary>Bereich „Objekte zählen“ des offenen Speicherfensters; nil, wenn keines offen ist.</summary>
    function Panel: TAtlasDebugObjectCountPanel;
    /// <summary>Zählt die Objekte, wenn die Einstellung an und das Programm angehalten ist; sonst Hinweis im
    /// Bereich.</summary>
    procedure Count;
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext; AMemoryWindow: TAtlasIdeDebugMemoryWindow);
    /// <summary>Bereich im Frame verdrahten und nach der Einstellung zeigen oder verbergen.</summary>
    procedure Wire(APanel: TAtlasDebugObjectCountPanel);
    /// <summary>Neue Debug-Sitzung: Zählungen verwerfen.</summary>
    procedure Reset;
    /// <summary>Knopf „Objekte zählen“.</summary>
    procedure CountNow;
    /// <summary>Beim Abmelden: Ereignis lösen und Zählungen verwerfen.</summary>
    procedure Release(APanel: TAtlasDebugObjectCountPanel);
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Contract,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  System.SysUtils,
  System.UITypes,
  Vcl.Forms,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.MemoryFrame,
  Atlas.IDE.Debugger.Debug.Hosting.MemoryTexts;

{ TAtlasIdeDebugObjectCount }

constructor TAtlasIdeDebugObjectCount.Create(ADebug: TAtlasDebugContext; AMemoryWindow: TAtlasIdeDebugMemoryWindow);
begin
  inherited Create;
  FDebug := ADebug;
  FMemoryWindow := AMemoryWindow;
end;

function TAtlasIdeDebugObjectCount.Panel: TAtlasDebugObjectCountPanel;
var
  mFrame: TAtlasDebugMemoryFrame;
begin
  Result := nil;
  mFrame := FMemoryWindow.ExistingFrame;
  if mFrame <> nil then
  begin
    Result := mFrame.ObjectCount;
  end;
end;

procedure TAtlasIdeDebugObjectCount.Count;
var
  mPanel: TAtlasDebugObjectCountPanel;
  mMemory: IAtlasProcessMemory;
  mError: string;
  mPid: Cardinal;
  mCursor: TCursor;
begin
  mPanel := Panel;
  if (mPanel = nil) or not TAtlasDebuggerSettings.Current.DebugMemoryTimelineObjectCount then
  begin
    Exit;
  end;
  if TAtlasIdeDebugSession.StoppedThread = nil then
  begin
    mPanel.ShowStatus(TAtlasMemoryStrings.Text(TAtlasMemoryTextId.ObjectCountNotStopped));
    Exit;
  end;
  mPid := TAtlasIdeDebugSession.Process.ProcessId;
  if not FDebug.ValueLogic.ObjectCount.OpenMemory(mPid, mMemory, mError) then
  begin
    mPanel.ShowStatus(TAtlasMemoryStrings.Fmt(TAtlasMemoryTextId.ObjectCountNoAccess, [mPid, mError]));
    Exit;
  end;
  FCounts.HasBase := FCounts.HasCurrent;
  if FCounts.HasBase then
  begin
    FCounts.Base := FCounts.Current;
  end;
  mCursor := Screen.Cursor;
  Screen.Cursor := crHourGlass;
  try
    FCounts.Current := FDebug.ValueLogic.ObjectCount.Count(mMemory);
    FCounts.HasCurrent := True;
  finally
    Screen.Cursor := mCursor;
  end;
  mPanel.SetCounts(FCounts.Base, FCounts.Current, FCounts.HasBase);
end;

procedure TAtlasIdeDebugObjectCount.Wire(APanel: TAtlasDebugObjectCountPanel);
begin
  if APanel = nil then
  begin
    Exit;
  end;
  APanel.OnCount := CountNow;
  if FCounts.HasCurrent then
  begin
    APanel.SetCounts(FCounts.Base, FCounts.Current, FCounts.HasBase);
  end;
end;

procedure TAtlasIdeDebugObjectCount.Reset;
var
  mPanel: TAtlasDebugObjectCountPanel;
begin
  FCounts := Default(TCounts);
  mPanel := Panel;
  if mPanel <> nil then
  begin
    mPanel.ClearCounts;
  end;
end;

procedure TAtlasIdeDebugObjectCount.CountNow;
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, Count);
end;

procedure TAtlasIdeDebugObjectCount.Release(APanel: TAtlasDebugObjectCountPanel);
begin
  if APanel <> nil then
  begin
    APanel.OnCount := nil;
  end;
  FCounts := Default(TCounts);
end;

end.
