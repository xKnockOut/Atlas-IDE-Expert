/// <summary>Vertrag der Zeiterfassung (#1267): Issue, offene Zeit, Buchungs- und Listendialog als Ansichten (die
/// Fenster liegen im Hosting).</summary>
unit Atlas.IDE.Tracker.Issues.Contract.Time;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.TimeWeek;

type
  /// <summary>Issue, auf das Zeit gezählt wird.</summary>
  TAtlasTimeIssue = record
    /// <summary>"github" oder "youtrack".</summary>
    Provider: string;
    /// <summary>Adresse des Trackers ohne "/" am Ende.</summary>
    Url: string;
    /// <summary>Projekt wie in TAtlasTrackerTarget ('' erlaubt).</summary>
    Project: string;
    Key: string;
    /// <summary>Issue AKey; Anbieter klein, Adresse ohne Leerraum und Schrägstrich am Ende.</summary>
    class function Create(const AProvider, AUrl, AProject, AKey: string): TAtlasTimeIssue; static;
    /// <summary>Kein Issue.</summary>
    class function None: TAtlasTimeIssue; static;
    /// <summary>Ist kein Issue gesetzt (Kennung leer)?</summary>
    function IsEmpty: Boolean;
    /// <summary>Vergleichswert: Adresse und Projekt klein, Kennung groß.</summary>
    function Id: string;
    /// <summary>Dasselbe Issue wie AOther (gleiche Id)?</summary>
    function Same(const AOther: TAtlasTimeIssue): Boolean;
  end;

  /// <summary>Noch nicht gebuchte Zeit eines Issues über alle Tage.</summary>
  TAtlasTimeOpen = record
    Issue: TAtlasTimeIssue;
    Seconds: Int64;
    FirstDay: Integer;
    LastDay: Integer;
  end;

