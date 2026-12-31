/// <summary>Punktbilder des Baums im Fenster „Atlas-Selbsttest“: ein farbiger Punkt je Ergebnis.</summary>
/// <remarks>
/// Punktbilder des Baums im Fenster „Atlas-Selbsttest“ (#3638): ein Punkt je Ergebnis (grün bestanden, rot
/// fehlgeschlagen, gelb läuft, grau nicht gelaufen; hohl für „von Hand“ und „ungültig“) in der Bildgröße des Frames,
/// bei DPI- und Themenwechsel neu gezeichnet.</remarks>
unit Atlas.IDE.SelfTest.Scenarios.Hosting.Dots;

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.ImgList,
  Atlas.IDE.SelfTest.Scenarios.Contract;

type
  TAtlasSelfTestDots = class(TComponent)
  private
    FImages: TImageList;
    FOwnerControl: TWinControl;
    /// <summary>Farbe des Punkts zu AOutcome im aktuellen Thema (grün, rot, gelb, sonst grau).</summary>
    function DotColor(AOutcome: TAtlasScenarioOutcome): TColor;
    procedure DrawDot(AOutcome: TAtlasScenarioOutcome; ASize: Integer);
  public
    /// <summary>Besitzer ist AControl; die Farben des Grau folgen dessen Stil.</summary>
    constructor Create(AControl: TWinControl); reintroduce;
    /// <summary>Bilder in der Größe ASize (Pixel) neu zeichnen; die Reihenfolge ist die der Ergebnisse.</summary>
    procedure Rebuild(ASize: Integer);
    /// <summary>Die Bilder; ImageIndex eines Knotens ist Ord(Outcome).</summary>
    property Images: TImageList read FImages;
  end;

implementation

uses
  System.Types,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Theme.Service;

const
  /// <summary>Abstand des Punkts zum Rand: ein Viertel der Bildgröße.</summary>
  cInsetDivisor = 4;
  /// <summary>Strichstärke eines hohlen Punkts: ein Achtel der Bildgröße, mindestens 1.</summary>
  cPenDivisor = 8;
  /// <summary>Hintergrund der Punktbilder, wird durchsichtig.</summary>
  cMaskColor = clFuchsia;

{ TAtlasSelfTestDots }

constructor TAtlasSelfTestDots.Create(AControl: TWinControl);
begin
  inherited Create(AControl);
  FOwnerControl := AControl;
  FImages := TImageList.Create(Self);
end;

function TAtlasSelfTestDots.DotColor(AOutcome: TAtlasScenarioOutcome): TColor;
begin
  case AOutcome of
    TAtlasScenarioOutcome.Passed:
      Result := TAtlasUiTheme.TextColor(TAtlasSignalKind.Ok);
    TAtlasScenarioOutcome.Failed, TAtlasScenarioOutcome.Invalid:
      Result := TAtlasUiTheme.TextColor(TAtlasSignalKind.Error);
    TAtlasScenarioOutcome.Running:
      Result := TAtlasUiTheme.TextColor(TAtlasSignalKind.Warn);
  else
    Result := TAtlasUiTheme.SystemColor(FOwnerControl, clGrayText);
  end;
end;

/// <summary>Der Punkt für AOutcome in einem Bild von ASize Pixeln; hohl für „von Hand“ und „ungültig“.</summary>
procedure TAtlasSelfTestDots.DrawDot(AOutcome: TAtlasScenarioOutcome; ASize: Integer);
var
  mBitmap: TBitmap;
  mInset: Integer;
begin
  mInset := ASize div cInsetDivisor;
  mBitmap := TBitmap.Create;
  try
    mBitmap.SetSize(ASize, ASize);
    mBitmap.Canvas.Brush.Color := cMaskColor;
    mBitmap.Canvas.FillRect(TRect.Create(0, 0, ASize, ASize));
    mBitmap.Canvas.Pen.Color := DotColor(AOutcome);
    if (AOutcome = TAtlasScenarioOutcome.Manual) or (AOutcome = TAtlasScenarioOutcome.Invalid) then
    begin
      mBitmap.Canvas.Pen.Width := ASize div cPenDivisor;
    end
    else
    begin
      mBitmap.Canvas.Brush.Color := DotColor(AOutcome);
    end;
    mBitmap.Canvas.Ellipse(mInset, mInset, ASize - mInset, ASize - mInset);
    FImages.AddMasked(mBitmap, cMaskColor);
  finally
    mBitmap.Free;
  end;
end;

procedure TAtlasSelfTestDots.Rebuild(ASize: Integer);
var
  mOutcome: TAtlasScenarioOutcome;
begin
  // Neue Größe leert die Liste; der Baum behält sie über Images.
  FImages.Clear;
  FImages.Width := ASize;
  FImages.Height := ASize;
  for mOutcome := Low(TAtlasScenarioOutcome) to High(TAtlasScenarioOutcome) do
  begin
    DrawDot(mOutcome, ASize);
  end;
end;

end.
