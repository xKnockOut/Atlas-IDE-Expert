/// <summary>Liest den Exit-Code eines TProcess unter Linux eindeutig, gleich ob er über Running, WaitOnExit oder
/// Terminate endete (#4033).</summary>
/// <remarks>
/// Ende eines TProcess unter Linux (#4033), gemeinsam für den Compiler-Läufer
/// (Atlas.Linux.Compiler.Adapters.ProcessRunner) und den Läufer für git und svn (Adapters.VersionControl.LinuxRunner).
/// TProcess legt in FExitCode je nach Weg verschiedene Dinge ab: Running (PeekExitStatus) den rohen Status von
/// waitpid, WaitOnExit (WaitProcess) den schon ausgewerteten Code oder nach einem Signal dessen negative Nummer.
/// ExitCode wertet beides als rohen Status aus und liefert nach WaitOnExit für jeden Code mit gesetzten unteren sieben
/// Bits 0 (#3990); ExitStatus allein ist mehrdeutig (15 = Code 15 oder SIGTERM). Terminate mischt beide Wege. Deshalb
/// holt WaitFor den Prozess immer über Running ab und wertet den rohen Status selbst aus, und Kill beendet ihn, ohne
/// ihn abzuholen. EndWithParent sorgt dafür, dass kein direkt gestarteter Prozess den Server überlebt; dessen eigene
/// Kinder erreicht es nicht.</remarks>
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

end.
