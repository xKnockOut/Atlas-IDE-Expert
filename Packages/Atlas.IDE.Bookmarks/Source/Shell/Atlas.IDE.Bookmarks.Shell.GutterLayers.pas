/// <summary>Schichten der gemeinsamen Rinne für persönliche Notizen und benannte Lesezeichen.</summary>
/// <remarks>
/// Schichten der gemeinsamen Rinne von Base (TAtlasIdeGutterMarks) für die
/// persönlichen Notizen (#545) und die benannten Lesezeichen (#622):
/// - Wiederfinden bzw. Verankern (neue Datei vorn, nach einer Tipp-Pause),
///   Abfrage und Ankervergleich über die Dienste (IAtlasNotes,
///   IAtlasBookmarks),
/// - Symbol über die Maler im Hosting (TAtlasNotesGutterPainter,
///   TAtlasBookmarksGutterPainter), Tooltip über TAtlasMarksTipTexts.
/// - Codevorschau im Tooltip (#2560), abschaltbar über bookmarks.hoverPreview.
/// Abschaltbar über notes.enabled bzw. bookmarks.named; Sicherung über
/// TAtlasFeature.Notes bzw. TAtlasFeature.Bookmarks (#493).</remarks>
unit Atlas.IDE.Bookmarks.Shell.GutterLayers;

interface

uses
  System.Types,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Editor.Elements,
  Atlas.ToolsApi.Editor.Contract.GutterLayer,
  Atlas.ToolsApi.Editor.GutterMarks,
  Atlas.IDE.Bookmarks.Marks.Contract.Services;

type
  /// <summary>Schicht der persönlichen Notizen.</summary>
  TAtlasNotesGutterLayer = class(TAtlasGutterLayer)
  private
    /// <summary>Dienst der Notizen.</summary>
    FNotes: IAtlasNotes;
  protected
    /// <inheritdoc/>
    procedure PaintMark(const ACanvas: IAtlasGutterCanvas; const AIcon: TRect; const AColors: TAtlasColors;
      ABack: TAtlasColor); override;
  public
    /// <summary>ANotes: Dienst der Notizen.</summary>
    constructor Create(const ANotes: IAtlasNotes);
    function Feature: TAtlasFeature; override;
    function Element: TAtlasDrawnElement; override;
    function Wanted: Boolean; override;
    procedure Track(const AFileName, AText: string; AOpened: Boolean); override;
    function HasMarks(const AFileName: string): Boolean; override;
    function MarkAt(const AFileName: string; ALine: Integer; const ALineText: string;
      AHasText: Boolean): Boolean; override;
    function TipText(const AFileName: string; ALine: Integer; out ATitle, AText: string): Boolean; override;
    function TipCode(const AFileName: string; ALine: Integer): Boolean; override;
  end;

  /// <summary>Schicht der benannten Lesezeichen.</summary>
  TAtlasBookmarksGutterLayer = class(TAtlasGutterLayer)
  private
    /// <summary>Dienst der benannten Lesezeichen.</summary>
    FBookmarks: IAtlasBookmarks;
  protected
    /// <inheritdoc/>
    procedure PaintMark(const ACanvas: IAtlasGutterCanvas; const AIcon: TRect; const AColors: TAtlasColors;
      ABack: TAtlasColor); override;
  public
    /// <summary>ABookmarks: Dienst der benannten Lesezeichen.</summary>
    constructor Create(const ABookmarks: IAtlasBookmarks);
    function Feature: TAtlasFeature; override;
    function Element: TAtlasDrawnElement; override;
    function Wanted: Boolean; override;
    procedure Track(const AFileName, AText: string; AOpened: Boolean); override;
    function HasMarks(const AFileName: string): Boolean; override;
    function MarkAt(const AFileName: string; ALine: Integer; const ALineText: string;
      AHasText: Boolean): Boolean; override;
    function TipText(const AFileName: string; ALine: Integer; out ATitle, AText: string): Boolean; override;
    function TipCode(const AFileName: string; ALine: Integer): Boolean; override;
  end;

implementation

uses
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Bookmarks.Marks.Contract,
  Atlas.IDE.Bookmarks.Marks.Hosting.Settings,
  Atlas.IDE.Bookmarks.Marks.Hosting.NoteGutter,
  Atlas.IDE.Bookmarks.Marks.Hosting.TipTexts,
  Atlas.IDE.Bookmarks.Marks.Hosting.Gutter;

{ TAtlasNotesGutterLayer }

