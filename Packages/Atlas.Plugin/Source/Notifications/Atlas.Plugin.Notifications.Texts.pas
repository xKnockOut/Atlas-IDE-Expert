/// <summary>Texte und Farben der Einträge der Benachrichtigungszentrale: Name einer Quelle, Signalfarbe,
/// Zeitangabe, Aufbewahrung.</summary>
/// <remarks>
/// Texte und Farben der Einträge der Benachrichtigungszentrale (#601): Name einer Quelle, Signalfarbe nach Schwere,
/// Zeitangabe und Aufbewahrung (#3743). Liest die Liste der Zentrale ebenso wie die Einstellungsseite (Verhalten je
/// Quelle).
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
    /// <summary>„gerade eben“, „vor 5 Min.“, heute „vor 1 Std.“, „gestern, 16:40“, davor „07.12., 09:02“. ATime nach
    /// ANow ist „gerade eben“: Die Uhr eines Servers darf vorgehen.</summary>
    class function TimeText(ATime, ANow: TDateTime): string; static;
    /// <summary>Angabe rechts am Eintrag: mit AWithSource seine Quelle, dann die Zeit, bei gelesenen mit Zusatz:
    /// „Issues · gestern, 16:40 · gelesen“.</summary>
    class function StampText(const AItem: IAtlasNotification; ANow: TDateTime; AWithSource: Boolean): string; static;
    /// <summary>Aufbewahrung einer Quelle: „Aufbewahren: 30 Tage“; '' bei 0 Tagen (kein Verlauf).</summary>
    class function KeepText(ADays: Integer): string; static;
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
  cSourceTexts: array[0..18] of TSourceText = (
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
    (Source: TAtlasNotificationSources.cNotes; Id: TAtlasNotificationsTextId.NotificationsSourceNotes),
    (Source: TAtlasNotificationSources.cRename; Id: TAtlasNotificationsTextId.NotificationsSourceRename),
    (Source: TAtlasNotificationSources.cFuse; Id: TAtlasNotificationsTextId.NotificationsSourceFuse),
    (Source: TAtlasNotificationSources.cMemory; Id: TAtlasNotificationsTextId.NotificationsSourceMemory),
    (Source: TAtlasNotificationSources.cPackages; Id: TAtlasNotificationsTextId.NotificationsSourcePackages),
    (Source: TAtlasNotificationSources.cEdition; Id: TAtlasNotificationsTextId.NotificationsSourceEdition));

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
const
  cTime = 'hh":"nn';
  cDateAndTime = 'dd.mm., hh":"nn';
var
  mMinutes: Int64;
begin
  mMinutes := 0;
  if ATime < ANow then
  begin
    mMinutes := MinutesBetween(ANow, ATime);
  end;
  if mMinutes = 0 then
  begin
    Result := TAtlasNotificationsStrings.Text(TAtlasNotificationsTextId.NotificationsJustNow);
  end
  else if mMinutes < MinsPerHour then
  begin
    Result := TAtlasNotificationsStrings.Fmt(TAtlasNotificationsTextId.NotificationsMinutesAgo, [mMinutes]);
  end
  else if IsSameDay(ATime, ANow) then
  begin
    Result := TAtlasNotificationsStrings.Fmt(TAtlasNotificationsTextId.NotificationsHoursAgo,
      [mMinutes div MinsPerHour]);
  end
  else if IsSameDay(ATime, IncDay(ANow, -1)) then
  begin
    Result := TAtlasNotificationsStrings.Fmt(TAtlasNotificationsTextId.NotificationsYesterday,
      [FormatDateTime(cTime, ATime, TFormatSettings.Invariant)]);
  end
  else
  begin
    Result := FormatDateTime(cDateAndTime, ATime, TFormatSettings.Invariant);
  end;
end;

class function TAtlasNotificationTexts.StampText(const AItem: IAtlasNotification; ANow: TDateTime;
  AWithSource: Boolean): string;
const
  cSeparator = ' · ';
begin
  Result := TimeText(AItem.Time, ANow);
  if AWithSource then
  begin
    Result := SourceCaption(AItem.Source) + cSeparator + Result;
  end;
  if AItem.Read then
  begin
    Result := Result + cSeparator + TAtlasNotificationsStrings.Text(TAtlasNotificationsTextId.NotificationsReadMark);
  end;
end;

class function TAtlasNotificationTexts.KeepText(ADays: Integer): string;
begin
  if ADays <= 0 then
  begin
    Result := '';
  end
  else if ADays = 1 then
  begin
    Result := TAtlasNotificationsStrings.Text(TAtlasNotificationsTextId.NotificationsKeepDay);
  end
  else
  begin
    Result := TAtlasNotificationsStrings.Fmt(TAtlasNotificationsTextId.NotificationsKeepDays, [ADays]);
  end;
end;

end.
