/// <summary>Objektzählung im Fenster „Atlas: Speicher“ (#858, experimentell): zählt im angehaltenen Programm lebende
/// Objekte je Klasse.</summary>
/// <remarks>
/// Objektzählung im Fenster „Atlas: Speicher“ (#858, experimentell, debug.memoryTimeline.objectCount):
/// „Objekte zählen“ liest im angehaltenen Programm den Speicher (IAtlasProcessMemory über OpenMemory, in der IDE
/// Atlas.IDE.Debugger.Debug.Hosting.ProcessMemoryAdapter; setzt die Komposition) und zählt lebende Objekte
/// je Klasse (TAtlasObjectCounter). Jede Zählung wird mit der vorigen derselben Sitzung verglichen; eine neue
/// Sitzung beginnt ohne Basis. Gezählt wird im Hauptthread, während das Programm steht; das dauert je nach
/// Speicher Bruchteile einer Sekunde bis wenige Sekunden (Sanduhr). Kein Zeitgeber, kein Thread: Nach Release
/// erreicht nichts mehr das Modul. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.ObjectCount;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract,
  Atlas.IDE.Debugger.Debug.Contract.ObjectCount,
  Atlas.IDE.Debugger.Debug.Hosting.ObjectCountPanel;

type
  /// <summary>Prozess APid zum Lesen öffnen; False mit AError, wenn es nicht geht.</summary>
  TAtlasProcessMemoryOpen = reference to function(APid: Cardinal; out AMemory: IAtlasProcessMemory;
    out AError: string): Boolean;

  TAtlasIdeDebugObjectCount = class
  private type
    TCounts = record
      Base: TAtlasObjectCount;
      Current: TAtlasObjectCount;
      HasBase: Boolean;
      HasCurrent: Boolean;
    end;
  private class var
    FCounts: TCounts;
    FOpenMemory: TAtlasProcessMemoryOpen;
    /// <summary>Bereich „Objekte zählen“ des offenen Speicherfensters; nil, wenn keines offen ist.</summary>
    class function Panel: TAtlasDebugObjectCountPanel; static;
    /// <summary>Zählt die Objekte, wenn die Einstellung an und das Programm angehalten ist; sonst Hinweis im
    /// Bereich.</summary>
    class procedure Count; static;
  public
    /// <summary>Zugang zum Speicher des Programms; setzt die Komposition des Moduls, nil beim Abmelden.</summary>
    class property OpenMemory: TAtlasProcessMemoryOpen read FOpenMemory write FOpenMemory;
    /// <summary>Bereich im Frame verdrahten und nach der Einstellung zeigen oder verbergen.</summary>
    class procedure Wire(APanel: TAtlasDebugObjectCountPanel); static;
    /// <summary>Neue Debug-Sitzung: Zählungen verwerfen.</summary>
    class procedure Reset; static;
    /// <summary>Knopf „Objekte zählen“.</summary>
    class procedure CountNow; static;
    /// <summary>Beim Abmelden: Ereignis lösen und Zählungen verwerfen.</summary>
    class procedure Release(APanel: TAtlasDebugObjectCountPanel); static;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic,
  System.SysUtils,
  System.UITypes,
  Vcl.Forms,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.MemoryWindow,
  Atlas.IDE.Debugger.Debug.Hosting.MemoryFrame,
  Atlas.IDE.Debugger.Debug.Hosting.MemoryTexts;

{ TAtlasIdeDebugObjectCount }

class function TAtlasIdeDebugObjectCount.Panel: TAtlasDebugObjectCountPanel;
var
  mFrame: TAtlasDebugMemoryFrame;
begin
  Result := nil;
  mFrame := TAtlasIdeDebugMemoryWindow.ExistingFrame;
  if mFrame <> nil then
  begin
    Result := mFrame.ObjectCount;
  end;
end;

class procedure TAtlasIdeDebugObjectCount.Count;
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
  if not Assigned(FOpenMemory) or not FOpenMemory(mPid, mMemory, mError) then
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
    FCounts.Current := TAtlasDebugObjectCountSlot.Get.Count(mMemory);
    FCounts.HasCurrent := True;
  finally
    Screen.Cursor := mCursor;
  end;
  mPanel.SetCounts(FCounts.Base, FCounts.Current, FCounts.HasBase);
end;

class procedure TAtlasIdeDebugObjectCount.Wire(APanel: TAtlasDebugObjectCountPanel);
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

class procedure TAtlasIdeDebugObjectCount.Reset;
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

class procedure TAtlasIdeDebugObjectCount.CountNow;
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, Count);
end;

class procedure TAtlasIdeDebugObjectCount.Release(APanel: TAtlasDebugObjectCountPanel);
begin
  if APanel <> nil then
  begin
    APanel.OnCount := nil;
  end;
  FCounts := Default(TCounts);
end;

end.
