/// <summary>Datentypen, die die Ansichten der Willkommensseite zeigen.</summary>
/// <remarks>
/// Datentypen, die die Ansichten der Willkommensseite zeigen (Marken der Projekte, Suchtreffer, Zeilen der
/// Projekt-Einrichtung, Push-Ziele, Zeitstufen). Die Logik, die sie berechnet, bleibt in den Units des Features;
/// die führen die Namen als Alias weiter.</remarks>
unit Atlas.IDE.Welcome.Page.Contract.Views;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Welcome.Page.Contract;

const
  /// <summary>Höchstzahl der Zeilen unter „Suchpfade und Defines prüfen“.</summary>
  cAtlasSetupMaxLines = 6;

type
  {$SCOPEDENUMS ON}
  /// <summary>Zeitangabe: „gerade eben“, „vor 5 Min.“, „vor 2 Std.“, „gestern 18:40“, sonst Datum und Uhrzeit.
  /// </summary>
  TAtlasContinueAge = (JustNow, Minutes, Hours, Yesterday, Date);

  /// <summary>Night 0–4 Uhr, Morning 5–10, Day 11–17, Evening 18–23.</summary>
  TAtlasDayTime = (Night, Morning, Day, Evening);

  TAtlasHelpButton = (Docs, Keys, Report, Donate);

  TAtlasProjectPillKind = (Build, BuildErrors, CheckErrors, Changes, Sync, Rules);

  TAtlasProjectPillLevel = (Neutral, Good, Warning, Error);

  TAtlasWelcomeSearchGroup = (Projects, Files, Symbols, Commands);

  /// <summary>Zeile der Ergebnisliste: Gruppenkopf, Treffer, Hinweis oder „weitere“.</summary>
  TAtlasWelcomeRowKind = (Group, Hit, Hint, More);

  TAtlasSetupFindingKind = (MissingUnit, UndefinedDefine, Hint);

  TAtlasUnsavedAgeUnit = (Minutes, Hours, Days);
  {$SCOPEDENUMS OFF}

  TAtlasProjectPill = record
    Kind: TAtlasProjectPillKind;
    Level: TAtlasProjectPillLevel;
    /// <summary>Build: Fehler, Warnungen, Hinweise; BuildErrors und CheckErrors: Fehler in A; Changes: Dateien
    /// in A; Sync: vor (A) und hinter (B) dem Upstream; Rules: neue Treffer in A.</summary>
    A: Integer;
    B: Integer;
    C: Integer;
    /// <summary>Sprungziel der Fehler-Marken; leer = nicht anklickbar.</summary>
    Target: TAtlasProjectLocation;
    /// <summary>Marke der Art AKind und Stufe ALevel mit den Zahlen AA, AB, AC.</summary>
    class function Create(AKind: TAtlasProjectPillKind; ALevel: TAtlasProjectPillLevel; AA, AB,
      AC: Integer): TAtlasProjectPill; static;
    /// <summary>Hat die Marke ein Sprungziel?</summary>
    function Clickable: Boolean;
  end;

  TAtlasQuickActions = set of TAtlasQuickAction;

  TAtlasWelcomeHit = record
    Group: TAtlasWelcomeSearchGroup;
    /// <summary>Angezeigter und bewerteter Text (Projektname, Dateiname, Symbol, Befehl).</summary>
    Caption: string;
    /// <summary>Gedimmt dahinter: Ordner, Projekt, Container, Kürzel.</summary>
    Detail: string;
    /// <summary>Weiterer Text zum Bewerten (Kennung eines Befehls); '' ohne.</summary>
    Alias: string;
    /// <summary>Projektdatei, Unit oder Befehlskennung.</summary>
    Target: string;
    /// <summary>Projekt, das vor der Datei geöffnet wird ('' = keins).</summary>
    Project: string;
    /// <summary>Stelle in der Datei, 0-basiert wie LSP; -1 ohne.</summary>
    Line: Integer;
    Character: Integer;
    /// <summary>Schon vom Server gefiltert (Symbole): passt immer, Reihenfolge bleibt.</summary>
    Prefiltered: Boolean;
    Score: Integer;
    /// <summary>Treffer der Gruppe AGroup mit Text, Detail und Ziel; ohne Stelle in der Datei.</summary>
    class function Create(AGroup: TAtlasWelcomeSearchGroup; const ACaption, ADetail, ATarget: string): TAtlasWelcomeHit;
      static;
  end;

  TAtlasWelcomeSearchResult = record
    Group: TAtlasWelcomeSearchGroup;
    Hits: TArray<TAtlasWelcomeHit>;
    /// <summary>Statt Treffern (Symbole ohne Server); '' ohne.</summary>
    Hint: string;
    /// <summary>Weitere Treffer über der Grenze.</summary>
    More: Integer;
  end;

  TAtlasWelcomeSearchRow = record
    Kind: TAtlasWelcomeRowKind;
    Group: TAtlasWelcomeSearchGroup;
    /// <summary>Treffer: Index in Flatten; More: Zahl weiterer Treffer; sonst -1.</summary>
    Index: Integer;
    /// <summary>Hinweistext (Hint).</summary>
    Text: string;
  end;

  /// <summary>Zeile unter „Suchpfade und Defines prüfen“.</summary>
  TAtlasSetupLine = record
    Kind: TAtlasSetupFindingKind;
    Name: string;
    /// <summary>Projekt bei einer Projektgruppe; '' sonst.</summary>
    Project: string;
    /// <summary>Kein sicherer Fund; Macros nennt die übersprungenen Makros („$(A), $(B)“).</summary>
    Uncertain: Boolean;
    Macros: string;
    /// <summary>Relativ zum Projektordner.</summary>
    FileName: string;
    /// <summary>Ab 1; 0 = ohne.</summary>
    Line: Integer;
    Count: Integer;
    /// <summary>Define: Vorschlag (Tippfehler?); Hinweis: Unit im Suchpfad, '' = Package ohne Quelle.</summary>
    Note: string;
  end;

  /// <summary>Ein Branch zum Pushen mit Ziel und Commits („Push …“).</summary>
  TAtlasUnsavedPush = record
    Branch: string;
    Remote: string;
    /// <summary>Ziel auf dem Remote, z. B. "refs/heads/main".</summary>
    RemoteRef: string;
    /// <summary>Als verfolgten Branch eintragen (Branch ohne Upstream).</summary>
    SetUpstream: Boolean;
    /// <summary>Neueste zuerst, höchstens TAtlasWelcomeUnsaved.cPushListMax.</summary>
    Commits: TArray<TAtlasVcsCommit>;
    /// <summary>Es gibt mehr Commits als aufgeführt.</summary>
    More: Boolean;
    /// <summary>Ziel als Text, z. B. "origin/main".</summary>
    function Target: string;
  end;

