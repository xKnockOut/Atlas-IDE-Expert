/// <summary>Herkunft eingereihter Methoden als Datentypen und Logik für das Hosting: Einreihstellen und gemerkte
/// Stapel.</summary>
/// <remarks>
/// Herkunft eingereihter Methoden (#859) als Datentypen für Logik und Hosting (#3093): Stellen im Quelltext, die
/// Arbeit einreihen, und der beim Einreihen gemerkte Stapel. Was Atlas daraus ableitet, rechnen
/// Atlas.IDE.Debugger.Debug.Internals.AsyncOrigin und .AsyncOriginFlow; das Hosting erreicht diese Logik über
/// IAtlasDebugAsyncOriginLogic (Atlas.IDE.Debugger.Debug.Hosting.StopsLogic).</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.AsyncOrigin;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.CallStack;

{$SCOPEDENUMS ON}

type

  TAtlasAsyncKind = (Queue, Synchronize, ForceQueue, TaskRun, TaskCreate, ParallelFor);

  TAtlasAsyncSite = record
    FileName: string;
    /// <summary>Zeile des Aufrufs, 1-basiert.</summary>
    Line: Integer;
    /// <summary>Zeile der schließenden Klammer, 1-basiert.</summary>
    EndLine: Integer;
    Kind: TAtlasAsyncKind;
    /// <summary>Liegt ALine (1-basiert) zwischen Aufruf und schließender Klammer?</summary>
    function Contains(ALine: Integer): Boolean;
  end;

  TAtlasAsyncSiteList = TArray<TAtlasAsyncSite>;

  TAtlasAsyncEntry = record
    Site: Integer;
    ThreadId: Cardinal;
    /// <summary>Adresse der übergebenen Methode; 0 = unbekannt.</summary>
    Address: UInt64;
    /// <summary>Stapel der Einreihung, oberster Rahmen zuerst.</summary>
    Frames: TAtlasDebugFrames;
    Sequence: Int64;
  end;

  /// <summary>Meldung der Herkunft: keine gefunden, nur der Titel (das Fenster Atlas-Aufrufstapel zeigt den Stapel),
  /// Stapel im Ergebnisfenster.</summary>
  TAtlasOriginReport = (None, Title, Results);

  /// <summary>Gemerkte Stapel je Stelle; je Stelle höchstens MaxPerSite, die ältesten fallen heraus.</summary>
  IAtlasAsyncOrigins = interface
    ['{7D3C9A15-2F84-4B6E-91D0-5A8E2C46B7F3}']
    /// <summary>Lesezugriff für MaxPerSite.</summary>
    function GetMaxPerSite: Integer;
    /// <summary>Schreibzugriff für MaxPerSite.</summary>
    procedure SetMaxPerSite(AValue: Integer);
    /// <summary>Stapel AFrames merken, eingereiht an der Stelle ASite vom Thread AThreadId.</summary>
    procedure Add(ASite: Integer; AThreadId: Cardinal; AAddress: UInt64; const AFrames: TAtlasDebugFrames);
    /// <summary>Jüngsten Eintrag der Stelle ASite nehmen; False ohne.</summary>
    function Take(ASite: Integer; AAddress: UInt64; out AEntry: TAtlasAsyncEntry): Boolean;
    /// <summary>Anzahl der gemerkten Stapel.</summary>
    function Count: Integer;
    /// <summary>Alles vergessen.</summary>
    procedure Clear;
    /// <summary>Höchstzahl gemerkter Stapel je Einreihstelle; ältere fallen weg
    /// (debug.asyncOrigin.maxPerSite).</summary>
    property MaxPerSite: Integer read GetMaxPerSite write SetMaxPerSite;
  end;

  /// <summary>Logik der Herkunft eingereihter Methoden für das Hosting.</summary>
  IAtlasDebugAsyncOriginLogic = interface
    ['{29F61981-5192-4139-AB22-5B76F75CEBF2}']
    /// <summary>Neuer Speicher für gemerkte Stapel (TAtlasAsyncOriginStore).</summary>
    function NewOrigins: IAtlasAsyncOrigins;
    /// <summary>Aufrufstellen in AText (Quelltext von AFileName).</summary>
    function FindSites(const AFileName, AText: string): TAtlasAsyncSiteList;
    /// <summary>Erste Aufrufstelle, deren Aufruf in Zeile ALine (1-basiert) von AFileName beginnt; -1 ohne.</summary>
    function SiteOnLine(const ASites: TAtlasAsyncSiteList; const AFileName: string; ALine: Integer): Integer;
    /// <summary>„TThread.Queue“, „TTask.Run“, …</summary>
    function KindName(AKind: TAtlasAsyncKind): string;
    /// <summary>Oberster Rahmen in AFrames, der in der anonymen Methode einer Aufrufstelle steht, ASite deren
    /// Index; -1 ohne.</summary>
    function OriginFrame(const ASites: TAtlasAsyncSiteList; const AFrames: TAtlasDebugFrames;
      out ASite: Integer): Integer;
    /// <summary>Quelltext des Projekts, in dem Aufrufstellen stehen können (.pas, .dpr)?</summary>
    function IsSource(const AFileName: string): Boolean;
    /// <summary>Neu zuordnen? Weitere Halte desselben Threads (AThreadId) an derselben Stelle (ASite) behalten die
    /// Zuordnung (AHas, AShownThread, AShownSite).</summary>
    function Reassigns(AHas: Boolean; AShownThread: Cardinal; AShownSite: Integer; AThreadId: Cardinal;
      ASite: Integer): Boolean;
    /// <summary>Halt an einer Aufrufstelle gleich fortsetzen? Nur wenn allein der Haltepunkt von Atlas (AOwn) hielt: an
    /// der Zeile kein anderer (AForeign), dort endet kein Schritt (AAfterStep) und kein „Bis hier ausführen“
    /// (ARunTarget).</summary>
    function ResumesAtSite(AOwn, AForeign, AAfterStep, ARunTarget: Boolean): Boolean;
    /// <summary>Wie die Herkunft gemeldet wird: gefunden oder nicht, und ob das Fenster „Aufrufstapel“ sie schon
    /// zeigt.</summary>
    function ReportOf(AFound, ACallStackShown: Boolean): TAtlasOriginReport;
    /// <summary>Rahmen zur Zeile AItemId des Ergebnisfensters; -1 ohne Herkunft (AFound) oder außerhalb von ACount.
    /// </summary>
    function FrameOf(AFound: Boolean; const AItemId: string; ACount: Integer): Integer;
  end;

implementation

function TAtlasAsyncSite.Contains(ALine: Integer): Boolean;
begin
  Result := (ALine >= Line) and (ALine <= EndLine);
end;

end.
