/// <summary>Vertrag des Reiters „Diese Woche“: eigene Zeitbuchungen lesen, Woche und Ansicht, ohne VCL.</summary>
/// <remarks>
/// Ein Tracker mit Zeiterfassung (YouTrack) liest die Buchungen des angemeldeten Benutzers über
/// IAtlasTrackerTimeReader. Atlas.IDE.Tracker.Issues.Internals.TimeWeek macht daraus eine Woche mit einer Zeile je
/// Issue und
/// Arbeitstyp, der Dialog „Offene Zeitbuchungen“ zeigt sie in einem eigenen Reiter. Gelesen wird erst, wenn der Reiter
/// zum ersten Mal erscheint; gespeichert wird nichts davon, es sind persönliche Daten.
/// Tage sind ganze Zahlen (Trunc des Datums): Der Tracker bucht auf Kalendertage, eine Uhrzeit gibt es nicht.
/// </remarks>
unit Atlas.IDE.Tracker.Issues.Contract.TimeWeek;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract;

type
  /// <summary>Eine Zeitbuchung aus dem Tracker.</summary>
  TAtlasTrackerTimeItem = record
    /// <summary>Tag der Arbeit (Trunc des Datums).</summary>
    Day: Integer;
    /// <summary>Gebuchte Dauer, immer über 0.</summary>
    Minutes: Integer;
    /// <summary>Arbeitstyp; '' ohne.</summary>
    WorkType: string;
    /// <summary>Kennung des Issues ("ATL-123").</summary>
    Key: string;
    /// <summary>Titel des Issues.</summary>
    Summary: string;
  end;

  /// <summary>Ergebnis des Lesens: alle Buchungen oder ein Fehler, nie ein Teil ohne Hinweis.</summary>
  TAtlasTrackerTimeRead = record
    /// <summary>Gelesen; sonst nennt Error den Grund und Items ist leer.</summary>
    Succeeded: Boolean;
    /// <summary>Buchungen in der Reihenfolge des Trackers.</summary>
    Items: TArray<TAtlasTrackerTimeItem>;
    /// <summary>Es gibt womöglich mehr Buchungen als gelesen.</summary>
    Truncated: Boolean;
    /// <summary>Grund, wenn nicht gelesen wurde.</summary>
    Error: TAtlasCiFetchError;
    /// <summary>Nicht gelesen wegen AError.</summary>
    class function Failed(AError: TAtlasCiFetchError): TAtlasTrackerTimeRead; static;
  end;

  /// <summary>Eigene Zeitbuchungen lesen; optional am Anbieter, im Hintergrund.</summary>
  IAtlasTrackerTimeReader = interface
    ['{88571BFE-5D93-4427-BE6E-36B3D4F112D1}']
    /// <summary>Buchungen des angemeldeten Benutzers von AFirstDay bis ALastDay, beide eingeschlossen, in allen
    /// Projekten des Servers. ACall.TimeoutMs gilt für die ganze Abfrage.</summary>
    function ReadTime(const ACall: TAtlasTrackerCall; AFirstDay, ALastDay: Integer): TAtlasTrackerTimeRead;
  end;

  /// <summary>Minuten je Wochentag, 0 = Montag.</summary>
  TAtlasTimeWeekMinutes = array[0..6] of Integer;

  /// <summary>Gebuchte Zeit eines Issues mit einem Arbeitstyp.</summary>
  TAtlasTimeWeekRow = record
    /// <summary>Kennung des Issues.</summary>
    Key: string;
    /// <summary>Titel des Issues.</summary>
    Summary: string;
    /// <summary>Arbeitstyp; '' ohne.</summary>
    WorkType: string;
    /// <summary>Minuten je Tag.</summary>
    Minutes: TAtlasTimeWeekMinutes;
    /// <summary>Minuten der ganzen Woche.</summary>
    Total: Integer;
  end;

  /// <summary>Gebuchte Zeit einer Woche von Montag bis Sonntag.</summary>
  TAtlasTimeWeek = record
    /// <summary>Erster Tag der Woche (Trunc des Datums).</summary>
    Monday: Integer;
    /// <summary>Zeilen nach Projekt, Nummer und Arbeitstyp; leer, wenn nichts gebucht ist.</summary>
    Rows: TArray<TAtlasTimeWeekRow>;
    /// <summary>Summen je Tag über alle Zeilen.</summary>
    Sums: TAtlasTimeWeekMinutes;
    /// <summary>Summe der Woche.</summary>
    Total: Integer;
    /// <summary>So viele Buchungen sind gezählt.</summary>
    Entries: Integer;
    /// <summary>Es gibt womöglich mehr Buchungen; die Summen sind dann zu klein.</summary>
    Truncated: Boolean;
  end;

  /// <summary>Der Reiter „Diese Woche“ für die nachgeladene Woche; nach dem Schließen des Dialogs wirkungslos. Nur
  /// Hauptthread.</summary>
  IAtlasTimeWeekView = interface
    ['{6D42F449-F183-4A78-A367-9C80EB37A033}']
    /// <summary>Woche zeigen.</summary>
    procedure ShowWeek(const AWeek: TAtlasTimeWeek);
    /// <summary>Statt der Woche den Grund AText zeigen.</summary>
    procedure ShowFailed(const AText: string);
  end;

  /// <summary>Der Reiter erscheint zum ersten Mal: Woche laden und an AView geben.</summary>
  TAtlasTimeWeekOpen = reference to procedure(const AView: IAtlasTimeWeekView);

implementation

{ TAtlasTrackerTimeRead }

class function TAtlasTrackerTimeRead.Failed(AError: TAtlasCiFetchError): TAtlasTrackerTimeRead;
begin
  Result := Default(TAtlasTrackerTimeRead);
  Result.Error := AError;
end;

end.
