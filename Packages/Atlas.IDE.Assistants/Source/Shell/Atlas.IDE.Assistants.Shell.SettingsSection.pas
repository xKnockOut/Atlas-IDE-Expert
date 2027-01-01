/// <summary>Abschnitt des Moduls KI-Assistenten im Optionsdialog: eigene Seite „KI-Assistenten“.</summary>
/// <remarks>
/// Abschnitt des Moduls KI-Assistenten im Optionsdialog (#1888, Muster #1456): eigene Seite „KI-Assistenten“
/// (#1906) mit dem Modulschalter assistants.enabled, Schreiben in offene Dateien (assistants.edit), Builds für
/// KI-Assistenten (compiler.mcpBuild; der Schlüssel bleibt, gebaut wird über das Modul Build-Pipeline), Debuggen
/// durch KI-Assistenten (debug.mcp mit Rechten und Leiste, #1874; ausgeführt im Modul Debugger), IDE-Zustand für
/// get_ide_context (assistants.context, #2050) und Hinweis auf veraltete Anweisungsdateien
/// (assistants.instructionsHint, #2615); verbundene IDE für Kommandozeilen-Assistenten (assistants.link mit Auswahl,
/// Vergleich und Taste, #2377).
/// KI-Schattentext (#1922): Schalter, Anbieter, Modell, Zeilen, Ausnahmen, Tagesgrenze und der Schlüssel des
/// gewählten Anbieters. Der Schlüssel wird nie angezeigt; hinterlegen und entfernen gehen über die Zugriffe, die die
/// Komposition dem Konstruktor gibt (Anmeldespeicher von Windows).
/// OpenAI-kompatibler Anbieter (#2056): Adresse, Modell mit „Modelle abrufen“ (Auswahl aus /models), Zeitlimit und
/// „Verbindung testen“ für jeden Anbieter. Beides läuft über die Haken im Hintergrund und nimmt die Werte, wie sie
/// gerade auf der Seite stehen; eine Antwort nach dem Schließen der Seite verfällt.
/// Anbieter der IDE (Smart CodeInsight, #2744, #2745): Quelle für einfache Aufgaben (assistants.textSource),
/// Mitbenutzen eines Anbieters der IDE samt Name (Auswahl über „Anbieter der IDE …“), Liste der Anbieter mit Status
/// und Funktionen, „Smart CodeInsight öffnen“ und das Anmelden des eigenen Anbieters bei der IDE. Die Liste kommt
/// über den Haken IdeProviders; ohne ToolsAPI.AI (älteres Delphi 12) bleibt sie leer.</remarks>
unit Atlas.IDE.Assistants.Shell.SettingsSection;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.Menus,
  Atlas.Plugin.Settings.Contract.SectionHost,
  Atlas.IDE.Base.Core.SettingsSection,
  Atlas.Vcl.Options.ChoiceBox,
  Atlas.IDE.Assistants.Ai.Contract,
  Atlas.IDE.Assistants.Ai.Contract.IdeAi;

