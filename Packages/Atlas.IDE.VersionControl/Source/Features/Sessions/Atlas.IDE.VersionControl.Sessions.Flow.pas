/// <summary>Ablauf der Arbeitssitzung je Branch: Stand merken, Wechsel erkennen, speichern, anbieten und
/// wiederherstellen.</summary>
/// <remarks>
/// Arbeitssitzung je Branch (#513), ohne IDE und Platte: Editor, Ablage und Nachrichten kommen als
/// TAtlasBranchSessionServices herein.
/// - Je Takt nimmt Look den Stand des Editors auf; danach fragt die Shell im Hintergrund nach dem Branch und meldet
///   ihn an Found. Ist er unverändert, gehört der aufgenommene Stand sicher zu diesem Branch und gilt als bestätigt.
/// - Beim Wechsel speichert Found den zuletzt bestätigten Stand unter dem alten Branch. Was seitdem im Editor steht,
///   kann die IDE schon an den neuen Branch angepasst haben.
/// - Die Ablage kennt den zuletzt gesehenen Branch der Projektgruppe: Steht beim Öffnen ein anderer da, ist auch das
///   ein Wechsel. Zum alten Branch gibt es dann nichts Neues zu speichern.
/// - Ein losgelöster HEAD (Rebase, Bisect) speichert, ist aber kein Branch: Wer auf denselben Branch zurückkommt, wird
///   nicht gefragt.
/// - Ein Stand ohne offene Dateien ersetzt keine gespeicherte Sitzung.
/// - Ein kurzer Abstecher auch nicht: Wer das Angebot nicht beantwortet und im Branch keine Datei öffnet oder schließt,
///   hat dort noch die Dateien des vorigen Branchs offen. Dasselbe gilt, wenn beim Öffnen der Projektgruppe andere
///   Dateien offen sind als in der gespeicherten Sitzung oder wenn ihr Dateien fehlen bzw. sich nicht öffnen ließen.
/// - Angeboten wird nur, was etwas ändert: Steht der Editor schon genau so da, bleibt es still.
/// - Wiederhergestellt wird erst, wenn die IDE Ruhe hat: Der Ablauf bittet darum (AwaitQuiet) und wartet auf
///   OpenWaiting. So lange gilt kein Stand als bestätigt.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Sessions.Flow;

interface

uses
  System.SysUtils,
  Atlas.IDE.VersionControl.Sessions.Contract,
  Atlas.IDE.VersionControl.Sessions.Plan;

