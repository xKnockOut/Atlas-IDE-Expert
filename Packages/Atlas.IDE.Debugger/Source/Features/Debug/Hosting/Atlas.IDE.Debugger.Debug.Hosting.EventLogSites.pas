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
  Atlas.IDE.Debugger.Debug.Hosting.Host;

type
  /// <summary>Serverbefehl im Hintergrund über den Scope des Moduls.</summary>
  TAtlasEventLogAsk = TAtlasDebugHostRunner;

  /// <summary>Spalte „Stelle“ und Sprung zur Ausgabestelle im Ereignisprotokoll.</summary>
  TAtlasIdeEventLogSites = class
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
    public
      /// <summary>Wartezeit vorbei: fragt nach den vorgemerkten Texten.</summary>
      procedure Tick(Sender: TObject);
      /// <summary>Stelle aus dem Menü gewählt: springt hin.</summary>
      procedure SiteClick(Sender: TObject);
    end;
  private class var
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
    class procedure Schedule; static;
    /// <summary>Schickt die vorgemerkten Texte an den Server, wenn keine Anfrage läuft; bei verborgenem Fenster erst,
    /// wenn es wieder zu sehen ist.</summary>
    class procedure AskServer; static;
    /// <summary>Empfänger für die Antwort zur Anfrage AId von ASites; nach Release wirkungslos.</summary>
    class function Receiver(const ASites: IAtlasEventSites; AId: Integer): TProc<string>; static;
    /// <summary>Übernimmt die Antwort AJson zur Anfrage AId ('' = keine) und zeichnet neue Stellen.</summary>
    class procedure Answered(AId: Integer; const AJson: string); static;
    /// <summary>Beendet ein wartendes Open, wenn seine Stelle bekannt ist, sonst mit dem Hinweis ANotFound ('' = weiter
    /// warten, der Text war noch nicht in der Anfrage).</summary>
    class procedure FinishWaiting(const ANotFound: string); static;
    /// <summary>Springt zur einzigen Stelle, zeigt das Menü bei mehreren, meldet, wenn es keine gibt.</summary>
    class procedure Choose(const ASites: TArray<TAtlasEventSite>); static;
    /// <summary>Menü mit ASites und Vorschau der Quelltextzeilen am gewählten Eintrag.</summary>
    class procedure ShowMenu(const ASites: TArray<TAtlasEventSite>); static;
  public
    /// <summary>Beginnt mit Anfragen über AAsk und Hinweisen über AMessage.</summary>
    class procedure Start(const AAsk: TAtlasEventLogAsk; const AMessage: TProc<string>); static;
    /// <summary>Beendet Anfragen und gibt Zeitgeber und Menü frei; eine laufende Antwort bleibt wirkungslos.</summary>
    class procedure Release; static;
    /// <summary>Eigene Routinen aus den Einstellungen übernehmen.</summary>
    class procedure ApplySettings; static;
    /// <summary>Spalte eingeschaltet (debug.eventLog.findOutputSite) und gestartet?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Vergisst alle Stellen (neue Sitzung: Der Quelltext kann sich geändert haben).</summary>
    class procedure Clear; static;
    /// <summary>Text der Spalte zu AEntry: '', „Unit:Zeile“ oder „n Stellen ▾“; merkt unbekannte Texte vor.
    /// </summary>
    class function CellText(const AEntry: TAtlasEventEntry): string; static;
    /// <summary>Zeigt die Spalte zu AEntry eine Stelle?</summary>
    class function Shown(const AEntry: TAtlasEventEntry): Boolean; static;
    /// <summary>Kann AEntry eine Ausgabestelle haben (Spalte an, vom Programm ausgegebener Text)?</summary>
    class function CanOpen(const AEntry: TAtlasEventEntry): Boolean; static;
    /// <summary>Springt zur Ausgabestelle von AEntry; ist sie unbekannt, fragt es den Server zuerst.</summary>
    class procedure Open(const AEntry: TAtlasEventEntry); static;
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
  Atlas.IDE.Debugger.Debug.Hosting.EventLogWindow,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.StopsLogic;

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

procedure TAtlasIdeEventLogSites.TEvents.Tick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, TAtlasIdeEventLogSites.AskServer);
end;

