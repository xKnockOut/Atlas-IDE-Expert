/// <summary>Schichten der gemeinsamen Rinne für persönliche Notizen und benannte Lesezeichen.</summary>
/// <remarks>
/// Schichten der gemeinsamen Rinne von Base (TAtlasIdeGutterMarks) für die
/// persönlichen Notizen (#545) und die benannten Lesezeichen (#622):
/// - Wiederfinden bzw. Verankern (neue Datei vorn, nach einer Tipp-Pause),
///   Abfrage und Ankervergleich über die Wurzel (TAtlasIdeNotes,
///   TAtlasIdeBookmarks),
/// - Symbol über die Maler im Hosting (TAtlasNotesGutterPainter,
///   TAtlasBookmarksGutterPainter), Tooltip über TAtlasMarksTipTexts.
/// - Codevorschau im Tooltip (#2560), abschaltbar über bookmarks.hoverPreview.
/// Abschaltbar über notes.enabled bzw. bookmarks.named; Sicherung über
/// TAtlasFeature.Notes bzw. TAtlasFeature.Bookmarks (#493).</remarks>
unit Atlas.IDE.Bookmarks.Shell.GutterLayers;

interface

uses
  System.Types,
  Vcl.Graphics,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Editor.Elements,
  Atlas.IDE.Base.Platform.GutterMarks;

type
  TAtlasNotesGutterLayer = class(TAtlasGutterLayer)
  public
    function Feature: TAtlasFeature; override;
    function Element: TAtlasDrawnElement; override;
    function Wanted: Boolean; override;
    procedure Track(const AFileName, AText: string; AOpened: Boolean); override;
    function HasMarks(const AFileName: string): Boolean; override;
    function MarkAt(const AFileName: string; ALine: Integer; const ALineText: string;
      AHasText: Boolean): Boolean; override;
    procedure PaintIcon(ACanvas: TCanvas; const AIcon: TRect; const AColors: TAtlasColors;
      ABack: TAtlasColor); override;
    function TipText(const AFileName: string; ALine: Integer; out ATitle, AText: string): Boolean; override;
    function TipCode(const AFileName: string; ALine: Integer): Boolean; override;
  end;

  TAtlasBookmarksGutterLayer = class(TAtlasGutterLayer)
  public
    function Feature: TAtlasFeature; override;
    function Element: TAtlasDrawnElement; override;
    function Wanted: Boolean; override;
    procedure Track(const AFileName, AText: string; AOpened: Boolean); override;
    function HasMarks(const AFileName: string): Boolean; override;
    function MarkAt(const AFileName: string; ALine: Integer; const ALineText: string;
      AHasText: Boolean): Boolean; override;
    procedure PaintIcon(ACanvas: TCanvas; const AIcon: TRect; const AColors: TAtlasColors;
      ABack: TAtlasColor); override;
    function TipText(const AFileName: string; ALine: Integer; out ATitle, AText: string): Boolean; override;
    function TipCode(const AFileName: string; ALine: Integer): Boolean; override;
  end;

implementation

uses
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Bookmarks.Marks.Contract,
  Atlas.IDE.Bookmarks.Marks.Hosting.Settings,
  Atlas.IDE.Bookmarks.Marks.NoteService,
  Atlas.IDE.Bookmarks.Marks.Service,
  Atlas.IDE.Bookmarks.Marks.Hosting.NoteGutter,
  Atlas.IDE.Bookmarks.Marks.Hosting.TipTexts,
  Atlas.IDE.Bookmarks.Marks.Hosting.Gutter;

{ TAtlasNotesGutterLayer }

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
  TAtlasIdeNotes.Track(AFileName, AText);
end;

function TAtlasNotesGutterLayer.HasMarks(const AFileName: string): Boolean;
begin
  Result := TAtlasIdeNotes.HasNotes(AFileName);
end;

function TAtlasNotesGutterLayer.MarkAt(const AFileName: string; ALine: Integer; const ALineText: string;
  AHasText: Boolean): Boolean;
begin
  Result := TAtlasIdeNotes.MarkAt(AFileName, ALine, ALineText, AHasText);
end;

procedure TAtlasNotesGutterLayer.PaintIcon(ACanvas: TCanvas; const AIcon: TRect; const AColors: TAtlasColors;
  ABack: TAtlasColor);
begin
  TAtlasNotesGutterPainter.PaintIcon(ACanvas, AIcon, AColors, ABack);
end;

function TAtlasNotesGutterLayer.TipText(const AFileName: string; ALine: Integer; out ATitle, AText: string): Boolean;
var
  mNotes: TArray<TAtlasNoteView>;
begin
  mNotes := TAtlasIdeNotes.NotesAt(AFileName, ALine);
  TAtlasMarksTipTexts.Notes(mNotes, ATitle, AText);
  Result := Length(mNotes) > 0;
end;

function TAtlasNotesGutterLayer.TipCode(const AFileName: string; ALine: Integer): Boolean;
begin
  Result := TAtlasMarksViewSettings.Current.BookmarksHoverPreview;
end;

{ TAtlasBookmarksGutterLayer }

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
  TAtlasIdeBookmarks.Track(AFileName, AText);
end;

function TAtlasBookmarksGutterLayer.HasMarks(const AFileName: string): Boolean;
begin
  Result := TAtlasIdeBookmarks.HasBookmarks(AFileName);
end;

function TAtlasBookmarksGutterLayer.MarkAt(const AFileName: string; ALine: Integer; const ALineText: string;
  AHasText: Boolean): Boolean;
begin
  Result := TAtlasIdeBookmarks.MarkAt(AFileName, ALine, ALineText, AHasText);
end;

procedure TAtlasBookmarksGutterLayer.PaintIcon(ACanvas: TCanvas; const AIcon: TRect; const AColors: TAtlasColors;
  ABack: TAtlasColor);
begin
  TAtlasBookmarksGutterPainter.PaintIcon(ACanvas, AIcon, AColors, ABack);
end;

function TAtlasBookmarksGutterLayer.TipText(const AFileName: string; ALine: Integer;
  out ATitle, AText: string): Boolean;
var
  mMarks: TArray<TAtlasBookmarkView>;
begin
  mMarks := TAtlasIdeBookmarks.BookmarksAt(AFileName, ALine);
  TAtlasMarksTipTexts.Bookmarks(mMarks, ATitle, AText);
  Result := Length(mMarks) > 0;
end;

function TAtlasBookmarksGutterLayer.TipCode(const AFileName: string; ALine: Integer): Boolean;
begin
  Result := TAtlasMarksViewSettings.Current.BookmarksHoverPreview;
end;

end.
