/// <summary>Tastenkürzel-Übersicht mit Konflikterkennung in der IDE: sammelt alle Belegungen und zeigt sie im
/// Fenster.</summary>
/// <remarks>
/// Tastenkürzel-Übersicht mit Konflikterkennung (#520) in der IDE:
/// - Collect sammelt alle Belegungen: Aktionen aus INTAServices.ActionList
///   (Taste und Zweittasten, Herkunft über das Modul des OnExecute-Handlers bzw.
///   des Besitzers: Ordner der IDE = IDE, Atlas-Package = Atlas, sonst die
///   Erweiterung mit ihrem Package-Namen), die Tasten von Atlas
///   (TAtlasKeyEntry.AllFromSettings) und Tastaturbelegungen des Editors über
///   IOTAKeyboardServices.LookupKeyBinding, soweit auslesbar: Die IDE nennt je
///   Taste nur die wirksame Belegung und deren Modul, keinen Befehlsnamen.
///   Abgefragt werden die Tasten aller Einträge, die bekannten Editor-Tasten
///   (#494) und alle Kombinationen mit Strg oder Alt sowie F1–F12.
///   TAtlasKeyMap.Analyze wertet aus.
/// - Fenster „Atlas – Tastenkürzel“ (nicht modal) aus Menü Atlas ›
///   „Tastenkürzel-Übersicht…“ und Befehlspalette (keys.overview, Befehl
///   Atlas.KeyOverview); Export als HTML nach
///   %LOCALAPPDATA%\Atlas\Tastenkuerzel.html, geöffnet im Browser.
/// - Beim Start (keys.startupCheck) prüft Atlas nach StartDelayMs seine eigenen
///   Tasten und meldet jeden Konflikt einmal in der Meldungsansicht, mit Verweis
///   auf Übersicht und Einstellungen; was #494 beim Belegen schon gemeldet hat,
///   nicht noch einmal. Nach Package-Änderungen prüft es erneut, einmal für alle Module.
/// - Gemeinsame Quelle für die Einrichtung (#625, SetupKeys), die Taste eines
///   Atlas-Befehls in der Befehlspalette (#502, AtlasShortCuts) und spätere
///   Einstiege (#600 Tastenkürzel-Tipps, #766 Knopf auf der Willkommensseite:
///   ShowWindow mit Suchtext).
/// - Spalte „Selten per Tastatur“ (#600): Collect übernimmt je Zeile die Zählung
///   der Tastenkürzel-Tipps (TAtlasIdeCommandUsage.UsageOf), Aktionen über ihren
///   Namen, Atlas-Tasten über den Befehl der Palette.
/// - Abgeschaltete Funktionen (TAtlasKeyEntry.Disabled, etwa #775 aus oder
///   „Units suchen“ aus) bekommen keine Zeile und sind kein Konflikt.
/// - Strg+F12 (#777): Die IDE-Aktion „Units“, an die sich „Units suchen“ hängt
///   (das Modul Suche meldet sie über IAtlasTakenActions, #1455), erscheint bei unitSearch.enabled und
///   unitSearch.replaceIdeDialog als Atlas-Zeile mit ihren echten Tasten, sonst
///   als Aktion der IDE (ihr Handler liegt dann zwar in Atlas, ruft aber nur
///   den Dialog der IDE).
/// - Tasten für alle Palettenbefehle (#2938): Collect zeigt die frei
///   zugewiesenen Tasten (keys.commands) als Atlas-Zeilen, das Fenster mit
///   „Auch Befehle ohne Taste“ dazu die Atlas-Befehle der Palette ohne Taste.
///   „Zuweisen …“ öffnet TAtlasKeyAssignDialog, schreibt die Taste über
///   TAtlasKeyMap.Assign in die gespeicherten Einstellungen (Befehle mit eigener
///   Einstellung dorthin, die übrigen nach keys.commands) und liest neu ein;
///   das Speichern belegt die Tasten neu.
/// - Tasten für Befehle der IDE (#3759): Mit keys.assignIdeCommands zeigt „Auch
///   Befehle ohne Taste“ dazu die Aktionen der IDE ohne Taste, und „Zuweisen …“
///   gibt jedem Befehl der IDE eine zusätzliche Taste (keys.ideCommands), die
///   TAtlasIdeCommandKeys einträgt. Welche Aktion zuweisbar ist, entscheidet
///   TAtlasIdeCommandNames.</remarks>
unit Atlas.IDE.Base.Commands.Hosting.KeyMap;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  Vcl.ExtCtrls,
  Atlas.Plugin.Commands.KeyConflicts,
  Atlas.Plugin.Commands.KeyMap,
  Atlas.Plugin.Setup.Checklist,
  Atlas.IDE.Base.Commands.Hosting.KeyMapForm,
  Atlas.Plugin.Commands.Contract;

