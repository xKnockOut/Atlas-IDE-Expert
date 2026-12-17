/// <summary>Tastenkürzel der Editorbefehle als eine Tastaturbindung der IDE, etwa Code-Aktionen und Auswahl
/// erweitern.</summary>
/// <remarks>
/// Tastenkürzel der Editorbefehle (#399) als eine Tastaturbindung der IDE
/// (IOTAKeyboardBinding): Code-Aktionen (Alt+Enter), Auswahl erweitern
/// (Strg+W) und verkleinern (Strg+Umschalt+W), Gehe zu Implementierung
/// (Strg+Alt+I), Gehe zu Typdefinition (ohne Vorgabe), letzte
/// Atlas-Änderung zurücknehmen (Strg+Alt+Z) und wiederherstellen
/// (Strg+Alt+Umschalt+Z, #721) sowie Deklaration ⇄ Implementierung
/// (Strg+Umschalt+↑/↓, #775), Unit ⇄ Testunit (#189) sowie die Liste der
/// Benachrichtigungen (#601, Strg+Umschalt+Alt+N, nur solange
/// notifications.enabled an ist) und die Brotkrumenleiste (#590,
/// Strg+Umschalt+., nur solange editor.breadcrumbs an ist) sowie der Sprung
/// zum Gegenstück (#635, Strg+Ü bzw. Strg+Umschalt+Ü zum Markieren, nur
/// solange keys.jumpToMatch an ist) und Zeilen verschieben bzw. duplizieren
/// (#634, Alt+↑/↓ und Umschalt+Alt+↑/↓ mit Vorrang, nur solange keys.moveLines
/// an ist) sowie die Mehrfachmarken (#589, Strg+D, Alt+Umschalt+I,
/// Strg+Alt+↑/↓ mit Rückfall an die IDE, nur solange editor.multiCursor an
/// ist), Blockkommentar umschalten (#703, Umschalt+Alt+A, nur solange
/// keys.toggleBlockComment an ist), Neue Zeile ober- oder unterhalb (#700,
/// Umschalt+Enter und Strg+Alt+Enter, nur solange keys.newLineAround an
/// ist) und Umschließung entfernen (#657, Strg+Umschalt+Entf, nur solange
/// keys.unwrap an ist) sowie die Tasten der Module (#1455, IAtlasKeySource:
/// etwa Lesezeichen samt Zifferntasten und Akkord, „Gezielt hineinspringen“).
/// Jede Taste wird wie
/// die der Befehlspalette vorher auf Konflikte geprüft (#494); ohne Vorrang
/// bleibt eine fremde Belegung aktiv. Jede Taste läuft unter der Sicherung
/// (#493) ihrer Funktion; Fehler einer Funktion schalten die Tasten der
/// übrigen nicht ab. Nach geänderten Einstellungen meldet
/// Rebind die Bindung neu an. Der Befehl läuft nach der Tastenverarbeitung
/// (ForceQueue), nicht in der Bindung selbst. Ausnahme sind Befehle mit
/// Rückfall (AddAttemptKey): Sie laufen sofort, und ohne Treffer führt die
/// Bindung die Aktion der IDE mit dieser Taste aus (F9 Fortsetzen, Strg+F2
/// Programm beenden; Atlas.Plugin.Commands.KeyFallback); ohne solche Aktion geht
/// die Taste an die nächste Bindung (krNextProc), beim Wechsel Deklaration ⇄
/// Implementierung also an die Klassennavigation der IDE. F3 und Umschalt+F3
/// suchen eine einzeilige Markierung vorwärts bzw. rückwärts; ohne Markierung
/// bleibt es bei „Erneut suchen“ der IDE. Strg+. (HideElementKey, #628) öffnet
/// das Menü „Ausblenden“ zu den Elementen der Zeile; ohne Element geht die Taste
/// an die IDE (IDE Insight).
/// Die Tasten der Atlas-Suche (#877, #878) und von „Units suchen“ (#777)
/// kommen vom Modul Suche (#1455); F3/Umschalt+F3 hier gelten nur, wenn es sie
/// nicht belegt.
/// Frei zugewiesene Tasten der Palettenbefehle (#2938, keys.commands, Vorgabe Strg+D für „Methode suchen …“)
/// kommen zuerst: Die Wahl des Benutzers geht den festen Atlas-Tasten vor. Sie führen den Befehl über
/// TAtlasCommandsServices.ExecuteCommand aus und suchen ihn erst beim Drücken, so erreicht die Taste ein abgemeldetes
/// Modul nicht mehr.
/// Die Tasten selbst nimmt TAtlasEditorKeyList (Atlas.IDE.Base.Commands.Hosting.KeyList) auf; die Gruppen nennt
/// IAtlasEditorKeyGroups aus der Registry (Atlas.IDE.Base.Foundation.EditorKeys, #2935), bei jedem Neubelegen neu
/// gesucht; ohne Anbieter belegt Rebind nur die Tasten der Palette und der Module.</remarks>
unit Atlas.IDE.Base.Commands.Hosting.Bindings;