type
  /// <summary>Verdeckte Abfrage: Titel, Beschriftung, Schlüssel; False bei Abbruch.</summary>
  TAtlasKeyAsk = reference to function(const ATitle, ALabel: string; var AKey: string): Boolean;

  /// <summary>Schlüssel je Anbieter (Wert von assistants.provider); nicht gesetzte Haken sperren die Knöpfe.
  /// </summary>
  TAtlasAssistantsKeyHooks = record
    Has: TFunc<string, Boolean>;
    /// <summary>Anbieter, Schlüssel; False, wenn er nicht geschrieben wurde.</summary>
    Store: TFunc<string, string, Boolean>;
    Delete: TProc<string>;
    /// <summary>Abfrage des Schlüssels; nil = InputQuery mit verdecktem Feld.</summary>
    Ask: TAtlasKeyAsk;
    /// <summary>„Verbindung testen“ (#2056); im Hintergrund, ADone im Hauptthread.</summary>
    Probe: TAtlasAssistantsProbe;
    /// <summary>„Modelle abrufen“ (#2056); im Hintergrund, ADone im Hauptthread.</summary>
    Models: TAtlasAssistantsModels;
    /// <summary>KI-Anbieter der IDE (#2744); nil = keine Liste.</summary>
    IdeProviders: TFunc<TArray<TAtlasIdeAiProvider>>;
    /// <summary>Optionen der IDE bei Smart CodeInsight öffnen; False, wenn es nicht ging.</summary>
    OpenIdeOptions: TFunc<Boolean>;
  end;

  /// <summary>Verbindung einer Antwort aus dem Hintergrund zum Abschnitt; nil nach Close.</summary>
  IAtlasAssistantsSectionLink = interface
    ['{4F2B8D61-9C3E-4A75-B0D2-7E1F6A3C9B54}']
    /// <summary>Abschnitt hinter der Verbindung; nil, wenn er schon freigegeben ist.</summary>
    function Section: TObject;
    /// <summary>Verbindung lösen; danach erreichen späte Rückmeldungen den Abschnitt nicht mehr.</summary>
    procedure Cut;
  end;

  /// <summary>Zeilen zu den KI-Anbietern der IDE (#2744, #2745): Quelle für einfache Aufgaben, gewünschter Anbieter
  /// mit Auswahl und Liste, Anmeldung bei Smart CodeInsight. Gehört dem Besitzer der Elemente des Abschnitts.
  /// </summary>
  TAtlasAssistantsIdeRows = class(TComponent)
  private
    FHost: IAtlasSettingsSectionHost;
    FProviders: TFunc<TArray<TAtlasIdeAiProvider>>;
    FOpenOptions: TFunc<Boolean>;
    FName: TEdit;
    FButton: TButton;
    FMenu: TPopupMenu;
    FList: TLabel;
    /// <summary>Zeile mit den Knöpfen für die Liste der Anbieter der IDE und die Optionen der IDE anlegen; ACanList
    /// gibt den ersten frei.</summary>
    procedure AddButtons(ACanList: Boolean);
    /// <summary>Zeile mit der Liste der Anbieter der IDE anlegen.</summary>
    procedure AddList(ASource: TControl);
    /// <summary>Menü mit den Anbietern der IDE zeigen; der eigene Eintrag steht nie zur Wahl.</summary>
    procedure ButtonClick(Sender: TObject);
    /// <summary>Anbieter aus dem Menü gewählt: Name übernehmen.</summary>
    procedure Picked(Sender: TObject);
    /// <summary>Seite „Smart CodeInsight“ der IDE-Optionen öffnen; sonst einen Hinweis zeigen.</summary>
    procedure OptionsClick(Sender: TObject);
  public
    /// <summary>Zeilen anlegen. AProviders: Anbieter der IDE (nil = keine Liste); AOpenOptions: Smart CodeInsight
    /// öffnen (nil = Knopf gesperrt).</summary>
    procedure Build(const AHost: IAtlasSettingsSectionHost; const AProviders: TFunc<TArray<TAtlasIdeAiProvider>>;
      const AOpenOptions: TFunc<Boolean>);
    /// <summary>Liste der Anbieter neu füllen.</summary>
    procedure Show;
    /// <summary>Funktionen eines Anbieters der IDE als Text („Chat, Anweisung“).</summary>
    class function FeaturesText(AFeatures: TAtlasIdeAiFeatures): string; static;
    /// <summary>Eine Zeile je Anbieter der IDE: Name, Status, Funktionen; ohne Anbieter ein Hinweis.</summary>
    class function ProviderLines(const AProviders: TArray<TAtlasIdeAiProvider>): string; static;
    /// <summary>Liste der Anbieter der IDE.</summary>
    property ListLabel: TLabel read FList;
    /// <summary>Eingabe des gewünschten Anbieters der IDE.</summary>
    property NameEdit: TEdit read FName;
  end;

  /// <summary>Zeilen zum Schlüssel des gewählten Anbieters: Stand und Knöpfe „hinterlegen“/„entfernen“. Der
  /// Schlüssel wird nie angezeigt. Gehört dem Besitzer der Elemente des Abschnitts.</summary>
  TAtlasAssistantsKeyRows = class(TComponent)
  private
    FHost: IAtlasSettingsSectionHost;
    FHooks: TAtlasAssistantsKeyHooks;
    FProviderId: TFunc<string>;
    FState: TLabel;
    FStore: TButton;
    FDelete: TButton;
    /// <summary>Knopf zum Hinterlegen: Schlüssel abfragen und im Anmeldespeicher ablegen.</summary>
    procedure StoreClick(Sender: TObject);
    /// <summary>Knopf zum Löschen: Schlüssel entfernen und den Stand zeigen.</summary>
    procedure DeleteClick(Sender: TObject);
  public
    /// <summary>Zwei Zeilen unter AProvider anlegen. AProviderId: gewählter Anbieter (Wert von
    /// assistants.provider); AHooks: Zugriff auf den Anmeldespeicher, nicht gesetzte Haken sperren die Knöpfe.
    /// </summary>
    procedure Build(const AHost: IAtlasSettingsSectionHost; AProvider: TControl; const AProviderId: TFunc<string>;
      const AHooks: TAtlasAssistantsKeyHooks);
    /// <summary>Stand und Freigabe der Knöpfe für den gewählten Anbieter.</summary>
    procedure Show;
    /// <summary>Stand des Schlüssels.</summary>
    property StateLabel: TLabel read FState;
    /// <summary>Knopf zum Hinterlegen des Schlüssels.</summary>
    property StoreButton: TButton read FStore;
    /// <summary>Knopf zum Löschen des Schlüssels.</summary>
    property DeleteButton: TButton read FDelete;
  end;

  TAtlasAssistantsSettingsSection = class(TAtlasSettingsSection)
  public const
    cOwnerId = 'atlas.assistants';
    cAreaId = 'KI-Assistenten';
  private
    FKeyHooks: TAtlasAssistantsKeyHooks;
    /// <summary>Besitzer der eigenen Elemente; die Zeilen gehören der Seite.</summary>
    FControls: TComponent;
    FProvider: TAtlasChoiceBox;
    FKeys: TAtlasAssistantsKeyRows;
    FModel: TEdit;
    FOpenAiUrl: TEdit;
    FOpenAiModel: TEdit;
    FOpenAiTimeout: TEdit;
    FModelsButton: TButton;
    FModelsMenu: TPopupMenu;
    FProbeButton: TButton;
    FProbeState: TLabel;
    FIde: TAtlasAssistantsIdeRows;
    FLink: IAtlasAssistantsSectionLink;
    /// <summary>OnChange der Anbieterauswahl vor dem eigenen (Punkte und Zurücksetzen der Seite).</summary>
    FProviderChanged: TNotifyEvent;
    /// <summary>Kennung des gewählten Anbieters; ohne Wahl der erste (none).</summary>
    function ProviderId: string;
    /// <summary>Anbieter gewechselt: weitermelden und den Stand des Schlüssels zeigen.</summary>
    procedure ProviderChange(Sender: TObject);
    /// <summary>Felder nur des einen Anbieters (Modell, OpenAI-kompatibler Server) nach der Auswahl frei.</summary>
    procedure ShowProviderRows;
    /// <summary>Werte der Seite für Probe und Modellabfrage.</summary>
    function ProbeInput: TAtlasAssistantsProbeInput;
    /// <summary>Zeilen für den OpenAI-kompatiblen Anbieter mit Knopf „Modelle abrufen“ anlegen.</summary>
    procedure AddOpenAiRows;
    /// <summary>Zeile mit „Verbindung testen“ und ihrem Ergebnis anlegen.</summary>
    procedure AddProbeRow;
    /// <summary>Knopf „Verbindung testen“: Probe im Hintergrund starten.</summary>
    procedure ProbeClick(Sender: TObject);
    /// <summary>Knopf „Modelle abrufen“: Modelle im Hintergrund abrufen.</summary>
    procedure ModelsClick(Sender: TObject);
    /// <summary>Modell aus dem Menü gewählt: übernehmen.</summary>
    procedure ModelPicked(Sender: TObject);
    /// <summary>Ergebnis der Modellabfrage zeigen und die Modelle zur Wahl anbieten.</summary>
    procedure ShowModels(const AModels: TArray<string>; const AText: string);
    /// <summary>Ergebnis der Probe zeigen und den Knopf wieder freigeben.</summary>
    procedure ShowProbe(const AText: string);
    /// <summary>Schlüsselzeilen und Felder des gewählten Anbieters.</summary>
    procedure ShowKeyState;
  protected
    procedure BuildRows; override;
  public
    /// <summary>Abschnitt mit den Zugriffen AHooks auf Anmeldespeicher und Anbieter; was fehlt, sperrt seine Knöpfe.
    /// </summary>
    constructor Create(const AHooks: TAtlasAssistantsKeyHooks); reintroduce; overload;
    destructor Destroy; override;
    function OwnerId: string; override;
    function AreaId: string; override;
    procedure WindowReady; override;
    procedure Close; override;
    /// <summary>Zeilen des Schlüssels.</summary>
    property KeyRows: TAtlasAssistantsKeyRows read FKeys;
    /// <summary>Auswahl des Anbieters.</summary>
    property ProviderBox: TAtlasChoiceBox read FProvider;
  end;

