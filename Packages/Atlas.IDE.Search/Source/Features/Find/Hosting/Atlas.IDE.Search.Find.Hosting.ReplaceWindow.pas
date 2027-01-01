/// <summary>Andockbares Fenster „Atlas-Suche: Ersetzen“ mit IDE-Thema.</summary>
/// <remarks>
/// Verankerbar über TAtlasFrameDock, im Desktop gespeichert und beim Laden wiederhergestellt (#879), Inhalt
/// TAtlasSearchReplaceFrame. TAtlasIdeSearch besitzt das Fenster.</remarks>
unit Atlas.IDE.Search.Find.Hosting.ReplaceWindow;

interface

uses
  Atlas.IDE.Search.Find.Hosting.ReplaceFrame,
  Atlas.ToolsApi.Windows.FrameDock;

type
  /// <summary>Fenster „Atlas-Suche: Ersetzen“; meldet sich beim Anlegen bei der IDE an.</summary>
  TAtlasIdeSearchReplaceWindow = class(TAtlasFrameDock)
  public
    /// <summary>Meldet das Fenster an; gezeigt wird es erst mit Open.</summary>
    constructor Create;
    /// <summary>Zeigt das Fenster (bei Bedarf neu angelegt); nil, wenn die IDE keine andockbaren Fenster anbietet.
    /// </summary>
    function Open: TAtlasSearchReplaceFrame;
    /// <summary>Lebender Frame oder nil; legt nichts an.</summary>
    function ReplaceFrame: TAtlasSearchReplaceFrame;
  end;

implementation

uses
  Atlas.IDE.Search.Find.Hosting.Texts;

{ TAtlasIdeSearchReplaceWindow }

constructor TAtlasIdeSearchReplaceWindow.Create;
begin
  inherited Create('AtlasSearchReplace',
    function: string
    begin
      Result := TAtlasFindStrings.Text(TAtlasFindTextId.SearchReplaceCaption);
    end, TAtlasSearchReplaceFrame, nil);
end;

function TAtlasIdeSearchReplaceWindow.Open: TAtlasSearchReplaceFrame;
begin
  Show;
  Result := ReplaceFrame;
end;

function TAtlasIdeSearchReplaceWindow.ReplaceFrame: TAtlasSearchReplaceFrame;
begin
  Result := nil;
  if Frame is TAtlasSearchReplaceFrame then
  begin
    Result := TAtlasSearchReplaceFrame(Frame);
  end;
end;

end.
