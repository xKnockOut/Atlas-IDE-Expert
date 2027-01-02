/// <summary>Vertrag des lokalen Verlaufs: Stände, Versionen, Marken und die Ablage eines Ordners.</summary>
/// <remarks>
/// Lokaler Verlauf (#4005): die Zeit zwischen zwei Commits. Stände und Versionen sind getrennt:
/// - Ein Stand (TAtlasLocalHistoryEntry) ist ein Zeitpunkt mit Art und Text, eine Version
///   (TAtlasLocalHistoryVersion) der Inhalt einer Datei ab einem Zeitpunkt, in der Regel ab ihrer Schreibzeit.
/// - Inhalt einer Datei zu einem Stand ist die letzte Version, die bis dahin gilt. So passen Marken zu den Dateien,
///   auch wenn die IDE das Speichern erst danach meldet.
/// - Der Ausgangsstand (Version mit Baseline) ist der Inhalt vor der ersten Änderung. Er gilt ab der alten
///   Schreibzeit, also auch für ältere Stände, und zählt nicht als Änderung.
/// - Der Text eines ungespeicherten Puffers (FromBuffer) gilt nur für die Marke, die ihn mitbekommen hat; davor und
///   danach gilt die Datei auf der Platte.
/// Alle Zeiten sind UTC auf Millisekunden, alle Dateinamen volle Pfade. Die Ablage (IAtlasLocalHistory) gehört zu
/// genau einem Ordner; der Host legt für einen anderen Ordner eine neue an. Mit einem gelesenen Index rechnet auch das
/// Fenster selbst (TAtlasLocalHistoryModel).</remarks>
unit Atlas.IDE.VersionControl.LocalHistory.Contract.Store;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Files.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>Art eines Stands. Baseline und Saved sind einfache Stände, alle anderen Marken
  /// (cAtlasLocalHistoryMarks).</summary>
  TAtlasLocalHistoryKind = (
    /// <summary>Ausgangsstand: Zustand vor der ersten Änderung, wenn ihn kein vorhandener Stand zeigt.</summary>
    Baseline,
    /// <summary>Gespeichert.</summary>
    Saved,
    /// <summary>Build ohne Fehler.</summary>
    BuildOk,
    /// <summary>Build mit Fehlern.</summary>
    BuildFailed,
    /// <summary>Tests grün.</summary>
    TestsGreen,
    /// <summary>Tests rot.</summary>
    TestsRed,
    /// <summary>Vor einem Atlas-Umbau.</summary>
    BeforeEdit,
    /// <summary>Vor einem Befehl der Versionsverwaltung über Atlas (pull, checkout, update …).</summary>
    BeforeVcs,
    /// <summary>Vor einer Rücknahme aus dem Verlauf.</summary>
    BeforeRestore,
    /// <summary>Marke des Benutzers.</summary>
    Own);
{$SCOPEDENUMS OFF}

  /// <summary>Menge von Arten.</summary>
  TAtlasLocalHistoryKinds = set of TAtlasLocalHistoryKind;

const
  /// <summary>Arten, die als Marke gelten: Sie bleiben beim Aufräumen länger als einfache Stände.</summary>
  cAtlasLocalHistoryMarks: TAtlasLocalHistoryKinds = [TAtlasLocalHistoryKind.BuildOk,
    TAtlasLocalHistoryKind.BuildFailed, TAtlasLocalHistoryKind.TestsGreen, TAtlasLocalHistoryKind.TestsRed,
    TAtlasLocalHistoryKind.BeforeEdit, TAtlasLocalHistoryKind.BeforeVcs, TAtlasLocalHistoryKind.BeforeRestore,
    TAtlasLocalHistoryKind.Own];

