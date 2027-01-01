/// <summary>Abschnitt „Willkommensseite“ im Vertrag der Optionsseite von Base.</summary>
/// <remarks>
/// TAtlasIdeWelcomeSettings ist der Anbieter, den die Composition des Moduls über seinen Scope anmeldet (#1456): Für
/// jede Optionsseite hüllt er einen neuen Inhalt (TAtlasWelcomeSettingsBody, Umsetzung in
/// Atlas.IDE.Welcome.Shell.SettingsSection) in den Vertrag IAtlasSettingsSection, der ihn mit der letzten Referenz
/// freigibt.</remarks>
unit Atlas.IDE.Welcome.Adapters.SettingsSection;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.Plugin.Settings.Contract.SectionHost,
  Atlas.IDE.Base.Foundation.SettingsSections;

type
  /// <summary>Inhalt des Abschnitts für die Hülle; die Shell leitet ab (TAtlasWelcomeSettingsSection).</summary>
  TAtlasWelcomeSettingsBody = class
  public const
    /// <summary>Kennung des Moduls, dem der Abschnitt gehört.</summary>
    cOwnerId = 'atlas.welcome';
    /// <summary>Bereich der Optionsseite.</summary>
    cAreaId = 'welcome';
  public
    /// <summary>Baut den Abschnitt einmal über AHost.</summary>
    procedure Build(const AHost: IAtlasSettingsSectionHost); virtual; abstract;
    /// <summary>Liest die eigenen Felder aus AValues.</summary>
    procedure Load(const AValues: IAtlasSettingsValues); virtual; abstract;
    /// <summary>Schreibt die eigenen Felder nach AValues.</summary>
    procedure Save(const AValues: IAtlasSettingsValues); virtual; abstract;
    /// <summary>Alle Abschnitte gebaut und Fenster da.</summary>
    procedure WindowReady; virtual; abstract;
    /// <summary>Schließt den Abschnitt und gibt seine Steuerelemente frei.</summary>
    procedure Close; virtual; abstract;
  end;

  /// <summary>Hülle eines Abschnitts im Vertrag der Optionsseite; sie besitzt den Inhalt.</summary>
  TAtlasIdeWelcomeSettingsSection = class(TInterfacedObject, IAtlasSettingsSection)
  private
    FSection: TAtlasWelcomeSettingsBody;
  public
    /// <summary>ASection gehört danach dieser Hülle.</summary>
    constructor Create(ASection: TAtlasWelcomeSettingsBody);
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

  /// <summary>Anbieter des Abschnitts: für jede Optionsseite ein neuer.</summary>
  TAtlasIdeWelcomeSettings = class(TInterfacedObject, IAtlasSettingsSectionProvider)
  private
    FNewBody: TFunc<TAtlasWelcomeSettingsBody>;
  public
    /// <summary>ANewBody liefert einen neuen, fertig verdrahteten Abschnitt; er gehört danach der Hülle.</summary>
    constructor Create(const ANewBody: TFunc<TAtlasWelcomeSettingsBody>);
    /// <inheritdoc/>
    function CreateSection: IAtlasSettingsSection;
  end;

implementation

{ TAtlasIdeWelcomeSettingsSection }

constructor TAtlasIdeWelcomeSettingsSection.Create(ASection: TAtlasWelcomeSettingsBody);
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
  Result := TAtlasWelcomeSettingsBody.cOwnerId;
end;

function TAtlasIdeWelcomeSettingsSection.AreaId: string;
begin
  Result := TAtlasWelcomeSettingsBody.cAreaId;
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

{ TAtlasIdeWelcomeSettings }

constructor TAtlasIdeWelcomeSettings.Create(const ANewBody: TFunc<TAtlasWelcomeSettingsBody>);
begin
  inherited Create;
  FNewBody := ANewBody;
end;

function TAtlasIdeWelcomeSettings.CreateSection: IAtlasSettingsSection;
begin
  Result := TAtlasIdeWelcomeSettingsSection.Create(FNewBody());
end;

end.
