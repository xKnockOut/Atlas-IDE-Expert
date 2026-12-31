/// <summary>Steuerung des Fensters „Atlas-Board“: öffnen, laden, Karten öffnen, beginnen, zuweisen und
/// verschieben.</summary>
/// <remarks>
/// Steuerung des Fensters „Atlas-Board“ (#1272):
/// - Show öffnet das Fenster und lädt das Board des aktiven Projekts (Tracker
///   wie „Meine Issues“: .atlas, sonst Zuordnung #1261) im Hintergrund mit
///   10 s Zeitgrenze. Sofort erscheint der letzte Stand aus dem
///   Zwischenspeicher (%LOCALAPPDATA%\Atlas\issues, eine Datei je Tracker);
///   ohne Antwort bleibt er mit „Stand vom … · Grund · Ziehen ist gesperrt“.
/// - Kein eigenes Abfrage-Intervall: geladen wird beim Öffnen, mit
///   „Aktualisieren“, nach einem Wechsel von Board oder Sprint, nach dem
///   Verschieben und über Refresh (Aktualisierung aus #1271, falls an).
///   Das Laden liegt in Atlas.IDE.Tracker.Issues.Internals.BoardLoad, das Ziehen in
///   Atlas.IDE.Tracker.Issues.Internals.BoardMove; diese Unit steuert Fenster und Karten.
/// - Ziehen: Rückfrage (issues.board.confirmMove; „Nicht mehr fragen“ schaltet
///   sie aus), die Karte steht sofort in der Zielspalte, geschrieben wird im
///   Hintergrund über IAtlasTrackerBoards.MoveCard (YouTrack-Befehl wie #1266,
///   GitHub Feld „Status“); bei einem Fehler springt sie zurück und die
///   Statuszeile nennt den Grund (TAtlasWorkflowMessages.WriteError).
/// - Workflow von YouTrack: Legt die Zustandsmaschine des Spaltenfeldes die
///   erreichbaren Spalten fest (TAtlasBoardTransitions.Known), bleibt eine
///   Karte über einer anderen Spalte stehen und die Statuszeile nennt die
///   erlaubten Übergänge, ohne Anfrage an den Server. Lehnt YouTrack einen
///   Wechsel ab, nennt die Meldung sie ebenfalls.
/// - Klick zeigt die Vorschau (#1264), Doppelklick beginnt (#765),
///   Kontextmenü: Beginnen, Prüfen … (#2126), Vorschau, Im Browser öffnen, Kennung kopieren,
///   Mir zuweisen (Schreibweg #1266).
/// - „Nur meine“ gilt beim Öffnen nach issues.board.onlyMine, der Umschalter
///   danach für die Sitzung.
/// - Fehlt im Tracker das Recht (#2437), sind Ziehen, Beginnen, Prüfen und
///   Zuweisen gesperrt: Die Ansicht bekommt je Karte den Grund
///   (TAtlasIdeBoardLoad), hier wird vor jeder Aktion noch einmal gefragt.
///   „Aktualisieren“ liest auch die Rechte neu.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IdeBoard;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.Plugin.Diagnostics.BackgroundJobs,
  Atlas.Plugin.Notifications.MessageSink,
  Atlas.IDE.Tracker.Issues.Internals.BoardLoad,
  Atlas.IDE.Tracker.Issues.Internals.BoardMove,
  Atlas.IDE.Tracker.Issues.Contract.Board,
  Atlas.IDE.Tracker.Issues.Contract.Environment;

