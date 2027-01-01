/// <summary>Fenster „Atlas-Commits aufteilen“ in der IDE (#2589): anmelden, zeigen, Einstellungen und Thema.</summary>
/// <remarks>
/// - ShowWindow zeigt das andockbare Fenster. Den Ablauf darin (Vorschlag, Umsortieren, Anlegen, Rückgängig) führt
///   Hosting.Session; hier hängt er nur am Fenster der IDE.
/// - Hat der Desktop der IDE das Fenster wiederhergestellt, wird es gefüllt, sobald der Aufbau durch ist.
/// - vcs.commitSplit aus versteckt das Fenster, und es gibt keinen Befehl.
/// Dienste und Umgebung kommen aus der Shell, der das Fenster gehört. Nach dem Freigeben erreicht nichts mehr das
/// Fenster. Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.CommitSplit.Hosting.Flow;

interface

uses
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.ToolsApi.Windows.FrameDock,
  Atlas.IDE.VersionControl.CommitSplit.Hosting.Frame,
  Atlas.IDE.VersionControl.CommitSplit.Hosting.Session;

type
  /// <summary>Fenster „Atlas-Commits aufteilen“ von außen.</summary>
  TAtlasIdeCommitSplit = class
  private
    FSession: IAtlasCommitSplitSession;
    FDock: TAtlasFrameDock;
    /// <summary>Gilt, solange es das Fenster gibt; was später kommt, prüft es zuerst.</summary>
    FAlive: IAtlasRequestAlive;
    /// <summary>Frame des Fensters; nil ohne.</summary>
    function CurrentFrame: TAtlasCommitSplitFrame;
  public
    /// <summary>Startet den Ablauf mit den Diensten AServices (ohne Frame, den setzt der Konstruktor) und meldet das
    /// Fenster bei der IDE an.</summary>
    constructor Create(const AServices: TAtlasCommitSplitServices);
    /// <summary>Hält den Ablauf an und gibt das Fenster frei; Ergebnisse, die noch unterwegs sind, verfallen.</summary>
    destructor Destroy; override;
    /// <summary>Fenster zeigen und den Vorschlag holen; nichts, solange vcs.commitSplit aus ist.</summary>
    procedure ShowWindow;
    /// <summary>Übernimmt geänderte Einstellungen; ist die Funktion aus, wird das Fenster versteckt.</summary>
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
  Atlas.IDE.VersionControl.CommitSplit.Hosting.Settings,
  Atlas.IDE.VersionControl.CommitSplit.Hosting.Texts;

const
  /// <summary>Kennung des Fensters im Desktop der IDE.</summary>
  cIdentifier = 'AtlasCommitSplit';

{ TAtlasIdeCommitSplit }

constructor TAtlasIdeCommitSplit.Create(const AServices: TAtlasCommitSplitServices);
var
  mServices: TAtlasCommitSplitServices;
  mAlive: IAtlasRequestAlive;
begin
  inherited Create;
  FAlive := TAtlasRequestAlive.Create;
  mAlive := FAlive;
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
      FSession.Wire(AFrame);
      // Vom Desktop wiederhergestellt: lesen, sobald der Aufbau durch ist (dann ist meist auch das Projekt da).
      TAtlasMainThread.ForceQueue(TAtlasFeature.CommitSplit,
        procedure
        begin
          if mAlive.Alive and Enabled and FDock.Visible then
          begin
            FSession.EnsureData;
          end;
        end);
    end);
end;

destructor TAtlasIdeCommitSplit.Destroy;
begin
  FAlive.Kill;
  if FSession <> nil then
  begin
    FSession.Close;
  end;
  FSession := nil;
  FreeAndNil(FDock);
  inherited Destroy;
end;

function TAtlasIdeCommitSplit.CurrentFrame: TAtlasCommitSplitFrame;
begin
  Result := nil;
  // Beim Anmelden kann die IDE den Frame schon liefern, bevor FDock steht.
  if FDock <> nil then
  begin
    Result := TAtlasCommitSplitFrame(FDock.Frame);
  end;
end;

procedure TAtlasIdeCommitSplit.ShowWindow;
begin
  if Enabled and (FDock.Show <> nil) then
  begin
    FSession.Refresh;
    CurrentFrame.FocusTree;
  end;
end;

procedure TAtlasIdeCommitSplit.ApplySettings;
begin
  if not Enabled then
  begin
    FDock.Hide;
  end;
end;

procedure TAtlasIdeCommitSplit.ThemeChanged;
begin
  FDock.ApplyTheme;
end;

class function TAtlasIdeCommitSplit.Enabled: Boolean;
begin
  Result := TAtlasCommitSplitSettings.Current.VcsCommitSplit and not TAtlasGuard.Disabled(TAtlasFeature.CommitSplit);
end;

end.
