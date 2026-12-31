/// <summary>Vertrag: Angaben der Debug-Sitzung für den Bericht an andere Module.</summary>
/// <remarks>
/// Atlas.IDE.Debugger.Debug.Adapters.ReportSource (#1276) baut daraus den Bericht und kennt die Open Tools API nicht;
/// das Hosting (Atlas.IDE.Debugger.Debug.Hosting.ReportAccess) liest sie. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.ReportAccess;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Exceptions,
  Atlas.IDE.Debugger.Debug.Contract.Note;

type
  /// <summary>Angaben der laufenden Debug-Sitzung für den Bericht.</summary>
  IAtlasDebugReportAccess = interface
    ['{E2A4517C-93B8-4D0F-8C61-7F5D3B9A0E14}']
    /// <summary>Prozess-ID des debuggten Programms; 0 ohne laufende Sitzung.</summary>
    function ProcessId: Cardinal;
    /// <summary>Gestartetes Projekt (.dproj) der Sitzung; '' ohne.</summary>
    function LaunchProject: string;
    /// <summary>Daten der Notiz zum Halt (#582); False ohne Halt.</summary>
    function NoteData(out AData: TAtlasDebugNoteData): Boolean;
    /// <summary>Feste Texte der Notiz in der Sprache der Oberfläche.</summary>
    function NoteTexts: TAtlasDebugNoteTexts;
    /// <summary>Dateiname der Notiz zum Halt um ATime.</summary>
    function NoteFileName(ATime: TDateTime): string;
    /// <summary>Exception-Verlauf der Sitzung (#517); nil ohne.</summary>
    function History: IAtlasDebugExceptionHistory;
  end;

implementation

end.
