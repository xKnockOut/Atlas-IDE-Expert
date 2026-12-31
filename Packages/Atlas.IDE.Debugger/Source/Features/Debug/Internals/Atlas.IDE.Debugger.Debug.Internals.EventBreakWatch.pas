/// <summary>Ablauf von „Beim nächsten Ereignis anhalten“ (#856) ohne IDE, prüfbar (#1967).</summary>
/// <remarks>
/// Wie Atlas die Haltepunkte setzt (sofort, nach den sichtbaren Formularen, erst nach Pause), wann die Pause gelingt
/// oder aufgegeben wird, ob ein Halt neu ist, was die Zahl der Stellen bedeutet und wie Atlas die Antworten der
/// Auswertung liest. Atlas.IDE.Debugger.Debug.Hosting.EventBreak fragt Debugger und Server.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.EventBreakWatch;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.EventBreak;

{$SCOPEDENUMS ON}

type
  TAtlasEventBreakWatch = class
  public
    /// <summary>Wie Atlas die Haltepunkte setzt: sofort, oder bei sichtbaren Formularen erst nach dem Lesen der
    /// Formulare (ggf. nach Pause).</summary>
    class function ArmWay(AScope: TAtlasEventScope; AStopped: Boolean): TAtlasEventArmWay; static;
    /// <summary>Ergebnis der Pause: angehalten, weiter warten oder aufgeben nach ALimitMs.</summary>
    class function PauseOutcome(AStopped: Boolean; AElapsedMs: UInt64; ALimitMs: Integer): TAtlasEventPauseOutcome;
      static;
    /// <summary>Darf Atlas ein selbst angehaltenes Programm fortsetzen, wenn doch nichts zu beobachten ist: nur nach
    /// seiner eigenen Pause (APhase) und nicht, wenn es an einem Haltepunkt des Benutzers steht?</summary>
    class function MayResume(APhase: TAtlasEventWatchPhase; AUserBreakpoint: Boolean): Boolean; static;
    /// <summary>Halt an AFileName/ALine ist neu: Das Programm lief seit AWatch.Start oder steht woanders.</summary>
    class function StoppedAnew(const AWatch: TAtlasEventWatch; const AFileName: string; ALine: Integer): Boolean;
      static;
    /// <summary>Bedeutung der Zahl der Stellen: keine, ungewöhnlich viele (Hinweis auf die Dauer), normal.</summary>
    class function ArmCount(ACount: Integer): TAtlasEventArmCount; static;
    /// <summary>Zähler im Dialog: Sichtbare Formulare kennt Atlas erst beim Setzen, zählt also wie alle.</summary>
    class function CountChoice(const AChoice: TAtlasEventChoice): TAtlasEventChoice; static;
    /// <summary>Teilen sich mehrere Komponenten den Handler, entscheidet Sender.Name.</summary>
    class function NeedsSender(const ALocation: TAtlasEventLocation): Boolean; static;
    /// <summary>Anzahl der Formulare aus der Auswertung; False, wenn keine Zahl ab 0.</summary>
    class function FormCount(const AValue: string; out ACount: Integer): Boolean; static;
    /// <summary>Ergebnis der Auswertung ist „True“.</summary>
    class function IsTrue(const AValue: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.PathKeys,
  Atlas.IDE.Debugger.Debug.Internals.EventBreak;

{ TAtlasEventBreakWatch }

class function TAtlasEventBreakWatch.ArmWay(AScope: TAtlasEventScope; AStopped: Boolean): TAtlasEventArmWay;
begin
  if AScope <> TAtlasEventScope.VisibleForms then
  begin
    Result := TAtlasEventArmWay.Direct;
  end
  else if AStopped then
  begin
    Result := TAtlasEventArmWay.VisibleNow;
  end
  else
  begin
    Result := TAtlasEventArmWay.PauseFirst;
  end;
end;

class function TAtlasEventBreakWatch.PauseOutcome(AStopped: Boolean; AElapsedMs: UInt64;
  ALimitMs: Integer): TAtlasEventPauseOutcome;
begin
  if AStopped then
  begin
    Result := TAtlasEventPauseOutcome.Stopped;
  end
  else if AElapsedMs >= UInt64(ALimitMs) then
  begin
    Result := TAtlasEventPauseOutcome.TimedOut;
  end
  else
  begin
    Result := TAtlasEventPauseOutcome.Waiting;
  end;
end;

class function TAtlasEventBreakWatch.MayResume(APhase: TAtlasEventWatchPhase; AUserBreakpoint: Boolean): Boolean;
begin
  Result := (APhase in [TAtlasEventWatchPhase.Pausing, TAtlasEventWatchPhase.Resuming]) and not AUserBreakpoint;
end;

class function TAtlasEventBreakWatch.StoppedAnew(const AWatch: TAtlasEventWatch; const AFileName: string;
  ALine: Integer): Boolean;
begin
  Result := AWatch.SeenRunning or not TPathKeys.Same(AFileName, AWatch.StartFile) or (ALine <> AWatch.StartLine);
end;

class function TAtlasEventBreakWatch.ArmCount(ACount: Integer): TAtlasEventArmCount;
begin
  if ACount = 0 then
  begin
    Result := TAtlasEventArmCount.Empty;
  end
  else if ACount > TAtlasEventBreak.cManyBreakpoints then
  begin
    Result := TAtlasEventArmCount.Many;
  end
  else
  begin
    Result := TAtlasEventArmCount.Normal;
  end;
end;

class function TAtlasEventBreakWatch.CountChoice(const AChoice: TAtlasEventChoice): TAtlasEventChoice;
begin
  Result := AChoice;
  if Result.Scope = TAtlasEventScope.VisibleForms then
  begin
    Result.Scope := TAtlasEventScope.AllForms;
  end;
end;

class function TAtlasEventBreakWatch.NeedsSender(const ALocation: TAtlasEventLocation): Boolean;
begin
  Result := Length(ALocation.Items) > 1;
end;

class function TAtlasEventBreakWatch.FormCount(const AValue: string; out ACount: Integer): Boolean;
begin
  Result := TryStrToInt(Trim(AValue), ACount) and (ACount >= 0);
end;

class function TAtlasEventBreakWatch.IsTrue(const AValue: string): Boolean;
begin
  Result := SameText(Trim(AValue), 'True');
end;

end.
