/// <summary>Tabelle Kürzel zu Befehlen für die Tastenkürzel-Tipps, mit Kürzel und Beschriftung der Aktionen.</summary>
/// <remarks>
/// Tabelle Kürzel → Befehle der Tastenkürzel-Tipps (#600) und was die Tipps über Aktionen und Tasten wissen müssen
/// (Kürzel und Beschriftung einer Aktion, Taste einer Atlas-Funktion). Den Ablauf beschreibt
/// Atlas.IDE.Base.Commands.Hosting.ShortcutTips. Die Tabelle entsteht aus den Atlas-Tasten, die Atlas tatsächlich hält,
/// den beim Aufruf gelernten Kürzeln, den Aktionen der IDE mit Haupt- und Zweittasten und den Kürzeln mit zwei
/// Schritten aus den Menübeschriftungen; sie wird nach cKeysMaxAgeMs oder nach ResetKeys neu gebaut. Tabelle und
/// Tastenfolgen entscheidet Atlas.IDE.Base.Commands.Hosting.ShortcutTable (#1967).</remarks>
unit Atlas.IDE.Base.Commands.Hosting.ShortcutKeys;

interface

uses
  Winapi.Windows,
  System.Generics.Collections,
  Vcl.ActnList,
  Atlas.Plugin.Commands.KeyConflicts,
  Atlas.IDE.Base.Commands.Hosting.ShortcutTable;

