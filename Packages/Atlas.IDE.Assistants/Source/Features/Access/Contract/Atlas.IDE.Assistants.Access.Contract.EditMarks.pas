/// <summary>Randmarken an Zeilen, die ein KI-Assistent geändert hat (#2616), wie die Rinne sie liest.</summary>
/// <remarks>
/// Der Eingang der Änderungen meldet jede angewendete Änderung über TAtlasEditedProc; die Schicht der Rinne führt die
/// Marken über IAtlasEditMarks nach und zeichnet sie. Umgesetzt in Atlas.IDE.Assistants.Access.Internals.EditMarks,
/// erreichbar über IAtlasAccessParts.Marks. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Assistants.Access.Contract.EditMarks;

interface

uses
  Atlas.Text.AssistantOrigin.Contract;

type
  /// <summary>Angewendete Änderung eines Assistenten an AFileName von ABefore nach AAfter; ASaved: der Eingang hat
  /// die Datei danach selbst gespeichert.</summary>
  TAtlasEditedProc = reference to procedure(const AFileName: string; const AOrigin: TAtlasAssistantOrigin;
    const ABefore, AAfter: string; ASaved: Boolean);

  TAtlasEditMark = record
    /// <summary>Zeile ab 0 im aktuellen Text.</summary>
    Line: Integer;
    /// <summary>Text der Zeile ohne Zeilenende, zum Nachprüfen im Editor.</summary>
    Text: string;
    Origin: TAtlasAssistantOrigin;
    /// <summary>Nummer des Assistenten (TAtlasAssistantSessions), -1 unbekannt.</summary>
    Assistant: Integer;
    At: TDateTime;
    /// <summary>Reine Löschung vor dieser Zeile: so viele Zeilen entfernt; sonst 0.</summary>
    Removed: Integer;
  end;

  /// <summary>Marken aller Dateien; sie wandern beim Tippen mit und gehen beim Speichern.</summary>
  IAtlasEditMarks = interface
    ['{16F380CD-1B0A-4ED2-92FF-2A5D878B66A0}']
    /// <summary>Änderung angewendet: Zeilen des neuen Blocks markieren, vorhandene Marken nachführen.</summary>
    procedure Edited(const AFileName: string; const AOrigin: TAtlasAssistantOrigin; const ABefore, AAfter: string;
      ASaved: Boolean; AAt: TDateTime);
    /// <summary>AFileName gespeichert: Marken weg, außer es ist das eigene Speichern des Eingangs.</summary>
    procedure Saved(const AFileName: string);
    /// <summary>Aktueller Text von AFileName: Marken nachführen.</summary>
    procedure Track(const AFileName, AText: string);
    /// <summary>Hat die Datei AFileName Marken?</summary>
    function HasMarks(const AFileName: string): Boolean;
    /// <summary>Marke an ALine (ab 0); mit AHasText nur, wenn ALineText noch der markierte Text ist.</summary>
    function MarkAt(const AFileName: string; ALine: Integer; const ALineText: string; AHasText: Boolean;
      out AMark: TAtlasEditMark): Boolean;
  end;

implementation

end.
