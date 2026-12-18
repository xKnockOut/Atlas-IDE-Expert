/// <summary>Abschnitt „Willkommensseite“ im Vertrag der Optionsseite von Base.</summary>
/// <remarks>
/// Abschnitt „Willkommensseite“ (#1456) für die Optionsseite von Base: hüllt
/// TAtlasWelcomeSettingsSection in den Vertrag IAtlasSettingsSection und gibt
/// ihn mit der letzten Referenz frei.</remarks>
unit Atlas.IDE.Welcome.Shell.SettingsSection.Wrapper;

interface

uses
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.IDE.Base.Foundation.SettingsSections,
  Atlas.IDE.Welcome.Shell.SettingsSection;

type
  TAtlasIdeWelcomeSettingsSection = class(TInterfacedObject, IAtlasSettingsSection)
  private
    FSection: TAtlasWelcomeSettingsSection;
  public
    /// <summary>ASection gehört danach dieser Hülle.</summary>
    constructor Create(ASection: TAtlasWelcomeSettingsSection);
    destructor Destroy; override;
    /// <inheritdoc/>
    function OwnerId: string;
    /// <inheritdoc/>
    function AreaId: string;
    /// <inheritdoc/>
    procedure Build(const AHost: IAtlasSettingsSectionHost);
    /// <inheritdoc/>
    procedure Load(const AValues: IAtlasSettingsValues);
    /// <inheritdoc/>
    procedure Save(const AValues: IAtlasSettingsValues);
    /// <inheritdoc/>
    procedure WindowReady;
    /// <inheritdoc/>
    function Show(const AKey, AArgument: string): Boolean;
    /// <inheritdoc/>
    procedure Close;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasIdeWelcomeSettingsSection }

constructor TAtlasIdeWelcomeSettingsSection.Create(ASection: TAtlasWelcomeSettingsSection);
begin
  inherited Create;
  FSection := ASection;
end;

destructor TAtlasIdeWelcomeSettingsSection.Destroy;
begin
  FreeAndNil(FSection);
  inherited Destroy;
end;

function TAtlasIdeWelcomeSettingsSection.OwnerId: string;
begin
  Result := TAtlasWelcomeSettingsSection.cOwnerId;
end;

function TAtlasIdeWelcomeSettingsSection.AreaId: string;
begin
  Result := TAtlasWelcomeSettingsSection.cAreaId;
end;

procedure TAtlasIdeWelcomeSettingsSection.Build(const AHost: IAtlasSettingsSectionHost);
begin
  FSection.Build(AHost);
end;

procedure TAtlasIdeWelcomeSettingsSection.Load(const AValues: IAtlasSettingsValues);
begin
  FSection.Load(AValues);
end;

procedure TAtlasIdeWelcomeSettingsSection.Save(const AValues: IAtlasSettingsValues);
begin
  FSection.Save(AValues);
end;

procedure TAtlasIdeWelcomeSettingsSection.WindowReady;
begin
  FSection.WindowReady;
end;

function TAtlasIdeWelcomeSettingsSection.Show(const AKey, AArgument: string): Boolean;
begin
  // „Einstellung zeigen“ findet die Seite über die gebundenen Schlüssel selbst; keine Vorgaben.
  Result := False;
end;

procedure TAtlasIdeWelcomeSettingsSection.Close;
begin
  FSection.Close;
end;

end.
