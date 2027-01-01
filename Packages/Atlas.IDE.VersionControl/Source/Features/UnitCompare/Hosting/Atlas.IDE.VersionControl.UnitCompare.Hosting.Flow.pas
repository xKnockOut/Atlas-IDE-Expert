/// <summary>Fenster „Atlas-Vergleich“ in der IDE (#2055): anmelden, zeigen, Einstellungen und Thema.</summary>
/// <remarks>
/// - CompareActive und Compare zeigen das andockbare Fenster und beginnen einen Vergleich; ShowWindow zeigt den
///   letzten. Den Ablauf darin führt Hosting.Session; hier hängt er nur am Fenster der IDE.
/// - Hat der Desktop der IDE das Fenster wiederhergestellt, wird es gefüllt, sobald der Aufbau durch ist.
/// - Wartet der Ablauf darauf, dass das Fenster wieder zu sehen ist, fragt ein Timer nach; sonst steht er.
/// - vcs.structuredDiff aus hält den laufenden Vergleich an und versteckt das Fenster, und es gibt keinen Befehl.
/// Dienste und Umgebung kommen aus der Shell, der das Fenster gehört. Nach dem Freigeben erreicht nichts mehr das
/// Fenster. Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.UnitCompare.Hosting.Flow;

interface

uses
  Vcl.ExtCtrls,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.ToolsApi.Windows.FrameDock,
  Atlas.IDE.VersionControl.UnitCompare.Contract,
  Atlas.IDE.VersionControl.UnitCompare.Hosting.Frame,
  Atlas.IDE.VersionControl.UnitCompare.Hosting.Session;

type
  /// <summary>Fenster „Atlas-Vergleich“ von außen.</summary>
  TAtlasIdeUnitCompare = class
  private
    FSession: IAtlasUnitCompareSession;
    FDock: TAtlasFrameDock;
    /// <summary>Gilt, solange es das Fenster gibt; was später kommt, prüft es zuerst.</summary>
    FAlive: IAtlasRequestAlive;
    /// <summary>Läuft, solange der Ablauf auf das Fenster wartet.</summary>
    FWaiting: TTimer;
    /// <summary>Frame des Fensters; nil ohne.</summary>
    function CurrentFrame: TAtlasUnitCompareFrame;
    /// <summary>Weiter, wenn das Fenster wieder zu sehen ist.</summary>
    procedure WaitingTick(Sender: TObject);
    /// <summary>Zeigt das Fenster; False, wenn die Funktion aus ist oder die IDE keins liefert.</summary>
    function Reveal: Boolean;
  public
    /// <summary>Startet den Ablauf mit den Diensten AServices (ohne Frame, den setzt der Konstruktor) und meldet das
    /// Fenster bei der IDE an.</summary>
    constructor Create(const AServices: TAtlasUnitCompareServices);
    /// <summary>Hält den Ablauf an und gibt das Fenster frei; Ergebnisse, die noch unterwegs sind, verfallen.</summary>
    destructor Destroy; override;
    /// <summary>Fenster mit dem letzten Vergleich zeigen; ohne einen mit der Unit im Editor.</summary>
    procedure ShowWindow;
    /// <summary>Unit im Editor mit dem letzten Commit vergleichen.</summary>
    procedure CompareActive;
    /// <summary>Stände zu AQuery vergleichen, z. B. zwei Texte aus dem Verlauf der IDE.</summary>
    procedure Compare(const AQuery: TAtlasCompareQuery);
    /// <summary>Übernimmt geänderte Einstellungen; ist die Funktion aus, endet der laufende Vergleich, und das Fenster
    /// wird versteckt.</summary>
    procedure ApplySettings;
    /// <summary>Wendet das IDE-Thema auf das Fenster an.</summary>
    procedure ThemeChanged;
    /// <summary>True, wenn die Funktion in den Einstellungen an ist.</summary>
    class function Enabled: Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Forms,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.VersionControl.UnitCompare.Hosting.Settings,
  Atlas.IDE.VersionControl.UnitCompare.Hosting.Texts;

const
  /// <summary>Kennung des Fensters im Desktop der IDE.</summary>
  cIdentifier = 'AtlasUnitCompare';
  /// <summary>So oft fragt der Timer nach dem Fenster (ms).</summary>
  cWaitingMs = 500;

{ TAtlasIdeUnitCompare }

constructor TAtlasIdeUnitCompare.Create(const AServices: TAtlasUnitCompareServices);
var
  mServices: TAtlasUnitCompareServices;
  mAlive: IAtlasRequestAlive;
begin
  inherited Create;
  FAlive := TAtlasRequestAlive.Create;
  mAlive := FAlive;
  mServices := AServices;
  mServices.Frame :=
    function: TAtlasUnitCompareFrame
    begin
      Result := CurrentFrame;
    end;
  mServices.Visible :=
    function: Boolean
    begin
      // Beim Anmelden kann die IDE den Frame schon liefern, bevor FDock steht.
      Result := TAtlasFrameDock.IsShown(FDock);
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
      TAtlasMainThread.ForceQueue(TAtlasFeature.UnitCompare,
        procedure
        begin
          if mAlive.Alive and Enabled and FDock.Visible then
          begin
            FSession.EnsureData;
          end;
        end);
    end);
end;

destructor TAtlasIdeUnitCompare.Destroy;
begin
  FAlive.Kill;
  // Zuerst der Timer: Er ruft den Ablauf.
  FreeAndNil(FWaiting);
  if FSession <> nil then
  begin
    FSession.Close;
  end;
  FSession := nil;
  FreeAndNil(FDock);
  inherited Destroy;
end;

function TAtlasIdeUnitCompare.CurrentFrame: TAtlasUnitCompareFrame;
begin
  Result := nil;
  // Beim Anmelden kann die IDE den Frame schon liefern, bevor FDock steht.
  if FDock <> nil then
  begin
    Result := TAtlasUnitCompareFrame(FDock.Frame);
  end;
end;

procedure TAtlasIdeUnitCompare.WaitingTick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.UnitCompare,
    procedure
    begin
      FSession.ResumeWhenVisible;
    end);
end;

function TAtlasIdeUnitCompare.Reveal: Boolean;
begin
  Result := Enabled and (FDock.Show <> nil);
  if Result then
  begin
    CurrentFrame.FocusContent;
  end;
end;

procedure TAtlasIdeUnitCompare.ShowWindow;
begin
  if Reveal then
  begin
    FSession.EnsureData;
  end;
end;

procedure TAtlasIdeUnitCompare.CompareActive;
begin
  if Reveal then
  begin
    FSession.CompareActive;
  end;
end;

procedure TAtlasIdeUnitCompare.Compare(const AQuery: TAtlasCompareQuery);
begin
  if Reveal then
  begin
    FSession.Compare(AQuery);
  end;
end;

procedure TAtlasIdeUnitCompare.ApplySettings;
begin
  FSession.SetHideMoved(TAtlasUnitCompareSettings.Current.VcsStructuredDiffHideMoved);
  if not Enabled then
  begin
    FSession.Cancel;
    FDock.Hide;
  end;
end;

procedure TAtlasIdeUnitCompare.ThemeChanged;
begin
  FDock.ApplyTheme;
end;

class function TAtlasIdeUnitCompare.Enabled: Boolean;
begin
  Result := TAtlasUnitCompareSettings.Current.VcsStructuredDiff and not TAtlasGuard.Disabled(TAtlasFeature.UnitCompare);
end;

end.
