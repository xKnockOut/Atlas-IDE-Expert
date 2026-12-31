/// <summary>Regeln der Kommentarfelder für die Dialoge hinter IAtlasCommentRules.</summary>
/// <remarks>
/// Bietet die Regeln aus Atlas.IDE.Tracker.Issues.Internals.CommentRules der Shell an; das Feature selbst nimmt die
/// Klasse aus Internals.</remarks>
unit Atlas.IDE.Tracker.Issues.Providers.CommentRules;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.CommentRules,
  Atlas.IDE.Tracker.Issues.Internals.CommentRules;

type
  /// <summary>Regeln für Beenden-, Prüfen- und Kommentardialoge; ohne eigenen Zustand.</summary>
  TAtlasCommentRulesProvider = class(TAtlasCommentRules, IAtlasCommentRules)
  end;

implementation

end.
