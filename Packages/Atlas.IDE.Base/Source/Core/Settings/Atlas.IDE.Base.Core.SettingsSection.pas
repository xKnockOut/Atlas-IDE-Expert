/// <summary>Grundlage für Abschnitte der Module im Optionsdialog mit leeren Vorgaben und typisierten
/// Bausteinen.</summary>
/// <remarks>
/// Grundlage für Abschnitte der Module im Optionsdialog (#1455): TAtlasSettingsSection
/// setzt IAtlasSettingsSection mit leeren Vorgaben um und reicht die Bausteine der Seite typisiert weiter
/// (Schalter, Zahl, Text, Tastenkürzel, Auswahl, eigene Elemente). Ein Modul leitet je Reiter eine Klasse ab,
/// überschreibt OwnerId, AreaId und BuildRows und, wenn es eigene Elemente hat, Load und Save.
/// TAtlasSettingsSectionFactory ist der Anbieter dazu: Er legt für jede Optionsseite einen neuen Abschnitt der
/// Klasse an. Die Elemente gehören der Seite; nach Close greift der Abschnitt nicht mehr auf sie zu.</remarks>
unit Atlas.IDE.Base.Core.SettingsSection;

interface

uses
  System.SysUtils,
  Vcl.StdCtrls,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.IDE.Base.Foundation.SettingsSections,
  Atlas.Vcl.Options.ChoiceBox;

type
  TAtlasSettingsSection = class(TInterfacedObject, IAtlasSettingsSection)
  private
    FHost: IAtlasSettingsSectionHost;
    FClosed: Boolean;
  protected
    /// <summary>Elemente des Abschnitts über die Bausteine unten anlegen; Host ist gesetzt.</summary>
    procedure BuildRows; virtual; abstract;
    /// <summary>Zwischenüberschrift ACaption.</summary>
    procedure Title(const ACaption: string);
    /// <summary>Schalter für die Einstellung AKey mit Beschriftung ACaption.</summary>
    function Switch(const AKey, ACaption: string): TCheckBox;
    /// <summary>Schalter des Moduls mit der Beschriftung aus dem Katalog.</summary>
    function ModuleSwitch(const AKey: string): TCheckBox;
    /// <summary>Zahlenfeld für die Einstellung AKey.</summary>
    function Number(const AKey, ACaption: string): TEdit;
    /// <summary>Textfeld für die Einstellung AKey.</summary>
    function Line(const AKey, ACaption: string): TEdit;
    /// <summary>Feld für ein Tastenkürzel der Einstellung AKey.</summary>
    function Key(const AKey, ACaption: string): TEdit;
    /// <summary>Auswahl für die Einstellung AKey mit den Texten ACaptions und den Werten AValues.</summary>
    function Choice(const AKey, ACaption: string; const ACaptions, AValues: TArray<string>): TAtlasChoiceBox;
    /// <summary>Haken, den der Abschnitt selbst liest und schreibt; nach AKeys richten sich Punkt, Zurücksetzen und
    /// Sperre.</summary>
    function OwnCheck(const ACaption: string; const AKeys: TArray<string>): TCheckBox;
    /// <summary>Zahlenfeld, das der Abschnitt selbst liest und schreibt; AKeys wie bei OwnCheck.</summary>
    function OwnNumber(const ACaption: string; const AKeys: TArray<string>): TEdit;
    /// <summary>Textfeld, das der Abschnitt selbst liest und schreibt; AKeys wie bei OwnCheck.</summary>
    function OwnText(const ACaption: string; const AKeys: TArray<string>): TEdit;
    /// <summary>Auswahl, die der Abschnitt selbst liest und schreibt; ACaptions sind die Texte, AKeys wie bei
    /// OwnCheck.</summary>
    function OwnChoice(const ACaption: string; const ACaptions, AKeys: TArray<string>): TAtlasChoiceBox;
    /// <summary>Gastgeber der Seite, gesetzt ab Build.</summary>
    property Host: IAtlasSettingsSectionHost read FHost;
  public
    /// <summary>Abschnitt ohne Gastgeber.</summary>
    constructor Create; virtual;
    /// <summary>Meldet in der Composition eines Moduls über AScope eine Fabrik dieser Klasse an: je Optionsseite
    /// ein neuer Abschnitt, bis zum Abmelden des Moduls.</summary>
    class procedure ProvideIn(const AScope: IAtlasModuleScope);
    { IAtlasSettingsSection }
    /// <inheritdoc/>
    function OwnerId: string; virtual; abstract;
    /// <inheritdoc/>
    function AreaId: string; virtual; abstract;
    /// <inheritdoc/>
    procedure Build(const AHost: IAtlasSettingsSectionHost);
    /// <inheritdoc/>
    procedure Load(const AValues: IAtlasSettingsValues); virtual;
    /// <inheritdoc/>
    procedure Save(const AValues: IAtlasSettingsValues); virtual;
    /// <inheritdoc/>
    procedure WindowReady; virtual;
    /// <inheritdoc/>
    function Show(const AKey, AArgument: string): Boolean; virtual;
    /// <inheritdoc/>
    procedure Close; virtual;
    /// <summary>True nach Close; danach baut der Abschnitt nichts mehr.</summary>
    property Closed: Boolean read FClosed;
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

