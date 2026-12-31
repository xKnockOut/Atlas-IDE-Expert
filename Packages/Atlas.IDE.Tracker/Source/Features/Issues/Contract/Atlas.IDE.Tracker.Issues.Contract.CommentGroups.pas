/// <summary>Vertrag für die Gruppen, auf die ein Kommentar im Issue-Tracker beschränkt werden kann (#2436).</summary>
/// <remarks>
/// - IAtlasTrackerCommentGroups: Gruppen zur Auswahl und die Vorgabe; ein Anbieter ohne Sichtbarkeit (GitHub) setzt es
///   nicht um, dann fehlt auch die Auswahl.
/// - IAtlasCommentDefaults: Vorgabe je Tracker-Projekt aus den Einstellungen; die Composition gibt sie dem Anbieter.
/// </remarks>
unit Atlas.IDE.Tracker.Issues.Contract.CommentGroups;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Visibility;

type
  /// <summary>Gruppen zur Auswahl; Anbieter mit Sichtbarkeit (YouTrack) setzen es zusätzlich um.</summary>
  IAtlasTrackerCommentGroups = interface
    ['{0B6E4F3A-92D7-4C15-8A6B-E13F5D7C2A98}']
    /// <summary>Gruppen, die der angemeldete Benutzer sieht, insgesamt höchstens ACall.TimeoutMs; im Hintergrund.
    /// True mit leerer Liste, wenn er keine sehen darf; False mit AError nur bei einem Fehler.</summary>
    function CommentGroups(const ACall: TAtlasTrackerCall; out AGroups: TArray<TAtlasCommentGroup>;
      out AError: TAtlasCiFetchError): Boolean;
    /// <summary>Name der Gruppe, für die Kommentare an AKey ohne eigene Wahl geschrieben werden; '' = für alle.
    /// </summary>
    function DefaultGroup(const ATarget: TAtlasTrackerTarget; const AKey: string): string;
    /// <summary>Für wen ein Kommentar an AKey nach der Wahl AWanted hinausgeht, mit der Kennung der Gruppe; ohne Wahl
    /// nach der Vorgabe. Fragt den Tracker nur, wenn von der Gruppe bloß der Name bekannt ist; im Hintergrund. False
    /// mit AFailure, wenn es sie nicht gibt oder das Lesen scheitert: Wer noch anderes schreibt (Dateien, Zeit),
    /// fragt vorher und schreibt dann gar nichts.</summary>
    function ResolveAudience(const ACall: TAtlasTrackerCall; const AKey: string; const AWanted: TAtlasCommentAudience;
      out AResolved: TAtlasCommentAudience; out AFailure: TAtlasTrackerWriteResult): Boolean;
  end;

  /// <summary>Vorgabe der Sichtbarkeit je Tracker-Projekt (issues.projects, commentVisibility); aus jedem Thread.
  /// </summary>
  IAtlasCommentDefaults = interface
    ['{7D21C5B8-46AE-4F90-B3E7-5C08A9F1D364}']
    /// <summary>Übernimmt geänderte Einstellungen; außerhalb des Hauptthreads nichts. Gerufen, wenn ein Anbieter
    /// entsteht, denn geschrieben wird danach im Hintergrund.</summary>
    procedure Refresh;
    /// <summary>Name der Gruppe für Kommentare an AKey bei ATarget; '' = für alle.</summary>
    function GroupFor(const ATarget: TAtlasTrackerTarget; const AKey: string): string;
  end;

implementation

end.