implementation

uses
  System.Types,
  System.Math,
  Vcl.Dialogs,
  Atlas.Vcl.Forms.HiddenQuery,
  Atlas.IDE.Assistants.Ai.Contract.Settings,
  Atlas.IDE.Assistants.Shell.Settings,
  Atlas.IDE.Assistants.Shell.Texts;

const
  cButtonWidth = 210;
  cButtonGap = 216;
  cRowHeight = 28;
  cButtonHeight = 25;
  /// <summary>Hinweis zum Datenschutz: Höhe für zwei Zeilen.</summary>
  cPrivacyHeight = 34;
  /// <summary>Liste der Anbieter der IDE: Höhe für vier Zeilen.</summary>
  cIdeListHeight = 66;
  /// <summary>Zeile mit dem Zustand (Schlüssel, Probe).</summary>
  cStateTop = 6;
  cStateWidth = 420;
  cStateHeight = 16;

// Vor den Methoden der Abschnitte: Delphi kennt eine freie Routine erst ab ihrer Deklaration (E2003).
/// <summary>Lage in Pixeln bei 96 dpi, an die Auflösung des Steuerelements angepasst.</summary>
procedure PlaceScaled(AControl: TControl; ALeft, ATop, AWidth, AHeight: Integer);
begin
  AControl.SetBounds(AControl.ScaleValue(ALeft), AControl.ScaleValue(ATop), AControl.ScaleValue(AWidth),
    AControl.ScaleValue(AHeight));
end;

type
  TSectionLink = class(TInterfacedObject, IAtlasAssistantsSectionLink)
  private
    FSection: TObject;
  public
    constructor Create(ASection: TObject);
    function Section: TObject;
    procedure Cut;
  end;

{ TSectionLink }

constructor TSectionLink.Create(ASection: TObject);
begin
  inherited Create;
  FSection := ASection;
end;

function TSectionLink.Section: TObject;
begin
  Result := FSection;
end;

procedure TSectionLink.Cut;
begin
  FSection := nil;
end;

/// <summary>Text des Moduls.</summary>
function T(AId: TAtlasAssistantsShellTextId): string;
begin
  Result := TAtlasAssistantsShellStrings.Text(AId);
end;

{ TAtlasAssistantsSettingsSection }

constructor TAtlasAssistantsSettingsSection.Create(const AHooks: TAtlasAssistantsKeyHooks);
begin
  inherited Create;
  FKeyHooks := AHooks;
