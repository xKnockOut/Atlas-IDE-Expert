/// <summary>Grundklasse der Zuhörer einer Debug-Sitzung mit leeren Methoden zum Überschreiben.</summary>
/// <remarks>
/// Grundklasse der Zuhörer einer Debug-Sitzung (IAtlasDebugListener) für die Fenster und IDE-Teile des Debuggers
/// (#3093): leere Methoden zum Überschreiben, ohne Logik.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.Listener;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract;

type
  /// <summary>Zuhörer mit leeren Methoden zum Überschreiben.</summary>
  TAtlasDebugListener = class(TInterfacedObject, IAtlasDebugListener)
  public
    /// <inheritdoc/>
    procedure DebugStarted; virtual;
    /// <inheritdoc/>
    procedure DebugStopped(AStop: TAtlasDebugStop); virtual;
    /// <inheritdoc/>
    procedure DebugResumed; virtual;
    /// <inheritdoc/>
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
