/// <summary>Liest den Exit-Code eines TProcess unter Linux eindeutig, gleich ob er über Running, WaitOnExit oder
/// Terminate endete (#4033), und bereitet das Kind zwischen fork und exec vor.</summary>
/// <remarks>
/// Ende eines TProcess unter Linux (#4033), gemeinsam für den Compiler-Läufer
/// (Atlas.Linux.Process.Adapters.Runner) und den Läufer für git und svn (Adapters.VersionControl.LinuxRunner).
/// TProcess legt in FExitCode je nach Weg verschiedene Dinge ab: Running (PeekExitStatus) den rohen Status von
/// waitpid, WaitOnExit (WaitProcess) den schon ausgewerteten Code oder nach einem Signal dessen negative Nummer.
/// ExitCode wertet beides als rohen Status aus und liefert nach WaitOnExit für jeden Code mit gesetzten unteren sieben
/// Bits 0 (#3990); ExitStatus allein ist mehrdeutig (15 = Code 15 oder SIGTERM). Terminate mischt beide Wege. Deshalb
/// holt WaitFor den Prozess immer über Running ab und wertet den rohen Status selbst aus, und Kill beendet ihn, ohne
/// ihn abzuholen. EndWithParent sorgt dafür, dass kein direkt gestarteter Prozess den Server überlebt; dessen eigene
/// Kinder erreicht es nicht. CloseInheritedOnExec sorgt dafür, dass das Kind außer stdin, stdout und stderr nichts erbt:
/// TProcess legt seine Pipe-Enden mit dup2 auf 0 bis 2, lässt die ursprünglichen aber offen (#4330).</remarks>
unit Atlas.Linux.Process.ExitCodes;

interface

uses
  Process;

type
  TLinuxExitCodes = class
  public
    /// <summary>Beendet AChild sofort (SIGKILL), ohne ihn abzuholen; den Exit-Code liefert danach WaitFor. Führt er
    /// eine eigene Prozessgruppe (setsid), endet die ganze Gruppe. Darf aus einem anderen Thread kommen.</summary>
    class procedure Kill(AChild: TProcess); static;
    /// <summary>Wartet auf das Ende von AChild und liefert seinen Exit-Code; nach einem Signal 128 + Signalnummer wie
    /// in der Shell. AChild darf nicht schon über WaitOnExit oder Terminate abgeholt sein.</summary>
    class function WaitFor(AChild: TProcess): Integer; static;
    /// <summary>Beendet, was von der Prozessgruppe von AChild nach dessen Ende noch läuft (SIGKILL). Nur für einen
    /// Prozess mit eigener Gruppe (setsid), nach WaitFor.</summary>
    class procedure KillLeftGroup(AChild: TProcess); static;
    /// <summary>Läuft im Kind zwischen fork und exec (TProcess.OnForkEvent): Endet der Thread, der es gestartet hat,
    /// beendet der Kernel das Kind (SIGKILL), auch wenn der Server selbst abgeschossen wird. Der Thread muss deshalb
    /// auf das Ende warten, wie es beide Läufer tun. Gilt nur für das Kind selbst: fork löscht die Einstellung, was es
    /// startet, läuft also weiter.</summary>
    class procedure EndWithParent; static;
    /// <summary>Läuft im Kind zwischen fork und exec (TProcess.OnForkEvent): Mit exec schließt der Kernel alle
    /// Deskriptoren über stderr (FD_CLOEXEC). Sonst hielte das Kind die Pipe-Enden doppelt offen und vererbte sie an
    /// alles, was es startet; wer die Ausgabe bis zum Ende liest, wartete dann auch auf einen Enkel, der sie umgeleitet
    /// hat (#4330).</summary>
    class procedure CloseInheritedOnExec; static;
    /// <summary>Wie CloseInheritedOnExec ohne den Systemaufruf close_range: jeder Deskriptor einzeln. Für Kernel vor
    /// 5.11 und Container, die den Aufruf sperren.</summary>
    class procedure CloseEachOnExec; static;
  end;

