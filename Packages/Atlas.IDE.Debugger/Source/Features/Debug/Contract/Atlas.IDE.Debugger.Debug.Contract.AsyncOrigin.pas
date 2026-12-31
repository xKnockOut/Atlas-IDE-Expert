/// <summary>Herkunft eingereihter Methoden als Datentypen und Logik für das Hosting: Einreihstellen und gemerkte
/// Stapel.</summary>
/// <remarks>
/// Herkunft eingereihter Methoden (#859) als Datentypen für Logik und Hosting (#3093): Stellen im Quelltext, die
/// Arbeit einreihen, und der beim Einreihen gemerkte Stapel. Was Atlas daraus ableitet, rechnen
/// Atlas.IDE.Debugger.Debug.Internals.AsyncOrigin und .AsyncOriginFlow; das Hosting erreicht diese Logik über
/// TAtlasDebugAsyncOriginLogic (Atlas.IDE.Debugger.Debug.Hosting.Logic).</remarks>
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
    /// <summary>Lesezugriff für MaxPerSite.</summary>
    ['{7D3C9A15-2F84-4B6E-91D0-5A8E2C46B7F3}']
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

  /// <summary>Neuer, leerer Speicher für gemerkte Stapel.</summary>
  TAtlasAsyncOriginsFactory = reference to function: IAtlasAsyncOrigins;

  /// <summary>Aufrufstellen in AText (Quelltext von AFileName).</summary>
  TAtlasAsyncSitesFind = reference to function(const AFileName, AText: string): TAtlasAsyncSiteList;

  /// <summary>Erste Aufrufstelle, deren Aufruf in Zeile ALine (1-basiert) von AFileName beginnt; -1 ohne.</summary>
  TAtlasAsyncSitesSiteOnLine = reference to function(const ASites: TAtlasAsyncSiteList; const AFileName: string;
    ALine: Integer): Integer;

  /// <summary>„TThread.Queue“, „TTask.Run“, …</summary>
  TAtlasAsyncSitesKindName = reference to function(AKind: TAtlasAsyncKind): string;

  /// <summary>Oberster Rahmen in AFrames, der in der anonymen Methode einer Aufrufstelle steht, ASite deren
  /// Index; -1 ohne.</summary>
  TAtlasAsyncSitesOriginFrame = reference to function(const ASites: TAtlasAsyncSiteList;
    const AFrames: TAtlasDebugFrames; out ASite: Integer): Integer;

  /// <summary>Quelltext des Projekts, in dem Aufrufstellen stehen können (.pas, .dpr)?</summary>
  TAtlasAsyncOriginFlowIsSource = reference to function(const AFileName: string): Boolean;

  /// <summary>Neu zuordnen? Weitere Halte desselben Threads (AThreadId) an derselben Stelle (ASite) behalten die
  /// Zuordnung (AHas, AShownThread, AShownSite).</summary>
  TAtlasAsyncOriginFlowReassigns = reference to function(AHas: Boolean; AShownThread: Cardinal; AShownSite: Integer;
    AThreadId: Cardinal; ASite: Integer): Boolean;

  TAtlasAsyncOriginFlowReportOf = reference to function(AFound, ACallStackShown: Boolean): TAtlasOriginReport;

  /// <summary>Rahmen zur Zeile AItemId des Ergebnisfensters; -1 ohne Herkunft (AFound) oder außerhalb von ACount.
  /// </summary>
  TAtlasAsyncOriginFlowFrameOf = reference to function(AFound: Boolean; const AItemId: string;
    ACount: Integer): Integer;

  /// <summary>Logik der Herkunft eingereihter Methoden für das Hosting.</summary>
  TAtlasDebugAsyncOriginLogic = record
    /// <summary>Neuer Speicher für gemerkte Stapel (TAtlasAsyncOriginStore).</summary>
    NewOrigins: TAtlasAsyncOriginsFactory;
    /// <summary>Aufrufstellen in AText (Quelltext von AFileName).</summary>
    FindSites: TAtlasAsyncSitesFind;
    /// <summary>Erste Aufrufstelle, deren Aufruf in Zeile ALine (1-basiert) von AFileName beginnt; -1 ohne.</summary>
    SiteOnLine: TAtlasAsyncSitesSiteOnLine;
    /// <summary>„TThread.Queue“, „TTask.Run“, …</summary>
    KindName: TAtlasAsyncSitesKindName;
    /// <summary>Oberster Rahmen in AFrames, der in der anonymen Methode einer Aufrufstelle steht, ASite deren
    /// Index; -1 ohne.</summary>
    OriginFrame: TAtlasAsyncSitesOriginFrame;
    /// <summary>Quelltext des Projekts, in dem Aufrufstellen stehen können (.pas, .dpr)?</summary>
    IsSource: TAtlasAsyncOriginFlowIsSource;
    /// <summary>Neu zuordnen? Weitere Halte desselben Threads (AThreadId) an derselben Stelle (ASite) behalten die
    /// Zuordnung (AHas, AShownThread, AShownSite).</summary>
    Reassigns: TAtlasAsyncOriginFlowReassigns;
    ReportOf: TAtlasAsyncOriginFlowReportOf;
    /// <summary>Rahmen zur Zeile AItemId des Ergebnisfensters; -1 ohne Herkunft (AFound) oder außerhalb von ACount.
    /// </summary>
    FrameOf: TAtlasAsyncOriginFlowFrameOf;
  end;

implementation

function TAtlasAsyncSite.Contains(ALine: Integer): Boolean;
begin
  Result := (ALine >= Line) and (ALine <= EndLine);
end;

end.
