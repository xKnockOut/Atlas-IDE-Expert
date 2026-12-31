/// <summary>Vertrag der Issue-Nennungen im Code: Texte offener Issues und ihr Abruf beim Tracker.</summary>
/// <remarks>
/// Gemeinsame Typen von Abruf, Auswertung und Anzeige der Issues, die eine Unit
/// nennen (#2139). IAtlasTrackerOpenIssues ist optional über Supports am
/// Anbieter; ohne sie bleibt die Funktion für den Tracker leer.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.Mentions;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract;

type
  /// <summary>Text eines offenen Issues.</summary>
  TAtlasIssueText = record
    /// <summary>Kennung, wie sie der Tracker anzeigt ("#2139", "ATL-7").</summary>
    Key: string;
    /// <summary>Titel.</summary>
    Title: string;
    /// <summary>Beschreibung (Markdown).</summary>
    Body: string;
    /// <summary>Kommentare; leer, wenn nicht gefragt.</summary>
    Comments: TArray<string>;
    /// <summary>Issue-Text mit Kennung, Titel und Beschreibung ohne Kommentare.</summary>
    class function Create(const AKey, ATitle, ABody: string): TAtlasIssueText; static;
  end;

{$SCOPEDENUMS ON}
  /// <summary>Art der Nennung.</summary>
  TAtlasMentionKind = (
    /// <summary>Name der Unit, mit oder ohne „.pas“.</summary>
    UnitName,
    /// <summary>„TKlasse“.</summary>
    ClassName,
    /// <summary>„TKlasse.Methode“.</summary>
    Method,
    /// <summary>„Datei.pas:Zeile“ ohne Commit; die Zeile kann längst verschoben sein.</summary>
    FileLine,
    /// <summary>Blob-Permalink mit Commit und Zeile.</summary>
    Permalink);
  /// <summary>Genauigkeit einer Nennung (issues.mentions.minimumKind: unit, symbol, line).</summary>
  TAtlasMentionPrecision = (
    /// <summary>Nur die Unit.</summary>
    UnitName,
    /// <summary>Klasse oder Methode.</summary>
    Symbol,
    /// <summary>Zeile in einem bekannten Stand (Permalink).</summary>
    Line);
{$SCOPEDENUMS OFF}

  /// <summary>Eine Nennung einer Unit in einem Issue.</summary>
  TAtlasIssueMention = record
    /// <summary>Kennung des Issues.</summary>
    IssueKey: string;
    /// <summary>Art der Nennung.</summary>
    Kind: TAtlasMentionKind;
    /// <summary>Unit in der Schreibweise des Quelltexts.</summary>
    UnitName: string;
    /// <summary>„TKlasse“ bzw. „TKlasse.Methode“; '' bei Unit, Datei und (vor dem Nachschlagen) Permalink.
    /// </summary>
    Symbol: string;
    /// <summary>Genannte Zeile einer Datei bzw. eines Permalinks; 0 ohne.</summary>
    Line: Integer;
    /// <summary>Letzte genannte Zeile; ohne Bereich gleich Line.</summary>
    LineTo: Integer;
    /// <summary>Commit eines Permalinks; sonst ''.</summary>
    Commit: string;
  end;

  /// <summary>Inhalt der Leiste über einer Unit, die offene Issues nennen.</summary>
  TAtlasMentionBar = record
    /// <summary>Anzahl der Issues.</summary>
    Count: Integer;
    /// <summary>„#2122 Übergänge · #2123 Beenden-Dialog“, höchstens die ersten; danach „…“.</summary>
    List: string;
  end;

  /// <summary>Nennungen der offenen Issues eines Trackers, nachgeschlagen je Unit; unveränderlich.</summary>
  IAtlasMentionBook = interface
    ['{6C0F3B52-93D1-4B0E-8A57-1C2E9B7D4F10}']
    /// <summary>Zeitpunkt (UTC), zu dem die Issues dieses Buchs beim Tracker geholt wurden.</summary>
    function Fetched: TDateTime;
    /// <summary>Unit in AFileName; '' für alles außer .pas und für eine gleichnamige Datei an anderer Stelle als die
    /// genannte Unit des Projekts.</summary>
    function UnitOf(const AFileName: string): string;
    /// <summary>Kennungen aller Issues, die AUnitName nennen, in der Reihenfolge des Trackers.</summary>
    function KeysOf(const AUnitName: string): TArray<string>;
    /// <summary>Kennungen für die Marke hinter ALine in AUnitName ab der Genauigkeit AMinimum; leer ohne Marke.
    /// </summary>
    function KeysAt(const AUnitName, ALine: string; AMinimum: TAtlasMentionPrecision): TArray<string>;
    /// <summary>Nennungen von AUnitName im Issue AKey.</summary>
    function PlacesOf(const AUnitName, AKey: string): TArray<TAtlasIssueMention>;
    /// <summary>Titel des Issues AKey; '' unbekannt.</summary>
    function TitleOf(const AKey: string): string;
    /// <summary>Inhalt der Leiste für AUnitName; False ohne Nennung.</summary>
    function BarOf(const AUnitName: string; out ABar: TAtlasMentionBar): Boolean;
  end;

  /// <summary>Stelle eines Issues in der Liste „Offene Issues zu dieser Unit“.</summary>
  TAtlasMentionPlace = record
    /// <summary>Anzeigetext, z. B. „TKasse.Buchen“ oder „Zeile 120“.</summary>
    Text: string;
    /// <summary>Die Nennung dahinter (Ziel des Doppelklicks).</summary>
    Mention: TAtlasIssueMention;
  end;

  /// <summary>Issue in der Liste „Offene Issues zu dieser Unit“.</summary>
  TAtlasMentionRow = record
    /// <summary>Kennung für die Vorschau.</summary>
    Key: string;
    /// <summary>Anzeigetext „#2122 Übergänge“.</summary>
    Text: string;
    /// <summary>Stellen, die das Issue nennt.</summary>
    Places: TArray<TAtlasMentionPlace>;
  end;

  /// <summary>Liste „Offene Issues zu dieser Unit“; ohne Zeilen sagt der Titel, warum.</summary>
  TAtlasMentionList = record
    /// <summary>Anzahl und Stand bzw. der Grund, warum nichts dasteht.</summary>
    Title: string;
    /// <summary>Issues in der Reihenfolge des Trackers.</summary>
    Rows: TArray<TAtlasMentionRow>;
    /// <summary>Issues oder Zuordnung fehlen noch; die Liste ist später noch einmal zu holen.</summary>
    Waiting: Boolean;
  end;

  /// <summary>Nennungen offener Issues im aktiven Projekt für Leiste, Marken und Liste (#2139). Nur im Hauptthread;
  /// kein Aufruf wartet auf Tracker oder Server.</summary>
  IAtlasIssueMentions = interface
    ['{D2B8E0C4-5E0B-4E6B-9C0B-7E3A9A1F6D21}']
    /// <summary>Ändert sich mit allem, was KeysAt oder BarOf anders beantwortet.</summary>
    function Stamp: Integer;
    /// <summary>Tracker, zu dem die Kennungen gehören.</summary>
    function Target: TAtlasTrackerTarget;
    /// <summary>Kennungen für die Marke hinter der Zeile ALine von AFileName; leer ohne Marke.</summary>
    function KeysAt(const AFileName, ALine: string): TArray<string>;
    /// <summary>Inhalt der Leiste über AFileName; False ohne Nennung und für ausgeblendete Units.</summary>
    function BarOf(const AFileName: string; out ABar: TAtlasMentionBar): Boolean;
    /// <summary>Leiste für AFileName aus- bzw. einblenden; bleibt über einen Neustart.</summary>
    procedure SetHidden(const AFileName: string; AHidden: Boolean);
    /// <summary>Alle Issues zu AFileName mit ihren Stellen.</summary>
    function ListOf(const AFileName: string): TAtlasMentionList;
    /// <summary>Zeile (ab 1) in AText, zu der AMention führt.</summary>
    function LineOf(const AText: string; const AMention: TAtlasIssueMention): Integer;
    /// <summary>Offene Issues neu holen, auch wenn der Stand noch frisch ist.</summary>
    procedure Expire;
  end;

  /// <summary>Offene Issues eines Projekts samt Beschreibung (#2139).</summary>
  IAtlasTrackerOpenIssues = interface
    ['{AEB6E33B-3AB5-4A86-AC00-9E59B53B7436}']
    /// <summary>Höchstens AMax offene Issues beim Ziel von ACall, mit AComments samt Kommentaren. False mit AError
    /// und ohne Issues, sobald eine Seite fehlt: Eine halbe Liste ließe Nennungen verschwinden.</summary>
    function OpenIssues(const ACall: TAtlasTrackerCall; AMax: Integer; AComments: Boolean;
      out AIssues: TArray<TAtlasIssueText>; out AError: TAtlasCiFetchError): Boolean;
  end;

implementation

{ TAtlasIssueText }

class function TAtlasIssueText.Create(const AKey, ATitle, ABody: string): TAtlasIssueText;
begin
  Result.Key := AKey;
  Result.Title := ATitle;
  Result.Body := ABody;
  Result.Comments := nil;
end;

end.
