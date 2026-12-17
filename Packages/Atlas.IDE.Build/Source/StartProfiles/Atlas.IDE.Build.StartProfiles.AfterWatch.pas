/// <summary>Aufgabe nach dem Ende des Programms: Entscheidung ohne IDE, ob das Programm eines Startprofils beendet
/// ist.</summary>
/// <remarks>
/// Aufgabe nach dem Ende des Programms (#2300, Feld "after" eines Startprofils), Entscheidung ohne IDE. Woher Anfang
/// und Ende kommen, hängt vom Start ab:
/// - Start mit Debugger (ArmDebugger): vom Debugger. DebugStarted und DebugEnded melden die Prozesse der Sitzung
///   (IOTADebuggerNotifier); sind alle weg, ist das Programm beendet, auch wenn es nur Millisekunden lief.
/// - Start ohne Debugger (Arm): aus der Prozessliste. Arm merkt sich, welche Prozesse des Programms vorher schon
///   liefen; Poll fragt sie: Taucht ein neuer auf, läuft das Programm; sind alle neuen verschwunden, ist es beendet.
///   Ein Programm, das kürzer läuft als der Abstand zweier Abfragen, bliebe unbemerkt. Darum fragt die Shell, solange
///   der Prozess noch aussteht (FastPolling: nach dem Übersetzen, die ersten cFastMs), alle 25 ms statt alle 500 ms.
/// - In beiden Fällen meldet Poll die Aufgabe genau einmal. Erscheint nach dem Start nie ein Prozess (Compile
///   scheitert, Projekt ist eine DLL), gibt Poll nach cAppearMs auf, ohne etwas zu melden. Solange die IDE übersetzt
///   (Busy), zählt die Zeit nicht.
/// - Wartet für dieselbe Aufgabe und dasselbe Programm schon ein Eintrag, bleibt es bei diesem; sonst liefe die
///   Aufgabe bei einem zweiten Start doppelt.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.StartProfiles.AfterWatch;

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
    /// <summary>So lange nach dem Start (ohne Übersetzen) lohnt die schnelle Abfrage der Prozessliste.</summary>
    cFastMs = 5000;
  private type
    /// <summary>Stand eines Eintrags nach einer Prüfung: wartet weiter, Programm beendet oder aufgegeben.</summary>
    TState = (Waiting, Ended, GaveUp);
    TEntry = record
      Project: string;
      Profile: string;
      Task: string;
      ProgramName: string;
      Baseline: TArray<Cardinal>;
      /// <summary>Start mit Debugger: Anfang und Ende melden DebugStarted und DebugEnded, die Prozessliste zählt
      /// nicht.</summary>
      Debugger: Boolean;
      /// <summary>Prozesse der Debug-Sitzung, die noch laufen.</summary>
      DebugPids: TArray<Cardinal>;
      Seen: Boolean;
      /// <summary>Zeit des Starts bzw. der letzten Beobachtung der IDE beim Übersetzen.</summary>
      Since: UInt64;
    end;
  private
    FHost: TAtlasStartAfterHost;
    FEntries: TArray<TEntry>;
    /// <summary>Index des Eintrags zu Projekt, Aufgabe und Programm; -1, wenn es keinen gibt.</summary>
    function IndexOf(const AProject, ATask, AProgram: string): Integer;
    /// <summary>Prozesse des Programms, die beim Scharfschalten des Eintrags AEntry noch nicht liefen.</summary>
    function FreshOf(const AEntry: TEntry): TArray<Cardinal>;
    /// <summary>Neuer Eintrag, außer die Aufgabe wartet für dasselbe Programm schon.</summary>
    procedure Add(const AProject, AProfile, ATask, AProgram: string; ADebugger: Boolean);
    /// <summary>Prüft Eintrag AIndex.</summary>
    function Check(AIndex: Integer): TState;
    /// <summary>Stand eines Eintrags mit Debugger.</summary>
    function CheckDebug(AIndex: Integer): TState;
    /// <summary>Stand eines Eintrags, dessen Prozess noch nicht erschienen ist: Warten oder Aufgeben.</summary>
    function Unseen(AIndex: Integer): TState;
    /// <summary>Eintrag mit Debugger für einen neuen Prozess: erst einer ohne Prozess, sonst der jüngste mit; -1
    /// ohne.</summary>
    function DebugEntryFor: Integer;
    /// <summary>Jetzige Zeit in Millisekunden (aus dem Host, sonst der Systemuhr).</summary>
    function NowMs: UInt64;
  public
    /// <summary>Merkt den Host.</summary>
    constructor Create(const AHost: TAtlasStartAfterHost);
    /// <summary>Wartet auf das Ende von AProgram; ohne Aufgabe oder Programm nichts. Aufrufen, bevor der Start
    /// ausgelöst wird, damit schon laufende Prozesse nicht zählen.</summary>
    procedure Arm(const AProject, AProfile, ATask, AProgram: string);
    /// <summary>Wie Arm für einen Start mit Debugger: Das Ende melden DebugStarted und DebugEnded.</summary>
    procedure ArmDebugger(const AProject, AProfile, ATask, AProgram: string);
    /// <summary>Ein Prozess der Debug-Sitzung ist entstanden (die Shell reicht die Meldung des Debuggers weiter).
    /// Er gehört dem ersten Eintrag mit Debugger, der noch keinen Prozess hat, sonst dem jüngsten (Kindprozess).
    /// </summary>
    procedure DebugStarted(APid: Cardinal);
    /// <summary>Ein Prozess der Debug-Sitzung ist beendet; gemeldet wird mit dem nächsten Poll.</summary>
    procedure DebugEnded(APid: Cardinal);
    /// <summary>Takt: Prozesse prüfen, Fertige melden oder aufgeben.</summary>
    procedure Poll;
    /// <summary>Steht ein Prozess ohne Debugger noch aus, und übersetzt die IDE oder ist der Start (ohne Übersetzen)
    /// höchstens cFastMs her? Dann fragt die Shell im schnellen Takt, damit ein kurzes Programm nicht entgeht.
    /// </summary>
    function FastPolling: Boolean;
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

