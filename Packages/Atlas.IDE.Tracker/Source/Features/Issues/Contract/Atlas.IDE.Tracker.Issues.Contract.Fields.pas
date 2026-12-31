/// <summary>Vertrag der Felder eines Issues: lesen, erlaubte Werte, schreiben.</summary>
/// <remarks>
/// Felder eines Issues (#2434) in der Reihenfolge des Projekts, unabhängig vom Namen des Felds: Wie ein Feld bearbeitet
/// wird, sagt TAtlasIssueField.Kind. Anbieter mit eigenen Feldern setzen IAtlasTrackerIssueFields um; gefragt wird mit
/// Supports. Board und Sprint, bei YouTrack auch das Projekt, stehen als weitere Felder in der Liste.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.Fields;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Visibility,
  Atlas.IDE.Tracker.Issues.Contract.Transitions;

type
{$SCOPEDENUMS ON}
  /// <summary>Wie ein Feld bearbeitet wird.</summary>
  TAtlasIssueFieldType = (
    /// <summary>Unbekannte Art: nur lesen.</summary>
    Unknown,
    /// <summary>Werte aus einer Liste des Projekts (Aufzählung, Zustand, Version, Build, Label, Meilenstein).</summary>
    Choice,
    /// <summary>Person.</summary>
    User,
    /// <summary>Gruppe von Personen.</summary>
    Group,
    /// <summary>Zustand mit festen Übergängen (TAtlasIssueField.Events).</summary>
    StateMachine,
    /// <summary>Einzeiliger Text.</summary>
    Text,
    /// <summary>Mehrzeiliger Text.</summary>
    LongText,
    /// <summary>Ganze Zahl.</summary>
    Whole,
    /// <summary>Kommazahl.</summary>
    Decimal,
    /// <summary>Tag.</summary>
    Date,
    /// <summary>Tag und Uhrzeit.</summary>
    DateTime,
    /// <summary>Zeitraum, z. B. eine Schätzung.</summary>
    Period,
    /// <summary>Boards und Sprints, in denen das Issue liegt.</summary>
    Board,
    /// <summary>Projekt; ein Wechsel ändert die Kennung.</summary>
    Project);
{$SCOPEDENUMS OFF}

  /// <summary>IDs der Felder, die der Tracker nicht als Projektfeld führt; ihr Name ist leer, Atlas beschriftet sie.
  /// </summary>
  TAtlasIssueFieldIds = record
  public const
    /// <summary>Boards und Sprints.</summary>
    cBoards = '$boards';
    /// <summary>Projekt.</summary>
    cProject = '$project';
    /// <summary>Zuständige (GitHub).</summary>
    cAssignees = '$assignees';
    /// <summary>Labels (GitHub).</summary>
    cLabels = '$labels';
    /// <summary>Meilenstein (GitHub).</summary>
    cMilestone = '$milestone';
  end;

  /// <summary>Ein Wert eines Felds bzw. ein Eintrag seiner Werteliste.</summary>
  TAtlasIssueFieldValue = record
    /// <summary>ID beim Tracker; '' unbekannt.</summary>
    Id: string;
    /// <summary>Anzeigename.</summary>
    Name: string;
    /// <summary>Anmeldename einer Person; '' sonst.</summary>
    Login: string;
    /// <summary>Adresse des Bildes einer Person (#2455), geprüft wie TAtlasTrackerUser.Avatar; '' ohne.</summary>
    Avatar: string;
    /// <summary>Farbe beim Tracker (#rrggbb); '' ohne.</summary>
    Color: string;
    /// <summary>Board eines Sprints; '' sonst.</summary>
    Group: string;
    /// <summary>Wert mit ID AId und Namen AName.</summary>
    class function Create(const AId, AName: string): TAtlasIssueFieldValue; static;
    /// <summary>Person mit ID, Anmeldename und Anzeigename; ohne Anzeigename steht der Anmeldename da.</summary>
    class function Person(const AId, ALogin, AName: string): TAtlasIssueFieldValue; static;
    /// <summary>Derselbe Wert: gleiche ID, ohne ID gleicher Anmeldename, sonst Gruppe und Name (ohne Groß- und
    /// Kleinschreibung).</summary>
    function SameAs(const AOther: TAtlasIssueFieldValue): Boolean;
    /// <summary>Steht der Wert (SameAs) in AValues?</summary>
    function IsAmong(const AValues: TArray<TAtlasIssueFieldValue>): Boolean;
  end;

  /// <summary>Ein Feld des Issues mit seinem Wert.</summary>
  TAtlasIssueField = record
    /// <summary>ID des Felds am Issue ("82-11") oder aus TAtlasIssueFieldIds; eindeutig je Issue.</summary>
    Id: string;
    /// <summary>ID des Felds im Projekt, zum Lesen der erlaubten Werte; '' ohne.</summary>
    ProjectFieldId: string;
    /// <summary>Name wie beim Tracker; '' bei den Feldern aus TAtlasIssueFieldIds.</summary>
    Name: string;
    /// <summary>Art beim Tracker (YouTrack "$type"), geht beim Schreiben unverändert zurück.</summary>
    TypeName: string;
    Kind: TAtlasIssueFieldType;
    /// <summary>Mehrere Werte zugleich.</summary>
    Multi: Boolean;
    /// <summary>„Leer“ ist erlaubt.</summary>
    CanBeEmpty: Boolean;
    /// <summary>Text des Projekts für den leeren Wert ("Nicht zugewiesen"); '' ohne.</summary>
    EmptyText: string;
    /// <summary>Nur für einen Teil der Benutzer sichtbar (YouTrack „privat“); eigenes Recht zum Ändern.</summary>
    Restricted: Boolean;
    /// <summary>Gewählte Werte; leer = nicht gesetzt. Einfache Felder tragen den Wert in Raw.</summary>
    Values: TArray<TAtlasIssueFieldValue>;
    /// <summary>Wert einfacher Felder in neutraler Schreibweise: Zahl mit Punkt, Datum in Millisekunden seit 1970
    /// (UTC), Text unverändert, Zeitraum in Minuten oder, wo Atlas die Länge von Tag und Woche nicht kennt, in der
    /// Schreibweise des Trackers ("1w 2d"); '' = nicht gesetzt.</summary>
    Raw: string;
    /// <summary>Anzeige des Trackers zu Raw (Zeitraum: "2h 30m"); '' ohne.</summary>
    Shown: string;
    /// <summary>StateMachine: Übergänge ab dem aktuellen Wert.</summary>
    Events: TArray<TAtlasTrackerTransition>;
    /// <summary>Warum sich der Wert nicht lesen ließ, während das übrige Issue da ist; '' = gelesen. Der Wert ist dann
    /// unbekannt, das Feld nicht änderbar.</summary>
    Problem: string;
    /// <summary>Kein Wert gesetzt.</summary>
    function IsEmpty: Boolean;
    /// <summary>Der Wert steht in Raw statt in Values.</summary>
    function IsSimple: Boolean;
  end;

  /// <summary>Alle Felder eines Issues.</summary>
  TAtlasIssueFieldSheet = record
    /// <summary>Kennung des Issues.</summary>
    Key: string;
    /// <summary>ID und Kürzel des Projekts.</summary>
    ProjectId: string;
    Project: string;
    /// <summary>Felder in der Reihenfolge des Projekts.</summary>
    Fields: TArray<TAtlasIssueField>;
    /// <summary>Feld mit der ID AId; False ohne.</summary>
    function Find(const AId: string; out AField: TAtlasIssueField): Boolean;
  end;

  /// <summary>Neuer Wert eines Felds.</summary>
  TAtlasIssueFieldChange = record
    /// <summary>Feld, wie es gelesen wurde.</summary>
    Field: TAtlasIssueField;
    /// <summary>Neue Werte vollständig, auch bei mehreren; leer = Wert entfernen.</summary>
    Values: TArray<TAtlasIssueFieldValue>;
    /// <summary>Neuer Wert einfacher Felder, geschrieben wie TAtlasIssueField.Raw; '' = Wert entfernen.</summary>
    Raw: string;
    /// <summary>StateMachine: Übergang; Id '' = keiner.</summary>
    Event: TAtlasTrackerTransition;
    /// <summary>Kommentar (Markdown) zur Änderung; '' ohne.</summary>
    Comment: string;
    /// <summary>Wer den Kommentar sieht (#2436); ohne Wahl gilt die Vorgabe des Projekts.</summary>
    Audience: TAtlasCommentAudience;
  end;

  /// <summary>Felder eines Issues lesen und einzeln ändern (#2434); optional am Anbieter. Alles läuft im Hintergrund,
  /// höchstens ACall.TimeoutMs je Aufruf. Zum Schreiben muss ACall.Transport IAtlasCiSend unterstützen.</summary>
  IAtlasTrackerIssueFields = interface
    ['{5E0B7A64-2C19-4D83-9F57-B3A8C46D1E20}']
    /// <summary>Alle Felder des Issues AKey mit Wert und Art.</summary>
    function ReadFields(const ACall: TAtlasTrackerCall; const AKey: string;
      out ASheet: TAtlasIssueFieldSheet): TAtlasTrackerWriteResult;
    /// <summary>Erlaubte Werte des Felds AField im Projekt von ASheet, ohne archivierte, in der Reihenfolge des
    /// Projekts. Fehlen welche, steht der Grund bei Erfolg in Message.</summary>
    function ReadChoices(const ACall: TAtlasTrackerCall; const ASheet: TAtlasIssueFieldSheet;
      const AField: TAtlasIssueField; out AValues: TArray<TAtlasIssueFieldValue>): TAtlasTrackerWriteResult;
    /// <summary>AChange am Issue AKey schreiben. ANewKey: Kennung danach; nur nach einem Wechsel des Projekts eine
    /// andere als AKey. Bei einer Ablehnung trägt das Ergebnis die Meldung des Trackers.</summary>
    function WriteField(const ACall: TAtlasTrackerCall; const AKey: string; const AChange: TAtlasIssueFieldChange;
      out ANewKey: string): TAtlasTrackerWriteResult;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasIssueFieldValue }

