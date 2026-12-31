/// <summary>Einstellungsdatei des aktiven Projekts für die Module.</summary>
/// <remarks>
/// IAtlasProjectSettings (Atlas.IDE.Base.Foundation.ProjectSettings): Datei und Dialoge führt das Hosting der
/// Einstellungen; seine Aufrufe reicht die Shell als TAtlasProjectSettingsHooks herein. Erzeugt nur die
/// Kompositionswurzel (Atlas.IDE.Base.Shell.Composition.SettingsContracts).</remarks>
unit Atlas.IDE.Base.Adapters.ProjectSettings;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.ProjectSettings;

type
  /// <summary>Wert APath auf AJson setzen; False ohne Projekt.</summary>
  TAtlasWriteProjectValueFunc = reference to function(const APath, AJson: string): Boolean;
  /// <summary>Dialog mit markierter Regel ARuleId zeigen.</summary>
  TAtlasShowRuleProc = reference to procedure(const ARuleId: string);

  /// <summary>Aufrufe der Einstellungsdatei; alle Felder sind gesetzt.</summary>
  TAtlasProjectSettingsHooks = record
    /// <summary>atlas.json des aktiven Projekts; '' ohne.</summary>
    FileName: TFunc<string>;
    /// <summary>Inhalt der Datei; '' ohne.</summary>
    Text: TFunc<string>;
    WriteValue: TAtlasWriteProjectValueFunc;
    /// <summary>Dialog der Projektdatei.</summary>
    Edit: TProc;
    /// <summary>Dialog der globalen Datei.</summary>
    EditGlobal: TProc;
    ShowRule: TAtlasShowRuleProc;
  end;

  TAtlasIdeProjectSettings = class(TInterfacedObject, IAtlasProjectSettings)
  private
    FHooks: TAtlasProjectSettingsHooks;
  public
    /// <summary>Umsetzung über die Aufrufe AHooks.</summary>
    constructor Create(const AHooks: TAtlasProjectSettingsHooks);
    /// <inheritdoc/>
    function FileName: string;
    /// <inheritdoc/>
    function Text: string;
    /// <inheritdoc/>
    function WriteValue(const APath, AJson: string): Boolean;
    /// <inheritdoc/>
    procedure Edit;
    /// <inheritdoc/>
    procedure EditGlobal;
    /// <inheritdoc/>
    procedure ShowRule(const ARuleId: string);
  end;

implementation

{ TAtlasIdeProjectSettings }

constructor TAtlasIdeProjectSettings.Create(const AHooks: TAtlasProjectSettingsHooks);
begin
  inherited Create;
  FHooks := AHooks;
end;

function TAtlasIdeProjectSettings.FileName: string;
begin
  Result := FHooks.FileName();
end;

function TAtlasIdeProjectSettings.Text: string;
begin
  Result := FHooks.Text();
end;

function TAtlasIdeProjectSettings.WriteValue(const APath, AJson: string): Boolean;
begin
  Result := FHooks.WriteValue(APath, AJson);
end;

procedure TAtlasIdeProjectSettings.Edit;
begin
  FHooks.Edit();
end;

procedure TAtlasIdeProjectSettings.EditGlobal;
begin
  FHooks.EditGlobal();
end;

procedure TAtlasIdeProjectSettings.ShowRule(const ARuleId: string);
begin
  FHooks.ShowRule(ARuleId);
end;

end.