end;

destructor TAtlasAssistantsSettingsSection.Destroy;
begin
  FreeAndNil(FControls);
  inherited Destroy;
end;

procedure TAtlasAssistantsSettingsSection.BuildRows;
begin
  FreeAndNil(FControls);
  FControls := TComponent.Create(nil);
  FLink := TSectionLink.Create(Self);
  ModuleSwitch('assistants.enabled');
  // Änderungen an offenen Dateien (#397) und Builds über diese IDE (#261, build_project).
  Switch('assistants.edit', T(TAtlasAssistantsShellTextId.SettingsEdit));
  // Änderungen an ungespeicherten Dateien zurückhalten statt ablehnen (#2605).
  Switch('assistants.editHoldModified', T(TAtlasAssistantsShellTextId.SettingsEditHold));
  Switch('assistants.editMarks', T(TAtlasAssistantsShellTextId.SettingsEditMarks));
  Switch('compiler.mcpBuild', T(TAtlasAssistantsShellTextId.SettingsMcpBuild));
  // Debuggen durch KI-Assistenten (#1874): Rechte und Leiste.
  Switch('debug.mcp', T(TAtlasAssistantsShellTextId.SettingsDebugMcp));
  Switch('debug.mcp.sideEffects', T(TAtlasAssistantsShellTextId.SettingsDebugSideEffects));
  Switch('debug.mcp.modify', T(TAtlasAssistantsShellTextId.SettingsDebugModify));
  Switch('debug.mcp.attach', T(TAtlasAssistantsShellTextId.SettingsDebugAttach));
  Switch('debug.mcp.banner', T(TAtlasAssistantsShellTextId.SettingsDebugBanner));
  // Anzeige „KI-Assistent aktiv“ mit Pause (#1906).
  Switch('assistants.banner', T(TAtlasAssistantsShellTextId.SettingsBanner));
  // IDE-Zustand (#2050): wo der Entwickler gerade ist, samt Auswahl bis zur Grenze.
  Switch('assistants.context', T(TAtlasAssistantsShellTextId.SettingsContext));
  Switch('assistants.context.selection', T(TAtlasAssistantsShellTextId.SettingsContextSelection));
  Number('assistants.context.selectionMax',
    T(TAtlasAssistantsShellTextId.SettingsContextSelectionMax));
  // Hinweis auf veraltete Anweisungsdateien für KI-Assistenten (#2615).
  Switch('assistants.instructionsHint', T(TAtlasAssistantsShellTextId.SettingsInstructionsHint));
  // Verbundene IDE für Kommandozeilen-Assistenten (#2377).
  Switch('assistants.link', T(TAtlasAssistantsShellTextId.SettingsLink));
  Switch('assistants.link.shareSelection', T(TAtlasAssistantsShellTextId.SettingsLinkShareSelection));
  Switch('assistants.link.diffPreview', T(TAtlasAssistantsShellTextId.SettingsLinkDiffPreview));
  Key('assistants.link.mentionKey', T(TAtlasAssistantsShellTextId.SettingsLinkMentionKey));
  // Rückfragen in der IDE (#2620) und KI-Protokoll (#2049).
  Switch('assistants.questionsInIde', T(TAtlasAssistantsShellTextId.SettingsQuestions));
  Switch('assistants.log', T(TAtlasAssistantsShellTextId.SettingsLog));
  Number('assistants.log.max', T(TAtlasAssistantsShellTextId.SettingsLogMax));
  // KI-Schattentext (#1922).
  Switch('assistants.inlineSuggestions', T(TAtlasAssistantsShellTextId.SettingsInline));
  Host.AddHint(T(TAtlasAssistantsShellTextId.SettingsPrivacy), cPrivacyHeight);
  FProvider := Choice('assistants.provider', T(TAtlasAssistantsShellTextId.SettingsProvider),
    TArray<string>.Create(T(TAtlasAssistantsShellTextId.ProviderNone),
    T(TAtlasAssistantsShellTextId.ProviderAnthropic), T(TAtlasAssistantsShellTextId.ProviderOpenAi)),
    TArray<string>.Create(cAssistantsProviderNames[0], cAssistantsProviderNames[1], cAssistantsProviderNames[2]));
  // Anbieterwechsel gibt Schlüsselknöpfe und Felder sofort frei, nicht erst nach Speichern und neuem Öffnen.
  FProviderChanged := FProvider.OnChange;
  FProvider.OnChange := ProviderChange;
  FKeys := TAtlasAssistantsKeyRows.Create(FControls);
  FKeys.Build(Host, FProvider, ProviderId, FKeyHooks);
  ShowKeyState;
  FModel := Line('assistants.model', T(TAtlasAssistantsShellTextId.SettingsModel));
  AddOpenAiRows;
  AddProbeRow;
  Number('assistants.contextLines', T(TAtlasAssistantsShellTextId.SettingsContextLines));
  Line('assistants.exclude', T(TAtlasAssistantsShellTextId.SettingsExclude));
  Number('assistants.dailyLimit', T(TAtlasAssistantsShellTextId.SettingsDailyLimit));
  // Anbieter der IDE (#2744, #2745).
  FIde := TAtlasAssistantsIdeRows.Create(FControls);
  FIde.Build(Host, FKeyHooks.IdeProviders, FKeyHooks.OpenIdeOptions);