procedure TAtlasIdeEventLogSites.TEvents.SiteClick(Sender: TObject);
var
  mIndex: Integer;
begin
  mIndex := (Sender as TMenuItem).Tag;
  TAtlasGuard.Run(TAtlasFeature.Debugger,
    procedure
    begin
      if mIndex <= High(TAtlasIdeEventLogSites.FChoices) then
      begin
        JumpToSite(TAtlasIdeEventLogSites.FChoices[mIndex]);
      end;
    end);
end;

{ TAtlasIdeEventLogSites }

class procedure TAtlasIdeEventLogSites.Start(const AAsk: TAtlasEventLogAsk; const AMessage: TProc<string>);
begin
  FAsk := AAsk;
  FMessage := AMessage;
  if FSites = nil then
  begin
    FSites := TAtlasDebugEventSitesSlot.Get.NewEventSites();
    FEvents := TEvents.Create;
    FTimer := TTimer.Create(nil);
    FTimer.Enabled := False;
    FTimer.Interval := cDelayMs;
    FTimer.OnTimer := FEvents.Tick;
  end;
  ApplySettings;
end;

class procedure TAtlasIdeEventLogSites.Release;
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

class procedure TAtlasIdeEventLogSites.ApplySettings;
begin
  if FSites <> nil then
  begin
    FSites.SetRoutines(TAtlasDebuggerSettings.Current.DebugEventLogOutputRoutines);
  end;
end;

class function TAtlasIdeEventLogSites.Enabled: Boolean;
begin
  Result := (FSites <> nil) and TAtlasDebuggerSettings.Current.DebugEventLogFindOutputSite;
end;

class procedure TAtlasIdeEventLogSites.Clear;
begin
  if FSites <> nil then
  begin
    FSites.Clear;
  end;
  FWaitingSince := 0;
end;

class function TAtlasIdeEventLogSites.CellText(const AEntry: TAtlasEventEntry): string;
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

class function TAtlasIdeEventLogSites.Shown(const AEntry: TAtlasEventEntry): Boolean;
var
  mSites: TArray<TAtlasEventSite>;
begin
  Result := Enabled and FSites.TryGet(AEntry, mSites) and (mSites <> nil);
end;

class function TAtlasIdeEventLogSites.CanOpen(const AEntry: TAtlasEventEntry): Boolean;
begin
  Result := Enabled and (AEntry.Kind in cAtlasEventSiteKinds);
end;

class procedure TAtlasIdeEventLogSites.Open(const AEntry: TAtlasEventEntry);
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

class procedure TAtlasIdeEventLogSites.Schedule;
begin
  if not FTimer.Enabled then
  begin
    FTimer.Enabled := True;
  end;
end;

class procedure TAtlasIdeEventLogSites.AskServer;
var
  mRequest: TAtlasEventSiteRequest;
begin
  FTimer.Enabled := False;
  // Verborgen fragt niemand; wieder zu sehen zeichnet die Liste ihre Zeilen und merkt sie neu vor.
  if not TAtlasIdeDebugEventLogWindow.Visible or not FSites.NextRequest(mRequest) then
  begin
    Exit;
  end;
  if not Assigned(FAsk) or not FAsk(cCommand, mRequest.ArgumentsJson, cTimeoutMs, Receiver(FSites, mRequest.Id)) then
  begin
    Answered(mRequest.Id, '');
  end;
end;

class function TAtlasIdeEventLogSites.Receiver(const ASites: IAtlasEventSites; AId: Integer): TProc<string>;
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

class procedure TAtlasIdeEventLogSites.Answered(AId: Integer; const AJson: string);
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
  mFrame := TAtlasIdeDebugEventLogWindow.ExistingFrame;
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

class procedure TAtlasIdeEventLogSites.FinishWaiting(const ANotFound: string);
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

class procedure TAtlasIdeEventLogSites.Choose(const ASites: TArray<TAtlasEventSite>);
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

class procedure TAtlasIdeEventLogSites.ShowMenu(const ASites: TArray<TAtlasEventSite>);
var
  mFrame: TAtlasDebugEventLogFrame;
  mIndex: Integer;
  mPoint: TPoint;
begin
  mFrame := TAtlasIdeDebugEventLogWindow.ExistingFrame;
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
