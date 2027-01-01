/// <summary>Abschnitte der Module im Optionsdialog anmelden: Adapter, Fabrik und Quelle.</summary>
/// <remarks>
/// Ein Abschnitt (#1455) liegt als Ableitung von TAtlasOptionsSection (Atlas.Vcl.Options.Section) im Hosting eines
/// Features und kennt Base nicht. TAtlasSettingsSectionAdapter setzt darüber IAtlasSettingsSection um; die Composition
/// des Moduls meldet ihn mit ProvideIn bzw. ProvideFrom an. Jede Optionsseite bekommt einen neuen Abschnitt.
/// TAtlasSettingsSection ist die frühere Grundklasse für Abschnitte, die noch in der Shell ihres Moduls liegen; neue
/// leiten von TAtlasOptionsSection ab.</remarks>
unit Atlas.IDE.Base.Core.SettingsSection;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.Plugin.Settings.Contract.SectionHost,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.IDE.Base.Foundation.SettingsSections,
  Atlas.Vcl.Options.Section;

type
  /// <summary>Abschnitt eines Features als IAtlasSettingsSection: reicht jeden Aufruf der Seite weiter und hält den
  /// Abschnitt, solange die Seite ihn hält.</summary>
  TAtlasSettingsSectionAdapter = class(TInterfacedObject, IAtlasSettingsSection)
  private
    FOwnerId: string;
    FSection: TAtlasOptionsSection;
    /// <summary>Zählt FSection mit; freigegeben wird er mit dem Adapter.</summary>
    FSectionRef: IInterface;
  public
    /// <summary>Adapter über ASection für das Modul AOwnerId; übernimmt ASection.</summary>
    constructor Create(const AOwnerId: string; ASection: TAtlasOptionsSection);
    /// <summary>Meldet über AScope die Klasse ASectionClass an: je Optionsseite ein neuer Abschnitt, bis zum Abmelden
    /// des Moduls.</summary>
    class procedure ProvideIn(const AScope: IAtlasModuleScope; ASectionClass: TAtlasOptionsSectionClass); static;
    /// <summary>Wie ProvideIn, wenn der Abschnitt Dienste im Konstruktor braucht: ANewSection legt je Optionsseite
    /// einen neuen an.</summary>
    class procedure ProvideFrom(const AScope: IAtlasModuleScope; const ANewSection: TFunc<TAtlasOptionsSection>);
      static;
    { IAtlasSettingsSection }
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

  /// <summary>Frühere Grundklasse: Abschnitt, der IAtlasSettingsSection selbst umsetzt.</summary>
  TAtlasSettingsSection = class(TAtlasOptionsSection, IAtlasSettingsSection)
  public
    /// <summary>Meldet in der Composition eines Moduls über AScope eine Fabrik dieser Klasse an: je Optionsseite
    /// ein neuer Abschnitt, bis zum Abmelden des Moduls.</summary>
    class procedure ProvideIn(const AScope: IAtlasModuleScope);
    /// <inheritdoc/>
    function OwnerId: string; virtual; abstract;
  end;

  TAtlasSettingsSectionClass = class of TAtlasSettingsSection;

  /// <summary>Anbieter für GScope.Provide(IAtlasSettingsSectionProvider, …): je Optionsseite ein neuer Abschnitt
  /// der Klasse.</summary>
  TAtlasSettingsSectionFactory = class(TInterfacedObject, IAtlasSettingsSectionProvider)
  private
    FSectionClass: TAtlasSettingsSectionClass;
  public
    /// <summary>Fabrik, die Abschnitte der Klasse ASectionClass anlegt.</summary>
    constructor Create(ASectionClass: TAtlasSettingsSectionClass);
    /// <inheritdoc/>
    function CreateSection: IAtlasSettingsSection;
  end;

  /// <summary>Anbieter für GScope.Provide(IAtlasSettingsSectionProvider, …), wenn das Modul seinen Abschnitt selbst
  /// zusammensetzt: je Optionsseite ein Aufruf der übergebenen Routine.</summary>
  TAtlasSettingsSectionSource = class(TInterfacedObject, IAtlasSettingsSectionProvider)
  private
    FNewSection: TFunc<IAtlasSettingsSection>;
  public
    /// <summary>ANewSection legt den Abschnitt einer Optionsseite an.</summary>
    constructor Create(const ANewSection: TFunc<IAtlasSettingsSection>);
    /// <inheritdoc/>
    function CreateSection: IAtlasSettingsSection;
  end;

