/// <summary>Spalte „Stelle“ im Ereignisprotokoll: fragt den Server verzögert nach Ausgabestellen und springt hin.
/// </summary>
/// <remarks>
/// Spalte „Stelle“ im Ereignisprotokoll (#4002, debug.eventLog.findOutputSite), IDE-Schicht: CellText liefert den Text
/// der Spalte und merkt unbekannte Texte vor; die Liste fragt nur nach Zeilen, die sie zeichnet, also nach sichtbaren.
/// Ein Zeitgeber bündelt sie nach cDelayMs zu einer Anfrage an den laufenden Server (er wird dafür nicht gestartet),
/// die Antwort zeichnet die Liste neu. Open springt zur Stelle bzw. zeigt bei mehreren ein Menü mit Vorschau der
/// Quelltextzeile; ist der Text noch unbekannt, folgt der Sprung auf die Antwort, wenn sie schnell genug kommt.
/// Merken und Bündeln: IAtlasEventSites (Atlas.IDE.Debugger.Debug.Internals.EventSites). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.EventLogSites;

interface

uses
  System.SysUtils,
  Vcl.ExtCtrls,
  Vcl.Menus,
  Atlas.IDE.Debugger.Debug.Contract.EventLog,
  Atlas.IDE.Debugger.Debug.Contract.EventSites,
  Atlas.IDE.Debugger.Debug.Hosting.Host,
  Atlas.IDE.Debugger.Debug.Hosting.Context,
  Atlas.IDE.Debugger.Debug.Hosting.EventLogWindow;