type
  TAtlasBoardHooks = Atlas.IDE.Tracker.Issues.Internals.BoardLoad.TAtlasBoardHooks;

  TAtlasIdeBoard = class(TInterfacedObject)
  private
    FHooks: TAtlasBoardHooks;
    /// <summary>Fenster, Dateizugriff und Shell.</summary>
    FEnvironment: IAtlasTrackerEnvironment;
    FMessage: TAtlasMessageSink;
    FStarted: Boolean;
    FWorker: TAtlasBackgroundJobs;
    FLoad: TAtlasIdeBoardLoad;
    FLoadRef: IInterface;
    FMove: TAtlasIdeBoardMove;
    FMoveRef: IInterface;
    FOnlyMine: Boolean;
    FOnlyMineSet: Boolean;
    FWindow: IAtlasBoardWindow;
    /// <summary>Inhalt des Fensters; nil ohne.</summary>
    function Frame: IAtlasBoardView;
    /// <summary>Regeln, Farben und Ereignisse an den Inhalt AFrame binden.</summary>
    procedure Wire(const AFrame: IAtlasBoardView);
    /// <summary>„Aktualisieren“ im Fenster: Board und Rechte im Tracker neu lesen.</summary>
    procedure ReloadAll;
    /// <summary>Karte ACard im Fenster „Atlas-Issue“ zeigen bzw. aus einem anderen Repository im Browser.</summary>
    procedure OpenCard(ACard: Integer);
    /// <summary>„Beginnen“ bzw. mit AReview „Prüfen …“ (#2126) an der Karte ACard.</summary>
    procedure StartCard(ACard: Integer; AReview: Boolean);
    /// <summary>Seite der Karte ACard im Browser öffnen.</summary>
    procedure BrowseCard(ACard: Integer);
    /// <summary>Karte ACard mir zuweisen.</summary>
    procedure AssignCard(ACard: Integer);
  public
    /// <summary>ACacheFolder: Ordner des Zwischenspeichers ('' = keiner). AEnvironment: Fenster, Dateizugriff und
    /// Shell.</summary>
    constructor Create(const AHooks: TAtlasBoardHooks; const ACacheFolder: string;
      const AEnvironment: IAtlasTrackerEnvironment);
    destructor Destroy; override;
    /// <summary>Fenster bei der IDE anmelden (Desktop, #879).</summary>
    procedure Start;
    /// <summary>Abbrechen, kurz warten, Fenster abmelden; danach wirkungslos.</summary>
    procedure Stop;
    /// <summary>Fenster zeigen und das Board neu laden (Befehl Atlas.Board, Menü Ansicht › Atlas › Board).</summary>
    procedure Show;
    /// <summary>Neu laden, wenn das Fenster offen ist (Aktualisieren, #1271).</summary>
    procedure Refresh;
    /// <summary>Markierung des aktuellen Issues nachführen (nach Beginnen und Beenden).</summary>
    procedure UpdateActive;
    /// <summary>Nach geänderten Einstellungen: mit issues.board aus das Fenster schließen.</summary>
    procedure UpdateSettings;
    /// <summary>Rechte (#2437) gelesen oder issues.rights geändert: Ziehen sperren bzw. freigeben.</summary>
    procedure UpdateRights;
    /// <summary>issues.board an?</summary>
    class function Active: Boolean; static;
    /// <summary>Board-Zugriff des Anbieters (optionale Fähigkeit IAtlasTrackerBoards); nil ohne Anbieter oder
    /// ohne Board (auch für die Sprint-Kachel, #1277).</summary>
    class function BoardsOf(const AProvider: IAtlasTrackerProvider): IAtlasTrackerBoards; static;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Internals.BoardPlan,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Tracker.Issues.Internals.Preview,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.IDE.Tracker.Issues.Internals.Board;

const
  /// <summary>So lange wartet Stop höchstens auf eine laufende Abfrage.</summary>
  cStopTimeoutMs = 1000;

{ TAtlasIdeBoard }

constructor TAtlasIdeBoard.Create(const AHooks: TAtlasBoardHooks; const ACacheFolder: string;
  const AEnvironment: IAtlasTrackerEnvironment);
begin
  inherited Create;
  FEnvironment := AEnvironment;
  FHooks := AHooks;
  FMessage := TAtlasMessageSink.Create(FHooks.Message);
  // Ein Worker für Laden und Verschieben: Stop wartet auf beide.
  FWorker := TAtlasBackgroundJobs.Create(HInstance, TAtlasFeature.Tracker);
  FLoad := TAtlasIdeBoardLoad.Create(AHooks, ACacheFolder, FWorker, AEnvironment);
  FLoadRef := FLoad;
  FMove := TAtlasIdeBoardMove.Create(FLoad, AHooks, FWorker, AEnvironment);
  FMoveRef := FMove;
end;

