/// <summary>Ablauf der Arbeitssitzung je Branch: Stand merken, Wechsel erkennen, speichern, anbieten und
/// wiederherstellen.</summary>
/// <remarks>
/// Arbeitssitzung je Branch (#513), ohne IDE und Platte: Editor, Ablage und Nachrichten kommen als
/// TAtlasBranchSessionServices herein.
/// - Je Takt nimmt Look den Stand des Editors auf; danach fragt die Shell im Hintergrund nach dem Branch und meldet
///   ihn an Found. Ist er unverändert, gehört der aufgenommene Stand sicher zu diesem Branch und gilt als bestätigt.
/// - Beim Wechsel speichert Found den zuletzt bestätigten Stand unter dem alten Branch. Was seitdem im Editor steht,
///   kann die IDE schon an den neuen Branch angepasst haben.
/// - Ein losgelöster HEAD (Rebase, Bisect) speichert, ist aber kein Branch: Wer auf denselben Branch zurückkommt, wird
///   nicht gefragt.
/// - Ein Stand ohne offene Dateien ersetzt keine gespeicherte Sitzung.
/// - Ein kurzer Abstecher auch nicht: Wer das Angebot nicht beantwortet und im Branch keine Datei öffnet oder schließt,
///   hat dort noch die Dateien des vorigen Branchs offen.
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
    /// <summary>Stellt die Sitzung im Editor her.</summary>
    Restore: TProc<TAtlasBranchSession>;
    /// <summary>Gibt es die Datei?</summary>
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
    /// <summary>Angebot steht, der Benutzer hat noch nicht geantwortet.</summary>
    FOffered: Boolean;
    /// <summary>Stand des Editors beim Angebot.</summary>
    FArrived: TAtlasBranchSession;
    /// <summary>Speichert den bestätigten Stand unter dem jetzigen Branch und vergisst ihn; ohne offene Dateien bleibt
    /// die gespeicherte Sitzung.</summary>
    procedure SaveConfirmed;
    /// <summary>Wechsel auf ABranch: bisherige Sitzung speichern, die neue anbieten oder herstellen.</summary>
    procedure Switched(const ABranch: string);
    /// <summary>Sitzung des jetzigen Branchs ohne die AMissing Dateien, die es nicht mehr gibt; False, wenn nichts zu
    /// öffnen bleibt.</summary>
    function TryLoad(out ASession: TAtlasBranchSession; out AMissing: Integer): Boolean;
    /// <summary>Stellt ASession her und sagt es.</summary>
    procedure Apply(const ASession: TAtlasBranchSession; AMissing: Integer);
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
    /// <summary>Befehl „Sitzung wiederherstellen“ und Ja auf das Angebot: stellt die Sitzung des jetzigen Branchs
    /// her.</summary>
    procedure RestoreNow;
    /// <summary>Jetziger Branch; '' ohne.</summary>
    property Branch: string read FBranch;
  end;

implementation

/// <summary>Sind in A und B dieselben Dateien in derselben Reihenfolge offen?</summary>
function SameFiles(const A, B: TAtlasBranchSessionFiles): Boolean;
var
  mIndex: Integer;
begin
  Result := Length(A) = Length(B);
  mIndex := 0;
  while Result and (mIndex < Length(A)) do
  begin
    Result := SameText(A[mIndex].FileName, B[mIndex].FileName);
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
  else if (FBranch = '') or SameText(FBranch, ABranch) then
  begin
    FBranch := ABranch;
    FConfirmed := FSeen;
  end
  else
  begin
    Switched(ABranch);
  end;
end;

procedure TAtlasBranchSessionFlow.Leave;
begin
  SaveConfirmed;
  FGroup := '';
  FBranch := '';
  FDetached := False;
  FOffered := False;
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
    FOffered := False;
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
    Apply(mSession, mMissing);
  end
  else
  begin
    Tell(TAtlasBranchSessionNewsKind.NoSession, 0, mMissing);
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
  mWorked := (FConfirmed.Files <> nil) and not (FOffered and SameFiles(FConfirmed.Files, FArrived.Files));
  if mWorked and TAtlasBranchSessionPlan.ShouldSave(FServices.Mode(), True, FBranch) then
  begin
    // Scheitert das Speichern, steht es im Protokoll; der Wechsel geht weiter.
    Save(FConfirmed);
  end;
  FConfirmed := Default(TAtlasBranchSession);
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
  FBranch := ABranch;
  FOffered := False;
  mHave := TryLoad(mSession, mMissing);
  case TAtlasBranchSessionPlan.OnSwitch(FServices.Mode(), True, mOld, ABranch, mHave) of
    TAtlasBranchSessionAction.None:
      // Aus oder keine Sitzung: Der Editor bleibt, wie er ist.
      Exit;
    TAtlasBranchSessionAction.Ask:
      begin
        FOffered := True;
        FArrived := FSeen;
        Tell(TAtlasBranchSessionNewsKind.Offer, Length(mSession.Files), mMissing);
      end;
    TAtlasBranchSessionAction.Restore:
      Apply(mSession, mMissing);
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

procedure TAtlasBranchSessionFlow.Apply(const ASession: TAtlasBranchSession; AMissing: Integer);
begin
  FOffered := False;
  FServices.Restore(ASession);
  Tell(TAtlasBranchSessionNewsKind.Restored, Length(ASession.Files), AMissing);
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
