/// <summary>Ende und Thema eines andockbaren Fensters mit Ablauf (TAtlasFrameDock und IAtlasDockSession).</summary>
/// <remarks>Getrennt von Atlas.ToolsApi.Windows.DockSession, damit die Abläufe ohne Open Tools API testbar
/// bleiben. Nur im Hauptthread.</remarks>
unit Atlas.ToolsApi.Windows.DockFlow;

interface

uses
  Atlas.ToolsApi.Windows.Contract.DockSession,
  Atlas.ToolsApi.Windows.FrameDock;

type
  /// <summary>Gemeinsame Schritte der Fenster mit Ablauf.</summary>
  TAtlasDockFlow = class
  public
    /// <summary>Beendet den Ablauf ASession (nil ohne) und gibt danach sein Fenster ADock frei.</summary>
    class procedure Release(const ASession: IAtlasDockSession; var ADock: TAtlasFrameDock); static;
    /// <summary>Setzt das IDE-Thema im Fenster ADock neu; nichts bei nil.</summary>
    class procedure ApplyTheme(ADock: TAtlasFrameDock); static;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasDockFlow }

class procedure TAtlasDockFlow.Release(const ASession: IAtlasDockSession; var ADock: TAtlasFrameDock);
begin
  if ASession <> nil then
  begin
    ASession.Close;
  end;
  FreeAndNil(ADock);
end;

class procedure TAtlasDockFlow.ApplyTheme(ADock: TAtlasFrameDock);
begin
  if ADock <> nil then
  begin
    ADock.ApplyTheme;
  end;
end;

end.
