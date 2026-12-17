/// <summary>Ablauf des Bau-Zwillings ohne VCL, Open Tools API und Prozesse.</summary>
/// <remarks>
/// Ablauf des Bau-Zwillings (#2303), ohne VCL, Open Tools API und Prozesse (alles über Atlas.IDE.Build.Twin.Contract):
/// - Start ruft das Skript Tools/Build-Ide.ps1 je Ziel (build.twin.targets, Plattform/Konfiguration; ohne Eintrag ein
///   Aufruf mit den Werten der Bau-IDE) nacheinander; das Skript baut die Gruppe Projekt für Projekt in einer zweiten
///   IDE im eigenen Registry-Profil und antwortet mit JSON.
/// - Läuft in der eigenen IDE ein Build, startet der Zwilling nicht (nie zwei Bauten gleichzeitig).
/// - Cancel beendet den Prozess samt Bau-IDE; die übrigen Ziele stehen dann nicht in der Tabelle.
/// - Wird der Dienst freigegeben, während der Prozess läuft, wird dessen spätere Antwort verworfen.
/// - Retrigger (Auslöser commit/idle, Atlas.IDE.Build.Twin.Hosting.Auto) startet einen automatischen Lauf; läuft schon
///   einer, wird er abgebrochen und danach vom ersten Ziel an neu begonnen, ohne Ergebnis des abgebrochenen Laufs.
/// </remarks>
unit Atlas.IDE.Build.Twin.Hosting.Service;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract.Matrix,
  Atlas.Plugin.Build.Twin,
  Atlas.IDE.Build.Twin.Contract;

type
  /// <summary>Marke: Der Dienst setzt sie beim Freigeben, eine späte Antwort sieht sie.</summary>
  TAtlasTwinAlive = class(TInterfacedObject)
  private
    FAlive: Boolean;
  public
    /// <summary>Lebt der Dienst noch?</summary>
    property Alive: Boolean read FAlive write FAlive;
  end;

  TAtlasTwinService = class
  private
    FServices: TAtlasTwinServices;
    FAlive: TAtlasTwinAlive;
    FAliveRef: IInterface;
    FRows: TArray<TAtlasMatrixRow>;
    FTargets: TArray<TAtlasTwinTarget>;
    FProject: string;
    FScript: string;
    FRunning: Boolean;
    FCancelled: Boolean;
    FAutomatic: Boolean;
    FRestart: Boolean;
    /// <summary>Grund, warum der Zwilling nicht starten kann; '' wenn er kann. Merkt Projekt und Skript.</summary>
    function Refusal: string;
    /// <summary>Startet einen Lauf über alle Ziele (AAutomatic: vom Auslöser); False, wenn er nicht startet.</summary>
    function StartRun(AAutomatic: Boolean): Boolean;
    /// <summary>Bricht den Lauf ab und beendet den Prozess.</summary>
    procedure RequestStop;
    /// <summary>Rückruf für das Ende des Ziels AIndex; wirkungslos, wenn der Dienst schon frei ist.</summary>
    function DoneProc(AIndex: Integer): TAtlasTwinDone;
    /// <summary>Startet das Ziel AIndex oder beendet den Lauf, wenn keins mehr übrig oder abgebrochen ist.</summary>
    procedure Next(AIndex: Integer);
    /// <summary>Startet das Skript für das Ziel AIndex.</summary>
    procedure RunTarget(AIndex: Integer);
    /// <summary>Das Ziel AIndex ist fertig: Antwort AOutput auswerten (AError: Fehler des Prozesses), dann
    /// weiter.</summary>
    procedure TargetDone(AIndex: Integer; const AOutput, AError: string);
    /// <summary>Beendet den Lauf; ein vorgemerkter Neustart startet sofort.</summary>
    procedure Finish;
    /// <summary>Gibt AText an die Meldungen weiter.</summary>
    procedure Say(const AText: string);
    /// <summary>Name des Projekts ohne Pfad und Endung.</summary>
    function ProjectName: string;
  public
    /// <summary>Merkt die Dienste AServices.</summary>
    constructor Create(const AServices: TAtlasTwinServices);
    destructor Destroy; override;
    /// <summary>Lauf beginnen; False mit einer Meldung, wenn nichts zu bauen ist oder schon etwas läuft.</summary>
    function Start: Boolean;
    /// <summary>Prozess samt Bau-IDE beenden (nichts, wenn nichts läuft).</summary>
    procedure Cancel;
    /// <summary>Läuft der Zwilling?</summary>
    function Running: Boolean;
    /// <summary>Zeilen der Tabelle aus dem letzten Lauf.</summary>
    function Rows: TArray<TAtlasMatrixRow>;
    /// <summary>Automatischer Auslöser: Lauf beginnen; läuft schon einer, ihn abbrechen und danach neu beginnen.
    /// </summary>
    procedure Retrigger;
    /// <summary>Der laufende bzw. letzte Lauf kam von einem Auslöser, nicht vom Befehl.</summary>
    function Automatic: Boolean;
  end;