type
  TAtlasIdeKeyMap = class
  public const
    cCommandId = 'Atlas.KeyOverview';
    /// <summary>Wartezeit nach dem Laden, bis die übrigen Packages ihre Tasten angemeldet haben.</summary>
    cStartDelayMs = 3000;
  private class var
    FInstance: TAtlasIdeKeyMap;
  private
    FWindow: TAtlasKeyMapWindow;
    FTimer: TTimer;
    /// <summary>Zeitgeber abgelaufen: liest die Belegungen neu ein.</summary>
    procedure TimerTick(Sender: TObject);
    /// <summary>Sammelt die Belegungen neu und zeigt sie samt der Befehle ohne Taste im Fenster.</summary>
    procedure Refresh;
    /// <summary>Exportiert die gezeigte Liste als HTML-Datei und öffnet sie; ein Fehler kommt als Meldung.</summary>
    procedure ExportHtml;
    /// <summary>Öffnet die Seite „Atlas.Tastenkonflikte“ unter Tools › Optionen und liest danach neu ein.</summary>
    procedure OpenKeyConflicts;
    /// <summary>Alle Belegungen wie Collect; dazu nach AKeyless die zuweisbaren Aktionen der IDE ohne Taste
    /// (#3759), nil sammelt sie nicht.</summary>
    class function CollectRows(AKeyless: TList<TAtlasKeyItem>): TArray<TAtlasKeyItem>; static;
    /// <summary>Taste der Zeile AItem im Dialog wählen und speichern (#2938).</summary>
    procedure AssignKey(const AItem: TAtlasKeyItem);
  public
    /// <summary>Übersicht als einzige Instanz.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Die laufende Übersicht oder nil.</summary>
    class function Instance: TAtlasIdeKeyMap; static;
    /// <summary>Alle Belegungen aus IDE, Atlas und anderen Erweiterungen, ausgewertet (Hauptthread).</summary>
    class function Collect: TArray<TAtlasKeyItem>; static;
    /// <summary>TAtlasKeyEntry.AllFromSettings mit den aktuellen Einstellungen; bei Strg+F12 (#777) die Taste,
    /// die die übernommene Aktion der IDE wirklich hat (0, wenn Atlas sich nicht anhängen konnte).</summary>
    class function AtlasEntries: TArray<TAtlasKeyEntry>; static;
    /// <summary>Jede Atlas-Taste mit fremder Belegung für die Einrichtung (#625); Vorrang zählt nur, wenn Atlas
    /// die Taste auch wirklich hat.</summary>
    class function SetupKeys: TArray<TAtlasSetupKey>; static;
    /// <summary>Taste eines Atlas-Befehls der Palette als Text, wenn Atlas sie belegt, sonst '': Belegungen und
    /// Konflikte einmal auswerten, dann nur nachschlagen. Die ganze Palette fragte sonst je Befehl alle
    /// Einstellungen und Aktionen der IDE ab (die Willkommensseite brauchte so 60 s zum Start).</summary>
    class function AtlasShortCuts: TFunc<string, string>; static;
    /// <summary>Fenster zeigen und neu einlesen; Suche und Filter bleiben.</summary>
    procedure ShowWindow; overload;
    /// <summary>Fenster zeigen und nach AQuery suchen (Taste oder Text).</summary>
    procedure ShowWindow(const AQuery: string); overload;
    /// <summary>Fenster zeigen, Suche leeren: alle Kürzel (Link „Alle Kürzel“ der Tastenkürzel-Tipps, #600).
    /// </summary>
    procedure ShowAll;
    /// <summary>„Tastenkürzel-Übersicht…“ in der Befehlspalette, sichtbar nach keys.overview.</summary>
    class procedure RegisterCommands(const ARegistry: IAtlasCommandRegistry); static;
    /// <summary>Package geladen: nach StartDelayMs einmal die eigenen Tasten prüfen (keys.startupCheck).</summary>
    procedure CheckAtStart;
    /// <summary>Eigene Tasten prüfen und neue Konflikte melden; offenes Fenster neu einlesen.</summary>
    procedure CheckNow;
  end;

implementation

uses
  System.Actions,
  Winapi.Windows,
  Winapi.ShellAPI,
  Vcl.ActnList,
  Vcl.Menus,
  Vcl.Forms,
  ToolsAPI,
  Atlas.Plugin.Commands.KeyCaptions,
  Atlas.Plugin.Commands.KeyScan,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Base.Commands.Hosting.Texts,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Settings.Values, // TAtlasPluginSettings in AddCommandKeys (E2003)
  Atlas.IDE.Base.Commands.Hosting.IdeKeys,
  Atlas.Plugin.Commands.Usage,
  Atlas.IDE.Base.Commands.Hosting.Usage,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Commands.Hosting.Services,
  Atlas.Plugin.Commands.Palette,
  Atlas.Plugin.Commands.IdeCommandKeys,
  Atlas.IDE.Base.Commands.Hosting.IdeCommandKeys,
  Atlas.IDE.Base.Commands.Hosting.KeyAssignDialog;

type
  /// <summary>Herkunft je Modul, einmal ermittelt.</summary>
  TOrigins = class
  private type
    TOrigin = record
      Origin: TAtlasKeyOrigin;
      Name: string;
    end;
  private
    FCache: TDictionary<HMODULE, TOrigin>;
    FIdeFolder: string;
    FAtlasModule: string;
  public
    constructor Create;
    destructor Destroy; override;
    function AtlasModuleOf(AModule: HMODULE): string;
    function OfModule(AModule: HMODULE; out AName: string): TAtlasKeyOrigin;
    function OfAddress(AAddress: Pointer; out AName: string): TAtlasKeyOrigin;
  end;

{ TOrigins }

constructor TOrigins.Create;
begin
  inherited Create;
  FCache := TDictionary<HMODULE, TOrigin>.Create;
  FIdeFolder := ExtractFilePath(ParamStr(0));
  FAtlasModule := GetModuleName(HInstance);
end;

destructor TOrigins.Destroy;
begin
  FCache.Free;
  inherited;
end;

/// <summary>Regel 8 (#1456): Tasten aus Base und aus jedem angemeldeten Modul (eigenes Package) gelten als
/// Atlas-Tasten; dafür bekommt OriginOfModule den Namen des Moduls selbst, sonst den von Base.</summary>
function TOrigins.AtlasModuleOf(AModule: HMODULE): string;
var
  mRegistry: IAtlasModuleRegistry;
begin
  Result := FAtlasModule;
  mRegistry := TAtlasCommandsServices.Registry;
  if (mRegistry <> nil) and mRegistry.IsModuleHandle(NativeUInt(AModule)) then
  begin
    Result := GetModuleName(AModule);
  end;
