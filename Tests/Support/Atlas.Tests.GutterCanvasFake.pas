unit Atlas.Tests.GutterCanvasFake;

// Testhilfe: Fläche der Rinne, die jeden Aufruf als Zeile aufschreibt statt zu zeichnen.

interface

uses
  System.Types,
  Atlas.ToolsApi.Editor.Contract.GutterLayer;

type
  /// <summary>Schreibt je Aufruf eine Zeile: Art, Rechteck „links,oben,rechts,unten“ oder Punkte „x,y“, dahinter
  /// Farben sechsstellig hexadezimal.</summary>
  TGutterCanvasFake = class(TInterfacedObject, IAtlasGutterCanvas)
  private
    FBack: Cardinal;
    FCalls: TArray<string>;
    /// <summary>Merkt die Zeile aus der Vorlage AFormat und AValues.</summary>
    procedure Add(const AFormat: string; const AValues: array of const);
    /// <summary>ARect als Text.</summary>
    class function RectText(const ARect: TRect): string; static;
    /// <summary>APoints als Text.</summary>
    class function PointsText(const APoints: TArray<TPoint>): string; static;
  public
    /// <summary>Fläche mit dem Grund ABack.</summary>
    constructor Create(ABack: Cardinal);
    /// <inheritdoc/>
    function Back: Cardinal;
    /// <inheritdoc/>
    procedure Bar(const ARect: TRect; AColor: Cardinal);
    /// <inheritdoc/>
    procedure Circle(const ARect: TRect; AColor: Cardinal; AFill: TAtlasGutterFill);
    /// <inheritdoc/>
    procedure Area(const APoints: TArray<TPoint>; AFill, ALine: Cardinal);
    /// <inheritdoc/>
    procedure Lines(const APoints: TArray<TPoint>; AColor: Cardinal);
    /// <inheritdoc/>
    procedure Curve(const ABox: TRect; const AStart, AEnd: TPoint; AColor: Cardinal; AWidth: Integer);
    /// <inheritdoc/>
    procedure Badge(const ARect: TRect; ACorner: Integer; AFill, ALine: Cardinal);
    /// <inheritdoc/>
    procedure Caption(const ARect: TRect; const AText: string; AHeight: Integer; AColor: Cardinal);
    /// <summary>Alle Aufrufe, einer je Zeile (getrennt mit #10).</summary>
    function Calls: string;
  end;

implementation

uses
  System.SysUtils;

const
  cFillNames: array[TAtlasGutterFill] of string = ('full', 'left', 'hollow');

{ TGutterCanvasFake }

constructor TGutterCanvasFake.Create(ABack: Cardinal);
begin
  inherited Create;
  FBack := ABack;
end;

procedure TGutterCanvasFake.Add(const AFormat: string; const AValues: array of const);
begin
  FCalls := FCalls + TArray<string>.Create(Format(AFormat, AValues));
end;

class function TGutterCanvasFake.RectText(const ARect: TRect): string;
begin
  Result := Format('%d,%d,%d,%d', [ARect.Left, ARect.Top, ARect.Right, ARect.Bottom]);
end;

class function TGutterCanvasFake.PointsText(const APoints: TArray<TPoint>): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to High(APoints) do
  begin
    Result := Result + Format('%d,%d ', [APoints[mIndex].X, APoints[mIndex].Y]);
  end;
  Result := Result.TrimRight;
end;

function TGutterCanvasFake.Back: Cardinal;
begin
  Result := FBack;
end;

procedure TGutterCanvasFake.Bar(const ARect: TRect; AColor: Cardinal);
begin
  Add('bar %s %.6x', [RectText(ARect), AColor]);
end;

procedure TGutterCanvasFake.Circle(const ARect: TRect; AColor: Cardinal; AFill: TAtlasGutterFill);
begin
  Add('circle %s %s %.6x', [RectText(ARect), cFillNames[AFill], AColor]);
end;

procedure TGutterCanvasFake.Area(const APoints: TArray<TPoint>; AFill, ALine: Cardinal);
begin
  Add('area %s %.6x %.6x', [PointsText(APoints), AFill, ALine]);
end;

procedure TGutterCanvasFake.Lines(const APoints: TArray<TPoint>; AColor: Cardinal);
begin
  Add('lines %s %.6x', [PointsText(APoints), AColor]);
end;

procedure TGutterCanvasFake.Curve(const ABox: TRect; const AStart, AEnd: TPoint; AColor: Cardinal; AWidth: Integer);
begin
  Add('curve %s %d,%d %d,%d %d %.6x', [RectText(ABox), AStart.X, AStart.Y, AEnd.X, AEnd.Y, AWidth, AColor]);
end;

procedure TGutterCanvasFake.Badge(const ARect: TRect; ACorner: Integer; AFill, ALine: Cardinal);
begin
  Add('badge %s %d %.6x %.6x', [RectText(ARect), ACorner, AFill, ALine]);
end;

procedure TGutterCanvasFake.Caption(const ARect: TRect; const AText: string; AHeight: Integer; AColor: Cardinal);
begin
  Add('caption %s %s %d %.6x', [RectText(ARect), AText, AHeight, AColor]);
end;

function TGutterCanvasFake.Calls: string;
begin
  Result := string.Join(#10, FCalls);
end;

end.
