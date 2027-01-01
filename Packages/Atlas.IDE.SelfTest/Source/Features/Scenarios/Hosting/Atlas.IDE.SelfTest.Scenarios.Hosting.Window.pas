/// <summary>Andockbares Seitenfenster „Atlas-Selbsttest“ mit IDE-Thema und Atlas-Symbol.</summary>
/// <remarks>
/// Andockbares Seitenfenster „Atlas-Selbsttest“ (#3638): verankerbar über TAtlasFrameDock, Inhalt TAtlasSelfTestFrame,
/// IDE-Thema, Atlas-Symbol (#751) im Fenstertitel. Ein Objekt je Start des Moduls; es gehört dem Dienst der Shell, der
/// beim Anlegen hereinreicht, was mit einem neuen Frame geschieht (die Sitzung verdrahtet und füllt ihn).</remarks>
unit Atlas.IDE.SelfTest.Scenarios.Hosting.Window;

interface

uses
  System.SysUtils,
  Atlas.ToolsApi.Windows.FrameDock,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Frame;

type
  /// <summary>Das Fenster, angemeldet bei der IDE, solange das Objekt lebt.</summary>
  TAtlasIdeSelfTestWindow = class
  private
    FDock: TAtlasFrameDock;
  public
    /// <summary>Meldet das Fenster bei der IDE an, damit der Desktop es speichert und wiederherstellt (#879). AOnFrame
    /// bekommt jeden neuen Frame, womöglich schon beim Anmelden.</summary>
    constructor Create(const AOnFrame: TProc<TAtlasSelfTestFrame>);
    /// <summary>Meldet bei der IDE ab und gibt die Form frei, falls die IDE sie nicht schon zerstört hat; danach
    /// kommt kein neuer Frame mehr.</summary>
    destructor Destroy; override;
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nichts, wenn die IDE keine andockbaren Fenster anbietet.
    /// </summary>
    procedure Show;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    function ExistingFrame: TAtlasSelfTestFrame;
    /// <summary>Wird das Fenster gerade gezeigt? Angedockt in einem versteckten Gastgeber zählt nicht.</summary>
    function Visible: Boolean;
    /// <summary>Thema auf Frame und Fenstersymbol anwenden (nach einem Themenwechsel).</summary>
    procedure ApplyTheme;
  end;

implementation

uses
  Vcl.Forms,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Texts;

/// <summary>Titel des Fensters in der Sprache der Oberfläche.</summary>
function Caption: string;
begin
  Result := TAtlasSelfTestHostingTexts.Text(TAtlasSelfTestHostingTextId.Caption);
end;

/// <summary>Neuer Frame der IDE: einfärben und an AOnFrame geben.</summary>
function FrameCreated(const AOnFrame: TProc<TAtlasSelfTestFrame>): TProc<TCustomFrame>;
begin
  Result :=
    procedure(AFrame: TCustomFrame)
    var
      mFrame: TAtlasSelfTestFrame;
    begin
      mFrame := TAtlasSelfTestFrame(AFrame);
      mFrame.ThemeChanged;
      AOnFrame(mFrame);
    end;
end;

{ TAtlasIdeSelfTestWindow }

constructor TAtlasIdeSelfTestWindow.Create(const AOnFrame: TProc<TAtlasSelfTestFrame>);
begin
  inherited Create;
  FDock := TAtlasFrameDock.Create('AtlasSelfTest', Caption, TAtlasSelfTestFrame, FrameCreated(AOnFrame));
end;

destructor TAtlasIdeSelfTestWindow.Destroy;
begin
  FDock.Free;
  inherited Destroy;
end;

procedure TAtlasIdeSelfTestWindow.Show;
begin
  FDock.Show;
end;

function TAtlasIdeSelfTestWindow.ExistingFrame: TAtlasSelfTestFrame;
begin
  Result := nil;
  if FDock.Frame is TAtlasSelfTestFrame then
  begin
    Result := TAtlasSelfTestFrame(FDock.Frame);
  end;
end;

function TAtlasIdeSelfTestWindow.Visible: Boolean;
begin
  Result := FDock.Visible;
end;

procedure TAtlasIdeSelfTestWindow.ApplyTheme;
begin
  FDock.ApplyTheme;
  if ExistingFrame <> nil then
  begin
    ExistingFrame.ThemeChanged;
  end;
end;

end.
