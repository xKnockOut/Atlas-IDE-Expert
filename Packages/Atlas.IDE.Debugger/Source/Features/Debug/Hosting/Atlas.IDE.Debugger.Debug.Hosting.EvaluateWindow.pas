/// <summary>Andockbares Fenster „Auswerten“ mit TAtlasDebugEvaluateFrame als Inhalt.</summary>
/// <remarks>
/// Andockbares Fenster „Auswerten“ (#784): verankerbar wie die Lesezeichen
/// (#622) über INTAServices.CreateDockableForm, Inhalt
/// TAtlasDebugEvaluateFrame, IDE-Thema (hell und dunkel), Atlas-Symbol (#751)
/// im Fenstertitel. OnFrame meldet einen neuen Frame, damit
/// TAtlasIdeDebugEvaluate ihn verdrahtet und füllt.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.EvaluateWindow;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.Debugger.Debug.Hosting.EvaluateFrame,
  Atlas.Plugin.ActivityBar.Contract;

type
  TAtlasIdeDebugEvaluateWindow = class
  public class var
    /// <summary>Ein neuer Frame ist entstanden; setzt TAtlasIdeDebugEvaluate.</summary>
    OnFrame: TProc<TAtlasDebugEvaluateFrame>;
  public
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    class function Show: TAtlasDebugEvaluateFrame; static;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    class function ExistingFrame: TAtlasDebugEvaluateFrame; static;
    /// <summary>Ist das Fenster zu sehen?</summary>
    class function Visible: Boolean; static;
    /// <summary>Verbirgt das Fenster, falls es existiert.</summary>
    class procedure Hide; static;
    /// <summary>Fenster auf der Seite ASide einer Aktivitätsleiste andocken (#3055); nichts ohne Fenster.</summary>
    class procedure DockTo(ASide: TAtlasActivitySide); static;
    /// <summary>Wendet das IDE-Thema auf Frame und Symbol an.</summary>
    class procedure ApplyTheme; static;
    /// <summary>Früh (Register): bei der IDE anmelden, damit der Desktop das Fenster speichert und wiederherstellt
    /// (#879).</summary>
    class procedure Prepare; static;
    /// <summary>Vergisst OnFrame und gibt das Fenster frei.</summary>
    class procedure Release; static;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.EvaluateTexts,
  Atlas.ToolsApi.Windows.FrameDock;

var
  // Verwaltet Form, Frame und Anmeldung bei der IDE (#879).
  Dock: TAtlasFrameDock;

procedure FrameCreated(AFrame: TCustomFrame);
begin
  if Assigned(TAtlasIdeDebugEvaluateWindow.OnFrame) then
  begin
    TAtlasIdeDebugEvaluateWindow.OnFrame(TAtlasDebugEvaluateFrame(AFrame));
  end;
end;

function Caption: string;
begin
  Result := TAtlasEvaluateStrings.Text(TAtlasEvaluateTextId.DebugEvaluateCaption);
end;

{ TAtlasIdeDebugEvaluateWindow }

class procedure TAtlasIdeDebugEvaluateWindow.Prepare;
begin
  if Dock = nil then
  begin
    Dock := TAtlasFrameDock.Create('AtlasEvaluate', Caption, TAtlasDebugEvaluateFrame, FrameCreated);
  end;
end;

class function TAtlasIdeDebugEvaluateWindow.Show: TAtlasDebugEvaluateFrame;
begin
  Prepare;
  Dock.Show;
  Result := ExistingFrame;
end;

class function TAtlasIdeDebugEvaluateWindow.ExistingFrame: TAtlasDebugEvaluateFrame;
begin
  Result := nil;
  if Dock <> nil then
  begin
    Result := TAtlasDebugEvaluateFrame(Dock.Frame);
  end;
end;

class function TAtlasIdeDebugEvaluateWindow.Visible: Boolean;
begin
  Result := (Dock <> nil) and Dock.Visible;
end;

class procedure TAtlasIdeDebugEvaluateWindow.Hide;
begin
  if Dock <> nil then
  begin
    Dock.Hide;
  end;
end;

class procedure TAtlasIdeDebugEvaluateWindow.DockTo(ASide: TAtlasActivitySide);
begin
  if Dock <> nil then
  begin
    Dock.DockTo(ASide);
  end;
end;

class procedure TAtlasIdeDebugEvaluateWindow.ApplyTheme;
begin
  if Dock <> nil then
  begin
    Dock.ApplyTheme;
  end;
end;

class procedure TAtlasIdeDebugEvaluateWindow.Release;
begin
  OnFrame := nil;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(Dock);
end;

end.
