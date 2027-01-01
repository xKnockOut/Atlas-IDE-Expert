unit Atlas.IDE.Base.Settings.Hosting.Page.TestSupport;

// Gemeinsame Hilfen der Tests der Einstellungsseite (Atlas.IDE.Base.Settings.Hosting.Page.*.Tests) und der Abschnitte der
// Module (#1456): Ein Test meldet die Abschnitte eines Moduls an wie dessen Composition und gibt sie im TearDown
// wieder ab.

interface

uses
  Atlas.IDE.Base.Foundation.SettingsSections,
  Atlas.Vcl.Options.ChoiceBox,
  Atlas.Vcl.Options.Section,
  Atlas.IDE.Base.Settings.Hosting.Page,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.Forms,
  Vcl.ComCtrls,
  Atlas.Plugin.Registration.Contract;

/// <summary>Reiter, auf dem AControl liegt; nil ohne.</summary>
function SheetOf(AControl: TControl): TTabSheet;

/// <summary>Kontrollkästchen der Plugin-Einstellung AName (Registry-Name); Fehler, wenn es keins ist.</summary>
function CheckOf(APage: TAtlasSettingsPage; const AName: string): TCheckBox;

/// <summary>Eingabefeld der Plugin-Einstellung AName (Registry-Name); Fehler, wenn es keins ist.</summary>
function EditOf(APage: TAtlasSettingsPage; const AName: string): TEdit;

/// <summary>Auswahl der Plugin-Einstellung AName (Registry-Name); Fehler, wenn es keine ist.</summary>
function ChoiceOf(APage: TAtlasSettingsPage; const AName: string): TAtlasChoiceBox;

/// <summary>Meldet die Abschnitte der Klassen an wie die Composition eines Moduls (je Seite ein neuer Abschnitt).
/// </summary>
function ProvideSections(const AClasses: array of TAtlasOptionsSectionClass): TArray<IAtlasRegistration>;

/// <summary>Meldet ASection selbst an: Jede Seite bekommt diesen einen Abschnitt, damit der Test seine eigenen
/// Elemente erreicht. Nur für Tests mit einer Seite.</summary>
function ProvideSection(const ASection: IAtlasSettingsSection): IAtlasRegistration;

/// <summary>Gibt alle Anmeldungen ab und leert die Liste.</summary>
procedure RevokeAll(var ARegistrations: TArray<IAtlasRegistration>);

/// <summary>Gibt die Anmeldung eines Abschnitts aus ProvideSection ab und leert Anmeldung und Abschnitt
/// (TearDown).</summary>
procedure RevokeSection(var ARegistration: IAtlasRegistration; var ASection: IAtlasSettingsSection);

/// <summary>Knoten der obersten Ebene im Navigationsbaum der Seite.</summary>
function TopLevelNodes(APage: TAtlasSettingsPage): TArray<TTreeNode>;

/// <summary>Knoten des Baums, der ASheet zeigt (wählt dazu die Knoten nacheinander); nil ohne.</summary>
function TreeNodeOf(APage: TAtlasSettingsPage; ASheet: TTabSheet): TTreeNode;

implementation

uses
  Atlas.Plugin.Settings.Contract.SectionHost,
  Atlas.IDE.Base.Core.SettingsSection,
  Atlas.IDE.Base.Settings.Contract.SectionPage,
  Atlas.IDE.Base.Settings.Adapters.SectionHost,
  Atlas.IDE.Base.Settings.Hosting.Services,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Core.Modules.Watch;

type
  TAtlasFixedSectionProvider = class(TInterfacedObject, IAtlasSettingsSectionProvider)
  private
    FSection: IAtlasSettingsSection;
  public
    constructor Create(const ASection: IAtlasSettingsSection);
    function CreateSection: IAtlasSettingsSection;
  end;

{ TAtlasFixedSectionProvider }

constructor TAtlasFixedSectionProvider.Create(const ASection: IAtlasSettingsSection);
begin
  inherited Create;
  FSection := ASection;
end;

function TAtlasFixedSectionProvider.CreateSection: IAtlasSettingsSection;
begin
  Result := FSection;
end;

function SheetOf(AControl: TControl): TTabSheet;
begin
  while (AControl <> nil) and not (AControl is TTabSheet) do
  begin
    AControl := AControl.Parent;
  end;
  Result := TTabSheet(AControl);
