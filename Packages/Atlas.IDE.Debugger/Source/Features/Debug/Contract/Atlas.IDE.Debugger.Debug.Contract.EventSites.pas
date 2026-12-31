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
    /// <summary>Stellen zu AEntry, gleiche Texte zuerst; False, solange der Server nicht geantwortet hat.</summary>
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

  /// <summary>Neuer, leerer Zwischenspeicher.</summary>
  TAtlasEventSitesFactory = reference to function: IAtlasEventSites;

  /// <summary>Logik der Ausgabestellen für das Hosting.</summary>
  TAtlasDebugEventSitesLogic = record
    /// <summary>Neuer, leerer Zwischenspeicher (TAtlasEventSites).</summary>
    NewEventSites: TAtlasEventSitesFactory;
  end;

const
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