type
  /// <summary>Serverbefehl im Hintergrund über den Scope des Moduls.</summary>
  TAtlasEventLogAsk = TAtlasDebugHostRunner;

  /// <summary>Spalte „Stelle“ und Sprung zur Ausgabestelle im Ereignisprotokoll.</summary>
  TAtlasIdeEventLogSites = class
  private
    FDebug: TAtlasDebugContext;
    FEventLogWindow: TAtlasIdeDebugEventLogWindow;
  public const
    /// <summary>So lange sammelt der Zeitgeber sichtbare Texte vor einer Anfrage.</summary>
    cDelayMs = 300;
    /// <summary>Pause nach einer Anfrage ohne endgültige Antwort (Server aus, beschäftigt oder noch beim Index).
    /// </summary>
    cRetryMs = 5000;
    /// <summary>Die erste Anfrage liest alle Projekt-Units.</summary>
    cTimeoutMs = 60000;
    /// <summary>Kommt die Antwort später, springt ein wartendes Open nicht mehr: Der Cursor ist dann woanders.
    /// </summary>
    cJumpWithinMs = 5000;
  private type
    /// <summary>Ziel für die Ereignisse von Zeitgeber und Menü.</summary>
    TEvents = class
    private
      FOwner: TAtlasIdeEventLogSites;
    public
      /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
      constructor Create(AOwner: TAtlasIdeEventLogSites);
      /// <summary>Wartezeit vorbei: fragt nach den vorgemerkten Texten.</summary>
      procedure Tick(Sender: TObject);
      /// <summary>Stelle aus dem Menü gewählt: springt hin.</summary>
      procedure SiteClick(Sender: TObject);
    end;
  private
    /// <summary>Fragt den Server nach Ausgabestellen.</summary>
    FAsk: TAtlasEventLogAsk;
    /// <summary>Zeile in der Meldungsansicht.</summary>
    FMessage: TProc<string>;
    /// <summary>Zwischenspeicher der Stellen je Text.</summary>
    FSites: IAtlasEventSites;
    /// <summary>Rückrufe des Fensters.</summary>
    FEvents: TEvents;
    /// <summary>Sammelt Zeilen, bevor der Server gefragt wird.</summary>
    FTimer: TTimer;
    /// <summary>Auswahl bei mehreren Stellen.</summary>
    FMenu: TPopupMenu;
    /// <summary>Stellen im Menü, in der Reihenfolge der Einträge.</summary>
    FChoices: TArray<TAtlasEventSite>;
    /// <summary>Eintrag, zu dem Open auf die Antwort wartet, seit FWaitingSince (0 = keiner).</summary>
    FWaiting: TAtlasEventEntry;
    /// <summary>Beginn des Wartens (GetTickCount64); 0 ohne wartendes Open.</summary>
    FWaitingSince: UInt64;
    /// <summary>Startet den Zeitgeber, wenn er nicht schon läuft.</summary>
    procedure Schedule;
    /// <summary>Schickt die vorgemerkten Texte an den Server, wenn keine Anfrage läuft; bei verborgenem Fenster erst,
    /// wenn es wieder zu sehen ist.</summary>
    procedure AskServer;
    /// <summary>Empfänger für die Antwort zur Anfrage AId von ASites; nach Release wirkungslos.</summary>
    function Receiver(const ASites: IAtlasEventSites; AId: Integer): TProc<string>;
    /// <summary>Übernimmt die Antwort AJson zur Anfrage AId ('' = keine) und zeichnet neue Stellen.</summary>
    procedure Answered(AId: Integer; const AJson: string);
    /// <summary>Beendet ein wartendes Open, wenn seine Stelle bekannt ist, sonst mit dem Hinweis ANotFound ('' = weiter
    /// warten, der Text war noch nicht in der Anfrage).</summary>
    procedure FinishWaiting(const ANotFound: string);
    /// <summary>Springt zur einzigen Stelle, zeigt das Menü bei mehreren, meldet, wenn es keine gibt.</summary>
    procedure Choose(const ASites: TArray<TAtlasEventSite>);
    /// <summary>Menü mit ASites und Vorschau der Quelltextzeilen am gewählten Eintrag.</summary>
    procedure ShowMenu(const ASites: TArray<TAtlasEventSite>);
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext; AEventLogWindow: TAtlasIdeDebugEventLogWindow);
    /// <summary>Beginnt mit Anfragen über AAsk und Hinweisen über AMessage.</summary>
    procedure Start(const AAsk: TAtlasEventLogAsk; const AMessage: TProc<string>);
    /// <summary>Beendet Anfragen und gibt Zeitgeber und Menü frei; eine laufende Antwort bleibt wirkungslos.</summary>
    procedure Release;
    /// <summary>Eigene Routinen aus den Einstellungen übernehmen.</summary>
    procedure ApplySettings;
    /// <summary>Spalte eingeschaltet (debug.eventLog.findOutputSite) und gestartet?</summary>
    function Enabled: Boolean;
    /// <summary>Vergisst alle Stellen (neue Sitzung: Der Quelltext kann sich geändert haben).</summary>
    procedure Clear;
    /// <summary>Text der Spalte zu AEntry: '', „Unit:Zeile“ oder „n Stellen ▾“; merkt unbekannte Texte vor.
    /// </summary>
    function CellText(const AEntry: TAtlasEventEntry): string;
    /// <summary>Zeigt die Spalte zu AEntry eine Stelle?</summary>
    function Shown(const AEntry: TAtlasEventEntry): Boolean;
    /// <summary>Kann AEntry eine Ausgabestelle haben (Spalte an, vom Programm ausgegebener Text)?</summary>
    function CanOpen(const AEntry: TAtlasEventEntry): Boolean;
    /// <summary>Springt zur Ausgabestelle von AEntry; ist sie unbekannt, fragt es den Server zuerst.</summary>
    procedure Open(const AEntry: TAtlasEventEntry);
  end;

implementation

uses
  Winapi.Windows,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.ToolsApi.Files.Service,
  Atlas.Vcl.Controls.Menus,
  Atlas.IDE.Debugger.Debug.Hosting.EventLogFrame,
  Atlas.IDE.Debugger.Debug.Hosting.EventLogTexts,
  Atlas.IDE.Debugger.Debug.Hosting.Settings;

const
  /// <summary>Befehl des Servers, der die Ausgabestellen sucht.</summary>
  cCommand = 'atlas.server.findOutputSource';

/// <summary>Springt zur Stelle ASite.</summary>
procedure JumpToSite(const ASite: TAtlasEventSite);
begin
  TAtlasIdeNavigation.GoToLocation(ASite.FileName, ASite.Line, ASite.Character);
end;

/// <summary>Quelltextzeile von ASite (geöffnete Datei zuerst); '' ohne.</summary>
function SourceLine(const ASite: TAtlasEventSite): string;
var
  mLines: TArray<string>;
begin
  Result := '';
  if TAtlasIdeFiles.ReadLines(ASite.FileName, mLines) and (ASite.Line >= 0) and (ASite.Line <= High(mLines)) then
  begin
    Result := mLines[ASite.Line];
  end;
end;