interface

uses
  System.Classes,
  ToolsAPI,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.EditorKeys,
  Atlas.IDE.Base.Commands.Hosting.KeyList;

type
  /// <summary>Legt zur Liste AList den Adapter an, über den IAtlasEditorKeyGroups die Tasten aufnimmt (#2935).
  /// </summary>
  TAtlasEditorKeySinkFactory = reference to function(AList: TAtlasEditorKeyList): IAtlasEditorKeySink;

  TAtlasIdeEditorKeys = class(TAtlasEditorKeyList)
  private type
    TBinding = class(TNotifierObject, IOTAKeyboardBinding)
    private
      FOwner: TAtlasIdeEditorKeys;
      /// <summary>Tastendruck AKeyCode im Editor: führt den Befehl der Taste aus; ohne Besitzer bleibt er
      /// unbehandelt.</summary>
      procedure Pressed(const AContext: IOTAKeyContext; AKeyCode: TShortCut; var AResult: TKeyBindingResult);
    public
      /// <summary>Art der Bindung für die IDE: teilweise, sie ergänzt die bestehende Belegung.</summary>
      function GetBindingType: TBindingType;
      /// <summary>Anzeigename der Bindung in der IDE.</summary>
      function GetDisplayName: string;
      /// <summary>Eindeutiger Name der Bindung in der IDE.</summary>
      function GetName: string;
      /// <summary>Meldet alle Tasten der Liste bei der IDE an.</summary>
      procedure BindKeyboard(const BindingServices: IOTAKeyBindingServices);
    end;
  private
    FBinding: TBinding;
    // Hält das Binding am Leben: Abmelden gibt die Referenz der IDE frei, Rebind meldet es neu an.
    FBindingRef: IOTAKeyboardBinding;
    FBindingIndex: Integer;
    FNewSink: TAtlasEditorKeySinkFactory;
    /// <summary>Taste eines Moduls (#1455) nach ihrem Vorrang.</summary>
    procedure AddModuleKey(const AKey: TAtlasModuleKey);
    /// <summary>Frei zugewiesene Tasten der Palettenbefehle (#2938).</summary>
    procedure AddCommandKeys(const ACommandKeys: string);
    /// <summary>Tasten der Gruppen AGroups aus IAtlasEditorKeyGroups (#2935); ohne Anbieter keine.</summary>
    procedure AddGroups(const AGroups: array of TAtlasEditorKeyGroup);
  public
    /// <summary>ANewSink: Adapter der Liste für die Tastengruppen; setzt die Composition.</summary>
    constructor Create(const ANewSink: TAtlasEditorKeySinkFactory);
    destructor Destroy; override;
    /// <summary>Tasten nach den Einstellungen (neu) belegen; bei Konflikt ohne Vorrang nicht (#494).</summary>
    procedure Rebind;
    /// <summary>Alle Tasten verwerfen, ohne neu zu belegen: Ein Modul geht, seine Methodenreferenzen dürfen nicht
    /// bleiben (Regel 3).</summary>
    procedure Forget;
  end;

implementation

