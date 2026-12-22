/// <summary>Fenster „Atlas-Commits aufteilen“ in der IDE (#2589): anmelden, zeigen, Einstellungen und Thema.</summary>
/// <remarks>
/// - ShowWindow zeigt das andockbare Fenster. Den Ablauf darin (Vorschlag, Umsortieren, Anlegen, Rückgängig) führt
///   Hosting.Session; hier hängt er nur am Fenster der IDE.
/// - Hat der Desktop der IDE das Fenster wiederhergestellt, wird es gefüllt, sobald der Aufbau durch ist.
/// - vcs.commitSplit aus versteckt das Fenster, und es gibt keinen Befehl.
/// Dienste und Umgebung kommen aus der Shell (Install). Nach Uninstall erreicht nichts mehr das Fenster. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.CommitSplit.Hosting.Flow;

interface

uses
  Atlas.ToolsApi.Windows.FrameDock,
  Atlas.IDE.VersionControl.CommitSplit.Hosting.Session;

type
  /// <summary>Fenster „Atlas-Commits aufteilen“ von außen.</summary>
  TAtlasIdeCommitSplit = class
  private class var
    FSession: IAtlasCommitSplitSession;
    FDock: TAtlasFrameDock;
  public
    /// <summary>Startet den Ablauf mit den Diensten AServices (ohne Frame, den setzt Install) und meldet das Fenster
    /// bei der IDE an.</summary>
    class procedure Install(const AServices: TAtlasCommitSplitServices); static;
    /// <summary>Hält den Ablauf an und gibt das Fenster frei; Ergebnisse, die noch unterwegs sind, verfallen.</summary>
    class procedure Uninstall; static;
    /// <summary>Fenster zeigen und den Vorschlag holen; nichts, solange vcs.commitSplit aus ist.</summary>
    class procedure ShowWindow; static;
    /// <summary>Übernimmt geänderte Einstellungen; ist die Funktion aus, wird das Fenster versteckt.</summary>
    class procedure ApplySettings; static;
    /// <summary>Wendet das IDE-Thema auf das Fenster an.</summary>
    class procedure ThemeChanged; static;
    /// <summary>True, wenn die Funktion in den Einstellungen an ist.</summary>
    class function Enabled: Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Forms,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.VersionControl.CommitSplit.Hosting.Frame,
  Atlas.IDE.VersionControl.CommitSplit.Hosting.Texts;

const
  /// <summary>Kennung des Fensters im Desktop der IDE.</summary>
  cIdentifier = 'AtlasCommitSplit';

/// <summary>Füllt ein Fenster, das die IDE mit ihrem Desktop wieder gezeigt hat.</summary>
procedure FillRestored;
begin
  if TAtlasIdeCommitSplit.Enabled and (TAtlasIdeCommitSplit.FSession <> nil) and
    TAtlasIdeCommitSplit.FDock.Visible then
  begin
    TAtlasIdeCommitSplit.FSession.EnsureData;
  end;
end;

/// <summary>Frame des Fensters; nil ohne.</summary>
function CurrentFrame: TAtlasCommitSplitFrame;
begin
  Result := nil;
  // Beim Anmelden kann die IDE den Frame schon liefern, bevor FDock steht.
  if TAtlasIdeCommitSplit.FDock <> nil then
  begin
    Result := TAtlasCommitSplitFrame(TAtlasIdeCommitSplit.FDock.Frame);
  end;
end;

{ TAtlasIdeCommitSplit }

class procedure TAtlasIdeCommitSplit.Install(const AServices: TAtlasCommitSplitServices);
var
  mServices: TAtlasCommitSplitServices;
begin
  Uninstall;
  mServices := AServices;
  mServices.Frame :=
    function: TAtlasCommitSplitFrame
    begin
      Result := CurrentFrame;
    end;
  FSession := TAtlasCommitSplitSession.Create(mServices);
  FDock := TAtlasFrameDock.Create(cIdentifier,
    function: string
    begin
      Result := TAtlasCommitSplitTexts.Text(TAtlasCommitSplitTextId.Caption);
    end, TAtlasCommitSplitFrame,
    procedure(AFrame: TCustomFrame)
    begin
      FSession.Wire(TAtlasCommitSplitFrame(AFrame));
      // Vom Desktop wiederhergestellt: lesen, sobald der Aufbau durch ist (dann ist meist auch das Projekt da).
      TAtlasMainThread.ForceQueue(TAtlasFeature.CommitSplit, FillRestored);
    end);
end;

class procedure TAtlasIdeCommitSplit.Uninstall;
begin
  if FSession <> nil then
  begin
    FSession.Close;
    FSession := nil;
  end;
  FreeAndNil(FDock);
end;

class procedure TAtlasIdeCommitSplit.ShowWindow;
begin
  if Enabled and (FDock <> nil) and (FDock.Show <> nil) then
  begin
    FSession.Refresh;
    CurrentFrame.FocusTree;
  end;
end;

class procedure TAtlasIdeCommitSplit.ApplySettings;
begin
  if not Enabled and (FDock <> nil) then
  begin
    FDock.Hide;
  end;
end;

class procedure TAtlasIdeCommitSplit.ThemeChanged;
begin
  if FDock <> nil then
  begin
    FDock.ApplyTheme;
  end;
end;

class function TAtlasIdeCommitSplit.Enabled: Boolean;
begin
  Result := TAtlasSettings.Current.VcsCommitSplit and not TAtlasGuard.Disabled(TAtlasFeature.CommitSplit);
end;

end.
