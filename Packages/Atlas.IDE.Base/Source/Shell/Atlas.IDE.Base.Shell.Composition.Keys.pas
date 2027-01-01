/// <summary>Teil der Kompositionswurzel für die Tasten von Atlas (#399, #494, #520, #600, #3759).</summary>
/// <remarks>
/// Tasten von Atlas: Tastenkürzel der Editorbefehle (#399), eigene Tasten für Vervollständigung und Parameter-Hint
/// (#494), zusätzliche Tasten für Befehle der IDE (#3759), Neubelegung nach den Einstellungen und die Beobachtung
/// neuer Packages (#494, #520, #600).</remarks>
unit Atlas.IDE.Base.Shell.Composition.Keys;

interface

uses
  Atlas.IDE.Base.Adapters.CheckOnSave;

/// <summary>Alle Tasten von Atlas nach den Einstellungen neu belegen; bei Konflikt nur mit Vorrang (#494).</summary>
procedure RebindKeys;
/// <summary>Zusätzliche Tasten für Befehle der IDE (#3759) anlegen; belegt werden sie mit RebindKeys.</summary>
procedure StartIdeCommandKeys;
/// <summary>Zusätzliche Tasten für Befehle der IDE (#3759) zurücknehmen; die eingebauten bleiben.</summary>
procedure StopIdeCommandKeys;
/// <summary>Laufen die zusätzlichen Tasten für Befehle der IDE (#3759)?</summary>
function IdeCommandKeysStarted: Boolean;
/// <summary>Tastenkürzel der Editorbefehle (#399) anlegen und Änderungen der Registry beobachten.</summary>
procedure StartEditorKeys;
/// <summary>Beobachtung der Registry lösen und die Tastenkürzel der Editorbefehle freigeben.</summary>
procedure StopEditorKeys;
/// <summary>Laufen die Tastenkürzel der Editorbefehle (#399)?</summary>
function EditorKeysStarted: Boolean;
/// <summary>Eigene Taste für die Vervollständigung (#494) anmelden.</summary>
procedure StartCompletionKey;
/// <summary>Eigene Taste für die Vervollständigung (#494) freigeben.</summary>
procedure StopCompletionKey;
/// <summary>Ist die eigene Taste für die Vervollständigung (#494) angemeldet?</summary>
function CompletionKeyStarted: Boolean;
/// <summary>Eigene Taste für den Parameter-Hint (#494) anmelden.</summary>
procedure StartSignatureKey;
/// <summary>Eigene Taste für den Parameter-Hint (#494) freigeben.</summary>
procedure StopSignatureKey;
/// <summary>Ist die eigene Taste für den Parameter-Hint (#494) angemeldet?</summary>
function SignatureKeyStarted: Boolean;
/// <summary>Tastenbelegung der IDE für die Prüfung beim Speichern (Core.Compile.CheckOnSave).</summary>
function CheckOnSaveKeys: TAtlasCheckOnSaveKeys;
/// <summary>Paketbeobachtung und Meldung fremder Vervollständigung (#494).</summary>
procedure WatchKeys;
/// <summary>Paketbeobachtung (#494) beenden.</summary>
procedure UnwatchKeys;
/// <summary>Läuft die Paketbeobachtung (#494)?</summary>
function KeysWatched: Boolean;

implementation

uses
  System.SysUtils,
  Vcl.ActnList,
  Vcl.Forms,
  ToolsAPI,
  Atlas.IDE.Base.Commands.Hosting.IdeCommandNames,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Diagnostics.ExitWatch,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.IDE.Base.Shell.Composition.PluginSettings,
  Atlas.IDE.Base.Commands.Hosting.IdeKeys,
  Atlas.IDE.Base.Commands.Hosting.IdeCommandKeys,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Watch,
  Atlas.IDE.Base.Commands.Hosting.KeyList,
  Atlas.IDE.Base.Commands.Hosting.Bindings,
  Atlas.IDE.Base.Foundation.EditorKeys,
  Atlas.IDE.Base.Adapters.KeySink,
  Atlas.IDE.Base.Shell.Composition.Session,
  Atlas.IDE.Base.Shell.Composition.Status,
  Atlas.IDE.Base.Shell.Composition.Build,
  Atlas.IDE.Base.Shell.Composition.Tools,
  Atlas.IDE.Base.Shell.Composition.Palette,
  Atlas.Plugin.Localization.Language;

{$SCOPEDENUMS ON}

type
  /// <summary>Benutzertexte dieser Unit (#1458).</summary>
  TKeysText = (AtlasCompletion);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TKeysText] of TAtlasUiText = (
    (De: 'Atlas-Vervollständigung'; En: 'Atlas completion'));