end;

{ TAtlasAssistantsIdeRows }

procedure TAtlasAssistantsIdeRows.Build(const AHost: IAtlasSettingsSectionHost;
  const AProviders: TFunc<TArray<TAtlasIdeAiProvider>>; const AOpenOptions: TFunc<Boolean>);
var
  mSource: TControl;
begin
  FHost := AHost;
  FProviders := AProviders;
  if not Assigned(FProviders) then
  begin
    FProviders :=
      function: TArray<TAtlasIdeAiProvider>
      begin
        Result := nil;
      end;
  end;
  FOpenOptions := AOpenOptions;
  mSource := FHost.AddChoice('assistants.textSource', T(TAtlasAssistantsShellTextId.SettingsTextSource),
    TArray<string>.Create(T(TAtlasAssistantsShellTextId.TextSourceIde), T(TAtlasAssistantsShellTextId.TextSourceOwn),
    T(TAtlasAssistantsShellTextId.TextSourceNone)),
    TArray<string>.Create(cAssistantsTextSources[0], cAssistantsTextSources[1], cAssistantsTextSources[2])) as TControl;
  FHost.AddSwitch('assistants.ideProvider', T(TAtlasAssistantsShellTextId.SettingsIdeProvider));
  FName := FHost.AddText('assistants.ideProvider.name',
    T(TAtlasAssistantsShellTextId.SettingsIdeProviderName)) as TEdit;
  AddButtons(Assigned(AProviders));
  AddList(mSource);
  FHost.AddSwitch('assistants.registerInIde', T(TAtlasAssistantsShellTextId.SettingsRegisterInIde));
  // Einfache Aufgabe des Moduls Tracker (#2053): Hier steht sie, weil Projektinhalte an den Anbieter gehen.
  FHost.AddSwitch('assistants.finishCheck', T(TAtlasAssistantsShellTextId.SettingsFinishCheck));
end;

procedure TAtlasAssistantsIdeRows.AddButtons(ACanList: Boolean);
var
  mRow: TWinControl;
  mOptions: TButton;
begin
  mRow := FHost.AddRow(cRowHeight, nil) as TWinControl;
  FHost.Attach(mRow, FName);
  FButton := TButton.Create(Self);
  FButton.Parent := mRow;
  FButton.Caption := T(TAtlasAssistantsShellTextId.IdeProvidersButton);
  PlaceScaled(FButton, 0, 1, cButtonWidth, cButtonHeight);
  FButton.OnClick := ButtonClick;
  FButton.Enabled := ACanList;
  mOptions := TButton.Create(Self);
  mOptions.Parent := mRow;
  mOptions.Caption := T(TAtlasAssistantsShellTextId.IdeOptionsButton);
  PlaceScaled(mOptions, cButtonGap, 1, cButtonWidth, cButtonHeight);
  mOptions.OnClick := OptionsClick;
  mOptions.Enabled := Assigned(FOpenOptions);
  FMenu := TPopupMenu.Create(Self);
end;

procedure TAtlasAssistantsIdeRows.AddList(ASource: TControl);
var
  mRow: TWinControl;
begin
  mRow := FHost.AddRow(cIdeListHeight, nil) as TWinControl;
  FHost.Attach(mRow, ASource);
  FList := TLabel.Create(Self);
  FList.Parent := mRow;
  PlaceScaled(FList, 0, 0, cStateWidth, cIdeListHeight);
  FList.ShowAccelChar := False;
  FList.WordWrap := False;
  Show;
end;

class function TAtlasAssistantsIdeRows.FeaturesText(AFeatures: TAtlasIdeAiFeatures): string;
var
  mParts: TArray<string>;
begin
  mParts := nil;
  if TAtlasIdeAiFeature.Chat in AFeatures then
  begin
    mParts := mParts + [T(TAtlasAssistantsShellTextId.FeatureChat)];
  end;
  if TAtlasIdeAiFeature.Instruction in AFeatures then
  begin
    mParts := mParts + [T(TAtlasAssistantsShellTextId.FeatureInstruction)];
  end;
  if TAtlasIdeAiFeature.ListModels in AFeatures then
  begin
    mParts := mParts + [T(TAtlasAssistantsShellTextId.FeatureModels)];
  end;
  Result := string.Join(', ', mParts);
end;

class function TAtlasAssistantsIdeRows.ProviderLines(const AProviders: TArray<TAtlasIdeAiProvider>): string;
var
  mProvider: TAtlasIdeAiProvider;
  mLines: TArray<string>;
  mState: string;
begin
  if Length(AProviders) = 0 then
  begin
    Exit(T(TAtlasAssistantsShellTextId.IdeProvidersNone));
  end;
  mLines := nil;
  for mProvider in AProviders do
  begin
    if mProvider.Enabled then
    begin
      mState := T(TAtlasAssistantsShellTextId.IdeProviderActive);
    end
    else
    begin
      mState := T(TAtlasAssistantsShellTextId.IdeProviderOff);
    end;
    mLines := mLines + [TAtlasAssistantsShellStrings.Fmt(TAtlasAssistantsShellTextId.IdeProviderLine,
      [mProvider.Name, mState, FeaturesText(mProvider.Features)])];
  end;
  Result := string.Join(sLineBreak, mLines);
