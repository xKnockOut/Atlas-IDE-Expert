/// <summary>Feinheit der Teilsysteme (architecture.grouping) in settings.json lesen und schreiben, ohne VCL und
/// OTA.</summary>
/// <remarks>
/// Feinheit der Teilsysteme im Fenster „Atlas-Architektur“ (#1366), ohne VCL und OTA:
/// TAtlasArchitectureGroupingSettings liest und schreibt architecture.grouping in settings.json. Den Wert
/// (TAtlasArchResolution) beschreibt Atlas.IDE.Analysis.Architecture.Contract, den Wert der Antwort liest
/// Atlas.IDE.Analysis.Architecture.Internals.Model.</remarks>
unit Atlas.IDE.Analysis.Architecture.Grouping;

interface

type
  /// <summary>architecture.grouping in settings.json (#1366): der Server liest denselben Wert.</summary>
  TAtlasArchitectureGroupingSettings = class
  public const
    cResolutionPath = 'architecture.grouping.resolution';
    cSliderPath = 'architecture.grouping.showResolutionSlider';
  public
    /// <summary>Werte aus dem Text von settings.json; fehlende oder ungültige: 1 bzw. True.</summary>
    class procedure Read(const AGlobalText: string; out AResolution: Double; out AShowSlider: Boolean); static;
    /// <summary>Text von settings.json mit neuer Feinheit; übriger Text bleibt.</summary>
    class function WithResolution(const AGlobalText: string; AValue: Double): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Settings.JsonText,
  Atlas.IDE.Analysis.Architecture.Contract;

{ TAtlasArchitectureGroupingSettings }

class procedure TAtlasArchitectureGroupingSettings.Read(const AGlobalText: string; out AResolution: Double;
  out AShowSlider: Boolean);
var
  mRoot: TJSONObject;
  mValue: TJSONValue;
begin
  AResolution := 1;
  AShowSlider := True;
  mRoot := TAtlasJsonText.Parse(AGlobalText);
  try
    if mRoot = nil then
    begin
      Exit;
    end;
    mValue := TJSONObject.ParseJSONValue(TAtlasJsonText.ValueAt(mRoot, cResolutionPath));
    try
      if mValue is TJSONNumber then
      begin
        AResolution := TAtlasArchResolution.Clamp(TJSONNumber(mValue).AsDouble);
      end;
    finally
      mValue.Free;
    end;
    AShowSlider := TAtlasJsonText.ValueAt(mRoot, cSliderPath) <> 'false';
  finally
    mRoot.Free;
  end;
end;

class function TAtlasArchitectureGroupingSettings.WithResolution(const AGlobalText: string; AValue: Double): string;
begin
  Result := TAtlasJsonText.SetValue(AGlobalText, cResolutionPath,
    TAtlasArchResolution.Text(TAtlasArchResolution.Clamp(AValue), TFormatSettings.Invariant));
end;

end.
