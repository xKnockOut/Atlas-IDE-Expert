/// <summary>Vertrag der Ablauf-Karte: Wechsel, Daten, ausgewertete Karte, Ansicht und Fenster „Atlas-Ablauf“.</summary>
/// <remarks>
/// Typen der Ablauf-Karte (Wechsel, Daten, ausgewertete Karte), gemeinsam für Logik und Fenster.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.Flow;

interface

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci;

type
  /// <summary>Ein Zustandswechsel eines Issues.</summary>
  TAtlasFlowChange = record
    /// <summary>ID der Aktivität beim Tracker (doppelte beim Nachladen); '' = unbekannt.</summary>
    Id: string;
    Key: string;
    Title: string;
    /// <summary>Zeitpunkt (UTC).</summary>
    Time: TDateTime;
    /// <summary>Anlage des Issues (UTC); 0 = unbekannt.</summary>
    Created: TDateTime;
    /// <summary>Zustand vorher bzw. nachher; '' = leer.</summary>
    FromState: string;
    ToState: string;
    /// <summary>Wechsel AId des Issues AKey zum Zeitpunkt ATime von AFrom nach ATo.</summary>
    class function Create(const AId, AKey: string; ATime: TDateTime; const AFrom, ATo: string): TAtlasFlowChange;
      static;
  end;

  /// <summary>Ein nicht erledigtes Issue mit seinem Zustand.</summary>
  TAtlasFlowIssue = record
    Key: string;
    Title: string;
    State: string;
    /// <summary>Anzeigename bzw. Login; '' ohne.</summary>
    Assignee: string;
    /// <summary>Anlage (UTC); 0 = unbekannt.</summary>
    Created: TDateTime;
    /// <summary>Mir zugewiesen.</summary>
    Mine: Boolean;
    /// <summary>Issue mit Kennung, Titel und Zustand.</summary>
    class function Create(const AKey, ATitle, AState: string): TAtlasFlowIssue; static;
  end;

  /// <summary>Rohdaten der Ablauf-Karte eines Projekts.</summary>
  TAtlasFlowData = record
  public const
    cVersion = 1;
  public
    /// <summary>Zeitpunkt des Abrufs (UTC).</summary>
    Fetched: TDateTime;
    /// <summary>Zeitraum in Tagen.</summary>
    Days: Integer;
    /// <summary>Zustandsfeld, nach dem gefragt wurde ('' = erkannt).</summary>
    StateField: string;
    Changes: TArray<TAtlasFlowChange>;
    Open: TArray<TAtlasFlowIssue>;
    /// <summary>Zustände, die der Tracker als erledigt kennzeichnet.</summary>
    Resolved: TArray<string>;
    /// <summary>Nicht alles geholt (Seiten- oder Zeitgrenze).</summary>
    Truncated: Boolean;
    /// <summary>Leere Daten ohne Issues und Wechsel.</summary>
    class function Empty: TAtlasFlowData; static;
  end;

  /// <summary>Auftrag an IAtlasTrackerFlow.LoadFlow.</summary>
  TAtlasFlowRequest = record
    Target: TAtlasTrackerTarget;
    Transport: IAtlasCiTransport;
    /// <summary>Name des Zustandsfeldes; '' = am Typ erkennen.</summary>
    StateField: string;
    /// <summary>Wechsel ab diesem Zeitpunkt (UTC).</summary>
    Since: TDateTime;
    TimeoutMs: Integer;
    /// <summary>Anfrage der Wechsel im Feld AStateField seit ASince beim Tracker ATarget, höchstens
    /// ATimeoutMs.</summary>
    class function Create(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
      const AStateField: string; ASince: TDateTime; ATimeoutMs: Integer): TAtlasFlowRequest; static;
  end;

  /// <summary>Optionale Fähigkeit eines Anbieters: Zustandswechsel eines Projekts holen (#2125); im Hintergrund.
  /// </summary>
  IAtlasTrackerFlow = interface
    ['{4E8B2D61-7A3C-4F19-9C5E-2B6D8A1F3E47}']
    /// <summary>Wechsel ab ARequest.Since und die nicht erledigten Issues des Projekts; Fetched und Days setzt
    /// der Aufrufer.</summary>
    function LoadFlow(const ARequest: TAtlasFlowRequest; out AData: TAtlasFlowData;
      out AError: TAtlasCiFetchError): Boolean;
  end;

  /// <summary>Ein Zustand der Karte.</summary>
  TAtlasFlowState = record
    Name: string;
    /// <summary>0 = Hauptweg, 1 = darunter.</summary>
    Row: Integer;
    /// <summary>Platz in der Zeile, ab 0.</summary>
    Column: Integer;
    /// <summary>Der Tracker kennzeichnet den Zustand als erledigt.</summary>
    Resolved: Boolean;
    /// <summary>Abgeschlossene Aufenthalte und ihre Dauer in Tagen.</summary>
    Stays: Integer;
    StayDays: Double;
    /// <summary>Nicht erledigte Issues darin, davon mir zugewiesen bzw. liegen lange.</summary>
    OpenCount: Integer;
    MineCount: Integer;
    StuckCount: Integer;
    /// <summary>Mittlere Verweildauer in Tagen; -1 ohne abgeschlossenen Aufenthalt.</summary>
    function AverageDays: Double;
  end;

  /// <summary>Ein genutzter Übergang.</summary>
  TAtlasFlowTransition = record
    FromIndex: Integer;
    ToIndex: Integer;
    Count: Integer;
    /// <summary>Im Hauptweg nach links.</summary>
    Back: Boolean;
  end;

  /// <summary>Ein Eintrag der Liste „Liegt lange“.</summary>
  TAtlasFlowStuck = record
    Key: string;
    Title: string;
    State: string;
    Assignee: string;
    /// <summary>Im Zustand seit (UTC).</summary>
    Since: TDateTime;
    /// <summary>Der Eintritt liegt vor dem Zeitraum; Since ist dann dessen Beginn.</summary>
    Before: Boolean;
    /// <summary>Volle Tage seit Since.</summary>
    Days: Integer;
    Mine: Boolean;
  end;

  /// <summary>Ausgewertete Ablauf-Karte.</summary>
  TAtlasFlowMap = record
    States: TArray<TAtlasFlowState>;
    Transitions: TArray<TAtlasFlowTransition>;
    /// <summary>Liegt lange, längste zuerst.</summary>
    Stuck: TArray<TAtlasFlowStuck>;
    /// <summary>Issues mit Wechsel oder offen.</summary>
    IssueCount: Integer;
    ChangeCount: Integer;
    Days: Integer;
    Truncated: Boolean;
    /// <summary>Abruf der Daten (UTC), aus denen die Karte entstand; 0 = unbekannt.</summary>
    Fetched: TDateTime;
    /// <summary>Index des Zustands AName (ohne Groß-/Kleinschreibung); -1 ohne.</summary>
    function IndexOf(const AName: string): Integer;
    /// <summary>Größte Anzahl eines Übergangs; 0 ohne.</summary>
    function MaxCount: Integer;
    /// <summary>Liste „Liegt lange“ nur im Zustand AState; '' = alle.</summary>
    function StuckIn(const AState: string): TArray<TAtlasFlowStuck>;
    /// <summary>Zustände der Zeile ARow in Anzeigereihenfolge (Indizes in States).</summary>
    function RowStates(ARow: Integer): TArray<Integer>;
  end;