type
  /// <summary>Kürzel und Beschriftungen von Aktionen der IDE und Tasten von Atlas.</summary>
  TAtlasIdeActionKeys = record
  public
    /// <summary>Aktuelle Millisekunden seit Systemstart, für die Zeitfenster der Tipps.</summary>
    class function Ticks: UInt64; static;
    /// <summary>Umschalttasten, die gerade gedrückt sind, als Bits wie in TShortCut.</summary>
    class function CurrentModifiers: Word; static;
    /// <summary>Aktion der IDE mit diesem Namen; nil ohne.</summary>
    class function FindAction(const AName: string): TCustomAction; static;
    /// <summary>Aktion gehört Atlas (eigene Aktionslisten, Kategorie „Atlas“); die melden sich selbst.</summary>
    class function IsAtlasAction(AAction: TCustomAction): Boolean; static;
    /// <summary>Kürzel einer Aktion als Text: Haupttaste, sonst die erste Zweittaste, sonst ein Kürzel aus einem
    /// Menü (auch mit zwei Schritten); '' ohne.</summary>
    class function ActionKeyText(AAction: TCustomAction): string; static;
    /// <summary>Beschriftung einer Aktion ohne Kürzelzeichen und Tab-Text; sonst ihr Name.</summary>
    class function ActionCaption(AAction: TCustomAction): string; static;
    /// <summary>Taste der Atlas-Funktion als Text, wenn Atlas sie hält (frei oder mit Vorrang, #494); sonst '',
    /// auch wenn die Funktion abgeschaltet ist (Suchfeld der Willkommensseite aus, #775 aus, „Units suchen“ aus).
    /// Immer aus den aktuellen Einstellungen: nach einer Neubelegung sofort die neue.</summary>
    class function AtlasKeyText(AFunc: TAtlasKeyFunction): string; static;
    /// <summary>Taste eines Atlas-Befehls: unter mehreren Tasten für denselben Befehl (#775 zwei Tasten, #777
    /// eigene Taste und Strg+F12) die erste, die Atlas hält; AFunc bekommt deren Funktion.</summary>
    class function AtlasCommandKeyText(const AId: string; var AFunc: TAtlasKeyFunction): string; static;
    /// <summary>Wie TAtlasIdeShortcutTips.KeyOnlyText.</summary>
    class function KeyOnlyText(const AId: string; out AKeyText: string): Boolean; static;
    /// <summary>Kürzel, Beschriftung und ob er von Atlas ist für einen Befehl der Befehlspalette (Atlas-Befehl
    /// oder Aktion der IDE); Kürzel und Beschriftung '', wenn es keine gibt.</summary>
    class procedure Describe(const AId: string; out AKeyText, ACaption: string; out AIsAtlas: Boolean); static;
  end;

  /// <summary>Tabelle Kürzel → Befehle und die Merker, wie ein Befehl gerade aufgerufen wurde.</summary>
  TAtlasIdeShortcutKeys = class
  public const
    /// <summary>Tabelle Kürzel → Befehle spätestens nach dieser Zeit neu bauen.</summary>
    cKeysMaxAgeMs = TAtlasShortcutTable.cMaxAgeMs;
    /// <summary>Eine Aktion zählt nur, wenn der Benutzer so kurz vorher etwas eingegeben hat.</summary>
    cUserInputMs = 1500;
    /// <summary>Selbst gemeldeter Aufruf: OnActionExecute derselben Aktion so lange danach nicht noch einmal.
    /// </summary>
    cExplicitMs = TAtlasShortcutTable.cExplicitMs;
  private
    FTable: TAtlasShortcutTable;
    /// <summary>Atlas-Tasten, die Atlas tatsächlich hält, und beim Aufruf gelernte Kürzel.</summary>
    procedure AddAtlasKeys;
    /// <summary>Haupt- und Zweittasten der Aktionen der IDE.</summary>
    procedure AddActionKeys;
    /// <summary>Kürzel mit zwei Schritten stehen nur in den Menübeschriftungen.</summary>
    procedure AddMenuKeys;
    /// <summary>Tabelle neu füllen (OnBuild der Tabelle).</summary>
    procedure BuildKeys;
  protected
    /// <summary>Tabelle beim nächsten Gebrauch neu bauen (Einstellungen oder Packages geändert).</summary>
    procedure ResetKeys;
    /// <summary>Kürzel einer Aktion außerhalb der Aktionsliste der IDE für die Tastatur merken.</summary>
    procedure Learn(const AId, AKeyText: string);
    /// <summary>Befehl hat sich selbst gemeldet; OnActionExecute zählt ihn cExplicitMs lang nicht noch einmal.
    /// </summary>
    procedure Explicit(const AId: string);
    /// <summary>Befehle, die ein WM_KEYDOWN auslöst; leer bei Wiederholung, Umschalttasten und Tasten ohne
    /// Befehl.</summary>
    function Stroke(const AMsg: TMsg): TArray<string>;
    /// <summary>Ein Aufruf der Aktion zählt als Aufruf per Maus: keine Aktion von Atlas, nicht schon selbst
    /// gemeldet, nicht über ihr Kürzel und mit einer Eingabe des Benutzers kurz zuvor.</summary>
    function CountsAsMouseUse(AAction: TCustomAction): Boolean;
  public
    /// <summary>Tabelle der Kürzel, die beim ersten Bedarf gebaut wird.</summary>
    constructor Create;
    destructor Destroy; override;
  end;

implementation

uses
  System.Actions,
  System.SysUtils,
  System.Classes,
  Vcl.Menus,
  ToolsAPI,
  Atlas.Plugin.Commands.KeyMap,
  Atlas.Plugin.Commands.Palette,
  Atlas.Plugin.Commands.ShortcutTips,
  Atlas.Plugin.Commands.KeyCaptions,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Base.Commands.Hosting.IdeKeys,
  Atlas.IDE.Base.Commands.Hosting.KeyRows,
  Atlas.Plugin.Diagnostics.UserIdle;

/// <summary>Der Benutzer hat gerade etwas eingegeben (Maus oder Tastatur, auch im Menü).</summary>
function UserJustActed: Boolean;
var
  mIdle: Cardinal;
begin
  if not TAtlasUserIdle.IdleMs(mIdle) then
  begin
    Exit(True);
  end;
  Result := mIdle < Cardinal(TAtlasIdeShortcutKeys.cUserInputMs);
end;

/// <summary>Kürzel aus Menüeinträgen: Aktion → Text hinter dem Tab der Beschriftung (auch Kürzel mit zwei
/// Schritten) bzw. ShortCut des Eintrags.</summary>
procedure CollectMenuKeys(AItem: TMenuItem; AResult: TDictionary<TBasicAction, string>);
var
  mIndex: Integer;
  mChild: TMenuItem;
  mText: string;
