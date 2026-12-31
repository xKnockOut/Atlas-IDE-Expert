/// <summary>Einrichtung mit Prüfliste in der IDE: Eingaben sammeln, prüfen, Fenster und Zeile im Statusfeld.</summary>
/// <remarks>
/// Einrichtung mit Prüfliste (#625) in der IDE:
/// - Sammelt im Hauptthread, was die Prüfungen brauchen (TAtlasSetupInput):
///   Pfad und Phase des Servers, Version der IDE aus ihrem Registry-Schlüssel,
///   Plattform des aktiven Projekts, Projekte der Gruppe, Error Insight und
///   Atlas-Probleme, Belegung der Atlas-Tasten aus der Tastenkürzel-Übersicht
///   (#520: alle Atlas-Tasten gegen Aktionen, Editor-Belegungen und andere
///   Erweiterungen). Index je Projekt und
///   Bibliotheks-Cache kommen aus der letzten Antwort von atlas.server.status,
///   die das Statusfeld ohnehin alle 5 s im Hintergrund holt; die Prüfliste
///   fragt den Server nie selbst und startet ihn nur auf Knopfdruck. Prozent
///   je Projekt kommt live aus den $/progress-Meldungen (#2142).
/// - Fenster „Atlas-Einrichtung“ (nicht modal) aus Menü Atlas › „Einrichtung
///   prüfen…“, Befehlspalette und Klick auf die Zeile im Statusfeld; es prüft
///   alle 2 s neu, solange es offen ist. Die Knöpfe gehen über den Controller
///   (Server-Pfad wählen und speichern, Server (neu) starten, Index neu
///   aufbauen, Error Insight schalten, Tastenkonflikte öffnen).
/// - Beim IDE-Start (ui.setupChecklist): erster Start immer, sonst nur, solange
///   ein Punkt fest gelb oder rot ist; Punkte im Gange (Server startet, Index
///   wird aufgebaut) wartet der Start höchstens 2 Minuten ab.
/// - Zeile atlas.setup im Atlas-Statusfeld (#591): „Einrichtung: 5 von 6
///   erledigt“, gelb solange unvollständig, Klick öffnet die Prüfliste. Die
///   Zustandskachel (#754) liest dieselbe Zeile oder Progress/ShowWindow.
/// - Zeile atlas.indexGaps im Atlas-Statusfeld (#2993): „Index: 3 Units fehlen“, nur solange Units fehlen, die
///   Projekt-Units einbinden; neutral (kein Fehler des Plugins), Klick öffnet die Prüfliste mit der Liste samt Gründen.
/// - Zeile atlas.resolution im Atlas-Statusfeld (#3958): „Auflösung: 96 % der Verwendungen eindeutig“, nur solange
///   nicht alles eindeutig ist; grün, weil ein Rest normal ist (Variant, with), Klick öffnet den Bericht je Unit.
/// - „Bericht kopieren“ (#108): Ergebnis als Text ohne Pfade und Namen.</remarks>
unit Atlas.IDE.Base.Setup.Hosting.Checklist;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.ExtCtrls,
  Atlas.Plugin.Status.Contract,
  Atlas.Plugin.Status.Registry,
  Atlas.Plugin.Status.Lines,
  Atlas.Plugin.Setup.Checklist,
  Atlas.IDE.Base.Setup.Hosting.Window,
  Atlas.Plugin.Commands.Contract,
  Atlas.Plugin.Setup.Contract;

