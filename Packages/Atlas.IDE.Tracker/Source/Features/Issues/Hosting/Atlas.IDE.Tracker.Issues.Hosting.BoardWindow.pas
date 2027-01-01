/// <summary>Andockbares Fenster „Atlas-Board“ in der IDE.</summary>
/// <remarks>
/// Verankerbar wie „Atlas-Issue“ (#1264, #1272) über TAtlasFrameDock, Inhalt TAtlasBoardFrame,
/// IDE-Thema, Atlas-Symbol (#751) im Fenstertitel; die IDE speichert es im Desktop (#879). TAtlasBoardWindowView
/// gehört der Umgebung des Trackers und reicht einen neuen Frame an die Steuerung, die ihn verdrahtet und füllt.
/// </remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.BoardWindow;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.Tracker.Issues.Contract.Board,
  Atlas.IDE.Tracker.Issues.Hosting.BoardFrame,
  Atlas.Plugin.ActivityBar.Contract,
  Atlas.ToolsApi.Windows.FrameDock;

type
  /// <summary>Das Fenster als IAtlasBoardWindow für die Steuerung; die Shell legt es an.</summary>
  TAtlasBoardWindowView = class(TInterfacedObject, IAtlasBoardWindow)
  private
    /// <summary>Dockfenster samt Anmeldung bei der IDE (#879); nil vor Prepare und nach Release.</summary>
    FDock: TAtlasFrameDock;
    /// <summary>Empfänger jedes neuen Inhalts.</summary>
    FOnView: TAtlasBoardViewCreated;
    /// <summary>Legt das Dockfenster beim ersten Bedarf an.</summary>
    procedure EnsureDock;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    function ExistingFrame: TAtlasBoardFrame;
    /// <summary>Meldet den neuen Inhalt AFrame der IDE an den Empfänger.</summary>
    procedure FrameArrived(AFrame: TCustomFrame);
  public
    /// <summary>Gibt das Fenster frei, wenn es noch steht.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure SetOnView(const AEvent: TAtlasBoardViewCreated);
    /// <inheritdoc/>
    function Show: IAtlasBoardView;
    /// <inheritdoc/>
    function View: IAtlasBoardView;
    /// <inheritdoc/>
    function Visible: Boolean;
    /// <inheritdoc/>
    procedure Hide;
    /// <inheritdoc/>
    procedure DockTo(ASide: TAtlasActivitySide);
    /// <inheritdoc/>
    procedure ApplyTheme;
    /// <inheritdoc/>
    procedure Prepare;
    /// <inheritdoc/>
    procedure Release;
    /// <inheritdoc/>
    function AskMove(const AAsk: TAtlasBoardMoveAsk; out AComment: string; out ADontAsk: Boolean): Boolean;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Hosting.MoveDialog,
  Atlas.IDE.Tracker.Issues.Hosting.Texts;

{ TAtlasBoardWindowView }

destructor TAtlasBoardWindowView.Destroy;
begin
  Release;
  inherited Destroy;
end;

procedure TAtlasBoardWindowView.EnsureDock;
begin
  if FDock = nil then
  begin
    FDock := TAtlasFrameDock.Create('AtlasBoard',
      function: string
      begin
        Result := TAtlasBoardStrings.Text(TAtlasBoardTextId.BoardCaption);
      end, TAtlasBoardFrame, FrameArrived);
  end;
end;

function TAtlasBoardWindowView.ExistingFrame: TAtlasBoardFrame;
begin
  Result := nil;
  if (FDock <> nil) and (FDock.Frame is TAtlasBoardFrame) then
  begin
    Result := TAtlasBoardFrame(FDock.Frame);
  end;
end;

procedure TAtlasBoardWindowView.FrameArrived(AFrame: TCustomFrame);
begin
  if Assigned(FOnView) then
  begin
    FOnView(TAtlasBoardFrame(AFrame));
  end;
end;

procedure TAtlasBoardWindowView.SetOnView(const AEvent: TAtlasBoardViewCreated);
begin
  FOnView := AEvent;
end;

function TAtlasBoardWindowView.Show: IAtlasBoardView;
begin
  EnsureDock;
  FDock.Show;
  Result := ExistingFrame;
end;

function TAtlasBoardWindowView.View: IAtlasBoardView;
begin
  Result := ExistingFrame;
end;

function TAtlasBoardWindowView.Visible: Boolean;
begin
  Result := TAtlasFrameDock.IsShown(FDock);
end;

procedure TAtlasBoardWindowView.Hide;
begin
  TAtlasFrameDock.HideIfAny(FDock);
end;

procedure TAtlasBoardWindowView.DockTo(ASide: TAtlasActivitySide);
begin
  TAtlasFrameDock.DockIfAny(FDock, ASide);
end;

procedure TAtlasBoardWindowView.ApplyTheme;
begin
  TAtlasFrameDock.ThemeIfAny(FDock);
end;

procedure TAtlasBoardWindowView.Prepare;
begin
  EnsureDock;
end;

procedure TAtlasBoardWindowView.Release;
begin
  FOnView := nil;
  // Löst den Empfänger bei der IDE, meldet ab und gibt die Form nur frei, wenn sie noch lebt.
  FreeAndNil(FDock);
end;

function TAtlasBoardWindowView.AskMove(const AAsk: TAtlasBoardMoveAsk; out AComment: string;
  out ADontAsk: Boolean): Boolean;
begin
  Result := TAtlasBoardMoveDialog.Execute(AAsk, AComment, ADontAsk);
end;

end.
