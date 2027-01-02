/// <summary>Vertrag der Ausgabestellen im Ereignisprotokoll: Stelle, Anfrage und Zwischenspeicher je Text.</summary>
/// <remarks>
/// Vertrag der Ausgabestellen im Ereignisprotokoll (#4002) für das Hosting: Zu einer Ausgabe ohne eigenes Sprungziel
/// nennt der Server die Aufrufe, die den Text schreiben (atlas.server.findOutputSource mit outputRoutines).
/// IAtlasEventSites merkt sich die Antworten je Text und bündelt offene Texte zu Anfragen; umgesetzt in
/// TAtlasEventSites (Atlas.IDE.Debugger.Debug.Internals.EventSites).</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.EventSites;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.EventLog;

type
  /// <summary>Aufruf, der einen Text ausgibt.</summary>
  TAtlasEventSite = record
    /// <summary>Vollständiger Pfad der Quelldatei.</summary>
    FileName: string;
    /// <summary>Zeile des Texts ab 0.</summary>
    Line: Integer;
    /// <summary>Zeichen des Texts ab 0.</summary>
    Character: Integer;
    /// <summary>Muster im Quelltext, z. B. „Verbindung zu %s getrennt“.</summary>
    Pattern: string;
    /// <summary>Kurzform für Spalte und Menü: „Unit:Zeile“, Zeile ab 1.</summary>
    function Place: string;
    /// <summary>Zeile im Auswahlmenü: Stelle und Vorschau ASourceLine der Zeile im Quelltext, höchstens
    /// cAtlasEventSiteMaxPreview Zeichen; ohne Quelltext das Muster.</summary>
    function MenuText(const ASourceLine: string): string;
  end;

  /// <summary>Anfrage an den Server zu höchstens cMaxLines Texten.</summary>
  TAtlasEventSiteRequest = record
    /// <summary>Kennung; die Antwort nennt sie wieder, damit eine überholte wirkungslos bleibt.</summary>
    Id: Integer;
    /// <summary>Argumente für atlas.server.findOutputSource.</summary>
    ArgumentsJson: string;
  end;

  /// <summary>Was eine Antwort des Servers gebracht hat.</summary>
  TAtlasEventSiteAnswer = record
    /// <summary>Sie gehört zur laufenden Anfrage; eine überholte ändert nichts.</summary>
    Current: Boolean;
    /// <summary>Stellen sind dazugekommen oder anders: Die Liste muss neu gezeichnet werden.</summary>
    Changed: Boolean;
    /// <summary>Endgültig. False ohne Antwort und solange der Server seinen Index aufbaut; die Texte sind dann wieder
    /// vorgemerkt.</summary>
    Complete: Boolean;
  end;

  /// <summary>Zwischenspeicher der Ausgabestellen je Text; höchstens eine Anfrage ist unterwegs.</summary>
  IAtlasEventSites = interface
    ['{5B0C1E7A-9D42-4F16-8A3E-6C27F1D9B048}']
    /// <summary>Eigene Ausgabe-Routinen aus ARoutines (durch „;“ getrennt); geänderte vergessen alle Stellen.
    /// </summary>
    procedure SetRoutines(const ARoutines: string);
    /// <summary>Stellen zu AEntry, gleiche Texte zuerst, höchstens cAtlasEventSiteMaxShown und eine weitere (dann gibt
    /// es mehr, als zu zeigen sind); False, solange der Server nicht geantwortet hat.</summary>
    function TryGet(const AEntry: TAtlasEventEntry; out ASites: TArray<TAtlasEventSite>): Boolean;
    /// <summary>Merkt den Text von AEntry für die nächste Anfrage vor. AForce auch, wenn der Text selbst Datei und
    /// Zeile nennt. False, wenn es nichts zu fragen gibt (andere Art, leer, schon bekannt).</summary>
    function Want(const AEntry: TAtlasEventEntry; AForce: Boolean): Boolean;
    /// <summary>Anfrage zu den zuletzt vorgemerkten Texten; ältere kommen in die nächste. False ohne Texte oder
    /// solange eine Anfrage läuft.</summary>
    function NextRequest(out ARequest: TAtlasEventSiteRequest): Boolean;
    /// <summary>Antwort AJson zur Anfrage AId übernehmen; '' = keine Antwort. Ohne Antwort und solange der Server
    /// seinen Index aufbaut, merkt sie die Texte wieder vor.</summary>
    function Accept(AId: Integer; const AJson: string): TAtlasEventSiteAnswer;
    /// <summary>Vergisst alle Stellen, Vormerkungen und die laufende Anfrage.</summary>
    procedure Clear;
  end;

  {$SCOPEDENUMS ON}
  /// <summary>Was mit einem Sprung geschieht, der auf die Antwort des Servers wartet.</summary>
  TAtlasEventSiteOutcome = (
    /// <summary>Nichts: Niemand wartet, der Text war noch nicht in der Anfrage oder die Antwort kam zu spät.</summary>
    Nothing,
    /// <summary>Zu den gefundenen Stellen springen, auch wenn es keine gibt.</summary>
    Choose,
    /// <summary>Melden, dass der Server das Projekt noch einliest.</summary>
    Indexing,
    /// <summary>Melden, dass der Server nicht läuft.</summary>
    NoServer);
  {$SCOPEDENUMS OFF}

  /// <summary>Ein Sprung zur Ausgabestelle, der auf die Antwort des Servers wartet.</summary>
  IAtlasEventSiteWait = interface
    ['{0E5B7C3A-6F14-4D29-9B8E-27A1D05C93F6}']
    /// <summary>Wartet ab ANow (Millisekunden wie GetTickCount64) auf die Stelle zu AEntry; ein früheres Warten
    /// entfällt.</summary>
    procedure Start(const AEntry: TAtlasEventEntry; ANow: UInt64);
    /// <summary>Niemand wartet mehr.</summary>
    procedure Stop;
    /// <summary>Eine Antwort ist um ANow in ASites übernommen. AComplete: endgültig; AReplied: Der Server hat
    /// geantwortet. Was mit dem wartenden Sprung geschieht, bei Choose mit den Stellen AFound.</summary>
    function Answered(const ASites: IAtlasEventSites; AComplete, AReplied: Boolean; ANow: UInt64;
      out AFound: TArray<TAtlasEventSite>): TAtlasEventSiteOutcome;
  end;

  /// <summary>Logik der Ausgabestellen für das Hosting.</summary>
  IAtlasDebugEventSitesLogic = interface
    ['{0494541E-6D5F-4F39-9E43-B162DC5FB3C6}']
    /// <summary>Neuer, leerer Zwischenspeicher (TAtlasEventSites).</summary>
    function NewEventSites: IAtlasEventSites;
    /// <summary>Neues Warten auf eine Stelle (TAtlasEventSiteWait); noch wartet niemand.</summary>
    function NewEventSiteWait: IAtlasEventSiteWait;
  end;