end;

function TOrigins.OfModule(AModule: HMODULE; out AName: string): TAtlasKeyOrigin;
var
  mEntry: TOrigin;
begin
  if not FCache.TryGetValue(AModule, mEntry) then
  begin
    if AModule = 0 then
    begin
      mEntry.Origin := TAtlasKeyOrigin.Ide;
      mEntry.Name := TAtlasKeyMap.cIdeName;
    end
    else
    begin
      mEntry.Origin := TAtlasKeyMap.OriginOfModule(GetModuleName(AModule), FIdeFolder, AtlasModuleOf(AModule),
        mEntry.Name);
    end;
    FCache.Add(AModule, mEntry);
  end;
  AName := mEntry.Name;
  Result := mEntry.Origin;
end;

function TOrigins.OfAddress(AAddress: Pointer; out AName: string): TAtlasKeyOrigin;
begin
  if AAddress = nil then
  begin
    Result := OfModule(0, AName);
  end
  else
  begin
    Result := OfModule(HMODULE(FindHInstance(AAddress)), AName);
  end;
end;

/// <summary>Die Tasten von Atlas; ohne eigene Taste (Vervollständigung über Strg+Leer der IDE) oder abgeschaltet
/// keine Zeile. Strg+F12 (#777) kommt mit den Aktionen (AddActions).</summary>
procedure AddAtlasKeys(AItems: TList<TAtlasKeyItem>; const AEntries: TArray<TAtlasKeyEntry>);
var
  mEntry: TAtlasKeyEntry;
  mOwnerOf: TFunc<Word, string>;
begin
  mOwnerOf :=
    function(AKey: Word): string
    begin
      Result := TAtlasIdeKeys.Owner(AKey);
    end;
  for mEntry in AEntries do
  begin
    if TAtlasKeyScan.IsListed(mEntry) then
    begin
      AItems.Add(TAtlasKeyScan.AtlasItem(mEntry, ShortCutToText(TShortCut(mEntry.Key)),
        TAtlasKeyCaptions.FunctionCaption(mEntry.Func), mOwnerOf));
    end;
  end;
end;

/// <summary>Taste als Text, wie die IDE sie zeigt.</summary>
function KeyTextOf: TFunc<Word, string>;
begin
  Result :=
    function(AKey: Word): string
    begin
      Result := ShortCutToText(TShortCut(AKey));
    end;
end;

/// <summary>Frei zugewiesene Tasten der Palettenbefehle (keys.commands, #2938) als Atlas-Zeilen.</summary>
procedure AddCommandKeys(AItems: TList<TAtlasKeyItem>; const ASettings: TAtlasPluginSettings);
var
  mOwnerOf: TFunc<Word, string>;
begin
  mOwnerOf :=
    function(AKey: Word): string
    begin
      Result := TAtlasIdeKeys.Owner(AKey);
    end;
  AItems.AddRange(TAtlasKeyScan.CommandItems(ASettings.CommandKeys, TAtlasCommandsServices.PaletteCommands,
    ASettings.EditorKeysPriority, mOwnerOf, KeyTextOf()));
end;

/// <summary>Namen der Aktionen, die laufende Module für AFunc übernommen haben, in der Reihenfolge der Module.
/// </summary>
function TakenNames(AFunc: TAtlasKeyFunction): TArray<string>;
var
  mItem: IInterface;
  mSource: IAtlasTakenActions;
  mTaken: TAtlasTakenAction;
begin
  Result := nil;
  for mItem in TAtlasCommandsServices.Active(IAtlasTakenActions) do
  begin
    if not Supports(mItem, IAtlasTakenActions, mSource) then
    begin
      Continue;
    end;
    for mTaken in mSource.TakenActions do
    begin
      if (mTaken.Func = AFunc) and (mTaken.ActionName <> '') then
      begin
        Result := Result + [mTaken.ActionName];
      end;
    end;
  end;
end;

/// <summary>Aktion der IDE, die ein laufendes Modul für AFunc übernommen hat; nil ohne.</summary>
function TakenAction(AFunc: TAtlasKeyFunction): TBasicAction;
var
  mServices: INTAServices;
  mName: string;
begin
  Result := nil;
  if not Supports(BorlandIDEServices, INTAServices, mServices) or (mServices.ActionList = nil) then
  begin
    Exit;
  end;
  for mName in TakenNames(AFunc) do
  begin
    Result := TAtlasIdeCommandKeys.ActionNamed(mServices.ActionList, mName);
    if Result <> nil then
    begin
      Break;
    end;
  end;
end;

/// <summary>Zeile der Aktion AAction mit der Taste AShortCut (0 = ohne); AHooked: die Aktion „Units“, an die sich
/// Atlas gehängt hat (#777).</summary>
function ActionItem(AOrigins: TOrigins; AAction: TCustomAction; AShortCut: TShortCut; AOrder: Integer;
  AHooked: Boolean): TAtlasKeyItem;
var
  mOrigin: TAtlasKeyOrigin;
  mName, mCaption: string;
