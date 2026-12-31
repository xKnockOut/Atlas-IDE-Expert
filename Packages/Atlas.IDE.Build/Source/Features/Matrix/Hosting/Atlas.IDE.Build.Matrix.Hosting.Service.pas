/// <summary>Ablauf von „Alle Kombinationen bauen“ ohne VCL und Open Tools API: Kombinationen wählen, nacheinander
/// bauen, abbrechen und Ergebnis zeigen.</summary>
/// <remarks>
/// Ablauf von „Alle Kombinationen bauen“ (#553), ohne VCL und Open Tools API (alles über
/// Atlas.IDE.Build.Matrix.Contract):
/// - Start wählt die Kombinationen (Einstellung build.matrix gegen das, was das Projekt kennt) und baut sie
///   nacheinander; erst wenn ein Build fertig ist, beginnt der nächste. Kann eine Kombination nicht gebaut werden,
///   steht sie als „nicht gebaut“ mit dem Grund da und der Lauf geht weiter.
/// - Cancel bricht nach dem laufenden Build ab (ein laufender Build der IDE lässt sich nicht anhalten); die übrigen
///   Kombinationen stehen dann als „abgebrochen“ da. Konfiguration und Plattform stellt der Auftrag selbst wieder her
///   (Builds auf Auftrag gelten nur für ihren Lauf), auch nach einem Abbruch.
/// - Am Ende markiert Atlas die Meldungen, die nur in einer Kombination vorkommen, und meldet das Ergebnis.
/// - Wird der Dienst freigegeben, während ein Build läuft, wird dessen spätere Antwort verworfen.</remarks>
unit Atlas.IDE.Build.Matrix.Hosting.Service;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Matrix,
  Atlas.Plugin.Build.Contract.Requests,
  Atlas.IDE.Build.Matrix.Contract;

type
  /// <summary>Gemeinsame Marke: Der Dienst setzt sie beim Freigeben, eine späte Antwort sieht sie.</summary>
  TAtlasMatrixAlive = class(TInterfacedObject)
  private
    FAlive: Boolean;
  public
    /// <summary>Legt die Lebensmarke lebend an.</summary>
    constructor Create;
    /// <summary>Lebt der Dienst noch? Rückrufe nach dem Freigeben prüfen das und tun dann nichts.</summary>
    property Alive: Boolean read FAlive write FAlive;
  end;

  TAtlasMatrixService = class
  private
    FServices: TAtlasMatrixServices;
    FAlive: TAtlasMatrixAlive;
    FAliveRef: IInterface;
    FRows: TArray<TAtlasMatrixRow>;
    FProject: string;
    FRunning: Boolean;
    FCancelled: Boolean;
    /// <summary>Name des Projekts ohne Pfad und Endung.</summary>
    function ProjectName: string;
    function GroupCombos(out AName: string): TArray<TAtlasMatrixCombo>;
    function Choose(AGroup: Boolean; out AProject: string; out ACombos: TArray<TAtlasMatrixCombo>): Boolean;
    /// <summary>Grund, warum der Lauf nicht starten kann (läuft schon, keine Kombination); '' wenn er starten
    /// kann.</summary>
    function Refusal(AGroup: Boolean; out AProject: string; out ACombos: TArray<TAtlasMatrixCombo>): string;
    /// <summary>Rückruf für das Ende des Builds der Zeile AIndex; nach dem Freigeben des Dienstes tut er
    /// nichts.</summary>
    function DoneProc(AIndex: Integer): TAtlasBuildDoneProc;
    /// <summary>Baut die Zeile AIndex oder beendet den Lauf, wenn alle gebaut sind oder abgebrochen wurde.</summary>
    procedure Next(AIndex: Integer);
    /// <summary>Startet den Build der Zeile AIndex; startet er nicht, steht sie mit dem Grund als „nicht gebaut“
    /// da.</summary>
    procedure BuildRow(AIndex: Integer);
    /// <summary>Übernimmt das Ergebnis des Builds der Zeile AIndex und geht zur nächsten.</summary>
    procedure RowDone(AIndex: Integer; const AReport: TAtlasBuildReport; const AError: string);
    /// <summary>Beendet den Lauf, markiert Meldungen nur in einer Kombination und meldet das Ergebnis.</summary>
    procedure Finish;
    /// <summary>Gibt AText als Meldung aus, wenn er nicht leer ist.</summary>
    procedure Say(const AText: string);
    /// <summary>Zeigt den Fortschritt mit dem Namen der laufenden Kombination.</summary>
    procedure ShowProgress(ADone: Integer; const AName: string);
  public
    /// <summary>Merkt die Dienste der IDE und legt die Lebensmarke an.</summary>
    constructor Create(const AServices: TAtlasMatrixServices);
    destructor Destroy; override;
    /// <summary>Lauf beginnen; False mit einer Meldung, wenn nichts zu bauen ist oder schon ein Build läuft.
    /// AGroup: alle Projekte der Projektgruppe statt nur des aktiven.</summary>
    function Start(AGroup: Boolean): Boolean; overload;
    /// <summary>Startet den Lauf für das aktive Projekt.</summary>
    function Start: Boolean; overload;
    /// <summary>Nach dem laufenden Build abbrechen (nichts, wenn nichts läuft).</summary>
    procedure Cancel;
    /// <summary>Läuft gerade ein Lauf?</summary>
    function Running: Boolean;
    /// <summary>Kopie der Zeilen des Laufs.</summary>
    function Rows: TArray<TAtlasMatrixRow>;
  end;

