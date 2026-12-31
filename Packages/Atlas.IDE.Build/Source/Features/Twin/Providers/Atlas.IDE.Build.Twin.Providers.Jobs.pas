/// <summary>Bau-Zwilling: was im Hintergrund läuft, die Kopie des Arbeitsstands und die Tests nach dem Bau.
/// </summary>
/// <remarks>
/// Hintergrundarbeit des Bau-Zwillings (#2303), ohne VCL und Open Tools API; von Kopie und Tests läuft immer nur eins,
/// und Cancel bricht es ab.
/// Kopie des Arbeitsstands: Im Hauptthread kommt, was nur die IDE kennt (IAtlasTwinBuffers), den Rest erledigt
/// Atlas.IDE.Build.Twin.Internals.Snapshot im Hintergrund.
/// - Einstellung build.twin.snapshot aus: Der Zwilling baut den gespeicherten Stand im Arbeitsordner.
/// - Projektdateien (.dproj, .groupproj) haben keinen Puffer; ungespeicherte Änderungen daran nennt eine Zeile im
///   Meldungsfenster.
/// Tests nach dem Bau: Atlas.IDE.Build.Twin.Internals.TestRun startet das gebaute Testprogramm und liest seinen
/// Bericht. Nur im Hauptthread aufrufen.</remarks>
unit Atlas.IDE.Build.Twin.Providers.Jobs;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.Framework.MatrixRows.Contract,
  Atlas.IDE.Build.Twin.Contract,
  Atlas.IDE.Build.Twin.Contract.Jobs,
  Atlas.IDE.Build.Twin.Internals.Snapshot;

type
  /// <summary>Kopie des Arbeitsstands und Tests im Hintergrund.</summary>
  TAtlasTwinJobs = class(TInterfacedObject, IAtlasTwinJobs)
  private type
    /// <summary>Zähler der Aufträge; ein laufender endet, sobald er weiterzählt. Aufträge halten ihn selbst, weil ein
    /// Thread die Freigabe des Anbieters überleben kann.</summary>
    TRounds = class(TInterfacedObject)
    private
      /// <summary>Nummer des jüngsten Auftrags.</summary>
      FCurrent: Integer;
    end;
  private
    /// <summary>Was die Arbeit von außen braucht.</summary>
    FHost: TAtlasTwinJobsHost;
    /// <summary>Zähler der Aufträge.</summary>
    FRounds: TRounds;
    /// <summary>Hält FRounds am Leben.</summary>
    FRoundsRef: IInterface;
    /// <summary>Beginnt einen Auftrag und liefert seine Abbruchfrage; der vorige endet.</summary>
    function BeginRound: TFunc<Boolean>;
    /// <summary>Auftrag für AProject mit dem Stand der IDE von jetzt; ACancelled = Abbruchfrage.</summary>
    function RequestOf(const AProject: string; const ACancelled: TFunc<Boolean>): TAtlasTwinSnapshotRequest;
  public
    /// <summary>Merkt die Dienste AHost.</summary>
    constructor Create(const AHost: TAtlasTwinJobsHost);
    /// <summary>Bricht laufende Arbeit ab.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Prepare(const AProject: string; const ADone: TAtlasTwinPreparedProc);
    /// <inheritdoc/>
    procedure RunTests(const ABuilt: TAtlasMatrixRow; const ADone: TAtlasTwinTested);
    /// <inheritdoc/>
    procedure Cancel;
  end;

implementation

uses
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Build.Twin.Internals.TestRun,
  Atlas.IDE.Build.Twin.Internals.Texts;

/// <summary>Gibt APrepared an ADone. Gelang die Kopie, nennt vorher je eine Zeile an AMessage die ungespeicherten
/// Projekte AUnsaved; ein Lauf, der noch auf die Kopie wartet, wiederholte sie sonst bei jedem Versuch.</summary>
procedure Deliver(const APrepared: TAtlasTwinPrepared; const AUnsaved: TArray<string>;
  const AMessage: TProc<string>; const ADone: TAtlasTwinPreparedProc);
var
  mFile: string;
begin
  if APrepared.Error = '' then
  begin
    for mFile in AUnsaved do
    begin
      AMessage(TAtlasTwinStrings.Fmt(TAtlasTwinTextId.MsgProjectUnsaved, [ExtractFileName(mFile)]));
    end;
  end;
  ADone(APrepared);
