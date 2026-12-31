/// <summary>Fenster „Atlas-Vergleich“ in der IDE (#2055): anmelden, zeigen, Einstellungen und Thema.</summary>
/// <remarks>
/// - CompareActive und Compare zeigen das andockbare Fenster und beginnen einen Vergleich; ShowWindow zeigt den
///   letzten. Den Ablauf darin führt Hosting.Session; hier hängt er nur am Fenster der IDE.
/// - Hat der Desktop der IDE das Fenster wiederhergestellt, wird es gefüllt, sobald der Aufbau durch ist.
/// - Wartet der Ablauf darauf, dass das Fenster wieder zu sehen ist, fragt ein Timer nach; sonst steht er.
/// - vcs.structuredDiff aus hält den laufenden Vergleich an und versteckt das Fenster, und es gibt keinen Befehl.
/// Dienste und Umgebung kommen aus der Shell (Install). Nach Uninstall erreicht nichts mehr das Fenster. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.UnitCompare.Hosting.Flow;

interface

uses
  Vcl.ExtCtrls,
  Atlas.ToolsApi.Windows.FrameDock,
  Atlas.IDE.VersionControl.UnitCompare.Contract,
  Atlas.IDE.VersionControl.UnitCompare.Hosting.Session;

type
  /// <summary>Fenster „Atlas-Vergleich“ von außen.</summary>
  TAtlasIdeUnitCompare = class
  private class var
    FSession: IAtlasUnitCompareSession;
    FDock: TAtlasFrameDock;
    /// <summary>Läuft, solange der Ablauf auf das Fenster wartet.</summary>
    FWaiting: TTimer;
    /// <summary>Weiter, wenn das Fenster wieder zu sehen ist.</summary>
    class procedure WaitingTick(Sender: TObject);
    /// <summary>Zeigt das Fenster; False, wenn die Funktion aus ist oder die IDE keins liefert.</summary>
    class function Reveal: Boolean; static;
  public
    /// <summary>Startet den Ablauf mit den Diensten AServices (ohne Frame, den setzt Install) und meldet das Fenster
    /// bei der IDE an.</summary>
    class procedure Install(const AServices: TAtlasUnitCompareServices); static;
    /// <summary>Hält den Ablauf an und gibt das Fenster frei; Ergebnisse, die noch unterwegs sind, verfallen.</summary>
    class procedure Uninstall; static;
    /// <summary>Fenster mit dem letzten Vergleich zeigen; ohne einen mit der Unit im Editor.</summary>
    class procedure ShowWindow; static;
    /// <summary>Unit im Editor mit dem letzten Commit vergleichen.</summary>
    class procedure CompareActive; static;
    /// <summary>Stände zu AQuery vergleichen, z. B. zwei Texte aus dem Verlauf der IDE.</summary>
    class procedure Compare(const AQuery: TAtlasCompareQuery); static;
    /// <summary>Übernimmt geänderte Einstellungen; ist die Funktion aus, endet der laufende Vergleich, und das Fenster
    /// wird versteckt.</summary>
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
  Atlas.ToolsApi.Windows.DockFlow,
  Atlas.IDE.VersionControl.UnitCompare.Hosting.Frame,
  Atlas.IDE.VersionControl.UnitCompare.Hosting.Settings,
  Atlas.IDE.VersionControl.UnitCompare.Hosting.Texts;

const
  /// <summary>Kennung des Fensters im Desktop der IDE.</summary>
  cIdentifier = 'AtlasUnitCompare';
  /// <summary>So oft fragt der Timer nach dem Fenster (ms).</summary>
  cWaitingMs = 500;

/// <summary>Füllt ein Fenster, das die IDE mit ihrem Desktop wieder gezeigt hat.</summary>
procedure FillRestored;
begin
  if TAtlasIdeUnitCompare.Enabled and (TAtlasIdeUnitCompare.FSession <> nil) and
    TAtlasIdeUnitCompare.FDock.Visible then
  begin
    TAtlasIdeUnitCompare.FSession.EnsureData;
  end;
end;

