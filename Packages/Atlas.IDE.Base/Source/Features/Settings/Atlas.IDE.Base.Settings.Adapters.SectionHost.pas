/// <summary>Bausteine der Optionsseite für einen Abschnitt eines Moduls.</summary>
/// <remarks>
/// IAtlasSettingsSectionHost (#1455) über die Bausteine der Seite (IAtlasSettingsSectionPage): legt Elemente an und
/// verbindet sie mit den Schlüsseln der Einstellungen. Ist die Seite geschlossen, tut er nichts mehr.</remarks>
unit Atlas.IDE.Base.Settings.Adapters.SectionHost;

interface

uses
  System.Classes,
  Atlas.IDE.Base.Foundation.SettingsSections,
  Atlas.IDE.Base.Settings.Contract.SectionPage;

type
  TAtlasSettingsSectionHost = class(TInterfacedObject, IAtlasSettingsSectionHost)
  private
    FPage: IAtlasSettingsSectionPage;
    /// <summary>Bindet AControl an die Einstellung AName und gibt es zurück.</summary>
    function Bound(const AName: string; AControl: TComponent; AKind: TAtlasSettingsBindingKind;
      const AValues: TArray<string>): TComponent;
    /// <summary>Verbindet das eigene Element AControl eines Abschnitts mit AKeys und gibt es zurück.</summary>
    function Own(AControl: TComponent; const AKeys: TArray<string>): TComponent;
  public
    /// <summary>Bausteine über die Seite APage.</summary>
    constructor Create(const APage: IAtlasSettingsSectionPage);
    /// <inheritdoc/>
    procedure AddTitle(const ACaption: string);
    /// <inheritdoc/>
    function AddHint(const AText: string; AHeight: Integer): TComponent;
    /// <inheritdoc/>
    function AddSwitch(const AKey, ACaption: string): TComponent;
    /// <inheritdoc/>
    function AddModuleSwitch(const AKey: string): TComponent;
    /// <inheritdoc/>
    function AddNumber(const AKey, ACaption: string): TComponent;
    /// <inheritdoc/>
    function AddText(const AKey, ACaption: string): TComponent;
    /// <inheritdoc/>
    function AddChoice(const AKey, ACaption: string; const ACaptions, AValues: TArray<string>): TComponent;
    /// <inheritdoc/>
    function AddKey(const AKey, ACaption: string): TComponent;
    /// <inheritdoc/>
    function AddOwnCheck(const ACaption: string; const AKeys: TArray<string>): TComponent;
    /// <inheritdoc/>
    function AddOwnNumber(const ACaption: string; const AKeys: TArray<string>): TComponent;
    /// <inheritdoc/>
    function AddOwnText(const ACaption: string; const AKeys: TArray<string>): TComponent;
    /// <inheritdoc/>
    function AddOwnChoice(const ACaption: string; const ACaptions, AKeys: TArray<string>): TComponent;
    /// <inheritdoc/>
    procedure ShareKeys(AControl: TComponent; const AKeys: TArray<string>);
    /// <inheritdoc/>
    function AddRow(AHeight: Integer; const AKeys: TArray<string>): TComponent;
    /// <inheritdoc/>
    procedure Attach(ARow, AAnchor: TComponent);
    /// <inheritdoc/>
    procedure Changed;
    /// <inheritdoc/>
    procedure Allow(AControl: TComponent; AEnabled: Boolean);
    /// <inheritdoc/>
    function ListReady(AControl: TComponent): Boolean;
    /// <inheritdoc/>
    function Reveal(const AKey: string): Boolean;
    /// <inheritdoc/>
    function Shows(const AKey: string): Boolean;
  end;

implementation

uses
  Atlas.Plugin.Settings.Contract.Store;

const
  cSectionChoiceMismatch = 'Auswahl %s: Anzeige und Werte verschieden lang';

{ TAtlasSettingsSectionHost }

constructor TAtlasSettingsSectionHost.Create(const APage: IAtlasSettingsSectionPage);
begin
  inherited Create;
  FPage := APage;
end;

function TAtlasSettingsSectionHost.Bound(const AName: string; AControl: TComponent; AKind: TAtlasSettingsBindingKind;
  const AValues: TArray<string>): TComponent;
begin
  FPage.Bind(AName, AControl, AKind, AValues);
  Result := AControl;
end;

function TAtlasSettingsSectionHost.Own(AControl: TComponent; const AKeys: TArray<string>): TComponent;
begin
  FPage.Mark(AControl, AKeys, True);
  Result := AControl;
end;

procedure TAtlasSettingsSectionHost.AddTitle(const ACaption: string);
begin
  FPage.AddTitle(ACaption);
end;

function TAtlasSettingsSectionHost.AddHint(const AText: string; AHeight: Integer): TComponent;
begin
  Result := FPage.AddHint(AText, AHeight);
