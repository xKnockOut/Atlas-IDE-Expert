/// <summary>Mittlere Stufe der Optionsseite „Atlas“: Teile, Bindung, Markierung, Sprungziele und Sperren.</summary>
/// <remarks>
/// Mittlere Stufe der Optionsseite „Atlas“ (#227): Teile der Seite (je Bereich eine Klasse), Bindung der Elemente an
/// Plugin-Einstellungen, Markierung (Punkte, Zurücksetzen), Sprungziele (#628), zusammengehörige Zeilen und eigene
/// Sperren der Elemente. Die Teile kennen nur diese Stufe; Baum, Knoten und die Sperren durch Hauptschalter liefert
/// die Seite über die abstrakten Methoden.</remarks>
unit Atlas.IDE.Base.Settings.Hosting.Page.Host;

interface

uses
  System.Classes,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ComCtrls,
  Vcl.Forms,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Settings.Catalog,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Base.Settings.Hosting.Texts,
  Atlas.Vcl.Options.ChoiceBox,
  Atlas.IDE.Base.Settings.Contract.SectionPage,
  Atlas.IDE.Base.Settings.Hosting.Bindings,
  Atlas.IDE.Base.Settings.Hosting.Marks,
  Atlas.IDE.Base.Settings.Hosting.Page.Sheets;

const
  cPartMissing = 'Teil %s fehlt auf der Optionsseite'; // german-ok: Programmierfehler, nie in der Oberfläche