const
  /// <summary>So viele Stellen zeigen Spalte und Menü höchstens; TryGet liefert bei mehr genau eine weitere.</summary>
  cAtlasEventSiteMaxShown = 5;
  /// <summary>Kommt die Antwort später, springt ein wartender Sprung nicht mehr: Der Cursor ist dann woanders.
  /// </summary>
  cAtlasEventSiteJumpWithinMs = 5000;
  /// <summary>Längste Vorschau einer Quelltextzeile im Auswahlmenü.</summary>
  cAtlasEventSiteMaxPreview = 100;
  /// <summary>Arten, deren Text das Programm selbst ausgibt.</summary>
  cAtlasEventSiteKinds = [TAtlasEventKind.Output, TAtlasEventKind.Log];

implementation

uses
  System.SysUtils;

{ TAtlasEventSite }

function TAtlasEventSite.Place: string;
begin
  Result := ChangeFileExt(ExtractFileName(FileName.Replace('/', PathDelim)), '') + ':' + IntToStr(Line + 1);
end;

function TAtlasEventSite.MenuText(const ASourceLine: string): string;
var
  mPreview: string;
begin
  mPreview := Trim(ASourceLine);
  if mPreview = '' then
  begin
    mPreview := Pattern;
  end;
  if Length(mPreview) > cAtlasEventSiteMaxPreview then
  begin
    mPreview := TrimRight(Copy(mPreview, 1, cAtlasEventSiteMaxPreview - 1)) + '…';
  end;
  Result := Place + '   ' + mPreview;
end;

end.
