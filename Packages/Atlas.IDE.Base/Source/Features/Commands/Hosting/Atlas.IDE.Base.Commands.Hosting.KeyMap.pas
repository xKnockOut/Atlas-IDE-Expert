/// <summary>Tastenkürzel-Übersicht mit Konflikterkennung in der IDE: sammelt alle Belegungen und zeigt sie im
/// Fenster.</summary>
/// <remarks>
/// Tastenkürzel-Übersicht mit Konflikterkennung (#520) in der IDE:
/// - Collect liefert alle Belegungen; gesammelt und ausgewertet werden sie in
///   TAtlasIdeKeyRows (KeyRows).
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
  Winapi.Windows,
  Winapi.ShellAPI,
  Vcl.Menus,
  Vcl.Forms,
  ToolsAPI,
  Atlas.Plugin.Commands.KeyScan,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Base.Commands.Hosting.Texts,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Settings.Values, // TAtlasPluginSettings in AssignKey (E2003)
  Atlas.IDE.Base.Commands.Hosting.IdeKeys,
  Atlas.IDE.Base.Commands.Hosting.Services,
  Atlas.Plugin.Commands.IdeCommandKeys,
  Atlas.IDE.Base.Commands.Hosting.KeyRows,
  Atlas.IDE.Base.Commands.Hosting.KeyAssignDialog;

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
    mItems := TAtlasIdeKeyRows.Collect(mKeyless);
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
  Result := TAtlasIdeKeyRows.Collect(nil);
end;

class function TAtlasIdeKeyMap.AtlasEntries: TArray<TAtlasKeyEntry>;
begin
  Result := TAtlasIdeKeyRows.AtlasEntries;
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
      TAtlasSettings.Current.EditorKeysPriority, OwnerLookup(mOwners), TAtlasIdeKeyRows.KeyText()) do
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