type
  TAtlasSettingsPageHost = class;

  /// <summary>Zeilen der Abschnitte eines Moduls → Id des Moduls (#1903: Knoten je Package). Zwischen BeginQueries
  /// und EndQueries antworten sie und die Bindungen aus einem einmal aufgebauten Stand der Lage (#2372): Filter und
  /// Sperren fragen für jedes Element der Seite, der Weg über alle Zeilen machte das quadratisch. Dazwischen keine
  /// Elemente umhängen.</summary>
  TAtlasSettingsSectionOwners = class
  private
    FOwners: TDictionary<TControl, string>;
    FMarks: TAtlasSettingsMarks;
    /// <summary>Tiefe von BeginQueries.</summary>
    FQueries: Integer;
    /// <summary>Module der Zeilen je Element samt Behältern darüber; nil, solange nicht gebraucht.</summary>
    FPlaces: TDictionary<TControl, TArray<string>>;
    /// <summary>Baut den Stand: je Element die Module der Abschnitte darüber.</summary>
    procedure BuildPlaces;
  public
    /// <summary>Leere Zuordnung zu den Markierungen AMarks.</summary>
    constructor Create(AMarks: TAtlasSettingsMarks);
    destructor Destroy; override;
    /// <summary>Merkt, dass AControl zum Abschnitt des Moduls AOwnerId gehört.</summary>
    procedure Mark(AControl: TControl; const AOwnerId: string);
    /// <summary>Vergisst AControl.</summary>
    procedure Remove(AControl: TControl);
    /// <summary>Module, deren Abschnitte AControl oder eins seiner Elemente angelegt haben.</summary>
    function OwnersIn(AControl: TControl): TArray<string>;
    /// <summary>Beginnt auch die Abfragen der Bindungen; verschachtelbar.</summary>
    procedure BeginQueries;
    /// <summary>Beendet eine Runde von BeginQueries.</summary>
    procedure EndQueries;
  end;

  /// <summary>Teil der Seite: baut die Elemente eines Bereichs, lädt und speichert sie. Die Bausteine (AddCheck,
  /// BindCheck …) reicht er an die Seite weiter, die Elemente gehören der Seite.</summary>
  TAtlasSettingsPagePart = class
  protected
    FPage: TAtlasSettingsPageHost;
    /// <summary>Neuer Reiter mit der Überschrift AId.</summary>
    procedure AddSheet(AId: TAtlasSettingsTextId);
    /// <summary>Neues Kästchen ACaption.</summary>
    function AddCheck(const ACaption: string): TCheckBox;
    /// <summary>Neue Fläche mit der Höhe AHeight.</summary>
    function AddPanel(AHeight: Integer): TWinControl;
    /// <summary>Neues Zahlenfeld ACaption.</summary>
    function AddNumber(const ACaption: string): TEdit;
    /// <summary>Neue Auswahl ACaption mit AItems.</summary>
    function AddChoice(const ACaption: string; const AItems: array of string): TAtlasChoiceBox;
    /// <summary>Neue Überschrift AId.</summary>
    procedure AddTitle(AId: TAtlasSettingsTextId);
    /// <summary>Neues Tastenfeld ACaption.</summary>
    function AddKey(const ACaption: string): TEdit;
    /// <summary>Neuer umbrechender Text ACaption mit der Höhe AHeight.</summary>
    function AddWrappedLabel(AHeight: Integer; const ACaption: string): TLabel;
    /// <summary>Neue Textzeile ACaption.</summary>
    function AddTextLine(const ACaption: string): TEdit;
    /// <summary>Neue Feldzeile AId mit AControl der Breite AWidth.</summary>
    function AddFieldRow(AId: TAtlasTextId; AControl: TWinControl; AWidth: Integer): TWinControl;
    /// <summary>Neuer Knopf AId in der Zeile AParent ab ALeft.</summary>
    function AddRowButton(AParent: TWinControl; ALeft, AWidth: Integer; AId: TAtlasTextId;
      AClick: TNotifyEvent): TButton;
    /// <summary>Neuer Knopf ACaption in Spalte AColumn von AParent.</summary>
    function AddColumnButton(AParent: TWinControl; AColumn: Integer; const ACaption: string;
      AClick: TNotifyEvent): TButton;
    /// <summary>True, wenn AControl ein Fenster hat und sich füllen lässt.</summary>
    function ListReady(AControl: TWinControl): Boolean;
    /// <summary>Bindet das Kästchen AControl an die Einstellung AName.</summary>
    function BindCheck(const AName: string; AControl: TCheckBox): TCheckBox;
    /// <summary>Bindet das Textfeld AControl an die Einstellung AName.</summary>
    function BindText(const AName: string; AControl: TEdit): TEdit;
    /// <summary>Bindet das Tastenfeld AControl an die Einstellung AName.</summary>
    function BindKey(const AName: string; AControl: TEdit): TEdit;
    /// <summary>ARow gehört zur Funktion von AAnchor.</summary>
    procedure Attach(ARow, AAnchor: TControl);
    /// <summary>Gibt AControl frei; eine Sperre durch den Hauptschalter bleibt.</summary>
    procedure Allow(AControl: TControl; AValue: Boolean);
  public
    /// <summary>Teil der Seite APage.</summary>
    constructor Create(APage: TAtlasSettingsPageHost);
    /// <summary>Werte ohne generische Bindung (Auswahl aus Namen, Listen aus Haken, abgeleitete Felder).</summary>
    procedure Load(const ASettings: TAtlasPluginSettings); virtual;
    /// <summary>Schreibt Werte ohne generische Bindung nach ASettings; ohne eigene Werte nichts.</summary>
    procedure Save(var ASettings: TAtlasPluginSettings); virtual;
    /// <summary>Markierung (Punkt, Zurücksetzen) der Elemente ohne generische Bindung; nach dem Aufbau.</summary>
    procedure BindMarks; virtual;
    /// <summary>Die Seite hat ein Fenster: Listen füllen.</summary>
    procedure WindowReady; virtual;
    /// <summary>Reiter ASheet wird zum ersten Mal gezeigt; ohne Abfrage nichts.</summary>
    procedure SheetShown(ASheet: TTabSheet); virtual;
    /// <summary>Eigene Knoten im Baum, nachdem die Seite die Bereiche verteilt hat.</summary>
    procedure AddNodePages; virtual;
  end;

  TAtlasSettingsPageHost = class(TAtlasSettingsPageSheets)
  protected
    /// <summary>Teile in der Reihenfolge des Aufbaus; Laden und Speichern folgen ihr.</summary>
    FParts: TObjectList<TAtlasSettingsPagePart>;
    /// <summary>Einfache Elemente der Seite an ihren Plugin-Einstellungen: Laden und Speichern über den Namen.
    /// </summary>
    FBindings: TAtlasSettingsBindings;
    /// <summary>Schlüssel und Steuerelement für Reveal (#628).</summary>
    FRevealKeys: TArray<string>;
    FRevealControls: TArray<TControl>;
    FMarks: TAtlasSettingsMarks;
    FCatalog: TAtlasSettingsCatalog;
    /// <summary>Zeile ohne eigene Einstellung → Element, zu dem sie gehört (Liste und Knöpfe einer Funktion).</summary>
    FAttached: TDictionary<TControl, TControl>;
    /// <summary>Von der Seite selbst abgeschaltet (Liste leer, kein Server); bleibt aus, auch ohne Sperre.</summary>
    FOwnOff: TDictionary<TControl, Byte>;
    /// <summary>Durch einen Hauptschalter gesperrt.</summary>
    FLockedControls: TDictionary<TControl, Byte>;
    FSectionOwners: TAtlasSettingsSectionOwners;
  private
    /// <summary>Markierung geändert: Punkte auffrischen.</summary>
    procedure MarksChanged(Sender: TObject);
    /// <summary>Seite zurücksetzen.</summary>
    procedure MarksResetPage(Sender: TObject);
  protected
    /// <summary>Freigegebene Zeilen aus FSectionOwners nehmen (Abschnitt eines Moduls geschlossen).</summary>
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <summary>Teil der Klasse T; jeder Teil steht einmal auf der Seite.</summary>
    function Part<T: TAtlasSettingsPagePart>: T;
    /// <summary>Hängt den Teil APart an.</summary>
    procedure AddPart(APart: TAtlasSettingsPagePart);
    /// <summary>AControl hat der Abschnitt des Moduls AOwnerId angelegt (#1903).</summary>
    procedure MarkSectionOwner(AControl: TControl; const AOwnerId: string);
    /// <summary>Module, deren Abschnitte AControl oder eins seiner Elemente angelegt haben.</summary>
    function SectionOwnersIn(AControl: TControl): TArray<string>;
    /// <summary>ARow (ohne eigene Einstellung) gehört zur Funktion von AAnchor: gleicher Rahmen, gleiche Sperre.
    /// </summary>
    procedure Attach(ARow, AAnchor: TControl);
    /// <summary>Sperrt AControl oder gibt es frei; eigene Abschaltung bleibt.</summary>
    procedure SetLocked(AControl: TControl; ALocked: Boolean);
    /// <summary>Statt Enabled := AValue: Eine Sperre durch den Hauptschalter bleibt bestehen.</summary>
    procedure Allow(AControl: TControl; AValue: Boolean);
    /// <summary>Merkt AControl als Sprungziel zu AKey.</summary>
    procedure Bind(const AKey: string; AControl: TControl);
    /// <summary>Bindet AControl an die Plugin-Einstellung AName (Registry-Name); liefert AControl.</summary>
    function BindCheck(const AName: string; AControl: TCheckBox): TCheckBox;
    /// <summary>Bindet das Textfeld AControl an die Einstellung AName.</summary>
    function BindText(const AName: string; AControl: TEdit): TEdit;
    /// <summary>Bindet das Tastenfeld AControl an die Einstellung AName.</summary>
    function BindKey(const AName: string; AControl: TEdit): TEdit;
    /// <summary>Bindet AControl der Art AKind an die Einstellung AName in ABindings.</summary>
    procedure BindValues(ABindings: TAtlasSettingsBindings; const AName: string; AControl: TControl;
      AKind: TAtlasSettingsBindingKind; const AValues: TArray<string>);
    /// <summary>Katalog der Einstellungen, angelegt beim ersten Gebrauch.</summary>
    function Catalog: TAtlasSettingsCatalog;
    /// <summary>Gebundenes Element der Einstellung AName (Registry-Name); nil ohne (Modul fehlt).</summary>
    function ControlOfSetting(const AName: string): TControl;
    /// <summary>Steuerelement zu AKey; nil, wenn die Seite den Schlüssel nicht kennt.</summary>
    function ControlOf(const AKey: string): TControl;
    /// <summary>Index der Seite, auf der AControl liegt.</summary>
    function PageOf(AControl: TControl): Integer; virtual; abstract;
    /// <summary>Zeigt die Seite AIndex.</summary>
    procedure SelectPage(AIndex: Integer); virtual; abstract;
    /// <summary>Frischt die Punkte geänderter Werte auf.</summary>
    procedure RefreshMarks; virtual; abstract;
    /// <summary>Lädt alle Werte aus ASettings.</summary>
    procedure LoadFrom(const ASettings: TAtlasPluginSettings); virtual; abstract;
    /// <summary>Einstellungen nach dem Stand der Seite.</summary>
    function CurrentSettings: TAtlasPluginSettings; virtual; abstract;
    /// <summary>Setzt die gezeigte Seite zurück.</summary>
    procedure ResetPage; virtual; abstract;
    /// <summary>Setzt die Einstellungen ANames zurück.</summary>
    procedure ResetNames(const ANames: TArray<string>); virtual; abstract;
    /// <summary>Kasten der Seite des Knotens ANode im Bereich AArea; legt sie bei Bedarf an.</summary>
    function NodeBox(AArea: Integer; const ANode, ACaption: string): TScrollBox; virtual; abstract;
    /// <summary>Zeigt die Einstellung AKey (Name der Plugin-Einstellung, #628): Reiter, ins Bild rollen, Fokus,
    /// Zeile fett. False, wenn die Seite den Schlüssel nicht kennt.</summary>
    function Reveal(const AKey: string): Boolean; virtual; abstract;
    /// <summary>Zum Testen: Übertragen (#723).</summary>
    property Marks: TAtlasSettingsMarks read FMarks;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Vcl.Options.Group;