procedure TAtlasStartAfterWatch.Add(const AProject, AProfile, ATask, AProgram: string; ADebugger: Boolean);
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
  mEntry.Debugger := ADebugger;
  if Assigned(FHost.Pids) and not ADebugger then
  begin
    mEntry.Baseline := FHost.Pids(AProgram);
  end;
  mEntry.Since := NowMs;
  FEntries := FEntries + [mEntry];
end;

procedure TAtlasStartAfterWatch.Arm(const AProject, AProfile, ATask, AProgram: string);
begin
  Add(AProject, AProfile, ATask, AProgram, False);
end;

procedure TAtlasStartAfterWatch.ArmDebugger(const AProject, AProfile, ATask, AProgram: string);
begin
  Add(AProject, AProfile, ATask, AProgram, True);
end;

function TAtlasStartAfterWatch.DebugEntryFor: Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(FEntries) do
  begin
    if FEntries[mIndex].Debugger and not FEntries[mIndex].Seen then
    begin
      Exit(mIndex);
    end;
  end;
  for mIndex := High(FEntries) downto 0 do
  begin
    if FEntries[mIndex].Debugger and (Length(FEntries[mIndex].DebugPids) > 0) then
    begin
      Exit(mIndex);
    end;
  end;
end;

procedure TAtlasStartAfterWatch.DebugStarted(APid: Cardinal);
var
  mIndex: Integer;
  mKnown: Cardinal;
begin
  mIndex := DebugEntryFor;
  if mIndex < 0 then
  begin
    Exit;
  end;
  for mKnown in FEntries[mIndex].DebugPids do
  begin
    if mKnown = APid then
    begin
      Exit;
    end;
  end;
  FEntries[mIndex].Seen := True;
  FEntries[mIndex].DebugPids := FEntries[mIndex].DebugPids + [APid];
end;

procedure TAtlasStartAfterWatch.DebugEnded(APid: Cardinal);
var
  mIndex, mPid: Integer;
begin
  for mIndex := 0 to High(FEntries) do
  begin
    for mPid := High(FEntries[mIndex].DebugPids) downto 0 do
    begin
      if FEntries[mIndex].DebugPids[mPid] = APid then
      begin
        Delete(FEntries[mIndex].DebugPids, mPid, 1);
      end;
    end;
  end;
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

function TAtlasStartAfterWatch.Unseen(AIndex: Integer): TState;
begin
  Result := TState.Waiting;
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

function TAtlasStartAfterWatch.CheckDebug(AIndex: Integer): TState;
begin
  if Length(FEntries[AIndex].DebugPids) > 0 then
  begin
    Exit(TState.Waiting);
  end;
  if FEntries[AIndex].Seen then
  begin
    Exit(TState.Ended);
  end;
  Result := Unseen(AIndex);
end;

function TAtlasStartAfterWatch.Check(AIndex: Integer): TState;
begin
  if FEntries[AIndex].Debugger then
  begin
    Exit(CheckDebug(AIndex));
  end;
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
  Result := Unseen(AIndex);
end;

function TAtlasStartAfterWatch.FastPolling: Boolean;
var
  mIndex: Integer;
  mNow: UInt64;
  mBusy: Boolean;
begin
  Result := False;
  mBusy := Assigned(FHost.Busy) and FHost.Busy();
  mNow := NowMs;
  for mIndex := 0 to High(FEntries) do
  begin
    // Beim Übersetzen bleibt der Takt schnell (Poll rückt den Anfang nach), damit er nach dem Übersetzen nicht fehlt.
    if not FEntries[mIndex].Debugger and not FEntries[mIndex].Seen and
      (mBusy or ((mNow >= FEntries[mIndex].Since) and (mNow - FEntries[mIndex].Since <= cFastMs))) then
    begin
      Exit(True);
    end;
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
