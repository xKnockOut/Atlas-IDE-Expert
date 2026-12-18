/// <summary>Verträge zwischen dem Code-Insight-Manager und den Features, die im Editor Vorschläge zeigen.</summary>
/// <remarks>
/// Verträge zwischen dem CodeInsight-Manager und den Features, die im Editor Vorschläge zeigen (Modulregel 6): Der
/// Manager bleibt in Base, weil die IDE ihn hält, und fragt Vervollständigung und Parameter-Hint über die Registry.
/// Fehlt eine Quelle, ist er für diesen Aufruf nicht zuständig und die IDE zeigt ihr eigenes CodeInsight. Die Quelle
/// arbeitet im oberen Editor; sie holt ihn selbst. Features, die die Sitzung des Managers nutzen, hören über
/// IAtlasCodeInsightSessionClient auf ihr Ende. Nur Interfaces, kein Code, keine Open Tools API.</remarks>
unit Atlas.IDE.Base.Foundation.CodeInsight;

interface

type
  {$SCOPEDENUMS ON}
  /// <summary>Was der mitlaufende Kopf an einem Punkt zeigt: nichts (Editor darunter), Quelltext oder eine Zeile ohne
  /// Quelltext (verdeckt).</summary>
  TAtlasStickyHit = (None, Source, Covered);
  {$SCOPEDENUMS OFF}

  /// <summary>Vervollständigung im Editor. Alle Aufrufe im Hauptthread der IDE.</summary>
  IAtlasEditorCompletion = interface
    ['{9C41E7A2-5D38-4B6F-8E12-A7F3C0D96B54}']
    /// <summary>Liste im oberen Editor öffnen; AAutomatic: beim Tippen statt von Hand. False, wenn sie nicht
    /// geöffnet wurde.</summary>
    function Open(AAutomatic: Boolean): Boolean;
    /// <summary>Ist die Liste offen?</summary>
    function Visible: Boolean;
    /// <summary>Laufen Platzhalter eines übernommenen Eintrags (Tab springt weiter)?</summary>
    function PlaceholdersActive: Boolean;
    /// <summary>Wartet ein Vorschlag nach dem Übernehmen auf das nächste Zeichen (etwa „Mit try…finally
    /// absichern“ nach einem Konstruktor)?</summary>
    function GuardPending: Boolean;
  end;

  /// <summary>Parameter-Hint im Editor. Alle Aufrufe im Hauptthread der IDE.</summary>
  IAtlasEditorSignature = interface
    ['{2B7D5F90-1E64-4A3C-9D85-6F0E2C4A71B3}']
    /// <summary>Hint im oberen Editor öffnen; False, wenn er nicht geöffnet wurde.</summary>
    function Open: Boolean;
  end;

  /// <summary>Editor-Feature, das die Sitzung des Managers nutzt (Vervollständigung, Parameter-Hint, Hover). Der
  /// Manager ruft beim Beenden der Sitzung alle angemeldeten nacheinander, im Hauptthread der IDE.</summary>
  IAtlasCodeInsightSessionClient = interface
    ['{92A95475-F158-4B54-B9CD-A21F0A6B144B}']
    /// <summary>Vor dem Schließen der Verbindung: laufende Anfragen beenden, keine neuen mehr stellen.</summary>
    procedure SessionClosing;
    /// <summary>Nach dem Schließen der Verbindung: Anfragen, die die Sitzung noch halten, kehren sofort zurück.
    /// </summary>
    procedure SessionClosed;
  end;

  /// <summary>Stellt der mitlaufende Kopf bereit (#2935): Der Manager fragt ihn für den Tooltip und Gehe zu
  /// Definition der IDE. Nur im Hauptthread der IDE.</summary>
  IAtlasStickyHeader = interface
    ['{62B71C91-79CF-4EC8-8AA9-13685984B362}']
    /// <summary>Was der Kopf der Code-Insight-Ansicht am letzten Mauspunkt in Spalte AColumn (1-basiert) zeigt; bei
    /// Source die Stelle im Quelltext: Zeile ALine (1-basiert), Zeichen AIndex (0-basiert).</summary>
    function MouseSourceAt(AColumn: Integer; out ALine, AIndex: Integer): TAtlasStickyHit;
    /// <summary>True, wenn eben ein Strg+Klick auf den Kopf von AFileName lag: Den Sprung übernimmt der Kopf. Gilt
    /// einmal je Klick.</summary>
    function TakeCtrlClick(const AFileName: string): Boolean;
  end;

  /// <summary>Stellt der Manager bereit: zur Definition eines Bezeichners springen (Strg+Klick im mitlaufenden
  /// Kopf). Nur im Hauptthread der IDE.</summary>
  IAtlasDefinitionJump = interface
    ['{B755C5ED-E7D9-4AD1-BAAA-5BA33DBA4C17}']
    /// <summary>Zur Definition des Bezeichners an ALine, ACharacter (0-basiert) in AFileName springen; tut nichts,
    /// wenn die Datei nicht im oberen Editor steht oder Atlas sie nicht bedient.</summary>
    procedure JumpToDefinition(const AFileName: string; ALine, ACharacter: Integer);
  end;

implementation

end.
