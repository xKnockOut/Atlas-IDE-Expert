unit Atlas.IDE.Debugger.Debug.Hosting.Listener;

// Grundklasse der Zuhörer einer Debug-Sitzung (IAtlasDebugListener) für die Fenster und IDE-Teile des Debuggers
// (#3093): leere Methoden zum Überschreiben, ohne Logik.

interface

uses
  Atlas.IDE.Debugger.Debug.Contract;

type
  /// <summary>Zuhörer mit leeren Methoden zum Überschreiben.</summary>
  TAtlasDebugListener = class(TInterfacedObject, IAtlasDebugListener)
  public
    procedure DebugStarted; virtual;
    procedure DebugStopped(AStop: TAtlasDebugStop); virtual;
    procedure DebugResumed; virtual;
    procedure DebugEnded; virtual;
  end;

implementation

{ TAtlasDebugListener }

procedure TAtlasDebugListener.DebugStarted;
begin
end;

procedure TAtlasDebugListener.DebugStopped(AStop: TAtlasDebugStop);
begin
end;

procedure TAtlasDebugListener.DebugResumed;
begin
end;

procedure TAtlasDebugListener.DebugEnded;
begin
end;

end.
