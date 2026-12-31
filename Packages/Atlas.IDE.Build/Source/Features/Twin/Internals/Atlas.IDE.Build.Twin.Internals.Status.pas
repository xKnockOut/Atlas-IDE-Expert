/// <summary>Stand eines Laufs des Bau-Zwillings: Schritt, Zählung und Zeilen.</summary>
/// <remarks>
/// Stand eines Laufs des Bau-Zwillings (#2303) ohne VCL und Open Tools API: Der Ablauf
/// (Atlas.IDE.Build.Twin.Providers.Flow) meldet jeden Schritt hierher, Statusfeld und Fenster bekommen nach jeder
/// Änderung den ganzen Stand (TAtlasTwinRunState).
/// - Solange ein Ziel läuft, stehen seine Projekte aus dem Fortschritt des Servers in der Tabelle; das Ergebnis des
///   Ziels ersetzt sie. Ohne gemeldeten Fortschritt zählen nur die Ziele.
/// - Projekte zählen über alle Ziele: Die übrigen Ziele bauen dieselben Projekte wie das laufende.
/// - Zeilen nennen immer die Dateien des Originals, auch wenn aus einer Kopie gebaut wird.
/// - Bricht der Lauf ab, bleiben die fertigen Projekte stehen, die offenen gelten als abgebrochen.</remarks>
unit Atlas.IDE.Build.Twin.Internals.Status;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.Framework.MatrixRows.Contract,
  Atlas.IDE.Build.Twin.Contract.Run,
  Atlas.IDE.Build.Twin.Contract;