destructor TAtlasIdeBoard.Destroy;
begin
  FWorker.Free;
  inherited;
end;

function TAtlasIdeBoard.Frame: IAtlasBoardView;
begin
  Result := FEnvironment.Views.BoardView;
end;

procedure TAtlasIdeBoard.ReloadAll;
begin
  // Zuerst das Board: Es bestimmt, welcher Tracker gemeint ist.
  FLoad.Reload;
  FLoad.ReloadRights;
end;

/// <summary>Grund AReason einer Sperre in der Statuszeile von AFrame; False ohne ('' = frei).</summary>
function Refused(const AFrame: IAtlasBoardView; const AReason: string): Boolean;
begin
  Result := AReason <> '';
  if Result then
  begin
    AFrame.SetStatus(AReason);
  end;
end;

procedure TAtlasIdeBoard.OpenCard(ACard: Integer);
var
  mFrame: IAtlasBoardView;
  mCard: TAtlasBoardCard;
begin
  mFrame := Frame;
  if (mFrame = nil) or (ACard < 0) then
  begin
    Exit;
  end;
  mCard := mFrame.Card(ACard);
  // Aus einem anderen Repository (GitHub "owner/repo#12"): die Seite im Browser.
  case TAtlasBoardPlan.CardOpen(mCard.Key, Assigned(FHooks.Preview)) of
    TAtlasBoardCardOpen.Preview:
      FHooks.Preview(FLoad.Target, mCard.Key);
    TAtlasBoardCardOpen.Browse:
      BrowseCard(ACard);
  end;
end;

procedure TAtlasIdeBoard.StartCard(ACard: Integer; AReview: Boolean);
var
  mFrame: IAtlasBoardView;
  mCard: TAtlasBoardCard;
  mLock: TAtlasBoardCardLock;
  mReason: string;
  mAction: TProc<TAtlasTrackerIssue>;
begin
  mFrame := Frame;
  mAction := FHooks.Start;
  if AReview then
  begin
    mAction := FHooks.Review;
  end;
  if (mFrame = nil) or (ACard < 0) or not Assigned(mAction) then
  begin
    Exit;
  end;
  mCard := mFrame.Card(ACard);
  if not TAtlasBoardPlan.Actionable(mCard.Key) then
  begin
    Exit;
  end;
  if Assigned(FHooks.CanStart) and not FHooks.CanStart() then
  begin
    Exit;
  end;
  mLock := FLoad.LockOf(mCard);
  mReason := mLock.Start;
  if AReview then
  begin
    mReason := mLock.Review;
  end;
  if not Refused(mFrame, mReason) then
  begin
    mAction(mCard.Issue);
  end;
end;

procedure TAtlasIdeBoard.BrowseCard(ACard: Integer);
var
  mFrame: IAtlasBoardView;
  mCard: TAtlasBoardCard;
  mPage: string;
  mProvider: IAtlasTrackerProvider;
begin
  mFrame := Frame;
  if (mFrame = nil) or (ACard < 0) then
  begin
    Exit;
  end;
  mCard := mFrame.Card(ACard);
  // Seite aus der eingetragenen Adresse, sonst die aus der Antwort, aber nur als Web-Adresse ohne Benutzer.
  mPage := '';
  mProvider := FLoad.ProviderOf(FLoad.Target);
  if not TAtlasBoardPlan.Foreign(mCard.Key) and (mProvider <> nil) then
  begin
    mPage := mProvider.IssuePage(FLoad.Target, mCard.Key);
  end;
  TAtlasIssuePreview.Browse(FEnvironment.Shell, TAtlasBoardPlan.BrowsePage(mCard.Key, mCard.Page, mPage));
end;

procedure TAtlasIdeBoard.AssignCard(ACard: Integer);
var
  mFrame: IAtlasBoardView;
  mCard: TAtlasBoardCard;
  mKey: string;
  mKeep: IInterface;
  mOwner: TAtlasIdeBoard;