implementation

{ TAtlasSettingsSectionAdapter }

constructor TAtlasSettingsSectionAdapter.Create(const AOwnerId: string; ASection: TAtlasOptionsSection);
begin
  inherited Create;
  FOwnerId := AOwnerId;
  FSection := ASection;
  FSectionRef := ASection;
end;

class procedure TAtlasSettingsSectionAdapter.ProvideIn(const AScope: IAtlasModuleScope;
  ASectionClass: TAtlasOptionsSectionClass);
begin
  ProvideFrom(AScope,
    function: TAtlasOptionsSection
    begin
      Result := ASectionClass.Create;
    end);
end;

class procedure TAtlasSettingsSectionAdapter.ProvideFrom(const AScope: IAtlasModuleScope;
  const ANewSection: TFunc<TAtlasOptionsSection>);
var
  mOwnerId: string;
begin
  mOwnerId := AScope.ModuleId;
  AScope.Provide(IAtlasSettingsSectionProvider, TAtlasSettingsSectionSource.Create(
    function: IAtlasSettingsSection
    begin
      Result := TAtlasSettingsSectionAdapter.Create(mOwnerId, ANewSection());
    end) as IAtlasSettingsSectionProvider);
end;

function TAtlasSettingsSectionAdapter.OwnerId: string;
begin
  Result := FOwnerId;
end;

function TAtlasSettingsSectionAdapter.AreaId: string;
begin
  Result := FSection.AreaId;
end;

procedure TAtlasSettingsSectionAdapter.Build(const AHost: IAtlasSettingsSectionHost);
begin
  FSection.Build(AHost);
end;

procedure TAtlasSettingsSectionAdapter.Load(const AValues: IAtlasSettingsValues);
begin
  FSection.Load(AValues);
end;

procedure TAtlasSettingsSectionAdapter.Save(const AValues: IAtlasSettingsValues);
begin
  FSection.Save(AValues);
end;

procedure TAtlasSettingsSectionAdapter.WindowReady;
begin
  FSection.WindowReady;
end;

function TAtlasSettingsSectionAdapter.Show(const AKey, AArgument: string): Boolean;
begin
  Result := FSection.Show(AKey, AArgument);
end;

procedure TAtlasSettingsSectionAdapter.Close;
begin
  FSection.Close;
end;

{ TAtlasSettingsSection }

class procedure TAtlasSettingsSection.ProvideIn(const AScope: IAtlasModuleScope);
begin
  AScope.Provide(IAtlasSettingsSectionProvider,
    TAtlasSettingsSectionFactory.Create(Self) as IAtlasSettingsSectionProvider);
end;

{ TAtlasSettingsSectionFactory }

constructor TAtlasSettingsSectionFactory.Create(ASectionClass: TAtlasSettingsSectionClass);
begin
  inherited Create;
  FSectionClass := ASectionClass;
end;

function TAtlasSettingsSectionFactory.CreateSection: IAtlasSettingsSection;
begin
  Result := FSectionClass.Create;
end;

{ TAtlasSettingsSectionSource }

constructor TAtlasSettingsSectionSource.Create(const ANewSection: TFunc<IAtlasSettingsSection>);
begin
  inherited Create;
  FNewSection := ANewSection;
end;

function TAtlasSettingsSectionSource.CreateSection: IAtlasSettingsSection;
begin
  Result := FNewSection();
end;

end.