type
  /// <summary>Sammelt die Schritte eines Laufs zu seinem Stand.</summary>
  TAtlasTwinStatus = class
  private
    /// <summary>Uhr; in Tests eine gestellte.</summary>
    FClock: TFunc<TDateTime>;
    /// <summary>Empfänger jedes neuen Stands.</summary>
    FChanged: TAtlasTwinChanged;
    /// <summary>Aktueller Stand.</summary>
    FState: TAtlasTwinRunState;
    /// <summary>Woraus der Lauf baut.</summary>
    FPrepared: TAtlasTwinPrepared;
    /// <summary>Zeilen der fertigen Ziele und Testläufe.</summary>
    FClosed: TArray<TAtlasMatrixRow>;
    /// <summary>Zeilen des laufenden Ziels bzw. Testlaufs.</summary>
    FOpen: TArray<TAtlasMatrixRow>;
    /// <summary>Fertige Ziele.</summary>
    FClosedTargets: Integer;
    /// <summary>Projekte je Ziel; 0, solange keins bekannt ist.</summary>
    FPerTarget: Integer;
    /// <summary>Zeit der Uhr.</summary>
    function Time: TDateTime;
    /// <summary>Beginnt den Schritt APhase; die Zeit läuft weiter, wenn es derselbe Schritt ist.</summary>
    procedure Step(APhase: TAtlasTwinPhase; const AName: string);
    /// <summary>Beginnt den Schritt APhase des Ziels AIndex (ab 0) mit dem Namen AName.</summary>
    procedure EnterTarget(APhase: TAtlasTwinPhase; AIndex: Integer; const AName: string);
    /// <summary>Zählt Projekte und Zeilen neu und meldet den Stand.</summary>
    procedure Notify;
    /// <summary>ARows mit Projekten und Dateien des Originals.</summary>
    function Originals(const ARows: TArray<TAtlasMatrixRow>): TArray<TAtlasMatrixRow>;
    /// <summary>Schließt das laufende Ziel mit den Zeilen ARows ab.</summary>
    procedure CloseTarget(const ARows: TArray<TAtlasMatrixRow>);
    /// <summary>Schließt den laufenden Testlauf mit den Zeilen ARows ab.</summary>
    procedure CloseTests(const ARows: TArray<TAtlasMatrixRow>);
    /// <summary>Offene Zeilen, in denen Laufendes und Wartendes den Zustand AState mit AReason hat.</summary>
    function Ended(AState: TAtlasMatrixState; const AReason: string): TArray<TAtlasMatrixRow>;
  public
    /// <summary>AClock: Uhr (nil = Now); AChanged hört jede Änderung (nil = niemand).</summary>
    constructor Create(const AClock: TFunc<TDateTime>; const AChanged: TAtlasTwinChanged);
    /// <summary>Der Lauf startet nicht (AReason); das letzte Ergebnis bleibt stehen.</summary>
    procedure Refuse(const AReason: string);
    /// <summary>Neuer Lauf für AProject über ATargets Ziele; zuerst wird der Arbeitsstand kopiert.</summary>
    procedure BeginRun(const AProject: string; ATargets: Integer);
    /// <summary>Ein anderer Lauf benutzt die Kopie; der Lauf wartet, bis sie frei ist. False, wenn er es schon tat.
    /// </summary>
    function WaitForCopy: Boolean;
    /// <summary>Woraus der Lauf baut.</summary>
    procedure TakePrepared(const APrepared: TAtlasTwinPrepared);
    /// <summary>Das Ziel AIndex (ab 0) mit dem Namen AName beginnt.</summary>
    procedure BeginTarget(AIndex: Integer; const AName: string);
    /// <summary>Das Ziel AIndex (ab 0) mit dem Namen AName ist an der Reihe, wartet aber auf den eigenen Build.
    /// </summary>
    procedure WaitForTarget(AIndex: Integer; const AName: string);
    /// <summary>Weg AWay, den der Server gemeldet hat; Unknown ändert nichts.</summary>
    procedure TakeWay(AWay: TAtlasTwinWay);
    /// <summary>Fortschritt des laufenden Ziels; ohne Zeilen ändert sich nichts.</summary>
    procedure TakeProgress(const ARows: TArray<TAtlasMatrixRow>);
    /// <summary>Ergebnis des laufenden Ziels.</summary>
    procedure TakeTarget(const ARows: TArray<TAtlasMatrixRow>);
    /// <summary>Das laufende Ziel bzw. sein Testlauf lieferte kein Ergebnis (AReason); was fertig war, bleibt
    /// stehen.</summary>
    procedure TakeFailure(const AReason: string);
    /// <summary>Die Tests des Programms, das ABuilt gebaut hat, beginnen.</summary>
    procedure BeginTests(const ABuilt: TAtlasMatrixRow);
    /// <summary>Ergebnis des laufenden Testlaufs.</summary>
    procedure TakeTests(const ARow: TAtlasMatrixRow);
    /// <summary>Der Lauf ist zu Ende.</summary>
    procedure Finish(ACancelled: Boolean);
    /// <summary>Läuft der Zwilling?</summary>
    function Running: Boolean;
    /// <summary>Zeilen der Projekte ohne die Testläufe.</summary>
    function ProjectRows: TArray<TAtlasMatrixRow>;
    /// <summary>Stand des laufenden bzw. letzten Laufs.</summary>
    property State: TAtlasTwinRunState read FState;
    /// <summary>Woraus der laufende bzw. letzte Lauf baut.</summary>
    property Prepared: TAtlasTwinPrepared read FPrepared;
  end;

implementation

uses
  Atlas.IDE.Build.Framework.Projects.Names,
  Atlas.IDE.Build.Twin.Internals.CopyFiles;

/// <summary>Ist die Zeile ARow noch ohne Ergebnis?</summary>
function IsOpen(const ARow: TAtlasMatrixRow): Boolean;
begin
  Result := ARow.State in [TAtlasMatrixState.Pending, TAtlasMatrixState.Building];
end;

{ TAtlasTwinStatus }

constructor TAtlasTwinStatus.Create(const AClock: TFunc<TDateTime>; const AChanged: TAtlasTwinChanged);
begin
  inherited Create;
  FClock := AClock;
  FChanged := AChanged;
end;

function TAtlasTwinStatus.Time: TDateTime;
begin
  if Assigned(FClock) then
  begin
    Result := FClock();
  end
  else
  begin
    Result := Now;
  end;
end;

procedure TAtlasTwinStatus.Step(APhase: TAtlasTwinPhase; const AName: string);
begin
  if (FState.Phase <> APhase) or (FState.Step <> AName) then
  begin
    FState.StepStartedAt := Time;
  end;
  FState.Phase := APhase;
  FState.Step := AName;