type
  TAtlasSetupIndexingFunc = reference to function(out APercent: Integer): Boolean;
  /// <summary>Befehl des Servers im Hintergrund; ADone bekommt die Antwort ('' bei Fehler oder Zeitlimit) aus einem
  /// beliebigen Thread. False = nicht gestartet (kein Server).</summary>
  TAtlasSetupRunCommand = reference to function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
    const ADone: TProc<string>): Boolean;

  /// <summary>Verbindung zum Code Insight-Manager und zum Statusfeld für Atlas.IDE.Base.Setup.Hosting.Environment;
  /// gesetzt von der Komposition.</summary>
  TAtlasSetupHooks = record
    ServerInfo: TFunc<TAtlasServerInfo>;
    Indexing: TAtlasSetupIndexingFunc;
    /// <summary>Fortschritt eines Projekts über sein $/progress-Token (#2142); nil = nur aus dem Status.</summary>
    IndexingOf: TAtlasSetupTokenIndexingFunc;
    /// <summary>Letzte Antwort von atlas.server.status ('' ohne).</summary>
    StatusJson: TFunc<string>;
    /// <summary>Server starten (False) bzw. neu starten (True); True, wenn er läuft.</summary>
    StartServer: TFunc<Boolean, Boolean>;
    /// <summary>Befehl an den Server im Hintergrund abschicken (#874); False ohne Server.</summary>
    ServerCommand: TFunc<string, Boolean>;
    /// <summary>Befehl an den Server im Hintergrund mit Antwort, für „Ganze Liste“ der Index-Lücken (#2993); nil =
    /// ohne Server.</summary>
    RunServerCommand: TAtlasSetupRunCommand;
    /// <summary>Pfad der AtlasServer.exe nach den Einstellungen ('' ohne Haken: statt Import des
    /// Code Insight-Managers).</summary>
    ServerPath: TFunc<string>;
    /// <summary>Pfad des mitgelieferten Servers, der ohne eingestellten Pfad gilt und den das Update ersetzt
    /// (#3164).</summary>
    DefaultServerPath: TFunc<string>;
    /// <summary>Belegung der Atlas-Tasten aus der Tastenkürzel-Übersicht (#520); nil = keine.</summary>
    Keys: TFunc<TArray<TAtlasSetupKey>>;
    /// <summary>Ist Error Insight der IDE an?</summary>
    ErrorInsight: TFunc<Boolean>;
    /// <summary>Wurde Error Insight seit dem Start umgeschaltet (wirkt erst nach Neustart)?</summary>
    ErrorInsightChanged: TFunc<Boolean>;
    /// <summary>Error Insight schalten; True bei Erfolg.</summary>
    SetErrorInsight: TFunc<Boolean, Boolean>;
  end;

  TAtlasIdeSetupChecklist = class
  public const
    /// <summary>Neu prüfen, solange das Fenster offen ist oder der Start entscheidet.</summary>
    cTickMs = 2000;
    /// <summary>Sonst nur für die Zeile im Statusfeld.</summary>
    cIdleTicks = 5;
    /// <summary>Belegung der Tasten höchstens so oft neu lesen (Aktionsliste der IDE).</summary>
    cKeysMaxAgeMs = 30000;
  private class var
    FInstance: TAtlasIdeSetupChecklist;
  private
    FRegistry: IAtlasStatusRegistry;
    FEnvironment: IAtlasSetupEnvironment;
    /// <summary>Tasten beim nächsten Snapshot neu lesen („Erneut prüfen“).</summary>
    FForgetKeys: TProc;
    FController: TAtlasSetupController;
    FWindow: TAtlasSetupWindow;
    FLine: TAtlasStatusLine;
    FLineRef: IAtlasStatusItem;
    /// <summary>Plakette der Index-Lücken (#2993); steht nur da, solange welche fehlen.</summary>
    FGapsLine: TAtlasOptionalStatusLine;
    /// <summary>Zeile der Auflösungsgüte (#3958); steht nur da, solange nicht alles eindeutig ist.</summary>
    FResolutionLine: TAtlasOptionalStatusLine;
    FTimer: TTimer;
    FStarting: Boolean;
    FStartedAt: UInt64;
    FIdle: Integer;
    FLineAdded: Boolean;
    FShownVersion: Integer;
    /// <summary>Takt: prüft bei offenem Fenster oder kurz nach dem Start öfter, sonst nur gelegentlich.</summary>
    procedure TimerTick(Sender: TObject);
    /// <summary>Prüft neu und frischt Zeile und Fenster auf.</summary>
    procedure Refresh;
    /// <summary>Frischt die Zeile im Statusfeld auf.</summary>
    procedure UpdateLine;
    /// <summary>Legt die Zeilen an, die nur bei Bedarf dastehen: Index-Lücken und Auflösungsgüte.</summary>
    procedure CreateOptionalLines;
    /// <summary>Frischt die Zeile der Index-Lücken auf.</summary>
    procedure UpdateGapsLine;
    /// <summary>Frischt die Zeile der Auflösungsgüte auf.</summary>
    procedure UpdateResolutionLine;
    /// <summary>Zeigt die Ergebnisse im Fenster; ohne AForce nur bei neuem Stand.</summary>
    procedure UpdateWindow(AForce: Boolean);
    /// <summary>Führt die Behebung zu AResult aus und prüft danach neu.</summary>
    procedure Fix(const AResult: TAtlasSetupResult);
    /// <summary>Kopiert den Bericht in die Zwischenablage.</summary>
    procedure CopyReport;
    /// <summary>Speichert, ob das Fenster beim Start erscheint.</summary>
    class procedure SaveShowAtStart(AValue: Boolean); static;
    /// <summary>Merkt, dass die Prüfliste gesehen wurde.</summary>
    class procedure MarkSeen; static;
    /// <summary>Entscheidet nach dem Start, ob das Fenster erscheint.</summary>
    procedure DecideAtStart;
    /// <summary>True, wenn das Fenster zu sehen ist.</summary>
    function WindowVisible: Boolean;
    /// <summary>Taste zum Ausprobieren der Vervollständigung als Text.</summary>
    class function TryKey: string; static;
  public
    /// <summary>AEnvironment: Knöpfe in der IDE, ASnapshot: Zustand für die Prüfungen (beide aus
    /// Atlas.IDE.Base.Setup.Hosting.Environment, von der Kompositionswurzel); AForgetKeys lässt es die Tasten neu
    /// lesen.</summary>
    constructor Create(const ARegistry: IAtlasStatusRegistry; const AEnvironment: IAtlasSetupEnvironment;
      const ASnapshot: TAtlasSetupSnapshot; const AForgetKeys: TProc);
    destructor Destroy; override;
    /// <summary>Package geladen: ab jetzt entscheidet der Start, ob die Prüfliste von selbst aufgeht.</summary>
    procedure Start;
    /// <summary>Prüfliste zeigen und sofort neu prüfen (Menü, Palette, Statusfeld, Zustandskachel #754).</summary>
    procedure ShowWindow;
    /// <summary>„Einrichtung prüfen…“ in der Befehlspalette.</summary>
    class procedure RegisterCommands(const ARegistry: IAtlasCommandRegistry); static;
    /// <summary>Für die Zustandskachel (#754): grüne Punkte und alle; False vor der ersten Prüfung.</summary>
    function Progress(out ADone, ATotal: Integer): Boolean;
    /// <summary>Ergebnisse der letzten Prüfung.</summary>
    function Results: TArray<TAtlasSetupResult>;
    /// <summary>Text von „Bericht kopieren“.</summary>
    function Report: string;
    /// <summary>Die laufende Prüfliste oder nil (abgesicherter Start minimal, entladen).</summary>
    class function Instance: TAtlasIdeSetupChecklist; static;
  end;

