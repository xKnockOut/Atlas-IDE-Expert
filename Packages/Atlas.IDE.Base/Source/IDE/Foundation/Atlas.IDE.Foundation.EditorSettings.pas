unit Atlas.IDE.Foundation.EditorSettings;

// Schalter der Problem-Markierungen aus den wirksamen Einstellungen (TAtlasIdeSettings), für häufige Abfragen beim
// Zeichnen: Markierungen, Zeilen sofort folgen, Fehlertext am Zeilenende. Jeder Schalter gilt nur mit
// eingeschaltetem Plugin; gelesen wird ohne Kopie des Einstellungsrecords (TAtlasIdeSettings.CurrentRef). Die
// Schalter der Editor-Funktionen liest TAtlasEditorSettings (Atlas.IDE.EditorSettings.Reader, #2929). Nur im
// Hauptthread.

interface

uses
  Atlas.Plugin.Problems.InlineHints;

type
  TAtlasIdeEditorSettings = class
  public
    /// <summary>Plugin eingeschaltet und Problem-Markierungen an; ohne Kopie des Einstellungsrecords.</summary>
    class function ProblemMarksOn: Boolean; static;
    /// <summary>Plugin eingeschaltet und Marken folgen ihrer Zeile sofort (#1818, editor.trackLines); ohne Kopie des
    /// Einstellungsrecords.</summary>
    class function TrackLinesOn: Boolean; static;
    /// <summary>Fehlertext am Zeilenende (#509); Off, wenn das Plugin oder die Problem-Markierungen aus sind.
    /// </summary>
    class function InlineDiagnosticsMode: TAtlasInlineDiagnosticsMode; static;
  end;

implementation

uses
  Atlas.Core.Problems.Switches,
  Atlas.IDE.Foundation.Settings;

class function TAtlasIdeEditorSettings.ProblemMarksOn: Boolean;
begin
  Result := TAtlasIdeSettings.CurrentRef.ProblemMarksOn;
end;

class function TAtlasIdeEditorSettings.TrackLinesOn: Boolean;
begin
  Result := TAtlasIdeSettings.CurrentRef.TrackLinesOn;
end;

class function TAtlasIdeEditorSettings.InlineDiagnosticsMode: TAtlasInlineDiagnosticsMode;
begin
  Result := TAtlasProblemSwitches.InlineDiagnostics(TAtlasIdeSettings.CurrentRef^);
end;

end.
