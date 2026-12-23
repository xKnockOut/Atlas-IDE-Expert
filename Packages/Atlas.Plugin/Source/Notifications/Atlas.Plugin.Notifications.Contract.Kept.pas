/// <summary>Dauerhafter Verlauf einer Quelle in der Benachrichtigungszentrale: Einträge, die eine Sitzung überleben.
/// </summary>
/// <remarks>
/// Einträge mit eigenem Zeitpunkt, Gelesen-Stand und Schlüssel (#3743). Eine Quelle meldet ihren Verlauf mit Keep an,
/// reicht gespeicherte und neue Einträge mit Put hinein und erfährt über TAtlasKeptNotificationOwner, was der Benutzer
/// gelesen oder geleert hat. Speichern und Aufbewahren macht die Quelle selbst; die Zentrale zeigt nur. Diese Einträge
/// werden nie zusammengefasst und zählen nicht zu MaxEntries.</remarks>
unit Atlas.Plugin.Notifications.Contract.Kept;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Notifications.Contract;

type
  /// <summary>Ein Eintrag eines dauerhaften Verlaufs.</summary>
  TAtlasKeptNotification = record
    /// <summary>Schlüssel, eindeutig je Quelle und gleich über Sitzungen hinweg.</summary>
    Key: string;
    /// <summary>Schweregrad; bestimmt das Symbol.</summary>
    Severity: TAtlasNotificationSeverity;
    /// <summary>Titel, eine Zeile.</summary>
    Title: string;
    /// <summary>Zweite Zeile unter dem Titel; leer = keine.</summary>
    Text: string;
    /// <summary>Zeitpunkt des Ereignisses (Ortszeit).</summary>
    Time: TDateTime;
    /// <summary>Schon gelesen.</summary>
    Read: Boolean;
    /// <summary>Aktionen am Eintrag; die Eingabetaste führt die erste aus.</summary>
    Actions: TArray<TAtlasNotificationAction>;
    /// <summary>Bild am Eintrag; nil = keins.</summary>
    Picture: TAtlasNotificationPicture;
  end;

  /// <summary>Was die Quelle eines Verlaufs von der Zentrale erfährt.</summary>
  TAtlasKeptNotificationOwner = record
    /// <summary>Aufbewahrung in Tagen, nur zur Anzeige; ab 1.</summary>
    Days: Integer;
    /// <summary>Einträge mit diesen Schlüsseln sind jetzt gelesen.</summary>
    MarkedRead: TProc<TArray<string>>;
    /// <summary>„Liste leeren“ hat die Einträge mit diesen Schlüsseln entfernt.</summary>
    Removed: TProc<TArray<string>>;
  end;

  /// <summary>Verlauf je Quelle; die Zentrale setzt ihn neben IAtlasNotificationCenter um (Supports). Aus jedem Thread;
  /// die Rückrufe laufen im Thread des Aufrufers, der liest bzw. leert.</summary>
  IAtlasNotificationHistory = interface
    ['{3B8E51D7-9A04-4C6F-A2D3-70F1C95E8B46}']
    /// <summary>Verlauf der Quelle ASource anmelden; ein zweiter Aufruf ersetzt Frist und Rückrufe.</summary>
    procedure Keep(const ASource: string; const AOwner: TAtlasKeptNotificationOwner);
    /// <summary>Verlauf abmelden; seine Einträge verschwinden aus der Liste, ohne Removed zu melden.</summary>
    procedure Release(const ASource: string);
    /// <summary>Einträge aufnehmen, nach Zeit einsortiert; ein bekannter Schlüssel ersetzt seinen Eintrag. Ergebnis wie
    /// Notify: Verhalten der Quelle. Bei Off und mit ausgeschalteter Zentrale entsteht nichts.</summary>
    function Put(const ASource: string; const AEntries: TArray<TAtlasKeptNotification>): TAtlasNotificationMode;
    /// <summary>Einträge mit diesen Schlüsseln entfernen (Frist abgelaufen), ohne Removed zu melden.</summary>
    procedure Drop(const ASource: string; const AKeys: TArray<string>);
    /// <summary>Einträge mit diesen Schlüsseln als gelesen zeigen, ohne MarkedRead zu melden.</summary>
    procedure SetRead(const ASource: string; const AKeys: TArray<string>);
    /// <summary>Aufbewahrung der Quelle in Tagen; 0 = kein Verlauf, nur diese Sitzung.</summary>
    function DaysOf(const ASource: string): Integer;
    /// <summary>Alle Einträge der Quelle als gelesen markieren, auch die ohne Verlauf; '' = alle Quellen.</summary>
    procedure MarkSourceRead(const ASource: string);
    /// <summary>Alle Einträge der Quelle entfernen, auch die ohne Verlauf, und ihr Removed melden; '' = alle Quellen.
    /// </summary>
    procedure ClearSource(const ASource: string);
  end;

implementation

end.