implementation

uses
  Vcl.Forms,
  Vcl.Menus,
  Vcl.Clipbrd,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Product.Version,
  Atlas.Plugin.Commands.KeyConflicts,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Updates.Check,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Base.Setup.Hosting.Texts,
  Atlas.ToolsApi.Theme.Style,
  Atlas.Plugin.Settings.Access;

{ TAtlasIdeSetupChecklist }

constructor TAtlasIdeSetupChecklist.Create(const ARegistry: IAtlasStatusRegistry;
  const AEnvironment: IAtlasSetupEnvironment; const ASnapshot: TAtlasSetupSnapshot; const AForgetKeys: TProc);
begin
  inherited Create;
  FInstance := Self;
  FRegistry := ARegistry;
  FShownVersion := -1;
  FEnvironment := AEnvironment;
  FForgetKeys := AForgetKeys;
  FController := TAtlasSetupController.Create(FEnvironment, ASnapshot);
  FLine := TAtlasStatusLine.Create(FRegistry, TAtlasSetupChecklist.cStatusId, TAtlasSetupChecklist.cStatusOrder,
    procedure
    begin
      if FInstance <> nil then
      begin
        FInstance.ShowWindow;
      end;
    end);
  FLineRef := FLine;
  CreateOptionalLines;
  FTimer := TTimer.Create(nil);
  FTimer.Interval := cTickMs;
  FTimer.OnTimer := TimerTick;
  // Erste Prüfung im ersten Takt, nicht beim Laden des Packages; erst dann erscheint die Zeile.
  FTimer.Enabled := True;
end;

