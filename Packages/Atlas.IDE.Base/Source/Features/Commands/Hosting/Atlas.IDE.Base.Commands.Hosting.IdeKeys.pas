/// <summary>Tastenkürzel von Atlas in der IDE: belegt Tasten nur, wenn sie frei sind, und meldet Konflikte.</summary>
/// <remarks>
/// Tastenkürzel von Atlas in der IDE (#494): vor dem Belegen prüfen, ob die
/// IDE oder eine andere Erweiterung die Taste schon nutzt (Aktionen aus
/// INTAServices.ActionList, bekannte Editor-Belegungen). Ohne Vorrang bleibt die
/// fremde Belegung aktiv und Atlas meldet den Konflikt in der Meldungsansicht.
/// Beim Start außerdem Hinweis auf Erweiterungen mit eigener Vervollständigung.
/// Nach dem Installieren oder Entfernen von Packages prüft Atlas erneut
/// (TAtlasIdePackageWatch), aber erst über einen Zeitgeber aus der Nachrichtenschleife:
/// Ein eingereihter Eintrag (TAtlasMainThread) liefe auch in einem
/// verschachtelten CheckSynchronize, etwa wenn eine Erweiterung beim Entladen
/// mit TThread.WaitFor auf ihren Thread wartet. Die IDE ist dann mitten im
/// Laden bzw. Entladen, und IOTAKeyboardServices greift beim Neubelegen auf
/// Belegungen zu, deren Daten schon weg sind (Zugriffsverletzung in coreide).
/// TAtlasIdeKeyBinding belegt eine einzelne Taste für eine
/// Aktion, etwa die eigenen Tasten für Vervollständigung und Parameter-Hint.
/// Gemeldete Tasten merkt sich Reported, damit die Prüfung beim Start (#520)
/// denselben Konflikt nicht ein zweites Mal meldet.</remarks>
unit Atlas.IDE.Base.Commands.Hosting.IdeKeys;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  Vcl.ExtCtrls,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard;

