unit Atlas.IDE.Bookmarks.Marks.Hosting.NoteGutter;

// Persönliche Notizen in der Rinne (#545) als Schicht der gemeinsamen
// Zeichenschicht TAtlasIdeGutterMarks (auch für die Lesezeichen #622):
// - Symbol: kleines Notizblatt im Akzent, wenn an der Zeile eine Notiz steht
//   und der Zeileninhalt noch zum Anker passt (sonst wartet das Symbol auf die
//   nächste Verankerung).
// - Tooltip: „Notiz vom 15.10.2026“ und der Text, bei mehreren Notizen an der
//   Zeile alle untereinander.
// - Verankerung: neue Datei vorn bzw. nach einer Tipp-Pause über
//   TAtlasIdeNotes.Track, damit die Notizen eingefügten und gelöschten Zeilen
//   folgen.
// Abschaltbar über die Einstellung „Notizen“; Sicherung über
// TAtlasFeature.Notes (#493).

interface

uses
  System.SysUtils,
  System.Types,
  Vcl.Graphics,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Editor.Elements,
  Atlas.IDE.Bookmarks.Marks.NoteStore,
  Atlas.IDE.Foundation.GutterMarks;

type
  TAtlasIdeNotesGutter = class(TAtlasGutterLayer)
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
    /// <summary>Überschrift und Text des Tooltips für die Notizen einer Zeile.</summary>
    class procedure NotesTipText(const ANotes: TArray<TAtlasNote>; out ATitle, AText: string); static;
  end;

implementation

uses
  System.Math,
  System.DateUtils,
  Atlas.Plugin.Editor.LineAnchor,
  Atlas.IDE.Bookmarks.Marks.Hosting.Strings,
  Atlas.IDE.Bookmarks.Marks.Hosting.NoteService,
  Atlas.IDE.Foundation.Settings;

const
  // Umgeknickte Ecke ein Drittel der Breite, Textzeilen im Abstand eines Viertels der Höhe.
  cFoldShareOf = 3;
  cLineStepShareOf = 4;
  // Anteil der Akzentfarbe in Füllung und Rand (Rest Hintergrund).
  cSheetFillMix = 0.25;
  cSheetLineMix = 0.9;

{ TAtlasIdeNotesGutter }

function TAtlasIdeNotesGutter.Feature: TAtlasFeature;
begin
  Result := TAtlasFeature.Notes;
end;

function TAtlasIdeNotesGutter.Element: TAtlasDrawnElement;
begin
  Result := TAtlasDrawnElement.Notes;
end;

function TAtlasIdeNotesGutter.Wanted: Boolean;
begin
  Result := TAtlasIdeSettings.Current.Notes;
end;

procedure TAtlasIdeNotesGutter.Track(const AFileName, AText: string; AOpened: Boolean);
begin
  TAtlasIdeNotes.Track(AFileName, AText);
end;

function TAtlasIdeNotesGutter.HasMarks(const AFileName: string): Boolean;
begin
  Result := TAtlasIdeNotes.HasNotes(AFileName);
end;

function TAtlasIdeNotesGutter.MarkAt(const AFileName: string; ALine: Integer; const ALineText: string;
  AHasText: Boolean): Boolean;
var
  mNotes: TArray<TAtlasNote>;
begin
  mNotes := TAtlasIdeNotes.NotesAt(AFileName, ALine);
  // Nur, wenn die Zeile im Editor noch zum Anker passt; nach dem Tippen folgt die Verankerung.
  Result := (Length(mNotes) > 0) and
    (not AHasText or (TAtlasLineAnchors.Normalize(ALineText) = mNotes[0].Anchor.Text));
end;

procedure TAtlasIdeNotesGutter.PaintIcon(ACanvas: TCanvas; const AIcon: TRect; const AColors: TAtlasColors;
  ABack: TAtlasColor);
var
  mFold, mStep, Y: Integer;
begin
  // Notizblatt mit umgeknickter Ecke und zwei Textzeilen, im Akzent.
  mFold := Max(2, AIcon.Width div cFoldShareOf);
  ACanvas.Brush.Style := bsSolid;
  ACanvas.Brush.Color := TColor(TAtlasColorMath.Mix(AColors.Accent, ABack, cSheetFillMix));
  ACanvas.Pen.Color := TColor(TAtlasColorMath.Mix(AColors.Accent, ABack, cSheetLineMix));
  ACanvas.Pen.Width := 1;
  ACanvas.Polygon([Point(AIcon.Left, AIcon.Top), Point(AIcon.Right - mFold, AIcon.Top),
    Point(AIcon.Right, AIcon.Top + mFold), Point(AIcon.Right, AIcon.Bottom), Point(AIcon.Left, AIcon.Bottom)]);
  ACanvas.MoveTo(AIcon.Right - mFold, AIcon.Top);
  ACanvas.LineTo(AIcon.Right - mFold, AIcon.Top + mFold);
  ACanvas.LineTo(AIcon.Right, AIcon.Top + mFold);
  mStep := Max(2, AIcon.Height div cLineStepShareOf);
  Y := AIcon.Top + mFold + mStep - 1;
  while Y < AIcon.Bottom - 1 do
  begin
    ACanvas.MoveTo(AIcon.Left + 2, Y);
    ACanvas.LineTo(AIcon.Right - 1, Y);
    Inc(Y, mStep);
  end;
end;

function TAtlasIdeNotesGutter.TipText(const AFileName: string; ALine: Integer; out ATitle, AText: string): Boolean;
var
  mNotes: TArray<TAtlasNote>;
begin
  mNotes := TAtlasIdeNotes.NotesAt(AFileName, ALine);
  NotesTipText(mNotes, ATitle, AText);
  Result := Length(mNotes) > 0;
end;

class procedure TAtlasIdeNotesGutter.NotesTipText(const ANotes: TArray<TAtlasNote>; out ATitle, AText: string);
var
  mTexts: TArray<string>;
  mIndex: Integer;
  mStamp: TDateTime;
begin
  ATitle := '';
  AText := '';
  if Length(ANotes) = 0 then
  begin
    Exit;
  end;
  if Length(ANotes) = 1 then
  begin
    mStamp := ANotes[0].Changed;
    if mStamp = 0 then
    begin
      mStamp := ANotes[0].Created;
    end;
    ATitle := TAtlasBookmarksStrings.Fmt(TAtlasBookmarksTextId.NotesTipTitle,
      [DateToStr(TTimeZone.Local.ToLocalTime(mStamp), FormatSettings)]);
    AText := ANotes[0].Text;
    Exit;
  end;
  ATitle := TAtlasBookmarksStrings.Fmt(TAtlasBookmarksTextId.NotesTipMore, [Length(ANotes)]);
  SetLength(mTexts, Length(ANotes));
  for mIndex := 0 to High(ANotes) do
  begin
    mTexts[mIndex] := ANotes[mIndex].Text;
  end;
  AText := string.Join(#10#10, mTexts);
end;

end.
