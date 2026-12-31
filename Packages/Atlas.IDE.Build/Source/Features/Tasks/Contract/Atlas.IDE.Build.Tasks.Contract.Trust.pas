/// <summary>Verträge der Zustimmung zu selbst startenden Projektaufgaben: Frage und Auskunft.</summary>
/// <remarks>
/// Selbst startende Aufgaben laufen nur mit Zustimmung des Benutzers (F-13). Die Frage zeigt die Shell
/// (TAtlasTaskTrustAsk), gemerkt und entschieden wird in Atlas.IDE.Build.Tasks.Providers.Trust.</remarks>
unit Atlas.IDE.Build.Tasks.Contract.Trust;

interface

uses
  Atlas.IDE.Build.Tasks.Contract;

type
  /// <summary>Fragt den Benutzer, ob ATask (Auslöser AKind) von selbst starten darf.</summary>
  TAtlasTaskTrustAsk = reference to function(const ATask: TAtlasTaskDefinition; AKind: TAtlasTaskTrustKind):
    TAtlasTaskTrustAnswer;

  /// <summary>Zustimmungen zu selbst startenden Aufgaben.</summary>
  IAtlasTaskTrust = interface
    ['{C41F7E2A-8D05-4B6C-9E73-1A6F5B0D2C98}']
    /// <summary>Darf ATask im Projekt AProject von selbst starten? Ohne gemerkte Zustimmung fragt es höchstens
    /// einmal je Stand und Sitzung und merkt die Antwort.</summary>
    function Check(const AProject: string; const ATask: TAtlasTaskDefinition; AKind: TAtlasTaskTrustKind): Boolean;
    /// <summary>Wie Check, aber ohne zu fragen: nur die gemerkte Zustimmung zählt.</summary>
    function Known(const AProject: string; const ATask: TAtlasTaskDefinition; AKind: TAtlasTaskTrustKind): Boolean;
    /// <summary>Würde Check für ATask jetzt fragen (keine gemerkte Antwort, in dieser Sitzung noch nicht gefragt,
    /// Projekt nicht abgelehnt, eine Frage vorhanden)? Fragt selbst nicht (F-16).</summary>
    function WouldAsk(const AProject: string; const ATask: TAtlasTaskDefinition; AKind: TAtlasTaskTrustKind): Boolean;
  end;

implementation

end.
