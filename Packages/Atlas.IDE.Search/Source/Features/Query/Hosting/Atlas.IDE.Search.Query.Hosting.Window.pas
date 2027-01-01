/// <summary>Andockbares Fenster „Atlas-Abfrage“: im Desktop gespeichert, mit IDE-Thema und Frame als Inhalt.</summary>
/// <remarks>
/// Andockbares Fenster der Code-Abfragen (#1351): verankerbar über TAtlasFrameDock, im Desktop gespeichert und beim
/// Laden wiederhergestellt (#879), Inhalt TAtlasCodeQueryFrame. Der Ablauf (TAtlasIdeCodeQuery) besitzt das Fenster und
/// verdrahtet jeden neuen Frame.</remarks>
unit Atlas.IDE.Search.Query.Hosting.Window;

interface

uses
  System.SysUtils,
  Vcl.Forms,
  Atlas.IDE.Search.Query.Hosting.Frame,
  Atlas.ToolsApi.Windows.FrameDock;

type
  /// <summary>Fenster „Atlas-Abfrage“; meldet sich beim Anlegen bei der IDE an.</summary>
  TAtlasIdeCodeQueryWindow = class(TAtlasFrameDock)
  private
    /// <summary>Verdrahtet einen neuen Frame.</summary>
    FOnFrame: TProc<TAtlasCodeQueryFrame>;
    /// <summary>Reicht den neuen Frame der IDE an FOnFrame weiter.</summary>
    procedure FrameArrived(AFrame: TCustomFrame);
  public
    /// <summary>Meldet das Fenster an; AOnFrame läuft für jeden neuen Frame, auch schon beim Anmelden.</summary>
    constructor Create(const AOnFrame: TProc<TAtlasCodeQueryFrame>);
    /// <summary>Zeigt das Fenster (bei Bedarf neu angelegt); nil, wenn die IDE keine andockbaren Fenster anbietet.
    /// </summary>
    function Open: TAtlasCodeQueryFrame;
    /// <summary>Lebender Frame oder nil; legt nichts an.</summary>
    function QueryFrame: TAtlasCodeQueryFrame;
  end;

implementation

uses
  Atlas.IDE.Search.Query.Hosting.Texts;

{ TAtlasIdeCodeQueryWindow }

constructor TAtlasIdeCodeQueryWindow.Create(const AOnFrame: TProc<TAtlasCodeQueryFrame>);
begin
  // Vor dem Anmelden: Der Desktop kann den Frame dabei schon wiederherstellen.
  FOnFrame := AOnFrame;
  inherited Create('AtlasQuery',
    function: string
    begin
      Result := TAtlasQueryStrings.Text(TAtlasQueryTextId.QueryCaption);
    end, TAtlasCodeQueryFrame, FrameArrived);
end;

procedure TAtlasIdeCodeQueryWindow.FrameArrived(AFrame: TCustomFrame);
begin
  if Assigned(FOnFrame) then
  begin
    FOnFrame(AFrame as TAtlasCodeQueryFrame);
  end;
end;

function TAtlasIdeCodeQueryWindow.Open: TAtlasCodeQueryFrame;
begin
  Show;
  Result := QueryFrame;
end;

function TAtlasIdeCodeQueryWindow.QueryFrame: TAtlasCodeQueryFrame;
begin
  Result := nil;
  if Frame is TAtlasCodeQueryFrame then
  begin
    Result := TAtlasCodeQueryFrame(Frame);
  end;
end;

end.