begin
  for mIndex := 0 to AItem.Count - 1 do
  begin
    mChild := AItem.Items[mIndex];
    if mChild.Action <> nil then
    begin
      mText := TAtlasShortcutTips.KeyTextOfCaption(mChild.Caption);
      if (mText = '') and (mChild.ShortCut <> 0) then
      begin
        mText := ShortCutToText(mChild.ShortCut);
      end;
      if (mText <> '') and not AResult.ContainsKey(mChild.Action) then
      begin
        AResult.Add(mChild.Action, mText);
      end;
    end;
    if mChild.Count > 0 then
    begin
      CollectMenuKeys(mChild, AResult);
    end;
  end;
end;

/// <summary>Kürzel aus dem Hauptmenü; mit AEditorMenus auch aus den Kontextmenüs des obersten Editorfensters.
/// </summary>
function MenuKeys(AEditorMenus: Boolean): TDictionary<TBasicAction, string>;
var
  mServices: INTAServices;
  mEditor: INTAEditorServices;
  mWindow: INTAEditWindow;
  mIndex: Integer;
begin
  Result := TDictionary<TBasicAction, string>.Create;
  if Supports(BorlandIDEServices, INTAServices, mServices) and (mServices.MainMenu <> nil) then
  begin
    CollectMenuKeys(mServices.MainMenu.Items, Result);
  end;
  if not AEditorMenus or not Supports(BorlandIDEServices, INTAEditorServices, mEditor) then
  begin
    Exit;
  end;
  mWindow := mEditor.TopEditWindow;
  if (mWindow = nil) or (mWindow.Form = nil) then
  begin
    Exit;
  end;
  for mIndex := 0 to mWindow.Form.ComponentCount - 1 do
  begin
    if mWindow.Form.Components[mIndex] is TPopupMenu then
    begin
      CollectMenuKeys(TPopupMenu(mWindow.Form.Components[mIndex]).Items, Result);
    end;
  end;
end;

/// <summary>Passt AShortCut zu den Tasten, die jetzt gedrückt sind bzw. eben gedrückt wurden (APrevKey vor weniger
/// als TAtlasShortcutTips.cChordMs)?</summary>
function MatchesShortCut(AShortCut, APrevKey: Word; APrevAge: UInt64): Boolean;
var
  mKey, mModifiers: Word;
begin
  Result := False;
  if AShortCut = 0 then
  begin
    Exit;
  end;
  mKey := AShortCut and $FF;
  mModifiers := AShortCut and TAtlasKeyMap.cModifierMask;
  if (GetKeyState(mKey) < 0) and (mModifiers = TAtlasIdeActionKeys.CurrentModifiers) then
  begin
    Exit(True);
  end;
  Result := (APrevKey = AShortCut) and (APrevAge < TAtlasShortcutTips.cChordMs);
end;

/// <summary>Wurde AAction gerade über eines ihrer Kürzel ausgelöst? Taste und Umschalttasten jetzt gedrückt bzw.
/// eben gedrückt (APrevKey vor weniger als TAtlasShortcutTips.cChordMs).</summary>
function ViaShortCut(AAction: TCustomAction; APrevKey: Word; APrevAge: UInt64): Boolean;
var
  mIndex: Integer;
begin
  Result := MatchesShortCut(Word(AAction.ShortCut), APrevKey, APrevAge);
  mIndex := 0;
  while not Result and (mIndex < AAction.SecondaryShortCuts.Count) do
  begin
    Result := MatchesShortCut(Word(AAction.SecondaryShortCuts.ShortCuts[mIndex]), APrevKey, APrevAge);
    Inc(mIndex);
  end;
end;

/// <summary>Taste zählt nie für sich (Umschalttasten, Windows-Taste, Feststelltaste).</summary>
function IsModifierKey(AKey: Word): Boolean;
begin
  case AKey of
    VK_SHIFT, VK_CONTROL, VK_MENU, VK_LWIN, VK_RWIN, VK_CAPITAL:
      Result := True;
  else
    Result := False;
  end;