{$SCOPEDENUMS ON}
  /// <summary>Was mit der Zeit geschieht: später fragen, gebucht, verworfen.</summary>
  TAtlasTimeDecision = (Later, Booked, Discarded);
  /// <summary>Art der Buchung: Work Item (YouTrack) oder Kommentar (GitHub, optional).</summary>
  TAtlasTimeBookMode = (WorkItem, Comment);
  /// <summary>Wahl in „Offene Zeitbuchungen“: schließen, buchen bzw. verwerfen der gewählten Zeile.</summary>
  TAtlasTimeListAction = (Close, Book, Discard);
{$SCOPEDENUMS OFF}

  /// <summary>AItem im Hintergrund buchen und ADone im Hauptthread aufrufen (genau einmal).</summary>
  TAtlasTimeBookEvent = reference to procedure(const AItem: TAtlasTrackerWorkItem;
    const ADone: TAtlasTrackerSendDone);
  /// <summary>Der Fehler bedeutet „Zeiterfassung im Projekt aus“.</summary>
  TAtlasTimeOffCheck = reference to function(const AResult: TAtlasTrackerWriteResult): Boolean;
  /// <summary>Text zu einem gescheiterten Schreiben (Fehlerzeile im Dialog).</summary>
  TAtlasTimeErrorText = reference to function(const AResult: TAtlasTrackerWriteResult): string;

  /// <summary>Was gebucht werden soll: ASeconds erfasste Zeit, Rounding issues.timeRounding, Date Tag der
  /// Buchung, Text Vorlage der Beschreibung; ErrorText (darf nil sein) beschreibt ein gescheitertes Buchen.
  /// </summary>
  TAtlasTimeRequest = record
    Key: string;
    Seconds: Int64;
    Rounding: Integer;
    Date: TDateTime;
    Text: string;
    Mode: TAtlasTimeBookMode;
    ErrorText: TAtlasTimeErrorText;
    /// <summary>Buchung von ASeconds Sekunden auf AKey mit Rundung, Datum, Text und Modus.</summary>
    class function Create(const AKey: string; ASeconds: Int64; ARounding: Integer; ADate: TDateTime;
      const AText: string; AMode: TAtlasTimeBookMode): TAtlasTimeRequest; static;
  end;

  /// <summary>Der offene Buchungsdialog für nachgeladene Werte.</summary>
  IAtlasTimeBookView = interface
    ['{5B0E3C71-2D84-4A9F-8E61-C3F7A2B9D045}']
    /// <summary>Arbeitstypen vom Tracker für die Klappliste.</summary>
    procedure SetWorkTypes(const ATypes: TArray<string>);
    /// <summary>Zeiterfassung im Projekt aus: Hinweis, „Buchen“ gesperrt.</summary>
    procedure SetTrackingOff;
    /// <summary>Erkennt am Fehler des Buchens „Zeiterfassung im Projekt aus“.</summary>
    procedure SetOffCheck(const ACheck: TAtlasTimeOffCheck);
    /// <summary>Grund AReason, warum das Buchen im Tracker gesperrt ist (#2437), bei TAtlasTimeBookMode.Comment der
    /// Kommentar; '' gibt wieder frei. Verwerfen, Später und lokales Vermerken bleiben.</summary>
    procedure SetLock(const AReason: string);
  end;

  /// <summary>Der Buchungsdialog ist offen (vor dem Zeigen); AView gilt bis zum Schließen.</summary>
  TAtlasTimeBookPrepared = reference to procedure(const AView: IAtlasTimeBookView);

  /// <summary>Die Dialoge der Zeiterfassung; in der IDE die Fenster, ohne Fenster still (Später bzw.
  /// Schließen).</summary>
  IAtlasTimeDialogs = interface
    ['{A4C1F8E2-6B37-4D05-9A1E-7F2C8D3B6E19}']
    /// <summary>„… buchen?“ modal; Entscheidung mit der gebuchten Zeit in AItem (gilt bei Booked). APrepare (darf
    /// nil sein) bekommt den Dialog vor dem Zeigen.</summary>
    function Book(const ARequest: TAtlasTimeRequest; const AOnBook: TAtlasTimeBookEvent;
      const APrepare: TAtlasTimeBookPrepared; out AItem: TAtlasTrackerWorkItem): TAtlasTimeDecision;
    /// <summary>„Offene Zeitbuchungen“ modal; Book bzw. Discard mit der gewählten Zeile in AIndex. AWeek (darf nil
    /// sein) lädt den Reiter „Diese Woche“; nil = kein Reiter.</summary>
    function ChooseOpen(const AItems: TArray<TAtlasTimeOpen>; const AWeek: TAtlasTimeWeekOpen;
      out AIndex: Integer): TAtlasTimeListAction;
  end;

implementation

{ TAtlasTimeIssue }

class function TAtlasTimeIssue.Create(const AProvider, AUrl, AProject, AKey: string): TAtlasTimeIssue;
begin
  Result.Provider := LowerCase(Trim(AProvider));
  Result.Url := Trim(AUrl);
  while Result.Url.EndsWith('/') do
  begin
    Result.Url := Copy(Result.Url, 1, Length(Result.Url) - 1);
  end;
  Result.Project := Trim(AProject);
  Result.Key := Trim(AKey);
end;

class function TAtlasTimeIssue.None: TAtlasTimeIssue;
begin
  Result := Create('', '', '', '');
end;

function TAtlasTimeIssue.IsEmpty: Boolean;
begin
  Result := Key = '';
end;

function TAtlasTimeIssue.Id: string;
begin
  Result := LowerCase(Url) + '|' + LowerCase(Project) + '|' + UpperCase(Key);
end;

function TAtlasTimeIssue.Same(const AOther: TAtlasTimeIssue): Boolean;
begin
  Result := Id = AOther.Id;
end;

{ TAtlasTimeRequest }

class function TAtlasTimeRequest.Create(const AKey: string; ASeconds: Int64; ARounding: Integer; ADate: TDateTime;
  const AText: string; AMode: TAtlasTimeBookMode): TAtlasTimeRequest;
begin
  Result := Default(TAtlasTimeRequest);
  Result.Key := AKey;
  Result.Seconds := ASeconds;
  Result.Rounding := ARounding;
  Result.Date := ADate;
  Result.Text := AText;
  Result.Mode := AMode;
end;

end.
