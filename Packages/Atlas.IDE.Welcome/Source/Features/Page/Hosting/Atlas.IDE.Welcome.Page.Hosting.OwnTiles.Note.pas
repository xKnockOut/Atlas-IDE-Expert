/// <summary>Eigene Kachel „Notiz“: Markdown mit anklickbaren Kästchen und Links.</summary>
/// <remarks>
/// Ansicht der Art Note (#3807). Der Text wird mit dem Markdown-Baustein gesetzt (TAtlasMarkdown, TAtlasDocView), in
/// voller Höhe. Kästchen einer persönlichen Notiz lassen sich abhaken; die Quelle speichert nur, wenn der Text noch
/// der gezeigte ist. Eine Notiz der .atlas zeigt die Kästchen nur an. Links öffnen im Browser, wenn sie http- oder
/// https-Adressen sind (prüft die Quelle); der Hinweis nennt das Ziel. „issue:312“ führt
/// zum Tracker, ohne ihn bleibt es Text. Bilder erscheinen als Link: Die Kachel lädt nichts aus dem Netz.</remarks>
unit Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Note;

interface

uses
  System.Classes,
  Vcl.Graphics,
  Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Panel,
  Atlas.Plugin.Documentation.Contract,
  Atlas.Vcl.Documentation.View;

type
  /// <summary>Gesetzte Notiz.</summary>
  TAtlasOwnTileNotePanel = class(TAtlasOwnTilePanel)
  private const
    cCodeFont = 'Consolas';
  private
    FView: TAtlasDocView;
    FCodeFont: TFont;
    FText: string;
    FDoc: TAtlasDoc;
    FTop: Integer;
    FBuiltWidth: Integer;
    FBuiltHeight: Integer;
    /// <summary>Ziel des Links bzw. Kästchens an AX, AY; '' ohne.</summary>
    function TargetAt(AX, AY: Integer): string;
  protected
    procedure ReadSource; override;
    function PlaceContent(ACanvas: TCanvas; ATop: Integer): Integer; override;
    procedure PaintContent(ACanvas: TCanvas); override;
    function HintAt(AX, AY: Integer): string; override;
    function IsLinkAt(AX, AY: Integer): Boolean; override;
    procedure ClickAt(AX, AY: Integer); override;
    procedure PointAt(AX, AY: Integer); override;
    /// <summary>Klick auf ATarget: Kästchen umschalten oder Link öffnen.</summary>
    procedure Follow(const ATarget: string);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function TitleNote: string; override;
  end;

implementation

uses
  System.Math,
  System.SysUtils,
  Atlas.IDE.Welcome.Page.Contract.OwnTileStates,
  Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Lines,
  Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Texts,
  Atlas.Plugin.Documentation.Layout,
  Atlas.Plugin.Documentation.Typeset,
  Atlas.Plugin.Markdown.Contract,
  Atlas.Plugin.Markdown.Doc,
  Atlas.Plugin.OwnTiles.Contract,
  Atlas.Vcl.Theme.Service;

/// <summary>Adressen der Links „issue:312“ aus ASource. Eigene Routine, damit die Methodenreferenz nur die Quelle
/// hält.</summary>
function IssueUrlOf(const ASource: IAtlasOwnTileSource): TAtlasDocIssueUrl;
var
  mSource: IAtlasOwnTileSource;
begin
  mSource := ASource;
  Result :=
    function(const AKey: string): string
    begin
      Result := mSource.IssueUrl(AKey);
    end;
end;

{ TAtlasOwnTileNotePanel }

constructor TAtlasOwnTileNotePanel.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FView := TAtlasDocView.Create;
  FCodeFont := TFont.Create;
end;

destructor TAtlasOwnTileNotePanel.Destroy;
begin
  FreeAndNil(FView);
  FreeAndNil(FCodeFont);
  inherited Destroy;
end;

procedure TAtlasOwnTileNotePanel.ReadSource;
var
  mTile: TAtlasOwnTile;
  mTasks: TAtlasMarkdownTasks;