implementation

uses
  Atlas.IDE.Build.Matrix.Hosting.Texts;

{ TAtlasMatrixAlive }

constructor TAtlasMatrixAlive.Create;
begin
  inherited Create;
  FAlive := True;
end;

{ TAtlasMatrixService }

constructor TAtlasMatrixService.Create(const AServices: TAtlasMatrixServices);
begin
  inherited Create;
  FServices := AServices;
  FAlive := TAtlasMatrixAlive.Create;
  FAliveRef := FAlive;
end;

destructor TAtlasMatrixService.Destroy;
begin
  FAlive.Alive := False;
  FAliveRef := nil;
  FAlive := nil;
  inherited Destroy;
end;

function TAtlasMatrixService.Running: Boolean;
begin
  Result := FRunning;
end;

function TAtlasMatrixService.Rows: TArray<TAtlasMatrixRow>;
begin
  Result := Copy(FRows);
end;

procedure TAtlasMatrixService.Say(const AText: string);
begin
  // Leere Zeilen bleiben aus dem Meldungsfenster weg.
  if (AText = '') or not Assigned(FServices.Message) then
  begin
    Exit;
  end;
  FServices.Message(AText);
end;

function TAtlasMatrixService.ProjectName: string;
begin
  Result := ChangeFileExt(ExtractFileName(FProject), '');
end;

procedure TAtlasMatrixService.ShowProgress(ADone: Integer; const AName: string);
begin
  if Assigned(FServices.Progress) then
  begin
    FServices.Progress(ADone, Length(FRows), AName);
  end;
end;

/// <summary>Die Kombinationen aller Projekte der Gruppe (je Projekt nach build.matrix gewählt); AName = die
/// Gruppe.</summary>
function TAtlasMatrixService.GroupCombos(out AName: string): TArray<TAtlasMatrixCombo>;
var
  mProject: string;
  mCombo: TAtlasMatrixCombo;
begin
  Result := nil;
  AName := '';
  if not (Assigned(FServices.GroupProjects) and Assigned(FServices.Available)) then
  begin
    Exit;
  end;
  if Assigned(FServices.GroupFile) then
  begin
    AName := ChangeFileExt(ExtractFileName(FServices.GroupFile()), '');
  end;
  for mProject in FServices.GroupProjects() do
  begin
    for mCombo in TAtlasBuildMatrix.Select(FServices.Selection(), FServices.Available(mProject)) do
    begin
      Result := Result + [mCombo];
      Result[High(Result)].Project := mProject;
    end;
  end;
end;

/// <summary>Wählt Projekt und Kombinationen: die Gruppe (AProject = Name der Gruppe) oder das aktive Projekt.</summary>
function TAtlasMatrixService.Choose(AGroup: Boolean; out AProject: string;
  out ACombos: TArray<TAtlasMatrixCombo>): Boolean;
begin
  AProject := '';
  ACombos := nil;
  if AGroup then
  begin
    ACombos := GroupCombos(AProject);
    Result := Length(ACombos) > 0;
    Exit;
  end;
  if Assigned(FServices.ActiveProject) then
  begin
    AProject := FServices.ActiveProject();
  end;
  if (AProject <> '') and Assigned(FServices.Available) then
  begin
    ACombos := TAtlasBuildMatrix.Select(FServices.Selection(), FServices.Available(AProject));
  end;
  Result := AProject <> '';
end;

function TAtlasMatrixService.Refusal(AGroup: Boolean; out AProject: string;
  out ACombos: TArray<TAtlasMatrixCombo>): string;
begin
  Result := '';
  if FRunning then
  begin
    AProject := '';
    ACombos := nil;
    Result := TAtlasMatrixStrings.Text(TAtlasMatrixTextId.MsgRunning);
    Exit;
  end;
  if not Choose(AGroup, AProject, ACombos) then
  begin
    Result := TAtlasMatrixStrings.Text(TAtlasMatrixTextId.MsgNoProject);
  end
  else if Length(ACombos) = 0 then
  begin
    Result := TAtlasMatrixStrings.Text(TAtlasMatrixTextId.MsgNothingSelected);
  end
  else if Assigned(FServices.Busy) and FServices.Busy() then
  begin
    Result := TAtlasMatrixStrings.Text(TAtlasMatrixTextId.MsgBusy);
  end;