implementation

uses
  System.SysUtils,
  BaseUnix,
  SysCall;

const
  /// <summary>Exit-Code eines durch ein Signal beendeten Prozesses: 128 + Signalnummer (Shell).</summary>
  cSignalExitBase = 128;
  /// <summary>Takt, in dem WaitFor nachsieht, ob der Prozess beendet ist.</summary>
  cPollMs = 2;
  /// <summary>Exit-Code, wenn der Status weder ein Ende noch ein Signal ist.</summary>
  cUnknownExitCode = -1;
  /// <summary>PR_SET_PDEATHSIG aus linux/prctl.h: Signal beim Ende des Elternthreads.</summary>
  cSetParentDeathSignal = 1;
  /// <summary>close_range aus asm-generic/unistd.h, auf allen Architekturen dieselbe Nummer; fehlt in SysCall.</summary>
  cSysCallCloseRange = 436;
  /// <summary>CLOSE_RANGE_CLOEXEC aus linux/close_range.h: erst bei exec schließen, nicht sofort.</summary>
  cCloseRangeOnExec = 4;
  /// <summary>FD_CLOEXEC aus fcntl.h.</summary>
  cCloseOnExec = 1;
  /// <summary>Der erste Deskriptor nach stderr.</summary>
  cFirstInherited = 3;
  /// <summary>So viele Deskriptoren prüft CloseEachOnExec höchstens; die Grenze des Prozesses kann bei einer Milliarde
  /// liegen.</summary>
  cMaxDescriptors = 65536;

{ TLinuxExitCodes }

class procedure TLinuxExitCodes.Kill(AChild: TProcess);
begin
  // Negative Nummer = Prozessgruppe. Ohne eigene Gruppe gibt es sie nicht (ESRCH), dann endet nur der Prozess.
  FpKill(-AChild.ProcessID, SIGKILL);
  FpKill(AChild.ProcessID, SIGKILL);
end;

class function TLinuxExitCodes.WaitFor(AChild: TProcess): Integer;
var
  mStatus: cint;
begin
  while AChild.Running do
  begin
    Sleep(cPollMs);
  end;
  mStatus := cint(AChild.ExitStatus);
  if WIfExited(mStatus) then
  begin
    Result := WExitStatus(mStatus);
  end
  else if WIfSignaled(mStatus) then
  begin
    Result := cSignalExitBase + WTermSig(mStatus);
  end
  else
  begin
    Result := cUnknownExitCode;
  end;
end;

class procedure TLinuxExitCodes.KillLeftGroup(AChild: TProcess);
begin
  // Läuft niemand mehr, gibt es die Gruppe nicht (ESRCH).
  FpKill(-AChild.ProcessID, SIGKILL);
end;

class procedure TLinuxExitCodes.EndWithParent;
begin
  Do_SysCall(syscall_nr_prctl, cSetParentDeathSignal, SIGKILL);
end;

class procedure TLinuxExitCodes.CloseInheritedOnExec;
begin
  // Zwischen fork und exec nur Systemaufrufe: Ein anderer Thread kann die Sperre des Speichers gehalten haben.
  if Do_SysCall(cSysCallCloseRange, cFirstInherited, High(cuint), cCloseRangeOnExec) <> 0 then
  begin
    CloseEachOnExec;
  end;
end;

class procedure TLinuxExitCodes.CloseEachOnExec;
var
  mLimit: TRLimit;
  mFd, mLast: cint;
begin
  mLast := cMaxDescriptors - 1;
  if (FpGetRLimit(RLIMIT_NOFILE, @mLimit) = 0) and (mLimit.rlim_cur < cMaxDescriptors) then
  begin
    mLast := cint(mLimit.rlim_cur) - 1;
  end;
  for mFd := cFirstInherited to mLast do
  begin
    // Nicht offen: EBADF, ohne Folgen.
    FpFcntl(mFd, F_SETFD, cCloseOnExec);
  end;
end;

end.
