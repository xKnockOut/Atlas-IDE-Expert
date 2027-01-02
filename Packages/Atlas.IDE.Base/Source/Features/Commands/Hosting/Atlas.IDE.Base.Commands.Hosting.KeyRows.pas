/// <summary>Zeilen der Tastenkürzel-Übersicht aus der IDE: Aktionen, Tastaturbelegungen des Editors und die Tasten von
/// Atlas, ausgewertet mit Herkunft, Konflikten und Zählung.</summary>
/// <remarks>
/// Quelle der Tastenkürzel-Übersicht (#520); TAtlasIdeKeyMap zeigt die Zeilen und meldet Konflikte.
/// - Aktionen aus INTAServices.ActionList (Taste und Zweittasten, Herkunft über das Modul des OnExecute-Handlers bzw.
///   des Besitzers: Ordner der IDE = IDE, Atlas-Package = Atlas, sonst die Erweiterung mit ihrem Package-Namen).
/// - Die Tasten von Atlas (TAtlasKeyEntry.AllFromSettings) und die frei zugewiesenen (keys.commands, #2938).
/// - Tastaturbelegungen des Editors über IOTAKeyboardServices.LookupKeyBinding, soweit auslesbar: Die IDE nennt je
///   Taste nur die wirksame Belegung und deren Modul, keinen Befehlsnamen. Abgefragt werden die Tasten aller Einträge,
///   die bekannten Editor-Tasten (#494) und Buchstaben, Ziffern, Leertaste und Enter mit Strg oder Alt (auch mit
///   Umschaltung) sowie F1–F12. TAtlasKeyMap.Analyze wertet aus.
/// - Zählung der Tastenkürzel-Tipps (#600) je Zeile (TAtlasCommandsServices.UsageOf): Aktionen über ihren Namen,
///   Atlas-Tasten über den Befehl der Palette.
/// - Abgeschaltete Funktionen (TAtlasKeyEntry.Disabled, etwa #775 aus oder „Units suchen“ aus) bekommen keine Zeile und
///   sind kein Konflikt.
/// - Strg+F12 (#777): Die IDE-Aktion „Units“, an die sich „Units suchen“ hängt (das Modul Suche meldet sie über
///   IAtlasTakenActions, #1455), erscheint bei unitSearch.enabled und unitSearch.replaceIdeDialog als Atlas-Zeile mit
///   ihren echten Tasten, sonst als Aktion der IDE (ihr Handler liegt dann zwar in Atlas, ruft aber nur den Dialog der
///   IDE).
/// - Zuweisbare Aktionen der IDE ohne Taste (#3759) auf Wunsch getrennt; welche zuweisbar ist, entscheidet
///   TAtlasIdeCommandNames.</remarks>
unit Atlas.IDE.Base.Commands.Hosting.KeyRows;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Commands.KeyConflicts,
  Atlas.Plugin.Commands.KeyMap;

type
  /// <summary>Sammelt die Zeilen der Tastenkürzel-Übersicht (Hauptthread).</summary>
  TAtlasIdeKeyRows = class
  public
    /// <summary>Alle Belegungen aus IDE, Atlas und anderen Erweiterungen, ausgewertet; dazu nach AKeyless die
    /// zuweisbaren Aktionen der IDE ohne Taste (#3759), nil sammelt sie nicht.</summary>
    class function Collect(AKeyless: TList<TAtlasKeyItem>): TArray<TAtlasKeyItem>; static;
    /// <summary>TAtlasKeyEntry.AllFromSettings mit den aktuellen Einstellungen; bei Strg+F12 (#777) die Taste,
    /// die die übernommene Aktion der IDE wirklich hat (0, wenn Atlas sich nicht anhängen konnte).</summary>
    class function AtlasEntries: TArray<TAtlasKeyEntry>; static;
    /// <summary>Nennt den Editor der IDE, wenn seine Tastaturbelegung eine Taste hat; '' ohne und bei einer Belegung
    /// von Atlas oder einer Erweiterung (die stehen in Collect).</summary>
    class function EditorHolder: TFunc<Word, string>; static;
    /// <summary>Taste als Text, wie die IDE sie zeigt.</summary>
    class function KeyText: TFunc<Word, string>; static;
  end;

implementation

uses
  System.Classes,
  System.Actions,
  Winapi.Windows,
  Vcl.ActnList,
  Vcl.Menus,
  ToolsAPI,
  Atlas.Plugin.Commands.Contract,
  Atlas.IDE.Base.Commands.Hosting.IdeCommandNames,
  Atlas.Plugin.Commands.KeyCaptions,
  Atlas.IDE.Base.Commands.Hosting.KeyScan,
  Atlas.Plugin.Commands.Palette,
  Atlas.Plugin.Commands.Usage,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Commands.Hosting.IdeCommandKeys,
  Atlas.IDE.Base.Commands.Hosting.IdeKeys,
  Atlas.IDE.Base.Commands.Hosting.Services,
  Atlas.IDE.Base.Commands.Hosting.Texts;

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
    ASettings.EditorKeysPriority, mOwnerOf, TAtlasIdeKeyRows.KeyText()));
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
  for mIndex := 0 to High(AItems) do
  begin
    mId := TAtlasKeyScan.UsageIdOf(AItems[mIndex]);
    if (mId <> '') and TAtlasCommandsServices.UsageOf(mId, mEntry) then
    begin
      AItems[mIndex].MouseUses := mEntry.Mouse;
      AItems[mIndex].KeyUses := mEntry.Keyboard;
    end;
  end;
end;

{ TAtlasIdeKeyRows }

class function TAtlasIdeKeyRows.KeyText: TFunc<Word, string>;
begin
  Result :=
    function(AKey: Word): string
    begin
      Result := ShortCutToText(TShortCut(AKey));
    end;
end;

/// <summary>Hat die Tastaturbelegung des Editors der IDE selbst die Taste AKey?</summary>
function IsIdeBinding(AKey: Word): Boolean;
var
  mKeyboard: IOTAKeyboardServices;
  mOrigins: TOrigins;
  mCode: Pointer;
  mName: string;
begin
  Result := False;
  if not Supports(BorlandIDEServices, IOTAKeyboardServices, mKeyboard) or not LookupBinding(mKeyboard, AKey, mCode) then
  begin
    Exit;
  end;
  mOrigins := TOrigins.Create;
  try
    Result := mOrigins.OfAddress(mCode, mName) = TAtlasKeyOrigin.Ide;
  finally
    mOrigins.Free;
  end;
end;

class function TAtlasIdeKeyRows.EditorHolder: TFunc<Word, string>;
begin
  Result :=
    function(AKey: Word): string
    begin
      Result := '';
      if IsIdeBinding(AKey) then
      begin
        Result := TAtlasCommandsStrings.Text(TAtlasCommandsTextId.KeyAssignIdeEditor);
      end;
    end;
end;

class function TAtlasIdeKeyRows.Collect(AKeyless: TList<TAtlasKeyItem>): TArray<TAtlasKeyItem>;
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

class function TAtlasIdeKeyRows.AtlasEntries: TArray<TAtlasKeyEntry>;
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

end.
