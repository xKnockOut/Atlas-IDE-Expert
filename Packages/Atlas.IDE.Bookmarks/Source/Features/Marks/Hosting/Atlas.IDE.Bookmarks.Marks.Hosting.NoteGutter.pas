/// <summary>Persönliche Notizen in der Rinne als Schicht der gemeinsamen Zeichenschicht: das Symbol.</summary>
/// <remarks>
/// Persönliche Notizen in der Rinne (#545) als Schicht der gemeinsamen
/// Zeichenschicht TAtlasIdeGutterMarks (auch für die Lesezeichen #622):
/// - Symbol: kleines Notizblatt im Akzent, wenn an der Zeile eine Notiz steht
///   und der Zeileninhalt noch zum Anker passt (sonst wartet das Symbol auf die
///   nächste Verankerung).
/// Hier nur Zeichnen; den Tooltip liefert TAtlasMarksTipTexts, die Schicht der Rinne (Wiederfinden,
/// Abfrage, Einstellung) setzt die Shell aus IAtlasNotes und diesem Maler zusammen.</remarks>
unit Atlas.IDE.Bookmarks.Marks.Hosting.NoteGutter;

interface

uses
  System.Types,
  Vcl.Graphics,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette;

type
  TAtlasNotesGutterPainter = class
  public
    /// <summary>Symbol im Feld AIcon.</summary>
    class procedure PaintIcon(ACanvas: TCanvas; const AIcon: TRect; const AColors: TAtlasColors;
      ABack: TAtlasColor); static;
  end;

implementation

uses
  System.Math;

const
  // Umgeknickte Ecke ein Drittel der Breite, Textzeilen im Abstand eines Viertels der Höhe.
  cFoldShareOf = 3;
  cLineStepShareOf = 4;
  // Anteil der Akzentfarbe in Füllung und Rand (Rest Hintergrund).
  cSheetFillMix = 0.25;
  cSheetLineMix = 0.9;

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

end.