{$SCOPEDENUMS ON}
  /// <summary>Form, in der die Karte in die Zwischenablage geht.</summary>
  TAtlasFlowFormat = (Markdown, Json);
{$SCOPEDENUMS OFF}

  /// <summary>Karte in der Form AFormat kopieren.</summary>
  TAtlasFlowCopy = reference to procedure(AFormat: TAtlasFlowFormat);

  /// <summary>Ereignisse des Fensters „Atlas-Ablauf“; nil = nichts.</summary>
  TAtlasFlowFrameEvents = record
    Refresh: TProc;
    /// <summary>Gezeigte Karte kopieren; kommt nur, solange eine gezeigt wird.</summary>
    CopyMap: TAtlasFlowCopy;
    /// <summary>Issue in der Vorschau zeigen.</summary>
    Open: TProc<string>;
    /// <summary>Fenster geschlossen bzw. versteckt.</summary>
    Hidden: TProc;
  end;

  /// <summary>Inhalt des Fensters „Atlas-Ablauf“, wie ihn die Steuerung (Atlas.IDE.Tracker.Issues.Internals.IdeFlowMap)
  /// sieht.</summary>
  IAtlasFlowView = interface
    ['{800D56D9-EC2F-4EB1-993E-91A43E04D92D}']
    /// <summary>Ereignisse des Inhalts setzen.</summary>
    procedure SetEvents(const AEvents: TAtlasFlowFrameEvents);
    /// <summary>Farben des IDE-Themas (issues.ideColors) oder die eigenen.</summary>
    procedure UseIdeColors(AEnabled: Boolean);
    /// <summary>Karte zeigen; AProject für die Kopfzeile, AStatus: Zeile darunter ('' = keine).</summary>
    procedure SetMap(const AMap: TAtlasFlowMap; const AProject: string; AStuckDays: Integer; const AStatus: string);
    /// <summary>Keine Karte (kein Tracker, Fehler): Text in der Mitte.</summary>
    procedure ShowNotice(const AText: string);
    /// <summary>Statuszeile setzen; '' blendet sie aus.</summary>
    procedure SetStatus(const AText: string);
    /// <summary>Laden an: „Aktualisieren“ gesperrt und Ladehinweis in der Statuszeile; aus: wieder frei.</summary>
    procedure SetLoading(AValue: Boolean);
    /// <summary>Lesezugriff für HasMap.</summary>
    function GetHasMap: Boolean;
    /// <summary>Wird eine Karte gezeigt?</summary>
    property HasMap: Boolean read GetHasMap;
  end;

  /// <summary>Ein neuer Inhalt des Fensters ist entstanden (auch beim Laden des Desktops).</summary>
  TAtlasFlowViewCreated = reference to procedure(const AView: IAtlasFlowView);

  /// <summary>Fenster „Atlas-Ablauf“: andockbar, im Desktop der IDE gespeichert (#879).</summary>
  IAtlasFlowWindow = interface
    ['{EA4E228D-6DBA-4E78-86E1-5E1F3A30492A}']
    /// <summary>Ereignis für jeden neuen Inhalt des Fensters setzen.</summary>
    procedure SetOnView(const AEvent: TAtlasFlowViewCreated);
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    function Show: IAtlasFlowView;
    /// <summary>Inhalt, falls das Fenster existiert; legt nichts an.</summary>
    function View: IAtlasFlowView;
    /// <summary>Ist das Fenster sichtbar?</summary>
    function Visible: Boolean;
    /// <summary>Fenster ausblenden.</summary>
    procedure Hide;
    /// <summary>Farben des IDE-Themas neu übernehmen.</summary>
    procedure ApplyTheme;
    /// <summary>Früh bei der IDE anmelden, damit der Desktop das Fenster wiederherstellt (#879).</summary>
    procedure Prepare;
    /// <summary>Fenster abmelden und freigeben (Entladen des Moduls).</summary>
    procedure Release;
  end;