type
  /// <summary>Was der Ablauf von außen braucht.</summary>
  TAtlasBranchSessionServices = record
    /// <summary>Ablage der Sitzungen.</summary>
    Store: IAtlasBranchSessionStore;
    /// <summary>Jetziger Wert von vcs.sessionPerBranch.</summary>
    Mode: TFunc<TAtlasBranchSessionMode>;
    /// <summary>Offene Dateien und die aktive; Projektgruppe und Branch trägt der Ablauf ein.</summary>
    Capture: TFunc<TAtlasBranchSession>;
    /// <summary>Wie Capture nach einem Branch-Wechsel: Dateien, die er entfernt hat, gehören nicht mehr
    /// dazu.</summary>
    Arrived: TFunc<TAtlasBranchSession>;
    /// <summary>Bittet darum, OpenWaiting aufzurufen, sobald die IDE Ruhe hat.</summary>
    AwaitQuiet: TProc;
    /// <summary>Öffnet die Dateien der Sitzung im Editor; liefert, wie viele offen sind.</summary>
    Restore: TFunc<TAtlasBranchSession, Integer>;
    /// <summary>Lässt sich die Datei öffnen?</summary>
    Exists: TAtlasBranchSessionFileExists;
    /// <summary>Nachricht an den Benutzer.</summary>
    Tell: TProc<TAtlasBranchSessionNews>;
  end;

  /// <summary>Zustand der Arbeitssitzung der geöffneten Projektgruppe.</summary>
  TAtlasBranchSessionFlow = class
  private
    FServices: TAtlasBranchSessionServices;
    FGroup: string;
    FBranch: string;
    FSeen: TAtlasBranchSession;
    FConfirmed: TAtlasBranchSession;
    FDetached: Boolean;
    /// <summary>Die gespeicherte Sitzung bleibt, solange nur die Dateien von FArrived offen sind.</summary>
    FProtected: Boolean;
    /// <summary>Stand des Editors, als FProtected begann.</summary>
    FArrived: TAtlasBranchSession;
    /// <summary>FWaiting wartet darauf, geöffnet zu werden.</summary>
    FRestoring: Boolean;
    /// <summary>Sitzung, die OpenWaiting öffnet.</summary>
    FWaiting: TAtlasBranchSession;
    /// <summary>Dateien, die FWaiting schon fehlen.</summary>
    FMissing: Integer;
    /// <summary>Speichert den bestätigten Stand unter dem jetzigen Branch und vergisst ihn; ohne offene Dateien bleibt
    /// die gespeicherte Sitzung.</summary>
    procedure SaveConfirmed;
    /// <summary>Erste Antwort zur Projektgruppe: ABranch, der auch ein anderer sein kann als zuletzt.</summary>
    procedure Entered(const ABranch: string);
    /// <summary>Wechsel auf ABranch: bisherige Sitzung speichern, die neue anbieten oder herstellen.</summary>
    procedure Switched(const ABranch: string);
    /// <summary>Der Stand vor der Frage gehört zum jetzigen Branch.</summary>
    procedure Confirm;
    /// <summary>ABranch ist der jetzige Branch, auch für das nächste Öffnen der Projektgruppe.</summary>
    procedure Use(const ABranch: string);
    /// <summary>Schützt die gespeicherte Sitzung, solange nur die Dateien von AState offen sind.</summary>
    procedure Protect(const AState: TAtlasBranchSession);
    /// <summary>Sitzung des jetzigen Branchs ohne die AMissing Dateien, die es nicht mehr gibt; False, wenn nichts zu
    /// öffnen bleibt.</summary>
    function TryLoad(out ASession: TAtlasBranchSession; out AMissing: Integer): Boolean;
    /// <summary>Merkt ASession zum Öffnen vor und bittet um Ruhe.</summary>
    procedure Prepare(const ASession: TAtlasBranchSession; AMissing: Integer);
    /// <summary>Speichert ASession unter Projektgruppe und Branch von jetzt.</summary>
    function Save(const ASession: TAtlasBranchSession): Boolean;
    /// <summary>Nachricht AKind zum jetzigen Branch.</summary>
    procedure Tell(AKind: TAtlasBranchSessionNewsKind; AFiles, AMissing: Integer);
    /// <summary>Kein Branch, zu dem eine Sitzung gehören könnte? Dann erfährt es der Benutzer.</summary>
    function WithoutBranch: Boolean;
  public
    /// <summary>Ablauf mit den Zugängen AServices; noch ohne Projektgruppe.</summary>
    constructor Create(const AServices: TAtlasBranchSessionServices);
    /// <summary>Vor der Frage nach dem Branch: nimmt den Stand des Editors auf. Eine andere Projektgruppe AGroup
    /// speichert zuerst die Sitzung der bisherigen; '' heißt kein Projekt.</summary>
    procedure Look(const AGroup: string);
    /// <summary>Antwort zur Projektgruppe AGroup: der Branch ABranch, '' bei losgelöstem HEAD oder ohne Arbeitskopie
    /// (AHasRepository = False). Antworten zu einer anderen Projektgruppe zählen nicht.</summary>
    procedure Found(const AGroup: string; AHasRepository: Boolean; const ABranch: string);
    /// <summary>Projekt geschlossen oder Funktion angehalten: speichert den bestätigten Stand und vergisst
    /// alles.</summary>
    procedure Leave;
    /// <summary>Befehl „Sitzung speichern“: speichert den jetzigen Stand für den jetzigen Branch.</summary>
    procedure SaveNow;
    /// <summary>Befehl „Sitzung wiederherstellen“ und Ja auf das Angebot: merkt die Sitzung des jetzigen Branchs zum
    /// Öffnen vor.</summary>
    procedure RestoreNow;
    /// <summary>Die IDE hat Ruhe: öffnet die vorgemerkte Sitzung und sagt es; ohne eine passiert nichts.</summary>
    procedure OpenWaiting;
    /// <summary>Jetziger Branch; '' ohne.</summary>
    property Branch: string read FBranch;
  end;

implementation

uses
  Atlas.Text.PathKeys;

/// <summary>Sind in A und B dieselben Dateien in derselben Reihenfolge offen?</summary>
function SameFiles(const A, B: TAtlasBranchSessionFiles): Boolean;
var
  mIndex: Integer;
begin
  Result := Length(A) = Length(B);
  mIndex := 0;
  while Result and (mIndex < Length(A)) do
  begin
    Result := TPathKeys.Same(A[mIndex].FileName, B[mIndex].FileName);
    Inc(mIndex);
  end;
end;

/// <summary>Stimmen in A und B auch Schreibmarke, oberste Zeile und gefaltete Bereiche überein?</summary>
function SameView(const A, B: TAtlasBranchSessionFile): Boolean;
var
  mIndex: Integer;
begin
  Result := (A.Line = B.Line) and (A.Column = B.Column) and (A.TopLine = B.TopLine) and
    (Length(A.Folds) = Length(B.Folds));
  mIndex := 0;
  while Result and (mIndex < Length(A.Folds)) do
  begin
    Result := A.Folds[mIndex] = B.Folds[mIndex];
    Inc(mIndex);
  end;
