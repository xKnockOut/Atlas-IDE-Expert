/// <summary>Andockbares Fenster „Atlas: Logpunkt-Verlauf“ mit TAtlasDebugLogpointValuesFrame als Inhalt.</summary>
/// <remarks>
/// Andockbares Fenster „Atlas: Logpunkt-Verlauf“ (#2552) wie „Atlas: Speicher“
/// (#858): verankerbar über TAtlasFrameDock, Inhalt
/// TAtlasDebugLogpointValuesFrame, IDE-Thema (hell und dunkel), Atlas-Symbol im
/// Fenstertitel. OnFrame meldet einen neuen Frame, damit
/// TAtlasIdeLogpointValues ihn verdrahtet und füllt.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.LogpointValuesWindow;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.Debugger.Debug.Hosting.LogpointValuesFrame;

type
  TAtlasIdeLogpointValuesWindow = class
  public class var
    /// <summary>Ein neuer Frame ist entstanden; setzt TAtlasIdeLogpointValues.</summary>
    OnFrame: TProc<TAtlasDebugLogpointValuesFrame>;
  public
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    class function Show: TAtlasDebugLogpointValuesFrame; static;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    class function ExistingFrame: TAtlasDebugLogpointValuesFrame; static;
    /// <summary>Ist das Fenster zu sehen?</summary>
    class function Visible: Boolean; static;
    /// <summary>Verbirgt das Fenster, falls es existiert.</summary>
    class procedure Hide; static;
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
  Atlas.IDE.Debugger.Debug.Hosting.LogpointsTexts,
  Atlas.ToolsApi.Windows.FrameDock;

var
  // Verwaltet Form, Frame und Anmeldung bei der IDE (#879).
  Dock: TAtlasFrameDock;

procedure FrameCreated(AFrame: TCustomFrame);
begin
  if Assigned(TAtlasIdeLogpointValuesWindow.OnFrame) then
  begin
    TAtlasIdeLogpointValuesWindow.OnFrame(TAtlasDebugLogpointValuesFrame(AFrame));
  end;
end;

function Caption: string;
begin
  Result := TAtlasLogpointsStrings.Text(TAtlasLogpointsTextId.ValuesCaption);
end;

{ TAtlasIdeLogpointValuesWindow }

class procedure TAtlasIdeLogpointValuesWindow.Prepare;
begin
  if Dock = nil then
  begin
    Dock := TAtlasFrameDock.Create('AtlasLogpointValues', Caption, TAtlasDebugLogpointValuesFrame, FrameCreated);
  end;
end;

class function TAtlasIdeLogpointValuesWindow.Show: TAtlasDebugLogpointValuesFrame;
begin
  Prepare;
  Dock.Show;
  Result := ExistingFrame;
end;

class function TAtlasIdeLogpointValuesWindow.ExistingFrame: TAtlasDebugLogpointValuesFrame;
begin
  Result := nil;
  if Dock <> nil then
  begin
    Result := TAtlasDebugLogpointValuesFrame(Dock.Frame);
  end;
end;

class function TAtlasIdeLogpointValuesWindow.Visible: Boolean;
begin
  Result := (Dock <> nil) and Dock.Visible;
end;

class procedure TAtlasIdeLogpointValuesWindow.Hide;
begin
  if Dock <> nil then
  begin
    Dock.Hide;
  end;
end;

class procedure TAtlasIdeLogpointValuesWindow.ApplyTheme;
begin
  if Dock <> nil then
  begin
    Dock.ApplyTheme;
  end;
end;

class procedure TAtlasIdeLogpointValuesWindow.Release;
begin
  OnFrame := nil;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(Dock);
end;

end.