end;

function CheckOf(APage: TAtlasSettingsPage; const AName: string): TCheckBox;
begin
  Result := APage.ControlOfSetting(AName) as TCheckBox;
end;

function EditOf(APage: TAtlasSettingsPage; const AName: string): TEdit;
begin
  Result := APage.ControlOfSetting(AName) as TEdit;
end;

function ChoiceOf(APage: TAtlasSettingsPage; const AName: string): TAtlasChoiceBox;
begin
  Result := APage.ControlOfSetting(AName) as TAtlasChoiceBox;
end;

/// <summary>Anbieter der Klasse AClass wie aus TAtlasSettingsSectionAdapter.ProvideIn, ohne Modul.</summary>
function ProviderOf(AClass: TAtlasOptionsSectionClass): IAtlasSettingsSectionProvider;
begin
  Result := TAtlasSettingsSectionSource.Create(
    function: IAtlasSettingsSection
    begin
      Result := TAtlasSettingsSectionAdapter.Create('atlas.test', AClass.Create);
    end);
end;

function ProvideSections(const AClasses: array of TAtlasOptionsSectionClass): TArray<IAtlasRegistration>;
var
  mClass: TAtlasOptionsSectionClass;
begin
  Result := nil;
  for mClass in AClasses do
  begin
    Result := Result + [AtlasModuleRegistry.Provide(IAtlasSettingsSectionProvider, ProviderOf(mClass))];
  end;
end;

function ProvideSection(const ASection: IAtlasSettingsSection): IAtlasRegistration;
begin
  Result := AtlasModuleRegistry.Provide(IAtlasSettingsSectionProvider,
    TAtlasFixedSectionProvider.Create(ASection) as IAtlasSettingsSectionProvider);
end;

procedure RevokeAll(var ARegistrations: TArray<IAtlasRegistration>);
var
  mRegistration: IAtlasRegistration;
begin
  for mRegistration in ARegistrations do
  begin
    mRegistration.Revoke;
  end;
  ARegistrations := nil;
end;

procedure RevokeSection(var ARegistration: IAtlasRegistration; var ASection: IAtlasSettingsSection);
begin
  ARegistration.Revoke;
  ARegistration := nil;
  ASection := nil;
end;

function TopLevelNodes(APage: TAtlasSettingsPage): TArray<TTreeNode>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to APage.Navigation.Items.Count - 1 do
  begin
    if APage.Navigation.Items[mIndex].Level = 0 then
    begin
      Result := Result + [APage.Navigation.Items[mIndex]];
    end;
  end;
end;

function TreeNodeOf(APage: TAtlasSettingsPage; ASheet: TTabSheet): TTreeNode;
var
  mIndex: Integer;
begin
  for mIndex := 0 to APage.Navigation.Items.Count - 1 do
  begin
    Result := APage.Navigation.Items[mIndex];
    APage.Navigation.OnChange(APage.Navigation, Result);
    if APage.Pages.ActivePage = ASheet then
    begin
      Exit;
    end;
  end;
  Result := nil;
end;

/// <summary>Wie die Shell beim Start: Registry, Anmeldung für ihre Änderungen und aktive Beiträge von Base.</summary>
procedure UseModuleRegistry;
var
  mServices: TAtlasSettingsServices;
begin
  mServices := Default(TAtlasSettingsServices);
  mServices.Registry := AtlasModuleRegistry;
  mServices.Subscribe := TAtlasRegistryWatch.Subscribe;
  mServices.Active :=
    function(const AIID: TGUID): TArray<IInterface>
    begin
      Result := TAtlasModuleContributions.Active(AtlasModuleRegistry, AIID);
    end;
  mServices.NewSectionHost :=
    function(const APage: IAtlasSettingsSectionPage): IAtlasSettingsSectionHost
    begin
      Result := TAtlasSettingsSectionHost.Create(APage);
    end;
  TAtlasSettingsHost.Use(mServices);
end;

initialization
  // Wie die Shell beim Start: Seiten der Tests holen die Abschnitte der Module aus der Registry von Base.
  UseModuleRegistry;

finalization
  TAtlasSettingsHost.Use(Default(TAtlasSettingsServices));

end.