type
  /// <summary>Eine Taste von Atlas für eine Aktion; Rebind belegt sie nach den Regeln von #494.</summary>
  TAtlasIdeKeyBinding = class
  private type
    TBinding = class(TNotifierObject, IOTAKeyboardBinding)
    private
      FOwner: TAtlasIdeKeyBinding;
      /// <summary>Tastendruck AKeyCode: führt die Aktion der Bindung einmal aus.</summary>
      procedure Execute(const AContext: IOTAKeyContext; AKeyCode: TShortCut; var AResult: TKeyBindingResult);
    public
      /// <summary>Art der Bindung für die IDE: teilweise, sie ergänzt die bestehende Belegung.</summary>
      function GetBindingType: TBindingType;
      /// <summary>Anzeigename der Bindung in der IDE.</summary>
      function GetDisplayName: string;
      /// <summary>Eindeutiger Name der Bindung in der IDE.</summary>
      function GetName: string;
      /// <summary>Meldet die Taste der Bindung bei der IDE an; ohne Taste nichts.</summary>
      procedure BindKeyboard(const BindingServices: IOTAKeyBindingServices);
    end;
  private
    FName: string;
    FDisplayName: string;
    FAction: TProc;
    FFeature: TAtlasFeature;
    // False: FAction schützt sich selbst (CreateWrapped), FFeature gilt nicht.
    FGuarded: Boolean;
    FBinding: TBinding;
    // Hält das Binding am Leben: Abmelden gibt die Referenz der IDE frei.
    FBindingRef: IOTAKeyboardBinding;
    FIndex: Integer;
    FKey: Word;
  public
    /// <summary>AFeature: Fehler in AAction zählt die Sicherung dieses Features (#493).</summary>
    constructor Create(const AName, ADisplayName: string; AFeature: TAtlasFeature; const AAction: TProc);
    /// <summary>Wie Create, aber AAction ist schon geschützt (TAtlasGuard.Wrap des Aufrufers, #3093: Verträge
    /// der Foundation kennen TAtlasFeature nicht).</summary>
    constructor CreateWrapped(const AName, ADisplayName: string; const AAction: TProc);
    destructor Destroy; override;
    /// <summary>AKey (0 = keine) belegen, bei fremder Belegung nur mit APriority; AWhat für die Meldung.</summary>
    procedure Rebind(AKey: Word; APriority: Boolean; const AWhat: string);
    /// <summary>Belegte Taste; 0 ohne.</summary>
    property Key: Word read FKey;
  end;

  /// <summary>Beobachtet installierte und entfernte Packages vom Anlegen bis zur Freigabe. Gemeldet wird im Hauptthread
  /// einmal nach der letzten von mehreren Meldungen und erst aus der Nachrichtenschleife, nie verschachtelt in einem
  /// CheckSynchronize mitten im Laden oder Entladen.</summary>
  TAtlasIdePackageWatch = class
  public const
    /// <summary>Ruhe nach der letzten Paketmeldung, bevor neu geprüft wird.</summary>
    cQuietMs = 500;
  private type
    TNotifier = class(TNotifierObject, IOTAIDENotifier)
    private
      // nil nach der Freigabe der Beobachtung; die IDE kann den Notifier länger halten.
      FOwner: TAtlasIdePackageWatch;
    public
      /// <summary>Ein Package wurde installiert oder entfernt: startet den Zeitgeber für die Meldung.</summary>
      procedure FileNotification(NotifyCode: TOTAFileNotification; const FileName: string; var Cancel: Boolean);
      /// <summary>Vor dem Übersetzen: nichts zu tun.</summary>
      procedure BeforeCompile(const Project: IOTAProject; var Cancel: Boolean);
      /// <summary>Nach dem Übersetzen: nichts zu tun.</summary>
      procedure AfterCompile(Succeeded: Boolean);
    end;
  private
    FChanged: TProc;
    // Startet jede Paketmeldung neu; läuft nur aus der Nachrichtenschleife, nie in CheckSynchronize.
    FTimer: TTimer;
    FNotifier: TNotifier;
    // Hält den Notifier, auch wenn ihn die IDE nicht annimmt.
    FNotifierRef: IOTAIDENotifier;
    FIndex: Integer;
    /// <summary>Zeitgeber abgelaufen: meldet die geänderten Packages einmal weiter.</summary>
    procedure TimerTick(Sender: TObject);
  public
    /// <summary>AChanged nach jeder Änderung der Packages aufrufen.</summary>
    constructor Create(const AChanged: TProc);
    /// <summary>Meldet den Notifier ab und verwirft eine wartende Meldung.</summary>
    destructor Destroy; override;
    /// <summary>Package dazu oder weg: AChanged nach cQuietMs Ruhe, jede weitere Meldung beginnt neu.</summary>
    procedure PackagesChanged;
  end;

  /// <summary>Fragen zur Tastenbelegung der IDE, An- und Abmelden von Bindungen. Gemerkt ist nur, was in dieser Sitzung
  /// schon gemeldet wurde.</summary>
  TAtlasIdeKeys = class
  private class var
    FReported: TArray<string>;
    // Tasten, zu denen schon ein Konflikt gemeldet ist (#520).
    FReportedKeys: TArray<Word>;
    // Schon gemeldete Erweiterungen mit eigener Vervollständigung: nach Package-Änderungen nur neue melden.
    FForeignReported: TArray<string>;
  public
    /// <summary>Wer belegt AShortCut außer Atlas? '' wenn frei.</summary>
    class function Owner(AShortCut: Word): string; static;
    /// <summary>Besitzer aller Tasten der IDE-Aktionen (nicht Atlas) in einem einzigen Lauf über die ActionList
    /// nach AOwners; die erste Aktion je Taste gewinnt wie bei Owner. Für viele Abfragen hintereinander: Owner
    /// läuft je Aufruf über die ganze ActionList.</summary>
    class procedure CollectOwners(AOwners: TDictionary<Word, string>); static;
    /// <summary>Wie Owner, aber aus den mit CollectOwners gesammelten Besitzern.</summary>
    class function OwnerIn(AOwners: TDictionary<Word, string>; AShortCut: Word): string; static;
    /// <summary>Soll Atlas AShortCut für AWhat belegen? Meldet einen Konflikt einmal je Taste und Besitzer.</summary>
    class function Decide(AShortCut: Word; APriority: Boolean; const AWhat: string): Boolean; static;
    /// <summary>ABinding (neu) anmelden bzw. abmelden; AIndex -1 = nicht angemeldet.</summary>
    class procedure Bind(const ABinding: IOTAKeyboardBinding; var AIndex: Integer); static;
    /// <summary>Entfernt die Tastaturbindung AIndex aus der IDE.</summary>
    class procedure Unbind(var AIndex: Integer); static;
    /// <summary>Geladene Erweiterungen mit eigener Vervollständigung (für die Seite „Tastenkonflikte“).</summary>
    class function ForeignCompletions: TArray<string>; static;
    /// <summary>Hinweis, wenn eine andere Erweiterung eine eigene Vervollständigung mitbringt.</summary>
    class procedure ReportForeignCompletion; static;
    /// <summary>Zu AShortCut ist in dieser Sitzung schon ein Konflikt gemeldet (#494, #520).</summary>
    class function Reported(AShortCut: Word): Boolean; static;
    /// <summary>Merkt die Taste AShortCut als gemeldet, damit ein Konflikt nur einmal erscheint.</summary>
    class procedure MarkReported(AShortCut: Word); static;
  end;