{ TAtlasSettingsSectionOwners }

constructor TAtlasSettingsSectionOwners.Create(AMarks: TAtlasSettingsMarks);
begin
  inherited Create;
  FMarks := AMarks;
  FOwners := TDictionary<TControl, string>.Create;
end;

destructor TAtlasSettingsSectionOwners.Destroy;
begin
  FreeAndNil(FPlaces);
  FreeAndNil(FOwners);
  inherited Destroy;
end;

procedure TAtlasSettingsSectionOwners.Mark(AControl: TControl; const AOwnerId: string);
begin
  FOwners.AddOrSetValue(AControl, AOwnerId);
  FreeAndNil(FPlaces);
end;

procedure TAtlasSettingsSectionOwners.Remove(AControl: TControl);
begin
  FOwners.Remove(AControl);
  FreeAndNil(FPlaces);
end;

procedure TAtlasSettingsSectionOwners.BeginQueries;
begin
  Inc(FQueries);
  FMarks.BeginQueries;
end;

procedure TAtlasSettingsSectionOwners.EndQueries;
begin
  FMarks.EndQueries;
  Dec(FQueries);
  if FQueries <= 0 then
  begin
    FQueries := 0;
    FreeAndNil(FPlaces);
  end;
end;

procedure TAtlasSettingsSectionOwners.BuildPlaces;
var
  mPair: TPair<TControl, string>;
  mParent: TControl;
  mOwners: TArray<string>;