destructor TAtlasIdeSetupChecklist.Destroy;
begin
  if FInstance = Self then
  begin
    FInstance := nil;
  end;
  FreeAndNil(FTimer);
  FreeAndNil(FWindow);
  FreeAndNil(FResolutionLine);
  FreeAndNil(FGapsLine);
  if FLine <> nil then
  begin
    FLine.Detach;
  end;
  if FLineAdded and (FRegistry <> nil) then
  begin
    FRegistry.Remove(TAtlasSetupChecklist.cStatusId);
  end;
  FLineRef := nil;
  FLine := nil;
  FreeAndNil(FController);
  FEnvironment := nil;
  FForgetKeys := nil;
  inherited;
end;

procedure TAtlasIdeSetupChecklist.TimerTick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Settings,
    procedure
    begin
      // Fenster offen oder Start offen: alle 2 s; sonst nur gelegentlich für die Statuszeile.
      Inc(FIdle);
      if FLineAdded and not WindowVisible and not FStarting and (FIdle < cIdleTicks) then
      begin
        Exit;
      end;
      FIdle := 0;
      Refresh;
      if FStarting then
      begin
        DecideAtStart;
      end;
    end);
end;

procedure TAtlasIdeSetupChecklist.Refresh;
begin
  FController.Refresh;
  UpdateLine;
  if not FLineAdded and (FRegistry <> nil) then
  begin
    FLineAdded := True;
    FRegistry.Add(FLineRef);
  end;
  UpdateWindow(False);
end;

/// <summary>Zahl der fehlenden Units aus der Prüfung der Index-Lücken (#2993); 0 ohne Lücken oder ohne Angabe.
/// </summary>
function GapCountOf(const AResults: TArray<TAtlasSetupResult>): Integer;
var
  mItem: TAtlasSetupResult;
begin
  Result := 0;
  for mItem in AResults do
  begin
    if (mItem.Finding = TAtlasSetupFinding.IndexGapsSome) and (Length(mItem.Args) > 0) then
    begin
      Result := StrToIntDef(mItem.Args[0], 0);
    end;
  end;
end;

procedure TAtlasIdeSetupChecklist.CreateOptionalLines;
begin
  FGapsLine := TAtlasOptionalStatusLine.Create(FRegistry, TAtlasSetupChecklist.cGapsStatusId,
    TAtlasSetupChecklist.cGapsStatusOrder,
    procedure
    begin
      if FInstance <> nil then
      begin
        FInstance.ShowWindow;
      end;
    end);
  FResolutionLine := TAtlasOptionalStatusLine.Create(FRegistry, TAtlasSetupChecklist.cResolutionStatusId,
    TAtlasSetupChecklist.cResolutionStatusOrder,
    procedure
    begin
      if FInstance <> nil then
      begin
        FInstance.FController.ShowResolution;
      end;
    end);
end;

procedure TAtlasIdeSetupChecklist.UpdateGapsLine;
var
  mCount: Integer;
  mText: string;
begin
  mCount := GapCountOf(FController.Results);
  if mCount <= 0 then
  begin
    FGapsLine.Hide;
    Exit;
  end;
  if mCount = 1 then
  begin
    mText := TAtlasSetupStrings.Text(TAtlasSetupTextId.SetupGapsStatusLineOne);
  end
  else
  begin
    mText := TAtlasSetupStrings.Fmt(TAtlasSetupTextId.SetupGapsStatusLine, [mCount]);
  end;
  // Neutral: Eine fehlende Fremd-Unit ist kein Fehler des Plugins und färbt das Statusfeld nicht.
  FGapsLine.Show(mText, TAtlasStatusState.Neutral,
    TAtlasSetupStrings.Fmt(TAtlasSetupTextId.SetupGapsStatusSummary, [mCount]));
end;

procedure TAtlasIdeSetupChecklist.UpdateResolutionLine;
begin
  if not FController.Resolution.HasOpen then
  begin
    FResolutionLine.Hide;
    Exit;
  end;
  // Grün: Ein Rest bleibt fast immer (Variant, with). Neutral stünde die Zeile ständig im Tooltip des Statusfelds.
  FResolutionLine.Show(TAtlasSetupStrings.Fmt(TAtlasSetupTextId.SetupResolutionStatusLine,
    [FController.Resolution.Percent]), TAtlasStatusState.Green, '');
end;

procedure TAtlasIdeSetupChecklist.UpdateLine;
var
  mDone, mTotal: Integer;