implementation

uses
  System.Actions,
  Winapi.Windows,
  Atlas.Plugin.Processes.LoadedModules,
  Vcl.ActnList,
  Vcl.Menus,
  Atlas.Plugin.Commands.KeyConflicts,
  Atlas.Plugin.Commands.KeyStroke,
  Atlas.Plugin.Localization.FoundationTexts,
  Atlas.IDE.Base.Commands.Hosting.Services;

{ TAtlasIdeKeyBinding.TBinding }

procedure TAtlasIdeKeyBinding.TBinding.Execute(const AContext: IOTAKeyContext; AKeyCode: TShortCut;
  var AResult: TKeyBindingResult);
begin
  AResult := krHandled;
  // Denselben Tastendruck nicht ein zweites Mal ausführen, wenn ihn das Kontextmenü über sein Kürzel schon nahm.
  if (FOwner <> nil) and Assigned(FOwner.FAction) and TAtlasKeyStroke.Claim(AKeyCode, Cardinal(GetMessageTime)) then
  begin
    if FOwner.FGuarded then
    begin
      // Keine Exception an die IDE (#493).
      TAtlasGuard.Run(FOwner.FFeature, FOwner.FAction);
    end
    else
    begin
      FOwner.FAction();
    end;
  end;
end;

function TAtlasIdeKeyBinding.TBinding.GetBindingType: TBindingType;
begin
  Result := btPartial;
end;

function TAtlasIdeKeyBinding.TBinding.GetDisplayName: string;
begin
  if FOwner <> nil then
  begin
    Result := FOwner.FDisplayName;
  end
  else
  begin
    Result := 'Atlas';
  end;
end;

function TAtlasIdeKeyBinding.TBinding.GetName: string;
begin
  if FOwner <> nil then
  begin
    Result := FOwner.FName;
  end
  else
  begin
    Result := 'Atlas.Key';
  end;
end;

procedure TAtlasIdeKeyBinding.TBinding.BindKeyboard(const BindingServices: IOTAKeyBindingServices);
begin
  if (FOwner <> nil) and (FOwner.FKey <> 0) then
  begin
    BindingServices.AddKeyBinding([FOwner.FKey], Execute, nil);
  end;
end;

{ TAtlasIdeKeyBinding }

constructor TAtlasIdeKeyBinding.Create(const AName, ADisplayName: string; AFeature: TAtlasFeature;
  const AAction: TProc);
begin
  inherited Create;
  FName := AName;
  FFeature := AFeature;
  FGuarded := True;
  FDisplayName := ADisplayName;
  FAction := AAction;
  FIndex := -1;
  FBinding := TBinding.Create;
  FBinding.FOwner := Self;
  FBindingRef := FBinding;
end;

constructor TAtlasIdeKeyBinding.CreateWrapped(const AName, ADisplayName: string; const AAction: TProc);
begin
  Create(AName, ADisplayName, Low(TAtlasFeature), AAction);
  FGuarded := False;
end;

destructor TAtlasIdeKeyBinding.Destroy;
begin
  // Erst abmelden, dann freigeben (#493).
  FBinding.FOwner := nil;
  TAtlasIdeKeys.Unbind(FIndex);
  FBindingRef := nil;
  inherited Destroy;
end;

procedure TAtlasIdeKeyBinding.Rebind(AKey: Word; APriority: Boolean; const AWhat: string);
var
  mKey: Word;
begin
  mKey := AKey;
  if not TAtlasIdeKeys.Decide(mKey, APriority, AWhat) then
  begin
    mKey := 0;
  end;
  if (mKey = FKey) and ((FIndex >= 0) = (mKey <> 0)) then
  begin
    Exit;
  end;
  FKey := mKey;
  if FKey = 0 then
  begin
    TAtlasIdeKeys.Unbind(FIndex);
  end
  else
  begin
    TAtlasIdeKeys.Bind(FBindingRef, FIndex);
  end;