implementation

uses
  Atlas.Plugin.Build.Matrix,
  Atlas.IDE.Build.Twin.Hosting.Texts;

const
  cMode = 'make';


{ TAtlasTwinService }

constructor TAtlasTwinService.Create(const AServices: TAtlasTwinServices);
begin
  inherited Create;
  FServices := AServices;
  FAlive := TAtlasTwinAlive.Create;
  FAlive.Alive := True;
  FAliveRef := FAlive;
end;

destructor TAtlasTwinService.Destroy;
begin
  FAlive.Alive := False;
  if FRunning and Assigned(FServices.Stop) then
  begin
    FServices.Stop();
  end;
  inherited Destroy;
end;

function TAtlasTwinService.Running: Boolean;
begin
  Result := FRunning;
end;

function TAtlasTwinService.Rows: TArray<TAtlasMatrixRow>;
begin
  Result := Copy(FRows);
end;

procedure TAtlasTwinService.Say(const AText: string);
var
  mSink: TProc<string>;
begin
  mSink := FServices.Message;
  if (AText = '') or not Assigned(mSink) then
  begin
    Exit;
  end;
  mSink(AText);
end;

function TAtlasTwinService.ProjectName: string;
begin
  Result := ChangeFileExt(ExtractFileName(FProject), '');
end;

function TAtlasTwinService.Refusal: string;
begin
  Result := '';
  FProject := '';
  FScript := '';
  if FRunning then
  begin
    Result := TAtlasTwinStrings.Text(TAtlasTwinTextId.MsgRunning);
    Exit;
  end;
  if Assigned(FServices.Project) then
  begin
    FProject := FServices.Project();
  end;
  if Assigned(FServices.Script) then
  begin
    FScript := FServices.Script();
  end;
  if FProject = '' then
  begin
    Result := TAtlasTwinStrings.Text(TAtlasTwinTextId.MsgNoProject);
  end
  else if FScript = '' then
  begin
    Result := TAtlasTwinStrings.Text(TAtlasTwinTextId.MsgNoScript);
  end
  else if Assigned(FServices.Busy) and FServices.Busy() then
  begin
    Result := TAtlasTwinStrings.Text(TAtlasTwinTextId.MsgBusy);
  end;
end;

function TAtlasTwinService.Automatic: Boolean;
begin
  Result := FAutomatic;
end;

function TAtlasTwinService.Start: Boolean;
begin
  Result := StartRun(False);
end;

procedure TAtlasTwinService.Retrigger;
begin
  if not FRunning then
  begin
    StartRun(True);
    Exit;
  end;
  Say(TAtlasTwinStrings.Text(TAtlasTwinTextId.MsgRestart));
  RequestStop;
  FRestart := True;
end;

function TAtlasTwinService.StartRun(AAutomatic: Boolean): Boolean;
var
  mReason: string;
begin
  mReason := Refusal;
  Result := mReason = '';
  if not Result then
  begin
    Say(mReason);
    Exit;
  end;
  FTargets := TAtlasBuildTwin.ParseTargets(FServices.Targets());
  if Length(FTargets) = 0 then
  begin
    SetLength(FTargets, 1);
    FTargets[0] := Default(TAtlasTwinTarget);
  end;
  FRows := nil;
  FRunning := True;
  FCancelled := False;
  FAutomatic := AAutomatic;
  Say(TAtlasTwinStrings.Fmt(TAtlasTwinTextId.MsgStarted, [ProjectName, Length(FTargets)]));
  Next(0);
