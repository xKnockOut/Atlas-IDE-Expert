/// <summary>Dienste von Base für die Module: Serversitzung, Anfragen, Meldungen, Statusfeld und
/// Compile-Ereignisse.</summary>
/// <remarks>
/// Dienste von Base für die Module (#1455): Serversitzung (laufend
/// bzw. bei Bedarf gestartet), Befehle im Hintergrund an den Server,
/// Meldungsansicht „Atlas“, Warnungen, Bericht und Diagnoselog, Felder im
/// Atlas-Statusfeld und Compile-Ereignisse; für Bereiche wie die
/// Willkommensseite außerdem Zustand des Servers, Befehle der Palette,
/// Tastenübersicht, Ausblenden über das Kontextmenü (#628), eigene Snippets
/// und Knöpfe für Neustart, Optionen, Logordner und Update. Builds auf Auftrag stellt das
/// Modul Build-Pipeline über IAtlasBuildJobs (Atlas.IDE.Base.Foundation.BuildPipeline) bereit.
/// Teilnehmer, die ein Modul an den Compile-Ereignissen anmeldet, und Felder im
/// Statusfeld nimmt es beim Stoppen selbst zurück (Remove, leerer Text). Die Kompositionswurzel setzt die Quellen beim
/// Start
/// (Install) und nimmt sie beim Entladen zurück (Uninstall); danach liefern
/// sie nil bzw. tun nichts. Ein Modul fragt die Sitzung bei jedem Aufruf
/// neu, statt sie zu speichern: Der Server kann neu starten.
/// Antworten des Servers erreichen das Modul nur, solange sein Scope offen
/// ist (Regel 3, TAtlasModuleAnswer), und immer im Hauptthread.
/// Ohne Open Tools API: Meldungsansicht, Registrierungsschlüssel, offene Projektgruppe und Beobachten geöffneter
/// Dateien setzt die Kompositionswurzel ab der Unit-Initialisierung über
/// TAtlasHostIdeAccess.Use.</remarks>
unit Atlas.IDE.Base.Core.Host;

interface

uses
  System.SysUtils,
  System.Types,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Build.Events,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Status.Contract,
  Atlas.Plugin.Status.Lines,
  Atlas.Plugin.Commands.Palette,
  Atlas.Plugin.Completion.SnippetFormat,
  Atlas.Plugin.Completion.Snippets,
  Atlas.Plugin.Files.Contract;

