/// <summary>Symbole der Atlas-Leisten in Editor (#1101) und Formular-Designer (#1442) als Vektorgrafik im Feld von
/// 16 × 16 Einheiten, ohne VCL und OTA.</summary>
/// <remarks>
/// Atlas-Leisten in Editor (#1101) und Formular-Designer (#1442), Symbole als
/// Vektorgrafik ohne VCL und OTA: Jedes Symbol besteht aus
/// Linienzügen und gefüllten Flächen in einem Feld von 16 × 16 Einheiten (wie viewBox 0 0 16 16 in SVG). Die Oberfläche
/// skaliert sie auf die DPI des Editors und zeichnet sie geglättet in Schrift-
/// bzw. Akzentfarbe des IDE-Themas; Bögen und Kreise sind hier schon in kurze
/// Strecken zerlegt. Letter hat keine Form (die Oberfläche zeichnet den ersten
/// Buchstaben der Beschriftung).
/// </remarks>
unit Atlas.Plugin.Toolbar.Glyphs;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Toolbar.Icons;

type
  TAtlasGlyphPoint = record
    X: Single;
    Y: Single;
  end;

  TAtlasGlyphShape = record
    Points: TArray<TAtlasGlyphPoint>;
    /// <summary>Linienzug schließen (Umriss).</summary>
    Closed: Boolean;
    /// <summary>Fläche füllen statt Linie ziehen.</summary>
    Filled: Boolean;
  end;

  TAtlasGlyphs = class
  public const
    /// <summary>Kantenlänge des Felds in Einheiten.</summary>
    cSize = 16;
    /// <summary>Linienbreite in Einheiten.</summary>
    cStrokeWidth = 1.4;
  public
    /// <summary>Linienzüge und Flächen des Symbols AIcon; Letter hat keine Form.</summary>
    class function Shapes(AIcon: TAtlasToolbarIcon): TArray<TAtlasGlyphShape>; static;
  end;

implementation

uses
  System.Math;

function P(AX, AY: Single): TAtlasGlyphPoint;
begin
  Result.X := AX;
  Result.Y := AY;
end;

function Stroke(const APoints: array of TAtlasGlyphPoint): TAtlasGlyphShape;
var
  mIndex: Integer;
begin
  SetLength(Result.Points, Length(APoints));
  for mIndex := 0 to High(APoints) do
  begin
    Result.Points[mIndex] := APoints[mIndex];
  end;
  Result.Closed := False;
  Result.Filled := False;
end;

function Outline(const APoints: array of TAtlasGlyphPoint): TAtlasGlyphShape;
begin
  Result := Stroke(APoints);
  Result.Closed := True;
end;

function Fill(const APoints: array of TAtlasGlyphPoint): TAtlasGlyphShape;
begin
  Result := Stroke(APoints);
  Result.Closed := True;
  Result.Filled := True;
end;

/// <summary>Punkte eines Bogens um CX/CY mit Radius R von AFrom bis ATo Grad (Bildschirmrichtung, 0 = rechts,
/// 90 = unten), ohne den Anfangspunkt.</summary>
function ArcPoints(ACX, ACY, AR, AFrom, ATo: Single; ASteps: Integer): TArray<TAtlasGlyphPoint>;
var
  mIndex: Integer;
  mAngle: Single;
begin
  SetLength(Result, ASteps);
  for mIndex := 1 to ASteps do
  begin
    mAngle := DegToRad(AFrom + (ATo - AFrom) * mIndex / ASteps);
    Result[mIndex - 1] := P(ACX + AR * Cos(mAngle), ACY + AR * Sin(mAngle));
  end;
end;

function Circle(ACX, ACY, AR: Single; AFilled: Boolean): TAtlasGlyphShape;
const
  cFullTurn = 360;
  /// <summary>Strecken je Kreis; bei 16 Einheiten Kantenlänge glatt genug.</summary>
  cSteps = 24;
begin
  Result.Points := ArcPoints(ACX, ACY, AR, 0, cFullTurn, cSteps);
  Result.Closed := True;
  Result.Filled := AFilled;
end;

