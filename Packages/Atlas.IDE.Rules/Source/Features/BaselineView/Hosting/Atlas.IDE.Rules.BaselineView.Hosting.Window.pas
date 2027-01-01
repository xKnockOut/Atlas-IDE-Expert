/// <summary>Andockbares Fenster „Atlas-Baseline“ mit Inhalt TAtlasBaselineFrame.</summary>
/// <remarks>
/// Andockbares Fenster „Atlas-Baseline“ (#2606): verankerbar über TAtlasFrameDock, im Desktop gespeichert und beim
/// Laden wiederhergestellt (#879), IDE-Thema und Atlas-Symbol (#751) im Fenstertitel. ShowSession legt den Frame bei
/// Bedarf an und reicht ihm die Auswertung. Die Shell besitzt das Fenster.</remarks>
unit Atlas.IDE.Rules.BaselineView.Hosting.Window;

interface

uses
  Vcl.Forms,
  Atlas.IDE.Rules.BaselineView.Contract,
  Atlas.ToolsApi.Windows.FrameDock;

type
  /// <summary>Fenster „Atlas-Baseline“; meldet sich beim Anlegen bei der IDE an.</summary>
  TAtlasIdeBaselineWindow = class(TAtlasFrameDock)
  private
    /// <summary>Auswertung, die auf den Frame wartet (er entsteht erst mit dem ersten ShowSession).</summary>
    FPending: TAtlasBaselineSession;
    FHasPending: Boolean;
    /// <summary>Gibt die wartende Auswertung an AFrame.</summary>
    procedure FrameArrived(AFrame: TCustomFrame);
  public
    /// <summary>Meldet das Fenster an; gezeigt wird es erst mit ShowSession.</summary>
    constructor Create;
    /// <summary>Fenster zeigen (bei Bedarf anlegen) und ASession darin zeigen; False, wenn die IDE keine andockbaren
    /// Fenster anbietet.</summary>
    function ShowSession(const ASession: TAtlasBaselineSession): Boolean;
  end;

implementation

uses
  Atlas.IDE.Rules.BaselineView.Hosting.Frame,
  Atlas.IDE.Rules.BaselineView.Hosting.Texts;

{ TAtlasIdeBaselineWindow }

constructor TAtlasIdeBaselineWindow.Create;
begin
  inherited Create('AtlasBaseline',
    function: string
    begin
      Result := TAtlasBaselineWindowStrings.Text(TAtlasBaselineWindowTextId.Caption);
    end, TAtlasBaselineFrame, FrameArrived);
end;

procedure TAtlasIdeBaselineWindow.FrameArrived(AFrame: TCustomFrame);
begin
  if FHasPending and (AFrame is TAtlasBaselineFrame) then
  begin
    FHasPending := False;
    TAtlasBaselineFrame(AFrame).ShowSession(FPending);
    FPending := Default(TAtlasBaselineSession);
  end;
end;

function TAtlasIdeBaselineWindow.ShowSession(const ASession: TAtlasBaselineSession): Boolean;
begin
  FPending := ASession;
  FHasPending := True;
  // Lebt die Form noch (X versteckt nur), bleibt ihr Frame; sonst übernimmt der neue die Auswertung schon jetzt.
  Result := Show <> nil;
  if Result then
  begin
    FrameArrived(Frame);
  end;
end;

end.