type
  /// <summary>Befehl mit Argumenten (JSON-Array) im Hintergrund an den laufenden Server; ADone bekommt das
  /// Ergebnis als JSON ('' bei Fehler oder Zeitlimit) in einem beliebigen Thread. False = nicht gestartet (kein
  /// Server oder schon ein Befehl unterwegs).</summary>
  TAtlasHostCommandRunner = reference to function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
    const ADone: TProc<string>): Boolean;

  /// <summary>Anfrage (LSP-Methode mit Parametern als JSON-Objekt) im Hintergrund an den laufenden Server, abbrechbar
  /// über ACancelled; ADone bekommt die Antwort als JSON ('' bei Fehler, Abbruch oder Zeitlimit) in einem beliebigen
  /// Thread. False = nicht gestartet (kein Server).</summary>
  TAtlasHostRequestRunner = reference to function(const AMethod, AParamsJson: string; ATimeoutMs: Cardinal;
    const ACancelled: TFunc<Boolean>; const ADone: TProc<string>): Boolean;

  /// <summary>Zusatzfeld im Atlas-Statusfeld setzen (TAtlasStatusExtra); leerer Text entfernt es.</summary>
  TAtlasHostStatusExtra = reference to procedure(const AExtra: TAtlasStatusExtra);

  /// <summary>Indiziert der Server gerade? APercent -1 = unbekannt.</summary>
  TAtlasHostIndexing = reference to function(out APercent: Integer): Boolean;

  /// <summary>Einstellung AKey über das Kontextmenü an APoint ausblenden (#628, mit „Rückgängig“); False, wenn
  /// Ausblenden aus ist oder der Schlüssel nicht abschaltbar.</summary>
  TAtlasHostHideSetting = reference to function(const AKey: string; APoint: TPoint): Boolean;

  /// <summary>Quellen der Dienste; jedes Feld darf fehlen.</summary>
  TAtlasHostServices = record
    /// <summary>Laufende Sitzung, startet keinen Server.</summary>
    Session: TFunc<TLspSession>;
    /// <summary>Sitzung, Server bei Bedarf gestartet (Hauptthread).</summary>
    ActiveSession: TFunc<TLspSession>;
    Log: TProc<string>;
    /// <summary>Warnung an Benutzer (Meldungsansicht und Bericht des Managers).</summary>
    Warning: TProc<string>;
    /// <summary>Zeile im Bericht des Managers (Diagnose), ohne Meldungsansicht.</summary>
    Report: TProc<string>;
    RunCommand: TAtlasHostCommandRunner;
    /// <summary>Wie RunCommand, aber nebenläufig zu anderen Befehlen (für Fenster, die regelmäßig nachfragen);
    /// False nur ohne laufenden Server.</summary>
    RunServerCommand: TAtlasHostCommandRunner;
    RunRequest: TAtlasHostRequestRunner;
    StatusExtra: TAtlasHostStatusExtra;
    CompileEvents: TFunc<TAtlasCompileEvents>;
    /// <summary>Zustand des Servers (Version, Pfad, Sitzung) wie im Statusfeld.</summary>
    ServerInfo: TFunc<TAtlasServerInfo>;
    ServerIndexing: TAtlasHostIndexing;
    /// <summary>Units im Index; -1 = unbekannt.</summary>
    IndexedUnits: TFunc<Integer>;
    /// <summary>Atlas-Befehle der Palette (auch die der Module) mit Taste.</summary>
    PaletteCommands: TFunc<TArray<TAtlasCommand>>;
    ExecuteCommand: TProc<string>;
    ShowPalette: TProc;
    /// <summary>Übersicht aller Tastenkürzel (#520).</summary>
    ShowKeyMap: TProc;
    HideSetting: TAtlasHostHideSetting;
    /// <summary>Eigene Snippets für neue Dateien (#759).</summary>
    FileSnippets: TFunc<TAtlasSnippetList>;
    RestartServer: TProc;
    OpenOptions: TProc;
    OpenLogFolder: TProc;
    OpenUpdate: TProc;
    /// <summary>Meldungsansicht der IDE nach vorn holen.</summary>
    ShowMessages: TProc;
    /// <summary>Zeilen des Statusfelds (#591) laufen; die Willkommensseite (#754) beobachtet sie.</summary>
    StatusLinesReady: TFunc<Boolean>;
    /// <summary>Datei und Schreibmarke des oberen Editors (Adapter der Kompositionswurzel, #1967).</summary>
    ActiveEditor: TFunc<IAtlasActiveEditor>;
    /// <summary>Puffer offener Dateien lesen und speichern (Adapter der Kompositionswurzel).</summary>
    EditorFiles: TFunc<IAtlasEditorFiles>;
  end;

  /// <summary>Anfrage an den Server für TAtlasIdeHost.RunRequestAsync: Methode, Parameter als JSON, Zeitgrenze und
  /// Abbruch.</summary>
  TAtlasServerRequest = record
    Method: string;
    ParamsJson: string;
    TimeoutMs: Cardinal;
    Cancelled: TFunc<Boolean>;
    /// <summary>Anfrage AMethod mit den Parametern AParamsJson, Zeitlimit ATimeoutMs und Abbruch über
    /// ACancelled.</summary>
    class function Create(const AMethod, AParamsJson: string; ATimeoutMs: Cardinal;
      const ACancelled: TFunc<Boolean>): TAtlasServerRequest; static;
  end;

  /// <summary>Öffnen und Schließen von Projektdateien in der IDE beobachten: AOpened bzw. AClosing bekommen den
  /// Dateinamen (jede Datei, die die IDE meldet; filtern muss der Aufrufer) und laufen unter der Absturzsicherung von
  /// AFeature. Liefert die Prozedur, die die Beobachtung beendet.</summary>
  TAtlasHostFileWatch = reference to function(AFeature: TAtlasFeature; const AOpened, AClosing: TProc<string>): TProc;

  /// <summary>Zugang zur IDE, den die Kompositionswurzel ab der Unit-Initialisierung setzt; jedes Feld darf fehlen.
  /// </summary>
  TAtlasHostIde = record
    /// <summary>Zeile in der Meldungsansicht der IDE, Gruppe „Atlas“.</summary>
    Message: TProc<string>;
    /// <summary>Registrierungsschlüssel der IDE (etwa Software\Embarcadero\BDS\37.0).</summary>
    RegistryKey: TFunc<string>;
    /// <summary>Offene Projektgruppe: erst die Gruppendatei, dann die Dateien ihrer Projekte; leer ohne Gruppe.
    /// </summary>
    ProjectGroup: TFunc<TArray<string>>;
    /// <summary>Dateien beobachten, die die IDE öffnet und schließt.</summary>
    WatchFiles: TAtlasHostFileWatch;
  end;

  /// <summary>Hält den Zugang zur IDE für TAtlasIdeHost.</summary>
  TAtlasHostIdeAccess = class
  private class var
    FIde: TAtlasHostIde;
  public
    /// <summary>Zugang zur IDE setzen; Default(TAtlasHostIde) nimmt ihn zurück.</summary>
    class procedure Use(const AIde: TAtlasHostIde); static;
    /// <summary>Der gesetzte Zugang; ohne Use leer.</summary>
    class function Current: TAtlasHostIde; static;
    /// <summary>Offene Projektgruppe: erst die Gruppendatei, dann ihre Projekte; leer ohne Gruppe oder ohne IDE.
    /// </summary>
    class function ProjectGroup: TArray<string>; static;
    /// <summary>Öffnen und Schließen von Dateien in der IDE beobachten (TAtlasHostFileWatch) unter der Sicherung von
    /// AFeature; nil ohne Zugang zur IDE, sonst die Prozedur, die die Beobachtung beendet.</summary>
    class function WatchFiles(AFeature: TAtlasFeature; const AOpened, AClosing: TProc<string>): TProc; static;
  end;

  TAtlasIdeHost = class
  private class var
    FServices: TAtlasHostServices;
  public
    /// <summary>Setzt die Dienste, die die Kompositionswurzel bereitstellt.</summary>
    class procedure Install(const AServices: TAtlasHostServices); static;
    /// <summary>Vergisst die Dienste; danach antworten alle Aufrufe leer.</summary>
    class procedure Uninstall; static;
    /// <summary>Laufende Serversitzung; nil ohne Server oder nach Uninstall.</summary>
    class function RunningSession: TLspSession; static;
    /// <summary>Sitzung, Server bei Bedarf gestartet; nil, wenn er nicht startet. Nur im Hauptthread.</summary>
    class function ActiveSession: TLspSession; static;
    /// <summary>Zeile in der Meldungsansicht der IDE, Gruppe „Atlas“; ohne Zugang zur IDE nichts.</summary>
    class procedure Message(const AText: string); static;
    /// <summary>Message als Methodenreferenz für die Start-Routinen der Features und Module (mit () aufrufen).
    /// </summary>
    class function Messages: TProc<string>; static;
    /// <summary>Fläche, über der ein Popup oder eine Palette erscheint: aktives Formular, sonst Hauptfenster,
    /// sonst Arbeitsfläche.</summary>
    class function PopupArea: TRect; static;
    /// <summary>Anker (Bildschirm) für ein Popup über dem Statusfeld: AOnAnchor, solange es eins gibt (X nicht
    /// MaxInt); sonst unten links im aktiven Fenster (PopupArea).</summary>
    class function PopupAnchor(const AOnAnchor: TFunc<TPoint>): TPoint; static;
    /// <summary>Warnung wie die der Sicherung: Meldungsansicht und Bericht; vor Install nur die
    /// Meldungsansicht.</summary>
    class procedure Warning(const AText: string); static;
    /// <summary>Warning als Methodenreferenz (mit () aufrufen).</summary>
    class function Warnings: TProc<string>; static;
    /// <summary>Zeile im Diagnoselog des Servers; ohne Server nichts.</summary>
    class procedure Log(const AText: string); static;
    /// <summary>Zeile im Bericht des Managers (Diagnose); vor Install nichts.</summary>
    class procedure Report(const AText: string); static;
    /// <summary>Feld AId im Atlas-Statusfeld setzen; leerer Text entfernt es.</summary>
    class procedure SetStatusExtra(const AId, AText: string); static;
    /// <summary>Wie SetStatusExtra mit Hinweis und Klick. Das Modul entfernt sein Feld beim Stoppen (leerer
    /// Text), damit Base keinen Klick des Moduls mehr hält (Regel 3).</summary>
    class procedure SetStatusField(const AId, AText, AHint: string; const AOnClick: TProc<TPoint>); static;
    /// <summary>Zusatzfeld mit Zustand (Punkt in der Atlas-Statusleiste) und Rechtsklick (#1777); leerer Text
    /// entfernt es. Wie bei SetStatusField entfernt das Modul sein Feld beim Stoppen.</summary>
    class procedure SetStatusItem(const AExtra: TAtlasStatusExtra); static;
    /// <summary>Compile-Ereignisse von Base (#527); nil vor Install und nach Uninstall.</summary>
    class function CompileEvents: TAtlasCompileEvents; static;
    /// <summary>Befehl im Hintergrund an den laufenden Server. ADone läuft im Hauptthread, gesichert über AFeature,
    /// und nur, solange AScope offen ist. False = nicht gestartet.</summary>
    class function RunCommandAsync(const AScope: IAtlasModuleScope; AFeature: TAtlasFeature;
      const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean; static;
    /// <summary>Wie RunCommandAsync, aber nebenläufig zu anderen Befehlen: belegt nicht den einen
    /// Hintergrundbefehl, den RunCommandAsync teilt. Startet keinen Server (vorher ActiveSession fragen, wenn er
    /// starten soll). False = nicht gestartet.</summary>
    class function RunServerCommandAsync(const AScope: IAtlasModuleScope; AFeature: TAtlasFeature;
      const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean; static;
    /// <summary>Anfrage im Hintergrund an den laufenden Server (startet keinen), abbrechbar über
    /// ARequest.Cancelled; schließt AScope, ist sie abgebrochen. ADone läuft im Hauptthread, gesichert über AFeature,
    /// und nur, solange AScope offen ist. False = nicht gestartet.</summary>
    class function RunRequestAsync(const AScope: IAtlasModuleScope; AFeature: TAtlasFeature;
      const ARequest: TAtlasServerRequest; const ADone: TProc<string>): Boolean; static;
    /// <summary>Zustand des Servers; Default ohne Quelle.</summary>
    class function ServerInfo: TAtlasServerInfo; static;
    /// <summary>True, solange der Server indiziert; APercent ist der Fortschritt, -1 ohne Angabe.</summary>
    class function ServerIndexing(out APercent: Integer): Boolean; static;
    /// <summary>Zahl der indizierten Units; -1 ohne Angabe.</summary>
    class function IndexedUnits: Integer; static;
    /// <summary>Atlas-Befehle der Palette; nil ohne Palette.</summary>
    class function PaletteCommands: TArray<TAtlasCommand>; static;
    /// <summary>Befehl der Palette ausführen; ohne Palette nichts.</summary>
    class procedure ExecuteCommand(const AId: string); static;
    /// <summary>Öffnet die Befehlspalette.</summary>
    class procedure ShowPalette; static;
    /// <summary>Öffnet die Tastenkürzel-Übersicht.</summary>
    class procedure ShowKeyMap; static;
    /// <summary>Blendet die Einstellung AKey über das Kontextmenü an APoint aus; False, wenn das nicht geht oder ohne
    /// Dienst.</summary>
    class function HideSetting(const AKey: string; APoint: TPoint): Boolean; static;
    /// <summary>Eigene Snippets für neue Dateien; nil ohne Dienst.</summary>
    class function FileSnippets: TAtlasSnippetList; static;
    /// <summary>Startet den Server neu.</summary>
    class procedure RestartServer; static;
    /// <summary>Öffnet die Atlas-Optionen.</summary>
    class procedure OpenOptions; static;
    /// <summary>Öffnet den Ordner der Protokolle.</summary>
    class procedure OpenLogFolder; static;
    /// <summary>Öffnet die Seite zum Aktualisieren.</summary>
    class procedure OpenUpdate; static;
    /// <summary>Zeigt die Meldungsansicht „Atlas“.</summary>
    class procedure ShowMessages; static;
    /// <summary>Laufen die Zeilen des Statusfelds? False vor Install und nach Uninstall.</summary>
    class function StatusLinesReady: Boolean; static;
    /// <summary>Datei und Schreibmarke des oberen Editors; nil vor Install und nach Uninstall.</summary>
    class function ActiveEditor: IAtlasActiveEditor; static;
    /// <summary>Puffer offener Dateien lesen und speichern; nil vor Install und nach Uninstall.</summary>
    class function EditorFiles: IAtlasEditorFiles; static;
    /// <summary>Ordner des Base-Packages mit Pfadtrenner am Ende (Regel 8, #1456): Daten, Vorlagen und Doku liegen
    /// dort, auch wenn ein Modul aus einem eigenen Package fragt. Braucht kein Install.</summary>
    class function InstallFolder: string; static;
    /// <summary>Registrierungsschlüssel der IDE (IOTAServices.GetBaseRegistryKey, etwa Software\Embarcadero\BDS\37.0);
    /// '' ohne Zugang zur IDE.</summary>
    class function BaseRegistryKey: string; static;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Vcl.Popup.Area,
  Atlas.IDE.Base.Core.Modules.Answer;

{ TAtlasServerRequest }

class function TAtlasServerRequest.Create(const AMethod, AParamsJson: string; ATimeoutMs: Cardinal;
  const ACancelled: TFunc<Boolean>): TAtlasServerRequest;
begin
  Result.Method := AMethod;
  Result.ParamsJson := AParamsJson;
  Result.TimeoutMs := ATimeoutMs;
  Result.Cancelled := ACancelled;
end;

{ TAtlasHostIdeAccess }

class procedure TAtlasHostIdeAccess.Use(const AIde: TAtlasHostIde);
begin
  FIde := AIde;
end;

class function TAtlasHostIdeAccess.Current: TAtlasHostIde;
begin
  Result := FIde;
end;

class function TAtlasHostIdeAccess.ProjectGroup: TArray<string>;
begin
  Result := nil;
  if Assigned(FIde.ProjectGroup) then
  begin
    Result := FIde.ProjectGroup();
  end;
end;

class function TAtlasHostIdeAccess.WatchFiles(AFeature: TAtlasFeature; const AOpened, AClosing: TProc<string>): TProc;
begin
  Result := nil;
  if Assigned(FIde.WatchFiles) then
  begin
    Result := FIde.WatchFiles(AFeature, AOpened, AClosing);
  end;
end;

{ TAtlasIdeHost }

class procedure TAtlasIdeHost.Install(const AServices: TAtlasHostServices);
begin
  FServices := AServices;
end;

class procedure TAtlasIdeHost.Uninstall;
begin
  FServices := Default(TAtlasHostServices);
end;

class function TAtlasIdeHost.RunningSession: TLspSession;
begin
  Result := nil;
  if Assigned(FServices.Session) then
  begin
    Result := FServices.Session();
  end;
end;

class function TAtlasIdeHost.ActiveSession: TLspSession;
begin
  Result := nil;
  if Assigned(FServices.ActiveSession) then
  begin
    Result := FServices.ActiveSession();
  end;
end;

class procedure TAtlasIdeHost.Message(const AText: string);
begin
  if Assigned(TAtlasHostIdeAccess.Current.Message) then
  begin
    TAtlasHostIdeAccess.Current.Message(AText);
  end;
end;

class function TAtlasIdeHost.Messages: TProc<string>;
begin
  Result :=
    procedure(AText: string)
    begin
      Message(AText);
    end;
end;

class function TAtlasIdeHost.Warnings: TProc<string>;
begin
  Result :=
    procedure(AText: string)
    begin
      Warning(AText);
    end;
end;

class function TAtlasIdeHost.PopupArea: TRect;
begin
  Result := TAtlasPopupArea.Area;
end;

class function TAtlasIdeHost.PopupAnchor(const AOnAnchor: TFunc<TPoint>): TPoint;
begin
  Result := TAtlasPopupArea.Anchor(AOnAnchor);
end;

class procedure TAtlasIdeHost.Warning(const AText: string);
begin
  if Assigned(FServices.Warning) then
  begin
    FServices.Warning(AText);
  end
  else
  begin
    Message(AText);
  end;
end;

class procedure TAtlasIdeHost.Log(const AText: string);
begin
  if Assigned(FServices.Log) then
  begin
    FServices.Log(AText);
  end;
end;

class procedure TAtlasIdeHost.Report(const AText: string);
begin
  if Assigned(FServices.Report) then
  begin
    FServices.Report(AText);
  end;
end;

class procedure TAtlasIdeHost.SetStatusExtra(const AId, AText: string);
begin
  SetStatusField(AId, AText, '', nil);
end;

class procedure TAtlasIdeHost.SetStatusField(const AId, AText, AHint: string; const AOnClick: TProc<TPoint>);
begin
  SetStatusItem(TAtlasStatusExtra.Make(AId, AText, AHint, AOnClick));
end;

class procedure TAtlasIdeHost.SetStatusItem(const AExtra: TAtlasStatusExtra);
begin
  if Assigned(FServices.StatusExtra) then
  begin
    FServices.StatusExtra(AExtra);
  end;
end;

class function TAtlasIdeHost.CompileEvents: TAtlasCompileEvents;
begin
  Result := nil;
  if Assigned(FServices.CompileEvents) then
  begin
    Result := FServices.CompileEvents();
  end;
end;

class function TAtlasIdeHost.ServerInfo: TAtlasServerInfo;
begin
  Result := Default(TAtlasServerInfo);
  if Assigned(FServices.ServerInfo) then
  begin
    Result := FServices.ServerInfo();
  end;
end;

class function TAtlasIdeHost.ServerIndexing(out APercent: Integer): Boolean;
begin
  APercent := -1;
  Result := Assigned(FServices.ServerIndexing) and FServices.ServerIndexing(APercent);
end;

class function TAtlasIdeHost.IndexedUnits: Integer;
begin
  Result := -1;
  if Assigned(FServices.IndexedUnits) then
  begin
    Result := FServices.IndexedUnits();
  end;
end;

class function TAtlasIdeHost.PaletteCommands: TArray<TAtlasCommand>;
begin
  Result := nil;
  if Assigned(FServices.PaletteCommands) then
  begin
    Result := FServices.PaletteCommands();
  end;
end;

class procedure TAtlasIdeHost.ExecuteCommand(const AId: string);
begin
  if Assigned(FServices.ExecuteCommand) then
  begin
    FServices.ExecuteCommand(AId);
  end;
end;

class procedure TAtlasIdeHost.ShowPalette;
begin
  if Assigned(FServices.ShowPalette) then
  begin
    FServices.ShowPalette();
  end;
end;

class procedure TAtlasIdeHost.ShowKeyMap;
begin
  if Assigned(FServices.ShowKeyMap) then
  begin
    FServices.ShowKeyMap();
  end;
end;

class function TAtlasIdeHost.HideSetting(const AKey: string; APoint: TPoint): Boolean;
begin
  Result := Assigned(FServices.HideSetting) and FServices.HideSetting(AKey, APoint);
end;

class function TAtlasIdeHost.FileSnippets: TAtlasSnippetList;
begin
  Result := nil;
  if Assigned(FServices.FileSnippets) then
  begin
    Result := FServices.FileSnippets();
  end;
end;

class procedure TAtlasIdeHost.RestartServer;
begin
  if Assigned(FServices.RestartServer) then
  begin
    FServices.RestartServer();
  end;
end;

class procedure TAtlasIdeHost.OpenOptions;
begin
  if Assigned(FServices.OpenOptions) then
  begin
    FServices.OpenOptions();
  end;
end;

class procedure TAtlasIdeHost.OpenLogFolder;
begin
  if Assigned(FServices.OpenLogFolder) then
  begin
    FServices.OpenLogFolder();
  end;
end;

class procedure TAtlasIdeHost.OpenUpdate;
begin
  if Assigned(FServices.OpenUpdate) then
  begin
    FServices.OpenUpdate();
  end;
end;

class procedure TAtlasIdeHost.ShowMessages;
begin
  if Assigned(FServices.ShowMessages) then
  begin
    FServices.ShowMessages();
  end;
end;

/// <summary>Weiterreichen in den Hauptthread; eigene Routine, damit der Rahmen nur die Antwort hält. Kam die
/// Anfrage aus einem Befehl des Benutzers, läuft die Antwort wieder als dieser Befehl: Scheitert sie, steht das
/// sofort in der Meldungsansicht (sonst täte der Befehl scheinbar nichts).</summary>
function DeliverInMainThread(const AAnswer: IAtlasModuleAnswer; AFeature: TAtlasFeature): TProc<string>;
var
  mCommand: string;
begin
  mCommand := TAtlasCommandScope.Current;
  Result :=
    procedure(AText: string)
    var
      mText: string;
    begin
      mText := AText;
      TAtlasMainThread.Queue(AFeature,
        procedure
        begin
          TAtlasCommandScope.Run(AFeature, mCommand,
            procedure
            begin
              AAnswer.Deliver(mText);
            end);
        end);
    end;
end;

class function TAtlasIdeHost.RunCommandAsync(const AScope: IAtlasModuleScope; AFeature: TAtlasFeature;
  const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean;
var
  mAnswer: IAtlasModuleAnswer;
begin
  Result := False;
  if not Assigned(FServices.RunCommand) or (AScope = nil) or not AScope.IsOpen then
  begin
    Exit;
  end;
  mAnswer := TAtlasModuleAnswer.Open(AScope, ADone);
  Result := FServices.RunCommand(ACommand, AArgumentsJson, ATimeoutMs, DeliverInMainThread(mAnswer, AFeature));
  // Nicht gestartet: Der Rückruf des Moduls kommt nie, also gleich lösen.
  if not Result then
  begin
    mAnswer.Revoke;
  end;
end;

class function TAtlasIdeHost.RunServerCommandAsync(const AScope: IAtlasModuleScope; AFeature: TAtlasFeature;
  const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean;
var
  mAnswer: IAtlasModuleAnswer;
begin
  Result := False;
  if not Assigned(FServices.RunServerCommand) or (AScope = nil) or not AScope.IsOpen then
  begin
    Exit;
  end;
  mAnswer := TAtlasModuleAnswer.Open(AScope, ADone);
  Result := FServices.RunServerCommand(ACommand, AArgumentsJson, ATimeoutMs, DeliverInMainThread(mAnswer, AFeature));
  if not Result then
  begin
    mAnswer.Revoke;
  end;
end;

/// <summary>Abbruch für den Faden der Anfrage: hält nur AAnswer, nie Code des Moduls.</summary>
function CancelledOf(const AAnswer: IAtlasModuleAnswer): TFunc<Boolean>;
begin
  Result :=
    function: Boolean
    begin
      Result := AAnswer.Cancelled;
    end;
end;

class function TAtlasIdeHost.RunRequestAsync(const AScope: IAtlasModuleScope; AFeature: TAtlasFeature;
  const ARequest: TAtlasServerRequest; const ADone: TProc<string>): Boolean;
var
  mAnswer: IAtlasModuleAnswer;
begin
  Result := False;
  if not Assigned(FServices.RunRequest) or (AScope = nil) or not AScope.IsOpen then
  begin
    Exit;
  end;
  mAnswer := TAtlasModuleAnswer.OpenCancellable(AScope, ADone, ARequest.Cancelled);
  Result := FServices.RunRequest(ARequest.Method, ARequest.ParamsJson, ARequest.TimeoutMs, CancelledOf(mAnswer),
    DeliverInMainThread(mAnswer, AFeature));
  if not Result then
  begin
    mAnswer.Revoke;
  end;
end;

class function TAtlasIdeHost.StatusLinesReady: Boolean;
begin
  Result := Assigned(FServices.StatusLinesReady) and FServices.StatusLinesReady();
end;

class function TAtlasIdeHost.ActiveEditor: IAtlasActiveEditor;
begin
  Result := nil;
  if Assigned(FServices.ActiveEditor) then
  begin
    Result := FServices.ActiveEditor();
  end;
end;

class function TAtlasIdeHost.EditorFiles: IAtlasEditorFiles;
begin
  Result := nil;
  if Assigned(FServices.EditorFiles) then
  begin
    Result := FServices.EditorFiles();
  end;
end;

class function TAtlasIdeHost.InstallFolder: string;
begin
  // HInstance ist hier das Base-Package, weil diese Unit dort liegt.
  Result := ExtractFilePath(GetModuleName(HInstance));
end;

class function TAtlasIdeHost.BaseRegistryKey: string;
begin
  Result := '';
  if Assigned(TAtlasHostIdeAccess.Current.RegistryKey) then
  begin
    Result := TAtlasHostIdeAccess.Current.RegistryKey();
  end;
end;

end.