end;

procedure TAtlasAssistantsIdeRows.Show;
begin
  if FList <> nil then
  begin
    FList.Caption := ProviderLines(FProviders());
    // Die Zeile wächst mit der Liste: Mehr Anbieter als vier lagen sonst unter der nächsten Zeile (#3554).
    FList.Parent.Height := Max(FList.ScaleValue(cIdeListHeight), FList.Top + FList.Height);
  end;
end;

procedure TAtlasAssistantsIdeRows.ButtonClick(Sender: TObject);
var
  mProvider: TAtlasIdeAiProvider;
  mItem: TMenuItem;
  mPoint: TPoint;
begin
  Show;
  FMenu.Items.Clear;
  for mProvider in FProviders() do
  begin
    // Der eigene Eintrag steht nie zur Wahl (keine Schleife, #2745).
    if mProvider.IsOwn then
    begin
      Continue;
    end;
    mItem := TMenuItem.Create(FMenu);
    mItem.Caption := mProvider.Name;
    mItem.Hint := mProvider.Name;
    mItem.AutoHotkeys := maManual;
    mItem.Enabled := mProvider.Usable;
    mItem.OnClick := Picked;
    FMenu.Items.Add(mItem);
  end;
  if (FMenu.Items.Count > 0) and FButton.HandleAllocated and FButton.Showing then
  begin
    mPoint := FButton.ClientToScreen(TPoint.Create(0, FButton.Height));
    FMenu.Popup(mPoint.X, mPoint.Y);
  end;
end;

procedure TAtlasAssistantsIdeRows.Picked(Sender: TObject);
begin
  if (FName <> nil) and (Sender is TMenuItem) then
  begin
    FName.Text := TMenuItem(Sender).Hint;
    FHost.Changed;
  end;
end;

procedure TAtlasAssistantsIdeRows.OptionsClick(Sender: TObject);
begin
  if not FOpenOptions() then
  begin
    ShowMessage(T(TAtlasAssistantsShellTextId.IdeOptionsMissing));
  end;
end;

procedure TAtlasAssistantsSettingsSection.AddOpenAiRows;
var
  mRow: TWinControl;
begin
  FOpenAiUrl := Line('assistants.openaiCompatible.url', T(TAtlasAssistantsShellTextId.SettingsOpenAiUrl));
  FOpenAiModel := Line('assistants.openaiCompatible.model', T(TAtlasAssistantsShellTextId.SettingsOpenAiModel));
  mRow := Host.AddRow(cRowHeight, nil) as TWinControl;
  Host.Attach(mRow, FOpenAiModel);
  FModelsButton := TButton.Create(FControls);
  FModelsButton.Parent := mRow;
  FModelsButton.Caption := T(TAtlasAssistantsShellTextId.ModelsButton);
  PlaceScaled(FModelsButton, 0, 1, cButtonWidth, cButtonHeight);
  FModelsButton.OnClick := ModelsClick;
  FModelsButton.Enabled := Assigned(FKeyHooks.Models);
  FModelsMenu := TPopupMenu.Create(FControls);
  FOpenAiTimeout := Number('assistants.openaiCompatible.timeoutMs',
    T(TAtlasAssistantsShellTextId.SettingsOpenAiTimeout));
end;

procedure TAtlasAssistantsSettingsSection.AddProbeRow;
var
  mRow: TWinControl;
begin
  mRow := Host.AddRow(cRowHeight, nil) as TWinControl;
  Host.Attach(mRow, FProvider);
  FProbeButton := TButton.Create(FControls);
  FProbeButton.Parent := mRow;
  FProbeButton.Caption := T(TAtlasAssistantsShellTextId.ProbeButton);
  PlaceScaled(FProbeButton, 0, 1, cButtonWidth, cButtonHeight);
  FProbeButton.OnClick := ProbeClick;
  FProbeButton.Enabled := Assigned(FKeyHooks.Probe);
  FProbeState := TLabel.Create(FControls);
  FProbeState.Parent := mRow;
  PlaceScaled(FProbeState, cButtonGap, cStateTop, cStateWidth, cStateHeight);
  FProbeState.ShowAccelChar := False;
end;

function TAtlasAssistantsSettingsSection.ProbeInput: TAtlasAssistantsProbeInput;
begin
  Result := Default(TAtlasAssistantsProbeInput);
  Result.ProviderId := ProviderId;
  if FModel <> nil then
  begin
    Result.Model := Trim(FModel.Text);
  end;
  if Result.ProviderId = cAssistantsProviderNames[2] then
  begin
    Result.Model := Trim(FOpenAiModel.Text);
    Result.Url := Trim(FOpenAiUrl.Text);
    Result.TimeoutMs := StrToIntDef(Trim(FOpenAiTimeout.Text), cDefaultAssistantsOpenAiTimeoutMs);
  end
  else if Result.ProviderId = cAssistantsProviderNames[1] then
  begin
    Result.TimeoutMs := cMaxAssistantsOpenAiTimeoutMs;
  end;
end;