end;

/// <summary>AOpen mit der Abbruchfrage ACancelled; eigene Routine, damit der Auftrag sich nicht selbst festhält.
/// </summary>
function OpenerWith(const AOpen: TAtlasTwinOpenCopy;
  const ACancelled: TFunc<Boolean>): TFunc<string, IAtlasVersionControl>;
begin
  Result :=
    function(AFolder: string): IAtlasVersionControl
    begin
      Result := AOpen(AFolder, ACancelled);
    end;
end;

{ TAtlasTwinJobs }

constructor TAtlasTwinJobs.Create(const AHost: TAtlasTwinJobsHost);
begin
  inherited Create;
  FHost := AHost;
  FRounds := TRounds.Create;
  FRoundsRef := FRounds;
end;

destructor TAtlasTwinJobs.Destroy;
begin
  Cancel;
  inherited Destroy;
end;

procedure TAtlasTwinJobs.Cancel;
begin
  Inc(FRounds.FCurrent);
end;

function TAtlasTwinJobs.BeginRound: TFunc<Boolean>;
var
  mRounds: TRounds;
  mKeep: IInterface;
  mRound: Integer;
begin
  Inc(FRounds.FCurrent);
  mRounds := FRounds;
  mKeep := FRoundsRef;
  mRound := FRounds.FCurrent;
  Result :=
    function: Boolean
    begin
      // mKeep hält den Zähler, auch wenn der Anbieter inzwischen freigegeben ist.
      Result := (mKeep = nil) or (mRounds.FCurrent <> mRound);
    end;
end;

function TAtlasTwinJobs.RequestOf(const AProject: string;
  const ACancelled: TFunc<Boolean>): TAtlasTwinSnapshotRequest;
begin
  Result := Default(TAtlasTwinSnapshotRequest);
  Result.Project := AProject;
  Result.Base := FHost.CopiesFolder;
  Result.Buffers := FHost.Buffers.Unsaved;
  Result.Cancelled := ACancelled;
  Result.Open := OpenerWith(FHost.OpenCopy, ACancelled);
end;

procedure TAtlasTwinJobs.Prepare(const AProject: string; const ADone: TAtlasTwinPreparedProc);
var
  mRequest: TAtlasTwinSnapshotRequest;
  mPrepared: TAtlasTwinPrepared;
  mUnsaved: TArray<string>;
  mMessage: TProc<string>;
  mCancelled: TFunc<Boolean>;
begin
  mCancelled := BeginRound();
  mPrepared := Default(TAtlasTwinPrepared);
  if not FHost.Snapshot() then
  begin
    mPrepared.Project := AProject;
    ADone(mPrepared);
    Exit;
  end;
  mUnsaved := FHost.Buffers.UnsavedProjects;
  mRequest := RequestOf(AProject, mCancelled);
  mMessage := FHost.Message;
  // Gilt, wenn der Auftrag nicht anläuft oder mit einer Ausnahme endet.
  mPrepared.Error := TAtlasTwinStrings.Text(TAtlasTwinTextId.MsgSnapshotAborted);
  if not FHost.Background(
    procedure
    begin
      mPrepared := TAtlasTwinPreparation.Prepare(mRequest);
    end,
    procedure
    begin
      Deliver(mPrepared, mUnsaved, mMessage, ADone);
    end) then
  begin
    ADone(mPrepared);
  end;
end;

procedure TAtlasTwinJobs.RunTests(const ABuilt: TAtlasMatrixRow; const ADone: TAtlasTwinTested);
var
  mBuilt, mRow: TAtlasMatrixRow;
  mRunner: IAtlasVcsRunner;
begin
  mBuilt := ABuilt;
  // Gilt, wenn der Auftrag nicht anläuft oder mit einer Ausnahme endet.
  mRow := TAtlasTwinTestProgram.Stopped(ABuilt);
  mRunner := FHost.NewRunner(BeginRound());
  if not FHost.Background(
    procedure
    begin
      mRow := TAtlasTwinTestProgram.Run(mRunner, mBuilt);
    end,
    procedure
    begin
      ADone(mRow);
    end) then
  begin
    ADone(mRow);
  end;
end;

end.