uses
  System.SysUtils,
  System.Actions,
  Winapi.Windows,
  Vcl.ActnList,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Commands.KeyFallback,
  Atlas.Plugin.Commands.KeyStroke,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Base.Commands.Hosting.IdeKeys,
  Atlas.IDE.Base.Commands.Hosting.Services,
  Atlas.Plugin.Commands.Contract,
  Atlas.Plugin.Commands.CustomKeys,
  Atlas.Plugin.Commands.KeyMap;

/// <summary>Taste AId eines Moduls (#1455): sucht sie beim Drücken neu, so erreicht die Taste ein abgemeldetes
/// Modul nicht mehr (Regel 3); ohne Modul geht sie an die IDE.</summary>
function ModuleAttempt(const AId: string): TFunc<Boolean>;
begin
  Result :=
    function: Boolean
    var
      mKey: TAtlasModuleKey;
    begin
      Result := False;
      for mKey in TAtlasCommandsServices.Keys do
      begin
        if SameText(mKey.Id, AId) then
        begin
          Exit(mKey.Attempt());
        end;
      end;
    end;
end;

/// <summary>Taste AId eines Moduls ohne Rückfall (#1455): läuft nach der Tastenverarbeitung, sucht die Taste dann
/// neu (Regel 3).</summary>
function ModuleRun(const AId: string): TProc;
begin
  Result :=
    procedure
    var
      mKey: TAtlasModuleKey;
    begin
      for mKey in TAtlasCommandsServices.Keys do
      begin
        if SameText(mKey.Id, AId) and Assigned(mKey.Run) then
        begin
          mKey.Run();
          Exit;
        end;
      end;
    end;
end;

/// <summary>Palettenbefehl AId über seine Taste (#2938): läuft nach der Tastenverarbeitung.</summary>
function CommandRun(const AId: string): TProc;
begin
  Result :=
    procedure
    begin
      TAtlasCommandsServices.ExecuteCommand(AId);
    end;
end;

/// <summary>Aktionen der IDE samt ihrer Kürzel für den Rückfall; AList hält die Aktion je Eintrag.</summary>
function FallbackActions(const AServices: INTAServices;
  out AList: TArray<TCustomAction>): TArray<TAtlasFallbackAction>;
var
  mIndex, mCount, mSecondary: Integer;
  mAction: TCustomAction;
begin
  Result := nil;
  SetLength(Result, AServices.ActionList.ActionCount);
  SetLength(AList, Length(Result));
  mCount := 0;
  for mIndex := 0 to AServices.ActionList.ActionCount - 1 do
  begin
    if AServices.ActionList.Actions[mIndex] is TCustomAction then
    begin
      mAction := TCustomAction(AServices.ActionList.Actions[mIndex]);
      AList[mCount] := mAction;
      Result[mCount].Category := mAction.Category;
      SetLength(Result[mCount].ShortCuts, mAction.SecondaryShortCuts.Count + 1);
      Result[mCount].ShortCuts[0] := mAction.ShortCut;
      for mSecondary := 0 to mAction.SecondaryShortCuts.Count - 1 do
      begin
        Result[mCount].ShortCuts[mSecondary + 1] := mAction.SecondaryShortCuts.ShortCuts[mSecondary];
      end;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
  SetLength(AList, mCount);
end;

/// <summary>Führt die erste freigegebene Aktion der IDE mit der Taste AKey aus (Rückfall einer Atlas-Taste ohne
/// Treffer); False ohne solche Aktion.</summary>
function RunIdeAction(AKey: TShortCut): Boolean;
var
  mServices: INTAServices;
  mList: TArray<TCustomAction>;
  mActions: TArray<TAtlasFallbackAction>;
  mIndex: Integer;
begin
  Result := False;
  if not Supports(BorlandIDEServices, INTAServices, mServices) or (mServices.ActionList = nil) then
  begin
    Exit;
  end;
  mActions := FallbackActions(mServices, mList);
  for mIndex in TAtlasKeyFallback.Candidates(mActions, AKey) do
  begin
    mList[mIndex].Update;
    if mList[mIndex].Enabled then
    begin
      mList[mIndex].Execute;
      Exit(True);
    end;
  end;
end;

{ TAtlasIdeEditorKeys.TBinding }

procedure TAtlasIdeEditorKeys.TBinding.Pressed(const AContext: IOTAKeyContext; AKeyCode: TShortCut;
  var AResult: TKeyBindingResult);