begin
  FreeAndNil(FPlaces);
  FPlaces := TDictionary<TControl, TArray<string>>.Create;
  for mPair in FOwners do
  begin
    mParent := mPair.Key;
    while mParent <> nil do
    begin
      if not FPlaces.TryGetValue(mParent, mOwners) then
      begin
        mOwners := nil;
      end;
      FPlaces.AddOrSetValue(mParent, mOwners + [mPair.Value]);
      mParent := mParent.Parent;
    end;
  end;
end;

function TAtlasSettingsSectionOwners.OwnersIn(AControl: TControl): TArray<string>;
var
  mPair: TPair<TControl, string>;
  mParent: TControl;
begin
  Result := nil;
  if FQueries > 0 then
  begin
    if FPlaces = nil then
    begin
      BuildPlaces;
    end;
    if (AControl = nil) or not FPlaces.TryGetValue(AControl, Result) then
    begin
      Result := nil;
    end;
    Exit;
  end;
  for mPair in FOwners do
  begin
    mParent := mPair.Key;
    while (mParent <> nil) and (mParent <> AControl) do
    begin
      mParent := mParent.Parent;
    end;
    if mParent <> nil then
    begin
      Result := Result + [mPair.Value];
    end;
  end;
end;

{ TAtlasSettingsPagePart }