end;

{ TAtlasIdeActionKeys }

class function TAtlasIdeActionKeys.Ticks: UInt64;
begin
  Result := TThread.GetTickCount64;
end;

class function TAtlasIdeActionKeys.CurrentModifiers: Word;
begin
  Result := 0;
  if GetKeyState(VK_SHIFT) < 0 then
  begin
    Result := Result or TAtlasKeyConflicts.cScShift;
  end;
  if GetKeyState(VK_CONTROL) < 0 then
  begin
    Result := Result or TAtlasKeyConflicts.cScCtrl;
  end;
  if GetKeyState(VK_MENU) < 0 then
  begin
    Result := Result or TAtlasKeyConflicts.cScAlt;
  end;
end;

class function TAtlasIdeActionKeys.FindAction(const AName: string): TCustomAction;
var
  mServices: INTAServices;
  mIndex: Integer;
begin
  Result := nil;
  if (AName = '') or not Supports(BorlandIDEServices, INTAServices, mServices) or (mServices.ActionList = nil) then
  begin
    Exit;
  end;
  for mIndex := 0 to mServices.ActionList.ActionCount - 1 do
  begin
    if (mServices.ActionList.Actions[mIndex] is TCustomAction) and
      SameText(mServices.ActionList.Actions[mIndex].Name, AName) then
    begin
      Exit(TCustomAction(mServices.ActionList.Actions[mIndex]));
    end;
  end;
end;

class function TAtlasIdeActionKeys.IsAtlasAction(AAction: TCustomAction): Boolean;
begin
  Result := SameText(AAction.Category, 'Atlas') or AAction.Category.StartsWith('Atlas.', True);
end;

class function TAtlasIdeActionKeys.ActionKeyText(AAction: TCustomAction): string;
var
  mKeys: TDictionary<TBasicAction, string>;
  mIndex: Integer;
begin
  if AAction.ShortCut <> 0 then
  begin
    Exit(ShortCutToText(AAction.ShortCut));
  end;
  for mIndex := 0 to AAction.SecondaryShortCuts.Count - 1 do
  begin
    if AAction.SecondaryShortCuts.ShortCuts[mIndex] <> 0 then
    begin
      Exit(ShortCutToText(AAction.SecondaryShortCuts.ShortCuts[mIndex]));
    end;
  end;
  mKeys := MenuKeys(True);
  try
    if not mKeys.TryGetValue(AAction, Result) then
    begin
      Result := '';
    end;
  finally
    mKeys.Free;
  end;
end;

class function TAtlasIdeActionKeys.ActionCaption(AAction: TCustomAction): string;
var
  mTab: Integer;
