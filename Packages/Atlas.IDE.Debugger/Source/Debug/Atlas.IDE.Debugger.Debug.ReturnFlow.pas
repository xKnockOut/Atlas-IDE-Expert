/// <summary>Ablauf beim Abholen der Rückgabewerte ohne IDE: Aktion je Halt während eines Schritts.</summary>
/// <remarks>
/// Ablauf beim Abholen der Rückgabewerte (#844) ohne IDE. Vor dem Schritt des Benutzers stehen vorübergehende
/// Haltepunkte auf den end-Zeilen der beobachteten Funktionen (TAtlasReturnWatch); dann läuft der Schritt der IDE.
/// Jeder Halt kommt hier an und bekommt eine Aktion:
/// - StepOver (F8 über eine Zeile, Tiefe D): Halt an einer beobachteten end-Zeile auf Tiefe D+1: Result auswerten
///   (Evaluate), danach „Bis zur Rückkehr“ (Return) zurück in die Aufrufzeile; dort den Schritt mit „Gesamte Routine“
///   fortsetzen (StepOver), denn die Zeile kann weitere Funktionen aufrufen. Tiefer (Rekursion): weiterlaufen
///   (Resume), bis der Rahmen des Schritts zurückkehrt.
/// - RunUntilReturn (Umschalt+F8 in einer Funktion, Tiefe D): Halt an ihrer end-Zeile auf Tiefe D: auswerten, dann
///   „Bis zur Rückkehr“; der nächste Halt (in der Aufrufzeile) beendet den Ablauf. Tiefer: weiterlaufen.
/// Jeder andere Halt (Ende des Schritts, Haltepunkt des Benutzers, unbekannte Tiefe, zu viele Runden) beendet den
/// Ablauf und gehört dem Benutzer (Pass). Zeilen ab 0. Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.ReturnFlow;

interface

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Contract.ReturnValues;

type
  TAtlasReturnFlow = class(TInterfacedObject, IAtlasReturnFlow)
  public const
    /// <summary>Höchstens so viele Halte je Schritt; danach gehört der Halt dem Benutzer.</summary>
    cMaxRounds = 200;
  private
    FMode: TAtlasReturnMode;
    FPhase: TAtlasReturnPhase;
    FOrigin: TAtlasReturnStop;
    FWatches: TArray<TAtlasReturnWatch>;
    FCurrent: TAtlasReturnWatch;
    FRounds: Integer;
    /// <summary>Erwartete Stapeltiefe des Halts an einer end-Zeile: einen Rahmen tiefer bei F8, sonst der
    /// eigene.</summary>
    function ExpectedDepth: Integer;
    /// <summary>Beobachtete Funktion, deren end-Zeile der Halt AStop trifft; False ohne.</summary>
    function FindWatch(const AStop: TAtlasReturnStop; out AWatch: TAtlasReturnWatch): Boolean;
    /// <summary>Aktion für einen Halt an einer beobachteten end-Zeile: Result auswerten, bei Rekursion weiterlaufen
    /// oder Ablauf beenden.</summary>
    function AtWatch(const AStop: TAtlasReturnStop): TAtlasReturnAction;
    /// <summary>Aktion nach der Rückkehr: Schritt fortsetzen (zurück in der Aufrufzeile) oder beenden.</summary>
    function AfterReturn(const AStop: TAtlasReturnStop): TAtlasReturnAction;
    /// <summary>Beendet den Ablauf; der Halt geht an die IDE.</summary>
    function Finish: TAtlasReturnAction;
    /// <inheritdoc/>
    function GetMode: TAtlasReturnMode;
    /// <inheritdoc/>
    function GetOrigin: TAtlasReturnStop;
    /// <inheritdoc/>
    function GetCurrent: TAtlasReturnWatch;
  public
    /// <inheritdoc/>
    procedure Start(AMode: TAtlasReturnMode; const AOrigin: TAtlasReturnStop;
      const AWatches: TArray<TAtlasReturnWatch>);
    /// <inheritdoc/>
    function Stopped(const AStop: TAtlasReturnStop): TAtlasReturnAction;
    /// <inheritdoc/>
    function Returned: TAtlasReturnAction;
    /// <inheritdoc/>
    procedure Cancel;
    /// <inheritdoc/>
    function Active: Boolean;
    /// <summary>Art des laufenden Schritts.</summary>
    property Mode: TAtlasReturnMode read FMode;
    /// <summary>Phase des Ablaufs (ruht, läuft, wertet aus).</summary>
    property Phase: TAtlasReturnPhase read FPhase;
    /// <summary>Halt, an dem der Ablauf begann.</summary>
    property Origin: TAtlasReturnStop read FOrigin;
    /// <inheritdoc/>
    property Current: TAtlasReturnWatch read FCurrent;
    /// <summary>Beobachtete Funktionen des laufenden Schritts.</summary>
    property Watches: TArray<TAtlasReturnWatch> read FWatches;
  end;

