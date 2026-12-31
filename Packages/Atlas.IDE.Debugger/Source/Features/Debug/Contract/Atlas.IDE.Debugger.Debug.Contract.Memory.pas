/// <summary>Speicherverlauf als Vertrag: Reihen, Messungen, Marken, Zuwachs, der Verlauf IAtlasMemoryTimeline und
/// Logik.</summary>
/// <remarks>
/// Speicherverlauf (#858) als Vertrag für Logik und Hosting (#3093): Reihen, Messungen, Marken, Zuwachs, der Verlauf
/// IAtlasMemoryTimeline, die Messwerte IAtlasMemoryCounters und die Logik IAtlasDebugMemoryLogic. Gerechnet wird in
/// Atlas.IDE.Debugger.Debug.Internals.MemoryTimeline, gemessen in .MemoryCounters; das Hosting erreicht sie über
/// TAtlasDebugMemorySlot (Atlas.IDE.Debugger.Debug.Hosting.RunLogic).</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.Memory;

interface

uses
  System.SysUtils;

type
  {$SCOPEDENUMS ON}
  TAtlasMemorySeries = (PrivateBytes, WorkingSet, Handles, GdiObjects, UserObjects);
  TAtlasMemoryMarkKind = (Stop, Exception, Custom);
  {$SCOPEDENUMS OFF}

  TAtlasMemoryValues = array[TAtlasMemorySeries] of Int64;

  TAtlasMemorySample = record
    /// <summary>Millisekunden seit Beginn der Sitzung.</summary>
    AtMs: Int64;
    Values: TAtlasMemoryValues;
  end;

  TAtlasMemoryMark = record
    AtMs: Int64;
    Kind: TAtlasMemoryMarkKind;
    Name: string;
  end;

  TAtlasMemoryGrowth = record
    /// <summary>False, wenn im Bereich weniger als zwei Messungen liegen.</summary>
    Valid: Boolean;
    FromMs: Int64;
    ToMs: Int64;
    Deltas: TAtlasMemoryValues;
    /// <summary>Dauer des Zuwachses in Millisekunden.</summary>
    function DurationMs: Int64;
  end;

  /// <summary>Verlauf der Messungen einer Sitzung mit Marken.</summary>
  IAtlasMemoryTimeline = interface
    ['{8F14D6B2-0C3A-4E59-B7A1-3D92E5C0F481}']
    /// <summary>Vergisst Messungen und Marken (neue Sitzung).</summary>
    procedure Clear;
    /// <summary>Hängt eine Messung an; über der Höchstzahl fallen die ältesten weg.</summary>
    procedure AddSample(const ASample: TAtlasMemorySample);
    /// <summary>Setzt eine Marke der Art AKind zur Zeit AAtMs (ms seit Sitzungsbeginn) mit dem Namen AName.</summary>
    procedure AddMark(AAtMs: Int64; AKind: TAtlasMemoryMarkKind; const AName: string);
    /// <summary>Zuwachs zwischen der ersten Messung ab AFromMs und der letzten bis AToMs (Reihenfolge egal).
    /// </summary>
    function Growth(AFromMs, AToMs: Int64): TAtlasMemoryGrowth;
    /// <summary>Größter Wert der Reihe; 0 ohne Messung.</summary>
    function MaxOf(ASeries: TAtlasMemorySeries): Int64;
    /// <summary>Verlauf als CSV (Komma, Punkt als Dezimaltrenner) mit Kopfzeile.</summary>
    function ToCsv: string;
    /// <summary>Lesezugriff für Count.</summary>
    function GetCount: Integer;
    /// <summary>Lesezugriff für Samples.</summary>
    function GetSample(AIndex: Integer): TAtlasMemorySample;
    /// <summary>Lesezugriff für MarkCount.</summary>
    function GetMarkCount: Integer;
    /// <summary>Lesezugriff für Marks.</summary>
    function GetMark(AIndex: Integer): TAtlasMemoryMark;
    /// <summary>Anzahl der Messungen.</summary>
    property Count: Integer read GetCount;
    /// <summary>Messung AIndex (ab 0, älteste zuerst).</summary>
    property Samples[AIndex: Integer]: TAtlasMemorySample read GetSample; default;
    /// <summary>Anzahl der Marken.</summary>
    property MarkCount: Integer read GetMarkCount;
    /// <summary>Marke AIndex (ab 0).</summary>
    property Marks[AIndex: Integer]: TAtlasMemoryMark read GetMark;
  end;

  /// <summary>Aktuelle Speicherwerte eines Prozesses. Die Freigabe schließt den Prozess.</summary>
  IAtlasMemoryCounters = interface
    ['{7B2F544D-9594-4531-996B-9E59ED462D7C}']
    /// <summary>Prozess AProcessId öffnen (ein offener wird vorher geschlossen); False, wenn Windows ihn nicht
    /// herausgibt (LastError nennt den Grund).</summary>
    function Open(AProcessId: Cardinal): Boolean;
    /// <summary>Schließt den Prozess.</summary>
    procedure Close;
    /// <summary>Aktuelle Werte; False, wenn kein Prozess offen ist oder er schon beendet ist.</summary>
    function Read(out AValues: TAtlasMemoryValues): Boolean;
    /// <summary>Ist ein Prozess geöffnet?</summary>
    function IsOpen: Boolean;
    /// <summary>Fehlercode des letzten Öffnens oder Messens.</summary>
    function LastError: Cardinal;
  end;

  /// <summary>Logik des Speicherverlaufs für das Hosting.</summary>
  IAtlasDebugMemoryLogic = interface
    ['{42BD0D42-8BAD-4175-A151-38910AA89D1F}']
    /// <summary>Neuer, leerer Verlauf.</summary>
    function NewTimeline: IAtlasMemoryTimeline;
    /// <summary>Bytes lesbar (KB, MB, GB).</summary>
    function Bytes(AValue: Int64; const AFormat: TFormatSettings): string;
    /// <summary>Wert einer Reihe lesbar; Signed mit Vorzeichen.</summary>
    function Value(ASeries: TAtlasMemorySeries; AValue: Int64; const AFormat: TFormatSettings): string;
    /// <summary>Wert einer Reihe lesbar; Signed mit Vorzeichen.</summary>
    function Signed(ASeries: TAtlasMemorySeries; AValue: Int64; const AFormat: TFormatSettings): string;
    /// <summary>Neue Messung, noch ohne Prozess; nil ohne Windows.</summary>
    function NewCounters: IAtlasMemoryCounters;
  end;

implementation

{ TAtlasMemoryGrowth }

function TAtlasMemoryGrowth.DurationMs: Int64;
begin
  Result := ToMs - FromMs;
end;

end.