constructor TAtlasNotesGutterLayer.Create(const ANotes: IAtlasNotes);
begin
  inherited Create;
  FNotes := ANotes;
end;

function TAtlasNotesGutterLayer.Feature: TAtlasFeature;
begin
  Result := TAtlasFeature.Notes;
end;

function TAtlasNotesGutterLayer.Element: TAtlasDrawnElement;
begin
  Result := TAtlasDrawnElement.Notes;
end;

function TAtlasNotesGutterLayer.Wanted: Boolean;
begin
  Result := TAtlasSettings.Current.Notes;
end;

procedure TAtlasNotesGutterLayer.Track(const AFileName, AText: string; AOpened: Boolean);
begin
  FNotes.Track(AFileName, AText);
end;

function TAtlasNotesGutterLayer.HasMarks(const AFileName: string): Boolean;
begin
  Result := FNotes.HasNotes(AFileName);
end;

function TAtlasNotesGutterLayer.MarkAt(const AFileName: string; ALine: Integer; const ALineText: string;
  AHasText: Boolean): Boolean;
begin
  Result := FNotes.MarkAt(AFileName, ALine, ALineText, AHasText);
end;

procedure TAtlasNotesGutterLayer.PaintMark(const ACanvas: IAtlasGutterCanvas; const AIcon: TRect;
  const AColors: TAtlasColors; ABack: TAtlasColor);
begin
  TAtlasNotesGutterPainter.PaintIcon(ACanvas, AIcon, AColors, ABack);
end;

function TAtlasNotesGutterLayer.TipText(const AFileName: string; ALine: Integer; out ATitle, AText: string): Boolean;
var
  mNotes: TArray<TAtlasNoteView>;
begin
  mNotes := FNotes.NotesAt(AFileName, ALine);
  TAtlasMarksTipTexts.Notes(mNotes, ATitle, AText);
  Result := Length(mNotes) > 0;
end;

function TAtlasNotesGutterLayer.TipCode(const AFileName: string; ALine: Integer): Boolean;
begin
  Result := TAtlasMarksViewSettings.Current.BookmarksHoverPreview;
end;

{ TAtlasBookmarksGutterLayer }

constructor TAtlasBookmarksGutterLayer.Create(const ABookmarks: IAtlasBookmarks);
begin
  inherited Create;
  FBookmarks := ABookmarks;
end;

function TAtlasBookmarksGutterLayer.Feature: TAtlasFeature;
begin
  Result := TAtlasFeature.Bookmarks;
end;

function TAtlasBookmarksGutterLayer.Element: TAtlasDrawnElement;
begin
  Result := TAtlasDrawnElement.Bookmarks;
end;

function TAtlasBookmarksGutterLayer.Wanted: Boolean;
begin
  Result := TAtlasSettings.Current.BookmarksNamed;
end;

procedure TAtlasBookmarksGutterLayer.Track(const AFileName, AText: string; AOpened: Boolean);
begin
  FBookmarks.Track(AFileName, AText);
end;

function TAtlasBookmarksGutterLayer.HasMarks(const AFileName: string): Boolean;
begin
  Result := FBookmarks.HasBookmarks(AFileName);
end;

function TAtlasBookmarksGutterLayer.MarkAt(const AFileName: string; ALine: Integer; const ALineText: string;
  AHasText: Boolean): Boolean;
begin
  Result := FBookmarks.MarkAt(AFileName, ALine, ALineText, AHasText);
end;

procedure TAtlasBookmarksGutterLayer.PaintMark(const ACanvas: IAtlasGutterCanvas; const AIcon: TRect;
  const AColors: TAtlasColors; ABack: TAtlasColor);
begin
  TAtlasBookmarksGutterPainter.PaintIcon(ACanvas, AIcon, AColors, ABack);
end;

function TAtlasBookmarksGutterLayer.TipText(const AFileName: string; ALine: Integer;
  out ATitle, AText: string): Boolean;
var
  mMarks: TArray<TAtlasBookmarkView>;
begin
  mMarks := FBookmarks.BookmarksAt(AFileName, ALine);
  TAtlasMarksTipTexts.Bookmarks(mMarks, ATitle, AText);
  Result := Length(mMarks) > 0;
end;

function TAtlasBookmarksGutterLayer.TipCode(const AFileName: string; ALine: Integer): Boolean;
begin
  Result := TAtlasMarksViewSettings.Current.BookmarksHoverPreview;
end;

end.
