/// <summary>Maße im Fenster „Atlas-Selbsttest“: logische und Gerätepixel, Textbreite und Knopfbreite für beide
/// Sprachen.</summary>
/// <remarks>
/// Maße im Fenster „Atlas-Selbsttest“ (#3638): logische Pixel (96 dpi) in Gerätepixel und zurück, Textbreite in der
/// Schrift des Frames und die Breite eines Knopfs nach dem längeren der beiden Sprachtexte.</remarks>
unit Atlas.IDE.SelfTest.Scenarios.Hosting.Measure;

interface

uses
  System.Classes,
  Vcl.Controls,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Texts;

type
  TAtlasSelfTestMeasure = class(TComponent)
  private
    FControl: TWinControl;
  public
    /// <summary>Misst für AControl (dessen DPI und Schrift); der Besitzer ist AControl.</summary>
    constructor Create(AControl: TWinControl); reintroduce;
    /// <summary>Logische Pixel (96 dpi) in Gerätepixel.</summary>
    function Scaled(AValue: Integer): Integer;
    /// <summary>Gerätepixel in logische Pixel (96 dpi).</summary>
    function Unscaled(AValue: Integer): Integer;
    /// <summary>Breite von AText in der Schrift des Steuerelements, in Gerätepixeln.</summary>
    function TextWidth(const AText: string): Integer;
    /// <summary>Breite eines Knopfs mit dem Text AId in Gerätepixeln; sie folgt dem längeren der beiden Sprachen,
    /// damit der Text beim Umschalten der Sprache nicht abschneidet.</summary>
    function ButtonWidth(AId: TAtlasSelfTestHostingTextId): Integer;
  end;

implementation

uses
  Winapi.Windows,
  Vcl.Graphics,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Layout,
  Atlas.Plugin.Localization.Strings;

type
  /// <summary>Zugriff auf die geschützte Schrift des Steuerelements (E2362).</summary>
  TControlAccess = class(TControl);

const
  cBasePpi = 96;

{ TAtlasSelfTestMeasure }

constructor TAtlasSelfTestMeasure.Create(AControl: TWinControl);
begin
  inherited Create(AControl);
  FControl := AControl;
end;

function TAtlasSelfTestMeasure.Scaled(AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, FControl.CurrentPPI, cBasePpi);
end;

function TAtlasSelfTestMeasure.Unscaled(AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, cBasePpi, FControl.CurrentPPI);
end;

function TAtlasSelfTestMeasure.TextWidth(const AText: string): Integer;
var
  mBitmap: TBitmap;
begin
  mBitmap := TBitmap.Create;
  try
    mBitmap.Canvas.Font := TControlAccess(FControl).Font;
    Result := mBitmap.Canvas.TextWidth(AText);
  finally
    mBitmap.Free;
  end;
end;

function TAtlasSelfTestMeasure.ButtonWidth(AId: TAtlasSelfTestHostingTextId): Integer;
var
  mLanguage: TAtlasLanguage;
  mWidths: TArray<Integer>;
begin
  mWidths := nil;
  SetLength(mWidths, Ord(High(TAtlasLanguage)) - Ord(Low(TAtlasLanguage)) + 1);
  for mLanguage := Low(TAtlasLanguage) to High(TAtlasLanguage) do
  begin
    mWidths[Ord(mLanguage) - Ord(Low(TAtlasLanguage))] :=
      Unscaled(TextWidth(TAtlasSelfTestHostingTexts.TextIn(mLanguage, AId)));
  end;
  Result := Scaled(TAtlasSelfTestLayout.ButtonWidth(mWidths));
end;

end.