end;

/// <summary>Zeigt der Editor in A und B dasselbe: Dateien, Datei im Vordergrund und Stelle in jeder Datei? Dann ändert
/// das Wiederherstellen nichts.</summary>
function SameState(const A, B: TAtlasBranchSession): Boolean;
var
  mIndex: Integer;
begin
  Result := SameFiles(A.Files, B.Files) and TPathKeys.Same(A.ActiveFile, B.ActiveFile);
  mIndex := 0;
  while Result and (mIndex < Length(A.Files)) do
  begin
    Result := SameView(A.Files[mIndex], B.Files[mIndex]);
    Inc(mIndex);
  end;
end;

{ TAtlasBranchSessionFlow }

constructor TAtlasBranchSessionFlow.Create(const AServices: TAtlasBranchSessionServices);
begin
  inherited Create;
  FServices := AServices;
end;

procedure TAtlasBranchSessionFlow.Look(const AGroup: string);
begin
  if not SameText(AGroup, FGroup) then
  begin
    Leave;
    FGroup := AGroup;
  end;
  FSeen := Default(TAtlasBranchSession);
  if FGroup <> '' then
  begin
    FSeen := FServices.Capture();
  end;
end;

procedure TAtlasBranchSessionFlow.Found(const AGroup: string; AHasRepository: Boolean; const ABranch: string);
begin
  if (FGroup = '') or not SameText(AGroup, FGroup) then
  begin
    Exit;
  end;
  FDetached := ABranch = '';
  if not AHasRepository then
  begin
    FBranch := '';
    FConfirmed := Default(TAtlasBranchSession);
  end
  else if FDetached then
  begin
    SaveConfirmed;
  end
  else if FBranch = '' then
  begin
    Entered(ABranch);
  end
  else if SameText(FBranch, ABranch) then
  begin
    Confirm;
  end
  else
  begin
    Switched(ABranch);
  end;
end;

procedure TAtlasBranchSessionFlow.Leave;
begin
  SaveConfirmed;
  if (FGroup <> '') and (FServices.Mode() = TAtlasBranchSessionMode.Off) then
  begin
    // Nach dem Einschalten soll kein Wechsel von früher auffallen.
    FServices.Store.Remember(FGroup, '');
  end;
  FGroup := '';
  FBranch := '';
  FDetached := False;
  FProtected := False;
  FRestoring := False;
end;

procedure TAtlasBranchSessionFlow.SaveNow;
var
  mSession: TAtlasBranchSession;
begin
  if WithoutBranch then
  begin
    Exit;
  end;
  mSession := FServices.Capture();
  if mSession.Files = nil then
  begin
    Tell(TAtlasBranchSessionNewsKind.NothingOpen, 0, 0);
  end
  else if Save(mSession) then
  begin
    // Der gespeicherte Stand gilt als bestätigt: Ein Wechsel vor dem nächsten Takt oder die Antwort auf eine laufende
    // Frage ersetzt ihn nicht durch einen älteren.
    FSeen := mSession;
    FConfirmed := mSession;
    FProtected := False;
    FRestoring := False;
    Tell(TAtlasBranchSessionNewsKind.Saved, Length(mSession.Files), 0);
  end
  else
  begin
    Tell(TAtlasBranchSessionNewsKind.NotSaved, Length(mSession.Files), 0);
  end;
end;

procedure TAtlasBranchSessionFlow.RestoreNow;
var
  mSession: TAtlasBranchSession;
  mMissing: Integer;
begin
  if WithoutBranch then
  begin
    Exit;
  end;
  if TryLoad(mSession, mMissing) then
  begin
    Prepare(mSession, mMissing);
  end
  else
  begin
    Tell(TAtlasBranchSessionNewsKind.NoSession, 0, mMissing);
  end;
end;

procedure TAtlasBranchSessionFlow.OpenWaiting;
var
  mWanted, mOpened: Integer;
begin
  if not FRestoring or FDetached then
  begin
    Exit;
  end;
  FRestoring := False;
  mWanted := Length(FWaiting.Files);
  mOpened := FServices.Restore(FWaiting);
  FWaiting := Default(TAtlasBranchSession);
  if (mOpened < mWanted) or (FMissing > 0) then
  begin
    Protect(FServices.Capture());
  end;
  if mOpened > 0 then
  begin
    Tell(TAtlasBranchSessionNewsKind.Restored, mOpened, FMissing + mWanted - mOpened);
  end
  else
  begin
    Tell(TAtlasBranchSessionNewsKind.NoSession, 0, FMissing + mWanted);
  end;
end;

function TAtlasBranchSessionFlow.WithoutBranch: Boolean;
begin
  Result := FDetached or (FBranch = '');
  if Result then
  begin
    Tell(TAtlasBranchSessionNewsKind.NoBranch, 0, 0);
  end;