end;

procedure TAtlasTwinStatus.Notify;
var
  mRow: TAtlasMatrixRow;
  mOpenTargets: Integer;
begin
  FState.Rows := FClosed + FOpen;
  FState.Done := 0;
  FState.Total := 0;
  for mRow in FState.Rows do
  begin
    if not mRow.IsTestRun then
    begin
      Inc(FState.Total);
      Inc(FState.Done, Ord(not IsOpen(mRow)));
    end;
  end;
  mOpenTargets := FState.Targets - FClosedTargets;
  if Length(FOpen) > 0 then
  begin
    mOpenTargets := mOpenTargets - Ord(not FOpen[0].IsTestRun);
  end;
  Inc(FState.Total, mOpenTargets * FPerTarget);
  if Assigned(FChanged) then
  begin
    FChanged(FState);
  end;
end;

function TAtlasTwinStatus.Originals(const ARows: TArray<TAtlasMatrixRow>): TArray<TAtlasMatrixRow>;
var
  mRow, mIndex: Integer;
begin
  Result := Copy(ARows);
  if FPrepared.Root = '' then
  begin
    Exit;
  end;
  for mRow := 0 to High(Result) do
  begin
    Result[mRow].Combo.Project := TAtlasTwinSnapshot.Moved(Result[mRow].Combo.Project, FPrepared.Copy,
      FPrepared.Root);
    // Der Aufrufer behält seine Meldungen: Das Array im Record wäre sonst geteilt.
    Result[mRow].Messages := Copy(Result[mRow].Messages);
    for mIndex := 0 to High(Result[mRow].Messages) do
    begin
      Result[mRow].Messages[mIndex].FileName := TAtlasTwinSnapshot.Moved(Result[mRow].Messages[mIndex].FileName,
        FPrepared.Copy, FPrepared.Root);
    end;
  end;
end;

procedure TAtlasTwinStatus.Refuse(const AReason: string);
begin
  FState.Error := AReason;
  Notify;
end;

procedure TAtlasTwinStatus.BeginRun(const AProject: string; ATargets: Integer);
begin
  FState := Default(TAtlasTwinRunState);
  FPrepared := Default(TAtlasTwinPrepared);
  FClosed := nil;
  FOpen := nil;
  FClosedTargets := 0;
  FPerTarget := 0;
  FState.Project := AProject;
  FState.Targets := ATargets;
  FState.StartedAt := Time;
  Step(TAtlasTwinPhase.Copying, '');
  Notify;
end;

function TAtlasTwinStatus.WaitForCopy: Boolean;
begin
  Result := FState.Phase <> TAtlasTwinPhase.CopyInUse;
  if Result then
  begin
    Step(TAtlasTwinPhase.CopyInUse, '');
    Notify;
  end;
end;

procedure TAtlasTwinStatus.TakePrepared(const APrepared: TAtlasTwinPrepared);
begin
  FPrepared := APrepared;
  FState.Revision := APrepared.Revision;
  FState.Changed := APrepared.Changed;
  FState.Unsaved := APrepared.Unsaved;
end;

procedure TAtlasTwinStatus.EnterTarget(APhase: TAtlasTwinPhase; AIndex: Integer; const AName: string);
begin
  FState.Target := AIndex + 1;
  FState.StepTarget := AName;
  Step(APhase, '');
  Notify;
end;

procedure TAtlasTwinStatus.BeginTarget(AIndex: Integer; const AName: string);
begin
  EnterTarget(TAtlasTwinPhase.Target, AIndex, AName);
end;

procedure TAtlasTwinStatus.WaitForTarget(AIndex: Integer; const AName: string);
begin
  EnterTarget(TAtlasTwinPhase.Waiting, AIndex, AName);
end;

procedure TAtlasTwinStatus.TakeWay(AWay: TAtlasTwinWay);
begin
  if (AWay <> TAtlasTwinWay.Unknown) and (AWay <> FState.Way) then
  begin
    FState.Way := AWay;
    Notify;
  end;
end;