var
  // Zusätzliche Tasten für Befehle der IDE (#3759).
  IdeCommandKeys: TAtlasIdeCommandKeys;
  // Tastenkürzel der Editorbefehle (#399).
  EditorKeys: TAtlasIdeEditorKeys;
  // Änderungen der Registry: Tasten der Module sofort vergessen (Regel 3).
  EditorKeysWatch: IAtlasRegistration;
  // Eigene Tasten für Vervollständigung und Parameter-Hint (#494); ohne Einstellung keine.
  CompletionKey: TAtlasIdeKeyBinding;
  SignatureKey: TAtlasIdeKeyBinding;
  // Installierte und entfernte Packages (#494); nil, solange sie niemand beobachtet.
  PackageWatch: TAtlasIdePackageWatch;

/// <summary>Tasten von Palette, Prüfung beim Speichern und Editorbefehlen.</summary>
procedure RebindCommandKeys;
begin
  if Palette <> nil then
  begin
    Palette.Rebind;
  end;
  if CheckOnSave <> nil then
  begin
    CheckOnSave.Rebind;
  end;
  if EditorKeys <> nil then
  begin
    EditorKeys.Rebind;
  end;
end;

/// <summary>Eigene Tasten für Vervollständigung und Parameter-Hint nach den Einstellungen.</summary>
procedure RebindCodeInsightKeys;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := PluginSettings.Current;
  if CompletionKey <> nil then
  begin
    CompletionKey.Rebind(Word(mSettings.CompletionKey), mSettings.CompletionKeyPriority,
      TAtlasStrings.Text(TAtlasTextId.SettingsCompletionKey));
  end;
  if SignatureKey <> nil then
  begin
    SignatureKey.Rebind(Word(mSettings.SignatureKey), mSettings.SignatureKeyPriority,
      TAtlasStrings.Text(TAtlasTextId.SettingsSignatureKey));
  end;
end;

procedure RebindKeys;
begin
  // Zuerst (#3759): Danach fragen die Atlas-Tasten, wem eine Taste gehört.
  if IdeCommandKeys <> nil then
  begin
    IdeCommandKeys.Apply(TAtlasIdeCommandNames.Wanted(PluginSettings.Current));
  end;
  RebindCommandKeys;
  RebindCodeInsightKeys;
  if QuickToggles <> nil then
  begin
    QuickToggles.Rebind;
  end;
  if DiagnosticMode <> nil then
  begin
    DiagnosticMode.Rebind;
  end;
end;

/// <summary>Aktionsliste der IDE; nil ohne.</summary>
function IdeActions: TFunc<TCustomActionList>;
begin
  Result :=
    function: TCustomActionList
    var
      mServices: INTAServices;
    begin
      Result := nil;
      if Supports(BorlandIDEServices, INTAServices, mServices) then
      begin
        Result := mServices.ActionList;
      end;
    end;
end;

procedure StartIdeCommandKeys;
begin
  IdeCommandKeys := TAtlasIdeCommandKeys.Create(IdeActions());
end;

procedure StopIdeCommandKeys;
begin
  FreeAndNil(IdeCommandKeys);
end;

function IdeCommandKeysStarted: Boolean;
begin
  Result := IdeCommandKeys <> nil;
end;

/// <summary>Aufrufe der Tastenliste AList.</summary>
function KeySinkHooks(AList: TAtlasEditorKeyList): TAtlasEditorKeySinkHooks;
begin
  Result.AddKey := AList.AddKey;
  Result.AddPriorityKey := AList.AddPriorityKey;
  // Anonym statt direkt: AddAttemptKey ist überladen.
  Result.AddAttemptKey :=
    procedure(AFeature: TAtlasFeature; AKey: Integer; const AWhat: string; const AAttempt: TFunc<Boolean>;
      ACheck: Boolean)
    begin
      AList.AddAttemptKey(AFeature, AKey, AWhat, AAttempt, ACheck);
    end;
  Result.AddPriorityAttemptKey := AList.AddPriorityAttemptKey;
end;

/// <summary>Adapter der Tastenliste für IAtlasEditorKeyGroups (#2935).</summary>
function NewKeySink(AList: TAtlasEditorKeyList): IAtlasEditorKeySink;
begin
  Result := TAtlasEditorKeySinkAdapter.Create(KeySinkHooks(AList));
end;