end;

procedure TAtlasTwinService.Cancel;
begin
  FRestart := False;
  if FRunning and not FCancelled then
  begin
    Say(TAtlasTwinStrings.Text(TAtlasTwinTextId.MsgCancelRequested));
    RequestStop;
  end;
end;

procedure TAtlasTwinService.RequestStop;
begin
  if FCancelled then
  begin
    Exit;
  end;
  FCancelled := True;
  if Assigned(FServices.Stop) then
  begin
    FServices.Stop();
  end;
end;

procedure TAtlasTwinService.Next(AIndex: Integer);
begin
  if FCancelled or (AIndex > High(FTargets)) then
  begin
    Finish;
    Exit;
  end;
  RunTarget(AIndex);
end;

function TAtlasTwinService.DoneProc(AIndex: Integer): TAtlasTwinDone;
var
  mAlive: TAtlasTwinAlive;
  mKeep: IInterface;
begin
  mAlive := FAlive;
  mKeep := FAliveRef;
  Result :=
    procedure(const AOutput: string; AExitCode: Integer; const AError: string)
    begin
      // Der Dienst ist weg (Modul entladen): die späte Antwort gilt nichts mehr.
      if (mKeep = nil) or not mAlive.Alive then
      begin
        Exit;
      end;
      TargetDone(AIndex, AOutput, AError);
    end;
end;

procedure TAtlasTwinService.RunTarget(AIndex: Integer);
var
  mReason: string;
begin
  if Assigned(FServices.Progress) then
  begin
    FServices.Progress(AIndex, Length(FTargets), TAtlasBuildTwin.TargetName(FTargets[AIndex]));
  end;
  mReason := '';
  if not FServices.Run(TAtlasBuildTwin.Arguments(FScript, FProject, FTargets[AIndex], cMode), DoneProc(AIndex),
    mReason) then
  begin
    Say(TAtlasTwinStrings.Fmt(TAtlasTwinTextId.MsgStartFailed, [mReason]));
    FCancelled := True;
    Finish;
  end;
end;

procedure TAtlasTwinService.TargetDone(AIndex: Integer; const AOutput, AError: string);
var
  mRows: TArray<TAtlasMatrixRow>;
  mError: string;
begin
  if not FRunning then
  begin
    Exit;
  end;
  if FCancelled then
  begin
    Finish;
    Exit;
  end;
  mError := AError;
  if (mError <> '') or not TAtlasBuildTwin.ParseResult(AOutput, FTargets[AIndex], mRows, mError) then
  begin
    Say(TAtlasTwinStrings.Fmt(TAtlasTwinTextId.MsgBadResult, [mError]));
  end
  else
  begin
    FRows := FRows + mRows;
  end;
  Next(AIndex + 1);
end;

procedure TAtlasTwinService.Finish;
var
  mCancelled: Boolean;
begin
  FRunning := False;
  mCancelled := FCancelled;
  FCancelled := False;
  if FRestart then
  begin
    // Neuer Stand während des Laufs: dessen Teilergebnis gilt nicht, der neue Lauf beginnt vom ersten Ziel an.
    FRestart := False;
    StartRun(True);
    Exit;
  end;
  if Assigned(FServices.Progress) then
  begin
    FServices.Progress(0, 0, '');
  end;
  if mCancelled then
  begin
    Say(TAtlasTwinStrings.Fmt(TAtlasTwinTextId.MsgDoneCancelled, [TAtlasBuildMatrix.BuiltCount(FRows), Length(FRows),
      TAtlasBuildMatrix.SucceededCount(FRows), ProjectName]));
  end
  else
  begin
    Say(TAtlasTwinStrings.Fmt(TAtlasTwinTextId.MsgDone, [TAtlasBuildMatrix.SucceededCount(FRows), Length(FRows),
      ProjectName]));
  end;
  if Assigned(FServices.Finished) and (Length(FRows) > 0) then
  begin
    FServices.Finished(Copy(FRows), mCancelled);
  end;
end;

end.
