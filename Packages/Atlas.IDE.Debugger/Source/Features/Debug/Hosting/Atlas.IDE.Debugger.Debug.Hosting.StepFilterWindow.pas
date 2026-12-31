/// <summary>Andockbares Fenster „Schrittfilter“ (#850) mit TAtlasDebugStepFilterFrame als Inhalt.</summary>
/// <remarks>
/// Andockbares Fenster „Schrittfilter“ (#850): verankerbar wie die Lesezeichen
/// (#622) über TAtlasFrameDock, Inhalt TAtlasDebugStepFilterFrame,
/// IDE-Thema (hell und dunkel), Atlas-Symbol (#751) im Fenstertitel. OnFrame
/// meldet einen neuen Frame, damit TAtlasIdeDebugStepFilter ihn verdrahtet und
/// füllt.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.StepFilterWindow;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.Debugger.Debug.Hosting.StepFilterFrame,
  Atlas.Plugin.ActivityBar.Contract;

type
  TAtlasIdeDebugStepFilterWindow = class
  public class var
    /// <summary>Ein neuer Frame ist entstanden; setzt TAtlasIdeDebugStepFilter.</summary>
    OnFrame: TProc<TAtlasDebugStepFilterFrame>;
  public
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    class function Show: TAtlasDebugStepFilterFrame; static;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    class function ExistingFrame: TAtlasDebugStepFilterFrame; static;
    /// <summary>Fenster sichtbar?</summary>
    class function Visible: Boolean; static;
    /// <summary>Verbirgt das Fenster, falls vorhanden.</summary>
    class procedure Hide; static;
    /// <summary>Fenster auf der Seite ASide einer Aktivitätsleiste andocken (#3055); nichts ohne Fenster.</summary>
    class procedure DockTo(ASide: TAtlasActivitySide); static;
    /// <summary>Übernimmt das IDE-Thema in Inhalt und Symbol.</summary>
    class procedure ApplyTheme; static;
    /// <summary>Früh (Register): bei der IDE anmelden, damit der Desktop das Fenster speichert und wiederherstellt
    /// (#879).</summary>
    class procedure Prepare; static;
    /// <summary>Gibt das Fenster frei.</summary>
    class procedure Release; static;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.SteppingTexts,
  Atlas.ToolsApi.Windows.FrameDock;

var
  // Verwaltet Form, Frame und Anmeldung bei der IDE (#879).
  Dock: TAtlasFrameDock;

procedure FrameCreated(AFrame: TCustomFrame);
begin
  if Assigned(TAtlasIdeDebugStepFilterWindow.OnFrame) then
  begin
    TAtlasIdeDebugStepFilterWindow.OnFrame(TAtlasDebugStepFilterFrame(AFrame));
  end;
end;

function Caption: string;
begin
  Result := TAtlasSteppingStrings.Text(TAtlasSteppingTextId.StepFilterCaption);
end;

{ TAtlasIdeDebugStepFilterWindow }

class procedure TAtlasIdeDebugStepFilterWindow.Prepare;
begin
  if Dock = nil then
  begin
    Dock := TAtlasFrameDock.Create('AtlasStepFilter', Caption, TAtlasDebugStepFilterFrame, FrameCreated);
  end;
end;

class function TAtlasIdeDebugStepFilterWindow.Show: TAtlasDebugStepFilterFrame;
begin
  Prepare;
  Dock.Show;
  Result := ExistingFrame;
end;

class function TAtlasIdeDebugStepFilterWindow.ExistingFrame: TAtlasDebugStepFilterFrame;
begin
  Result := nil;
  if Dock <> nil then
  begin
    Result := TAtlasDebugStepFilterFrame(Dock.Frame);
  end;
end;

class function TAtlasIdeDebugStepFilterWindow.Visible: Boolean;
begin
  Result := (Dock <> nil) and Dock.Visible;
end;

class procedure TAtlasIdeDebugStepFilterWindow.Hide;
begin
  if Dock <> nil then
  begin
    Dock.Hide;
  end;
end;

class procedure TAtlasIdeDebugStepFilterWindow.DockTo(ASide: TAtlasActivitySide);
begin
  if Dock <> nil then
  begin
    Dock.DockTo(ASide);
  end;
end;

class procedure TAtlasIdeDebugStepFilterWindow.ApplyTheme;
begin
  if Dock <> nil then
  begin
    Dock.ApplyTheme;
  end;
end;

class procedure TAtlasIdeDebugStepFilterWindow.Release;
begin
  OnFrame := nil;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(Dock);
end;

end.