begin
  // Die Aktion „Units“ ohne Übernahme durch Atlas (#777): Der Handler liegt in Atlas, ruft aber den Dialog der IDE.
  if AHooked then
  begin
    mOrigin := TAtlasKeyOrigin.Ide;
    mName := TAtlasKeyMap.cIdeName;
  end
  else if TAtlasKeyScan.IsAtlasCategory(AAction.Category) then
  begin
    mOrigin := TAtlasKeyOrigin.Atlas;
    mName := TAtlasKeyMap.cAtlasName;
  end
  // Der Handler liegt im Modul dessen, der die Aktion angelegt hat; ohne Handler zählt der Besitzer.
  else if Assigned(AAction.OnExecute) then
  begin
    mOrigin := AOrigins.OfAddress(TMethod(AAction.OnExecute).Code, mName);
  end
  else if AAction.Owner <> nil then
  begin
    mOrigin := AOrigins.OfAddress(Pointer(AAction.Owner.ClassType), mName);
  end
  else
  begin
    mOrigin := AOrigins.OfAddress(Pointer(AAction.ClassType), mName);
  end;
  mCaption := TAtlasCommandPalette.CleanCaption(AAction.Caption);
  if mCaption = '' then
  begin
    mCaption := AAction.Name;
  end;
  Result := TAtlasKeyItem.Create(Word(AShortCut), ShortCutToText(AShortCut), mCaption,
    TAtlasKeyProvenance.Create(mOrigin,
    mName, TAtlasKeyMap.ContextOfCategory(AAction.Category), TAtlasKeySource.Action, AAction.Name, AOrder));
  Result.Category := AAction.Category;
end;

/// <summary>Die von „Units suchen“ übernommene Aktion „Units“ (#777) als Atlas-Taste: bewusst übernommen, also
/// mit Vorrang; Platz in der Aktionsliste wie die Aktion selbst.</summary>
procedure AddUnitSearchAction(AItems: TList<TAtlasKeyItem>; AAction: TCustomAction; AShortCut: TShortCut;
  AOrder: Integer);
begin
  AItems.Add(TAtlasKeyScan.UnitSearchItem(Word(AShortCut), ShortCutToText(AShortCut),
    TAtlasKeyCaptions.FunctionCaption(TAtlasKeyFunction.UnitSearchIde), AAction.Category, AOrder));
end;

type
  /// <summary>Was beim Durchgehen der Aktionen für jede Taste gleich bleibt.</summary>
  TActionScan = record
    Items: TList<TAtlasKeyItem>;
    /// <summary>Zuweisbare Aktionen der IDE ohne Taste (#3759); nil = nicht sammeln.</summary>
    Keyless: TList<TAtlasKeyItem>;
    /// <summary>Welche Aktion der IDE eine zusätzliche Taste bekommen kann (#3759).</summary>
    Names: TAtlasIdeCommandNames;
    Origins: TOrigins;
    /// <summary>Von „Units suchen“ übernommene Aktion „Units“ (#777); nil ohne.</summary>
    Hooked: TBasicAction;
    /// <summary>Übernahme eingeschaltet (Taste UnitSearchIde nicht abgeschaltet).</summary>
    TakenOver: Boolean;
  end;

/// <summary>Taste der Aktion oder, bei der übernommenen Aktion „Units“ (#777) und eingeschalteter Übernahme, die
/// Atlas-Zeile dafür. ATaken: Name, unter dem die Aktion eine zusätzliche Taste bekommen kann (#3759).</summary>
procedure AddActionKey(const AScan: TActionScan; AAction: TCustomAction; const ATaken: string; AShortCut: TShortCut;
  AOrder: Integer);
var
  mHooked: Boolean;
  mItem: TAtlasKeyItem;
begin
  mHooked := (AScan.Hooked <> nil) and (AAction = AScan.Hooked);
  if mHooked and AScan.TakenOver then
  begin
    AddUnitSearchAction(AScan.Items, AAction, AShortCut, AOrder);
    Exit;
  end;
  mItem := ActionItem(AScan.Origins, AAction, AShortCut, AOrder, mHooked);
  AScan.Names.Mark(mItem, ATaken, Word(AAction.ShortCut));
  AScan.Items.Add(mItem);
end;

/// <summary>Aktion ohne Taste als Zeile, wenn sie im Fenster eine bekommen kann (#3759).</summary>
procedure AddKeylessAction(const AScan: TActionScan; AAction: TCustomAction; const ATaken: string; AOrder: Integer);
var
  mItem: TAtlasKeyItem;
begin
  if (AScan.Keyless = nil) or (ATaken = '') then
  begin
    Exit;
  end;
  mItem := ActionItem(AScan.Origins, AAction, 0, AOrder, False);
  AScan.Names.Mark(mItem, ATaken, 0);
  if mItem.IdeCommand <> '' then
  begin
    AScan.Keyless.Add(mItem);
  end;
end;

/// <summary>Erste und weitere Tasten einer Aktion; doppelte der ersten zählen nicht noch einmal. Ganz ohne Taste
/// eine Zeile unter den Befehlen ohne Taste (#3759).</summary>
procedure AddActionKeys(const AScan: TActionScan; AAction: TCustomAction; AOrder: Integer);
var
  mSecondary, mCount: Integer;
  mKey: TShortCut;
  mTaken: string;
begin
  mTaken := AScan.Names.Take(AAction.Name);
  if (AScan.Hooked <> nil) and (AAction = AScan.Hooked) then
  begin
    // Die Taste der Aktion „Units“ (#777) gehört zur Einstellung unitSearch.replaceIdeDialog.
    mTaken := '';
  end;
  mCount := AScan.Items.Count;
  if AAction.ShortCut <> 0 then
  begin
    AddActionKey(AScan, AAction, mTaken, AAction.ShortCut, AOrder);
  end;
  for mSecondary := 0 to AAction.SecondaryShortCuts.Count - 1 do
  begin
    mKey := AAction.SecondaryShortCuts.ShortCuts[mSecondary];
    if (mKey <> 0) and (mKey <> AAction.ShortCut) then
    begin
      AddActionKey(AScan, AAction, mTaken, mKey, AOrder);
    end;
  end;
  if AScan.Items.Count = mCount then
  begin
    AddKeylessAction(AScan, AAction, mTaken, AOrder);
  end;
end;