{ TAtlasSettingsSection }

constructor TAtlasSettingsSection.Create;
begin
  inherited Create;
end;

procedure TAtlasSettingsSection.Title(const ACaption: string);
begin
  FHost.AddTitle(ACaption);
end;

function TAtlasSettingsSection.Switch(const AKey, ACaption: string): TCheckBox;
begin
  Result := FHost.AddSwitch(AKey, ACaption) as TCheckBox;
end;

function TAtlasSettingsSection.ModuleSwitch(const AKey: string): TCheckBox;
begin
  Result := FHost.AddModuleSwitch(AKey) as TCheckBox;
end;

function TAtlasSettingsSection.Number(const AKey, ACaption: string): TEdit;
begin
  Result := FHost.AddNumber(AKey, ACaption) as TEdit;
end;

function TAtlasSettingsSection.Line(const AKey, ACaption: string): TEdit;
begin
  Result := FHost.AddText(AKey, ACaption) as TEdit;
end;

function TAtlasSettingsSection.Key(const AKey, ACaption: string): TEdit;
begin
  Result := FHost.AddKey(AKey, ACaption) as TEdit;
end;

function TAtlasSettingsSection.Choice(const AKey, ACaption: string;
  const ACaptions, AValues: TArray<string>): TAtlasChoiceBox;
begin
  Result := FHost.AddChoice(AKey, ACaption, ACaptions, AValues) as TAtlasChoiceBox;
end;

function TAtlasSettingsSection.OwnCheck(const ACaption: string; const AKeys: TArray<string>): TCheckBox;
begin
  Result := FHost.AddOwnCheck(ACaption, AKeys) as TCheckBox;
end;

function TAtlasSettingsSection.OwnNumber(const ACaption: string; const AKeys: TArray<string>): TEdit;
begin
  Result := FHost.AddOwnNumber(ACaption, AKeys) as TEdit;
end;

function TAtlasSettingsSection.OwnText(const ACaption: string; const AKeys: TArray<string>): TEdit;
begin
  Result := FHost.AddOwnText(ACaption, AKeys) as TEdit;
end;

function TAtlasSettingsSection.OwnChoice(const ACaption: string;
  const ACaptions, AKeys: TArray<string>): TAtlasChoiceBox;
begin
  Result := FHost.AddOwnChoice(ACaption, ACaptions, AKeys) as TAtlasChoiceBox;
end;

class procedure TAtlasSettingsSection.ProvideIn(const AScope: IAtlasModuleScope);
begin
  AScope.Provide(IAtlasSettingsSectionProvider,
    TAtlasSettingsSectionFactory.Create(Self) as IAtlasSettingsSectionProvider);
end;

procedure TAtlasSettingsSection.Build(const AHost: IAtlasSettingsSectionHost);
begin
  if FClosed or (FHost <> nil) then
  begin
    Exit;
  end;
  FHost := AHost;
  BuildRows;
end;

procedure TAtlasSettingsSection.Load(const AValues: IAtlasSettingsValues);
begin
  // Ohne eigene Elemente: Die Seite lädt die gebundenen selbst.
end;

procedure TAtlasSettingsSection.Save(const AValues: IAtlasSettingsValues);
begin
  // Ohne eigene Elemente: Die Seite speichert die gebundenen selbst.
end;

procedure TAtlasSettingsSection.WindowReady;
begin
  // Ohne Listen, die ein Fenster brauchen.
end;

function TAtlasSettingsSection.Show(const AKey, AArgument: string): Boolean;
begin
  // Keine Einstellung mit Vorgabe.
  Result := False;
end;

procedure TAtlasSettingsSection.Close;
begin
  FClosed := True;
  FHost := nil;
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
