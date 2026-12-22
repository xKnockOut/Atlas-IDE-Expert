/// <summary>Legt eine Ziehleiste (TSplitter) verlässlich zwischen einen ausgerichteten Teil und den Rest, unabhängig
/// von der Reihenfolge des Anlegens.</summary>
/// <remarks>
/// Ziehleiste (TSplitter) zwischen einem ausgerichteten Teil (Liste, Baum, Einzelheiten) und dem Rest. Frames legten
/// sie je selbst an, und die Reihenfolge entschied, wo sie landete: Die VCL ordnet gleich ausgerichtete Steuerelemente
/// nach Top bzw. Left (alBottom/alRight nach der Unter- bzw. rechten Kante). Ohne passende Lage vor Align und Parent
/// stand der Teiler auf der falschen Seite des Nachbarn und zog dessen Größe statt der gewünschten (Testexplorer:
/// großer leerer Bereich unter dem Tastenhinweis; Auswerten: Teiler unter der Ansicht). Dazu Mindestgröße und Breite in
/// 96 dpi, mal skaliert, mal nicht.
/// - TAtlasSplitPane.Position rechnet die Lage neben dem Nachbarn (rein, getestet): auf der Seite zum Rest hin, sicher
///   jenseits seiner Kante.
/// - TAtlasSplitPane.Place legt den Teiler in dieser Reihenfolge an: Größe, Lage, Align, Parent (alTop-Falle), dann
///   MinSize; Größen in 96 dpi, skaliert mit CurrentPPI des Parents.
/// Die gespeicherte Lage (z. B. Höhe der Einzelheiten im Testexplorer) bleibt beim Aufrufer (OnMoved).</remarks>
unit Atlas.Vcl.Controls.SplitPane;

interface

uses
  System.Types,
  System.Classes,
  Vcl.Controls,
  Vcl.ExtCtrls;

type
  TAtlasSplitPane = record
  public
    /// <summary>Linke obere Ecke des Teilers der Dicke ASize neben ANeighbor (Rechteck im Parent) bei AAlign:
    /// alLeft rechts daneben, alRight links davor, alTop darunter, alBottom darüber.</summary>
    class function Position(AAlign: TAlign; const ANeighbor: TRect; ASize: Integer): TPoint; static;
    /// <summary>Größe eines Nebenbereichs, der mit dem Hauptinhalt zusammen AAvailable hat: AWanted, solange der
    /// Hauptinhalt AMinMain behält, dann kleiner bis AMinSide; reicht es für beide nicht, im Verhältnis der
    /// Mindestgrößen.</summary>
    class function SideSize(AAvailable, AWanted, AMinMain, AMinSide: Integer): Integer; static;
    /// <summary>Legt den vorhandenen Teiler ASplitter in der Dicke ASize (Pixel) neben ANeighbor, z. B. wenn die
    /// Teile bei schmalem Fenster untereinander rücken (#2055).</summary>
    class procedure Attach(ASplitter: TSplitter; ANeighbor: TControl; AAlign: TAlign; ASize: Integer); static;
    /// <summary>Teiler mit Besitzer AOwner in AParent neben ANeighbor; AMinSize und ASize in 96 dpi, 0 = Vorgabe
    /// des TSplitter.</summary>
    class function Place(AOwner: TComponent; AParent: TWinControl; ANeighbor: TControl; AAlign: TAlign;
      AMinSize, ASize: Integer): TSplitter; overload; static;
    /// <summary>Wie oben mit der Dicke des TSplitter.</summary>
    class function Place(AOwner: TComponent; AParent: TWinControl; ANeighbor: TControl; AAlign: TAlign;
      AMinSize: Integer): TSplitter; overload; static;
    /// <summary>Wie oben mit Mindestgröße und Dicke des TSplitter.</summary>
    class function Place(AOwner: TComponent; AParent: TWinControl; ANeighbor: TControl; AAlign: TAlign): TSplitter;
      overload; static;
  end;

implementation

uses
  Winapi.Windows,
  System.Math;

{ TAtlasSplitPane }

class function TAtlasSplitPane.Position(AAlign: TAlign; const ANeighbor: TRect; ASize: Integer): TPoint;
begin
  Result := ANeighbor.TopLeft;
  case AAlign of
    alLeft:
      Result.X := ANeighbor.Right + 1;
    alRight:
      Result.X := ANeighbor.Left - ASize - 1;
    alTop:
      Result.Y := ANeighbor.Bottom + 1;
    alBottom:
      Result.Y := ANeighbor.Top - ASize - 1;
  end;
end;

class function TAtlasSplitPane.SideSize(AAvailable, AWanted, AMinMain, AMinSide: Integer): Integer;
var
  mShare: Integer;
begin
  mShare := MulDiv(Max(0, AAvailable), AMinSide, AMinMain + AMinSide);
  Result := Max(Min(AWanted, AAvailable - AMinMain), Min(AMinSide, mShare));
end;

class function TAtlasSplitPane.Place(AOwner: TComponent; AParent: TWinControl; ANeighbor: TControl; AAlign: TAlign;
  AMinSize: Integer): TSplitter;
begin
  Result := Place(AOwner, AParent, ANeighbor, AAlign, AMinSize, 0);
end;

class function TAtlasSplitPane.Place(AOwner: TComponent; AParent: TWinControl; ANeighbor: TControl;
  AAlign: TAlign): TSplitter;
begin
  Result := Place(AOwner, AParent, ANeighbor, AAlign, 0, 0);
end;

class procedure TAtlasSplitPane.Attach(ASplitter: TSplitter; ANeighbor: TControl; AAlign: TAlign; ASize: Integer);
var
  mAt: TPoint;
begin
  ASplitter.Align := alNone;
  if AAlign in [alTop, alBottom] then
  begin
    ASplitter.Height := ASize;
  end
  else
  begin
    ASplitter.Width := ASize;
  end;
  mAt := Position(AAlign, ANeighbor.BoundsRect, ASize);
  ASplitter.Left := mAt.X;
  ASplitter.Top := mAt.Y;
  ASplitter.Align := AAlign;
end;

class function TAtlasSplitPane.Place(AOwner: TComponent; AParent: TWinControl; ANeighbor: TControl; AAlign: TAlign;
  AMinSize, ASize: Integer): TSplitter;
var
  mSize: Integer;
begin
  Result := TSplitter.Create(AOwner);
  mSize := MulDiv(ASize, AParent.CurrentPPI, 96);
  if (ASize = 0) and (AAlign in [alTop, alBottom]) then
  begin
    mSize := Result.Height;
  end
  else if ASize = 0 then
  begin
    mSize := Result.Width;
  end;
  Attach(Result, ANeighbor, AAlign, mSize);
  Result.Parent := AParent;
  if AMinSize > 0 then
  begin
    Result.MinSize := MulDiv(AMinSize, AParent.CurrentPPI, 96);
  end;
end;

end.