/// <summary>Kreisumriss (nicht gefüllt); nur Zahlen als Argumente, damit die Glyphen reine Punktdaten bleiben.
/// </summary>
function Ring(ACX, ACY, AR: Single): TAtlasGlyphShape;
begin
  Result := Circle(ACX, ACY, AR, False);
end;

/// <summary>Gefüllter Kreis; nur Zahlen als Argumente wie Ring.</summary>
function Disc(ACX, ACY, AR: Single): TAtlasGlyphShape;
begin
  Result := Circle(ACX, ACY, AR, True);
end;

/// <summary>Punkt auf der Strecke von AFrom nach ATo beim Anteil AT (0 = AFrom, 1 = ATo).</summary>
function Lerp(const AFrom, ATo: TAtlasGlyphPoint; AT: Single): TAtlasGlyphPoint;
begin
  Result := P(AFrom.X + (ATo.X - AFrom.X) * AT, AFrom.Y + (ATo.Y - AFrom.Y) * AT);
end;

/// <summary>Punkt einer Bézierkurve mit Start, Stützpunkten und Ende AControl beim Anteil AT (de Casteljau: so
/// lange zwischen benachbarten Punkten teilen, bis einer übrig ist).</summary>
function Bezier(const AControl: array of TAtlasGlyphPoint; AT: Single): TAtlasGlyphPoint;
var
  mPoints: TArray<TAtlasGlyphPoint>;
  mLevel, mIndex: Integer;
begin
  SetLength(mPoints, Length(AControl));
  for mIndex := 0 to High(AControl) do
  begin
    mPoints[mIndex] := AControl[mIndex];
  end;
  for mLevel := High(mPoints) downto 1 do
  begin
    for mIndex := 0 to mLevel - 1 do
    begin
      mPoints[mIndex] := Lerp(mPoints[mIndex], mPoints[mIndex + 1], AT);
    end;
  end;
  Result := mPoints[0];
end;

/// <summary>Umriss eines Auges (SVG-Pfad "M1.5 8s2.4-4.5 6.5-4.5S14.5 8 14.5 8 12.1 12.5 8 12.5 1.5 8 1.5
/// 8Z"): vier kubische Bögen, je acht Strecken.</summary>
function EyeOutline: TAtlasGlyphShape;
const
  // Je Bogen Start, zwei Stützpunkte, Ende.
  cArcs: array[0..3, 0..3, 0..1] of Single = (
    ((1.5, 8), (1.5, 8), (3.9, 3.5), (8, 3.5)),
    ((8, 3.5), (12.1, 3.5), (14.5, 8), (14.5, 8)),
    ((14.5, 8), (14.5, 8), (12.1, 12.5), (8, 12.5)),
    ((8, 12.5), (3.9, 12.5), (1.5, 8), (1.5, 8)));
  cSteps = 8;
var
  mPoints: TArray<TAtlasGlyphPoint>;
  mArc, mStep: Integer;
  mControl: array[0..3] of TAtlasGlyphPoint;
begin
  mPoints := nil;
  for mArc := 0 to High(cArcs) do
  begin
    for mStep := 0 to High(mControl) do
    begin
      mControl[mStep] := P(cArcs[mArc, mStep, 0], cArcs[mArc, mStep, 1]);
    end;
    for mStep := 0 to cSteps - 1 do
    begin
      mPoints := mPoints + [Bezier(mControl, mStep / cSteps)];
    end;
  end;
  Result.Points := mPoints;
  Result.Closed := True;
  Result.Filled := False;
end;

/// <summary>Umriss eines Zahnrads um CX/CY mit ATeeth Zähnen: Kopf auf AOuter, Fuß auf AInner, Zahn und Lücke etwa
/// gleich breit. Je Zahn vier Punkte (Fuß, Flanke hinauf, Kopf, Flanke hinab).</summary>
function GearOutline(ACX, ACY, AOuter, AInner: Single; ATeeth: Integer): TAtlasGlyphShape;
const
  // Lage der vier Punkte je Zahn als Anteil eines Zahnschritts (Zahn und Lücke): Der Schritt beginnt ein Viertel
  // vor der Zahnmitte am Fuß, die Flanke steigt bis cFlankUp, fällt ab cFlankDown, ab cGapStart folgt die Lücke.
  cToothStart = 0.25;
  cFlankUp = 0.12;
  cFlankDown = 0.38;
  cGapStart = 0.5;