{ TAtlasIdeEventLogSites.TEvents }

constructor TAtlasIdeEventLogSites.TEvents.Create(AOwner: TAtlasIdeEventLogSites);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TAtlasIdeEventLogSites.TEvents.Tick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, FOwner.AskServer);
end;

procedure TAtlasIdeEventLogSites.TEvents.SiteClick(Sender: TObject);
var
  mIndex: Integer;
begin
  mIndex := (Sender as TMenuItem).Tag;
  TAtlasGuard.Run(TAtlasFeature.Debugger,
    procedure
    begin
      if mIndex <= High(FOwner.FChoices) then
      begin
        JumpToSite(FOwner.FChoices[mIndex]);
      end;
    end);
end;

{ TAtlasIdeEventLogSites }

constructor TAtlasIdeEventLogSites.Create(ADebug: TAtlasDebugContext; AEventLogWindow: TAtlasIdeDebugEventLogWindow);
begin
  inherited Create;
  FDebug := ADebug;
  FEventLogWindow := AEventLogWindow;
end;

procedure TAtlasIdeEventLogSites.Start(const AAsk: TAtlasEventLogAsk; const AMessage: TProc<string>);
begin
  FAsk := AAsk;
  FMessage := AMessage;
  if FSites = nil then
  begin
    FSites := FDebug.StopLogic.EventSites.NewEventSites();
    FEvents := TEvents.Create(Self);
    FTimer := TTimer.Create(nil);
    FTimer.Enabled := False;
    FTimer.Interval := cDelayMs;
    FTimer.OnTimer := FEvents.Tick;
  end;
  ApplySettings;
end;

procedure TAtlasIdeEventLogSites.Release;
begin
  FreeAndNil(FTimer);
  FreeAndNil(FMenu);
  FreeAndNil(FEvents);
  FSites := nil;
  FChoices := nil;
  FWaiting := Default(TAtlasEventEntry);
  FWaitingSince := 0;
  FAsk := nil;
  FMessage := nil;
end;

procedure TAtlasIdeEventLogSites.ApplySettings;
begin
  if FSites <> nil then
  begin
    FSites.SetRoutines(TAtlasDebuggerSettings.Current.DebugEventLogOutputRoutines);
  end;
end;

function TAtlasIdeEventLogSites.Enabled: Boolean;
begin
  Result := (FSites <> nil) and TAtlasDebuggerSettings.Current.DebugEventLogFindOutputSite;
end;

procedure TAtlasIdeEventLogSites.Clear;
begin
  if FSites <> nil then
  begin
    FSites.Clear;
  end;
  FWaitingSince := 0;
end;

function TAtlasIdeEventLogSites.CellText(const AEntry: TAtlasEventEntry): string;
var
  mSites: TArray<TAtlasEventSite>;
begin
  Result := '';
  if not Enabled then
  begin
    Exit;
  end;
  if not FSites.TryGet(AEntry, mSites) then
  begin
    if FSites.Want(AEntry, False) then
    begin
      Schedule;
    end;
  end
  else if Length(mSites) = 1 then
  begin
    Result := mSites[0].Place;
  end
  else if Length(mSites) > 1 then
  begin
    Result := TAtlasEventLogStrings.Fmt(TAtlasEventLogTextId.DebugEventLogSites, [Length(mSites)]);
  end;
end;

function TAtlasIdeEventLogSites.Shown(const AEntry: TAtlasEventEntry): Boolean;
var
  mSites: TArray<TAtlasEventSite>;
begin
  Result := Enabled and FSites.TryGet(AEntry, mSites) and (mSites <> nil);
end;

function TAtlasIdeEventLogSites.CanOpen(const AEntry: TAtlasEventEntry): Boolean;
begin
  Result := Enabled and (AEntry.Kind in cAtlasEventSiteKinds);
end;

procedure TAtlasIdeEventLogSites.Open(const AEntry: TAtlasEventEntry);
var
  mSites: TArray<TAtlasEventSite>;
begin
  if not CanOpen(AEntry) then
  begin
    Exit;
  end;
  if FSites.TryGet(AEntry, mSites) then
  begin
    Choose(mSites);
    Exit;
  end;
  FWaiting := AEntry;
  FWaitingSince := GetTickCount64;
  FSites.Want(AEntry, True);
  AskServer;
end;

procedure TAtlasIdeEventLogSites.Schedule;
begin
  if not FTimer.Enabled then
  begin
    FTimer.Enabled := True;
  end;
