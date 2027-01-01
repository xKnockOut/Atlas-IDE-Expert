/// <summary>Andockbares Fenster „Atlas-Ablauf“ in der IDE.</summary>
/// <remarks>
/// Verankerbar wie „Atlas-Board“ (#1272, #2125) über TAtlasFrameDock, Inhalt TAtlasFlowFrame, IDE-Thema,
/// Atlas-Symbol (#751) im Fenstertitel; die IDE speichert es im Desktop (#879). TAtlasFlowWindowView
/// gehört der Umgebung des Trackers und reicht einen neuen Frame an die Steuerung (SetOnView), die ihn füllt.
/// </remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.FlowWindow;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.Tracker.Issues.Contract.Flow,
  Atlas.IDE.Tracker.Issues.Hosting.FlowFrame,
  Atlas.ToolsApi.Windows.FrameDock;

type
  /// <summary>Das Fenster als IAtlasFlowWindow für die Steuerung; die Shell legt es an.</summary>
  TAtlasFlowWindowView = class(TInterfacedObject, IAtlasFlowWindow)
  private
    /// <summary>Dockfenster samt Anmeldung bei der IDE (#879); nil vor Prepare und nach Release.</summary>
    FDock: TAtlasFrameDock;
    /// <summary>Empfänger jedes neuen Inhalts.</summary>
    FOnView: TAtlasFlowViewCreated;
    /// <summary>Legt das Dockfenster beim ersten Bedarf an.</summary>
    procedure EnsureDock;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    function ExistingFrame: TAtlasFlowFrame;
    /// <summary>Meldet den neuen Inhalt AFrame der IDE an den Empfänger.</summary>
    procedure FrameArrived(AFrame: TCustomFrame);
  public
    /// <summary>Gibt das Fenster frei, wenn es noch steht.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure SetOnView(const AEvent: TAtlasFlowViewCreated);
    /// <inheritdoc/>
    function Show: IAtlasFlowView;
    /// <inheritdoc/>
    function View: IAtlasFlowView;
    /// <inheritdoc/>
    function Visible: Boolean;
    /// <inheritdoc/>
    procedure Hide;
    /// <inheritdoc/>
    procedure ApplyTheme;
    /// <inheritdoc/>
    procedure Prepare;
    /// <inheritdoc/>
    procedure Release;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Hosting.Texts;

{ TAtlasFlowWindowView }

destructor TAtlasFlowWindowView.Destroy;
begin
  Release;
  inherited Destroy;
end;

procedure TAtlasFlowWindowView.EnsureDock;
begin
  if FDock = nil then
  begin
    FDock := TAtlasFrameDock.Create('AtlasFlowMap',
      function: string
      begin
        Result := TAtlasFlowStrings.Text(TAtlasFlowTextId.FlowCaption);
      end, TAtlasFlowFrame, FrameArrived);
  end;
end;

function TAtlasFlowWindowView.ExistingFrame: TAtlasFlowFrame;
begin
  Result := nil;
  if (FDock <> nil) and (FDock.Frame is TAtlasFlowFrame) then
  begin
    Result := TAtlasFlowFrame(FDock.Frame);
  end;
end;

procedure TAtlasFlowWindowView.FrameArrived(AFrame: TCustomFrame);
begin
  if Assigned(FOnView) then
  begin
    FOnView(TAtlasFlowFrame(AFrame));
  end;
end;

procedure TAtlasFlowWindowView.SetOnView(const AEvent: TAtlasFlowViewCreated);
begin
  FOnView := AEvent;
end;

function TAtlasFlowWindowView.Show: IAtlasFlowView;
begin
  EnsureDock;
  FDock.Show;
  Result := ExistingFrame;
end;

function TAtlasFlowWindowView.View: IAtlasFlowView;
begin
  Result := ExistingFrame;
end;

function TAtlasFlowWindowView.Visible: Boolean;
begin
  Result := TAtlasFrameDock.IsShown(FDock);
end;

procedure TAtlasFlowWindowView.Hide;
begin
  TAtlasFrameDock.HideIfAny(FDock);
end;

procedure TAtlasFlowWindowView.ApplyTheme;
begin
  TAtlasFrameDock.ThemeIfAny(FDock);
end;

procedure TAtlasFlowWindowView.Prepare;
begin
  EnsureDock;
end;

procedure TAtlasFlowWindowView.Release;
begin
  FOnView := nil;
  // Löst den Empfänger bei der IDE, meldet ab und gibt die Form nur frei, wenn sie noch lebt.
  FreeAndNil(FDock);
end;

end.
