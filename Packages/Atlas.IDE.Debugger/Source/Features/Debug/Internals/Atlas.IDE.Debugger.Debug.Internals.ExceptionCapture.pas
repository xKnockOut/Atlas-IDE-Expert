/// <summary>Aufnahme eines Halts wegen einer Exception ohne IDE, prüfbar: Stapel, Dialog, Ersatzklasse und
/// Fortsetzen.</summary>
/// <remarks>
/// Aufnahme eines Halts wegen einer Exception (#517) ohne IDE, prüfbar (#1967): Ablauf von Stapel und Dialog (beide
/// müssen fertig sein), Nachfragen beim verzögerten Stapel, Ersatzklasse, Ort aus dem Stapel und wie still fortgesetzt
/// wird. Atlas.IDE.Debugger.Debug.Hosting.Exceptions fragt Debugger und Dialog und ruft diese Entscheidungen.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.ExceptionCapture;

interface

uses
  Atlas.IDE.Debugger.Debug.Internals.Exceptions,
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Contract.Exceptions;

{$SCOPEDENUMS ON}

type
  TAtlasDebugCaptureResume = Atlas.IDE.Debugger.Debug.Contract.Exceptions.TAtlasDebugCaptureResume;

  TAtlasDebugCaptureState = Atlas.IDE.Debugger.Debug.Contract.Exceptions.TAtlasDebugCaptureState;

  /// <summary>Logik zu TAtlasDebugCaptureState (der Record steht im Vertrag).</summary>
  TAtlasDebugCaptureStateHelper = record helper for TAtlasDebugCaptureState
    /// <summary>Neue Sitzung bzw. Freigabe: nichts offen, kein vorweggenommener Halt.</summary>
    procedure Reset;
    /// <summary>Neue Aufnahme: Stapel und Dialog stehen aus.</summary>
    procedure Open;
    /// <summary>Stapel und Dialog nicht mehr abwarten (Weiterlaufen, neuer Halt).</summary>
    procedure Force;
    /// <summary>Offen und beides fertig: Aufnahme abschließen (danach nichts mehr offen).</summary>
    function Take: Boolean;
    /// <summary>Stapel kommt verzögert: noch einmal fragen, solange höchstens AMax Versuche.</summary>
    function RetryStack(AMax: Integer): Boolean;
  end;

  TAtlasDebugCapture = class
  public
    /// <summary>Klasse aus dem Zustandstext bzw. Ersatz: Fehler des Betriebssystems (AFault) oder unbekannt.
    /// </summary>
    class function ClassOrFallback(const AClass: string; AFault: Boolean; const AFaultText,
      AUnknownText: string): string; static;
    /// <summary>Stapel übernehmen: Ort ist der erste Rahmen mit Quelltext (mit AJustMyCode der erste eigene),
    /// sonst nur die Routine des obersten Rahmens.</summary>
    class procedure ApplyFrames(var AException: TAtlasDebugException; const AFrames: TAtlasDebugFrames;
      AJustMyCode: Boolean); static;
    /// <summary>Still fortsetzen, wenn AAuto es verlangt: über den Dialog, wenn einer erkannt ist.</summary>
    class function Resume(AAuto: TAtlasDebugAutoContinue; AHasDialog: Boolean): TAtlasDebugCaptureResume; static;
    /// <summary>Ort lässt sich merken: Projekt, Datei und Zeile bekannt.</summary>
    class function CanIgnoreLocation(const AProject, AFileName: string; ALine: Integer): Boolean; static;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Internals.OwnCode,
  Atlas.IDE.Debugger.Debug.Internals.CallStack;

{ TAtlasDebugCapture }

class function TAtlasDebugCapture.ClassOrFallback(const AClass: string; AFault: Boolean; const AFaultText,
  AUnknownText: string): string;
begin
  if AClass <> '' then
  begin
    Result := AClass;
  end
  else if AFault then
  begin
    Result := AFaultText;
  end
  else
  begin
    Result := AUnknownText;
  end;
end;

class procedure TAtlasDebugCapture.ApplyFrames(var AException: TAtlasDebugException;
  const AFrames: TAtlasDebugFrames; AJustMyCode: Boolean);
var
  mIndex: Integer;
begin
  AException.Frames := AFrames;
  mIndex := TAtlasDebugOwnCode.LocationIndex(AFrames, AJustMyCode);
  if mIndex >= 0 then
  begin
    AException.FileName := AFrames[mIndex].FileName;
    AException.Line := AFrames[mIndex].Line;
    AException.Routine := TAtlasDebugCallStack.RoutineOf(AFrames[mIndex].Header);
  end
  else if AFrames <> nil then
  begin
    AException.Routine := TAtlasDebugCallStack.RoutineOf(AFrames[0].Header);
  end;
end;

class function TAtlasDebugCapture.Resume(AAuto: TAtlasDebugAutoContinue;
  AHasDialog: Boolean): TAtlasDebugCaptureResume;
begin
  if AAuto = TAtlasDebugAutoContinue.None then
  begin
    Result := TAtlasDebugCaptureResume.None;
  end
  else if AHasDialog then
  begin
    Result := TAtlasDebugCaptureResume.ByDialog;
  end
  else
  begin
    Result := TAtlasDebugCaptureResume.ByProcess;
  end;
end;

class function TAtlasDebugCapture.CanIgnoreLocation(const AProject, AFileName: string; ALine: Integer): Boolean;
begin
  Result := (AProject <> '') and (AFileName <> '') and (ALine > 0);
end;

{ TAtlasDebugCaptureStateHelper }

procedure TAtlasDebugCaptureStateHelper.Reset;
begin
  HasPending := False;
  EarlyStop := 0;
end;

procedure TAtlasDebugCaptureStateHelper.Open;
begin
  HasPending := True;
  DialogDone := False;
  StackDone := False;
  Retries := 0;
end;

procedure TAtlasDebugCaptureStateHelper.Force;
begin
  DialogDone := True;
  StackDone := True;
end;

function TAtlasDebugCaptureStateHelper.Take: Boolean;
begin
  Result := HasPending and DialogDone and StackDone;
  if Result then
  begin
    HasPending := False;
  end;
end;

function TAtlasDebugCaptureStateHelper.RetryStack(AMax: Integer): Boolean;
begin
  Inc(Retries);
  Result := Retries <= AMax;
end;

end.