implementation

uses
  System.Math;

class function TAtlasFlowChange.Create(const AId, AKey: string; ATime: TDateTime;
  const AFrom, ATo: string): TAtlasFlowChange;
begin
  Result := Default(TAtlasFlowChange);
  Result.Id := AId;
  Result.Key := AKey;
  Result.Time := ATime;
  Result.FromState := AFrom;
  Result.ToState := ATo;
end;

class function TAtlasFlowIssue.Create(const AKey, ATitle, AState: string): TAtlasFlowIssue;
begin
  Result := Default(TAtlasFlowIssue);
  Result.Key := AKey;
  Result.Title := ATitle;
  Result.State := AState;
end;

class function TAtlasFlowData.Empty: TAtlasFlowData;
begin
  Result := Default(TAtlasFlowData);
end;

class function TAtlasFlowRequest.Create(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
  const AStateField: string; ASince: TDateTime; ATimeoutMs: Integer): TAtlasFlowRequest;
begin
  Result.Target := ATarget;
  Result.Transport := ATransport;
  Result.StateField := AStateField;
  Result.Since := ASince;
  Result.TimeoutMs := ATimeoutMs;
end;

function TAtlasFlowState.AverageDays: Double;
begin
  Result := -1;
  if Stays > 0 then
  begin
    Result := StayDays / Stays;
  end;
end;

function TAtlasFlowMap.IndexOf(const AName: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(States) do
  begin
    if SameText(States[mIndex].Name, Trim(AName)) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

function TAtlasFlowMap.MaxCount: Integer;
var
  mTransition: TAtlasFlowTransition;
begin
  Result := 0;
  for mTransition in Transitions do
  begin
    Result := Max(Result, mTransition.Count);
  end;
end;

function TAtlasFlowMap.StuckIn(const AState: string): TArray<TAtlasFlowStuck>;
var
  mStuck: TAtlasFlowStuck;
begin
  Result := nil;
  for mStuck in Stuck do
  begin
    if (AState = '') or SameText(mStuck.State, AState) then
    begin
      Result := Result + [mStuck];
    end;
  end;
end;

function TAtlasFlowMap.RowStates(ARow: Integer): TArray<Integer>;
var
  mIndex, mColumn: Integer;
begin
  Result := nil;
  mColumn := 0;
  // Platz für Platz: die Spalten einer Zeile sind lückenlos ab 0.
  while True do
  begin
    mIndex := 0;
    while (mIndex <= High(States)) and not ((States[mIndex].Row = ARow) and (States[mIndex].Column = mColumn)) do
    begin
      Inc(mIndex);
    end;
    if mIndex > High(States) then
    begin
      Break;
    end;
    Result := Result + [mIndex];
    Inc(mColumn);
  end;
end;

end.
