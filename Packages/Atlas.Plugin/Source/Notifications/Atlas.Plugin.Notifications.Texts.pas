/// <summary>Texte und Farben der Einträge der Benachrichtigungszentrale: Name einer Quelle, Signalfarbe,
/// Uhrzeit.</summary>
/// <remarks>
/// Texte und Farben der Einträge der Benachrichtigungszentrale (#601): Name einer Quelle, Signalfarbe nach Schwere,
/// Uhrzeit. Liest die Liste der Zentrale ebenso wie die Einstellungsseite (Verhalten je Quelle).
/// </remarks>
unit Atlas.Plugin.Notifications.Texts;

interface

uses
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Style.Signal,
  Atlas.Plugin.Notifications.Contract;

type
  /// <summary>Texte und Farben der Einträge, auch für die Einstellungen.</summary>
  TAtlasNotificationTexts = record
    /// <summary>Name der Quelle in der Sprache der Oberfläche; unbekannte Quellen mit ihrer Kennung.</summary>
    class function SourceCaption(const ASource: string): string; static;
    /// <summary>Signalfarben von Symbol und Balken: Info blau, Warnung gelb, Fehler rot; dieselben kräftigen
    /// Farben wie Plakette und Zähler der Atlas-Statusleiste (#1255), nicht die Textfarben.</summary>
    class function SeveritySignal(const AColors: TAtlasColors; ASeverity: TAtlasNotificationSeverity): TAtlasSignal;
      static;
    /// <summary>Uhrzeit "hh:nn"; an einem anderen Tag als ANow mit Datum "dd.mm. hh:nn".</summary>
    class function TimeText(ATime, ANow: TDateTime): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.Plugin.Notifications.Sources,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Notifications.Strings;

{ TAtlasNotificationTexts }

type
  /// <summary>Quelle mit eigenem Text in TAtlasNotificationsStrings.</summary>
  TSourceText = record
    Source: string;
    Id: TAtlasNotificationsTextId;
  end;

const
  cSourceTexts: array[0..13] of TSourceText = (
    (Source: TAtlasNotificationSources.cBuild; Id: TAtlasNotificationsTextId.NotificationsSourceBuild),
    (Source: TAtlasNotificationSources.cCheck; Id: TAtlasNotificationsTextId.NotificationsSourceCheck),
    (Source: TAtlasNotificationSources.cReload; Id: TAtlasNotificationsTextId.NotificationsSourceReload),
    (Source: TAtlasNotificationSources.cServer; Id: TAtlasNotificationsTextId.NotificationsSourceServer),
    (Source: TAtlasNotificationSources.cShortcutTips; Id: TAtlasNotificationsTextId.NotificationsSourceShortcutTips),
    (Source: TAtlasNotificationSources.cBuildServer; Id: TAtlasNotificationsTextId.NotificationsSourceBuildServer),
    (Source: TAtlasNotificationSources.cOpenBuild; Id: TAtlasNotificationsTextId.NotificationsSourceOpenBuild),
    (Source: TAtlasNotificationSources.cHidden; Id: TAtlasNotificationsTextId.NotificationsSourceHidden),
    (Source: TAtlasNotificationSources.cIssues; Id: TAtlasNotificationsTextId.NotificationsSourceIssues),
    (Source: TAtlasNotificationSources.cRuleChecks; Id: TAtlasNotificationsTextId.NotificationsSourceRuleChecks),
    (Source: TAtlasNotificationSources.cDebugFiles; Id: TAtlasNotificationsTextId.NotificationsSourceDebugFiles),
    (Source: TAtlasNotificationSources.cBranchSession; Id: TAtlasNotificationsTextId.NotificationsSourceBranchSession),
    (Source: TAtlasNotificationSources.cChangesCheck; Id: TAtlasNotificationsTextId.NotificationsSourceChangesCheck),
    (Source: TAtlasNotificationSources.cNotes; Id: TAtlasNotificationsTextId.NotificationsSourceNotes));

class function TAtlasNotificationTexts.SourceCaption(const ASource: string): string;
var
  mText: TSourceText;
begin
  for mText in cSourceTexts do
  begin
    if SameText(ASource, mText.Source) then
    begin
      Exit(TAtlasNotificationsStrings.Text(mText.Id));
    end;
  end;
  // Quellen, deren Titel schon in den allgemeinen Texten steht.
  if SameText(ASource, TAtlasNotificationSources.cUnitRename) then
  begin
    Result := TAtlasStrings.Text(TAtlasTextId.UnitRenameTitle);
  end
  else if SameText(ASource, TAtlasNotificationSources.cMinimap) then
  begin
    Result := TAtlasStrings.Text(TAtlasTextId.MinimapNoticeTitle);
  end
  else if SameText(ASource, TAtlasNotificationSources.cNewIssue) then
  begin
    Result := TAtlasStrings.Text(TAtlasTextId.NewIssueCreatedTitle);
  end
  else
  begin
    Result := ASource;
  end;
end;

class function TAtlasNotificationTexts.SeveritySignal(const AColors: TAtlasColors;
  ASeverity: TAtlasNotificationSeverity): TAtlasSignal;
begin
  case ASeverity of
    TAtlasNotificationSeverity.Warning:
      Result := AColors.Signals.Get(TAtlasSignalKind.Warn);
    TAtlasNotificationSeverity.Error:
      Result := AColors.Signals.Get(TAtlasSignalKind.Error);
  else
    Result := AColors.Signals.Get(TAtlasSignalKind.Info);
  end;
end;

class function TAtlasNotificationTexts.TimeText(ATime, ANow: TDateTime): string;
begin
  if IsSameDay(ATime, ANow) then
  begin
    Result := FormatDateTime('hh":"nn', ATime);
  end
  else
  begin
    Result := FormatDateTime('dd.mm. hh":"nn', ATime);
  end;
end;

end.
