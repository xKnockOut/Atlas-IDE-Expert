/// <summary>Einstellungen für Issue-Verweise im Editor, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Issue-Verweise im Editor.</summary>
  TAtlasIssueLinksValues = record
    /// <summary>Issue-Kennungen im Code (#1265, issues.codeLinks): Kennungen wie ATL-123 oder #42 in Kommentaren
    /// unterstreichen, Hover mit Kurzvorschau, Strg+Klick und Kontextmenü; aus = keine Erkennung, keine Abfrage.
    /// </summary>
    IssuesCodeLinks: Boolean;
    /// <summary>Issues in der Zeilenhistorie (#1275, issues.blameLinks): Kennungen aus der Commit-Nachricht am
    /// Rand, Hover mit Titel und Zustand, Strg+Klick und Befehl „Issues zu dieser Methode“; aus = Zeilenhistorie
    /// wie bisher, kein Befehl.</summary>
    IssuesBlameLinks: Boolean;
    /// <summary>Höchstzahl durchsuchter Revisionen für „Issues zu dieser Methode“ (#1275,
    /// issues.blameLinks.maxRevisions).</summary>
    IssuesBlameMaxRevisions: Integer;
  end;

  /// <summary>Zugang zu TAtlasIssueLinksValues.</summary>
  TAtlasIssueLinksSettings = class(TAtlasModuleSettings<TAtlasIssueLinksValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasIssueLinksValues; const AIo: TAtlasSettingsExchange); override;
    /// <inheritdoc/>
    class procedure Normalize(var AValues: TAtlasIssueLinksValues); override;
  end;

implementation

uses
  System.Math;

const
  /// <summary>Grenzen und Vorgabe von issues.blameLinks.maxRevisions (#1275).</summary>
  cMinIssuesBlameMaxRevisions = 1;
  cMaxIssuesBlameMaxRevisions = 5000;

{ TAtlasIssueLinksSettings }

class procedure TAtlasIssueLinksSettings.Exchange(
  var AValues: TAtlasIssueLinksValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('IssuesCodeLinks', AValues.IssuesCodeLinks);
  AIo.Flag('IssuesBlameLinks', AValues.IssuesBlameLinks);
  AIo.Number('IssuesBlameMaxRevisions', AValues.IssuesBlameMaxRevisions);
end;

class procedure TAtlasIssueLinksSettings.Normalize(var AValues: TAtlasIssueLinksValues);
begin
  AValues.IssuesBlameMaxRevisions := EnsureRange(AValues.IssuesBlameMaxRevisions, cMinIssuesBlameMaxRevisions,
    cMaxIssuesBlameMaxRevisions);
end;

end.