/// <summary>Alle Aktionen der IDE nach AScan; Items, Keyless und Origins setzt der Aufrufer.</summary>
procedure AddActions(const AScan: TActionScan; const AEntries: TArray<TAtlasKeyEntry>);
var
  mServices: INTAServices;
  mIndex: Integer;
  mScan: TActionScan;
begin
  if not Supports(BorlandIDEServices, INTAServices, mServices) or (mServices.ActionList = nil) then
  begin
    Exit;
  end;
  mScan := AScan;
  mScan.Hooked := TakenAction(TAtlasKeyFunction.UnitSearchIde);
  mScan.TakenOver := TAtlasKeyScan.UnitSearchTakenOver(AEntries);
  mScan.Names := TAtlasIdeCommandNames.Create(TAtlasSettings.Current);
  try
    for mIndex := 0 to mServices.ActionList.ActionCount - 1 do
    begin
      if mServices.ActionList.Actions[mIndex] is TCustomAction then
      begin
        AddActionKeys(mScan, TCustomAction(mServices.ActionList.Actions[mIndex]), mIndex);
      end;
    end;
  finally
    mScan.Names.Free;
  end;
end;

/// <summary>Bekannte Belegungen der Standard-Tastaturbelegung (#494), die keine Aktionen sind.</summary>
procedure AddKnownIdeKeys(AItems: TList<TAtlasKeyItem>);
var
  mKnown: TAtlasKeyOwner;
begin
  for mKnown in TAtlasKeyConflicts.KnownIdeKeys do
  begin
    AItems.Add(TAtlasKeyItem.Create(mKnown.ShortCut, ShortCutToText(TShortCut(mKnown.ShortCut)),
      TAtlasKeyScan.KnownIdeCommand(mKnown.Owner),
      TAtlasKeyProvenance.Create(TAtlasKeyOrigin.Ide, TAtlasKeyMap.cIdeName, TAtlasKeyContext.Editor,
      TAtlasKeySource.Binding, 'Editor.' + IntToStr(mKnown.ShortCut), 0)));
  end;
end;

/// <summary>Wirksame Tastaturbelegung des Editors für AKey: Code ihres Handlers; False ohne.</summary>
function LookupBinding(const AKeyboard: IOTAKeyboardServices; AKey: Word; out ACode: Pointer): Boolean;
var
  mBinding: TKeyBindingRec;
begin
  ACode := nil;
  mBinding := Default(TKeyBindingRec);
  try
    Result := AKeyboard.LookupKeyBinding([TShortCut(AKey)], mBinding);
  except
    // Eine Taste, die die IDE nicht auflösen kann, zählt als frei.
    on E: Exception do
    begin
      TAtlasGuard.Log('Tastenbelegung nicht auflösbar: ' + TAtlasGuard.ErrorText(E)); // german-ok Protokoll
      Result := False;
    end;
  end;
  if Result then
  begin
    ACode := TMethod(mBinding.KeyProc).Code;
  end;
  Result := Result and (ACode <> nil);
end;

/// <summary>Neue, wirksame Zeile für eine Belegung des Editors.</summary>
procedure AddEditorBinding(AItems: TList<TAtlasKeyItem>; AKey: Word; AOrigin: TAtlasKeyOrigin; const AName: string;
  AOrder: Integer);
var
  mItem: TAtlasKeyItem;
begin
  mItem := TAtlasKeyItem.Create(AKey, ShortCutToText(TShortCut(AKey)),
    TAtlasCommandsStrings.Text(TAtlasCommandsTextId.KeyMapEditorBinding), TAtlasKeyProvenance.Create(AOrigin, AName,
    TAtlasKeyContext.Editor, TAtlasKeySource.Binding, 'Editor.' + IntToStr(AKey), AOrder));
  mItem.Effective := True;
  AItems.Add(mItem);
end;

/// <summary>Tastaturbelegungen des Editors, soweit die IDE sie nennt: je Taste die wirksame mit ihrem Modul.
/// Atlas-Belegungen markieren die Atlas-Zeile als wirksam; Belegungen der IDE nur, wenn sie eine Taste von Atlas,
/// einer Erweiterung oder eine von Atlas an einen Befehl der IDE vergebene treffen; Belegungen anderer
/// Erweiterungen immer.</summary>
procedure AddBindings(AItems: TList<TAtlasKeyItem>; AOrigins: TOrigins);
var
  mKeyboard: IOTAKeyboardServices;
  mKey: Word;
  mCode: Pointer;
  mOrigin: TAtlasKeyOrigin;
  mName: string;
  mOrder: Integer;
begin
  if not Supports(BorlandIDEServices, IOTAKeyboardServices, mKeyboard) then
  begin
    Exit;
  end;
  mOrder := TAtlasKeyScan.cFirstBindingOrder;
  for mKey in TAtlasKeyScan.ProbeKeys(AItems.ToArray) do
  begin
    if not LookupBinding(mKeyboard, mKey, mCode) then
    begin
      Continue;
    end;
    mOrigin := AOrigins.OfAddress(mCode, mName);
    Inc(mOrder);
    case mOrigin of
      TAtlasKeyOrigin.Atlas:
        TAtlasKeyScan.MarkAtlasBinding(AItems, mKey);
      TAtlasKeyOrigin.Ide:
        if TAtlasKeyScan.MarkIdeBinding(AItems, mKey) then
        begin
          AddEditorBinding(AItems, mKey, TAtlasKeyOrigin.Ide, TAtlasKeyMap.cIdeName, mOrder);
        end;
    else
      AddEditorBinding(AItems, mKey, mOrigin, mName, mOrder);
    end;
  end;
end;