var
  mPoints: TArray<TAtlasGlyphPoint>;
  mTooth: Integer;
  mStep, mStart: Single;

  procedure Add(AAngle, ARadius: Single);
  begin
    mPoints := mPoints + [P(ACX + ARadius * Cos(AAngle), ACY + ARadius * Sin(AAngle))];
  end;

begin
  mPoints := nil;
  mStep := 2 * Pi / ATeeth;
  for mTooth := 0 to ATeeth - 1 do
  begin
    mStart := (mTooth - cToothStart) * mStep;
    Add(mStart, AInner);
    Add(mStart + mStep * cFlankUp, AOuter);
    Add(mStart + mStep * cFlankDown, AOuter);
    Add(mStart + mStep * cGapStart, AInner);
  end;
  Result.Points := mPoints;
  Result.Closed := True;
  Result.Filled := False;
end;

/// <summary>Punkte als dynamisches Array, um Strecken und Bögen mit Join zu verbinden.</summary>
function Points(const APoints: array of TAtlasGlyphPoint): TArray<TAtlasGlyphPoint>;
var
  mIndex: Integer;
begin
  SetLength(Result, Length(APoints));
  for mIndex := 0 to High(APoints) do
  begin
    Result[mIndex] := APoints[mIndex];
  end;
end;

/// <summary>Teilstücke (Points, ArcPoints) der Reihe nach zu einem Linienzug.</summary>
function Join(const AParts: array of TArray<TAtlasGlyphPoint>): TArray<TAtlasGlyphPoint>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to High(AParts) do
  begin
    Result := Result + AParts[mIndex];
  end;
end;

function Shape(const APoints: TArray<TAtlasGlyphPoint>; AClosed, AFilled: Boolean): TAtlasGlyphShape;
begin
  Result.Points := APoints;
  Result.Closed := AClosed;
  Result.Filled := AFilled;
end;

/// <summary>Blatt mit Eselsohr (Rahmen der Abschnittssymbole).</summary>
function Sheet: TAtlasGlyphShape;
begin
  Result := Outline([P(3.5, 1.5), P(9.5, 1.5), P(12.5, 4.5), P(12.5, 14.5), P(3.5, 14.5)]);
end;

/// <summary>Formen der Symbole für Abschnitte und Verlauf; nil für andere.</summary>
function SectionShapes(AIcon: TAtlasToolbarIcon): TArray<TAtlasGlyphShape>;
begin
  case AIcon of
    TAtlasToolbarIcon.InterfacePart:
      // Obere Hälfte gefüllt: der Kopf der Unit.
      Result := [Sheet, Fill([P(3.5, 1.5), P(9.5, 1.5), P(12.5, 4.5), P(12.5, 8), P(3.5, 8)]),
        Stroke([P(5.5, 10.5), P(10.5, 10.5)]), Stroke([P(5.5, 12.5), P(9, 12.5)])];
    TAtlasToolbarIcon.ImplementationPart:
      // Untere Hälfte gefüllt.
      Result := [Sheet, Fill([P(3.5, 8), P(12.5, 8), P(12.5, 14.5), P(3.5, 14.5)]),
        Stroke([P(5.5, 4), P(9, 4)]), Stroke([P(5.5, 6), P(10.5, 6)])];
    TAtlasToolbarIcon.UsesClause:
      Result := [Sheet, Stroke([P(5.5, 5.5), P(10.5, 5.5)]), Stroke([P(5.5, 8), P(10.5, 8)]),
        Stroke([P(5.5, 10.5), P(8.5, 10.5)]), Disc(12.5, 12.5, 2.2)];
    TAtlasToolbarIcon.Initialization_:
      Result := [Sheet, Fill([P(6.5, 8.5), P(9.5, 10.5), P(6.5, 12.5)])];
    TAtlasToolbarIcon.Return:
      Result := [Shape(Join([Points([P(13, 3.5), P(13, 7.5)]), ArcPoints(10.5, 7.5, 2.5, 0, 90, 6),
        Points([P(3.5, 10)])]), False, False), Stroke([P(6.5, 7), P(3.5, 10), P(6.5, 13)])];
    TAtlasToolbarIcon.Back:
      Result := [Stroke([P(10, 3.5), P(5.5, 8), P(10, 12.5)])];
    TAtlasToolbarIcon.Forward:
      Result := [Stroke([P(6, 3.5), P(10.5, 8), P(6, 12.5)])];
    TAtlasToolbarIcon.Toggle:
      Result := [Stroke([P(5, 2.5), P(5, 11.5)]), Stroke([P(2.5, 9), P(5, 11.5), P(7.5, 9)]),
        Stroke([P(11, 13.5), P(11, 4.5)]), Stroke([P(8.5, 7), P(11, 4.5), P(13.5, 7)])];
  else
    Result := nil;
  end;