end;

procedure TAtlasIdeEventLogSites.AskServer;
var
  mRequest: TAtlasEventSiteRequest;
begin
  FTimer.Enabled := False;
  // Verborgen fragt niemand; wieder zu sehen zeichnet die Liste ihre Zeilen und merkt sie neu vor.
  if not FEventLogWindow.Visible or not FSites.NextRequest(mRequest) then
  begin
    Exit;
  end;
  if not Assigned(FAsk) or not FAsk(cCommand, mRequest.ArgumentsJson, cTimeoutMs, Receiver(FSites, mRequest.Id)) then
  begin
    Answered(mRequest.Id, '');
  end;
end;

function TAtlasIdeEventLogSites.Receiver(const ASites: IAtlasEventSites; AId: Integer): TProc<string>;
begin
  Result :=
    procedure(AJson: string)
    begin
      if FSites = ASites then
      begin
        Answered(AId, AJson);
      end;
    end;
end;

procedure TAtlasIdeEventLogSites.Answered(AId: Integer; const AJson: string);
var
  mFrame: TAtlasDebugEventLogFrame;
  mAnswer: TAtlasEventSiteAnswer;
  mNotFound: string;
begin
  mAnswer := FSites.Accept(AId, AJson);
  if not mAnswer.Current then
  begin
    Exit;
  end;
  mFrame := FEventLogWindow.ExistingFrame;
  if mAnswer.Changed and (mFrame <> nil) then
  begin
    mFrame.RedrawSites;
  end;
  mNotFound := '';
  FTimer.Interval := cDelayMs;
  if not mAnswer.Complete then
  begin
    FTimer.Interval := cRetryMs;
    mNotFound := TAtlasEventLogStrings.Text(TAtlasEventLogTextId.DebugEventLogSiteIndexing);
    if AJson = '' then
    begin
      mNotFound := TAtlasEventLogStrings.Text(TAtlasEventLogTextId.DebugEventLogSiteNoServer);
    end;
  end;
  // Texte, die noch warten oder während der Anfrage dazugekommen sind.
  Schedule;
  FinishWaiting(mNotFound);
end;

procedure TAtlasIdeEventLogSites.FinishWaiting(const ANotFound: string);
var
  mSites: TArray<TAtlasEventSite>;
  mInTime: Boolean;
begin
  if FWaitingSince = 0 then
  begin
    Exit;
  end;
  mInTime := GetTickCount64 - FWaitingSince <= cJumpWithinMs;
  if FSites.TryGet(FWaiting, mSites) then
  begin
    FWaitingSince := 0;
    if mInTime then
    begin
      Choose(mSites);
    end;
  end
  else if ANotFound <> '' then
  begin
    FWaitingSince := 0;
    if Assigned(FMessage) then
    begin
      FMessage(ANotFound);
    end;
  end;
end;

procedure TAtlasIdeEventLogSites.Choose(const ASites: TArray<TAtlasEventSite>);
begin
  if Length(ASites) = 1 then
  begin
    JumpToSite(ASites[0]);
  end
  else if Length(ASites) > 1 then
  begin
    ShowMenu(ASites);
  end
  else if Assigned(FMessage) then
  begin
    FMessage(TAtlasEventLogStrings.Text(TAtlasEventLogTextId.DebugEventLogNoSite));
  end;
end;

procedure TAtlasIdeEventLogSites.ShowMenu(const ASites: TArray<TAtlasEventSite>);
var
  mFrame: TAtlasDebugEventLogFrame;
  mIndex: Integer;
  mPoint: TPoint;
begin
  mFrame := FEventLogWindow.ExistingFrame;
  if mFrame = nil then
  begin
    Exit;
  end;
  if FMenu = nil then
  begin
    FMenu := TPopupMenu.Create(nil);
  end;
  FMenu.Items.Clear;
  FChoices := ASites;
  for mIndex := 0 to High(ASites) do
  begin
    // „&“ im Quelltext ist keine Zugriffstaste.
    TAtlasMenus.Add(FMenu, ASites[mIndex].MenuText(SourceLine(ASites[mIndex])).Replace('&', '&&'), mIndex,
      FEvents.SiteClick);
  end;
  mPoint := mFrame.SelectedPoint;
  FMenu.Popup(mPoint.X, mPoint.Y);
end;

end.
