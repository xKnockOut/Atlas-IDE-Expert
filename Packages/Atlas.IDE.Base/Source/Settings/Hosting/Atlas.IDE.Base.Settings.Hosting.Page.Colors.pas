/// <summary>Reiter „Farben“: eigene Paarfarben je Thema und ihre Reihenfolge.</summary>
/// <remarks>
/// Reiter „Farben“: eigene Paarfarben je Thema und ihre Reihenfolge.</remarks>
unit Atlas.IDE.Base.Settings.Hosting.Page.Colors;

interface

uses
  System.Classes,
  System.UITypes,
  Vcl.ExtCtrls,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.IDE.Base.Settings.Hosting.Page.Host;

type
  /// <summary>Reiter „Farben“: eigene Paarfarben je Thema und ihre Reihenfolge.</summary>
  TAtlasSettingsColorsPart = class(TAtlasSettingsPagePart)
  private
    // Eigene Paarfarben je Thema, eine Fläche je Tiefe.
    FLightSwatches: array[0..4] of TShape;
    FDarkSwatches: array[0..4] of TShape;
    // Eigene Farbe lokaler Routinen je Thema (#1788).
    FNestedLight: array[0..0] of TShape;
    FNestedDark: array[0..0] of TShape;
    /// <summary>Zeile mit Beschriftung und fünf Farbflächen.</summary>
    procedure AddSwatches(const ACaption: string; var ASwatches: array of TShape);
    /// <summary>Klick auf ein Farbfeld: Farbe im Dialog wählen.</summary>
    procedure SwatchMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    /// <summary>Setzt die Farben auf die Vorgabe zurück.</summary>
    procedure ResetColorsClick(Sender: TObject);
    /// <summary>Zeigt die Farben APairs in ASwatches.</summary>
    class procedure ShowPairs(const ASwatches: array of TShape; const APairs: TAtlasPairColors); static;
    /// <summary>Farben der Flächen als Einstellung; gleich der Palette = leer.</summary>
    class function PairsSetting(const ASwatches: array of TShape; const ADefault: TAtlasPairColors): string; static;
    /// <summary>Farbe der Fläche als Einstellung; gleich ADefault = leer (#1788).</summary>
    class function ColorSetting(ASwatch: TShape; ADefault: TAtlasColor): string; static;
  public
    /// <summary>Baut den Reiter.</summary>
    procedure Build;
    procedure Load(const ASettings: TAtlasPluginSettings); override;
    procedure Save(var ASettings: TAtlasPluginSettings); override;
    procedure BindMarks; override;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.StdCtrls,
  Vcl.Dialogs,
  Atlas.IDE.Base.Settings.Hosting.Page.Sheets,
  Atlas.IDE.Base.Settings.Hosting.Texts,
  Atlas.Vcl.Theme.Scaling,
  Atlas.Vcl.Theme.Service;

const
  /// <summary>Farbfeld: Größe und Abstand von Feld zu Feld (Breite und Lücke).</summary>
  cSwatchWidth = 28;
  cSwatchHeight = 22;
  cSwatchStep = 34;
  /// <summary>Höhe der Hinweiszeile unter den Farbfeldern.</summary>
  cHintHeight = 22;

{ TAtlasSettingsColorsPart }

procedure TAtlasSettingsColorsPart.Load(const ASettings: TAtlasPluginSettings);
begin
  ShowPairs(FLightSwatches, TAtlasColors.Light.WithPairs(ASettings.PairColorsLight).Pairs);
  ShowPairs(FDarkSwatches, TAtlasColors.Dark.WithPairs(ASettings.PairColorsDark).Pairs);
  FNestedLight[0].Brush.Color := TColor(TAtlasColors.Light.WithNestedRoutine(ASettings.NestedRoutineColorLight)
    .NestedRoutine);
  FNestedDark[0].Brush.Color := TColor(TAtlasColors.Dark.WithNestedRoutine(ASettings.NestedRoutineColorDark)
    .NestedRoutine);
end;

procedure TAtlasSettingsColorsPart.Save(var ASettings: TAtlasPluginSettings);
begin
  ASettings.PairColorsLight := PairsSetting(FLightSwatches, TAtlasColors.Light.Pairs);
  ASettings.PairColorsDark := PairsSetting(FDarkSwatches, TAtlasColors.Dark.Pairs);
  ASettings.NestedRoutineColorLight := ColorSetting(FNestedLight[0], TAtlasColors.Light.NestedRoutine);
  ASettings.NestedRoutineColorDark := ColorSetting(FNestedDark[0], TAtlasColors.Dark.NestedRoutine);
end;

