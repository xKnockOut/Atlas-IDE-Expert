/// <summary>Optionsseiten für die Module: Einstellung zeigen, Seite öffnen.</summary>
/// <remarks>
/// IAtlasSettingsPages (Atlas.IDE.Base.Foundation.SettingsPages): Den Dialog führt das Hosting der Einstellungen; seine
/// Aufrufe reicht die Shell als TAtlasSettingsPagesHooks herein. Erzeugt nur die Kompositionswurzel
/// (Atlas.IDE.Base.Shell.Composition.SettingsContracts).</remarks>
unit Atlas.IDE.Base.Adapters.SettingsPages;

interface

uses
  Atlas.IDE.Base.Foundation.SettingsPages;

type
  /// <summary>Einstellung AKey zeigen; AArgument: Vorgabe für ihren Abschnitt, '' = keine.</summary>
  TAtlasShowSettingProc = reference to procedure(const AKey, AArgument: string);
  /// <summary>Serverzugang für AFolder prüfen.</summary>
  TAtlasShowVcsServerProc = reference to procedure(const AFolder: string);
  /// <summary>Seite bzw. Knoten AName wählen; False, wenn es nicht ging.</summary>
  TAtlasShowPageFunc = reference to function(const AName: string): Boolean;

  /// <summary>Aufrufe des Optionsdialogs; alle Felder sind gesetzt.</summary>
  TAtlasSettingsPagesHooks = record
    ShowSetting: TAtlasShowSettingProc;
    ShowVcsServer: TAtlasShowVcsServerProc;
    /// <summary>Seite der IDE-Optionen nach ihrer Beschriftung.</summary>
    ShowIdePage: TAtlasShowPageFunc;
    /// <summary>Knoten eines Moduls nach seinem Schalter.</summary>
    ShowModulePage: TAtlasShowPageFunc;
  end;

  TAtlasIdeSettingsPages = class(TInterfacedObject, IAtlasSettingsPages)
  private
    FHooks: TAtlasSettingsPagesHooks;
  public
    /// <summary>Umsetzung über die Aufrufe AHooks.</summary>
    constructor Create(const AHooks: TAtlasSettingsPagesHooks);
    /// <inheritdoc/>
    procedure ShowSetting(const AKey, AArgument: string);
    /// <inheritdoc/>
    procedure ShowVcsServer(const AFolder: string);
    /// <inheritdoc/>
    function ShowIdePage(const ACaption: string): Boolean;
    /// <inheritdoc/>
    function ShowModulePage(const ASwitch: string): Boolean;
  end;

implementation

{ TAtlasIdeSettingsPages }

constructor TAtlasIdeSettingsPages.Create(const AHooks: TAtlasSettingsPagesHooks);
begin
  inherited Create;
  FHooks := AHooks;
end;

procedure TAtlasIdeSettingsPages.ShowSetting(const AKey, AArgument: string);
begin
  FHooks.ShowSetting(AKey, AArgument);
end;

procedure TAtlasIdeSettingsPages.ShowVcsServer(const AFolder: string);
begin
  FHooks.ShowVcsServer(AFolder);
end;

function TAtlasIdeSettingsPages.ShowIdePage(const ACaption: string): Boolean;
begin
  Result := FHooks.ShowIdePage(ACaption);
end;

function TAtlasIdeSettingsPages.ShowModulePage(const ASwitch: string): Boolean;
begin
  Result := FHooks.ShowModulePage(ASwitch);
end;

end.