end;

{ TAtlasIdePackageWatch.TNotifier }

procedure TAtlasIdePackageWatch.TNotifier.FileNotification(NotifyCode: TOTAFileNotification; const FileName: string;
  var Cancel: Boolean);
begin
  if (FOwner <> nil) and (NotifyCode in [ofnPackageInstalled, ofnPackageUninstalled]) then
  begin
    FOwner.PackagesChanged;
  end;
end;

procedure TAtlasIdePackageWatch.TNotifier.BeforeCompile(const Project: IOTAProject; var Cancel: Boolean);
begin
end;

procedure TAtlasIdePackageWatch.TNotifier.AfterCompile(Succeeded: Boolean);
begin
end;

{ TAtlasIdePackageWatch }

constructor TAtlasIdePackageWatch.Create(const AChanged: TProc);
var
  mServices: IOTAServices;
begin
  inherited Create;
  FChanged := AChanged;
  FIndex := -1;
  FTimer := TTimer.Create(nil);
  FTimer.Enabled := False;
  FTimer.Interval := cQuietMs;
  FTimer.OnTimer := TimerTick;
  FNotifier := TNotifier.Create;
  FNotifier.FOwner := Self;
  FNotifierRef := FNotifier;
  if Supports(BorlandIDEServices, IOTAServices, mServices) then
  begin
    FIndex := mServices.AddNotifier(FNotifierRef);
  end;
end;

destructor TAtlasIdePackageWatch.Destroy;
var
  mServices: IOTAServices;
begin
  // Zuerst Hörer und wartende Meldung lösen, dann bei der IDE abmelden.
  if FNotifier <> nil then
  begin
    FNotifier.FOwner := nil;
  end;
  FreeAndNil(FTimer);
  if (FIndex >= 0) and Supports(BorlandIDEServices, IOTAServices, mServices) then
  begin
    mServices.RemoveNotifier(FIndex);
  end;
  FNotifier := nil;
  FNotifierRef := nil;
  inherited Destroy;
end;

procedure TAtlasIdePackageWatch.PackagesChanged;
begin
  // Neu starten: Weitere Meldungen kurz hintereinander (mehrere Packages) ergeben eine Prüfung.
  FTimer.Enabled := False;
  FTimer.Enabled := True;
end;

procedure TAtlasIdePackageWatch.TimerTick(Sender: TObject);
begin
  FTimer.Enabled := False;
  if Assigned(FChanged) then
  begin
    // Keine Exception an die IDE (#493).
    TAtlasGuard.Run(TAtlasFeature.Settings, FChanged);
  end;
end;

{ TAtlasIdeKeys }

class procedure TAtlasIdeKeys.CollectOwners(AOwners: TDictionary<Word, string>);
var
  mServices: INTAServices;
  mIndex, mSecondary: Integer;
  mAction: TCustomAction;
  mCaption: string;

  procedure Note(AShortCut: Word);
  begin
    if (AShortCut <> 0) and not AOwners.ContainsKey(AShortCut) then
    begin
      AOwners.Add(AShortCut, mCaption);
    end;
  end;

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
    if SameText(mAction.Category, 'Atlas') then
    begin
      Continue;
    end;
    mCaption := StripHotkey(mAction.Caption);
    Note(mAction.ShortCut);
    for mSecondary := 0 to mAction.SecondaryShortCuts.Count - 1 do
    begin
      Note(mAction.SecondaryShortCuts.ShortCuts[mSecondary]);
    end;
  end;
end;

class function TAtlasIdeKeys.OwnerIn(AOwners: TDictionary<Word, string>; AShortCut: Word): string;
begin
  Result := '';
  if AShortCut = 0 then
  begin
    Exit;
  end;
  if not AOwners.TryGetValue(AShortCut, Result) then
  begin
    Result := TAtlasKeyConflicts.OwnerOf(AShortCut, TAtlasKeyConflicts.KnownIdeKeys);
  end;
end;

/// <summary>Liegt AShortCut als Haupt- oder Zweittaste auf AAction?</summary>
function HasShortCut(AAction: TCustomAction; AShortCut: Word): Boolean;
var
  mSecondary: Integer;
begin
  Result := AAction.ShortCut = AShortCut;
  for mSecondary := 0 to AAction.SecondaryShortCuts.Count - 1 do
  begin
    Result := Result or (AAction.SecondaryShortCuts.ShortCuts[mSecondary] = AShortCut);
  end;
