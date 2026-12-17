/// <summary>Zugang des Hostings zur Logik des Debuggers über Plätze je Bereich.</summary>
/// <remarks>
/// Zugang des Hostings zur Logik des Debuggers (#3093): Hosting (VCL- und IDE-Code) ruft die Root des Features nie
/// direkt auf. Jeder Bereich beschreibt die Logik, die seine Fenster und IDE-Teile brauchen, als Record mit
/// Methodenreferenzen bzw. Fabriken für Interfaces in seinem Contract (Atlas.IDE.Debugger.Debug.Contract.*); die
/// Composition des Bereichs (Atlas.IDE.Debugger.Debug.Composition.*) füllt ihn mit der Root-Implementierung und legt
/// ihn hier ab, die Shell ruft sie beim Anmelden des Moduls und nimmt ihn beim Abmelden zurück (Regel 3).
/// Jede Ausprägung TAtlasDebugLogic&lt;T&gt; hat ihren eigenen Platz. Nur im Hauptthread setzen.
/// Jeder Bereich benennt seine Ausprägung hier (TAtlasDebug&lt;Bereich&gt;Slot); nur über diesen Namen zugreifen: Free
/// Pascal legt sonst je Unit eine eigene Ausprägung mit eigenen Klassenvariablen an. Die Plätze der Werte und
/// Auswertung (Teil B) benennt Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.Logic;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.CallStack;

type
  /// <summary>Platz für die Logik eines Bereichs: T ist der Record aus seinem Contract.</summary>
  TAtlasDebugLogic<T: record> = class
  private class var
    FLogic: T;
    FSet: Boolean;
  public
    /// <summary>Logik setzen (Composition beim Anmelden).</summary>
    class procedure Use(const ALogic: T); static;
    /// <summary>Logik zurücknehmen (Composition beim Abmelden); danach gilt Default(T).</summary>
    class procedure Release; static;
    /// <summary>Gesetzte Logik; Default(T) vor Use und nach Release.</summary>
    class function Get: T; static;
    /// <summary>Ist die Logik gesetzt?</summary>
    class function Assigned: Boolean; static;
  end;

  /// <summary>Logik des Aufrufstapels.</summary>
  TAtlasDebugCallStackSlot = TAtlasDebugLogic<TAtlasDebugCallStackLogic>;
















implementation

{ TAtlasDebugLogic<T> }

class procedure TAtlasDebugLogic<T>.Use(const ALogic: T);
begin
  FLogic := ALogic;
  FSet := True;
end;

class procedure TAtlasDebugLogic<T>.Release;
begin
  FLogic := Default(T);
  FSet := False;
end;

class function TAtlasDebugLogic<T>.Get: T;
begin
  Result := FLogic;
end;

class function TAtlasDebugLogic<T>.Assigned: Boolean;
begin
  Result := FSet;
end;

end.
