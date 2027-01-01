/// <summary>Andockbares Fenster „Atlas-Tests“: im Desktop gespeichert, mit IDE-Thema und Frame als Inhalt.</summary>
/// <remarks>
/// Andockbares Fenster „Atlas-Tests“ (#1776): verankerbar wie die Lesezeichen
/// (#622) über TAtlasFrameDock, im Desktop gespeichert und beim Laden
/// wiederhergestellt (#879), Inhalt TAtlasTestsExplorerFrame, IDE-Thema,
/// Atlas-Symbol (#751) im Fenstertitel. SetOnView nennt den Empfänger eines
/// neuen Frames, damit TAtlasIdeTestExplorer ihn verdrahtet und füllt. Die
/// Composition erzeugt ein Objekt je Anmeldung und gibt es als
/// IAtlasTestsExplorerWindow an das Feature und an die Aktivitätsleiste.</remarks>
unit Atlas.IDE.Tests.Testing.Hosting.ExplorerWindow;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.Tests.Testing.Contract.Explorer,
  Atlas.IDE.Tests.Testing.Hosting.ExplorerFrame,
  Atlas.ToolsApi.Windows.FrameDock,
  Atlas.Plugin.ActivityBar.Contract;

type
  TAtlasIdeTestsExplorerWindow = class(TInterfacedObject, IAtlasTestsExplorerWindow)
  private
    /// <summary>Dockfenster samt Anmeldung bei der IDE (#879); nil vor Prepare und nach Release.</summary>
    FDock: TAtlasFrameDock;
    /// <summary>Empfänger jedes neuen Inhalts.</summary>
    FOnView: TProc<IAtlasTestsExplorerView>;
    /// <summary>Legt das Dockfenster beim ersten Bedarf an.</summary>
    procedure EnsureDock;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    function ExistingFrame: TAtlasTestsExplorerFrame;
    /// <summary>Meldet den neuen Inhalt AFrame der IDE an den Empfänger.</summary>
    procedure FrameArrived(AFrame: TCustomFrame);
  public
    /// <summary>Gibt das Fenster frei, wenn es noch steht.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Prepare;
    /// <inheritdoc/>
    procedure Release;
    /// <inheritdoc/>
    function Show: IAtlasTestsExplorerView;
    /// <inheritdoc/>
    function View: IAtlasTestsExplorerView;
    /// <inheritdoc/>
    function Visible: Boolean;
    /// <inheritdoc/>
    procedure Hide;
    /// <inheritdoc/>
    procedure DockTo(ASide: TAtlasActivitySide);
    /// <inheritdoc/>
    procedure ApplyTheme;
    /// <inheritdoc/>
    procedure SetOnView(const AOnView: TProc<IAtlasTestsExplorerView>);
  end;

implementation

uses
  Atlas.IDE.Tests.Testing.Hosting.Texts;

{ TAtlasIdeTestsExplorerWindow }

destructor TAtlasIdeTestsExplorerWindow.Destroy;
begin
  Release;
  inherited Destroy;
end;

procedure TAtlasIdeTestsExplorerWindow.EnsureDock;
begin
  if FDock = nil then
  begin
    FDock := TAtlasFrameDock.Create('AtlasTestsExplorer',
      function: string
      begin
        Result := TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ExplorerCommand);
      end, TAtlasTestsExplorerFrame, FrameArrived);
  end;
end;

function TAtlasIdeTestsExplorerWindow.ExistingFrame: TAtlasTestsExplorerFrame;
begin
  Result := nil;
  if (FDock <> nil) and (FDock.Frame is TAtlasTestsExplorerFrame) then
  begin
    Result := TAtlasTestsExplorerFrame(FDock.Frame);
  end;
end;

procedure TAtlasIdeTestsExplorerWindow.FrameArrived(AFrame: TCustomFrame);
begin
  if Assigned(FOnView) then
  begin
    FOnView(TAtlasTestsExplorerFrame(AFrame));
  end;
end;

procedure TAtlasIdeTestsExplorerWindow.Prepare;
begin
  EnsureDock;
end;

procedure TAtlasIdeTestsExplorerWindow.Release;
begin
  FOnView := nil;
  // Löst den Empfänger bei der IDE, meldet ab und gibt die Form nur frei, wenn sie noch lebt.
  FreeAndNil(FDock);
end;

function TAtlasIdeTestsExplorerWindow.Show: IAtlasTestsExplorerView;
begin
  EnsureDock;
  FDock.Show;
  Result := ExistingFrame;
end;

function TAtlasIdeTestsExplorerWindow.View: IAtlasTestsExplorerView;
begin
  Result := ExistingFrame;
end;

function TAtlasIdeTestsExplorerWindow.Visible: Boolean;
begin
  // Angedockt in verstecktem Gastgeber zählt nicht als sichtbar.
  Result := TAtlasFrameDock.IsShown(FDock);
end;

procedure TAtlasIdeTestsExplorerWindow.Hide;
begin
  TAtlasFrameDock.HideIfAny(FDock);
end;

procedure TAtlasIdeTestsExplorerWindow.DockTo(ASide: TAtlasActivitySide);
begin
  TAtlasFrameDock.DockIfAny(FDock, ASide);
end;

procedure TAtlasIdeTestsExplorerWindow.ApplyTheme;
begin
  TAtlasFrameDock.ThemeIfAny(FDock);
end;

procedure TAtlasIdeTestsExplorerWindow.SetOnView(const AOnView: TProc<IAtlasTestsExplorerView>);
begin
  FOnView := AOnView;
end;

end.