/// <summary>Ein Modul ging oder seine Tastengruppen änderten sich: Die Liste hält Methodenreferenzen des Moduls.
/// Sofort leeren, solange das Modul noch besteht (sonst Zugriffsverletzung beim Abbau von Base), und im
/// Hauptthread neu belegen. Beim Beenden der IDE nur leeren: Das Belegen fragt Editor und Tastendienst der IDE, und
/// die sind dann schon abgebaut.</summary>
procedure EditorKeysRegistryChanged(const AChange: TAtlasRegistryChange);
begin
  if (EditorKeys = nil) or not TAtlasRegistryWatch.Touches(AChange, IAtlasEditorKeyGroups) then
  begin
    Exit;
  end;
  EditorKeys.Forget;
  if TAtlasExitWatch.Closing(Application.Terminated, Application.MainForm) then
  begin
    Exit;
  end;
  TAtlasMainThread.Queue(TAtlasFeature.EditorCommands,
    procedure
    begin
      if EditorKeys <> nil then
      begin
        TAtlasGuard.Run(TAtlasFeature.EditorCommands,
          procedure
          begin
            EditorKeys.Rebind;
          end);
      end;
    end);
end;

procedure StartEditorKeys;
begin
  EditorKeys := TAtlasIdeEditorKeys.Create(NewKeySink);
  EditorKeysWatch := TAtlasRegistryWatch.Subscribe(AtlasModuleRegistry, EditorKeysRegistryChanged);
end;

procedure StopEditorKeys;
begin
  EditorKeysWatch := nil;
  FreeAndNil(EditorKeys);
end;

function EditorKeysStarted: Boolean;
begin
  Result := EditorKeys <> nil;
end;

procedure OpenCompletion;
begin
  if Manager <> nil then
  begin
    Manager.OpenCompletion;
  end;
end;

procedure StartCompletionKey;
begin
  CompletionKey := TAtlasIdeKeyBinding.Create('Atlas.Completion', cTexts[TKeysText.AtlasCompletion].Text,
    TAtlasFeature.Completion, OpenCompletion);
end;

procedure StopCompletionKey;
begin
  FreeAndNil(CompletionKey);
end;

function CompletionKeyStarted: Boolean;
begin
  Result := CompletionKey <> nil;
end;

procedure StartSignatureKey;
begin
  SignatureKey := TAtlasIdeKeyBinding.Create('Atlas.Signature', 'Atlas-Parameter-Hint', TAtlasFeature.Signature,
    OpenSignature);
end;

procedure StopSignatureKey;
begin
  FreeAndNil(SignatureKey);
end;

function SignatureKeyStarted: Boolean;
begin
  Result := SignatureKey <> nil;
end;

function CheckOnSaveKeys: TAtlasCheckOnSaveKeys;
begin
  Result.Decide :=
    function(AShortCut: Word; APriority: Boolean; const AWhat: string): Boolean
    begin
      Result := TAtlasIdeKeys.Decide(AShortCut, APriority, AWhat);
    end;
  Result.Bind :=
    procedure(const ABinding: IOTAKeyboardBinding; var AIndex: Integer)
    begin
      TAtlasIdeKeys.Bind(ABinding, AIndex);
    end;
  Result.Unbind :=
    procedure(var AIndex: Integer)
    begin
      TAtlasIdeKeys.Unbind(AIndex);
    end;
end;

procedure ReportForeignCompletion;
begin
  TAtlasGuard.Run(TAtlasFeature.Settings,
    procedure
    begin
      TAtlasIdeKeys.ReportForeignCompletion;
    end);
end;

/// <summary>Neue Packages können Tasten belegen oder eine eigene Vervollständigung mitbringen (#494): neu belegen,
/// gegen die Atlas-Tasten prüfen (#520), einmal für alle Module, und die Tastenkürzel-Tipps nachführen
/// (#600).</summary>
procedure PackagesChanged;
begin
  RebindKeys;
  TAtlasIdeKeys.ReportForeignCompletion;
  if KeyMap <> nil then
  begin
    KeyMap.CheckAtStart;
  end;
  if ShortcutTips <> nil then
  begin
    ShortcutTips.KeysChanged;
  end;
end;

procedure WatchKeys;
begin
  TAtlasMainThread.ForceQueue(TAtlasFeature.Settings, ReportForeignCompletion);
  FreeAndNil(PackageWatch);
  PackageWatch := TAtlasIdePackageWatch.Create(PackagesChanged);
end;

procedure UnwatchKeys;
begin
  FreeAndNil(PackageWatch);
end;

function KeysWatched: Boolean;
begin
  Result := PackageWatch <> nil;
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.IDE.Base.Shell.Composition.Keys', cTexts);

end.