constructor TAtlasSettingsPagePart.Create(APage: TAtlasSettingsPageHost);
begin
  inherited Create;
  FPage := APage;
end;

procedure TAtlasSettingsPagePart.AddSheet(AId: TAtlasSettingsTextId);
begin
  FPage.AddSheet(AId);
end;

function TAtlasSettingsPagePart.AddCheck(const ACaption: string): TCheckBox;
begin
  Result := FPage.AddCheck(ACaption);
end;

function TAtlasSettingsPagePart.AddPanel(AHeight: Integer): TWinControl;
begin
  Result := FPage.AddPanel(AHeight);
end;

function TAtlasSettingsPagePart.AddNumber(const ACaption: string): TEdit;
begin
  Result := FPage.AddNumber(ACaption);
end;

function TAtlasSettingsPagePart.AddChoice(const ACaption: string; const AItems: array of string): TAtlasChoiceBox;
begin
  Result := FPage.AddChoice(ACaption, AItems);
end;

procedure TAtlasSettingsPagePart.AddTitle(AId: TAtlasSettingsTextId);
begin
  FPage.AddTitle(AId);
end;

function TAtlasSettingsPagePart.AddKey(const ACaption: string): TEdit;
begin
  Result := FPage.AddKey(ACaption);
end;

function TAtlasSettingsPagePart.AddWrappedLabel(AHeight: Integer; const ACaption: string): TLabel;
begin
  Result := FPage.AddWrappedLabel(AHeight, ACaption);
end;

function TAtlasSettingsPagePart.AddTextLine(const ACaption: string): TEdit;
begin
  Result := FPage.AddTextLine(ACaption);
end;

function TAtlasSettingsPagePart.AddFieldRow(AId: TAtlasTextId; AControl: TWinControl; AWidth: Integer): TWinControl;
begin
  Result := FPage.AddFieldRow(AId, AControl, AWidth);
end;

function TAtlasSettingsPagePart.AddRowButton(AParent: TWinControl; ALeft, AWidth: Integer; AId: TAtlasTextId;
  AClick: TNotifyEvent): TButton;
begin
  Result := FPage.AddRowButton(AParent, ALeft, AWidth, AId, AClick);
end;

function TAtlasSettingsPagePart.AddColumnButton(AParent: TWinControl; AColumn: Integer; const ACaption: string;
  AClick: TNotifyEvent): TButton;
begin
  Result := FPage.AddColumnButton(AParent, AColumn, ACaption, AClick);
end;

function TAtlasSettingsPagePart.ListReady(AControl: TWinControl): Boolean;
begin
  Result := FPage.ListReady(AControl);
end;

function TAtlasSettingsPagePart.BindCheck(const AName: string; AControl: TCheckBox): TCheckBox;
begin
  Result := FPage.BindCheck(AName, AControl);
end;

function TAtlasSettingsPagePart.BindText(const AName: string; AControl: TEdit): TEdit;
begin
  Result := FPage.BindText(AName, AControl);
end;

function TAtlasSettingsPagePart.BindKey(const AName: string; AControl: TEdit): TEdit;
begin
  Result := FPage.BindKey(AName, AControl);
end;

procedure TAtlasSettingsPagePart.Attach(ARow, AAnchor: TControl);
begin
  FPage.Attach(ARow, AAnchor);
end;

procedure TAtlasSettingsPagePart.Allow(AControl: TControl; AValue: Boolean);
begin
  FPage.Allow(AControl, AValue);
end;