/// <summary>Zählung je Befehl aus der gemeinsamen Zählung (#600, #757); ohne sie bleibt sie 0.</summary>
procedure AddUsage(var AItems: TArray<TAtlasKeyItem>);
var
  mIndex: Integer;
  mId: string;
  mEntry: TAtlasCommandUsageEntry;
begin
  if TAtlasIdeCommandUsage.Instance = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to High(AItems) do
  begin
    mId := TAtlasKeyScan.UsageIdOf(AItems[mIndex]);
    if (mId <> '') and TAtlasIdeCommandUsage.UsageOf(mId, mEntry) then
    begin
      AItems[mIndex].MouseUses := mEntry.Mouse;
      AItems[mIndex].KeyUses := mEntry.Keyboard;
    end;
  end;
end;

type
  /// <summary>Was ein Knopf des Fensters mit der laufenden Übersicht tut.</summary>
  TKeyMapAction = reference to procedure(AMap: TAtlasIdeKeyMap);

/// <summary>Knopf des Fensters: führt AAction geschützt aus, solange es die Übersicht noch gibt.</summary>
function GuardedAction(const AAction: TKeyMapAction): TProc;
begin
  Result :=
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.Settings,
        procedure
        begin
          if TAtlasIdeKeyMap.Instance <> nil then
          begin
            AAction(TAtlasIdeKeyMap.Instance);
          end;
        end);
    end;
end;

{ TAtlasIdeKeyMap }

constructor TAtlasIdeKeyMap.Create;
begin
  inherited Create;
  FInstance := Self;
end;

destructor TAtlasIdeKeyMap.Destroy;
begin
  if FInstance = Self then
  begin
    FInstance := nil;
  end;
  FreeAndNil(FTimer);
  FreeAndNil(FWindow);
  inherited;
end;

procedure TAtlasIdeKeyMap.TimerTick(Sender: TObject);
begin
  FTimer.Enabled := False;
  TAtlasGuard.Run(TAtlasFeature.Settings,
    procedure
    begin
      if FInstance <> nil then
      begin
        FInstance.CheckNow;
      end;
    end);
end;

procedure TAtlasIdeKeyMap.Refresh;
var
  mItems: TArray<TAtlasKeyItem>;
  mKeyless: TList<TAtlasKeyItem>;
begin
  if FWindow = nil then
  begin
    Exit;
  end;
  mKeyless := TList<TAtlasKeyItem>.Create;
  try
    mItems := CollectRows(mKeyless);
    FWindow.SetItems(mItems, TAtlasKeyMap.KeylessItems(TAtlasCommandsServices.PaletteCommands, mItems) +
      mKeyless.ToArray);
  finally
    mKeyless.Free;
  end;
end;

/// <summary>Andere Belegungen einer Taste für den Zuweisungsdialog; eigene Routine, damit die Methodenreferenz
/// nur die Zeilen hält.</summary>
function HoldersLookup(const AItems: TArray<TAtlasKeyItem>; const AItem: TAtlasKeyItem): TFunc<Word, string>;
begin
  Result :=
    function(AKey: Word): string
    begin
      Result := TAtlasKeyMap.HoldersOf(AItems, AItem, AKey);
    end;
end;

procedure TAtlasIdeKeyMap.AssignKey(const AItem: TAtlasKeyItem);
var
  mBefore, mKey: Word;
  mHint: string;
  mSettings: TAtlasPluginSettings;
begin
  if (FWindow = nil) or not AItem.Assignable then
  begin
    Exit;
  end;
  mBefore := TAtlasKeyMap.AssignedKey(AItem, TAtlasSettings.Stored);
  mKey := mBefore;
  mHint := '';
  if AItem.IdeCommand <> '' then
  begin
    mHint := TAtlasCommandsStrings.Text(TAtlasCommandsTextId.KeyAssignIdeHint);
  end;
  if not TAtlasKeyAssignDialog.Execute(AItem.Command, mHint, mKey, HoldersLookup(FWindow.Items, AItem)) then
  begin
    Exit;
  end;
  mKey := TAtlasIdeCommandNames.AdditionalKey(FWindow.Items, AItem, mKey);
  if mKey = mBefore then
  begin
    Exit;
  end;
  // Erst jetzt lesen: Bei offenem Dialog können andere Einstellungen gespeichert worden sein.
  mSettings := TAtlasSettings.Stored;
  TAtlasKeyMap.Assign(AItem, mKey, mSettings);
  // Speichern meldet die Änderung; die Komposition belegt die Tasten daraufhin neu.
  TAtlasSettings.Update(mSettings);
  Refresh;
end;

/// <summary>Schreibt AText als UTF-8 mit BOM nach AFileName (wie TFile.WriteAllText mit TEncoding.UTF8).</summary>
procedure WriteUtf8(const AFileName, AText: string);
var
  mStream: TFileStream;
  mPreamble, mBytes: TBytes;
begin
  mPreamble := TEncoding.UTF8.GetPreamble;
  mBytes := TEncoding.UTF8.GetBytes(AText);
  mStream := TFileStream.Create(AFileName, fmCreate);
  try
    mStream.WriteBuffer(mPreamble, Length(mPreamble));
    mStream.WriteBuffer(mBytes, Length(mBytes));
  finally
    mStream.Free;
  end;
end;

procedure TAtlasIdeKeyMap.ExportHtml;
var
  mFileName, mHtml: string;