begin
  UpdateGapsLine;
  UpdateResolutionLine;
  if FLine = nil then
  begin
    Exit;
  end;
  FController.Progress(mDone, mTotal);
  if FController.Complete then
  begin
    FLine.Update(TAtlasSetupStrings.Fmt(TAtlasSetupTextId.SetupStatusComplete, [mDone, mTotal]),
      TAtlasStatusState.Green);
  end
  else
  begin
    // Gelb, solange unvollständig (#754); die roten Punkte meldet schon die Zeile des Servers.
    FLine.Update(TAtlasSetupStrings.Fmt(TAtlasSetupTextId.SetupStatusLine, [mDone, mTotal]), TAtlasStatusState.Yellow,
      TAtlasSetupStrings.Fmt(TAtlasSetupTextId.SetupStatusSummary, [mDone, mTotal]));
  end;
end;

procedure TAtlasIdeSetupChecklist.UpdateWindow(AForce: Boolean);
begin
  if FWindow = nil then
  begin
    Exit;
  end;
  if not AForce and (FController.Version = FShownVersion) then
  begin
    Exit;
  end;
  FShownVersion := FController.Version;
  FWindow.SetResults(FController.Results);
end;

procedure TAtlasIdeSetupChecklist.Fix(const AResult: TAtlasSetupResult);
var
  mFix_: TAtlasSetupFix;
  mCheck_: TAtlasSetupCheck;
begin
  // Anonyme Methoden dürfen const-Parameter nicht einfangen.
  mFix_ := AResult.Fix;
  mCheck_ := AResult.Check;
  TAtlasGuard.Run(TAtlasFeature.Settings,
    procedure
    begin
      TAtlasGuard.Log(Format('Einrichtung: Knopf %d für Prüfung %d (#625)', [Ord(mFix_), Ord(mCheck_)]));
      FController.Apply(mFix_);
      UpdateLine;
      UpdateWindow(True);
    end);
end;

procedure TAtlasIdeSetupChecklist.CopyReport;
begin
  Clipboard.AsText := Report;
  if FWindow <> nil then
  begin
    FWindow.ShowNote(TAtlasSetupStrings.Text(TAtlasSetupTextId.SetupCopied));
  end;
end;

class procedure TAtlasIdeSetupChecklist.SaveShowAtStart(AValue: Boolean);
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasSettings.Stored;
  if mSettings.SetupChecklist = AValue then
  begin
    Exit;
  end;
  mSettings.SetupChecklist := AValue;
  TAtlasSettings.Update(mSettings);
end;

class procedure TAtlasIdeSetupChecklist.MarkSeen;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasSettings.Stored;
  if mSettings.SetupChecklistSeen then
  begin
    Exit;
  end;
  mSettings.SetupChecklistSeen := True;
  TAtlasSettings.Update(mSettings);
end;

procedure TAtlasIdeSetupChecklist.DecideAtStart;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasSettings.Current;
  case TAtlasSetupChecklist.StartAction(mSettings.SetupChecklist, not mSettings.SetupChecklistSeen,
    FController.Results, Int64(TThread.GetTickCount64 - FStartedAt), TAtlasSetupChecklist.cStartWaitMs) of
    TAtlasSetupStartAction.Open:
      begin
        FStarting := False;
        TAtlasGuard.Log('Einrichtung: Prüfliste beim Start geöffnet (#625)');
        ShowWindow;
      end;
    TAtlasSetupStartAction.Skip:
      FStarting := False;
  end;
end;

/// <summary>Ereignisse des Fensters an die laufende Checkliste; nach dem Abbau erreichen sie nichts mehr.</summary>
procedure WireWindow(AWindow: TAtlasSetupWindow);
begin
  AWindow.OnFix :=
    procedure(AResult: TAtlasSetupResult)
    begin
      if TAtlasIdeSetupChecklist.FInstance <> nil then
      begin
        TAtlasIdeSetupChecklist.FInstance.Fix(AResult);
      end;
    end;
  AWindow.OnCopy :=
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.Settings,
        procedure
        begin
          if TAtlasIdeSetupChecklist.FInstance <> nil then
          begin
            TAtlasIdeSetupChecklist.FInstance.CopyReport;
          end;
        end);
    end;
  AWindow.OnRecheck :=
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.Settings,
        procedure
        begin
          if TAtlasIdeSetupChecklist.FInstance = nil then
          begin
            Exit;
          end;
          if Assigned(TAtlasIdeSetupChecklist.FInstance.FForgetKeys) then
          begin
            TAtlasIdeSetupChecklist.FInstance.FForgetKeys();
          end;
          TAtlasIdeSetupChecklist.FInstance.Refresh;
        end);
    end;
  AWindow.OnShowAtStart :=
    procedure(AValue: Boolean)
    begin
      if TAtlasIdeSetupChecklist.FInstance <> nil then
      begin
        TAtlasIdeSetupChecklist.FInstance.SaveShowAtStart(AValue);
      end;
    end;