class function TAtlasIssueFieldValue.Create(const AId, AName: string): TAtlasIssueFieldValue;
begin
  Result := Default(TAtlasIssueFieldValue);
  Result.Id := AId;
  Result.Name := AName;
end;

class function TAtlasIssueFieldValue.Person(const AId, ALogin, AName: string): TAtlasIssueFieldValue;
begin
  Result := Create(AId, AName);
  Result.Login := ALogin;
  if AName = '' then
  begin
    Result.Name := ALogin;
  end;
end;

function TAtlasIssueFieldValue.SameAs(const AOther: TAtlasIssueFieldValue): Boolean;
begin
  if (Id <> '') and (AOther.Id <> '') then
  begin
    Result := Id = AOther.Id;
  end
  else if (Login <> '') and (AOther.Login <> '') then
  begin
    Result := SameText(Login, AOther.Login);
  end
  else
  begin
    Result := SameText(Group, AOther.Group) and SameText(Name, AOther.Name);
  end;
end;

function TAtlasIssueFieldValue.IsAmong(const AValues: TArray<TAtlasIssueFieldValue>): Boolean;
var
  mValue: TAtlasIssueFieldValue;
begin
  Result := False;
  for mValue in AValues do
  begin
    Result := Result or SameAs(mValue);
  end;
end;

{ TAtlasIssueField }

function TAtlasIssueField.IsSimple: Boolean;
begin
  Result := Kind in [TAtlasIssueFieldType.Text, TAtlasIssueFieldType.LongText, TAtlasIssueFieldType.Whole,
    TAtlasIssueFieldType.Decimal, TAtlasIssueFieldType.Date, TAtlasIssueFieldType.DateTime,
    TAtlasIssueFieldType.Period];
end;

function TAtlasIssueField.IsEmpty: Boolean;
begin
  if IsSimple then
  begin
    Result := Raw = '';
  end
  else
  begin
    Result := Length(Values) = 0;
  end;
end;

{ TAtlasIssueFieldSheet }

function TAtlasIssueFieldSheet.Find(const AId: string; out AField: TAtlasIssueField): Boolean;
var
  mField: TAtlasIssueField;
begin
  Result := False;
  AField := Default(TAtlasIssueField);
  for mField in Fields do
  begin
    if not Result and (mField.Id = AId) then
    begin
      AField := mField;
      Result := True;
    end;
  end;
end;

end.