implementation

const
  /// <summary>Präfix eines Zweigs im Ziel eines Push.</summary>
  cHeadsPrefix = 'refs/heads/';

{ TAtlasProjectPill }

class function TAtlasProjectPill.Create(AKind: TAtlasProjectPillKind; ALevel: TAtlasProjectPillLevel; AA, AB,
  AC: Integer): TAtlasProjectPill;
begin
  Result := Default(TAtlasProjectPill);
  Result.Kind := AKind;
  Result.Level := ALevel;
  Result.A := AA;
  Result.B := AB;
  Result.C := AC;
end;

function TAtlasProjectPill.Clickable: Boolean;
begin
  Result := not Target.IsEmpty;
end;

{ TAtlasWelcomeHit }

class function TAtlasWelcomeHit.Create(AGroup: TAtlasWelcomeSearchGroup; const ACaption, ADetail,
  ATarget: string): TAtlasWelcomeHit;
begin
  Result := Default(TAtlasWelcomeHit);
  Result.Group := AGroup;
  Result.Caption := ACaption;
  Result.Detail := ADetail;
  Result.Target := ATarget;
  Result.Line := -1;
  Result.Character := -1;
end;

{ TAtlasUnsavedPush }

function TAtlasUnsavedPush.Target: string;
var
  mName: string;
begin
  mName := RemoteRef;
  if Copy(mName, 1, Length(cHeadsPrefix)) = cHeadsPrefix then
  begin
    mName := Copy(mName, Length(cHeadsPrefix) + 1, MaxInt);
  end;
  Result := Remote + '/' + mName;
end;

end.