/// <summary>Frame des Fensters; nil ohne.</summary>
function CurrentFrame: TAtlasUnitCompareFrame;
begin
  Result := nil;
  // Beim Anmelden kann die IDE den Frame schon liefern, bevor FDock steht.
  if TAtlasIdeUnitCompare.FDock <> nil then
  begin
    Result := TAtlasUnitCompareFrame(TAtlasIdeUnitCompare.FDock.Frame);
  end;
end;

{ TAtlasIdeUnitCompare }

class procedure TAtlasIdeUnitCompare.Install(const AServices: TAtlasUnitCompareServices);
var
  mServices: TAtlasUnitCompareServices;
begin
  Uninstall;
  mServices := AServices;
  mServices.Frame :=
    function: TAtlasUnitCompareFrame
    begin
      Result := CurrentFrame;
    end;
  mServices.Visible :=
    function: Boolean
    begin
      Result := (FDock <> nil) and FDock.Visible;
    end;
  mServices.Waiting :=
    procedure(AWaiting: Boolean)
    begin
      FWaiting.Enabled := AWaiting;
    end;
  FWaiting := TTimer.Create(nil);
  FWaiting.Enabled := False;
  FWaiting.Interval := cWaitingMs;
  FWaiting.OnTimer := WaitingTick;
  FSession := TAtlasUnitCompareSession.Create(mServices, TAtlasUnitCompareSettings.Current.VcsStructuredDiffHideMoved);
  FDock := TAtlasFrameDock.Create(cIdentifier,
    function: string
    begin
      Result := TAtlasUnitCompareTexts.Text(TAtlasUnitCompareTextId.Caption);
    end, TAtlasUnitCompareFrame,
    procedure(AFrame: TCustomFrame)
    begin
      FSession.Wire(AFrame);
      // Vom Desktop wiederhergestellt: lesen, sobald der Aufbau durch ist (dann ist meist auch die Unit offen).
      TAtlasMainThread.ForceQueue(TAtlasFeature.UnitCompare, FillRestored);
    end);
end;

class procedure TAtlasIdeUnitCompare.Uninstall;
begin
  // Zuerst der Timer: Er ruft den Ablauf.
  FreeAndNil(FWaiting);
  TAtlasDockFlow.Release(FSession, FDock);
  FSession := nil;
end;

class procedure TAtlasIdeUnitCompare.WaitingTick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.UnitCompare,
    procedure
    begin
      FSession.ResumeWhenVisible;
    end);
end;

class function TAtlasIdeUnitCompare.Reveal: Boolean;
begin
  Result := Enabled and (FDock <> nil) and (FDock.Show <> nil);
  if Result then
  begin
    CurrentFrame.FocusContent;
  end;
end;

class procedure TAtlasIdeUnitCompare.ShowWindow;
begin
  if Reveal then
  begin
    FSession.EnsureData;
  end;
end;

class procedure TAtlasIdeUnitCompare.CompareActive;
begin
  if Reveal then
  begin
    FSession.CompareActive;
  end;
end;

class procedure TAtlasIdeUnitCompare.Compare(const AQuery: TAtlasCompareQuery);
begin
  if Reveal then
  begin
    FSession.Compare(AQuery);
  end;
end;

class procedure TAtlasIdeUnitCompare.ApplySettings;
begin
  if FSession <> nil then
  begin
    FSession.SetHideMoved(TAtlasUnitCompareSettings.Current.VcsStructuredDiffHideMoved);
  end;
  if not Enabled and (FDock <> nil) then
  begin
    if FSession <> nil then
    begin
      FSession.Cancel;
    end;
    FDock.Hide;
  end;
end;

class procedure TAtlasIdeUnitCompare.ThemeChanged;
begin
  TAtlasFrameDock.ThemeIfAny(FDock);
end;

class function TAtlasIdeUnitCompare.Enabled: Boolean;
begin
  Result := TAtlasUnitCompareSettings.Current.VcsStructuredDiff and not TAtlasGuard.Disabled(TAtlasFeature.UnitCompare);
end;

end.
