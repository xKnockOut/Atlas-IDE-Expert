/// <summary>Vertrag der Suche über alle Projektoptionen zwischen Kern und IDE-Seite: Treffer, Ergebnis, Logik und
/// Dienste.</summary>
/// <remarks>
/// Suche über alle Projektoptionen (#792): Vertrag zwischen dem Kern
/// (Atlas.IDE.Build.ProjectOptionSearch.Providers.View: Antwort lesen) und der IDE-Seite (Hosting). Die Treffer kommen
/// fertig vom Server (atlas.server.projectOptionSearch): Option mit Anzeigename, Seite in den Projektoptionen und dem
/// wirksamen Wert je Konfiguration und Plattform samt Herkunft; das Plugin kennt weder den Katalog noch die
/// Projektdateien.</remarks>
unit Atlas.IDE.Build.ProjectOptionSearch.Contract;

interface

uses
  System.SysUtils;

type
  TAtlasOptionSearchCell = record
    /// <summary>Eine PropertyGroup dieser Spalte setzt die Option; sonst gilt die Vorgabe des Compilers.</summary>
    Present: Boolean;
    Value: string;
    /// <summary>Wo der Wert gesetzt wird („Projekt“, „Konfiguration Release“); '' ohne Wert.</summary>
    Origin: string;
  end;

  TAtlasOptionSearchHit = record
    /// <summary>Name der Eigenschaft in der .dproj („DCC_RangeChecking“).</summary>
    Name: string;
    /// <summary>Anzeigename in der Sprache des Servers; ohne Katalogeintrag der Name.</summary>
    Display: string;
    /// <summary>Anzeigename in der anderen Sprache; '' ohne Katalogeintrag.</summary>
    OtherDisplay: string;
    /// <summary>Pfad der Seite in den Projektoptionen („Erstellen › Delphi-Compiler › Kompilieren“); '' ohne.</summary>
    Page: string;
    /// <summary>Beschriftung der Seite im Baum, erst in der Sprache des Servers, dann in der anderen.</summary>
    PageLeaves: TArray<string>;
    /// <summary>Beschriftung des Knotens über der Seite, in derselben Reihenfolge.</summary>
    PageGroups: TArray<string>;
    /// <summary>flag, number, text, choice, list oder path; '' ohne Katalogeintrag.</summary>
    Kind: string;
    /// <summary>Compilerschalter ("$R") und sein langer Name ("$RANGECHECKS"); '' ohne.</summary>
    Switch: string;
    LongSwitch: string;
    /// <summary>Womit gefunden: listed, name, switch oder value.</summary>
    Match: string;
    /// <summary>Der Katalog kennt die Option.</summary>
    Known: Boolean;
    /// <summary>Die Werte weichen zwischen den Spalten ab.</summary>
    Differs: Boolean;
    /// <summary>Mindestens eine Spalte setzt die Option.</summary>
    IsSet: Boolean;
    /// <summary>Eine Zelle je Spalte des Ergebnisses.</summary>
    Cells: TArray<TAtlasOptionSearchCell>;
    /// <summary>Verschiedene Werte der gesetzten Zellen in der Reihenfolge der Spalten.</summary>
    function DistinctValues: TArray<string>;
    /// <summary>Kann die IDE die Seite wählen? Ohne Katalogeintrag kennt Atlas keine Seite.</summary>
    function HasPage: Boolean;
  end;

  TAtlasOptionSearchHits = TArray<TAtlasOptionSearchHit>;

  TAtlasOptionSearchResult = record
    /// <summary>Überschriften der Spalten („Debug, Win32“).</summary>
    Columns: TArray<string>;
    /// <summary>Die ersten Treffer, beste zuerst.</summary>
    Hits: TAtlasOptionSearchHits;
    /// <summary>Zahl aller Treffer; größer als Hits, wenn der Server begrenzt hat.</summary>
    Total: Integer;
    /// <summary>Version der Delphi-Installation, nach der der Katalog gefiltert wurde ("23.0").</summary>
    Bds: string;
  end;

  /// <summary>Befehl im Hintergrund an den laufenden Server; ADone läuft im Hauptthread. False = nicht gestartet.
  /// </summary>
  TAtlasOptionSearchRun = reference to function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
    const ADone: TProc<string>): Boolean;

  /// <summary>Projektdatei, deren Optionen durchsucht werden (das aktive Projekt); '' ohne Projekt.</summary>
  TAtlasOptionSearchProject = reference to function: string;

  /// <summary>Projektoptionen des Projekts öffnen und die Seite im Baum wählen (Beschriftungen in beiden Sprachen).
  /// True, wenn die Seite gewählt wurde; sonst steht die zuletzt benutzte Seite offen. Kehrt erst zurück, wenn der
  /// Dialog der IDE geschlossen ist.</summary>
  TAtlasOptionSearchOpenPage = reference to function(const AProject: string; const ALeaves,
    AGroups: TArray<string>): Boolean;

  /// <summary>Text in die Zwischenablage legen.</summary>
  TAtlasOptionSearchCopy = reference to procedure(const AText: string);

  /// <summary>Ein Text zu einem Treffer, etwa seine Werte in der Sprache der IDE.</summary>
  TAtlasOptionSearchHitText = reference to function(const AHit: TAtlasOptionSearchHit): string;

  /// <summary>Suche ohne Dialog (Befehlspalette): ADone bekommt das Ergebnis im Hauptthread, ein neuerer Aufruf macht
  /// den älteren wirkungslos. False, wenn der Server nicht erreichbar ist oder kein Projekt offen ist.</summary>
  TAtlasOptionSearchQuery = reference to function(const AQuery: string;
    const ADone: TProc<TAtlasOptionSearchResult>): Boolean;

  /// <summary>Projektoptionen auf der Seite des Treffers öffnen.</summary>
  TAtlasOptionSearchOpenHit = reference to procedure(const AHit: TAtlasOptionSearchHit);

  /// <summary>Name und Werte des Treffers in die Zwischenablage; AColumns sind die Überschriften der Spalten.
  /// </summary>
  TAtlasOptionSearchCopyHit = reference to procedure(const AHit: TAtlasOptionSearchHit;
    const AColumns: TArray<string>);

  /// <summary>Was die IDE-Seite vom Kern bekommt; setzt die Shell.</summary>
  IAtlasOptionSearchLogic = interface
    ['{DA1A0D1B-CEE9-42C9-8B5E-EBE5A0A6ACCB}']
    /// <summary>Antwort des Servers lesen; False bei leerer oder unlesbarer Antwort.</summary>
    function Read(const AText: string; out AResult: TAtlasOptionSearchResult): Boolean;
    /// <summary>Argumente des Befehls als JSON-Array: das Projekt und die Eingabe.</summary>
    function Arguments(const AProject, AQuery: string): string;
    /// <summary>Punkte des Knotens AText mit seinen Vorfahren (der unmittelbare zuerst) für die Seite, die ALeaves
    /// und AGroups in beiden Sprachen benennen; 0 = passt nicht.</summary>
    function Score(const ALeaves, AGroups: TArray<string>; const AText: string;
      const AAncestors: TArray<string>): Integer;
  end;

  /// <summary>Was die IDE-Seite von der Shell braucht; setzt die Shell.</summary>
  TAtlasOptionSearchServices = record
    Logic: IAtlasOptionSearchLogic;
    Run: TAtlasOptionSearchRun;
    Project: TAtlasOptionSearchProject;
    OpenPage: TAtlasOptionSearchOpenPage;
    Copy: TAtlasOptionSearchCopy;
    /// <summary>Meldung in der Meldungsansicht.</summary>
    Message: TProc<string>;
  end;

implementation

{ TAtlasOptionSearchHit }

function TAtlasOptionSearchHit.DistinctValues: TArray<string>;
var
  mCell: TAtlasOptionSearchCell;
  mValue: string;
  mSeen: Boolean;
begin
  Result := nil;
  for mCell in Cells do
  begin
    if not mCell.Present then
    begin
      Continue;
    end;
    mSeen := False;
    for mValue in Result do
    begin
      mSeen := mSeen or SameText(mValue, mCell.Value);
    end;
    if not mSeen then
    begin
      Result := Result + [mCell.Value];
    end;
  end;
end;

function TAtlasOptionSearchHit.HasPage: Boolean;
begin
  Result := Known and (Length(PageLeaves) > 0) and (PageLeaves[0] <> '');
end;

end.
