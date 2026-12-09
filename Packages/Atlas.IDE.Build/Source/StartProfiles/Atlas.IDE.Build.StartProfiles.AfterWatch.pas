unit Atlas.IDE.Build.StartProfiles.AfterWatch;

// Aufgabe nach dem Ende des Programms (#2300, Feld "after" eines Startprofils), Entscheidung ohne IDE:
// - Arm merkt sich, welches Programm der Start erzeugt und welche Prozesse davon vorher schon liefen.
// - Poll (im Takt der Shell, solange etwas wartet) fragt die Prozesse des Programms: Taucht ein neuer auf, läuft das
//   Programm; sind alle neuen verschwunden, ist es beendet und die Aufgabe wird gemeldet, genau einmal. Das gilt
//   mit und ohne Debugger: Beendet der Debugger das Programm, verschwindet auch der Prozess.
// - Erscheint nach dem Start nie ein Prozess (Compile scheitert, Projekt ist eine DLL), gibt Poll nach
//   cAppearMs auf, ohne etwas zu melden. Solange die IDE übersetzt (Busy), zählt die Zeit nicht.
// - Wartet für dieselbe Aufgabe und dasselbe Programm schon ein Eintrag, bleibt es bei diesem; sonst liefe die
//   Aufgabe bei einem zweiten Start doppelt.
// Nur im Hauptthread.

{$SCOPEDENUMS ON}

interface

uses
  System.SysUtils;

type
  /// <summary>Kennungen der laufenden Prozesse des Programms AProgram (Dateiname ohne Pfad); leer ohne.</summary>
  TAtlasStartAfterPids = reference to function(const AProgram: string): TArray<Cardinal>;
  /// <summary>Das Programm ist beendet: Aufgabe ATask von AProject soll laufen (AProfile: Startprofil).</summary>
  TAtlasStartAfterEnded = reference to procedure(const AProject, AProfile, ATask, AProgram: string);

  /// <summary>Was der Wächter von der IDE braucht; setzt die Shell.</summary>
  TAtlasStartAfterHost = record
    Pids: TAtlasStartAfterPids;
    /// <summary>Übersetzt die IDE gerade?</summary>
    Busy: TFunc<Boolean>;
    /// <summary>Millisekunden, steigend; ohne Angabe der Tickzähler (TAtlasTicks).</summary>
    Clock: TFunc<UInt64>;
    Ended: TAtlasStartAfterEnded;
  end;

  TAtlasStartAfterWatch = class
  public const
    /// <summary>So lange wartet der Wächter nach dem Start (ohne Übersetzen) auf den Prozess.</summary>
    cAppearMs = 60000;
  private type
    /// <summary>Stand eines Eintrags nach einer Prüfung: wartet weiter, Programm beendet oder aufgegeben.</summary>
    TState = (Waiting, Ended, GaveUp);
    TEntry = record
      Project: string;
      Profile: string;
      Task: string;
      ProgramName: string;
      Baseline: TArray<Cardinal>;
      Seen: Boolean;
      /// <summary>Zeit des Starts bzw. der letzten Beobachtung der IDE beim Übersetzen.</summary>
      Since: UInt64;
    end;
  private
    FHost: TAtlasStartAfterHost;
    FEntries: TArray<TEntry>;
    function IndexOf(const AProject, ATask, AProgram: string): Integer;
    function FreshOf(const AEntry: TEntry): TArray<Cardinal>;
    /// <summary>Prüft Eintrag AIndex.</summary>
    function Check(AIndex: Integer): TState;
    function NowMs: UInt64;
  public
    constructor Create(const AHost: TAtlasStartAfterHost);
    /// <summary>Wartet auf das Ende von AProgram; ohne Aufgabe oder Programm nichts. Aufrufen, bevor der Start
    /// ausgelöst wird, damit schon laufende Prozesse nicht zählen.</summary>
    procedure Arm(const AProject, AProfile, ATask, AProgram: string);
    /// <summary>Takt: Prozesse prüfen, Fertige melden oder aufgeben.</summary>
    procedure Poll;
    /// <summary>Alles verwerfen (Feature aus, Modul beendet).</summary>
    procedure Clear;
    /// <summary>Wartet etwas?</summary>
    function Waiting: Boolean;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Deadline;

