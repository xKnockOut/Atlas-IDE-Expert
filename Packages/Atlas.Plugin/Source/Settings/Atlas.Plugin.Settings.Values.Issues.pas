/// <summary>Einstellungen des Plugins, Bereich Issue-Tracker (issues.*).</summary>
/// <remarks>
/// Einstellungen des IDE-Plugins, Bereich Issue-Tracker (issues.*) (#227):
/// Felder, Vorgaben, Grenzen, Lesen und Schreiben. TAtlasPluginSettings (Atlas.Plugin.Settings.StoreIo)
/// fasst die Bereiche zusammen und reicht die Felder als Eigenschaften durch.
/// </remarks>
unit Atlas.Plugin.Settings.Values.Issues;

interface

uses
  Atlas.Plugin.Settings.Exchange;

type
  /// <summary>Plugin-Einstellungen: Verbindungen, Abfragen und Arbeitsablauf des Issue-Trackers.</summary>
  TAtlasPluginIssuesSettings = record
    /// <summary>Modul-Schalter issues.enabled (#1454): Issue-Tracker und Build-Server; aus = die wirksamen Werte aller
    /// Einstellungen des Moduls sind
    /// „aus“ (TAtlasModuleSwitches), gespeichert bleiben sie.</summary>
    IssuesEnabled: Boolean;
    /// <summary>Basis des Branchs (#765, issues.branchBase); '' = Git main (sonst master), SVN trunk.
    /// </summary>
    IssuesBranchBase: string;
    /// <summary>issues.tags (#3803): Tags bzw. Labels als Chips zeigen, setzen und danach filtern.</summary>
    IssuesTags: Boolean;
    /// <summary>Vorgaben.</summary>
    class function Defaults: TAtlasPluginIssuesSettings; static;
    /// <summary>Werte in ihre Grenzen bringen.</summary>
    procedure Normalize;
    /// <summary>Werte über AIo lesen bzw. schreiben, jeden unter seinem Namen.</summary>
    procedure Exchange(const AIo: TAtlasSettingsExchange);
  end;

  /// <summary>Plugin-Einstellungen: Vorschau, Board, Benachrichtigung, Anhänge und Zeiterfassung von Issues.</summary>
  TAtlasPluginIssueWorkSettings = record
    /// <summary>„Issue anlegen …“ im Editor und bei Befunden (#1268, issues.create).</summary>
    IssuesCreate: Boolean;
    /// <summary>Issue-Fenster und Board in den Farben des IDE-Themas (#2131, issues.ideColors); aus = feste
    /// Atlas-Palette.</summary>
    IssuesIdeColors: Boolean;
  private
  public
    /// <summary>Vorgaben.</summary>
    class function Defaults: TAtlasPluginIssueWorkSettings; static;
    /// <summary>Werte über AIo lesen bzw. schreiben, jeden unter seinem Namen.</summary>
    procedure Exchange(const AIo: TAtlasSettingsExchange);
  private
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.IssueNotify;

{ TAtlasPluginIssuesSettings }

class function TAtlasPluginIssuesSettings.Defaults: TAtlasPluginIssuesSettings;
begin
  Result.IssuesEnabled := True;
  Result.IssuesBranchBase := '';
  Result.IssuesTags := True;
end;

procedure TAtlasPluginIssuesSettings.Normalize;
begin
  IssuesBranchBase := NormalizedIssuesText(IssuesBranchBase, True);
end;

procedure TAtlasPluginIssuesSettings.Exchange(const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('IssuesEnabled', IssuesEnabled);
  AIo.Text('IssuesBranchBase', IssuesBranchBase);
  AIo.Flag('IssuesTags', IssuesTags);
end;

{ TAtlasPluginIssueWorkSettings }

class function TAtlasPluginIssueWorkSettings.Defaults: TAtlasPluginIssueWorkSettings;
begin
  Result.IssuesCreate := True;
  Result.IssuesIdeColors := True;
end;

procedure TAtlasPluginIssueWorkSettings.Exchange(const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('IssuesCreate', IssuesCreate);
  AIo.Flag('IssuesIdeColors', IssuesIdeColors);
end;

end.