end;

function TAtlasMatrixService.Start: Boolean;
begin
  Result := Start(False);
end;

function TAtlasMatrixService.Start(AGroup: Boolean): Boolean;
var
  mReason: string;
  mCombos: TArray<TAtlasMatrixCombo>;
  mIndex: Integer;
begin
  mReason := Refusal(AGroup, FProject, mCombos);
  Result := mReason = '';
  if not Result then
  begin
    Say(mReason);
    Exit;
  end;
  SetLength(FRows, Length(mCombos));
  for mIndex := 0 to High(mCombos) do
  begin
    FRows[mIndex] := TAtlasBuildMatrix.NewRow(mCombos[mIndex]);
  end;
  FRunning := True;
  FCancelled := False;
  Say(TAtlasMatrixStrings.Fmt(TAtlasMatrixTextId.MsgStarted, [Length(FRows), ProjectName]));
  Next(0);
end;

procedure TAtlasMatrixService.Cancel;
begin
  if FRunning and not FCancelled then
  begin
    FCancelled := True;
    Say(TAtlasMatrixStrings.Text(TAtlasMatrixTextId.MsgCancelRequested));
  end;
end;

procedure TAtlasMatrixService.Next(AIndex: Integer);
var
  mIndex: Integer;
begin
  if FCancelled then
  begin
    for mIndex := AIndex to High(FRows) do
    begin
      FRows[mIndex].State := TAtlasMatrixState.Cancelled;
    end;
    Finish;
    Exit;
  end;
  if AIndex > High(FRows) then
  begin
    Finish;
    Exit;
  end;
  BuildRow(AIndex);
end;

function TAtlasMatrixService.DoneProc(AIndex: Integer): TAtlasBuildDoneProc;
var
  mAlive: TAtlasMatrixAlive;
  mKeep: IInterface;
begin
  mAlive := FAlive;
  mKeep := FAliveRef;
  Result :=
    procedure(const AReport: TAtlasBuildReport; const AError: string)
    begin
      // Der Dienst ist weg (Modul entladen): die späte Antwort gilt nichts mehr.
      if (mKeep = nil) or not mAlive.Alive then
      begin
        Exit;
      end;
      RowDone(AIndex, AReport, AError);
    end;
end;

procedure TAtlasMatrixService.BuildRow(AIndex: Integer);
var
  mReason, mProject: string;
begin
  FRows[AIndex].State := TAtlasMatrixState.Building;
  ShowProgress(AIndex, TAtlasBuildMatrix.Caption(FRows[AIndex].Combo));
  mReason := '';
  mProject := FRows[AIndex].Combo.Project;
  if mProject = '' then
  begin
    mProject := FProject;
  end;
  if not FServices.Build(mProject, FRows[AIndex].Combo, DoneProc(AIndex), mReason) then
  begin
    FRows[AIndex].State := TAtlasMatrixState.NotBuilt;
    FRows[AIndex].Reason := mReason;
    Next(AIndex + 1);
  end;
end;

procedure TAtlasMatrixService.RowDone(AIndex: Integer; const AReport: TAtlasBuildReport; const AError: string);
begin
  if (AIndex > High(FRows)) or (FRows[AIndex].State <> TAtlasMatrixState.Building) then
  begin
    Exit;
  end;
  if AError <> '' then
  begin
    FRows[AIndex].State := TAtlasMatrixState.NotBuilt;
    FRows[AIndex].Reason := AError;
  end
  else
  begin
    FRows[AIndex] := TAtlasBuildMatrix.Built(FRows[AIndex].Combo, AReport.Succeeded, AReport.DurationMs,
      AReport.Messages);
  end;
  Next(AIndex + 1);
end;

procedure TAtlasMatrixService.Finish;
var
  mCancelled: Boolean;
begin
  FRunning := False;
  mCancelled := FCancelled;
  FCancelled := False;
  TAtlasBuildMatrix.MarkOnlyHere(FRows);
  if Assigned(FServices.Progress) then
  begin
    FServices.Progress(0, 0, '');
  end;
  if mCancelled then
  begin
    Say(TAtlasMatrixStrings.Fmt(TAtlasMatrixTextId.MsgDoneCancelled, [TAtlasBuildMatrix.BuiltCount(FRows),
      Length(FRows), TAtlasBuildMatrix.SucceededCount(FRows), ProjectName]));
  end
  else
  begin
    Say(TAtlasMatrixStrings.Fmt(TAtlasMatrixTextId.MsgDone, [TAtlasBuildMatrix.SucceededCount(FRows), Length(FRows),
      ProjectName]));
  end;
  if Assigned(FServices.Finished) then
  begin
    FServices.Finished(Copy(FRows), mCancelled);
  end;
end;

end.
