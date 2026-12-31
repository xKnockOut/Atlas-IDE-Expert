/// <summary>Abschnitte der Module auf der Optionsseite „Atlas“, je Anbieter aus der Registry.</summary>
/// <remarks>
/// Abschnitte der Module auf der Optionsseite „Atlas“ (#1455): Jeder
/// IAtlasSettingsSectionProvider der Registry liefert einen eigenen Abschnitt, den der Teil in den Reiter seiner
/// Seite (x-page) bzw. seines Bereichs (x-area) baut (Bausteine über IAtlasSettingsSectionHost). Reiter, die erst für
/// Abschnitte entstehen, folgen der Reihenfolge des Katalogs. Geht ein Modul, schließt er seinen Abschnitt; seine
/// Werte bleiben erhalten. Registry und Anmeldung für ihre Änderungen kommen aus den Diensten der Shell
/// (TAtlasSettingsHost, die IDE legt die Seite selbst an); ohne Registry zeigt die Seite keine Abschnitte der Module.
/// </remarks>
unit Atlas.IDE.Base.Settings.Hosting.Page.Sections;

interface

uses
  System.Generics.Collections,
  Vcl.Controls,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Settings.History,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.IDE.Base.Foundation.SettingsSections,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Settings.Hosting.Bindings,
  Atlas.IDE.Base.Settings.Hosting.Page.Host,
  Atlas.Plugin.Registration.Contract;

type
  /// <summary>Abschnitte der Module (#1455) mit ihrer Anmeldung und ihrem Host, gleicher Index; der letzte Teil der
  /// Seite: lädt und speichert nach den übrigen.</summary>
  TAtlasSettingsSectionsPart = class(TAtlasSettingsPagePart)
  private
    FSections: TArray<IAtlasSettingsSection>;
    FProviders: TArray<IAtlasSettingsSectionProvider>;
    FHosts: TArray<IAtlasSettingsSectionHost>;
    /// <summary>Felder der Abschnitte an Plugin-Einstellungen.</summary>
    FBindings: TAtlasSettingsBindings;
    /// <summary>Reiter, die erst für einen Abschnitt entstanden sind: Bereich und Index in den Reitern der Seite.
    /// </summary>
    FAreas: TArray<TPair<string, Integer>>;
    /// <summary>Anmeldung bei der Registry: Geht ein Modul, schließt die Seite seinen Abschnitt (Regel 2).</summary>
    FWatchRegistration: IAtlasRegistration;
    /// <summary>Erster Reiter mit einer Einstellung der Seite (AByPage) bzw. des Bereichs AArea; -1 ohne.</summary>
    function SheetWith(const AArea: string; AByPage: Boolean): Integer;
    /// <summary>Reiter der Seite bzw. des Bereichs AArea (x-page oder x-area); -1 ohne.</summary>
    function SheetOfArea(const AArea: string): Integer;
    /// <summary>Beschriftung eines neuen Reiters für AArea: Bereich aus dem Katalog, sonst Name der Seite.</summary>
    function AreaSheetCaption(const AArea: string): string;
    /// <summary>Abschnitt von AProvider; nil, wenn das Anlegen scheitert.</summary>
    class function CreateSection(const AProvider: IAtlasSettingsSectionProvider): IAtlasSettingsSection; static;
    /// <summary>Fügt den Abschnitt ASection von AProvider in seinen Reiter oder Knoten ein.</summary>
    procedure AddBuilt(const AProvider: IAtlasSettingsSectionProvider; const ASection: IAtlasSettingsSection);
    /// <summary>Bindet AControl der Art AKind an die Einstellung AName, mit Punkt.</summary>
    procedure AddBinding(const AName: string; AControl: TControl; AKind: TAtlasSettingsBindingKind;
      const AValues: TArray<string>);
    /// <summary>Name der Plugin-Einstellung zum Schlüssel AKey (x-key); EAtlasSettingsKey ohne.</summary>
    function NameOf(const AKey: string): string;
    /// <summary>Eigenes Element AControl eines Abschnitts an AKeys (x-key): Punkt nur mit AMark, Zurücksetzen,
    /// Unterpunkt, Sperre und Sprungziel.</summary>
    procedure MarkOwn(AControl: TControl; const AKeys: TArray<string>; AMark: Boolean);
    /// <summary>Werte der Abschnitte aus AStore, mit den Vorgaben.</summary>
    function Values(const AStore: IAtlasMemorySettingsStore): IAtlasSettingsValues;
    /// <summary>Abschnitte abgemeldeter Module schließen (Regel 3).</summary>
    procedure DropMissing;
    /// <summary>Registry geändert: Abschnitte entfernter Anbieter schließen.</summary>
    procedure RegistryChanged(const AChange: TAtlasRegistryChange);
    /// <summary>Schließt alle Abschnitte und kündigt die Beobachtung der Registry.</summary>
    procedure CloseAll;
  public
    /// <summary>Teil der Seite APage.</summary>
    constructor Create(APage: TAtlasSettingsPageHost);
    destructor Destroy; override;
    /// <summary>Abschnitte der Module aus der Registry bauen und auf Abmeldungen hören.</summary>
    procedure Build;
    procedure Load(const ASettings: TAtlasPluginSettings); override;
    procedure Save(var ASettings: TAtlasPluginSettings); override;
    /// <summary>Die Seite hat ein Fenster: Abschnitte füllen ihre Listen.</summary>
    procedure WindowReady; override;
    /// <summary>Einstellung AName (Registry-Name) mit Vorgabe AArgument zeigen (z. B. „zuordnen …“ mit dem
    /// Projekt): Der Abschnitt des Moduls, dem sie gehört, legt an bzw. wählt. False ohne Abschnitt dazu.
    /// </summary>
    function ShowSettingArgument(const AName, AArgument: string): Boolean;
    /// <summary>Zum Testen: Zahl der gebauten Abschnitte.</summary>
    function Count: Integer;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Vcl.StdCtrls,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Catalog,
  Atlas.IDE.Base.Settings.Hosting.Services,
  Atlas.Plugin.Settings.StoreValues,
  Atlas.Plugin.Settings.PageNames,
  Atlas.Plugin.Localization.Strings;