/// <summary>Antwort an den Abschnitt hinter ALink, solange er offen ist.</summary>
function ProbeDoneFor(const ALink: IAtlasAssistantsSectionLink): TAtlasAssistantsProbeDone;
begin
  Result :=
    procedure(const AText: string)
    begin
      if ALink.Section <> nil then
      begin
        TAtlasAssistantsSettingsSection(ALink.Section).ShowProbe(AText);
      end;
    end;
end;

function ModelsDoneFor(const ALink: IAtlasAssistantsSectionLink): TAtlasAssistantsModelsDone;
begin
  Result :=
    procedure(const AModels: TArray<string>; const AText: string)
    begin
      if ALink.Section <> nil then
      begin
        TAtlasAssistantsSettingsSection(ALink.Section).ShowModels(AModels, AText);
      end;
    end;
end;

procedure TAtlasAssistantsSettingsSection.ProbeClick(Sender: TObject);
begin
  if ProviderId = cAssistantsProviderNames[0] then
  begin
    ShowProbe(TAtlasAssistantsShellStrings.Text(TAtlasAssistantsShellTextId.KeyNoProvider));
    Exit;
  end;
  ShowProbe(T(TAtlasAssistantsShellTextId.ProbeRunning));
  FProbeButton.Enabled := False;
  FKeyHooks.Probe(ProbeInput, ProbeDoneFor(FLink));
end;

procedure TAtlasAssistantsSettingsSection.ShowProbe(const AText: string);
begin
  if FProbeState = nil then
  begin
    Exit;
  end;
  FProbeState.Caption := AText;
  FProbeButton.Enabled := Assigned(FKeyHooks.Probe);
end;

procedure TAtlasAssistantsSettingsSection.ModelsClick(Sender: TObject);
var
  mInput: TAtlasAssistantsProbeInput;
begin
  mInput := ProbeInput;
  mInput.ProviderId := cAssistantsProviderNames[2];
  mInput.Url := Trim(FOpenAiUrl.Text);
  mInput.TimeoutMs := StrToIntDef(Trim(FOpenAiTimeout.Text), cDefaultAssistantsOpenAiTimeoutMs);
  ShowProbe(T(TAtlasAssistantsShellTextId.ModelsRunning));
  FModelsButton.Enabled := False;
  FKeyHooks.Models(mInput, ModelsDoneFor(FLink));
end;

procedure TAtlasAssistantsSettingsSection.ShowModels(const AModels: TArray<string>; const AText: string);
var
  mModel: string;
  mItem: TMenuItem;
  mPoint: TPoint;
begin
  if FModelsButton = nil then
  begin
    Exit;
  end;
  FModelsButton.Enabled := Assigned(FKeyHooks.Models);
  ShowProbe(AText);
  if Length(AModels) = 0 then
  begin
    Exit;
  end;
  FModelsMenu.Items.Clear;
  for mModel in AModels do
  begin
    mItem := TMenuItem.Create(FModelsMenu);
    mItem.Caption := mModel;
    mItem.Hint := mModel;
    mItem.AutoHotkeys := maManual;
    mItem.OnClick := ModelPicked;
    FModelsMenu.Items.Add(mItem);
  end;
  if FModelsButton.HandleAllocated and FModelsButton.Showing then
  begin
    mPoint := FModelsButton.ClientToScreen(TPoint.Create(0, FModelsButton.Height));
    FModelsMenu.Popup(mPoint.X, mPoint.Y);
  end;
end;

procedure TAtlasAssistantsSettingsSection.ModelPicked(Sender: TObject);
begin
  if (FOpenAiModel <> nil) and (Sender is TMenuItem) then
  begin
    FOpenAiModel.Text := TMenuItem(Sender).Hint;
    Host.Changed;
  end;
end;

function TAtlasAssistantsSettingsSection.ProviderId: string;
begin
  Result := cAssistantsProviderNames[0];
  if (FProvider <> nil) and (FProvider.Choice >= Low(cAssistantsProviderNames)) and
    (FProvider.Choice <= High(cAssistantsProviderNames)) then
  begin
    Result := cAssistantsProviderNames[FProvider.Choice];
  end;
end;

procedure TAtlasAssistantsSettingsSection.ShowKeyState;
begin
  if FKeys <> nil then
  begin
    FKeys.Show;
  end;
  ShowProviderRows;
end;

procedure TAtlasAssistantsSettingsSection.ShowProviderRows;
var
  mOpenAi: Boolean;
begin
  // Beim Aufbau ruft ShowKeyState schon vor den Feldern; dann noch nichts zu tun.
  if (FModel = nil) or (FOpenAiUrl = nil) or (FOpenAiModel = nil) or (FOpenAiTimeout = nil) then
  begin
    Exit;
  end;
  mOpenAi := ProviderId = cAssistantsProviderNames[2];
  Host.Allow(FModel, ProviderId = cAssistantsProviderNames[1]);
  Host.Allow(FOpenAiUrl, mOpenAi);
  Host.Allow(FOpenAiModel, mOpenAi);
  Host.Allow(FOpenAiTimeout, mOpenAi);
end;

procedure TAtlasAssistantsSettingsSection.ProviderChange(Sender: TObject);
begin
  if Assigned(FProviderChanged) then
  begin
    FProviderChanged(Sender);
  end;
  ShowKeyState;
end;

