/// <summary>Die Vergleichsfenster des Moduls zusammen starten und anhalten: „Atlas-Vergleich“ und
/// „Atlas-Formularvergleich“.</summary>
/// <remarks>
/// Teil der Komposition: startet den Vergleich nach Klassen und Methoden (#2055, TAtlasVcsShellUnitCompare) und den
/// Formularvergleich (#2583, TAtlasVcsShellFormCompare) und reicht Einstellungen und Thema an sie weiter. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Shell.Comparisons;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.VersionControl;

type
  /// <summary>Startet und beendet die Vergleichsfenster.</summary>
  TAtlasVcsShellComparisons = class
  public
    /// <summary>Meldet beide Fenster an; AScope bindet ihre Aufrufe an das Modul, AVcs liest die Stände.</summary>
    class procedure Start(const AScope: IAtlasModuleScope; const AVcs: IAtlasVcsService); static;
    /// <summary>Gibt beide Fenster frei; danach erreicht sie nichts mehr.</summary>
    class procedure Stop; static;
    /// <summary>Die Einstellungen haben sich geändert.</summary>
    class procedure ApplySettings; static;
    /// <summary>Das Thema der IDE hat gewechselt.</summary>
    class procedure ThemeChanged; static;
  end;

implementation

uses
  Atlas.IDE.VersionControl.Shell.FormCompare,
  Atlas.IDE.VersionControl.Shell.UnitCompare;

{ TAtlasVcsShellComparisons }

class procedure TAtlasVcsShellComparisons.Start(const AScope: IAtlasModuleScope; const AVcs: IAtlasVcsService);
begin
  TAtlasVcsShellUnitCompare.Start(AScope, AVcs);
  TAtlasVcsShellFormCompare.Start(AScope, AVcs);
end;

class procedure TAtlasVcsShellComparisons.Stop;
begin
  TAtlasVcsShellFormCompare.Stop;
  TAtlasVcsShellUnitCompare.Stop;
end;

class procedure TAtlasVcsShellComparisons.ApplySettings;
begin
  TAtlasVcsShellUnitCompare.ApplySettings;
end;

class procedure TAtlasVcsShellComparisons.ThemeChanged;
begin
  TAtlasVcsShellFormCompare.ThemeChanged;
  TAtlasVcsShellUnitCompare.ThemeChanged;
end;

end.
