/// <summary>Diagnoseausgabe unter Windows über OutputDebugString, ohne stdout zu berühren (Framework-Feature
/// Diagnostics).</summary>
/// <remarks>
/// stdout gehört ausschließlich dem LSP-Protokoll.</remarks>
unit Atlas.Windows.Diagnostics.DebugOutput;

interface

type
  /// <summary>Schreibt Diagnosemeldungen an den Debugger bzw. einen Debug-Output-Viewer.</summary>
  TDebugOutput = record
  public
    /// <summary>Schreibt AText mit dem Präfix „[Atlas] “ über OutputDebugString, sichtbar im Debugger oder in
    /// DebugView; stdout bleibt unberührt.</summary>
    class procedure Write(const AText: string); static;
  end;

implementation

uses
  Winapi.Windows;

{ TDebugOutput }

class procedure TDebugOutput.Write(const AText: string);
begin
  OutputDebugString(PChar('[Atlas] ' + AText));
end;

end.