implementation

{ TAtlasReturnFlow }

procedure TAtlasReturnFlow.Start(AMode: TAtlasReturnMode; const AOrigin: TAtlasReturnStop;
  const AWatches: TArray<TAtlasReturnWatch>);
begin
  FMode := AMode;
  FOrigin := AOrigin;
  FWatches := Copy(AWatches);
  FCurrent := Default(TAtlasReturnWatch);
  FRounds := 0;
  FPhase := TAtlasReturnPhase.Stepping;
  if (Length(FWatches) = 0) or (AOrigin.Depth < 0) then
  begin
    Cancel;
  end;
end;

procedure TAtlasReturnFlow.Cancel;
begin
  FPhase := TAtlasReturnPhase.Idle;
  FWatches := nil;
  FCurrent := Default(TAtlasReturnWatch);
end;

function TAtlasReturnFlow.GetMode: TAtlasReturnMode;
begin
  Result := FMode;
end;

function TAtlasReturnFlow.GetOrigin: TAtlasReturnStop;
begin
  Result := FOrigin;
end;

function TAtlasReturnFlow.GetCurrent: TAtlasReturnWatch;
begin
  Result := FCurrent;
end;

function TAtlasReturnFlow.Active: Boolean;
begin
  Result := FPhase <> TAtlasReturnPhase.Idle;
end;

function TAtlasReturnFlow.Finish: TAtlasReturnAction;
begin
  Cancel;
  Result := TAtlasReturnAction.Pass;
end;

function TAtlasReturnFlow.ExpectedDepth: Integer;
begin
  // Über eine Zeile: die gerufene Funktion liegt einen Rahmen tiefer; bis zur Rückkehr: der eigene Rahmen.
  if FMode = TAtlasReturnMode.StepOver then
  begin
    Result := FOrigin.Depth + 1;
  end
  else
  begin
    Result := FOrigin.Depth;
  end;
end;

function TAtlasReturnFlow.FindWatch(const AStop: TAtlasReturnStop; out AWatch: TAtlasReturnWatch): Boolean;
var
  mWatch: TAtlasReturnWatch;
begin
  AWatch := Default(TAtlasReturnWatch);
  Result := False;
  for mWatch in FWatches do
  begin
    if (mWatch.EndLine = AStop.Line) and SameText(mWatch.FileName, AStop.FileName) then
    begin
      AWatch := mWatch;
      Exit(True);
    end;
  end;
end;

function TAtlasReturnFlow.AtWatch(const AStop: TAtlasReturnStop): TAtlasReturnAction;
var
  mWatch: TAtlasReturnWatch;
begin
  if not FindWatch(AStop, mWatch) or (AStop.Depth < ExpectedDepth) then
  begin
    Result := Finish;
  end
  else if AStop.Depth > ExpectedDepth then
  begin
    // Rekursion: Der Rahmen des Schritts kehrt später zurück.
    Result := TAtlasReturnAction.Resume;
  end
  else
  begin
    FCurrent := mWatch;
    FPhase := TAtlasReturnPhase.Evaluating;
    Result := TAtlasReturnAction.Evaluate;
  end;
end;

function TAtlasReturnFlow.AfterReturn(const AStop: TAtlasReturnStop): TAtlasReturnAction;
begin
  // Zurück in der Aufrufzeile: Sie kann weitere Funktionen aufrufen, also den Schritt fortsetzen.
  if (FMode = TAtlasReturnMode.StepOver) and (AStop.Line = FOrigin.Line) and SameText(AStop.FileName,
    FOrigin.FileName) and ((AStop.Depth < 0) or (AStop.Depth = FOrigin.Depth)) then
  begin
    FPhase := TAtlasReturnPhase.Stepping;
    Result := TAtlasReturnAction.StepOver;
  end
  else
  begin
    Result := Finish;
  end;
end;

function TAtlasReturnFlow.Stopped(const AStop: TAtlasReturnStop): TAtlasReturnAction;
begin
  Inc(FRounds);
  if not Active or (FRounds > cMaxRounds) then
  begin
    Exit(Finish);
  end;
  case FPhase of
    TAtlasReturnPhase.Stepping:
      begin
        if AStop.Depth < 0 then
        begin
          Exit(Finish);
        end;
        Result := AtWatch(AStop);
      end;
    TAtlasReturnPhase.Returning:
      Result := AfterReturn(AStop);
  else
    // Halt während der Auswertung: gehört nicht zum Ablauf.
    Result := Finish;
  end;
end;

function TAtlasReturnFlow.Returned: TAtlasReturnAction;
begin
  if FPhase <> TAtlasReturnPhase.Evaluating then
  begin
    Exit(Finish);
  end;
  FPhase := TAtlasReturnPhase.Returning;
  Result := TAtlasReturnAction.Return;
end;

end.