{ TAtlasStartAfterWatch }

constructor TAtlasStartAfterWatch.Create(const AHost: TAtlasStartAfterHost);
begin
  inherited Create;
  FHost := AHost;
end;

function TAtlasStartAfterWatch.NowMs: UInt64;
begin
  if Assigned(FHost.Clock) then
  begin
    Exit(FHost.Clock());
  end;
  Result := TAtlasTicks.Now;
end;

function TAtlasStartAfterWatch.IndexOf(const AProject, ATask, AProgram: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FEntries) do
  begin
    if SameText(FEntries[mIndex].Project, AProject) and SameText(FEntries[mIndex].Task, ATask) and
      SameText(FEntries[mIndex].ProgramName, AProgram) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

procedure TAtlasStartAfterWatch.Arm(const AProject, AProfile, ATask, AProgram: string);
var
  mEntry: TEntry;
begin
  if (ATask = '') or (AProgram = '') or (IndexOf(AProject, ATask, AProgram) >= 0) then
  begin
    Exit;
  end;
  mEntry := Default(TEntry);
  mEntry.Project := AProject;
  mEntry.Profile := AProfile;
  mEntry.Task := ATask;
  mEntry.ProgramName := AProgram;
  if Assigned(FHost.Pids) then
  begin
    mEntry.Baseline := FHost.Pids(AProgram);
  end;
  mEntry.Since := NowMs;
  FEntries := FEntries + [mEntry];
end;

function TAtlasStartAfterWatch.FreshOf(const AEntry: TEntry): TArray<Cardinal>;
var
  mPid, mKnown: Cardinal;
  mIsNew: Boolean;
begin
  Result := nil;
  if not Assigned(FHost.Pids) then
  begin
    Exit;
  end;
  for mPid in FHost.Pids(AEntry.ProgramName) do
  begin
    mIsNew := True;
    for mKnown in AEntry.Baseline do
    begin
      mIsNew := mIsNew and (mKnown <> mPid);
    end;
    if mIsNew then
    begin
      Result := Result + [mPid];
    end;
  end;
end;

function TAtlasStartAfterWatch.Check(AIndex: Integer): TState;
begin
  Result := TState.Waiting;
  if Length(FreshOf(FEntries[AIndex])) > 0 then
  begin
    FEntries[AIndex].Seen := True;
    Exit;
  end;
  if FEntries[AIndex].Seen then
  begin
    Exit(TState.Ended);
  end;
  // Noch kein Prozess: Beim Übersetzen läuft die Wartezeit nicht, sonst gibt Poll nach cAppearMs auf.
  if Assigned(FHost.Busy) and FHost.Busy() then
  begin
    FEntries[AIndex].Since := NowMs;
    Exit;
  end;
  if (NowMs >= FEntries[AIndex].Since) and (NowMs - FEntries[AIndex].Since > cAppearMs) then
  begin
    Result := TState.GaveUp;
  end;
end;

procedure TAtlasStartAfterWatch.Poll;
var
  mIndex: Integer;
  mEntry: TEntry;
  mState: TState;
begin
  for mIndex := High(FEntries) downto 0 do
  begin
    mState := Check(mIndex);
    if mState = TState.Waiting then
    begin
      Continue;
    end;
    mEntry := FEntries[mIndex];
    Delete(FEntries, mIndex, 1);
    if (mState = TState.Ended) and Assigned(FHost.Ended) then
    begin
      FHost.Ended(mEntry.Project, mEntry.Profile, mEntry.Task, mEntry.ProgramName);
    end;
  end;
end;

procedure TAtlasStartAfterWatch.Clear;
begin
  FEntries := nil;
end;

function TAtlasStartAfterWatch.Waiting: Boolean;
begin
  Result := Length(FEntries) > 0;
end;

end.