const
  cSectionKeyMissing = 'Einstellung %s ist keine Plugin-Einstellung';
  cSectionChoiceMismatch = 'Auswahl %s: Anzeige und Werte verschieden lang';

type
  /// <summary>Hosts der Abschnitte lösen sich von der Seite, wenn sie schließt (#1455).</summary>
  IAtlasSettingsDetachable = interface
    ['{816EC08A-0148-46B9-AD92-1374D8305711}']
    procedure Detach;
  end;

  /// <summary>Bausteine der Seite für einen Abschnitt eines Moduls (#1455). Hält die Seite nur, solange sie lebt;
  /// nach dem Schließen der Seite tut er nichts mehr.</summary>
  TAtlasSettingsSectionHost = class(TInterfacedObject, IAtlasSettingsSectionHost, IAtlasSettingsDetachable)
  private
    FPart: TAtlasSettingsSectionsPart;
    FPage: TAtlasSettingsPageHost;
    function NameOf(const AKey: string): string;
  public
    constructor Create(APart: TAtlasSettingsSectionsPart);
    procedure Detach;
    procedure AddTitle(const ACaption: string);
    function AddHint(const AText: string; AHeight: Integer): TComponent;
    function AddSwitch(const AKey, ACaption: string): TComponent;
    function AddModuleSwitch(const AKey: string): TComponent;
    function AddNumber(const AKey, ACaption: string): TComponent;
    function AddText(const AKey, ACaption: string): TComponent;
    function AddChoice(const AKey, ACaption: string; const ACaptions, AValues: TArray<string>): TComponent;
    function AddKey(const AKey, ACaption: string): TComponent;
    function AddOwnCheck(const ACaption: string; const AKeys: TArray<string>): TComponent;
    function AddOwnNumber(const ACaption: string; const AKeys: TArray<string>): TComponent;
    function AddOwnText(const ACaption: string; const AKeys: TArray<string>): TComponent;
    function AddOwnChoice(const ACaption: string; const ACaptions, AKeys: TArray<string>): TComponent;
    procedure ShareKeys(AControl: TComponent; const AKeys: TArray<string>);
    function AddRow(AHeight: Integer; const AKeys: TArray<string>): TComponent;
    procedure Attach(ARow, AAnchor: TComponent);
    procedure Changed;
    procedure Allow(AControl: TComponent; AEnabled: Boolean);
    function ListReady(AControl: TComponent): Boolean;
    function Reveal(const AKey: string): Boolean;
    function Shows(const AKey: string): Boolean;
  end;

  /// <summary>Abschnitte vor dem Aufbau mit ihrem Anbieter; Order liefert die Reihenfolge des Aufbaus: nach der
  /// ersten Einstellung ihres Reiters im Katalog, bei Gleichstand in der Reihenfolge der Anmeldung.</summary>
  TAtlasPendingSections = class
  private
    FCatalog: TAtlasSettingsCatalog;
    FRanks: TArray<Integer>;
    FProviders: TArray<IAtlasSettingsSectionProvider>;
    FSections: TArray<IAtlasSettingsSection>;
    function RankOf(const AArea: string): Integer;
  public
    constructor Create(ACatalog: TAtlasSettingsCatalog);
    /// <summary>Merkt ASection; ohne Abschnitt (Anbieter gescheitert) nichts.</summary>
    procedure Add(const AProvider: IAtlasSettingsSectionProvider; const ASection: IAtlasSettingsSection);
    function Order: TArray<Integer>;
    property Providers: TArray<IAtlasSettingsSectionProvider> read FProviders;
    property Sections: TArray<IAtlasSettingsSection> read FSections;
  end;