end;

/// <summary>Formen der Symbole für Werkzeuge; nil für andere.</summary>
function ToolShapes(AIcon: TAtlasToolbarIcon): TArray<TAtlasGlyphShape>;
begin
  case AIcon of
    TAtlasToolbarIcon.TestUnit:
      // Kolben.
      Result := [Stroke([P(6, 1.5), P(6, 6), P(2.5, 13), P(2.6, 14), P(3.4, 14.5), P(12.6, 14.5), P(13.4, 14),
        P(13.5, 13), P(10, 6), P(10, 1.5)]), Stroke([P(5, 1.5), P(11, 1.5)]), Stroke([P(4.4, 10.5), P(11.6, 10.5)])];
    TAtlasToolbarIcon.UnitSearch:
      Result := [Ring(7, 7, 4.5), Stroke([P(10.4, 10.4), P(14, 14)]), Stroke([P(5.5, 5.5), P(8.5, 5.5)]),
        Stroke([P(5.5, 7.5), P(8.5, 7.5)])];
    TAtlasToolbarIcon.FindMethod:
      Result := [Stroke([P(2.5, 4), P(8.5, 4)]), Stroke([P(2.5, 7), P(6.5, 7)]), Stroke([P(2.5, 10), P(7.5, 10)]),
        Ring(11.5, 9.5, 2.5), Stroke([P(13.3, 11.3), P(15, 13)])];
    TAtlasToolbarIcon.QuickOpen:
      Result := [Stroke([P(1.5, 4.5), P(1.5, 12.5), P(12.5, 12.5), P(14.5, 6.5), P(3.5, 6.5), P(1.5, 12.5)]),
        Stroke([P(1.5, 4.5), P(1.5, 3.5), P(5.5, 3.5), P(6.5, 4.5), P(11.5, 4.5), P(11.5, 6.5)])];
    TAtlasToolbarIcon.CodeActions:
      // Glühbirne: Bogen über dem Sockel.
      Result := [Shape(Join([Points([P(5.5, 10.5)]), ArcPoints(8, 6.758, 4.5, 123.75, 416.25, 20),
        Points([P(10.5, 12), P(5.5, 12)])]), True, False), Stroke([P(6, 14), P(10, 14)])];
    TAtlasToolbarIcon.Format:
      Result := [Stroke([P(2, 3.5), P(14, 3.5)]), Stroke([P(5, 6.5), P(14, 6.5)]), Stroke([P(5, 9.5), P(14, 9.5)]),
        Stroke([P(2, 12.5), P(14, 12.5)])];
    TAtlasToolbarIcon.Problems:
      // Schild mit Haken.
      Result := [Outline([P(8, 1.5), P(13.5, 3.5), P(13.5, 7.5), P(13.2, 10.2), P(11.5, 12.6), P(8, 14.5),
        P(4.5, 12.6), P(2.8, 10.2), P(2.5, 7.5), P(2.5, 3.5)]), Stroke([P(5.5, 8), P(7.5, 10), P(10.5, 6.5)])];
    TAtlasToolbarIcon.Outline:
      Result := [Stroke([P(2.5, 3), P(5.5, 3)]), Stroke([P(4, 3), P(4, 12.5), P(6, 12.5)]), Stroke([P(4, 8), P(6, 8)]),
        Stroke([P(8, 3), P(13.5, 3)]), Stroke([P(8, 8), P(13.5, 8)]), Stroke([P(8, 12.5), P(13.5, 12.5)])];
    TAtlasToolbarIcon.Palette:
      Result := [Outline([P(3, 3), P(13, 3), P(14.5, 4.5), P(14.5, 11.5), P(13, 13), P(3, 13), P(1.5, 11.5),
        P(1.5, 4.5)]), Stroke([P(4, 6.5), P(6, 8), P(4, 9.5)]), Stroke([P(7.5, 10), P(11.5, 10)])];
    TAtlasToolbarIcon.More:
      Result := [Stroke([P(4, 4.5), P(7.5, 8), P(4, 11.5)]), Stroke([P(8.5, 4.5), P(12, 8), P(8.5, 11.5)])];
    TAtlasToolbarIcon.Gear:
      // Zahnkranz mit Loch; früher Kreis mit acht Strahlen, das sah aus wie eine Sonne.
      Result := [GearOutline(8, 8, 6.8, 5, 8), Ring(8, 8, 2.2)];
  else
    Result := nil;
  end;
