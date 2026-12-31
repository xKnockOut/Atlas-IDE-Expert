/// <summary>Dialoge zu Verknüpfungen, Unteraufgaben und Sprint beim Beginnen sowie Gruppen und Zeichen des
/// Verknüpfungsbaums, ohne VCL.</summary>
/// <remarks>
/// Dialoge (#1279, #2128) für die Steuerung: In der IDE liefert sie das Hosting
/// (Atlas.IDE.Tracker.Issues.Hosting.LinkDialogs), ohne Fenster sind sie still. TAtlasTrackerLinkGroup und
/// TAtlasTrackerLinkMark beschreiben den Baum der Verknüpfungen im Fenster „Atlas-Issue“.
/// </remarks>
unit Atlas.IDE.Tracker.Issues.Contract.Links;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>Rückfrage beim Beginnen mit offenen Blockern: abbrechen, trotzdem beginnen, Blocker ansehen.</summary>
  TAtlasBlockedChoice = (Cancel, StartAnyway, ShowBlocker);
  /// <summary>Antwort: abbrechen, ohne Sprint beginnen, aufnehmen und beginnen.</summary>
  TAtlasSprintAnswer = (Cancel, Without, Add);
{$SCOPEDENUMS OFF}

  /// <summary>Wie die Kennung eines Issues beim Tracker aussieht.</summary>
  TAtlasLinkKeyForm = record
    /// <summary>Beispiel für die Eingabe ("#753", "ATL-123").</summary>
    Example: string;
    /// <summary>Kennung aus einer Eingabe (Kennung oder Adresse); '' ungültig.</summary>
    KeyOf: TFunc<string, string>;
  end;

  IAtlasLinkDialogs = interface
    ['{5A9D3E71-2C84-4B6F-8E15-C07B4A2D9F36}']
    /// <summary>„Unteraufgabe zu AParentKey anlegen“ modal; True mit Titel und Beschreibung.</summary>
    function Subtask(const AParentKey, AProject: string; out ATitle, ADescription: string): Boolean;
    /// <summary>„AKey verknüpfen“ modal; True mit Art und Kennung des anderen Issues. AForm liest die
    /// Kennung.</summary>
    function LinkIssue(const AKey: string; const AForm: TAtlasLinkKeyForm; out AKind: TAtlasTrackerLinkKind;
      out AOtherKey: string): Boolean;
    /// <summary>Rückfrage zu offenen Blockern beim Beginnen; Cancel ohne Blocker.</summary>
    function AskBlocked(const ABlockers: TArray<TAtlasTrackerLink>): TAtlasBlockedChoice;
    /// <summary>In den laufenden Sprint ASprint aufnehmen? ADontAsk nur bei einer Antwort außer Cancel.</summary>
    function AskSprint(const AKey, ATitle: string; const ASprint: TAtlasTrackerSprintRef;
      out ADontAsk: Boolean): TAtlasSprintAnswer;
  end;

{$SCOPEDENUMS ON}
  /// <summary>Symbol einer Zeile im Baum: Zustand unbekannt, offen, erledigt bzw. offen und blockiert das gezeigte
  /// Issue.</summary>
  TAtlasTrackerLinkMark = (Unknown, Open, Done, Blocking);
{$SCOPEDENUMS OFF}

  /// <summary>Eine Gruppe des Baums.</summary>
  TAtlasTrackerLinkGroup = record
    Kind: TAtlasTrackerLinkKind;
    Links: TArray<TAtlasTrackerLink>;
    /// <summary>Anfangs eingeklappt (Duplikate, „bezieht sich auf“, Erwähnungen, Pull Requests, sonstige).
    /// </summary>
    Collapsed: Boolean;
    /// <summary>Erledigte bzw. alle Einträge der Gruppe (Fortschritt der Unteraufgaben).</summary>
    Done: Integer;
    Total: Integer;
  end;

implementation

end.