end;

/// <summary>Name der IDE-Aktion (nicht von Atlas) mit AShortCut; '' ohne.</summary>
function ActionOwner(AShortCut: Word): string;
var
  mServices: INTAServices;
  mIndex: Integer;
  mAction: TCustomAction;
begin
  Result := '';
  if not Supports(BorlandIDEServices, INTAServices, mServices) or (mServices.ActionList = nil) then
  begin
    Exit;
  end;
  for mIndex := 0 to mServices.ActionList.ActionCount - 1 do
  begin
    if mServices.ActionList.Actions[mIndex] is TCustomAction then
    begin
      mAction := TCustomAction(mServices.ActionList.Actions[mIndex]);
      if not SameText(mAction.Category, 'Atlas') and HasShortCut(mAction, AShortCut) then
      begin
        Exit(StripHotkey(mAction.Caption));
      end;
    end;
  end;
end;

class function TAtlasIdeKeys.Owner(AShortCut: Word): string;
begin
  Result := '';
  if AShortCut = 0 then
  begin
    Exit;
  end;
  Result := ActionOwner(AShortCut);
  if Result = '' then
  begin
    Result := TAtlasKeyConflicts.OwnerOf(AShortCut, TAtlasKeyConflicts.KnownIdeKeys);
  end;
end;

class function TAtlasIdeKeys.Decide(AShortCut: Word; APriority: Boolean; const AWhat: string): Boolean;
var
  mHolder, mKey, mSeen: string;
begin
  mHolder := Owner(AShortCut);
  Result := TAtlasKeyConflicts.ShouldBind(AShortCut, mHolder, APriority);
  if Result or (mHolder = '') then
  begin
    Exit;
  end;
  mKey := ShortCutToText(AShortCut) + '|' + mHolder;
  for mSeen in FReported do
  begin
    if mSeen = mKey then
    begin
      Exit;
    end;
  end;
  FReported := FReported + [mKey];
  TAtlasCommandsServices.Message(TAtlasFoundationStrings.Fmt(TAtlasFoundationTextId.KeyConflict,
    [ShortCutToText(AShortCut), mHolder, AWhat]));
  MarkReported(AShortCut);
end;

class procedure TAtlasIdeKeys.Bind(const ABinding: IOTAKeyboardBinding; var AIndex: Integer);
var
  mKeyboard: IOTAKeyboardServices;
begin
  Unbind(AIndex);
  if Supports(BorlandIDEServices, IOTAKeyboardServices, mKeyboard) then
  begin
    AIndex := mKeyboard.AddKeyboardBinding(ABinding);
  end;
end;

class procedure TAtlasIdeKeys.Unbind(var AIndex: Integer);
var
  mKeyboard: IOTAKeyboardServices;
begin
  if (AIndex >= 0) and Supports(BorlandIDEServices, IOTAKeyboardServices, mKeyboard) then
  begin
    mKeyboard.RemoveKeyboardBinding(AIndex);
  end;
  AIndex := -1;
end;

class function TAtlasIdeKeys.ForeignCompletions: TArray<string>;
begin
  Result := TAtlasKeyConflicts.CompletionExtensions(TAtlasLoadedModules.Names);
end;

class procedure TAtlasIdeKeys.ReportForeignCompletion;
var
  mExtension, mSeen: string;
  mKnown: Boolean;
begin
  for mExtension in ForeignCompletions do
  begin
    mKnown := False;
    for mSeen in FForeignReported do
    begin
      if SameText(mSeen, mExtension) then
      begin
        mKnown := True;
      end;
    end;
    if mKnown then
    begin
      Continue;
    end;
    FForeignReported := FForeignReported + [mExtension];
    TAtlasCommandsServices.Message(TAtlasFoundationStrings.Fmt(TAtlasFoundationTextId.ForeignCompletion, [mExtension]));
  end;
end;

class function TAtlasIdeKeys.Reported(AShortCut: Word): Boolean;
var
  mKey: Word;
begin
  Result := False;
  for mKey in FReportedKeys do
  begin
    if mKey = AShortCut then
    begin
      Exit(True);
    end;
  end;
end;

class procedure TAtlasIdeKeys.MarkReported(AShortCut: Word);
begin
  if not Reported(AShortCut) then
  begin
    FReportedKeys := FReportedKeys + [AShortCut];
  end;
end;

end.