procedure TAtlasTwinStatus.TakeProgress(const ARows: TArray<TAtlasMatrixRow>);
var
  mRow: TAtlasMatrixRow;
begin
  if Length(ARows) = 0 then
  begin
    Exit;
  end;
  FOpen := Originals(ARows);
  FPerTarget := Length(ARows);
  for mRow in FOpen do
  begin
    if mRow.State = TAtlasMatrixState.Building then
    begin
      Step(TAtlasTwinPhase.Project, TAtlasBuildProjects.Title(mRow.Combo.Project));
    end;
  end;
  Notify;
end;

procedure TAtlasTwinStatus.CloseTarget(const ARows: TArray<TAtlasMatrixRow>);
begin
  FClosed := FClosed + ARows;
  FOpen := nil;
  Inc(FClosedTargets);
  if Length(ARows) > 0 then
  begin
    FPerTarget := Length(ARows);
  end;
  Notify;
end;

procedure TAtlasTwinStatus.TakeTarget(const ARows: TArray<TAtlasMatrixRow>);
begin
  CloseTarget(Originals(ARows));
end;

function TAtlasTwinStatus.Ended(AState: TAtlasMatrixState; const AReason: string): TArray<TAtlasMatrixRow>;
var
  mIndex: Integer;
begin
  Result := Copy(FOpen);
  for mIndex := 0 to High(Result) do
  begin
    if IsOpen(Result[mIndex]) then
    begin
      Result[mIndex].State := AState;
      Result[mIndex].Reason := AReason;
    end;
  end;
end;

procedure TAtlasTwinStatus.TakeFailure(const AReason: string);
var
  mRows: TArray<TAtlasMatrixRow>;
begin
  FState.Error := AReason;
  mRows := Ended(TAtlasMatrixState.NotBuilt, AReason);
  if FState.Phase = TAtlasTwinPhase.Tests then
  begin
    CloseTests(mRows);
  end
  else
  begin
    CloseTarget(mRows);
  end;
end;

procedure TAtlasTwinStatus.CloseTests(const ARows: TArray<TAtlasMatrixRow>);
begin
  // Das Ziel des Testlaufs ist schon gezählt.
  FClosed := FClosed + ARows;
  FOpen := nil;
  Notify;
end;

procedure TAtlasTwinStatus.BeginTests(const ABuilt: TAtlasMatrixRow);
var
  mRow: TAtlasMatrixRow;
begin
  mRow := Default(TAtlasMatrixRow);
  mRow.Combo := ABuilt.Combo;
  mRow.State := TAtlasMatrixState.Building;
  mRow.IsTestRun := True;
  FOpen := nil;
  SetLength(FOpen, 1);
  FOpen[0] := mRow;
  FOpen := Originals(FOpen);
  Step(TAtlasTwinPhase.Tests, TAtlasBuildProjects.Title(ABuilt.Combo.Project));
  Notify;
end;

procedure TAtlasTwinStatus.TakeTests(const ARow: TAtlasMatrixRow);
var
  mRows: TArray<TAtlasMatrixRow>;
begin
  SetLength(mRows, 1);
  mRows[0] := ARow;
  CloseTests(Originals(mRows));
end;

procedure TAtlasTwinStatus.Finish(ACancelled: Boolean);
begin
  FClosed := FClosed + Ended(TAtlasMatrixState.Cancelled, '');
  FOpen := nil;
  // Was nicht mehr läuft, zählt nicht mehr mit.
  FClosedTargets := FState.Targets;
  FState.Cancelled := ACancelled;
  FState.FinishedAt := Time;
  Step(TAtlasTwinPhase.Idle, '');
  Notify;
end;

function TAtlasTwinStatus.Running: Boolean;
begin
  Result := FState.Phase <> TAtlasTwinPhase.Idle;
end;

function TAtlasTwinStatus.ProjectRows: TArray<TAtlasMatrixRow>;
var
  mRow: TAtlasMatrixRow;
begin
  Result := nil;
  for mRow in FState.Rows do
  begin
    if not mRow.IsTestRun then
    begin
      Result := Result + [mRow];
    end;
  end;
end;

end.