procedure TAtlasSettingsColorsPart.BindMarks;
begin
  FPage.Marks.Bind(FLightSwatches[0], ['PairColorsLight']);
  FPage.Marks.Bind(FDarkSwatches[0], ['PairColorsDark']);
  FPage.Marks.Bind(FNestedLight[0], ['NestedRoutineColorLight']);
  FPage.Marks.Bind(FNestedDark[0], ['NestedRoutineColorDark']);
end;

procedure TAtlasSettingsColorsPart.AddSwatches(const ACaption: string; var ASwatches: array of TShape);
var
  mPanel: TWinControl;
  mIndex: Integer;
begin
  mPanel := FPage.AddCaptionRow(ACaption);
  for mIndex := 0 to High(ASwatches) do
  begin
    ASwatches[mIndex] := TShape.Create(FPage);
    ASwatches[mIndex].Parent := mPanel;
    TAtlasControlScaling.Place(ASwatches[mIndex], cFieldLeft + mIndex * cSwatchStep, 1, cSwatchWidth, cSwatchHeight);
    ASwatches[mIndex].Pen.Color := clGray;
    ASwatches[mIndex].Cursor := crHandPoint;
    ASwatches[mIndex].Hint := IntToStr(mIndex + 1);
    ASwatches[mIndex].ShowHint := True;
    ASwatches[mIndex].OnMouseDown := SwatchMouseDown;
  end;
end;

procedure TAtlasSettingsColorsPart.SwatchMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
  X, Y: Integer);
var
  mDialog: TColorDialog;
begin
  if Button <> mbLeft then
  begin
    Exit;
  end;
  mDialog := TColorDialog.Create(nil);
  try
    mDialog.Color := TShape(Sender).Brush.Color;
    mDialog.Options := mDialog.Options + [cdFullOpen];
    if mDialog.Execute then
    begin
      TShape(Sender).Brush.Color := mDialog.Color;
    end;
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasSettingsColorsPart.ResetColorsClick(Sender: TObject);
begin
  ShowPairs(FLightSwatches, TAtlasColors.Light.Pairs);
  ShowPairs(FDarkSwatches, TAtlasColors.Dark.Pairs);
  FNestedLight[0].Brush.Color := TColor(TAtlasColors.Light.NestedRoutine);
  FNestedDark[0].Brush.Color := TColor(TAtlasColors.Dark.NestedRoutine);
end;

class procedure TAtlasSettingsColorsPart.ShowPairs(const ASwatches: array of TShape; const APairs: TAtlasPairColors);
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(ASwatches) do
  begin
    ASwatches[mIndex].Brush.Color := TColor(APairs[mIndex]);
  end;
end;

class function TAtlasSettingsColorsPart.PairsSetting(const ASwatches: array of TShape;
  const ADefault: TAtlasPairColors): string;
var
  mPairs: TAtlasPairColors;
  mIndex: Integer;
begin
  for mIndex := 0 to High(mPairs) do
  begin
    mPairs[mIndex] := TAtlasColor(ColorToRGB(ASwatches[mIndex].Brush.Color));
  end;
  Result := TAtlasColors.PairsText(mPairs);
  if Result = TAtlasColors.PairsText(ADefault) then
  begin
    Result := '';
  end;
end;

class function TAtlasSettingsColorsPart.ColorSetting(ASwatch: TShape; ADefault: TAtlasColor): string;
var
  mColor: TAtlasColor;
begin
  mColor := TAtlasColor(ColorToRGB(ASwatch.Brush.Color));
  Result := '';
  if mColor <> ADefault then
  begin
    Result := TAtlasColorMath.ToHex(mColor);
  end;
end;

procedure TAtlasSettingsColorsPart.Build;
var
  mPanel: TWinControl;
  mTitle: TLabel;
begin
  // Eigene Paarfarben und deren Reihenfolge je Thema.
  AddSheet(TAtlasSettingsTextId.SettingsTabColors);
  AddSwatches(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsPairColorsLight), FLightSwatches);
  AddSwatches(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsPairColorsDark), FDarkSwatches);
  AddSwatches(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsNestedRoutineColorLight), FNestedLight);
  AddSwatches(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsNestedRoutineColorDark), FNestedDark);
  mPanel := AddPanel(cHintHeight);
  mTitle := TLabel.Create(FPage);
  mTitle.Parent := mPanel;
  mTitle.Caption := TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsPairColorsHint);
  mTitle.Left := 0;
  mTitle.Top := mTitle.ScaleValue(cHeadingTop);
  TAtlasUiTheme.UseFontColor(mTitle, clGrayText);
  mPanel := AddPanel(cButtonRowHeight);
  AddColumnButton(mPanel, 0, TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsPairColorsReset),
    ResetColorsClick);
  Attach(mPanel, FLightSwatches[0]);
end;

end.