begin
  mFrame := Frame;
  if (mFrame = nil) or (ACard < 0) or not Assigned(FHooks.Assign) then
  begin
    Exit;
  end;
  mCard := mFrame.Card(ACard);
  mKey := mCard.Key;
  if not TAtlasBoardPlan.Actionable(mKey) or Refused(mFrame, FLoad.LockOf(mCard).Change) then
  begin
    Exit;
  end;
  mKeep := Self;
  mOwner := Self;
  FHooks.Assign(FLoad.Target, mKey,
    procedure(const AResult: TAtlasTrackerWriteResult)
    var
      mCurrent: IAtlasBoardView;
    begin
      if (mKeep = nil) or not mOwner.FStarted then
      begin
        Exit;
      end;
      mCurrent := mOwner.Frame;
      if AResult.Succeeded then
      begin
        mOwner.FMessage.Say(TAtlasBoardMessages.Fmt(TAtlasBoardMessageId.BoardAssigned, [mKey]));
        mOwner.FLoad.Reload;
      end
      else if mCurrent <> nil then
      begin
        mCurrent.SetStatus(TAtlasBoardMessages.Fmt(TAtlasBoardMessageId.BoardAssignFailed, [mKey,
          TAtlasWorkflowMessages.WriteError(mKey, AResult)]));
      end;
    end);
end;

/// <summary>Laden, Auswahl und Schließen in AEvents an AOwner; AKeep hält AOwner, solange der Frame lebt.
/// </summary>
procedure AddLoadEvents(var AEvents: TAtlasBoardFrameEvents; AOwner: TAtlasIdeBoard; const AKeep: IInterface);
var
  mKeep: IInterface;
  mOwner: TAtlasIdeBoard;
begin
  mKeep := AKeep;
  mOwner := AOwner;
  AEvents.Refresh :=
    procedure
    begin
      if mKeep <> nil then
      begin
        mOwner.ReloadAll;
      end;
    end;
  AEvents.Board :=
    procedure(AId: string)
    begin
      if mKeep <> nil then
      begin
        mOwner.FLoad.Load(AId, '');
      end;
    end;
  AEvents.Sprint :=
    procedure(AId: string)
    begin
      if mKeep <> nil then
      begin
        mOwner.FLoad.Load(mOwner.FLoad.BoardId, AId);
      end;
    end;
  AEvents.OnlyMine :=
    procedure(AValue: Boolean)
    begin
      if mKeep <> nil then
      begin
        mOwner.FOnlyMine := AValue;
      end;
    end;
  AEvents.Hidden :=
    procedure
    begin
      // Fenster geschlossen: Laden abbrechen.
      if mKeep <> nil then
      begin
        mOwner.FLoad.CancelLoad;
      end;
    end;
end;

/// <summary>Karten in AEvents an AOwner; AKeep hält AOwner, solange der Frame lebt.</summary>
procedure AddCardEvents(var AEvents: TAtlasBoardFrameEvents; AOwner: TAtlasIdeBoard; const AKeep: IInterface);
var
  mKeep: IInterface;
  mOwner: TAtlasIdeBoard;
begin
  mKeep := AKeep;
  mOwner := AOwner;
  AEvents.Move :=
    procedure(ACard, AColumn: Integer)
    begin
      if mKeep <> nil then
      begin
        mOwner.FMove.Move(ACard, AColumn);
      end;
    end;
  AEvents.Open :=
    procedure(ACard: Integer)
    begin
      if mKeep <> nil then
      begin
        mOwner.OpenCard(ACard);
      end;
    end;
  AEvents.Start :=
    procedure(ACard: Integer)
    begin
      if mKeep <> nil then
      begin
        mOwner.StartCard(ACard, False);
      end;
    end;
  AEvents.Review :=
    procedure(ACard: Integer)
    begin
      if mKeep <> nil then
      begin
        mOwner.StartCard(ACard, True);
      end;
    end;
  AEvents.Browse :=
    procedure(ACard: Integer)
    begin
      if mKeep <> nil then
      begin
        mOwner.BrowseCard(ACard);
      end;
    end;
  AEvents.Assign :=
    procedure(ACard: Integer)
    begin
      if mKeep <> nil then
      begin
        mOwner.AssignCard(ACard);
      end;
    end;
end;