procedure TAtlasAssistantsSettingsSection.WindowReady;
begin
  inherited WindowReady;
  ShowKeyState;
  if FIde <> nil then
  begin
    FIde.Show;
  end;
end;

{ TAtlasAssistantsKeyRows }

procedure TAtlasAssistantsKeyRows.Build(const AHost: IAtlasSettingsSectionHost; AProvider: TControl;
  const AProviderId: TFunc<string>; const AHooks: TAtlasAssistantsKeyHooks);
var
  mRow: TWinControl;
begin
  FHost := AHost;
  FProviderId := AProviderId;
  FHooks := AHooks;
  mRow := FHost.AddRow(cRowHeight, nil) as TWinControl;
  FHost.Attach(mRow, AProvider);
  FState := TLabel.Create(Self);
  FState.Parent := mRow;
  PlaceScaled(FState, 0, cStateTop, cStateWidth, cStateHeight);
  FState.ShowAccelChar := False;
  mRow := FHost.AddRow(cRowHeight, nil) as TWinControl;
  FHost.Attach(mRow, AProvider);
  FStore := TButton.Create(Self);
  FStore.Parent := mRow;
  FStore.Caption := T(TAtlasAssistantsShellTextId.KeyStore);
  PlaceScaled(FStore, 0, 1, cButtonWidth, cButtonHeight);
  FStore.OnClick := StoreClick;
  FDelete := TButton.Create(Self);
  FDelete.Parent := mRow;
  FDelete.Caption := T(TAtlasAssistantsShellTextId.KeyDelete);
  PlaceScaled(FDelete, cButtonGap, 1, cButtonWidth, cButtonHeight);
  FDelete.OnClick := DeleteClick;
end;

procedure TAtlasAssistantsKeyRows.Show;
var
  mId: string;
  mKnown: Boolean;
begin
  mId := FProviderId();
  mKnown := mId <> cAssistantsProviderNames[0];
  if not mKnown then
  begin
    FState.Caption := TAtlasAssistantsShellStrings.Text(TAtlasAssistantsShellTextId.KeyNoProvider);
  end
  else if Assigned(FHooks.Has) and FHooks.Has(mId) then
  begin
    FState.Caption := TAtlasAssistantsShellStrings.Fmt(TAtlasAssistantsShellTextId.KeyPresent, [mId]);
  end
  else
  begin
    FState.Caption := TAtlasAssistantsShellStrings.Fmt(TAtlasAssistantsShellTextId.KeyMissing, [mId]);
  end;
  // Über Host.Allow statt Enabled: Die Sperre des Hauptschalters (SetLocked beim Laden der Seite) setzt Enabled
  // aller Elemente der Zeile neu und gäbe die Knöpfe sonst ohne Anbieter wieder frei.
  FHost.Allow(FStore, mKnown and Assigned(FHooks.Store));
  FHost.Allow(FDelete, mKnown and Assigned(FHooks.Delete));
end;

procedure TAtlasAssistantsKeyRows.StoreClick(Sender: TObject);
var
  mId, mKey: string;
  mOk: Boolean;
begin
  mId := FProviderId();
  mKey := '';
  if Assigned(FHooks.Ask) then
  begin
    mOk := FHooks.Ask(TAtlasAssistantsShellStrings.Fmt(TAtlasAssistantsShellTextId.KeyPromptTitle, [mId]),
      T(TAtlasAssistantsShellTextId.KeyPromptLabel), mKey);
  end
  else
  begin
    mOk := TAtlasHiddenQuery.Ask(
      TAtlasAssistantsShellStrings.Fmt(TAtlasAssistantsShellTextId.KeyPromptTitle, [mId]),
      T(TAtlasAssistantsShellTextId.KeyPromptLabel), mKey);
  end;
  // Leerzeichen um einen eingefügten Schlüssel gehören nicht dazu, egal woher die Abfrage kommt.
  mKey := Trim(mKey);
  if mOk and (mKey <> '') and Assigned(FHooks.Store) then
  begin
    FHooks.Store(mId, mKey);
  end;
  mKey := '';
  Show;
end;

procedure TAtlasAssistantsKeyRows.DeleteClick(Sender: TObject);
begin
  if Assigned(FHooks.Delete) then
  begin
    FHooks.Delete(FProviderId());
  end;
  Show;
end;

{ TAtlasAssistantsSettingsSection }

function TAtlasAssistantsSettingsSection.OwnerId: string;
begin
  Result := cOwnerId;
end;

function TAtlasAssistantsSettingsSection.AreaId: string;
begin
  Result := cAreaId;
end;

procedure TAtlasAssistantsSettingsSection.Close;
begin
  // Rückwärts zum Aufbau: erst die eigenen Elemente, dann die Zeilen der Seite.
  // Antworten aus dem Hintergrund erreichen den Abschnitt danach nicht mehr.
  if FLink <> nil then
  begin
    FLink.Cut;
    FLink := nil;
  end;
  FKeys := nil;
  FProvider := nil;
  FModel := nil;
  FOpenAiUrl := nil;
  FOpenAiModel := nil;
  FOpenAiTimeout := nil;
  FModelsButton := nil;
  FModelsMenu := nil;
  FProbeButton := nil;
  FProbeState := nil;
  FIde := nil;
  FreeAndNil(FControls);
  inherited Close;
end;

end.