begin
  if FWindow = nil then
  begin
    Exit;
  end;
  mFileName := TAtlasKeyMap.ExportFile;
  try
    mHtml := FWindow.ExportHtml(FormatDateTime('ddddd t', Now));
    ForceDirectories(ExtractFileDir(mFileName));
    WriteUtf8(mFileName, mHtml);
    ShellExecute(0, 'open', PChar(mFileName), nil, nil, SW_SHOWNORMAL);
    // Anonym: nur die Anzahl, kein Pfad.
    TAtlasGuard.Log(Format('Tastenkürzel-Übersicht exportiert: %d Zeilen (#520)', [Length(FWindow.Shown)]));
  except
    on E: Exception do
      TAtlasCommandsServices.Message(TAtlasCommandsStrings.Fmt(TAtlasCommandsTextId.KeyMapExportFailed, [E.ClassName]));
  end;
end;

procedure TAtlasIdeKeyMap.OpenKeyConflicts;
var
  mOptions: IOTAEnvironmentOptions140;
  mServices: IOTAServices;
begin
  // Seite „Atlas.Tastenkonflikte“ (#494) unter Tools › Optionen; danach neu einlesen.
  if Supports(BorlandIDEServices, IOTAServices, mServices) and
    Supports(mServices.GetEnvironmentOptions, IOTAEnvironmentOptions140, mOptions) then
  begin
    mOptions.EditOptions('', 'Atlas.' + TAtlasStrings.Text(TAtlasTextId.KeysTitle));
  end;
  Refresh;
end;

/// <summary>Nachschlagen in AIds/AKeys (gleich lang); eigene Routine, damit die Methodenreferenz nur die Arrays hält.
/// </summary>
function ShortCutLookup(const AIds, AKeys: TArray<string>): TFunc<string, string>;
begin
  Result :=
    function(AId: string): string
    var
      mIndex: Integer;
    begin
      Result := '';
      for mIndex := 0 to High(AIds) do
      begin
        if SameText(AIds[mIndex], AId) then
        begin
          Exit(AKeys[mIndex]);
        end;
      end;
    end;
end;

class function TAtlasIdeKeyMap.Instance: TAtlasIdeKeyMap;
begin
  Result := FInstance;
end;

class function TAtlasIdeKeyMap.Collect: TArray<TAtlasKeyItem>;
begin
  Result := CollectRows(nil);
end;

class function TAtlasIdeKeyMap.CollectRows(AKeyless: TList<TAtlasKeyItem>): TArray<TAtlasKeyItem>;
var
  mScan: TActionScan;
  mOrigins: TOrigins;
  mItems: TList<TAtlasKeyItem>;
  mEntries: TArray<TAtlasKeyEntry>;
begin
  mEntries := AtlasEntries;
  // Liste statt Anhängen ans Array: Die IDE hat weit über tausend Aktionen.
  mItems := nil;
  mOrigins := nil;
  try
    mItems := TList<TAtlasKeyItem>.Create;
    mOrigins := TOrigins.Create;
    AddCommandKeys(mItems, TAtlasSettings.Current);
    AddAtlasKeys(mItems, mEntries);
    mScan := Default(TActionScan);
    mScan.Items := mItems;
    mScan.Keyless := AKeyless;
    mScan.Origins := mOrigins;
    AddActions(mScan, mEntries);
    AddKnownIdeKeys(mItems);
    AddBindings(mItems, mOrigins);
    Result := mItems.ToArray;
  finally
    mOrigins.Free;
    mItems.Free;
  end;
  TAtlasKeyMap.Analyze(Result);
  AddUsage(Result);
end;

class function TAtlasIdeKeyMap.AtlasEntries: TArray<TAtlasKeyEntry>;
var
  mIndex: Integer;
  mHooked: TBasicAction;
begin
  Result := TAtlasKeyEntry.AllFromSettings(TAtlasSettings.Current);
  mHooked := TakenAction(TAtlasKeyFunction.UnitSearchIde);
  for mIndex := 0 to High(Result) do
  begin
    if Result[mIndex].Func = TAtlasKeyFunction.UnitSearchIde then
    begin
      if mHooked is TCustomAction then
      begin
        Result[mIndex].Key := Word(TCustomAction(mHooked).ShortCut);
      end
      else
      begin
        Result[mIndex].Key := 0;
      end;
    end;
  end;
end;

class function TAtlasIdeKeyMap.SetupKeys: TArray<TAtlasSetupKey>;
var
  mItems: TArray<TAtlasKeyItem>;
  mEntry: TAtlasKeyEntry;
  mText, mOwner: string;
begin
  Result := nil;
  mItems := Collect;
  for mEntry in AtlasEntries do
  begin
    mText := '';
    if mEntry.Key <> 0 then
    begin
      mText := ShortCutToText(TShortCut(mEntry.Key));
    end;
    Result := Result + [TAtlasSetupKey.Create(TAtlasKeyScan.SetupEntry(mItems, mEntry, mOwner), mText, mOwner)];
  end;
end;

/// <summary>Fremde Belegung einer Taste aus den einmal gesammelten Besitzern AOwners.</summary>
function OwnerLookup(AOwners: TDictionary<Word, string>): TFunc<Word, string>;
begin
  Result :=
    function(AKey: Word): string
    begin
      Result := TAtlasIdeKeys.OwnerIn(AOwners, AKey);
    end;
end;

class function TAtlasIdeKeyMap.AtlasShortCuts: TFunc<string, string>;
var
  mEntry: TAtlasKeyEntry;
  mItem: TAtlasKeyItem;
  mIds, mKeys: TArray<string>;
  mOwners: TDictionary<Word, string>;
