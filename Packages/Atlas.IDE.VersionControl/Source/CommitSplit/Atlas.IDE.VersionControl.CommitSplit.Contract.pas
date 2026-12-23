/// <summary>Vertrag des Aufteilens in Commits (#2589): Vorschlag des Servers, die Änderungen des Benutzers daran und
/// die Verteilung für git bzw. svn als IAtlasCommitSplitPlan.</summary>
/// <remarks>
/// Die Gruppen bildet der Server (atlas.server.commitSplit), Commits bzw. Änderungslisten legt IAtlasVcsCommitSplit an
/// (Atlas.VersionControl). Dazwischen liegt TAtlasCommitSplitData: Der Benutzer verschiebt Blöcke, benennt um und
/// ordnet; danach rechnet der Server Nachrichten und Abhängigkeiten zu dieser Aufteilung neu. Die Rechnung steht in
/// Providers.Plan; die Shell setzt sie beim Start ein.</remarks>
unit Atlas.IDE.VersionControl.CommitSplit.Contract;

interface

uses
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.CommitSplit;

{$SCOPEDENUMS ON}

type
  /// <summary>Stand des Vorschlags: noch keiner, gelesen, keine Arbeitskopie bzw. git oder svn gescheitert, Antwort
  /// unlesbar.</summary>
  TAtlasCommitSplitStatus = (None, Ready, NoVcs, Failed);

  /// <summary>Geänderte Datei.</summary>
  TAtlasSplitFile = record
    /// <summary>Vollständiger Pfad.</summary>
    Path: string;
    /// <summary>Bisheriger Pfad einer umbenannten Datei, sonst ''.</summary>
    OldPath: string;
    /// <summary>Stand im Index von Git gegenüber HEAD.</summary>
    Staged: Boolean;
    /// <summary>Ohne Zeilen: binär, nur verschoben oder nur andere Zeilenenden.</summary>
    Whole: Boolean;
    /// <summary>Kennung des Inhalts auf der Platte, aus dem die Blöcke stammen; beim Anlegen verglichen.</summary>
    Stamp: string;
  end;

  /// <summary>Änderungsblock, Zeilen 0-basiert.</summary>
  TAtlasSplitBlock = record
    /// <summary>Index der Datei.</summary>
    FileIndex: Integer;
    /// <summary>Erste Zeile im Ausgangsstand.</summary>
    OldStart: Integer;
    /// <summary>Zeilen im Ausgangsstand.</summary>
    OldCount: Integer;
    /// <summary>Erste Zeile auf der Platte.</summary>
    NewStart: Integer;
    /// <summary>Zeilen auf der Platte.</summary>
    NewCount: Integer;
    /// <summary>Routine, in der der Block steht; '' außerhalb.</summary>
    Symbol: string;
    /// <summary>Zeilen mit „-“ bzw. „+“ davor, LF getrennt.</summary>
    Text: string;
  end;

  /// <summary>Bezeichner, den eine andere Gruppe einführt.</summary>
  TAtlasSplitNeed = record
    /// <summary>Index der Gruppe; cAtlasSplitSkipped: nicht aufgenommene Blöcke.</summary>
    Group: Integer;
    /// <summary>Bezeichner.</summary>
    Name: string;
  end;

  /// <summary>Ein Commit bzw. eine Änderungsliste.</summary>
  TAtlasSplitGroup = record
    /// <summary>Art, wie der Server sie nennt; cAtlasSplitStaged ist fest.</summary>
    Kind: string;
    /// <summary>Titel, zugleich erste Zeile der Nachricht.</summary>
    Title: string;
    /// <summary>Begründung des Servers; '' bei eigenen Gruppen.</summary>
    Reason: string;
    /// <summary>Nachricht, Zeilen durch LF getrennt.</summary>
    Message: string;
    /// <summary>Der Benutzer hat die Nachricht geschrieben; der Server ändert sie nicht mehr.</summary>
    OwnMessage: Boolean;
    /// <summary>Indizes der Blöcke, aufsteigend.</summary>
    Blocks: TArray<Integer>;
    /// <summary>Bezeichner aus anderen Gruppen.</summary>
    Needs: TArray<TAtlasSplitNeed>;
  end;

  /// <summary>Aufteilung der Änderungen einer Arbeitskopie.</summary>
  TAtlasCommitSplitData = record
    /// <summary>Was der Server liefern konnte.</summary>
    Status: TAtlasCommitSplitStatus;
    /// <summary>Grund bei NoVcs, sonst ''.</summary>
    Reason: string;
    /// <summary>Versionsverwaltung der Arbeitskopie.</summary>
    Kind: TAtlasVcsKind;
    /// <summary>Wurzel der Arbeitskopie.</summary>
    Root: string;
    /// <summary>Kennung der gelesenen Stände.</summary>
    Stamp: string;
    /// <summary>Kennung des Index von Git beim Lesen; '' unter SVN. Beim Anlegen verglichen.</summary>
    StagedStamp: string;
    /// <summary>Die Dateien haben sich seit der letzten Antwort geändert, der Vorschlag ist neu.</summary>
    Stale: Boolean;
    /// <summary>Nachrichten und Abhängigkeiten passen nicht mehr zur Aufteilung; der Server muss neu rechnen.
    /// </summary>
    Dirty: Boolean;
    /// <summary>Geänderte Dateien.</summary>
    Files: TArray<TAtlasSplitFile>;
    /// <summary>Alle Blöcke.</summary>
    Blocks: TArray<TAtlasSplitBlock>;
    /// <summary>Gruppen in der Reihenfolge der Commits; keine ist leer.</summary>
    Groups: TArray<TAtlasSplitGroup>;
    /// <summary>Blöcke, die in keinen Commit kommen, aufsteigend.</summary>
    Skipped: TArray<Integer>;
  end;

  /// <summary>Rechnung zur Aufteilung; ohne VCL und Open Tools API. Jede Änderung gibt eine neue Aufteilung zurück, die
  /// alte bleibt unberührt.</summary>
  IAtlasCommitSplitPlan = interface
    ['{B3C1D7E4-5A92-4E16-9F08-6D2A71C4E85B}']
    /// <summary>Argumente von atlas.server.commitSplit: neuer Vorschlag zu Datei oder Ordner AUri, solange AData keine
    /// Kennung hat, sonst die Aufteilung AData zum Nachrechnen. Mit ACheck vergleicht der Server dabei die Dateien und
    /// meldet Stale, wenn sie sich geändert haben.</summary>
    function Arguments(const AUri: string; const AData: TAtlasCommitSplitData; ACheck: Boolean): string;
    /// <summary>Vorschlag aus der Antwort AJson des Servers; Failed, wenn sie sich nicht lesen lässt. Unter SVN steht
    /// jede Datei ganz in der ersten Gruppe, die einen ihrer Blöcke hat.</summary>
    function Read(const AJson: string): TAtlasCommitSplitData;
    /// <summary>AData mit Nachrichten und Abhängigkeiten aus der Antwort AAnswer; eigene Nachrichten bleiben. Ist der
    /// Vorschlag neu (Stale), AAnswer selbst. Passt die Antwort nicht oder ist sie gescheitert, bleibt AData. Ist die
    /// erste Zeile einer Nachricht gerade leer, bleibt sie es; nur der Rest kommt vom Server.</summary>
    function Merged(const AData, AAnswer: TAtlasCommitSplitData): TAtlasCommitSplitData;
    /// <summary>Verschiebt die Blöcke ABlocks in die Gruppe AGroup (cAtlasSplitSkipped: nicht aufnehmen). Eine leere
    /// Gruppe fällt weg. Blöcke im Index bleiben, wo sie sind, unter SVN wandert die ganze Datei. Gibt es die Gruppe
    /// nicht, bleibt AData.</summary>
    function Moved(const AData: TAtlasCommitSplitData; const ABlocks: TArray<Integer>;
      AGroup: Integer): TAtlasCommitSplitData;
    /// <summary>Verschiebt die Blöcke ABlocks in eine neue letzte Gruppe mit dem Titel ATitle.</summary>
    function Grouped(const AData: TAtlasCommitSplitData; const ABlocks: TArray<Integer>;
      const ATitle: string): TAtlasCommitSplitData;
    /// <summary>Gibt der Gruppe AGroup die Nachricht AMessage; ihre erste Zeile wird der Titel. Ist nur sie anders,
    /// führt der Server den Rest weiter, sonst gilt die Nachricht als eigene.</summary>
    function Worded(const AData: TAtlasCommitSplitData; AGroup: Integer;
      const AMessage: string): TAtlasCommitSplitData;
    /// <summary>Verschiebt die Gruppe AGroup in der Reihenfolge um ADelta (-1 früher, 1 später). Die Gruppe im Index
    /// bleibt vorn.</summary>
    function Shifted(const AData: TAtlasCommitSplitData; AGroup, ADelta: Integer): TAtlasCommitSplitData;
    /// <summary>Verteilung für IAtlasVcsCommitSplit; ohne Dateien, aus denen nichts aufgenommen wird. Fehlt einer
    /// Nachricht die erste Zeile, steht dort der Titel der Gruppe.</summary>
    function ToPlan(const AData: TAtlasCommitSplitData): TAtlasVcsSplitPlan;
  end;

const
  /// <summary>Statt einer Gruppe: Blöcke, die in keinen Commit kommen.</summary>
  cAtlasSplitSkipped = -1;
  /// <summary>Art der Gruppe mit dem Index von Git; sie steht immer vorn und lässt sich nicht ändern.</summary>
  cAtlasSplitStaged = 'staged';

implementation

end.