begin
  mTile := Source.Tile;
  mTasks := TAtlasMarkdownTasks.Boxes;
  if mTile.Source = TAtlasOwnTileSource.Personal then
  begin
    mTasks := TAtlasMarkdownTasks.Clickable;
  end;
  FText := mTile.Text;
  FDoc := TAtlasMarkdown.ToDoc(FText, mTasks);
  FBuiltWidth := -1;
  SetMessage(TAtlasOwnTileLines.Hint(''));
  if FText.Trim = '' then
  begin
    SetMessage(TAtlasOwnTileLines.Hint(TAtlasOwnTileStrings.Text(TAtlasOwnTileTextId.EmptyNote)));
  end;
end;

function TAtlasOwnTileNotePanel.PlaceContent(ACanvas: TCanvas; ATop: Integer): Integer;
var
  mWidth: Integer;
  mContent: TAtlasDocContent;
begin
  FTop := ATop;
  mWidth := Max(1, Width - 2 * ScaleValue(cIndent));
  // Setzen kostet bei langen Texten Zeit: nur bei neuem Text, neuer Breite oder Schrift.
  if (mWidth <> FBuiltWidth) or (Font.Height <> FBuiltHeight) then
  begin
    FBuiltWidth := mWidth;
    FBuiltHeight := Font.Height;
    FCodeFont.Assign(Font);
    FCodeFont.Name := cCodeFont;
    mContent := TAtlasDocContent.Create(FDoc, Default(TAtlasDocSignature), True);
    mContent.IssueUrl := IssueUrlOf(Source);
    FView.Build(ACanvas, mContent, mWidth,
      TAtlasDocFonts.Create(FCodeFont, Font, CurrentPPI), TAtlasDocLabelTexts.Current);
  end;
  Result := ATop;
  if not FView.IsEmpty then
  begin
    Result := ATop + FView.Height + ScaleValue(cGap);
  end;
end;

procedure TAtlasOwnTileNotePanel.PaintContent(ACanvas: TCanvas);
begin
  if not FView.IsEmpty then
  begin
    FView.Paint(ACanvas, TAtlasUiTheme.WindowColors(Self), ScaleValue(cIndent), FTop);
  end;
end;

function TAtlasOwnTileNotePanel.TargetAt(AX, AY: Integer): string;
var
  mLink: Integer;
begin
  Result := '';
  mLink := FView.LinkAt(AX - ScaleValue(cIndent), AY - FTop);
  if (mLink >= 0) and (FView.Link(mLink).Kind = TAtlasDocLinkKind.Url) then
  begin
    Result := FView.Link(mLink).Url;
  end;
end;

function TAtlasOwnTileNotePanel.HintAt(AX, AY: Integer): string;
var
  mTask: Integer;
begin
  Result := TargetAt(AX, AY);
  if (Result = '') or TAtlasMarkdown.TaskIndexOf(Result, mTask) then
  begin
    Result := inherited HintAt(AX, AY);
  end;
end;

function TAtlasOwnTileNotePanel.IsLinkAt(AX, AY: Integer): Boolean;
begin
  Result := TargetAt(AX, AY) <> '';
end;

procedure TAtlasOwnTileNotePanel.PointAt(AX, AY: Integer);
var
  mLink: Integer;
begin
  mLink := -1;
  if AX >= 0 then
  begin
    mLink := FView.LinkAt(AX - ScaleValue(cIndent), AY - FTop);
  end;
  if mLink <> FView.HotLink then
  begin
    FView.HotLink := mLink;
    Box.Invalidate;
  end;
end;

procedure TAtlasOwnTileNotePanel.ClickAt(AX, AY: Integer);
begin
  Follow(TargetAt(AX, AY));
end;

procedure TAtlasOwnTileNotePanel.Follow(const ATarget: string);
var
  mTask: Integer;
begin
  if TAtlasMarkdown.TaskIndexOf(ATarget, mTask) then
  begin
    Source.ToggleTask(mTask, FText);
  end
  else if ATarget <> '' then
  begin
    Source.OpenWeb(ATarget);
  end;
end;

function TAtlasOwnTileNotePanel.TitleNote: string;
begin
  Result := TAtlasOwnTileLines.KindText(TAtlasOwnTileKind.Note);
end;

end.
