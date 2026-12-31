/// <summary>Wann sich „Atlas-Start“ von selbst öffnet.</summary>
/// <remarks>
/// Entscheidung nach dem Schließen eines Projekts (#1114), ohne VCL und Open Tools API: Die Shell liest Einstellungen
/// und Zustand der IDE und öffnet das Fenster.</remarks>
unit Atlas.IDE.Welcome.Core.AutoOpen;

interface

type
  /// <summary>Wann sich „Atlas-Start“ von selbst öffnet, nachdem ein Projekt geschlossen wurde (#1114).</summary>
  TAtlasWelcomeAutoOpen = record
    /// <summary>True, wenn das Fenster jetzt öffnen soll: Willkommensseite (AEnabled) und
    /// welcomePage.openWhenNoProject (AWhenNoProject) an, kein Projekt mehr offen (AOpenProjects = 0; negativ =
    /// unbekannt), die IDE läuft (AIdeRunning, nicht beim Beenden) und das Fenster ist noch nicht sichtbar
    /// (AShowing).</summary>
    class function AfterProjectClosed(AEnabled, AWhenNoProject: Boolean; AOpenProjects: Integer;
      AIdeRunning, AShowing: Boolean): Boolean; static;
  end;

implementation

{ TAtlasWelcomeAutoOpen }

class function TAtlasWelcomeAutoOpen.AfterProjectClosed(AEnabled, AWhenNoProject: Boolean; AOpenProjects: Integer;
  AIdeRunning, AShowing: Boolean): Boolean;
begin
  Result := AEnabled and AWhenNoProject and (AOpenProjects = 0) and AIdeRunning and not AShowing;
end;

end.
