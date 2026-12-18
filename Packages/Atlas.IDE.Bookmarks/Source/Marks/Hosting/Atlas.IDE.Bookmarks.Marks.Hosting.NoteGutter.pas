/// <summary>Persönliche Notizen in der Rinne als Schicht der gemeinsamen Zeichenschicht: Symbol und Tooltip.</summary>
/// <remarks>
/// Persönliche Notizen in der Rinne (#545) als Schicht der gemeinsamen
/// Zeichenschicht TAtlasIdeGutterMarks (auch für die Lesezeichen #622):
/// - Symbol: kleines Notizblatt im Akzent, wenn an der Zeile eine Notiz steht
///   und der Zeileninhalt noch zum Anker passt (sonst wartet das Symbol auf die
///   nächste Verankerung).
/// - Tooltip: „Notiz vom 15.10.2026“ und der Text, bei mehreren Notizen an der
///   Zeile alle untereinander.
/// Hier nur Zeichnen und Tooltip-Text; die Schicht der Rinne (Wiederfinden,
/// Abfrage, Einstellung) setzt die Shell aus Wurzel und diesem Maler zusammen.</remarks>
unit Atlas.IDE.Bookmarks.Marks.Hosting.NoteGutter;

interface

uses
  System.SysUtils,
  System.Types,
  Vcl.Graphics,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Bookmarks.Marks.Contract;

type
  TAtlasNotesGutterPainter = class
  public
    /// <summary>Symbol im Feld AIcon.</summary>
    class procedure PaintIcon(ACanvas: TCanvas; const AIcon: TRect; const AColors: TAtlasColors;
      ABack: TAtlasColor); static;
    /// <summary>Überschrift und Text des Tooltips für die Einträge einer Zeile.</summary>
    class procedure NotesTipText(const ANotes: TArray<TAtlasNoteView>; out ATitle, AText: string); static;
  end;

implementation

uses
  System.Math,
  System.DateUtils,
  Atlas.IDE.Bookmarks.Marks.Hosting.Texts;

const
  // Umgeknickte Ecke ein Drittel der Breite, Textzeilen im Abstand eines Viertels der Höhe.
  cFoldShareOf = 3;
  cLineStepShareOf = 4;
  // Anteil der Akzentfarbe in Füllung und Rand (Rest Hintergrund).
  cSheetFillMix = 0.25;
  cSheetLineMix = 0.9;

/// <summary>Zeile zur Erinnerung einer Notiz (#2553) mit Leerzeile davor; '' ohne Erinnerung.</summary>
function RemindLine(const ANote: TAtlasNoteView): string;
begin
  Result := '';
  if ANote.RemindText = '' then
  begin
    Exit;
  end;
  if ANote.Due then
  begin
    Result := #10#10 + TAtlasMarksViewTexts.Fmt(TAtlasMarksViewTextId.NotesTipDue, [ANote.RemindText]);
  end
  else
  begin
    Result := #10#10 + TAtlasMarksViewTexts.Fmt(TAtlasMarksViewTextId.NotesTipRemind, [ANote.RemindText]);
  end;
end;

{ TAtlasNotesGutterPainter }

class procedure TAtlasNotesGutterPainter.PaintIcon(ACanvas: TCanvas; const AIcon: TRect; const AColors: TAtlasColors;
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

class procedure TAtlasNotesGutterPainter.NotesTipText(const ANotes: TArray<TAtlasNoteView>;
  out ATitle, AText: string);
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
    ATitle := TAtlasMarksViewTexts.Fmt(TAtlasMarksViewTextId.NotesTipTitle,
      [DateToStr(TTimeZone.Local.ToLocalTime(mStamp), FormatSettings)]);
    AText := ANotes[0].Text + RemindLine(ANotes[0]);
    Exit;
  end;
  ATitle := TAtlasMarksViewTexts.Fmt(TAtlasMarksViewTextId.NotesTipMore, [Length(ANotes)]);
  SetLength(mTexts, Length(ANotes));
  for mIndex := 0 to High(ANotes) do
  begin
    mTexts[mIndex] := ANotes[mIndex].Text + RemindLine(ANotes[mIndex]);
  end;
  AText := string.Join(#10#10, mTexts);
end;

end.
