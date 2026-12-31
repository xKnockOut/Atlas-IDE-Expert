/// <summary>Feinheit der Teilsysteme (architecture.grouping) in settings.json lesen und schreiben, ohne VCL und
/// OTA.</summary>
/// <remarks>
/// Feinheit der Teilsysteme im Fenster „Atlas-Architektur“ (#1366), ohne VCL und OTA:
/// TAtlasArchitectureGroupingSettings erfüllt IAtlasArchitectureGrouping; erzeugt nur die Shell. Den Wert
/// (TAtlasArchResolution) beschreibt Atlas.IDE.Analysis.Architecture.Contract, den Wert der Antwort liest
/// Atlas.IDE.Analysis.Architecture.Internals.Model.</remarks>
unit Atlas.IDE.Analysis.Architecture.Providers.Grouping;

interface

uses
  Atlas.IDE.Analysis.Architecture.Contract;

type
  TAtlasArchitectureGroupingSettings = class(TInterfacedObject, IAtlasArchitectureGrouping)
  private const
    cResolutionPath = 'architecture.grouping.resolution';
    cSliderPath = 'architecture.grouping.showResolutionSlider';
  public
    /// <inheritdoc/>
    procedure Read(const AGlobalText: string; out AResolution: Double; out AShowSlider: Boolean);
    /// <inheritdoc/>
    function WithResolution(const AGlobalText: string; AValue: Double): string;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Settings.JsonText;

{ TAtlasArchitectureGroupingSettings }

procedure TAtlasArchitectureGroupingSettings.Read(const AGlobalText: string; out AResolution: Double;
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

function TAtlasArchitectureGroupingSettings.WithResolution(const AGlobalText: string; AValue: Double): string;
begin
  Result := TAtlasJsonText.SetValue(AGlobalText, cResolutionPath,
    TAtlasArchResolution.Text(TAtlasArchResolution.Clamp(AValue), TFormatSettings.Invariant));
end;

end.