procedure TAtlasSettingsPagePart.Load(const ASettings: TAtlasPluginSettings);
begin
  // Ohne eigene Werte: alles über die generische Bindung.
end;

procedure TAtlasSettingsPagePart.Save(var ASettings: TAtlasPluginSettings);
begin
  // Ohne eigene Werte: alles über die generische Bindung.
end;

procedure TAtlasSettingsPagePart.BindMarks;
begin
  // Ohne eigene Elemente: Die generische Bindung markiert.
end;

procedure TAtlasSettingsPagePart.WindowReady;
begin
  // Ohne Listen, die ein Fenster brauchen.
end;

procedure TAtlasSettingsPagePart.SheetShown(ASheet: TTabSheet);
begin
  // Kein Reiter, der beim ersten Zeigen etwas abfragt.
end;

procedure TAtlasSettingsPagePart.AddNodePages;
begin
  // Keine eigenen Knoten.
end;

{ TAtlasSettingsPageHost }

constructor TAtlasSettingsPageHost.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FParts := TObjectList<TAtlasSettingsPagePart>.Create;
  FAttached := TDictionary<TControl, TControl>.Create;
  FBindings := TAtlasSettingsBindings.Create;
  // Mengen (#2372): Sperren fragt sie für jedes Element der Seite; eine Liste suchte dafür jedes Mal von vorn.
  FOwnOff := TDictionary<TControl, Byte>.Create;
  FLockedControls := TDictionary<TControl, Byte>.Create;
  FMarks := TAtlasSettingsMarks.Create(Self);
  FSectionOwners := TAtlasSettingsSectionOwners.Create(FMarks);
  FMarks.OnChanged := MarksChanged;
  FMarks.OnResetPage := MarksResetPage;
  FMarks.OnReset :=
    procedure(ANames: TArray<string>)
    begin
      ResetNames(ANames);
    end;
end;

destructor TAtlasSettingsPageHost.Destroy;
begin
  // Ereignisse der Elemente zeigen auf Methoden der Teile: Mit csDestroying melden die Elemente nichts mehr.
  Destroying;
  FreeAndNil(FParts);
  FreeAndNil(FCatalog);
  FreeAndNil(FAttached);
  FreeAndNil(FOwnOff);
  FreeAndNil(FLockedControls);
  FreeAndNil(FSectionOwners);
  FreeAndNil(FBindings);
  inherited Destroy;
end;

procedure TAtlasSettingsPageHost.Notification(AComponent: TComponent; Operation: TOperation);
begin
  // Beim Abbau der Seite meldet jedes freigegebene Element sich hier ab, und TComponent.Notification reichte das
  // an alle übrigen Elemente der Seite weiter: bei tausenden Zeilen quadratisch (Hänger beim Schließen der
  // Optionen). Die übrigen Elemente werden gleich mit freigegeben; Verweise zwischen ihnen hält die VCL über
  // FreeNotification, nicht über diese Weitergabe. Nur die eigene Anmeldung lösen.
  if csDestroying in ComponentState then
  begin
    if Operation = opRemove then
    begin
      RemoveFreeNotification(AComponent);
      // Was TControl.Notification sonst selbst löst.
      if AComponent = PopupMenu then
      begin
        PopupMenu := nil;
      end;
      if AComponent = CustomHint then
      begin
        CustomHint := nil;
      end;
    end;
  end
  else
  begin
    inherited Notification(AComponent, Operation);
  end;
  if (Operation = opRemove) and (FSectionOwners <> nil) and (AComponent is TControl) then
  begin
    FSectionOwners.Remove(TControl(AComponent));
  end;
end;

procedure TAtlasSettingsPageHost.MarksChanged(Sender: TObject);
begin
  RefreshMarks;
end;

procedure TAtlasSettingsPageHost.MarksResetPage(Sender: TObject);
begin
  ResetPage;
end;

function TAtlasSettingsPageHost.Part<T>: T;
var
  mPart: TAtlasSettingsPagePart;
begin
  for mPart in FParts do
  begin
    if mPart is T then
    begin
      Exit(T(mPart));
    end;
  end;
  raise EInvalidOperation.CreateFmt(cPartMissing, [T.ClassName]);