var
  mKey: TAtlasEditorKey;
  mFeature: TAtlasFeature;
  mProc: TProc;
  mAttempt: TFunc<Boolean>;
  mDone: Boolean;
  mWhat: string;
begin
  AResult := krUnhandled;
  if FOwner = nil then
  begin
    Exit;
  end;
  // Hat das Kontextmenü denselben Tastendruck über das Kürzel seiner Aktion schon ausgeführt, nicht noch einmal.
  if not TAtlasKeyStroke.Claim(AKeyCode, Cardinal(GetMessageTime)) then
  begin
    AResult := krHandled;
    Exit;
  end;
  for mKey in FOwner.Keys do
  begin
    if mKey.Key = AKeyCode then
    begin
      mFeature := mKey.Feature;
      if Assigned(mKey.Attempt) then
      begin
        mAttempt := mKey.Attempt;
        mDone := False;
        TAtlasGuard.Run(mFeature,
          procedure
          begin
            mDone := mAttempt();
          end);
        // Ohne Treffer zuerst die Aktion der IDE (F9, Strg+F2): krNextProc erreicht nur Tastaturbindungen.
        if mDone or RunIdeAction(AKeyCode) then
        begin
          AResult := krHandled;
        end
        else
        begin
          AResult := krNextProc;
        end;
        Exit;
      end;
      AResult := krHandled;
      mProc := mKey.Proc;
      mWhat := mKey.What;
      // Keine Exception an die IDE (#493); erst nach der Tastenverarbeitung. Ein Befehl des Benutzers: Sein
      // erster Fehler erscheint in der Meldungsansicht (Tasten mit Attempt bleiben still, ohne Treffer geht die
      // Taste ohnehin an die IDE).
      TAtlasMainThread.ForceQueue(mFeature,
        procedure
        begin
          TAtlasCommandScope.Run(mFeature, mWhat, mProc);
        end);
      Exit;
    end;
  end;
end;

function TAtlasIdeEditorKeys.TBinding.GetBindingType: TBindingType;
begin
  Result := btPartial;
end;

function TAtlasIdeEditorKeys.TBinding.GetDisplayName: string;
begin
  Result := 'Atlas-Editorbefehle';
end;

function TAtlasIdeEditorKeys.TBinding.GetName: string;
begin
  Result := 'Atlas.EditorCommands';
end;

procedure TAtlasIdeEditorKeys.TBinding.BindKeyboard(const BindingServices: IOTAKeyBindingServices);
var
  mKey: TAtlasEditorKey;
begin
  if FOwner <> nil then
  begin
    for mKey in FOwner.Keys do
    begin
      BindingServices.AddKeyBinding([mKey.Key], Pressed, nil);
    end;
  end;
end;

{ TAtlasIdeEditorKeys }

constructor TAtlasIdeEditorKeys.Create(const ANewSink: TAtlasEditorKeySinkFactory);
var
  mKeyboard: IOTAKeyboardServices;
begin
  inherited Create;
  FNewSink := ANewSink;
  FBindingIndex := -1;
  if Supports(BorlandIDEServices, IOTAKeyboardServices, mKeyboard) then
  begin
    FBinding := TBinding.Create;
    FBindingRef := FBinding;
    FBinding.FOwner := Self;
    Rebind;
  end;
end;

destructor TAtlasIdeEditorKeys.Destroy;
begin
  // Erst abmelden, dann freigeben (#493).
  if FBinding <> nil then
  begin
    FBinding.FOwner := nil;
  end;
  TAtlasIdeKeys.Unbind(FBindingIndex);
  inherited;
end;