end;

function TAtlasIdeSetupChecklist.WindowVisible: Boolean;
begin
  Result := (FWindow <> nil) and FWindow.Visible;
end;

class function TAtlasIdeSetupChecklist.TryKey: string;
var
  mSettings: TAtlasPluginSettings;
begin
  // Eigene Taste der Vervollständigung (#494), sonst die der IDE.
  mSettings := TAtlasSettings.Current;
  if mSettings.CompletionKey <> 0 then
  begin
    Result := ShortCutToText(TShortCut(mSettings.CompletionKey));
  end
  else
  begin
    Result := ShortCutToText(TShortCut(TAtlasKeyConflicts.cIdeCompletionKey));
  end;
end;

procedure TAtlasIdeSetupChecklist.Start;
begin
  FStarting := True;
  FStartedAt := TThread.GetTickCount64;
end;

procedure TAtlasIdeSetupChecklist.ShowWindow;
begin
  if FWindow = nil then
  begin
    FWindow := TAtlasSetupWindow.CreateSetup(nil, TAtlasIdeStyle.Colors);
    if Application.MainForm <> nil then
    begin
      FWindow.PopupMode := pmExplicit;
      FWindow.PopupParent := Application.MainForm;
    end;
    WireWindow(FWindow);
  end;
  FWindow.SetColors(TAtlasIdeStyle.Colors);
  FWindow.SetTryKey(TryKey);
  FWindow.SetShowAtStart(TAtlasSettings.Current.SetupChecklist);
  Refresh;
  UpdateWindow(True);
  FWindow.Show;
  FWindow.BringToFront;
  MarkSeen;
end;

class procedure TAtlasIdeSetupChecklist.RegisterCommands(const ARegistry: IAtlasCommandRegistry);
begin
  ARegistry.RegisterCommand(TAtlasSetupChecklist.cCommandId, TAtlasStrings.Text(TAtlasTextId.SetupMenu), '',
    procedure
    begin
      if FInstance <> nil then
      begin
        FInstance.ShowWindow;
      end;
    end);
end;

function TAtlasIdeSetupChecklist.Progress(out ADone, ATotal: Integer): Boolean;
begin
  FController.Progress(ADone, ATotal);
  Result := ATotal > 0;
end;

function TAtlasIdeSetupChecklist.Results: TArray<TAtlasSetupResult>;
begin
  Result := FController.Results;
end;

function TAtlasIdeSetupChecklist.Report: string;
var
  mInput: TAtlasSetupReportInput;
  mResults_: TArray<TAtlasSetupResult>;
begin
  mResults_ := FController.Results;
  mInput := Default(TAtlasSetupReportInput);
  mInput.Title := TAtlasSetupStrings.Text(TAtlasSetupTextId.SetupTitle);
  mInput.Summary := TAtlasSetupTexts.ProgressText(mResults_);
  mInput.AtlasVersion := TAtlasPluginVersion.cVersion;
  mInput.IdeVersion := TAtlasUpdates.IdeVersion;
  {$IFDEF WIN64}
  mInput.Platform := 'Win64';
  {$ELSE}
  mInput.Platform := 'Win32';
  {$ENDIF}
  mInput.Created := Now;
  mInput.Identity := [GetEnvironmentVariable('USERNAME'), GetEnvironmentVariable('COMPUTERNAME'),
    GetEnvironmentVariable('USERDOMAIN')];
  mInput.Lines := TAtlasSetupTexts.ReportLines(mResults_);
  Result := TAtlasSetupChecklist.Report(mInput);
end;

class function TAtlasIdeSetupChecklist.Instance: TAtlasIdeSetupChecklist;
begin
  Result := FInstance;
end;

end.