/// <summary>Ereignisse des Frames an AOwner; AKeep hält AOwner, solange der Frame lebt.</summary>
function BoardEvents(AOwner: TAtlasIdeBoard; const AKeep: IInterface): TAtlasBoardFrameEvents;
begin
  Result := Default(TAtlasBoardFrameEvents);
  AddLoadEvents(Result, AOwner, AKeep);
  AddCardEvents(Result, AOwner, AKeep);
end;

procedure TAtlasIdeBoard.Wire(const AFrame: IAtlasBoardView);
var
  mRules: IAtlasBoardRules;
begin
  mRules := TAtlasBoardRules.Create;
  AFrame.SetRules(mRules);
  AFrame.UseIdeColors(TAtlasSettings.Current.IssuesIdeColors);
  if not FOnlyMineSet then
  begin
    FOnlyMine := TAtlasTrackerIssuesSettings.Current.IssuesBoardOnlyMine;
    FOnlyMineSet := True;
  end;
  AFrame.SetOnlyMine(FOnlyMine);
  AFrame.SetEvents(BoardEvents(Self, Self));
  if Assigned(FHooks.Versions) then
  begin
    AFrame.ShowVersions(FHooks.Versions());
  end;
end;

procedure TAtlasIdeBoard.Start;
var
  mKeep: IInterface;
  mOwner: TAtlasIdeBoard;
begin
  if FStarted then
  begin
    Exit;
  end;
  FStarted := True;
  FWindow := FEnvironment.Views.Board;
  if FWindow = nil then
  begin
    Exit;
  end;
  mKeep := Self;
  mOwner := Self;
  FWindow.SetOnView(
    procedure(const AFrame: IAtlasBoardView)
    begin
      if (mKeep <> nil) and mOwner.FStarted then
      begin
        mOwner.Wire(AFrame);
      end;
    end);
  // Früh anmelden: Die IDE speichert das Fenster im Desktop und legt es beim Laden selbst an (#879).
  FWindow.Prepare;
end;

procedure TAtlasIdeBoard.Stop;
begin
  if not FStarted then
  begin
    Exit;
  end;
  FStarted := False;
  FLoad.Stop;
  FMove.Stop;
  FWorker.Stop(cStopTimeoutMs);
  if FWindow <> nil then
  begin
    FWindow.SetOnView(nil);
    FWindow.Release;
    FWindow := nil;
  end;
  FHooks := Default(TAtlasBoardHooks);
  FMessage.Clear;
end;

procedure TAtlasIdeBoard.Show;
begin
  if not FStarted or not Active or (FWindow = nil) then
  begin
    Exit;
  end;
  TAtlasGuard.Run(TAtlasFeature.Tracker,
    procedure
    var
      mFrame: IAtlasBoardView;
    begin
      mFrame := FWindow.Show;
      if mFrame <> nil then
      begin
        FWindow.ApplyTheme;
      end;
      FLoad.Reload;
    end);
end;

procedure TAtlasIdeBoard.Refresh;
begin
  if TAtlasBoardPlan.Refreshes(FStarted, Active, (FWindow <> nil) and FWindow.Visible, FLoad.Loading,
    FMove.Moving) then
  begin
    FLoad.Reload;
  end;
end;

procedure TAtlasIdeBoard.UpdateActive;
begin
  FLoad.UpdateActive;
end;

procedure TAtlasIdeBoard.UpdateSettings;
var
  mFrame: IAtlasBoardView;
begin
  mFrame := Frame;
  if FStarted and Active and (mFrame <> nil) then
  begin
    // issues.tags ändert die Höhe der Karten.
    mFrame.Rearrange;
  end
  else if FStarted and not Active then
  begin
    FLoad.CancelLoad;
    if FWindow <> nil then
    begin
      FWindow.Hide;
    end;
  end;
end;

procedure TAtlasIdeBoard.UpdateRights;
begin
  FLoad.UpdateRights;
end;

class function TAtlasIdeBoard.Active: Boolean;
begin
  Result := TAtlasTrackerIssuesSettings.Current.IssuesBoard;
end;

class function TAtlasIdeBoard.BoardsOf(const AProvider: IAtlasTrackerProvider): IAtlasTrackerBoards;
begin
  Result := TAtlasIdeBoardLoad.BoardsOf(AProvider);
end;

end.