end;

procedure TAtlasSettingsPageHost.AddPart(APart: TAtlasSettingsPagePart);
begin
  FParts.Add(APart);
end;

procedure TAtlasSettingsPageHost.MarkSectionOwner(AControl: TControl; const AOwnerId: string);
begin
  FSectionOwners.Mark(AControl, AOwnerId);
  AControl.FreeNotification(Self);
end;

function TAtlasSettingsPageHost.SectionOwnersIn(AControl: TControl): TArray<string>;
begin
  Result := FSectionOwners.OwnersIn(AControl);
end;

procedure TAtlasSettingsPageHost.Attach(ARow, AAnchor: TControl);
begin
  if (ARow <> nil) and (AAnchor <> nil) then
  begin
    FAttached.AddOrSetValue(ARow, AAnchor);
  end;
end;

procedure TAtlasSettingsPageHost.SetLocked(AControl: TControl; ALocked: Boolean);
var
  mIndex: Integer;
begin
  if AControl = nil then
  begin
    Exit;
  end;
  if not ALocked then
  begin
    FLockedControls.Remove(AControl);
  end
  else
  begin
    FLockedControls.AddOrSetValue(AControl, 0);
  end;
  AControl.Enabled := not ALocked and not FOwnOff.ContainsKey(AControl);
  if (AControl is TWinControl) and not (AControl is TAtlasSettingsGroup) then
  begin
    for mIndex := 0 to TWinControl(AControl).ControlCount - 1 do
    begin
      SetLocked(TWinControl(AControl).Controls[mIndex], ALocked);
    end;
  end;
end;

procedure TAtlasSettingsPageHost.Allow(AControl: TControl; AValue: Boolean);
begin
  // Eigene Logik der Seite (Liste leer, Server fehlt); eine Sperre durch den Hauptschalter bleibt bestehen.
  if AValue then
  begin
    FOwnOff.Remove(AControl);
  end
  else
  begin
    FOwnOff.AddOrSetValue(AControl, 0);
  end;
  AControl.Enabled := AValue and not FLockedControls.ContainsKey(AControl);
end;

procedure TAtlasSettingsPageHost.Bind(const AKey: string; AControl: TControl);
begin
  if AControl = nil then
  begin
    Exit;
  end;
  FRevealKeys := FRevealKeys + [AKey];
  FRevealControls := FRevealControls + [AControl];
end;

function TAtlasSettingsPageHost.BindCheck(const AName: string; AControl: TCheckBox): TCheckBox;
begin
  BindValues(FBindings, AName, AControl, sbkCheck, nil);
  Result := AControl;
end;

function TAtlasSettingsPageHost.BindText(const AName: string; AControl: TEdit): TEdit;
begin
  BindValues(FBindings, AName, AControl, sbkText, nil);
  Result := AControl;
end;

function TAtlasSettingsPageHost.BindKey(const AName: string; AControl: TEdit): TEdit;
begin
  BindValues(FBindings, AName, AControl, sbkShortcut, nil);
  Result := AControl;
end;

procedure TAtlasSettingsPageHost.BindValues(ABindings: TAtlasSettingsBindings; const AName: string; AControl: TControl;
  AKind: TAtlasSettingsBindingKind; const AValues: TArray<string>);
begin
  ABindings.Add(AName, AControl, AKind, AValues);
  Bind(AName, AControl);
end;

function TAtlasSettingsPageHost.Catalog: TAtlasSettingsCatalog;
begin
  Result := TAtlasSettingsCatalog.Lazy(FCatalog);
end;

function TAtlasSettingsPageHost.ControlOfSetting(const AName: string): TControl;
begin
  Result := FMarks.ControlOfName(AName);
end;

function TAtlasSettingsPageHost.ControlOf(const AKey: string): TControl;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FRevealKeys) do
  begin
    if SameText(FRevealKeys[mIndex], AKey) then
    begin
      Exit(FRevealControls[mIndex]);
    end;
  end;
  Result := nil;
end;

end.