end;

procedure TAtlasBranchSessionFlow.SaveConfirmed;
var
  mWorked: Boolean;
begin
  mWorked := (FConfirmed.Files <> nil) and not (FProtected and SameFiles(FConfirmed.Files, FArrived.Files));
  if mWorked and TAtlasBranchSessionPlan.ShouldSave(FServices.Mode(), True, FBranch) then
  begin
    // Scheitert das Speichern, steht es im Protokoll; der Wechsel geht weiter.
    Save(FConfirmed);
  end;
  FConfirmed := Default(TAtlasBranchSession);
end;

procedure TAtlasBranchSessionFlow.Entered(const ABranch: string);
var
  mLast: string;
  mSession: TAtlasBranchSession;
  mMissing: Integer;
begin
  mLast := FServices.Store.LastBranch(FGroup);
  if (mLast <> '') and not SameText(mLast, ABranch) then
  begin
    FBranch := mLast;
    Switched(ABranch);
  end
  else
  begin
    Use(ABranch);
    Confirm;
    if TryLoad(mSession, mMissing) and not SameFiles(mSession.Files, FSeen.Files) then
    begin
      Protect(FSeen);
    end;
  end;
end;

procedure TAtlasBranchSessionFlow.Confirm;
begin
  if not FRestoring then
  begin
    FConfirmed := FSeen;
  end;
end;

procedure TAtlasBranchSessionFlow.Use(const ABranch: string);
begin
  FBranch := ABranch;
  if FServices.Mode() <> TAtlasBranchSessionMode.Off then
  begin
    FServices.Store.Remember(FGroup, ABranch);
  end;
end;

procedure TAtlasBranchSessionFlow.Protect(const AState: TAtlasBranchSession);
begin
  FProtected := True;
  FArrived := AState;
end;

procedure TAtlasBranchSessionFlow.Switched(const ABranch: string);
var
  mOld: string;
  mSession: TAtlasBranchSession;
  mMissing: Integer;
  mHave: Boolean;
begin
  mOld := FBranch;
  SaveConfirmed;
  Use(ABranch);
  FProtected := False;
  FRestoring := False;
  FSeen := FServices.Arrived();
  mHave := TryLoad(mSession, mMissing) and not SameState(mSession, FSeen);
  case TAtlasBranchSessionPlan.OnSwitch(FServices.Mode(), True, mOld, ABranch, mHave) of
    TAtlasBranchSessionAction.None:
      // Aus, keine Sitzung oder schon derselbe Stand: Der Editor bleibt, wie er ist.
      if mMissing > 0 then
      begin
        // Dateien der Sitzung fehlen, etwa weil svn switch sie noch überträgt: Die Sitzung bleibt erhalten.
        Protect(FSeen);
      end;
    TAtlasBranchSessionAction.Ask:
      begin
        Protect(FSeen);
        Tell(TAtlasBranchSessionNewsKind.Offer, Length(mSession.Files), mMissing);
      end;
    TAtlasBranchSessionAction.Restore:
      Prepare(mSession, mMissing);
  end;
end;

function TAtlasBranchSessionFlow.TryLoad(out ASession: TAtlasBranchSession; out AMissing: Integer): Boolean;
var
  mStored: TAtlasBranchSession;
begin
  ASession := Default(TAtlasBranchSession);
  AMissing := 0;
  Result := FServices.Store.Load(FGroup, FBranch, mStored);
  if Result then
  begin
    ASession := TAtlasBranchSessionPlan.Restorable(mStored, FServices.Exists);
    AMissing := Length(mStored.Files) - Length(ASession.Files);
    Result := ASession.Files <> nil;
  end;
end;

procedure TAtlasBranchSessionFlow.Prepare(const ASession: TAtlasBranchSession; AMissing: Integer);
begin
  FProtected := False;
  FRestoring := True;
  FWaiting := ASession;
  FMissing := AMissing;
  // Bis die Dateien offen sind, darf kein Stand die gespeicherte Sitzung ersetzen.
  FConfirmed := Default(TAtlasBranchSession);
  FServices.AwaitQuiet();
end;

function TAtlasBranchSessionFlow.Save(const ASession: TAtlasBranchSession): Boolean;
var
  mSession: TAtlasBranchSession;
begin
  mSession := ASession;
  mSession.ProjectGroup := FGroup;
  mSession.Branch := FBranch;
  Result := FServices.Store.Save(mSession);
end;

procedure TAtlasBranchSessionFlow.Tell(AKind: TAtlasBranchSessionNewsKind; AFiles, AMissing: Integer);
var
  mNews: TAtlasBranchSessionNews;
begin
  mNews.Kind := AKind;
  mNews.Branch := FBranch;
  mNews.Files := AFiles;
  mNews.Missing := AMissing;
  FServices.Tell(mNews);
end;

end.
