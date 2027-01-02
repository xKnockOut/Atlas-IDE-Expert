/// <summary>Übersicht „Atlas“ unter Tools › Optionen: Stand der Packages und Suche über alle Einstellungen.</summary>
/// <remarks>
/// Übersicht „Atlas“ unter Tools › Optionen (#1903): oben der Stand der Packages (installiert, eingeschaltet),
/// darunter eine Suche über alle Einstellungen. Einen Hauptschalter für ganz Atlas gibt es nicht; die Code Insight
/// von Atlas schaltet Base › Allgemein, jedes Modul seinen Modulschalter. Ein Treffer nennt den Knoten, in dem die
/// Einstellung steht (Module › &lt;Package&gt; › &lt;Bereich&gt;). Die Einstellungen selbst stehen in den Knoten unter
/// „Module“. Reine VCL; den Namen eines Moduls zu seinem Schalter liefert die IDE-Schicht (OnModuleName).
/// Suche (#1884, settings.search): Rangfolge, Synonyme, Tippfehler und Zustand je Treffer aus
/// Atlas.IDE.Base.Framework.SettingsTools.Search; nur installierte Packages (OnInstalled), Zustand nach OnSettings.
/// Enter im Feld öffnet den ersten Treffer. Treffer unter den globalen Server-Einstellungen (Dialog „Weitere globale
/// Einstellungen“) nennen Server und Seite und öffnen über OnOpenGlobal diesen Dialog.</remarks>
unit Atlas.IDE.Base.Settings.Hosting.Overview;

interface

uses
  System.Classes,
  System.SysUtils,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Atlas.Text.TestSeam,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Settings.Catalog,
  Atlas.Plugin.Settings.Groups,
  Atlas.IDE.Base.Framework.SettingsTools.Search;

type
  TAtlasSettingsOverview = class(TFrame)
  private const
    cMaxHits = 30;
  private
    FCatalog: TAtlasSettingsCatalog;
    FGroups: TAtlasSettingsGroups;
    FPackages: TLabel;
    FSearch: TEdit;
    FHits: TPanel;
    FOnModuleName: TFunc<string, string>;
    FOnOpen: TProc<string, string>;
    FHitNames: TArray<string>;
    FHitModules: TArray<string>;
    FHitGlobals: TArray<Boolean>;
    FOnOpenGlobal: TProc<string>;
    FSearchCaption: TLabel;
    FOnInstalled: TAtlasModuleInstalled;
    FOnSettings: TFunc<TAtlasPluginSettings>;
    /// <summary>Enter in der Suche: öffnet den ersten Treffer.</summary>
    procedure SearchKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Text des Treffers AHit mit Pfad.</summary>
    function HitText(const AHit: TAtlasSettingHit): string;
    /// <summary>Treffer geklickt: öffnet seine Seite.</summary>
    procedure HitClick(Sender: TObject);
    /// <summary>Verweis geklickt: öffnet die Übersicht der Packages.</summary>
    procedure PackagesClick(Sender: TObject);
    /// <summary>Macht ALabel zum Verweis.</summary>
    class procedure MakeLink(ALabel: TLabel); static;
    /// <summary>Setzt AControl mit der Höhe AHeight an ATop und rückt ATop weiter.</summary>
    procedure AddRow(var ATop: Integer; AControl: TControl; AHeight: Integer);
    /// <summary>Suchtext geändert: zeigt die Treffer neu.</summary>
    procedure SearchChange(Sender: TObject);
    /// <summary>Anzeigename des Moduls zum Schalter ASwitch.</summary>
    function ModuleName(const ASwitch: string): string;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <summary>Stand der Packages: installiert von bekannt, davon eingeschaltet.</summary>
    procedure Load(AInstalled, AKnown, ASwitchedOn: Integer);
    /// <summary>Zeile mit dem Stand der Packages (für Tests).</summary>
    [TestSeam]
    function PackagesText: string;
    /// <summary>Text der Suche setzen (Tests) und Treffer zeigen.</summary>
    [TestSeam]
    procedure SearchFor(const AText: string);
    /// <summary>Zeilen der Treffer (für Tests).</summary>
    [TestSeam]
    function HitTexts: TArray<string>;
    /// <summary>Wie ein Klick auf den Treffer AIndex: öffnet ihn (Enter im Suchfeld, auch für Tests).</summary>
    procedure ClickHit(AIndex: Integer);
    /// <summary>Wie ein Klick auf den Verweis der Packages (für Tests).</summary>
    [TestSeam]
    procedure ClickPackages;
    /// <summary>Suche zeigen bzw. verbergen (settings.search, #1884).</summary>
    procedure SetSearchAvailable(AValue: Boolean);
    /// <summary>Anzeigename eines Moduls zu seinem Schalter.</summary>
    property OnModuleName: TFunc<string, string> read FOnModuleName write FOnModuleName;
    /// <summary>Ist das Package mit diesem Modulschalter installiert? nil = alle.</summary>
    property OnInstalled: TAtlasModuleInstalled read FOnInstalled write FOnInstalled;
    /// <summary>Gespeicherte Werte für den Zustand der Treffer; nil = ohne Zustand.</summary>
    property OnSettings: TFunc<TAtlasPluginSettings> read FOnSettings write FOnSettings;
    /// <summary>Klick: Einstellung (Name) und Modulschalter ihres Knotens; Name '' = Knoten „Module“.</summary>
    property OnOpen: TProc<string, string> read FOnOpen write FOnOpen;
    /// <summary>Klick auf eine globale Server-Einstellung: ihr Pfad in settings.json.</summary>
    property OnOpenGlobal: TProc<string> read FOnOpenGlobal write FOnOpenGlobal;
  end;

