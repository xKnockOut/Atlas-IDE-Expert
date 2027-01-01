/// <summary>Fenster „Atlas-Lokaler Verlauf“ in der IDE (#4005): anmelden, zeigen und Thema.</summary>
/// <remarks>
/// ShowWindow zeigt das andockbare Fenster und liest den Verlauf neu. Den Ablauf darin führt Hosting.Session; hier
/// hängt er nur am Fenster der IDE. Hat der Desktop der IDE das Fenster wiederhergestellt, liest es, sobald es zu sehen
/// ist. Ein abgeschalteter Verlauf (vcs.localHistory) versteckt das Fenster nicht, es nennt dann den Grund. Die Dienste
/// kommen aus der Shell, der das Fenster gehört. Nach dem Freigeben erreicht nichts mehr das Fenster. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.LocalHistory.Hosting.Flow;

interface

uses
  Atlas.ToolsApi.Windows.FrameDock,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.Frame,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.Services,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.Session;

type
  /// <summary>Fenster „Atlas-Lokaler Verlauf“ von außen.</summary>
  TAtlasIdeLocalHistory = class
  private
    FSession: IAtlasLocalHistorySession;
    FDock: TAtlasFrameDock;
    /// <summary>Frame des Fensters; nil ohne.</summary>
    function CurrentFrame: TAtlasLocalHistoryFrame;
  public
    /// <summary>Startet den Ablauf mit den Diensten AServices und meldet das Fenster bei der IDE an.</summary>
    constructor Create(const AServices: TAtlasLocalHistoryWindowServices);
    /// <summary>Hält den Ablauf an und gibt das Fenster frei; Ergebnisse, die noch unterwegs sind, verfallen.</summary>
    destructor Destroy; override;
    /// <summary>Zeigt das Fenster mit dem jetzigen Verlauf und stellt den Fokus ins Suchfeld.</summary>
    procedure ShowWindow;
    /// <summary>Wendet das IDE-Thema auf das Fenster an.</summary>
    procedure ThemeChanged;
    /// <summary>Lässt sich das Fenster gerade zeigen? False nach wiederholten Fehlern.</summary>
    class function Enabled: Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Forms,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.Texts;

const
  /// <summary>Kennung des Fensters im Desktop der IDE.</summary>
  cIdentifier = 'AtlasLocalHistory';

{ TAtlasIdeLocalHistory }

constructor TAtlasIdeLocalHistory.Create(const AServices: TAtlasLocalHistoryWindowServices);
begin
  inherited Create;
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

destructor TAtlasIdeLocalHistory.Destroy;
begin
  if FSession <> nil then
  begin
    FSession.Close;
  end;
  FSession := nil;
  FreeAndNil(FDock);
  inherited Destroy;
end;

function TAtlasIdeLocalHistory.CurrentFrame: TAtlasLocalHistoryFrame;
begin
  Result := nil;
  // Beim Anmelden kann die IDE den Frame schon liefern, bevor FDock steht.
  if FDock <> nil then
  begin
    Result := TAtlasLocalHistoryFrame(FDock.Frame);
  end;
end;

procedure TAtlasIdeLocalHistory.ShowWindow;
begin
  if Enabled and (FDock.Show <> nil) then
  begin
    CurrentFrame.FocusContent;
    FSession.EnsureData;
  end;
end;

procedure TAtlasIdeLocalHistory.ThemeChanged;
begin
  FDock.ApplyTheme;
end;

class function TAtlasIdeLocalHistory.Enabled: Boolean;
begin
  Result := not TAtlasGuard.Disabled(TAtlasFeature.LocalHistory);
end;

end.