{ TAtlasPendingSections }

constructor TAtlasPendingSections.Create(ACatalog: TAtlasSettingsCatalog);
begin
  inherited Create;
  FCatalog := ACatalog;
end;

function TAtlasPendingSections.RankOf(const AArea: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to FCatalog.Count - 1 do
  begin
    if SameText(FCatalog[mIndex].Page, AArea) or SameText(FCatalog[mIndex].Area, AArea) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := MaxInt;
end;

procedure TAtlasPendingSections.Add(const AProvider: IAtlasSettingsSectionProvider;
  const ASection: IAtlasSettingsSection);
begin
  if ASection = nil then
  begin
    Exit;
  end;
  FProviders := FProviders + [AProvider];
  FSections := FSections + [ASection];
  FRanks := FRanks + [RankOf(ASection.AreaId)];
end;

function TAtlasPendingSections.Order: TArray<Integer>;
var
  mIndex, mPosition: Integer;
begin
  // Einfügen nach Rang; gleicher Rang bleibt in der Reihenfolge der Anmeldung (stabil).
  Result := nil;
  for mIndex := 0 to High(FSections) do
  begin
    mPosition := Length(Result);
    while (mPosition > 0) and (FRanks[Result[mPosition - 1]] > FRanks[mIndex]) do
    begin
      Dec(mPosition);
    end;
    Insert(mIndex, Result, mPosition);
  end;
end;

{ TAtlasSettingsSectionHost }

constructor TAtlasSettingsSectionHost.Create(APart: TAtlasSettingsSectionsPart);
begin
  inherited Create;
  FPart := APart;
  FPage := APart.FPage;
end;

function TAtlasSettingsSectionHost.NameOf(const AKey: string): string;
begin
  Result := FPart.NameOf(AKey);
end;

procedure TAtlasSettingsSectionHost.Detach;
begin
  FPart := nil;
  FPage := nil;
end;

procedure TAtlasSettingsSectionHost.AddTitle(const ACaption: string);
begin
  if FPage <> nil then
  begin
    FPage.AddTitleText(ACaption);
  end;
end;

function TAtlasSettingsSectionHost.AddHint(const AText: string; AHeight: Integer): TComponent;
begin
  Result := nil;
  if FPage <> nil then
  begin
    Result := FPage.AddWrappedLabel(AHeight, AText);
  end;
end;

function TAtlasSettingsSectionHost.AddSwitch(const AKey, ACaption: string): TComponent;
var
  mName: string;
begin
  Result := nil;
  if FPage = nil then
  begin
    Exit;
  end;
  mName := NameOf(AKey);
  Result := FPage.AddCheck(ACaption);
  FPart.AddBinding(mName, Result as TControl, sbkCheck, nil);
end;

function TAtlasSettingsSectionHost.AddModuleSwitch(const AKey: string): TComponent;
var
  mIndex: Integer;
  mCaption: string;
begin
  Result := nil;
  if FPage = nil then
  begin
    Exit;
  end;
  mIndex := FPage.Catalog.IndexOfName(NameOf(AKey));
  // Ein Schlüssel, den der Katalog nicht kennt, trägt sich selbst als Beschriftung.
  mCaption := AKey;
  if mIndex >= 0 then
  begin
    mCaption := FPage.Catalog[mIndex].Caption;
    if TAtlasStrings.Language = TAtlasLanguage.English then
    begin
      mCaption := FPage.Catalog[mIndex].CaptionEn;
    end;
  end;
  Result := AddSwitch(AKey, mCaption);
end;

function TAtlasSettingsSectionHost.AddNumber(const AKey, ACaption: string): TComponent;
var
  mName: string;
begin
  Result := nil;
  if FPage = nil then
  begin
    Exit;
  end;
  mName := NameOf(AKey);
  Result := FPage.AddNumber(ACaption);
  FPart.AddBinding(mName, Result as TControl, sbkText, nil);
end;

function TAtlasSettingsSectionHost.AddText(const AKey, ACaption: string): TComponent;
var
  mName: string;
begin
  Result := nil;
  if FPage = nil then
  begin
    Exit;
  end;
  mName := NameOf(AKey);
  Result := FPage.AddTextLine(ACaption);
  FPart.AddBinding(mName, Result as TControl, sbkText, nil);
end;

function TAtlasSettingsSectionHost.AddChoice(const AKey, ACaption: string;
  const ACaptions, AValues: TArray<string>): TComponent;
var
  mName: string;
begin
  Result := nil;
  if FPage = nil then
  begin
    Exit;
  end;
  if Length(ACaptions) <> Length(AValues) then
  begin
    raise EAtlasSettingsKey.CreateFmt(cSectionChoiceMismatch, [AKey]);
  end;
  mName := NameOf(AKey);
  Result := FPage.AddChoice(ACaption, ACaptions);
  FPart.AddBinding(mName, Result as TControl, sbkChoice, AValues);
end;

function TAtlasSettingsSectionHost.AddKey(const AKey, ACaption: string): TComponent;
var
  mName: string;
begin
  Result := nil;
  if FPage = nil then
  begin
    Exit;
  end;
  mName := NameOf(AKey);
  Result := FPage.AddKey(ACaption);
  FPart.AddBinding(mName, Result as TControl, sbkShortcut, nil);
end;

function TAtlasSettingsSectionHost.AddOwnCheck(const ACaption: string; const AKeys: TArray<string>): TComponent;
begin
  Result := nil;
  if FPage = nil then
  begin
    Exit;
  end;
  Result := FPage.AddCheck(ACaption);
  FPart.MarkOwn(Result as TControl, AKeys, True);
end;

function TAtlasSettingsSectionHost.AddOwnNumber(const ACaption: string; const AKeys: TArray<string>): TComponent;
begin
  Result := nil;
  if FPage = nil then
  begin
    Exit;
  end;
  Result := FPage.AddNumber(ACaption);
  FPart.MarkOwn(Result as TControl, AKeys, True);
end;

function TAtlasSettingsSectionHost.AddOwnText(const ACaption: string; const AKeys: TArray<string>): TComponent;
begin
  Result := nil;
  if FPage = nil then
  begin
    Exit;
  end;
  Result := FPage.AddTextLine(ACaption);
  FPart.MarkOwn(Result as TControl, AKeys, True);
end;

function TAtlasSettingsSectionHost.AddOwnChoice(const ACaption: string;
  const ACaptions, AKeys: TArray<string>): TComponent;
begin
  Result := nil;
  if FPage = nil then
  begin
    Exit;
  end;
  Result := FPage.AddChoice(ACaption, ACaptions);
  FPart.MarkOwn(Result as TControl, AKeys, True);
end;

procedure TAtlasSettingsSectionHost.ShareKeys(AControl: TComponent; const AKeys: TArray<string>);
begin
  if (FPage <> nil) and (AControl <> nil) then
  begin
    FPart.MarkOwn(AControl as TControl, AKeys, False);
  end;
end;

function TAtlasSettingsSectionHost.AddRow(AHeight: Integer; const AKeys: TArray<string>): TComponent;
begin
  Result := nil;
  if FPage = nil then
  begin
    Exit;
  end;
  Result := FPage.AddPanel(AHeight);
  // Die Bindung hängt an der Zeile der Seite, nie an Elementen des Moduls: Die gibt das Modul in Close frei.
  FPart.MarkOwn(Result as TControl, AKeys, True);
end;

procedure TAtlasSettingsSectionHost.Attach(ARow, AAnchor: TComponent);
begin
  if FPage <> nil then
  begin
    FPage.Attach(ARow as TControl, AAnchor as TControl);
  end;
end;

procedure TAtlasSettingsSectionHost.Changed;
begin
  if FPage <> nil then
  begin
    FPage.RefreshMarks;
  end;
end;

procedure TAtlasSettingsSectionHost.Allow(AControl: TComponent; AEnabled: Boolean);
begin
  if (FPage <> nil) and (AControl <> nil) then
  begin
    FPage.Allow(AControl as TControl, AEnabled);
  end;
end;

function TAtlasSettingsSectionHost.ListReady(AControl: TComponent): Boolean;
begin
  Result := (FPage <> nil) and (AControl <> nil) and FPage.ListReady(AControl as TWinControl);
end;

function TAtlasSettingsSectionHost.Reveal(const AKey: string): Boolean;
var
  mName: string;
begin
  Result := False;
  if FPage = nil then
  begin
    Exit;
  end;
  mName := TAtlasSettingsStoreValues.PluginName(FPage.Catalog, AKey);
  Result := (mName <> '') and FPage.Reveal(mName);
end;

function TAtlasSettingsSectionHost.Shows(const AKey: string): Boolean;
var
  mName: string;
begin
  Result := False;
  if FPage = nil then
  begin
    Exit;
  end;
  mName := TAtlasSettingsStoreValues.PluginName(FPage.Catalog, AKey);
  Result := (mName <> '') and (FPage.ControlOfSetting(mName) <> nil);
end;

/// <summary>Zeigen AFirst und ASecond auf dasselbe Objekt (Vergleich über IInterface, nicht über die
/// Schnittstelle)?</summary>
function SameInstance(const AFirst, ASecond: IInterface): Boolean;
begin
  Result := (AFirst as IInterface) = (ASecond as IInterface);
end;

{ TAtlasSettingsSectionsPart }

constructor TAtlasSettingsSectionsPart.Create(APage: TAtlasSettingsPageHost);
begin
  inherited Create(APage);
  FBindings := TAtlasSettingsBindings.Create;
end;

destructor TAtlasSettingsSectionsPart.Destroy;
begin
  // Zuerst die Abschnitte schließen: Ihre Elemente liegen in Zeilen der Seite.
  CloseAll;
  FreeAndNil(FBindings);
  inherited Destroy;
end;

procedure TAtlasSettingsSectionsPart.Load(const ASettings: TAtlasPluginSettings);
var
  mStore: IAtlasMemorySettingsStore;
  mValues: IAtlasSettingsValues;
  mSection: IAtlasSettingsSection;
begin
  if (Length(FSections) = 0) and (FBindings.Count = 0) then
  begin
    Exit;
  end;
  mStore := TAtlasMemorySettingsStore.FromSettings(ASettings);
  FBindings.Load(mStore);
  mValues := Values(mStore);
  for mSection in FSections do
  begin
    mSection.Load(mValues);
  end;
end;

procedure TAtlasSettingsSectionsPart.Save(var ASettings: TAtlasPluginSettings);
var
  mStore: IAtlasMemorySettingsStore;
  mSection: IAtlasSettingsSection;
  mValues: IAtlasSettingsValues;
begin
  if (Length(FSections) = 0) and (FBindings.Count = 0) then
  begin
    Exit;
  end;
  mStore := TAtlasMemorySettingsStore.FromSettings(ASettings);
  FBindings.Save(mStore);
  mValues := Values(mStore);
  for mSection in FSections do
  begin
    mSection.Save(mValues);
  end;
  ASettings.Load(mStore);
end;

procedure TAtlasSettingsSectionsPart.WindowReady;
var
  mSection: IAtlasSettingsSection;
begin
  for mSection in FSections do
  begin
    mSection.WindowReady;
  end;
end;

function TAtlasSettingsSectionsPart.SheetWith(const AArea: string; AByPage: Boolean): Integer;
var
  mSheet, mIndex: Integer;
  mName, mValue: string;
begin
  for mSheet := 0 to High(FPage.Boxes) do
  begin
    for mName in FPage.Marks.NamesIn(FPage.Boxes[mSheet]) do
    begin
      mIndex := FPage.Catalog.IndexOfName(mName);
      if mIndex < 0 then
      begin
        Continue;
      end;
      mValue := FPage.Catalog[mIndex].Area;
      if AByPage then
      begin
        mValue := FPage.Catalog[mIndex].Page;
      end;
      if SameText(mValue, AArea) then
      begin
        Exit(mSheet);
      end;
    end;
  end;
  Result := -1;
end;

function TAtlasSettingsSectionsPart.SheetOfArea(const AArea: string): Integer;
var
  mSheet: Integer;
begin
  // Reiter einer Seite bzw. eines Bereichs: der erste, auf dem eine Einstellung mit dieser Seite (x-page) steht,
  // sonst der erste mit diesem Bereich (x-area). Zuerst die Seite: „Editor“ ist Seite und Bereich, und
  // Einstellungen des Bereichs „editor“ stehen auch auf „Allgemein“.
  Result := SheetWith(AArea, True);
  if Result < 0 then
  begin
    Result := SheetWith(AArea, False);
  end;
  if Result >= 0 then
  begin
    Exit;
  end;
  for mSheet := 0 to High(FAreas) do
  begin
    if SameText(FAreas[mSheet].Key, AArea) then
    begin
      Exit(FAreas[mSheet].Value);
    end;
  end;
  Result := -1;
end;

function TAtlasSettingsSectionsPart.AreaSheetCaption(const AArea: string): string;
var
  mEnglish: Boolean;
begin
  mEnglish := TAtlasStrings.Language = TAtlasLanguage.English;
  if FPage.Catalog.HasArea(AArea) then
  begin
    Result := FPage.Catalog.AreaCaption(AArea, mEnglish);
  end
  else
  begin
    Result := TAtlasSettingsPageNames.Caption(AArea, mEnglish);
  end;
end;

class function TAtlasSettingsSectionsPart.CreateSection(
  const AProvider: IAtlasSettingsSectionProvider): IAtlasSettingsSection;
begin
  Result := nil;
  try
    Result := AProvider.CreateSection;
  except
    on E: Exception do
    begin
      TAtlasGuard.ReportProvider('settings', E);
    end;
  end;
end;

/// <summary>Modul, das AProvider in ARegistry angemeldet hat; '' für Base, AFallback, wenn es fehlt.</summary>
function OwnerOfProvider(const ARegistry: IAtlasModuleRegistry; const AProvider: IAtlasSettingsSectionProvider;
  const AFallback: string): string;
var
  mItem: TAtlasProvided;
  mWanted: IInterface;
begin
  Result := AFallback;
  if AProvider = nil then
  begin
    Exit;
  end;
  mWanted := AProvider as IInterface;
  for mItem in ARegistry.Provisions(IAtlasSettingsSectionProvider) do
  begin
    if (mItem.Instance as IInterface) = mWanted then
    begin
      Exit(mItem.OwnerId);
    end;
  end;
end;

/// <summary>Knoten, in dem ASection steht: das Modul, das seinen Anbieter angemeldet hat (nicht OwnerId: Abschnitt
/// und Modul dürfen anders heißen, z. B. atlas.buildTools und atlas.build), bei einem Beitrag das Modul, das dessen
/// Vertrag bereitstellt. False, wenn der Gastgeber fehlt.</summary>
function NodeOfSection(const ARegistry: IAtlasModuleRegistry; const AProvider: IAtlasSettingsSectionProvider;
  const ASection: IAtlasSettingsSection; out ANode: string): Boolean;
var
  mContribution: IAtlasSettingsContribution;
  mProvided: TArray<TAtlasProvided>;
begin
  ANode := OwnerOfProvider(ARegistry, AProvider, ASection.OwnerId);
  if not Supports(ASection, IAtlasSettingsContribution, mContribution) then
  begin
    Exit(True);
  end;
  mProvided := ARegistry.Provisions(mContribution.HostContract);
  Result := Length(mProvided) > 0;
  if Result then
  begin
    ANode := mProvided[0].OwnerId;
  end;
end;

/// <summary>Elemente direkt in ABox.</summary>
function Children(ABox: TWinControl): TArray<TControl>;
var
  mIndex: Integer;
begin
  SetLength(Result, ABox.ControlCount);
  for mIndex := 0 to ABox.ControlCount - 1 do
  begin
    Result[mIndex] := ABox.Controls[mIndex];
  end;
end;

function Contains(const AList: TArray<TControl>; AControl: TControl): Boolean;
var
  mItem: TControl;
begin
  for mItem in AList do
  begin
    if mItem = AControl then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

procedure TAtlasSettingsSectionsPart.AddBuilt(const AProvider: IAtlasSettingsSectionProvider;
  const ASection: IAtlasSettingsSection);
var
  mSheet: Integer;
  mHost: TAtlasSettingsSectionHost;
  mHostRef: IAtlasSettingsSectionHost;
  mBefore: TArray<TControl>;
  mChild: TControl;
  mNode: string;
begin
  if ASection = nil then
  begin
    Exit;
  end;
  // Beitrag zu einem anderen Modul (#1903): steht im Knoten des Gastgebers; ohne Gastgeber gar nicht.
  if not NodeOfSection(TAtlasSettingsHost.Registry, AProvider, ASection, mNode) then
  begin
    ASection.Close;
    Exit;
  end;
  mSheet := SheetOfArea(ASection.AreaId);
  if mSheet < 0 then
  begin
    // Reiter, den Base nicht hat: eigener Reiter mit der Beschriftung des Katalogs (sonst die Id).
    FPage.AddSheetCaption(AreaSheetCaption(ASection.AreaId));
    mSheet := High(FPage.Sheets);
    FAreas := FAreas + [TPair<string, Integer>.Create(ASection.AreaId, mSheet)];
  end;
  FPage.ContinueSheet(mSheet);
  mBefore := Children(FPage.Boxes[mSheet]);
  mHost := TAtlasSettingsSectionHost.Create(Self);
  mHostRef := mHost;
  try
    ASection.Build(mHostRef);
  except
    on E: Exception do
    begin
      // Ein fehlerhafter Abschnitt darf den Optionsdialog nicht verhindern; er bleibt zu und wird gemeldet.
      mHost.Detach;
      TAtlasGuard.ReportProvider('settings:' + ASection.OwnerId, E);
      ASection.Close;
      Exit;
    end;
  end;
  // Knoten je Package (#1903): Die neuen Zeilen gehören dem Modul des Abschnitts.
  for mChild in Children(FPage.Boxes[mSheet]) do
  begin
    if not Contains(mBefore, mChild) then
    begin
      FPage.MarkSectionOwner(mChild, mNode);
    end;
  end;
  FSections := FSections + [ASection];
  FProviders := FProviders + [AProvider];
  FHosts := FHosts + [mHostRef];
end;

procedure TAtlasSettingsSectionsPart.AddBinding(const AName: string; AControl: TControl;
  AKind: TAtlasSettingsBindingKind; const AValues: TArray<string>);
begin
  FPage.BindValues(FBindings, AName, AControl, AKind, AValues);
  FPage.Marks.Bind(AControl, [AName]);
end;

function TAtlasSettingsSectionsPart.NameOf(const AKey: string): string;
begin
  Result := TAtlasSettingsStoreValues.PluginName(FPage.Catalog, AKey);
  if Result = '' then
  begin
    raise EAtlasSettingsKey.CreateFmt(cSectionKeyMissing, [AKey]);
  end;
end;

procedure TAtlasSettingsSectionsPart.MarkOwn(AControl: TControl; const AKeys: TArray<string>; AMark: Boolean);
var
  mNames: TArray<string>;
  mKey, mName: string;
begin
  if Length(AKeys) = 0 then
  begin
    Exit;
  end;
  mNames := nil;
  for mKey in AKeys do
  begin
    mNames := mNames + [NameOf(mKey)];
  end;
  FPage.Marks.Bind(AControl, mNames, AMark);
  for mName in mNames do
  begin
    FPage.Bind(mName, AControl);
  end;
end;

function TAtlasSettingsSectionsPart.Values(const AStore: IAtlasMemorySettingsStore): IAtlasSettingsValues;
begin
  Result := TAtlasSettingsStoreValues.Create(FPage.Catalog, AStore,
    TAtlasMemorySettingsStore.FromSettings(TAtlasPluginSettings.Defaults));
end;

procedure TAtlasSettingsSectionsPart.DropMissing;
var
  mCurrent: TArray<IInterface>;
  mKeep: TArray<IAtlasSettingsSection>;
  mKeepProviders: TArray<IAtlasSettingsSectionProvider>;
  mKeepHosts: TArray<IAtlasSettingsSectionHost>;
  mIndex: Integer;
  mItem: IInterface;
  mFound: Boolean;
begin
  // Ein abgemeldetes Modul erreicht danach nichts mehr (Regel 3): Abschnitt schließen und vergessen. Seine
  // Werte bleiben, gebundene Felder gehören der Seite. Neue Abschnitte zeigt erst die nächste Seite.
  mCurrent := nil;
  if TAtlasSettingsHost.Registry <> nil then
  begin
    mCurrent := TAtlasSettingsHost.Registry.FindAll(IAtlasSettingsSectionProvider);
  end;
  mKeep := nil;
  mKeepProviders := nil;
  mKeepHosts := nil;
  for mIndex := 0 to High(FSections) do
  begin
    mFound := False;
    for mItem in mCurrent do
    begin
      if SameInstance(mItem, FProviders[mIndex]) then
      begin
        mFound := True;
      end;
    end;
    if mFound then
    begin
      mKeep := mKeep + [FSections[mIndex]];
      mKeepProviders := mKeepProviders + [FProviders[mIndex]];
      mKeepHosts := mKeepHosts + [FHosts[mIndex]];
    end
    else
    begin
      (FHosts[mIndex] as IAtlasSettingsDetachable).Detach;
      FSections[mIndex].Close;
    end;
  end;
  FSections := mKeep;
  FProviders := mKeepProviders;
  FHosts := mKeepHosts;
end;

procedure TAtlasSettingsSectionsPart.RegistryChanged(const AChange: TAtlasRegistryChange);
begin
  if IsEqualGUID(AChange.IID, IAtlasSettingsSectionProvider) then
  begin
    DropMissing;
  end;
end;

procedure TAtlasSettingsSectionsPart.CloseAll;
var
  mIndex: Integer;
begin
  // Revoke löst den Rückruf: Danach erreicht keine Meldung der Registry die Seite mehr.
  if FWatchRegistration <> nil then
  begin
    FWatchRegistration.Revoke;
  end;
  FWatchRegistration := nil;
  for mIndex := 0 to High(FSections) do
  begin
    (FHosts[mIndex] as IAtlasSettingsDetachable).Detach;
    FSections[mIndex].Close;
  end;
  FSections := nil;
  FProviders := nil;
  FHosts := nil;
  if FBindings <> nil then
  begin
    FBindings.Clear;
  end;
end;

procedure TAtlasSettingsSectionsPart.Build;
var
  mItem: IInterface;
  mProvider: IAtlasSettingsSectionProvider;
  mRegistry: IAtlasModuleRegistry;
  mPending: TAtlasPendingSections;
  mIndex: Integer;
begin
  // Abschnitte der Module (#1455): in den Reiter ihrer Seite, hinter die Einstellungen von Base. Neue Reiter in der
  // Reihenfolge des Katalogs, nicht in der zufälligen Reihenfolge der Anmeldung.
  mRegistry := TAtlasSettingsHost.Registry;
  if mRegistry = nil then
  begin
    Exit;
  end;
  mPending := TAtlasPendingSections.Create(FPage.Catalog);
  try
    for mItem in mRegistry.FindAll(IAtlasSettingsSectionProvider) do
    begin
      if Supports(mItem, IAtlasSettingsSectionProvider, mProvider) then
      begin
        mPending.Add(mProvider, CreateSection(mProvider));
      end;
    end;
    for mIndex in mPending.Order do
    begin
      AddBuilt(mPending.Providers[mIndex], mPending.Sections[mIndex]);
    end;
  finally
    mPending.Free;
  end;
  FWatchRegistration := TAtlasSettingsHost.Subscribe(RegistryChanged);
end;

function TAtlasSettingsSectionsPart.ShowSettingArgument(const AName, AArgument: string): Boolean;
var
  mIndex: Integer;
  mKey: string;
  mSection: IAtlasSettingsSection;
begin
  Result := False;
  mIndex := FPage.Catalog.IndexOfName(AName);
  if mIndex < 0 then
  begin
    Exit;
  end;
  mKey := FPage.Catalog[mIndex].Key;
  for mSection in FSections do
  begin
    if mSection.Show(mKey, AArgument) then
    begin
      Exit(True);
    end;
  end;
end;

function TAtlasSettingsSectionsPart.Count: Integer;
begin
  Result := Length(FSections);
end;

end.