implementation

{$R *.dfm}

uses
  Atlas.Vcl.Controls.FilterBar,
  Winapi.Windows,
  System.UITypes,
  Vcl.Graphics,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Base.Settings.Hosting.Texts;

const
  /// <summary>Rand links und rechts sowie Oberkante der ersten Zeile.</summary>
  cMargin = 12;
  /// <summary>Höhen der Zeilen: Titel, Verweis auf die Packages, Beschriftung der Suche, Suchfeld, Treffer.</summary>
  cTitleHeight = 24;
  cPackagesHeight = 30;
  cSearchCaptionHeight = 20;
  cSearchHeight = 30;
  cHitHeight = 20;

{ TAtlasSettingsOverview }

constructor TAtlasSettingsOverview.Create(AOwner: TComponent);
var
  mTop: Integer;
  mLabel: TLabel;
  mSearchBar: TAtlasFilterBar;
begin
  inherited Create(AOwner);
  FCatalog := TAtlasSettingsCatalog.CreateDefault;
  FGroups := TAtlasSettingsGroups.Create(FCatalog);
  mTop := cMargin;
  mLabel := TLabel.Create(Self);
  mLabel.Caption := TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsTitle);
  mLabel.Font.Style := [fsBold];
  AddRow(mTop, mLabel, cTitleHeight);
  FPackages := TLabel.Create(Self);
  FPackages.ShowAccelChar := False;
  MakeLink(FPackages);
  FPackages.OnClick := PackagesClick;
  AddRow(mTop, FPackages, cPackagesHeight);
  FSearchCaption := TLabel.Create(Self);
  FSearchCaption.Caption := TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsAtlasSearch);
  AddRow(mTop, FSearchCaption, cSearchCaptionHeight);
  mSearchBar := TAtlasFilterBar.Create(Self);
  mSearchBar.Delay := 0;
  mSearchBar.OnFilter := SearchChange;
  // Enter: erster Treffer bleibt beim Fenster.
  mSearchBar.OnEditKeyDown := SearchKeyDown;
  FSearch := mSearchBar.Edit;
  FSearch.AlignWithMargins := False;
  FSearch.TextHint := TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsSearchPrompt);
  mSearchBar.FitToEdit;
  AddRow(mTop, mSearchBar, cSearchHeight);
  FHits := TPanel.Create(Self);
  FHits.BevelOuter := bvNone;
  FHits.ParentBackground := True;
  FHits.Parent := Self;
  FHits.Left := FHits.ScaleValue(cMargin);
  FHits.Top := mTop;
  FHits.Width := Width - FHits.ScaleValue(2 * cMargin);
  FHits.Height := cMaxHits * cHitHeight;
  FHits.Anchors := [akLeft, akTop, akRight];
end;

destructor TAtlasSettingsOverview.Destroy;
begin
  FreeAndNil(FGroups);
  FreeAndNil(FCatalog);
  inherited Destroy;
end;

procedure TAtlasSettingsOverview.SearchKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  // Enter: erster Treffer (#1884).
  if (Key = VK_RETURN) and (Length(FHitNames) > 0) then
  begin
    ClickHit(0);
    Key := 0;
  end;
end;

function TAtlasSettingsOverview.HitText(const AHit: TAtlasSettingHit): string;
var
  mState: string;
begin
  if AHit.Global then
  begin
    Result := AHit.Caption + '  –  ' + AHit.Path;
  end
  else
  begin
    Result := TAtlasSettingsStrings.Fmt(TAtlasSettingsTextId.SettingsAtlasHit,
      [AHit.Caption, TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsModulesNode), ModuleName(AHit.Module),
      AHit.Path]);
  end;
  mState := TAtlasSettingsSearch.StateText(AHit);
  if mState <> '' then
  begin
    Result := Result + '  ·  ' + mState;
  end;
end;

procedure TAtlasSettingsOverview.HitClick(Sender: TObject);
var
  mIndex: Integer;
begin
  mIndex := (Sender as TComponent).Tag;
  if (mIndex < 0) or (mIndex > High(FHitNames)) then
  begin
    Exit;
  end;
  if FHitGlobals[mIndex] then
  begin
    if Assigned(FOnOpenGlobal) then
    begin
      FOnOpenGlobal(FHitNames[mIndex]);
    end;
  end
  else if Assigned(FOnOpen) then
  begin
    FOnOpen(FHitNames[mIndex], FHitModules[mIndex]);
  end;
