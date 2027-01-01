/// <summary>Marke „lebt noch“ für eingereihte und nebenläufige Arbeit eines Objekts im Debugger.</summary>
/// <remarks>
/// Was ein Teil über TAtlasMainThread einreiht, in einem eigenen Thread rechnet oder den Server fragt, kann erst nach
/// seiner Freigabe an die Reihe kommen (Modulregel 3). Die anonyme Methode hält deshalb die Marke und tut nichts,
/// sobald der Teil sie beendet hat. Finish ruft nur der Hauptthread; dort fragt auch die anonyme Methode, bevor sie
/// den Teil anfasst.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.LifeMark;

interface

uses
  System.SysUtils;

type
  /// <summary>Marke eines Objekts; gilt, bis sein Besitzer sie beendet.</summary>
  IAtlasDebugLifeMark = interface
    ['{7A1D4C52-90B3-4E0F-8C2B-51F6E3A7D914}']
    /// <summary>Gibt es den Besitzer noch?</summary>
    function Alive: Boolean;
    /// <summary>Beendet die Marke; der Besitzer ruft es als Erstes in seinem Destruktor. Mehrfach erlaubt.</summary>
    procedure Finish;
  end;

  /// <summary>Marke eines Objekts und der abgesicherte Weg in den Hauptthread.</summary>
  TAtlasDebugLifeMark = class(TInterfacedObject, IAtlasDebugLifeMark)
  private
    FFinished: Boolean;
  public
    /// <inheritdoc/>
    function Alive: Boolean;
    /// <inheritdoc/>
    procedure Finish;
    /// <summary>AAction nach dem laufenden Ereignis im Hauptthread, unter der Sicherung des Debuggers; nichts, wenn
    /// AMark bis dahin beendet ist.</summary>
    class procedure Later(const AMark: IAtlasDebugLifeMark; const AAction: TProc); static;
    /// <summary>Wie Later, aber aus einem anderen Thread; im Hauptthread läuft AAction sofort.</summary>
    class procedure Queue(const AMark: IAtlasDebugLifeMark; const AAction: TProc); static;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread;

{ TAtlasDebugLifeMark }

function TAtlasDebugLifeMark.Alive: Boolean;
begin
  Result := not FFinished;
end;

procedure TAtlasDebugLifeMark.Finish;
begin
  FFinished := True;
end;

/// <summary>AAction unter der Sicherung des Debuggers, solange AMark gilt.</summary>
function Guarded(const AMark: IAtlasDebugLifeMark; const AAction: TProc): TProc;
var
  mMark: IAtlasDebugLifeMark;
  mAction: TProc;
begin
  mMark := AMark;
  mAction := AAction;
  Result :=
    procedure
    begin
      if mMark.Alive then
      begin
        TAtlasGuard.Run(TAtlasFeature.Debugger, mAction);
      end;
    end;
end;

{ TAtlasDebugLifeMark }

class procedure TAtlasDebugLifeMark.Later(const AMark: IAtlasDebugLifeMark; const AAction: TProc);
var
  mRun: TProc;
begin
  mRun := Guarded(AMark, AAction);
  TAtlasMainThread.ForceQueue(TAtlasFeature.Debugger,
    procedure
    begin
      mRun();
    end);
end;

class procedure TAtlasDebugLifeMark.Queue(const AMark: IAtlasDebugLifeMark; const AAction: TProc);
var
  mRun: TProc;
begin
  mRun := Guarded(AMark, AAction);
  TAtlasMainThread.Queue(TAtlasFeature.Debugger,
    procedure
    begin
      mRun();
    end);
end;

end.