end;

/// <summary>Formen der eigenen Knöpfe der Designer-Leiste (#605 bis #612); nil für andere.</summary>
function ToolButtonShapes(AIcon: TAtlasToolbarIcon): TArray<TAtlasGlyphShape>;
begin
  case AIcon of
    TAtlasToolbarIcon.MeasureDistances:
      // Maßlinie mit Pfeilen zwischen zwei Kanten.
      Result := [Stroke([P(1.5, 4), P(1.5, 12)]), Stroke([P(14.5, 4), P(14.5, 12)]), Stroke([P(2, 8), P(14, 8)]),
        Stroke([P(4.5, 5.5), P(2, 8), P(4.5, 10.5)]), Stroke([P(11.5, 5.5), P(14, 8), P(11.5, 10.5)])];
    TAtlasToolbarIcon.ResizePreview:
      // Fenster mit Ziehgriff nach rechts unten.
      Result := [Outline([P(1.5, 1.5), P(10, 1.5), P(10, 10), P(1.5, 10)]), Stroke([P(8, 8), P(14.5, 14.5)]),
        Stroke([P(10.5, 14.5), P(14.5, 14.5), P(14.5, 10.5)])];
    TAtlasToolbarIcon.ScalePreview:
      // Kleines und großes Fenster übereinander.
      Result := [Outline([P(1.5, 8), P(7, 8), P(7, 13.5), P(1.5, 13.5)]),
        Outline([P(5, 1.5), P(14.5, 1.5), P(14.5, 11), P(9, 11)]), Stroke([P(5, 1.5), P(5, 6)])];
    TAtlasToolbarIcon.NameSuggest:
      // Namensschild.
      Result := [Outline([P(1.5, 4), P(10, 4), P(14.5, 8), P(10, 12), P(1.5, 12)]),
        Shape([P(9, 7), P(11, 7), P(11, 9), P(9, 9)], True, True)];
    TAtlasToolbarIcon.Structure:
      // Baum: Wurzel oben links, zwei Zweige mit je einem Eintrag.
      Result := [Shape([P(1.5, 1.5), P(5, 1.5), P(5, 4.5), P(1.5, 4.5)], True, True),
        Stroke([P(3.25, 4.5), P(3.25, 12.5), P(7, 12.5)]), Stroke([P(3.25, 8), P(7, 8)]),
        Outline([P(7, 6.5), P(14.5, 6.5), P(14.5, 9.5), P(7, 9.5)]),
        Outline([P(7, 11), P(14.5, 11), P(14.5, 14), P(7, 14)])];
    TAtlasToolbarIcon.DataBindings:
      // Drei verbundene Knoten: Steuerelement, DataSource, DataSet.
      Result := [Outline([P(1.5, 1.5), P(6, 1.5), P(6, 6), P(1.5, 6)]),
        Outline([P(10, 10), P(14.5, 10), P(14.5, 14.5), P(10, 14.5)]), Stroke([P(6, 6), P(10, 10)]),
        Shape([P(11, 2), P(14, 2), P(14, 5), P(11, 5)], True, True), Stroke([P(6, 3.5), P(11, 3.5)])];
    TAtlasToolbarIcon.ExtractFrame:
      // Rahmen, aus dem ein Teil herausgezogen wird.
      Result := [Outline([P(1.5, 1.5), P(10.5, 1.5), P(10.5, 10.5), P(1.5, 10.5)]),
        Shape([P(7, 7), P(14.5, 7), P(14.5, 14.5), P(7, 14.5)], True, True)];
    TAtlasToolbarIcon.EventMap:
      // Blitz.
      Result := [Outline([P(9.5, 1.5), P(3.5, 9), P(7.5, 9), P(6.5, 14.5), P(12.5, 6.5), P(8.5, 6.5)])];
    TAtlasToolbarIcon.DesignerUndo:
      // Pfeil, der von rechts unten im Bogen nach links zurückläuft, Spitze nach unten.
      Result := [Stroke([P(13, 13.5), P(13, 9.5), P(12.8, 8), P(12, 6.6), P(10.9, 5.5), P(9.5, 4.7), P(8, 4.5),
        P(6.5, 4.7), P(5.1, 5.5), P(4, 6.6), P(3.2, 8), P(3, 9.5)]),
        Stroke([P(1, 7.5), P(3, 9.5), P(5, 7.5)])];
  else
    Result := nil;
  end;