begin
  Result := AAction.Caption;
  mTab := Pos(#9, Result);
  if mTab > 0 then
  begin
    Result := Copy(Result, 1, mTab - 1);
  end;
  Result := TAtlasCommandPalette.CleanCaption(Result);
  if Result = '' then
  begin
    Result := AAction.Name;
  end;
end;

class function TAtlasIdeActionKeys.AtlasKeyText(AFunc: TAtlasKeyFunction): string;
var
  mEntry: TAtlasKeyEntry;
begin
  Result := '';
  for mEntry in TAtlasIdeKeyRows.AtlasEntries do
  begin
    if mEntry.Func = AFunc then
    begin
      // Das Suchfeld der Willkommensseite hat immer Vorrang; dort gibt es keinen Aufruf per Maus.
      if (mEntry.Key <> 0) and not mEntry.Disabled and
        TAtlasKeyConflicts.ShouldBind(mEntry.Key, TAtlasIdeKeys.Owner(mEntry.Key), mEntry.Priority) then
      begin
        Result := ShortCutToText(TShortCut(mEntry.Key));
      end;
      Exit;
    end;
  end;
end;

class function TAtlasIdeActionKeys.AtlasCommandKeyText(const AId: string; var AFunc: TAtlasKeyFunction): string;
var
  mFunc: TAtlasKeyFunction;
begin
  Result := '';
  for mFunc := Low(TAtlasKeyFunction) to High(TAtlasKeyFunction) do
  begin
    if SameText(TAtlasShortcutTips.AtlasCommandId(mFunc), Trim(AId)) then
    begin
      Result := AtlasKeyText(mFunc);
      if Result <> '' then
      begin
        AFunc := mFunc;
        Exit;
      end;
    end;
  end;
end;

class function TAtlasIdeActionKeys.KeyOnlyText(const AId: string; out AKeyText: string): Boolean;
var
  mFunc: TAtlasKeyFunction;
  mEntry: TAtlasKeyEntry;
begin
  AKeyText := '';
  Result := TAtlasShortcutTips.IsKeyOnly(AId, mFunc);
  if not Result then
  begin
    Exit;
  end;
  AKeyText := AtlasKeyText(mFunc);
  if AKeyText <> '' then
  begin
    Exit;
  end;
  // Vervollständigung und Parameter-Hint ohne eigene Taste laufen über Code Insight mit der Taste der IDE.
  for mEntry in TAtlasKeyEntry.AllFromSettings(TAtlasSettings.Current) do
  begin
    if (mEntry.Func = mFunc) and (mEntry.Key = 0) and (mEntry.IdeKey <> 0) then
    begin
      AKeyText := ShortCutToText(TShortCut(mEntry.IdeKey));
      Exit;
    end;
  end;
end;

class procedure TAtlasIdeActionKeys.Describe(const AId: string; out AKeyText, ACaption: string;
  out AIsAtlas: Boolean);
var
  mFunc: TAtlasKeyFunction;
  mAction: TCustomAction;
begin
  AKeyText := '';
  ACaption := '';
  AIsAtlas := True;
  if TAtlasShortcutTips.AtlasFunctionOf(AId, mFunc) then
  begin
    AKeyText := AtlasCommandKeyText(AId, mFunc);
    ACaption := TAtlasKeyCaptions.FunctionCaption(mFunc);
  end
  else if not AId.StartsWith('Atlas.', True) then
  begin
    // Aktion der IDE aus der Befehlspalette; ein Befehl von Atlas ohne eigene Taste bekommt keinen Tipp, aber
    // dieselbe Prüfung.
    mAction := FindAction(AId);
    AIsAtlas := False;
    if mAction <> nil then
    begin
      AKeyText := ActionKeyText(mAction);
      ACaption := ActionCaption(mAction);
      AIsAtlas := IsAtlasAction(mAction);
    end;
  end;
end;

{ TAtlasIdeShortcutKeys }

constructor TAtlasIdeShortcutKeys.Create;
begin
  inherited Create;
  FTable := TAtlasShortcutTable.Create;
  FTable.OnBuild := BuildKeys;
end;

destructor TAtlasIdeShortcutKeys.Destroy;
begin
  FTable.Free;
  inherited;
end;

procedure TAtlasIdeShortcutKeys.AddAtlasKeys;
var
  mFunc: TAtlasKeyFunction;
begin
  for mFunc := Low(TAtlasKeyFunction) to High(TAtlasKeyFunction) do
  begin
    FTable.AddText(TAtlasIdeActionKeys.AtlasKeyText(mFunc), TAtlasShortcutTips.AtlasCommandId(mFunc));
  end;
  // Beim Aufruf gelernte Kürzel (Aktionen des Editor-Kontextmenüs).
  FTable.AddLearned;
end;

procedure TAtlasIdeShortcutKeys.AddActionKeys;
var
  mServices: INTAServices;
  mIndex, mSecondary: Integer;
  mAction: TCustomAction;
  mKey: Word;
begin
  if not Supports(BorlandIDEServices, INTAServices, mServices) or (mServices.ActionList = nil) then
  begin
    Exit;
  end;
  for mIndex := 0 to mServices.ActionList.ActionCount - 1 do
  begin
    if not (mServices.ActionList.Actions[mIndex] is TCustomAction) then
    begin
      Continue;
    end;
    mAction := TCustomAction(mServices.ActionList.Actions[mIndex]);
    if (mAction.Name = '') or TAtlasIdeActionKeys.IsAtlasAction(mAction) then
    begin
      Continue;
    end;
    FTable.AddKey(Word(mAction.ShortCut), mAction.Name);
    for mSecondary := 0 to mAction.SecondaryShortCuts.Count - 1 do
    begin
      mKey := Word(mAction.SecondaryShortCuts.ShortCuts[mSecondary]);
      if mKey <> Word(mAction.ShortCut) then
      begin
        FTable.AddKey(mKey, mAction.Name);
      end;
    end;
  end;
end;

procedure TAtlasIdeShortcutKeys.AddMenuKeys;
var
  mMenu: TDictionary<TBasicAction, string>;
  mPair: TPair<TBasicAction, string>;
  mAction: TCustomAction;
begin
  mMenu := MenuKeys(False);
  try
    for mPair in mMenu do
    begin
      if not (mPair.Key is TCustomAction) then
      begin
        Continue;
      end;
      mAction := TCustomAction(mPair.Key);
      if (mAction.Name <> '') and (mAction.ShortCut = 0) and not TAtlasIdeActionKeys.IsAtlasAction(mAction) then
      begin
        FTable.AddText(mPair.Value, mAction.Name);
      end;
    end;
  finally
    mMenu.Free;
  end;
end;

procedure TAtlasIdeShortcutKeys.BuildKeys;
var
  mServices: INTAServices;
begin
  AddAtlasKeys;
  // Ohne Aktionsliste der IDE auch keine Menükürzel.
  if not Supports(BorlandIDEServices, INTAServices, mServices) or (mServices.ActionList = nil) then
  begin
    Exit;
  end;
  AddActionKeys;
  AddMenuKeys;
end;

procedure TAtlasIdeShortcutKeys.ResetKeys;
begin
  FTable.Invalidate;
end;

procedure TAtlasIdeShortcutKeys.Learn(const AId, AKeyText: string);
begin
  if (AKeyText <> '') and (TAtlasIdeActionKeys.FindAction(AId) = nil) then
  begin
    FTable.Learn(AId, AKeyText);
  end;
end;

procedure TAtlasIdeShortcutKeys.Explicit(const AId: string);
begin
  FTable.Explicit(AId, TAtlasIdeActionKeys.Ticks);
end;

function TAtlasIdeShortcutKeys.Stroke(const AMsg: TMsg): TArray<string>;
const
  // Bit 30 von lParam: Taste war schon gedrückt (Wiederholung).
  cPreviousKeyState = $40000000;
var
  mKey, mShortCut: Word;
begin
  Result := nil;
  // Wiederholung beim Festhalten zählt nicht.
  if (AMsg.lParam and cPreviousKeyState) <> 0 then
  begin
    Exit;
  end;
  mKey := Word(AMsg.wParam);
  if IsModifierKey(mKey) then
  begin
    Exit;
  end;
  mShortCut := (mKey and $FF) or TAtlasIdeActionKeys.CurrentModifiers;
  Result := FTable.Stroke(mShortCut, TAtlasShortcutTips.IsShortCutStroke(mShortCut), TAtlasIdeActionKeys.Ticks);
end;

function TAtlasIdeShortcutKeys.CountsAsMouseUse(AAction: TCustomAction): Boolean;
var
  mNow: UInt64;
begin
  mNow := TAtlasIdeActionKeys.Ticks;
  // Namenlose Aktionen und die von Atlas (Kontextmenü, #399) melden sich selbst bzw. zählen nicht.
  if (AAction.Name = '') or TAtlasIdeActionKeys.IsAtlasAction(AAction) then
  begin
    Result := False;
  end
  // Von der Befehlspalette schon gemeldet.
  else if FTable.IsExplicit(AAction.Name, mNow) then
  begin
    Result := False;
  end
  // Über das Kürzel: zählt schon die Tastatur.
  else if ViaShortCut(AAction, FTable.PrevKey, FTable.PrevAge(mNow)) then
  begin
    Result := False;
  end
  else
  begin
    // Aufrufe der IDE aus dem Programm heraus, ohne Eingabe des Benutzers, zählen nicht.
    Result := UserJustActed;
  end;
end;

end.
