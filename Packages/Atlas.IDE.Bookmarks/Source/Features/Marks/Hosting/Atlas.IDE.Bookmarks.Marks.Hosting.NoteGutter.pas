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
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.ToolsApi.Editor.Contract.GutterLayer;

type
  TAtlasNotesGutterPainter = class
  public
    /// <summary>Symbol im Feld AIcon.</summary>
    class procedure PaintIcon(const ACanvas: IAtlasGutterCanvas; const AIcon: TRect; const AColors: TAtlasColors;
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

class procedure TAtlasNotesGutterPainter.PaintIcon(const ACanvas: IAtlasGutterCanvas; const AIcon: TRect;
  const AColors: TAtlasColors; ABack: TAtlasColor);
var
  mFold, mStep, mLineTop: Integer;
  mLine: TAtlasColor;
begin
  // Notizblatt mit umgeknickter Ecke und zwei Textzeilen, im Akzent.
  mFold := Max(2, AIcon.Width div cFoldShareOf);
  mLine := TAtlasColorMath.Mix(AColors.Accent, ABack, cSheetLineMix);
  ACanvas.Area(TArray<TPoint>.Create(TPoint.Create(AIcon.Left, AIcon.Top),
    TPoint.Create(AIcon.Right - mFold, AIcon.Top), TPoint.Create(AIcon.Right, AIcon.Top + mFold),
    TPoint.Create(AIcon.Right, AIcon.Bottom), TPoint.Create(AIcon.Left, AIcon.Bottom)),
    TAtlasColorMath.Mix(AColors.Accent, ABack, cSheetFillMix), mLine);
  ACanvas.Lines(TArray<TPoint>.Create(TPoint.Create(AIcon.Right - mFold, AIcon.Top),
    TPoint.Create(AIcon.Right - mFold, AIcon.Top + mFold), TPoint.Create(AIcon.Right, AIcon.Top + mFold)), mLine);
  mStep := Max(2, AIcon.Height div cLineStepShareOf);
  mLineTop := AIcon.Top + mFold + mStep - 1;
  while mLineTop < AIcon.Bottom - 1 do
  begin
    ACanvas.Lines(TArray<TPoint>.Create(TPoint.Create(AIcon.Left + 2, mLineTop),
      TPoint.Create(AIcon.Right - 1, mLineTop)), mLine);
    Inc(mLineTop, mStep);
  end;
end;

end.