end;

procedure TAtlasSettingsOverview.PackagesClick(Sender: TObject);
begin
  if Assigned(FOnOpen) then
  begin
    FOnOpen('', '');
  end;
end;

class procedure TAtlasSettingsOverview.MakeLink(ALabel: TLabel);
begin
  ALabel.Cursor := crHandPoint;
  ALabel.Font.Style := ALabel.Font.Style + [fsUnderline];
end;

procedure TAtlasSettingsOverview.AddRow(var ATop: Integer; AControl: TControl; AHeight: Integer);
begin
  AControl.Parent := Self;
  AControl.Left := AControl.ScaleValue(cMargin);
  AControl.Top := ATop;
  AControl.Width := Width - AControl.ScaleValue(2 * cMargin);
  AControl.Anchors := [akLeft, akTop, akRight];
  Inc(ATop, AHeight);
end;

procedure TAtlasSettingsOverview.SearchChange(Sender: TObject);
var
  mHits: TArray<TAtlasSettingHit>;
  mHit: TAtlasSettingHit;
  mHooks: TAtlasSettingsSearchHooks;
  mTop: Integer;
  mLabel: TLabel;
begin
  while FHits.ControlCount > 0 do
  begin
    FHits.Controls[0].Free;
  end;
  FHitNames := nil;
  FHitModules := nil;
  FHitGlobals := nil;
  mHooks := TAtlasSettingsSearchHooks.Create(FOnInstalled, nil);
  mHooks.WithGlobal := True;
  mHits := TAtlasSettingsSearch.Find(FCatalog, FGroups, FSearch.Text, TAtlasStrings.Language = TAtlasLanguage.English,
    cMaxHits, mHooks);
  if Assigned(FOnSettings) then
  begin
    TAtlasSettingsSearch.Annotate(FCatalog, FGroups, FOnSettings(), mHits,
      TAtlasStrings.Language = TAtlasLanguage.English);
  end;
  mTop := 0;
  for mHit in mHits do
  begin
    mLabel := TLabel.Create(Self);
    mLabel.Parent := FHits;
    mLabel.Left := 0;
    mLabel.Top := mTop;
    mLabel.ShowAccelChar := False;
    mLabel.Caption := HitText(mHit);
    mLabel.Tag := Length(FHitNames);
    MakeLink(mLabel);
    mLabel.OnClick := HitClick;
    FHitNames := FHitNames + [mHit.Name];
    FHitModules := FHitModules + [mHit.Module];
    FHitGlobals := FHitGlobals + [mHit.Global];
    Inc(mTop, FHits.ScaleValue(cHitHeight));
  end;
  if (Length(mHits) = 0) and (Trim(FSearch.Text) <> '') then
  begin
    mLabel := TLabel.Create(Self);
    mLabel.Parent := FHits;
    mLabel.Left := 0;
    mLabel.Top := 0;
    mLabel.Font.Style := [fsItalic];
    mLabel.Caption := TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsAtlasNoHits);
  end;
end;

function TAtlasSettingsOverview.ModuleName(const ASwitch: string): string;
begin
  Result := TAtlasSettingsSearch.ModuleCaption(ASwitch, FOnModuleName);
end;

procedure TAtlasSettingsOverview.Load(AInstalled, AKnown, ASwitchedOn: Integer);
begin
  FPackages.Caption := TAtlasSettingsStrings.Fmt(TAtlasSettingsTextId.SettingsAtlasPackages, [AInstalled, AKnown,
    ASwitchedOn]);
end;

function TAtlasSettingsOverview.PackagesText: string;
begin
  Result := FPackages.Caption;
end;

procedure TAtlasSettingsOverview.SearchFor(const AText: string);
begin
  FSearch.Text := AText;
  SearchChange(FSearch);
end;

function TAtlasSettingsOverview.HitTexts: TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to FHits.ControlCount - 1 do
  begin
    if FHits.Controls[mIndex] is TLabel then
    begin
      Result := Result + [TLabel(FHits.Controls[mIndex]).Caption];
    end;
  end;
end;

procedure TAtlasSettingsOverview.ClickHit(AIndex: Integer);
var
  mIndex: Integer;
begin
  for mIndex := FHits.ControlCount - 1 downto 0 do
  begin
    if Assigned(TLabel(FHits.Controls[mIndex]).OnClick) and (FHits.Controls[mIndex].Tag = AIndex) then
    begin
      HitClick(FHits.Controls[mIndex]);
      Exit;
    end;
  end;
end;

procedure TAtlasSettingsOverview.ClickPackages;
begin
  PackagesClick(FPackages);
end;

procedure TAtlasSettingsOverview.SetSearchAvailable(AValue: Boolean);
begin
  FSearchCaption.Visible := AValue;
  FSearch.Parent.Visible := AValue;
  FHits.Visible := AValue;
end;

end.