end;

/// <summary>Formen der Symbole der Designer-Leiste (#1442): Strichsymbole (viewBox 0 0 16
/// 16); nil für andere.</summary>
function DesignerShapes(AIcon: TAtlasToolbarIcon): TArray<TAtlasGlyphShape>;
begin
  case AIcon of
    TAtlasToolbarIcon.ComponentSearch:
      // Lupe.
      Result := [Ring(7, 7, 4.5), Stroke([P(10.5, 10.5), P(14, 14)])];
    TAtlasToolbarIcon.NonVisual:
      // Auge.
      Result := [EyeOutline, Ring(8, 8, 2)];
    TAtlasToolbarIcon.NonVisualHidden:
      // Durchgestrichenes Auge: Die IDE blendet die nichtvisuellen Komponenten aus.
      Result := [EyeOutline, Ring(8, 8, 2), Stroke([P(2.5, 13.5), P(13.5, 2.5)])];
    TAtlasToolbarIcon.SelectParent:
      // Pfeil nach oben.
      Result := [Stroke([P(8, 13), P(8, 4)]), Stroke([P(4.5, 7.5), P(8, 4), P(11.5, 7.5)])];
    TAtlasToolbarIcon.TabOrder:
      // Pfeil nach rechts oben, nach links unten.
      Result := [Stroke([P(2, 5), P(11, 5)]), Stroke([P(8, 2), P(11, 5), P(8, 8)]), Stroke([P(14, 11), P(5, 11)]),
        Stroke([P(8, 8), P(5, 11), P(8, 14)])];
    TAtlasToolbarIcon.AlignControls:
      // Linke Kante mit zwei bündigen Balken.
      Result := [Stroke([P(2, 2), P(2, 14)]), Outline([P(5, 4), P(13, 4), P(13, 7), P(5, 7)]),
        Outline([P(5, 9), P(10, 9), P(10, 12), P(5, 12)])];
    TAtlasToolbarIcon.SelectSimilar:
      // Drei gleiche Kästchen, das erste gewählt (gefüllt).
      Result := [Shape([P(1.5, 6), P(5, 6), P(5, 9.5), P(1.5, 9.5)], True, True),
        Outline([P(6.25, 6), P(9.75, 6), P(9.75, 9.5), P(6.25, 9.5)]),
        Outline([P(11, 6), P(14.5, 6), P(14.5, 9.5), P(11, 9.5)])];
    TAtlasToolbarIcon.Arrange:
      // Zwei gleich breite Kästchen untereinander, darüber ein Doppelpfeil für die Breite.
      Result := [Stroke([P(2, 3), P(14, 3)]), Stroke([P(4, 1.5), P(2, 3), P(4, 4.5)]),
        Stroke([P(12, 1.5), P(14, 3), P(12, 4.5)]), Outline([P(2, 6.5), P(14, 6.5), P(14, 9.5), P(2, 9.5)]),
        Outline([P(2, 11.5), P(14, 11.5), P(14, 14.5), P(2, 14.5)])];
    TAtlasToolbarIcon.GapHandles:
      // Zwei Kästchen, dazwischen ein Doppelpfeil für den Abstand.
      Result := [Outline([P(1.5, 4), P(4.5, 4), P(4.5, 12), P(1.5, 12)]),
        Outline([P(11.5, 4), P(14.5, 4), P(14.5, 12), P(11.5, 12)]), Stroke([P(6, 8), P(10, 8)]),
        Stroke([P(7.5, 6.5), P(6, 8), P(7.5, 9.5)]), Stroke([P(8.5, 6.5), P(10, 8), P(8.5, 9.5)])];
    TAtlasToolbarIcon.MultiResize:
      // Zwei Kästchen untereinander mit gefülltem Griff rechts, daneben ein Pfeil nach rechts.
      Result := [Outline([P(1.5, 2.5), P(9, 2.5), P(9, 6.5), P(1.5, 6.5)]),
        Outline([P(1.5, 9.5), P(9, 9.5), P(9, 13.5), P(1.5, 13.5)]),
        Shape([P(8, 3.5), P(10, 3.5), P(10, 5.5), P(8, 5.5)], True, True),
        Shape([P(8, 10.5), P(10, 10.5), P(10, 12.5), P(8, 12.5)], True, True), Stroke([P(11.5, 8), P(14.5, 8)]),
        Stroke([P(13, 6.5), P(14.5, 8), P(13, 9.5)])];
    TAtlasToolbarIcon.SelectionBar:
      // Leiste mit drei Knöpfen über zwei markierten Kästchen.
      Result := [Outline([P(1.5, 1.5), P(14.5, 1.5), P(14.5, 5.5), P(1.5, 5.5)]),
        Shape([P(3, 2.75), P(5, 2.75), P(5, 4.25), P(3, 4.25)], True, True),
        Shape([P(7, 2.75), P(9, 2.75), P(9, 4.25), P(7, 4.25)], True, True),
        Outline([P(1.5, 8.5), P(7, 8.5), P(7, 14.5), P(1.5, 14.5)]),
        Outline([P(9, 8.5), P(14.5, 8.5), P(14.5, 14.5), P(9, 14.5)])];
    TAtlasToolbarIcon.Magnifier:
      // Lupe: Glas mit Pixelkreuz, Griff nach rechts unten.
      Result := [Ring(6.5, 6.5, 4.5), Stroke([P(6.5, 4.5), P(6.5, 8.5)]), Stroke([P(4.5, 6.5), P(8.5, 6.5)]),
        Stroke([P(9.75, 9.75), P(14, 14)])];
    TAtlasToolbarIcon.PropertySearch:
      // Gleichheitszeichen (Eigenschaft = Wert) mit Lupe.
      Result := [Stroke([P(2, 4.5), P(8, 4.5)]), Stroke([P(2, 7.5), P(8, 7.5)]), Ring(10.5, 10, 2.5),
        Stroke([P(12.3, 11.8), P(14.5, 14)])];
    TAtlasToolbarIcon.Usages:
      // Kästchen (Komponente), Pfeil nach rechts auf drei Codezeilen.
      Result := [Outline([P(1.5, 5.5), P(5.5, 5.5), P(5.5, 10.5), P(1.5, 10.5)]), Stroke([P(6.5, 8), P(8.5, 8)]),
        Stroke([P(7.5, 7), P(8.5, 8), P(7.5, 9)]), Stroke([P(10, 4), P(14.5, 4)]), Stroke([P(10, 8), P(14.5, 8)]),
        Stroke([P(10, 12), P(14.5, 12)])];
  else
    Result := ToolButtonShapes(AIcon);
  end;
end;

{ TAtlasGlyphs }

class function TAtlasGlyphs.Shapes(AIcon: TAtlasToolbarIcon): TArray<TAtlasGlyphShape>;
begin
  Result := SectionShapes(AIcon);
  if Result = nil then
  begin
    Result := ToolShapes(AIcon);
  end;
  if Result = nil then
  begin
    Result := DesignerShapes(AIcon);
  end;
end;

end.