end;

function TAtlasSettingsSectionHost.AddSwitch(const AKey, ACaption: string): TComponent;
var
  mName: string;
begin
  Result := nil;
  if FPage.IsOpen then
  begin
    mName := FPage.NameOf(AKey);
    Result := Bound(mName, FPage.AddCheck(ACaption), sbkCheck, nil);
  end;
end;

function TAtlasSettingsSectionHost.AddModuleSwitch(const AKey: string): TComponent;
begin
  Result := nil;
  if FPage.IsOpen then
  begin
    // Ein Schlüssel, den der Katalog nicht kennt, trägt sich selbst als Beschriftung.
    Result := AddSwitch(AKey, FPage.CaptionOf(FPage.NameOf(AKey), AKey));
  end;
end;

function TAtlasSettingsSectionHost.AddNumber(const AKey, ACaption: string): TComponent;
var
  mName: string;
begin
  Result := nil;
  if FPage.IsOpen then
  begin
    mName := FPage.NameOf(AKey);
    Result := Bound(mName, FPage.AddNumber(ACaption), sbkText, nil);
  end;
end;

function TAtlasSettingsSectionHost.AddText(const AKey, ACaption: string): TComponent;
var
  mName: string;
begin
  Result := nil;
  if FPage.IsOpen then
  begin
    mName := FPage.NameOf(AKey);
    Result := Bound(mName, FPage.AddText(ACaption), sbkText, nil);
  end;
end;

function TAtlasSettingsSectionHost.AddChoice(const AKey, ACaption: string;
  const ACaptions, AValues: TArray<string>): TComponent;
var
  mName: string;
begin
  Result := nil;
  if not FPage.IsOpen then
  begin
    Exit;
  end;
  if Length(ACaptions) <> Length(AValues) then
  begin
    raise EAtlasSettingsKey.CreateFmt(cSectionChoiceMismatch, [AKey]);
  end;
  mName := FPage.NameOf(AKey);
  Result := Bound(mName, FPage.AddChoice(ACaption, ACaptions), sbkChoice, AValues);
end;

function TAtlasSettingsSectionHost.AddKey(const AKey, ACaption: string): TComponent;
var
  mName: string;
begin
  Result := nil;
  if FPage.IsOpen then
  begin
    mName := FPage.NameOf(AKey);
    Result := Bound(mName, FPage.AddKey(ACaption), sbkShortcut, nil);
  end;
end;

function TAtlasSettingsSectionHost.AddOwnCheck(const ACaption: string; const AKeys: TArray<string>): TComponent;
begin
  Result := Own(FPage.AddCheck(ACaption), AKeys);
end;

function TAtlasSettingsSectionHost.AddOwnNumber(const ACaption: string; const AKeys: TArray<string>): TComponent;
begin
  Result := Own(FPage.AddNumber(ACaption), AKeys);
end;

function TAtlasSettingsSectionHost.AddOwnText(const ACaption: string; const AKeys: TArray<string>): TComponent;
begin
  Result := Own(FPage.AddText(ACaption), AKeys);
end;

function TAtlasSettingsSectionHost.AddOwnChoice(const ACaption: string;
  const ACaptions, AKeys: TArray<string>): TComponent;
begin
  Result := Own(FPage.AddChoice(ACaption, ACaptions), AKeys);
end;

procedure TAtlasSettingsSectionHost.ShareKeys(AControl: TComponent; const AKeys: TArray<string>);
begin
  FPage.Mark(AControl, AKeys, False);
end;

function TAtlasSettingsSectionHost.AddRow(AHeight: Integer; const AKeys: TArray<string>): TComponent;
begin
  // Die Bindung hängt an der Zeile der Seite, nie an Elementen des Moduls: Die gibt das Modul in Close frei.
  Result := Own(FPage.AddRow(AHeight), AKeys);
end;

procedure TAtlasSettingsSectionHost.Attach(ARow, AAnchor: TComponent);
begin
  FPage.Attach(ARow, AAnchor);
end;

procedure TAtlasSettingsSectionHost.Changed;
begin
  FPage.Changed;
end;

procedure TAtlasSettingsSectionHost.Allow(AControl: TComponent; AEnabled: Boolean);
begin
  FPage.Allow(AControl, AEnabled);
end;

function TAtlasSettingsSectionHost.ListReady(AControl: TComponent): Boolean;
begin
  Result := FPage.ListReady(AControl);
end;

function TAtlasSettingsSectionHost.Reveal(const AKey: string): Boolean;
begin
  Result := FPage.Reveal(AKey);
end;

function TAtlasSettingsSectionHost.Shows(const AKey: string): Boolean;
begin
  Result := FPage.Shows(AKey);
end;

end.
