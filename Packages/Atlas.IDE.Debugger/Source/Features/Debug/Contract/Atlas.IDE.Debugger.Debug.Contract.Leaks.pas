/// <summary>Fenster „Atlas-Lecks“ als Vertrag: Leckbericht, Verlauf, Zeilen, Befehl des Servers und Logik.</summary>
/// <remarks>
/// Fenster „Atlas-Lecks“ (#1875) als Vertrag für Logik und Hosting (#3093): Leckbericht einer Sitzung, Stand des
/// letzten Laufs, Zeilen des Fensters, der Befehl des Servers und die Logik IAtlasDebugLeaksLogic. Gerechnet wird in
/// Atlas.IDE.Debugger.Debug.Internals.LeakCapture, .LeakView und .LeakFlow, gelesen und geschrieben in .LeakWindows und
/// .LeakHistory; das Hosting erreicht sie über TAtlasDebugLeaksSlot
/// (Atlas.IDE.Debugger.Debug.Hosting.RunLogic).</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.Leaks;

interface

uses
  Atlas.Text.LeakReport.Contract;

const
  /// <summary>Befehl des Servers: Kandidaten für die Stellen eines Lecks.</summary>
  cAtlasLeakCandidatesCommand = 'atlas.server.leakCandidates';

type
  {$SCOPEDENUMS ON}
  TAtlasLeakSource = (None, MessageBox, LogFile);
  TAtlasLeakRowKind = (Name, Place, Group, Hint);
  /// <summary>Was ein Doppelklick auf eine Zeile öffnet: nichts, den Kandidaten des Servers, die Erzeugungsstelle
  /// einer Gruppe.</summary>
  TAtlasLeakOpen = (None, Place, Site);
  {$SCOPEDENUMS OFF}

  TAtlasLeakCapture = record
    Source: TAtlasLeakSource;
    Text: string;
    /// <summary>Logdatei; '' beim Meldungsfenster.</summary>
    FileName: string;
    Report: TLeakReport;
    /// <summary>Enthält der Bericht keine Lecks?</summary>
    function IsEmpty: Boolean;
  end;

  /// <summary>Stand des letzten Laufs: Zahl je Name und als bekannt markierte Namen.</summary>
  TAtlasLeakHistory = record
    Names: TArray<string>;
    Counts: TArray<Integer>;
    Known: TArray<string>;
    /// <summary>Wie oft das Leck AName in früheren Läufen auftrat; 0 ohne.</summary>
    function CountOf(const AName: string): Integer;
    /// <summary>Hat der Benutzer das Leck AName als bekannt markiert?</summary>
    function IsKnown(const AName: string): Boolean;
    /// <summary>Stelle von AName in ANames ohne Groß-/Kleinschreibung; -1 ohne.</summary>
    class function IndexOfName(const ANames: TArray<string>; const AName: string): Integer; static;
  end;

  /// <summary>Eine Zeile des Fensters: Name aus dem Bericht mit Vergleich zum letzten Lauf.</summary>
  TAtlasLeakEntry = record
    Name: string;
    Kind: TLeakKind;
    Count: Integer;
    /// <summary>Zahl im letzten Lauf; 0 ohne.</summary>
    PreviousCount: Integer;
    /// <summary>Im letzten Lauf nicht dabei oder seitdem mehr geworden.</summary>
    IsNew: Boolean;
    Known: Boolean;
  end;

  /// <summary>Kandidat des Servers; Zeile und Zeichen 0-basiert.</summary>
  TAtlasLeakPlace = record
    ClassName: string;
    FileName: string;
    Line: Integer;
    Character: Integer;
    /// <summary>Bewertung wie der Server sie nennt (neverFreed, returned …).</summary>
    Rating: string;
    Target: string;
    Routine: string;
  end;

  TAtlasLeakRow = record
    Kind: TAtlasLeakRowKind;
    /// <summary>Zeile des Namens (Kind = Name) bzw. der Name, zu dem die Stelle gehört.</summary>
    Entry: TAtlasLeakEntry;
    /// <summary>Stellen unter dem Namen (Kind = Name): Kandidaten oder Gruppen.</summary>
    PlaceCount: Integer;
    Place: TAtlasLeakPlace;
    Group: TLeakGroup;
  end;

  /// <summary>Erster Fenstertext mit einem Leckbericht; False ohne.</summary>
  TAtlasLeakFromTexts = reference to function(const ATexts: TArray<string>; out ACapture: TAtlasLeakCapture):
    Boolean;
  /// <summary>Zeilen zum Bericht mit Vergleich zur Vorgeschichte.</summary>
  TAtlasLeakCompare = reference to function(const AReport: TLeakReport; const AHistory: TAtlasLeakHistory):
    TArray<TAtlasLeakEntry>;
  /// <summary>Neuer Stand nach einem Lauf: Zahlen aus dem Bericht, bekannte Namen bleiben.</summary>
  TAtlasLeakNextHistory = reference to function(const AReport: TLeakReport; const AHistory: TAtlasLeakHistory):
    TAtlasLeakHistory;
  /// <summary>Vorgeschichte für den Vergleich; ohne Vergleich gilt jeder Name als bisher unbekannt.</summary>
  TAtlasLeakCompared = reference to function(const AHistory: TAtlasLeakHistory; ACompare: Boolean):
    TAtlasLeakHistory;
  /// <summary>Zeilen des Fensters in der Reihenfolge der Einträge.</summary>
  TAtlasLeakRows = reference to function(const AEntries: TArray<TAtlasLeakEntry>;
    const APlaces: TArray<TAtlasLeakPlace>; const AGroups: TArray<TLeakGroup>; AHideKnown: Boolean):
    TArray<TAtlasLeakRow>;

  /// <summary>Logik des Fensters „Atlas-Lecks“ für das Hosting.</summary>
  IAtlasDebugLeaksLogic = interface
    ['{D793B986-2EAF-4410-B09B-A720E84B2478}']
    /// <summary>Logdatei von FastMM4/FastMM5 zur EXE.</summary>
    function LogFileOf(const AText: string): string;
    /// <summary>Erster Text mit einem Leckbericht; False ohne.</summary>
    function FromWindowTexts(const ATexts: TArray<string>; out ACapture: TAtlasLeakCapture): Boolean;
    /// <summary>Logdatei, wenn sie nach AStarted geschrieben wurde und einen Bericht enthält.</summary>
    function FromLogFile(const AFileName, AText: string; AWritten, AStarted: TDateTime;
      out ACapture: TAtlasLeakCapture): Boolean;
    /// <summary>Logdatei mit Stapeln vor dem Meldungsfenster, sonst das Meldungsfenster, sonst die Logdatei.</summary>
    function Choose(const ABox, ALog: TAtlasLeakCapture): TAtlasLeakCapture;
    /// <summary>Zeilen zu AReport mit Vergleich zu AHistory, in der Reihenfolge des Berichts.</summary>
    function Compare(const AReport: TLeakReport; const AHistory: TAtlasLeakHistory): TArray<TAtlasLeakEntry>;
    /// <summary>Neuer Stand nach einem Lauf: Zahlen aus AReport, bekannte Namen bleiben.</summary>
    function NextHistory(const AReport: TLeakReport; const AHistory: TAtlasLeakHistory): TAtlasLeakHistory;
    /// <summary>AName als bekannt markieren oder die Markierung aufheben.</summary>
    function MarkKnown(const AHistory: TAtlasLeakHistory; const AName: string; AKnown: Boolean): TAtlasLeakHistory;
    /// <summary>Dateiname des Stands je Konfiguration und Plattform (ohne Ordner).</summary>
    function HistoryFileName(const AFirst, ASecond: string): string;
    /// <summary>Datei der Vorgeschichte aus Projekt, Ordner und Name; '' ohne Projekt.</summary>
    function HistoryPath(const AProject, AFolder, AName: string): string;
    /// <summary>Was ein Doppelklick auf die Zeile öffnet.</summary>
    function OpenOf(const ARow: TAtlasLeakRow): TAtlasLeakOpen;
    /// <summary>Rahmen der Erzeugungsstelle einer Gruppe.</summary>
    function SiteOf(const ARow: TAtlasLeakRow): TLeakFrame;
    /// <summary>Datei unter AFiles mit demselben Namen wie AFileName; '' ohne.</summary>
    function FileNamed(const AFiles: TArray<string>; const AFileName: string): string;
    /// <summary>Vorgeschichte für den Vergleich: ohne Vergleich (ACompare False) gilt jeder Name als bisher
    /// unbekannt, „bekannt“ bleibt.</summary>
    function Compared(const AHistory: TAtlasLeakHistory; ACompare: Boolean): TAtlasLeakHistory;
    /// <summary>„bekannt“ der Einträge nach AHistory.</summary>
    procedure ApplyKnown(var AEntries: TArray<TAtlasLeakEntry>; const AHistory: TAtlasLeakHistory);
    /// <summary>Statuszeile: Zusammenfassung, dahinter ein Hinweis.</summary>
    function StatusWith(const AFirst, ASecond: string): string;
    /// <summary>Argumente für cAtlasLeakCandidatesCommand aus Projekt und Text des Berichts.</summary>
    function CandidateArguments(const AFirst, ASecond: string): string;
    /// <summary>Kandidaten aus der Antwort des Servers; leer bei unlesbarer Antwort.</summary>
    function PlacesFromJson(const AJson: string): TArray<TAtlasLeakPlace>;
    /// <summary>Zeilen des Fensters in der Reihenfolge der Einträge.</summary>
    function Rows(const AEntries: TArray<TAtlasLeakEntry>; const APlaces: TArray<TAtlasLeakPlace>;
      const AGroups: TArray<TLeakGroup>; AHideKnown: Boolean): TArray<TAtlasLeakRow>;
    /// <summary>Gibt es eine Stelle zum Springen?</summary>
    function CanOpen(const ARow: TAtlasLeakRow): Boolean;
    /// <summary>Texte in den sichtbaren Dialogfenstern des Prozesses AProcessId; leer ohne Windows.</summary>
    function WindowTexts(AProcessId: Cardinal): TArray<string>;
    /// <summary>Stand des letzten Laufs aus AFileName; leer, wenn die Datei fehlt oder sich nicht lesen lässt.
    /// </summary>
    function ReadHistory(const AFileName: string): TAtlasLeakHistory;
    /// <summary>Schreibt den Stand nach AFileName; ohne Dateiname oder Schreibrecht geschieht nichts.</summary>
    procedure WriteHistory(const AFileName: string; const AHistory: TAtlasLeakHistory);
  end;

implementation

uses
  System.SysUtils;

{ TAtlasLeakCapture }

function TAtlasLeakCapture.IsEmpty: Boolean;
begin
  Result := (Source = TAtlasLeakSource.None) or Report.IsEmpty;
end;

{ TAtlasLeakHistory }

class function TAtlasLeakHistory.IndexOfName(const ANames: TArray<string>; const AName: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(ANames) do
  begin
    if SameText(ANames[mIndex], AName) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

function TAtlasLeakHistory.CountOf(const AName: string): Integer;
var
  mIndex: Integer;
begin
  mIndex := IndexOfName(Names, AName);
  Result := 0;
  if mIndex >= 0 then
  begin
    Result := Counts[mIndex];
  end;
end;

function TAtlasLeakHistory.IsKnown(const AName: string): Boolean;
begin
  Result := IndexOfName(Known, AName) >= 0;
end;

end.