procedure TAtlasIdeEditorKeys.AddModuleKey(const AKey: TAtlasModuleKey);
begin
  // Fehler im Modul schalten nur die Editorbefehle ab, nicht das Modul; Module sichern ihre Befehle selbst.
  if Assigned(AKey.Attempt) then
    case AKey.Priority of
      TAtlasKeyPriority.Take:
        AddPriorityAttemptKey(TAtlasFeature.EditorCommands, AKey.Key, AKey.Caption, ModuleAttempt(AKey.Id), True);
      TAtlasKeyPriority.Yield:
        AddPriorityAttemptKey(TAtlasFeature.EditorCommands, AKey.Key, AKey.Caption, ModuleAttempt(AKey.Id), False);
    else
      AddAttemptKey(TAtlasFeature.EditorCommands, AKey.Key, AKey.Caption, ModuleAttempt(AKey.Id));
    end
  else
    case AKey.Priority of
      TAtlasKeyPriority.Take:
        AddPriorityKey(TAtlasFeature.EditorCommands, AKey.Key, AKey.Caption, ModuleRun(AKey.Id), True);
      TAtlasKeyPriority.Yield:
        AddPriorityKey(TAtlasFeature.EditorCommands, AKey.Key, AKey.Caption, ModuleRun(AKey.Id), False);
    else
      AddKey(TAtlasFeature.EditorCommands, AKey.Key, AKey.Caption, ModuleRun(AKey.Id));
    end;
end;

procedure TAtlasIdeEditorKeys.AddCommandKeys(const ACommandKeys: string);
var
  mKeys: TArray<TAtlasCommandKey>;
  mKey: TAtlasCommandKey;
  mCommands: TArray<TAtlasCommand>;
begin
  mKeys := TAtlasCommandKeys.Parse(ACommandKeys);
  if mKeys = nil then
  begin
    Exit;
  end;
  mCommands := TAtlasCommandsServices.PaletteCommands;
  for mKey in mKeys do
  begin
    AddKey(TAtlasFeature.Palette, mKey.Key, TAtlasKeyMap.CommandCaption(mCommands, mKey.CommandId),
      CommandRun(mKey.CommandId));
  end;
end;

procedure TAtlasIdeEditorKeys.AddGroups(const AGroups: array of TAtlasEditorKeyGroup);
var
  mSource: IAtlasEditorKeyGroups;
  mSink: IAtlasEditorKeySink;
  mGroup: TAtlasEditorKeyGroup;
begin
  if not Assigned(FNewSink) or not TAtlasCommandsServices.First(IAtlasEditorKeyGroups,
    mSource) then
  begin
    Exit;
  end;
  mSink := FNewSink(Self);
  for mGroup in AGroups do
  begin
    mSource.AddKeys(mGroup, mSink);
  end;
end;

procedure TAtlasIdeEditorKeys.Forget;
begin
  Clear;
end;

procedure TAtlasIdeEditorKeys.Rebind;
var
  mSettings: TAtlasPluginSettings;
  mPrevious: string;
  mModuleKey: TAtlasModuleKey;
begin
  if FBinding = nil then
  begin
    Exit;
  end;
  mSettings := TAtlasSettings.Current;
  mPrevious := Bound;
  Clear;
  AddCommandKeys(mSettings.CommandKeys);
  AddGroups([TAtlasEditorKeyGroup.Basics, TAtlasEditorKeyGroup.Checks, TAtlasEditorKeyGroup.TextEdits]);
  // Tasten der Module (#1455), z. B. „Gezielt hineinspringen“ des Debuggers: ohne Treffer an die IDE.
  // Lesezeichen (#622, #1104) samt Akkord und Zifferntasten kommen ebenso vom Modul.
  for mModuleKey in TAtlasCommandsServices.Keys do
  begin
    AddModuleKey(mModuleKey);
  end;
  // Nach den Tasten der Module: Belegt die Suche (#878) F3 bzw. Umschalt+F3, schließt ihr Versuch Austrittspunkte
  // und Markierungssuche mit ein; sonst gelten die Tasten aus AddSearch.
  AddGroups([TAtlasEditorKeyGroup.Search, TAtlasEditorKeyGroup.Jumps, TAtlasEditorKeyGroup.Windows,
    TAtlasEditorKeyGroup.LineEdits, TAtlasEditorKeyGroup.CursorAndUndo]);
  if (Bound = mPrevious) and ((FBindingIndex >= 0) = (Bound <> '')) then
  begin
    Exit;
  end;
  if Bound = '' then
  begin
    TAtlasIdeKeys.Unbind(FBindingIndex);
  end
  else
  begin
    TAtlasIdeKeys.Bind(FBinding, FBindingIndex);
  end;
end;

end.