begin
  mIds := nil;
  mKeys := nil;
  // Besitzer aller IDE-Tasten in einem Lauf über die ActionList, nicht je Eintrag (Einträge × Aktionen).
  mOwners := TDictionary<Word, string>.Create;
  try
    TAtlasIdeKeys.CollectOwners(mOwners);
    // Frei zugewiesene Tasten (#2938) zuerst: Sie gehen beim Belegen vor; nur, wenn Atlas sie hält.
    for mItem in TAtlasKeyScan.CommandItems(TAtlasSettings.Current.CommandKeys, nil,
      TAtlasSettings.Current.EditorKeysPriority, OwnerLookup(mOwners), KeyTextOf()) do
    begin
      if mItem.Active then
      begin
        mIds := mIds + [mItem.CommandId];
        mKeys := mKeys + [mItem.KeyText];
      end;
    end;
    for mEntry in TAtlasKeyScan.HeldCommandKeys(AtlasEntries, OwnerLookup(mOwners)) do
    begin
      mIds := mIds + [TAtlasKeyMap.CommandIdOf(mEntry.Func)];
      mKeys := mKeys + [ShortCutToText(TShortCut(mEntry.Key))];
    end;
  finally
    mOwners.Free;
  end;
  Result := ShortCutLookup(mIds, mKeys);
end;

procedure TAtlasIdeKeyMap.ShowWindow;
begin
  ShowWindow('');
end;

/// <summary>„Zuweisen …“ des Fensters: geschützt, solange es die Übersicht noch gibt.</summary>
function AssignAction: TAtlasKeyAssignEvent;
begin
  Result :=
    procedure(const AItem: TAtlasKeyItem)
    var
      mItem: TAtlasKeyItem;
    begin
      mItem := AItem;
      TAtlasGuard.Run(TAtlasFeature.Settings,
        procedure
        begin
          if TAtlasIdeKeyMap.Instance <> nil then
          begin
            TAtlasIdeKeyMap.Instance.AssignKey(mItem);
          end;
        end);
    end;
end;

procedure TAtlasIdeKeyMap.ShowWindow(const AQuery: string);
begin
  if FWindow = nil then
  begin
    FWindow := TAtlasKeyMapWindow.CreateKeyMap(nil);
    if Application.MainForm <> nil then
    begin
      FWindow.PopupMode := pmExplicit;
      FWindow.PopupParent := Application.MainForm;
    end;
    FWindow.OnExport := GuardedAction(
      procedure(AMap: TAtlasIdeKeyMap)
      begin
        AMap.ExportHtml;
      end);
    FWindow.OnSettings := GuardedAction(
      procedure(AMap: TAtlasIdeKeyMap)
      begin
        AMap.OpenKeyConflicts;
      end);
    FWindow.OnRefresh := GuardedAction(
      procedure(AMap: TAtlasIdeKeyMap)
      begin
        AMap.Refresh;
      end);
    FWindow.OnAssign := AssignAction();
  end;
  Refresh;
  if AQuery <> '' then
  begin
    FWindow.SetQuery(AQuery);
  end;
  FWindow.Show;
  FWindow.BringToFront;
end;

procedure TAtlasIdeKeyMap.ShowAll;
begin
  ShowWindow;
  if FWindow <> nil then
  begin
    FWindow.SetQuery('');
  end;
end;

class procedure TAtlasIdeKeyMap.RegisterCommands(const ARegistry: IAtlasCommandRegistry);
var
  mRun: TProc;
  mVisible: TFunc<Boolean>;
begin
  // Typisierte Variablen: Delphi wählt die Überladung mit anonymen Methoden sonst nicht (E2250).
  mRun :=
    procedure
    begin
      if FInstance <> nil then
      begin
        FInstance.ShowWindow;
      end;
    end;
  mVisible :=
    function: Boolean
    begin
      Result := TAtlasSettings.Current.KeyOverview;
    end;
  ARegistry.RegisterCommand(cCommandId, TAtlasStrings.Text(TAtlasTextId.KeyMapMenu), '', mRun, mVisible);
end;

procedure TAtlasIdeKeyMap.CheckAtStart;
begin
  if FTimer = nil then
  begin
    FTimer := TTimer.Create(nil);
    FTimer.OnTimer := TimerTick;
  end;
  FTimer.Interval := cStartDelayMs;
  FTimer.Enabled := True;
end;

/// <summary>Schon beim Belegen (#494) gemeldete Tasten.</summary>
function ReportedKeys: TFunc<Word, Boolean>;
begin
  Result :=
    function(AKey: Word): Boolean
    begin
      Result := TAtlasIdeKeys.Reported(AKey);
    end;
end;

procedure TAtlasIdeKeyMap.CheckNow;
var
  mItems: TArray<TAtlasKeyItem>;
  mConflict: TAtlasKeyStartConflict;
  mWinner: string;
begin
  if (FWindow <> nil) and FWindow.Visible then
  begin
    Refresh;
  end;
  if not TAtlasSettings.Current.KeyStartupCheck then
  begin
    Exit;
  end;
  mItems := Collect;
  // Anonym: nur Zahlen.
  TAtlasGuard.Log(Format('Tastenkürzel: %d Belegungen, %d mit Konflikt, %d Atlas-Tasten betroffen (#520)',
    [Length(mItems), TAtlasKeyMap.ConflictCount(mItems), Length(TAtlasKeyMap.AtlasConflicts(mItems))]));
  for mConflict in TAtlasKeyScan.StartConflicts(mItems, ReportedKeys()) do
  begin
    if mConflict.Winner >= 0 then
    begin
      mWinner := mItems[mConflict.Winner].Holder;
    end
    else
    begin
      mWinner := TAtlasCommandsStrings.Text(TAtlasCommandsTextId.KeyMapNobody);
    end;
    TAtlasCommandsServices.Message(TAtlasCommandsStrings.Fmt(TAtlasCommandsTextId.KeyMapStartConflict,
      [mItems[mConflict.Index].KeyText, mItems[mConflict.Index].Command, mItems[mConflict.Partner].Holder,
      mWinner]));
    TAtlasIdeKeys.MarkReported(mItems[mConflict.Index].ShortCut);
  end;
end;

end.
