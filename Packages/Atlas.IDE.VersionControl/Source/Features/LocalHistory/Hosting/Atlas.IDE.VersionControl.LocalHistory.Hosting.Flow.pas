/// <summary>Fenster „Atlas-Lokaler Verlauf“ in der IDE (#4005): anmelden, zeigen und Thema.</summary>
/// <remarks>
/// ShowWindow zeigt das andockbare Fenster und liest den Verlauf neu. Den Ablauf darin führt Hosting.Session; hier
/// hängt er nur am Fenster der IDE. Hat der Desktop der IDE das Fenster wiederhergestellt, liest es, sobald es zu sehen
/// ist. Ein abgeschalteter Verlauf (vcs.localHistory) versteckt das Fenster nicht, es nennt dann den Grund. Die Dienste
/// kommen aus der Shell (Install). Nach Uninstall erreicht nichts mehr das Fenster. Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.LocalHistory.Hosting.Flow;

interface

uses
  Atlas.ToolsApi.Windows.FrameDock,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.Services,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.Session;

type
  /// <summary>Fenster „Atlas-Lokaler Verlauf“ von außen.</summary>
  TAtlasIdeLocalHistory = class
  private class var
    FSession: IAtlasLocalHistorySession;
    FDock: TAtlasFrameDock;
  public
    /// <summary>Startet den Ablauf mit den Diensten AServices und meldet das Fenster bei der IDE an.</summary>
    class procedure Install(const AServices: TAtlasLocalHistoryWindowServices); static;
    /// <summary>Hält den Ablauf an und gibt das Fenster frei; Ergebnisse, die noch unterwegs sind, verfallen.</summary>
    class procedure Uninstall; static;
    /// <summary>Zeigt das Fenster mit dem jetzigen Verlauf und stellt den Fokus ins Suchfeld.</summary>
    class procedure ShowWindow; static;
    /// <summary>Wendet das IDE-Thema auf das Fenster an.</summary>
    class procedure ThemeChanged; static;
    /// <summary>Gibt es das Fenster gerade?</summary>
    class function Enabled: Boolean; static;
  end;

implementation

uses
  Vcl.Forms,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.ToolsApi.Windows.DockFlow,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.Frame,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.Texts;

const
  /// <summary>Kennung des Fensters im Desktop der IDE.</summary>
  cIdentifier = 'AtlasLocalHistory';

/// <summary>Frame des Fensters; nil ohne.</summary>
function CurrentFrame: TAtlasLocalHistoryFrame;
begin
  Result := nil;
  // Beim Anmelden kann die IDE den Frame schon liefern, bevor FDock steht.
  if TAtlasIdeLocalHistory.FDock <> nil then
  begin
    Result := TAtlasLocalHistoryFrame(TAtlasIdeLocalHistory.FDock.Frame);
  end;
end;

{ TAtlasIdeLocalHistory }

class procedure TAtlasIdeLocalHistory.Install(const AServices: TAtlasLocalHistoryWindowServices);
begin
  Uninstall;
  FSession := TAtlasLocalHistorySession.Create(AServices,
    function: TAtlasLocalHistoryFrame
    begin
      Result := CurrentFrame;
    end);
  FDock := TAtlasFrameDock.Create(cIdentifier,
    function: string
    begin
      Result := TAtlasLocalHistoryTexts.Text(TAtlasLocalHistoryTextId.Caption);
    end, TAtlasLocalHistoryFrame,
    procedure(AFrame: TCustomFrame)
    begin
      FSession.Wire(AFrame);
    end);
end;

class procedure TAtlasIdeLocalHistory.Uninstall;
begin
  TAtlasDockFlow.Release(FSession, FDock);
  FSession := nil;
end;

class procedure TAtlasIdeLocalHistory.ShowWindow;
begin
  if Enabled and (FDock.Show <> nil) then
  begin
    CurrentFrame.FocusContent;
    FSession.EnsureData;
  end;
end;

class procedure TAtlasIdeLocalHistory.ThemeChanged;
begin
  TAtlasFrameDock.ThemeIfAny(FDock);
end;

class function TAtlasIdeLocalHistory.Enabled: Boolean;
begin
  Result := (FDock <> nil) and not TAtlasGuard.Disabled(TAtlasFeature.LocalHistory);
end;

end.
