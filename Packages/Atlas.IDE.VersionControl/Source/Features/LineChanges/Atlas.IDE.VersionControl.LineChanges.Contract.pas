/// <summary>Vertrag der Änderungsmarken: Entscheidungen als IAtlasLineChangesPlan und die Dienste des
/// Hostings.</summary>
/// <remarks>
/// Vertrag des Features Änderungsmarken (#507, #1905): die Entscheidungen als IAtlasLineChangesPlan (Rechnung in
/// Atlas.IDE.VersionControl.LineChanges.Internals.Plan, bereitgestellt von Providers.Plan); die Shell setzt sie beim
/// Start zusammen mit den Diensten von Base ein (TAtlasLineChangesServices im Hosting).</remarks>
unit Atlas.IDE.VersionControl.LineChanges.Contract;

interface

uses
  Atlas.VersionControl.Repository.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Was das Fenster „alter Stand“ beim Takt tut.</summary>
  TAtlasChangeTipStep = (
    /// <summary>Offen lassen.</summary>
    Stay,
    /// <summary>Die Maus ist im Fenster: das Betreten merken.</summary>
    Entered,
    /// <summary>Nach dem Betreten wieder verlassen: schließen.</summary>
    Close);

  /// <summary>Was der Hover des Commits beim Takt tut.</summary>
  TAtlasBlameHoverStep = (
    /// <summary>Nichts (Wartezeit läuft oder schon sichtbar).</summary>
    Stay,
    /// <summary>Maus nicht mehr über Anzeige oder Fenster: schließen.</summary>
    Close,
    /// <summary>Lange genug überfahren: zeigen.</summary>
    Show);

  /// <summary>Entscheidungen der Änderungsmarken und der Zeilenhistorie; ohne VCL und Open Tools API.</summary>
  IAtlasLineChangesPlan = interface
    ['{0A456596-A2D1-4BDC-A566-FB02DDE59DAB}']
    /// <summary>Laufen Marken bzw. Historie? Eines eingeschaltet und die Funktion nicht abgeschaltet.</summary>
    function Active(AGutter, ABlame, ADisabled: Boolean): Boolean;
    /// <summary>Jetzt vergleichen? Stand im Repository da, kein Vergleich unterwegs, AText weicht vom zuletzt
    /// verglichenen ACompared ab und die Tipp-Pause seit AChangedAt ist um.</summary>
    function ComparesNow(AHeadOk, ABusy: Boolean; const AText, ACompared: string; AChangedAt, ANowMs: UInt64): Boolean;
    /// <summary>Gehört der letzte Vergleich (ACompared, mit Zeilen AHasLines) zum Text AText im Puffer?</summary>
    function Fresh(AHeadOk: Boolean; const ACompared, AText: string; AHasLines: Boolean): Boolean;
    /// <summary>blame neu, weil die ganzen Nachrichten jetzt gewollt sind (AWanted), das letzte blame (ABlameOk)
    /// sie aber nicht geladen hat (ALoadedWithMessages)?</summary>
    function ReloadsForMessages(ABlameOk, ALoadedWithMessages, AWanted: Boolean): Boolean;
    /// <summary>Eintrag von blame für Zeile ADiskLine (0-basiert) der Platte; -1 ohne.</summary>
    function EntryOf(const ALines: TArray<TAtlasVcsBlameLine>; ADiskLine: Integer): Integer;
    /// <summary>Breite des Balkens in der Rinne zur Zeilenhöhe ARowHeight (3/16, mindestens 3 Pixel).</summary>
    function BarWidth(ARowHeight: Integer): Integer;
    /// <summary>Größe des Dreiecks einer Löschung zur Zeilenhöhe ARowHeight (ein Drittel, mindestens 4).</summary>
    function DeletedSize(ARowHeight: Integer): Integer;
    /// <summary>Steht die gemerkte Marke noch dort? Gleiche Datei (Groß/klein egal), nicht gescrollt und die
    /// Änderung AChange gibt es noch (bis AHighChange).</summary>
    function MarkStillThere(const ARowFile, AViewFile: string; ARowTop, AViewTop, AChange,
      AHighChange: Integer): Boolean;
    /// <summary>Öffnet der Klick den alten Stand? Linke Taste ohne Umschalt, Strg und Alt, Marken an, Vergleich
    /// aktuell.</summary>
    function OpensChange(ALeftButton, AModifier, AGutterOn, AFresh: Boolean): Boolean;
    /// <summary>Zeigt Zeile ALine die Historie? Nur die Cursorzeile ACursorLine, eingeschaltet und nicht
    /// abgeschaltet (AEnabled), blame da, die Datei vorn und der Vergleich aktuell.</summary>
    function BlameOnLine(AEnabled, ABlameOk, ASameFile, AFresh: Boolean; ACursorLine, ALine: Integer): Boolean;
    /// <summary>Hat der Hover einen Commit? Gespeicherte Zeile, Eintrag von blame, übernommen.</summary>
    function CommitShown(AUnsaved, AHasEntry, AUncommitted: Boolean): Boolean;
    /// <summary>Fenster „alter Stand“: Maus darin (AInside), schon einmal betreten (AEntered).</summary>
    function ChangeTipStep(AInside, AEntered: Boolean): TAtlasChangeTipStep;
    /// <summary>Hover des Commits: Maus über Anzeige oder Fenster (AInside), Fenster sichtbar (ATipShown),
    /// überfahren seit ASince.</summary>
    function BlameHoverStep(AInside, ATipShown: Boolean; ASince, ANowMs: UInt64): TAtlasBlameHoverStep;
  end;

implementation

end.
