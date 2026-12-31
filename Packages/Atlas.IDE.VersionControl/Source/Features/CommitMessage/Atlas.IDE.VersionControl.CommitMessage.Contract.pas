/// <summary>Vertrag des Vorschlags der Commit-Nachricht (#2587): Antwort des Servers und die Entscheidungen als
/// IAtlasCommitMessagePlan.</summary>
/// <remarks>
/// Den Text bildet der Server (atlas.server.commitMessage) aus den geänderten Symbolen, das Issue der ersten Zeile
/// nennt der Tracker über IAtlasCommitIssue (Atlas.IDE.Base.Foundation.IssueWork), verfeinern kann der Anbieter hinter
/// IAtlasAiText. Die Rechnung steht in Providers.Plan; die Shell setzt sie beim Start ein.</remarks>
unit Atlas.IDE.VersionControl.CommitMessage.Contract;

interface

uses
  Atlas.IDE.Base.Foundation.AiText,
  Atlas.IDE.Base.Foundation.IssueWork;

{$SCOPEDENUMS ON}

type
  /// <summary>Antwort des Servers: Vorschlag mit Änderungen, nur die erste Zeile (keine geänderten Symbole), keine
  /// Arbeitskopie bzw. git oder svn gescheitert, Antwort unlesbar.</summary>
  TAtlasCommitSuggestionStatus = (Ready, Empty, NoVcs, Failed);

  /// <summary>Vorschlag einer Commit-Nachricht.</summary>
  TAtlasCommitSuggestion = record
    /// <summary>Was der Server liefern konnte.</summary>
    Status: TAtlasCommitSuggestionStatus;
    /// <summary>Nachricht mit CRLF als Zeilentrenner; '' ohne.</summary>
    Text: string;
    /// <summary>Dateien, aus denen der Vorschlag entstand; umbenannte auch mit dem alten Namen.</summary>
    Files: TArray<string>;
    /// <summary>Grund bei NoVcs; sonst ''.</summary>
    Reason: string;
  end;

  /// <summary>Entscheidungen zum Vorschlag der Commit-Nachricht; ohne VCL und Open Tools API.</summary>
  IAtlasCommitMessagePlan = interface
    ['{6E1B84D7-93C2-4F5A-8D10-B72E4C5F9A36}']
    /// <summary>Erste Zeile zum Issue AIssue: Präfix und Titel, ohne Präfix „Titel (Kennung)“; '' ohne Issue.</summary>
    function FirstLine(const AIssue: TAtlasCommitIssue): string;
    /// <summary>Argumente von atlas.server.commitMessage: Datei oder Ordner AUri in der Arbeitskopie und die erste
    /// Zeile AFirstLine.</summary>
    function Arguments(const AUri, AFirstLine: string): string;
    /// <summary>Antwort AJson des Servers; Failed, wenn sie sich nicht lesen lässt.</summary>
    function Read(const AJson: string): TAtlasCommitSuggestion;
    /// <summary>Darf der Vorschlag den Text AField im Commit-Dialog ersetzen? Nur, wenn er leer ist oder nur aus dem
    /// Präfix von AIssue besteht.</summary>
    function MayFill(const AField: string; const AIssue: TAtlasCommitIssue): Boolean;
    /// <summary>Anfrage an den KI-Anbieter, die Nachricht AText zu verfeinern; passt das Projekt AFileName oder eine
    /// der geänderten Dateien AFiles zu assistants.exclude, geht nichts hinaus.</summary>
    function RefineRequest(const AText, AFileName: string; const AFiles: TArray<string>): TAtlasAiTextRequest;
    /// <summary>Nachricht aus der Antwort AAnswer des Anbieters: ohne Codezaun und Leerzeilen am Rand, mit CRLF.
    /// </summary>
    function Refined(const AAnswer: string): string;
  end;

implementation

end.