type
  /// <summary>Ein Stand: Zeitpunkt mit Art und Text.</summary>
  TAtlasLocalHistoryEntry = record
    /// <summary>Kennung, je Ablage eindeutig und nie wiederverwendet; ab 1.</summary>
    Id: Integer;
    /// <summary>Zeitpunkt; kein anderer Stand der Ablage hat denselben.</summary>
    TimeUtc: TDateTime;
    /// <summary>Art.</summary>
    Kind: TAtlasLocalHistoryKind;
    /// <summary>Zusatz zur Art (Konfiguration, Name des Umbaus, Name der eigenen Marke); '' ohne.</summary>
    Text: string;
    /// <summary>Zeit des Vorgängers, wenn ihn das Aufräumen entfernt hat, sonst 0: Ältere Änderungen gehören nicht zu
    /// diesem Stand.</summary>
    SinceUtc: TDateTime;
    /// <summary>Zahl der Dateien dieses Stands (IAtlasLocalHistory.FilesOf).</summary>
    FileCount: Integer;
  end;

  /// <summary>Inhalt einer Datei ab einem Zeitpunkt.</summary>
  TAtlasLocalHistoryVersion = record
    /// <summary>Gilt ab: Schreibzeit der Datei bzw. Zeit der Marke (FromBuffer, Deleted).</summary>
    ValidFrom: TDateTime;
    /// <summary>SHA-256 des Inhalts als Hexadezimalzahl in Kleinbuchstaben; '' bei Deleted.</summary>
    Hash: string;
    /// <summary>Größe des Inhalts in Byte.</summary>
    Size: Int64;
    /// <summary>Größe des gepackten Inhalts in der Ablage in Byte.</summary>
    PackedSize: Int64;
    /// <summary>Ab hier gibt es die Datei nicht mehr.</summary>
    Deleted: Boolean;
    /// <summary>Ausgangsstand: Inhalt beim ersten Blick auf die Datei, keine Änderung.</summary>
    Baseline: Boolean;
    /// <summary>Text eines ungespeicherten Puffers; gilt nur für die Marke mit der Zeit ValidFrom.</summary>
    FromBuffer: Boolean;
    /// <summary>Schreibzeit, mit der die Ablage diesen Inhalt zuletzt auf der Platte sah; daran und an Size erkennt
    /// sie ohne Lesen, dass die Datei unverändert ist. 0 bei Deleted und FromBuffer.</summary>
    SeenUtc: TDateTime;
  end;

  /// <summary>Eine Datei des Verlaufs mit ihren Versionen.</summary>
  TAtlasLocalHistoryFile = record
    /// <summary>Voller Pfad.</summary>
    FileName: string;
    /// <summary>Versionen nach ValidFrom, die älteste zuerst.</summary>
    Versions: TArray<TAtlasLocalHistoryVersion>;
  end;

  /// <summary>Alles, was die Ablage außer den Inhalten kennt. Der Aufrufer liest nur: Die Listen sind mit der Ablage
  /// geteilt.</summary>
  TAtlasLocalHistoryIndex = record
    /// <summary>Steigt mit jeder Änderung, die diese Ablage schreibt oder von einer zweiten IDE liest; gleiche Zahl
    /// = gleicher Index.</summary>
    Revision: Int64;
    /// <summary>Beginn dieses Index (nach einem beschädigten beginnt die Ablage neu); 0 ohne Index.</summary>
    StartedUtc: TDateTime;
    /// <summary>Kennung des nächsten Stands.</summary>
    NextId: Integer;
    /// <summary>Stände, der älteste zuerst.</summary>
    Entries: TArray<TAtlasLocalHistoryEntry>;
    /// <summary>Dateien, ungeordnet.</summary>
    Files: TArray<TAtlasLocalHistoryFile>;
  end;

  /// <summary>Eine Datei zu einem Zeitpunkt.</summary>
  TAtlasLocalHistoryFileState = record
    /// <summary>Voller Pfad.</summary>
    FileName: string;
    /// <summary>Kennt der Verlauf die Datei zu diesem Zeitpunkt? Sonst gab es sie noch nicht oder ihr damaliger Inhalt
    /// ist unbekannt, und Version ist leer.</summary>
    Known: Boolean;
    /// <summary>Gültige Version; bei Version.Deleted gab es die Datei nicht mehr.</summary>
    Version: TAtlasLocalHistoryVersion;
    /// <summary>Der jüngste bekannte Zustand der Datei auf der Platte ist ein anderer.</summary>
    ChangedSince: Boolean;
  end;

  /// <summary>Text eines Puffers für eine Marke.</summary>
  TAtlasLocalHistoryBuffer = record
    /// <summary>Datei des Puffers.</summary>
    FileName: string;
    /// <summary>Text; die Ablage kodiert ihn wie die Datei auf der Platte.</summary>
    Text: string;
  end;

  /// <summary>Auftrag für eine Marke.</summary>
  TAtlasLocalHistoryMark = record
    /// <summary>Art; Baseline und Saved setzt nur die Ablage selbst.</summary>
    Kind: TAtlasLocalHistoryKind;
    /// <summary>Zusatz zur Art; '' ohne.</summary>
    Text: string;
    /// <summary>Zeitpunkt des Ereignisses; 0 = jetzt. Wer die Marke im Hintergrund setzt, gibt ihn mit, damit spätere
    /// Änderungen nicht dazugehören.</summary>
    TimeUtc: TDateTime;
    /// <summary>Texte ungespeicherter Puffer bzw. Texte vor einem Umbau.</summary>
    Buffers: TArray<TAtlasLocalHistoryBuffer>;
    /// <summary>Weitere Dateien, die ab jetzt zum Verlauf gehören (Projektdateien).</summary>
    Files: TArray<string>;
  end;

  /// <summary>Was zum Verlauf gehört und wie lange es bleibt.</summary>
  TAtlasLocalHistoryRules = record
    /// <summary>Masken der Dateien, die draußen bleiben, bezogen auf den Ordner: *, **, ?; ohne Schrägstrich gilt eine
    /// Maske in jedem Unterordner.</summary>
    Exclude: TArray<string>;
    /// <summary>Ausgabe- und DCU-Ordner (volle Pfade); ein Ordner, der den ganzen Verlauf umfasst, zählt nicht.
    /// </summary>
    OutputFolders: TArray<string>;
    /// <summary>So viele Tage bleiben einfache Stände, Marken viermal so lange, und so lange bleibt der Inhalt vor
    /// einer Änderung; 0 = unbegrenzt.</summary>
    Days: Integer;
    /// <summary>So viele Byte belegen die Inhalte höchstens; 0 = unbegrenzt.</summary>
    MaxBytes: Int64;
  end;

  /// <summary>Ergebnis einer Änderung an der Ablage.</summary>
  TAtlasLocalHistoryOutcome = record
    /// <summary>Kennung des neuen Stands; 0 = keiner angelegt.</summary>
    EntryId: Integer;
    /// <summary>Warum die Ablage nichts schreiben konnte, in der Sprache der Oberfläche; '' = gelungen.</summary>
    Error: string;
    /// <summary>Dateien mit vollem Pfad, deren jetziger Inhalt nicht in den Verlauf kam: gesperrt, kein Text oder zu
    /// groß.</summary>
    Missed: TArray<string>;
  end;

  /// <summary>Inhalt einer Version.</summary>
  TAtlasLocalHistoryContent = record
    /// <summary>Bytes der Datei, genau wie auf der Platte.</summary>
    Bytes: TBytes;
    /// <summary>Text mit Kodierung, gelesen wie die Datei selbst (Vorgabe "encoding" aus atlas.json).</summary>
    Decoded: TAtlasTextFileContent;
    /// <summary>Warum der Inhalt nicht lesbar ist, in der Sprache der Oberfläche; '' = gelesen.</summary>
    Error: string;
  end;

  /// <summary>Lokaler Verlauf eines Ordners. Aus jedem Thread; die ändernden Aufrufe lesen und schreiben Dateien und
  /// gehören in den Hintergrund, nacheinander in der Reihenfolge der Ereignisse. Kein Aufruf löst eine Ausnahme aus:
  /// Fehler stehen im Ergebnis, in LastError und im Protokoll.</summary>
  IAtlasLocalHistory = interface
    ['{5B0C2F2E-6A0D-4E0B-9C57-3E2B7C1A94D6}']
    /// <summary>Ordner, dessen Dateien der Verlauf festhält.</summary>
    function Root: string;
    /// <summary>Setzt die Regeln; ohne gelten keine Masken und keine Grenzen.</summary>
    procedure UseRules(const ARules: TAtlasLocalHistoryRules);
    /// <summary>Merkt die Dateien AFiles, eben im Editor geöffnet, so, wie sie auf der Platte stehen, zu einer Unit
    /// auch ihr Formular. Einen Stand gibt es erst mit der ersten Änderung: SecureBaseline und RecordSaved legen ihn
    /// an.</summary>
    function RecordOpened(const AFiles: TArray<string>): TAtlasLocalHistoryOutcome;
    /// <summary>Hält der Verlauf die Datei AFileName (voller Pfad) nach den jetzigen Regeln fest? Es zählen nur Ort und
    /// Name, nicht Größe und Inhalt. False auch für eine Datei, von der er noch alte Versionen kennt.</summary>
    function Accepts(const AFileName: string): Boolean;
    /// <summary>Sichert die Dateien AFiles so, wie sie auf der Platte stehen, vor ihrer ersten Änderung: unbekannte
    /// als Ausgangsstand, bekannte nur, wenn sie inzwischen außerhalb geändert wurden; zu einer Unit auch ihr
    /// Formular. Zeigt kein vorhandener Stand diesen Zustand, entsteht einer der Art Baseline.</summary>
    function SecureBaseline(const AFiles: TArray<string>): TAtlasLocalHistoryOutcome;
    /// <summary>Hält die eben gespeicherten Dateien AFiles als einen Stand fest, zu einer Unit auch ihr Formular.
    /// Ohne neuen Inhalt entsteht keiner. Zeigt kein Stand den Inhalt davor, kommt für ihn einer der Art Baseline
    /// hinzu.</summary>
    function RecordSaved(const AFiles: TArray<string>): TAtlasLocalHistoryOutcome;
    /// <summary>Setzt die Marke AMark, auch ohne Änderung. Gleicht dabei alle bekannten Dateien über Schreibzeit und
    /// Größe ab: Außerhalb der IDE geänderte und gelöschte kommen hinzu.</summary>
    function SetMark(const AMark: TAtlasLocalHistoryMark): TAtlasLocalHistoryOutcome;
    /// <summary>Stände und Versionen; ohne Änderung ohne Lesen der Datei.</summary>
    function Index: TAtlasLocalHistoryIndex;
    /// <summary>Alle Dateien des Verlaufs, wie sie zum Zeitpunkt ATimeUtc waren.</summary>
    function FilesAt(const ATimeUtc: TDateTime): TArray<TAtlasLocalHistoryFileState>;
    /// <summary>Dateien des Stands AEntryId: seit dem vorigen Stand geändert, bei einer Marke seit der vorigen Marke;
    /// leer für einen unbekannten Stand.</summary>
    function FilesOf(AEntryId: Integer): TArray<TAtlasLocalHistoryFileState>;
    /// <summary>Inhalt der Version AVersion der Datei AFileName.</summary>
    function ReadContent(const AFileName: string;
      const AVersion: TAtlasLocalHistoryVersion): TAtlasLocalHistoryContent;
    /// <summary>Entfernt nach den Regeln alte Stände, überzählige Versionen und Inhalte. Ohne AForced höchstens
    /// einmal je Stunde, der erste Aufruf immer. Dateien, die inzwischen eine Maske ausschließt, gehen mit allen
    /// Versionen.</summary>
    function CleanUp(AForced: Boolean): TAtlasLocalHistoryOutcome;
    /// <summary>Platz der gepackten Inhalte in Byte.</summary>
    function SizeBytes: Int64;
    /// <summary>Fehler der letzten Änderung; '' = gelungen.</summary>
    function LastError: string;
  end;

implementation

end.
