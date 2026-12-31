/// <summary>Stand der Feldleiste zum gezeigten Issue: Felder, Sperre, laufendes Schreiben, letzte Ablehnung.</summary>
/// <remarks>
/// Was die Feldleiste (#2434) gerade zeigt, ohne Tracker und Fenster. Die Steuerung (IssueFields) liest und schreibt,
/// diese Unit sagt, welche Zeilen daraus werden und welches Feld sich ändern lässt.
/// - Felder aus dem Zwischenspeicher stehen gesperrt mit einem Grund da, bis sie frisch gelesen sind.
/// - Wird ein Neuladen abgebrochen, gelten frisch gelesene Felder weiter; TakeMissed sagt, dass das Lesen aussteht.
/// - Je Issue läuft höchstens ein Schreiben; so lange sind die anderen Felder gesperrt. Es gehört zu seinem Issue: Wer
///   weiterblättert und zurückkommt, findet das Feld noch beschäftigt.
/// - Kam nach dem Schreiben keine klare Antwort (Doubt), entscheidet das nächste Lesen, ob die Meldung stehen bleibt.
/// Nur im Hauptthread benutzen.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.FieldState;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Contract.Fields,
  Atlas.IDE.Tracker.Issues.Contract.FieldsView,
  Atlas.IDE.Tracker.Issues.Contract.Preview,
  Atlas.IDE.Tracker.Issues.Internals.FieldRows;

type
  /// <summary>Grund, warum sich AField am Issue AKey nicht ändern lässt; '' = änderbar.</summary>
  TAtlasIssueFieldsLock = reference to function(const ATarget: TAtlasTrackerTarget; const AKey: string;
    const AField: TAtlasIssueField): string;

  /// <summary>Stand der Feldleiste zum gezeigten Issue.</summary>
  TAtlasIssueFieldState = class
  private type
    /// <summary>Meldung unter einem Feld.</summary>
    TProblem = record
      /// <summary>Feld (ID); '' = keine Meldung.</summary>
      FieldId: string;
      /// <summary>Text.</summary>
      Text: string;
      /// <summary>Der Tracker kann die Änderung trotzdem haben: Das nächste Lesen entscheidet.</summary>
      InDoubt: Boolean;
      /// <summary>Diese Änderung; nur mit InDoubt.</summary>
      Change: TAtlasIssueFieldChange;
    end;
    /// <summary>Kommentar, der noch nicht am Issue steht.</summary>
    TKept = record
      /// <summary>Feld (ID), zu dessen Änderung er gehört; '' ohne.</summary>
      FieldId: string;
      /// <summary>Text.</summary>
      Text: string;
      /// <summary>Wer ihn sehen soll; nil ohne Auswahl.</summary>
      Audience: IAtlasAudienceChoice;
    end;
  private
    /// <summary>Gezeigtes Issue.</summary>
    FEntry: TAtlasIssueHistoryEntry;
    /// <summary>Es wird eins gezeigt.</summary>
    FHasEntry: Boolean;
    /// <summary>Seine Felder.</summary>
    FSheet: TAtlasIssueFieldSheet;
    /// <summary>Die Felder sind bekannt, frisch oder aus dem Zwischenspeicher.</summary>
    FHasSheet: Boolean;
    /// <summary>Warum alle Felder gesperrt sind; '' = frisch gelesen.</summary>
    FReason: string;
    /// <summary>Feld (ID), das bis zum nächsten Lesen gesperrt ist; '' ohne.</summary>
    FStaleId: string;
    /// <summary>Grund dazu.</summary>
    FStaleReason: string;
    /// <summary>Ein Laden wurde abgebrochen, die Felder sind seitdem nicht gelesen.</summary>
    FMissed: Boolean;
    /// <summary>Letzte Ablehnung.</summary>
    FProblem: TProblem;
    /// <summary>Letzter Kommentar, der noch nicht am Issue steht.</summary>
    FKept: TKept;
    /// <summary>Laufendes Schreiben: Issue (EntryId) → Feld (ID).</summary>
    FWriting: TDictionary<string, string>;
    /// <summary>Feld (ID), das am gezeigten Issue gerade geschrieben wird; '' ohne.</summary>
    function BusyId: string;
    /// <summary>Zustand der Zeilen; ALock wie in Rows.</summary>
    function RowState(const ALock: TAtlasIssueFieldsLock): TAtlasIssueFieldRowState;
  public
    /// <summary>Leerer Stand, kein Issue.</summary>
    constructor Create;
    /// <summary>Gibt das Verzeichnis der laufenden Schreibvorgänge frei.</summary>
    destructor Destroy; override;
    /// <summary>AEntry ist das gezeigte Issue. True, wenn es ein anderes ist als bisher: Felder, Grund und Ablehnung
    /// sind dann vergessen.</summary>
    function Select(const AEntry: TAtlasIssueHistoryEntry): Boolean;
    /// <summary>Wird AEntry gerade gezeigt?</summary>
    function Shows(const AEntry: TAtlasIssueHistoryEntry): Boolean;
    /// <summary>ASheet sind die Felder des gezeigten Issues; AReason sperrt sie, '' = frisch gelesen.</summary>
    procedure Show(const ASheet: TAtlasIssueFieldSheet; const AReason: string);
    /// <summary>Alle Felder mit dem Grund AReason sperren; die Werte bleiben.</summary>
    procedure Lock(const AReason: string);
    /// <summary>Das Laden wurde abgebrochen: Frisch gelesene Felder bleiben änderbar, alle anderen sperrt AReason.
    /// </summary>
    procedure LoadCancelled(const AReason: string);
    /// <summary>Steht nach einem abgebrochenen Laden das Lesen noch aus? Danach ist es vergessen.</summary>
    function TakeMissed: Boolean;
    /// <summary>Am gezeigten Issue wird jetzt das Feld AFieldId geschrieben; die letzte Ablehnung ist vergessen.
    /// </summary>
    procedure WriteStarted(const AFieldId: string);
    /// <summary>Das Schreiben am Issue AEntry ist zu Ende.</summary>
    procedure WriteFinished(const AEntry: TAtlasIssueHistoryEntry);
    /// <summary>AChange ist am gezeigten Issue geschrieben: den Wert übernehmen. Die neuen Übergänge einer
    /// Zustandsmaschine kennt erst das nächste Lesen, bis dahin ist das Feld gesperrt. AMoved: Die Kennung ist eine
    /// andere, damit sind es alle.</summary>
    procedure Apply(const AChange: TAtlasIssueFieldChange; AMoved: Boolean);
    /// <summary>Der Tracker hat die Änderung am Feld AFieldId mit AText abgelehnt.</summary>
    procedure Reject(const AFieldId, AText: string);
    /// <summary>Wie Reject, aber der Tracker kann AChange trotzdem übernommen haben: Steht sie beim nächsten Lesen da,
    /// verschwindet die Meldung.</summary>
    procedure Doubt(const AChange: TAtlasIssueFieldChange; const AText: string);
    /// <summary>Letzte Ablehnung vergessen; True, wenn es eine gab.</summary>
    function ClearProblem: Boolean;
    /// <summary>Zeilen der Leiste ohne die Felder mit den Namen AHidden; ALock sperrt einzelne Felder, nil = keins.
    /// </summary>
    function Rows(const AHidden: TArray<string>; const ALock: TAtlasIssueFieldsLock): TArray<TAtlasIssueFieldRow>;
    /// <summary>Warum sich das Feld AFieldId gerade nicht ändern lässt: Es fehlt, ist gesperrt, oder am Issue wird
    /// schon geschrieben; '' = änderbar.</summary>
    function Blocked(const AFieldId: string; const ALock: TAtlasIssueFieldsLock): string;
    /// <summary>Feld AFieldId, wenn es sich gerade ändern lässt (Blocked).</summary>
    function Editable(const AFieldId: string; const ALock: TAtlasIssueFieldsLock;
      out AField: TAtlasIssueField): Boolean;
    /// <summary>Eingabe AText für das Feld AFieldId prüfen: '' = in Ordnung.</summary>
    function Check(const AFieldId, AText: string): string;
    /// <summary>AText ist der Kommentar zur Änderung am Feld AFieldId, bis sie geschrieben ist; '' = keiner.</summary>
    procedure KeepComment(const AFieldId, AText: string);
    /// <summary>Gemerkter Kommentar zum Feld AFieldId; '' ohne.</summary>
    function KeptComment(const AFieldId: string): string;
    /// <summary>Auswahl aus dem letzten Kommentardialog, wer den gemerkten Kommentar sieht (#2436); nil ohne.</summary>
    property KeptAudience: IAtlasAudienceChoice read FKept.Audience write FKept.Audience;
    /// <summary>Gezeigtes Issue.</summary>
    property Entry: TAtlasIssueHistoryEntry read FEntry;
    /// <summary>Es wird ein Issue gezeigt.</summary>
    property HasEntry: Boolean read FHasEntry;
    /// <summary>Felder des gezeigten Issues.</summary>
    property Sheet: TAtlasIssueFieldSheet read FSheet;
    /// <summary>Die Felder sind bekannt.</summary>
    property HasSheet: Boolean read FHasSheet;
    /// <summary>Warum alle Felder gesperrt sind; '' = keine Sperre.</summary>
    property Reason: string read FReason;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Internals.Texts;

type
  /// <summary>Was die Zeilen sperrt.</summary>
  TLocks = record
    /// <summary>Gezeigtes Issue.</summary>
    Entry: TAtlasIssueHistoryEntry;
    /// <summary>Grund für alle Felder; '' ohne.</summary>
    Reason: string;
    /// <summary>Feld (ID), das bis zum nächsten Lesen gesperrt ist; '' ohne.</summary>
    StaleId: string;
    /// <summary>Grund dazu.</summary>
    StaleReason: string;
    /// <summary>Feld (ID), das gerade geschrieben wird; '' ohne.</summary>
    BusyId: string;
    /// <summary>Sperre von außen; nil ohne.</summary>
    Outer: TAtlasIssueFieldsLock;
  end;

/// <summary>Schlüssel des Issues AEntry; gleich für alles, was TAtlasIssueHistoryEntry.SameAs gleich nennt.</summary>
function EntryId(const AEntry: TAtlasIssueHistoryEntry): string;
begin
  Result := LowerCase(AEntry.Target.Server + '|' + AEntry.Target.Project + '|' + AEntry.Key);
end;

/// <summary>Sperre der Zeilen: der Grund des ganzen Issues, das Feld StaleId, die Sperre von außen, zuletzt ein
/// laufendes Schreiben an einem anderen Feld. Eigene Routine, damit die anonyme Methode nur ALocks hält.</summary>
function LockOf(const ALocks: TLocks): TFunc<TAtlasIssueField, string>;
var
  mLocks: TLocks;
begin
  mLocks := ALocks;
  Result :=
    function(AField: TAtlasIssueField): string
    begin
      Result := mLocks.Reason;
      if (Result = '') and (mLocks.StaleId <> '') and (AField.Id = mLocks.StaleId) then
      begin
        Result := mLocks.StaleReason;
      end;
      if (Result = '') and Assigned(mLocks.Outer) then
      begin
        Result := mLocks.Outer(mLocks.Entry.Target, mLocks.Entry.Key, AField);
      end;
      if (Result = '') and (mLocks.BusyId <> '') and (AField.Id <> mLocks.BusyId) then
      begin
        Result := TAtlasIssueFieldMessages.Text(TAtlasIssueFieldMessageId.Saving);
      end;
    end;
end;

/// <summary>AField mit dem Wert aus AChange. Ein Übergang nennt den neuen Zustand nicht, der alte bleibt stehen.
/// </summary>
function Changed(const AField: TAtlasIssueField; const AChange: TAtlasIssueFieldChange): TAtlasIssueField;
begin
  Result := AField;
  if AField.IsSimple then
  begin
    Result.Raw := AChange.Raw;
    Result.Shown := '';
  end
  else if AField.Kind <> TAtlasIssueFieldType.StateMachine then
  begin
    Result.Values := AChange.Values;
  end;
end;

{ TAtlasIssueFieldState }

constructor TAtlasIssueFieldState.Create;
begin
  inherited Create;
  FWriting := TDictionary<string, string>.Create;
end;

destructor TAtlasIssueFieldState.Destroy;
begin
  FWriting.Free;
  inherited;
end;

function TAtlasIssueFieldState.Shows(const AEntry: TAtlasIssueHistoryEntry): Boolean;
begin
  Result := FHasEntry and FEntry.SameAs(AEntry);
end;

function TAtlasIssueFieldState.Select(const AEntry: TAtlasIssueHistoryEntry): Boolean;
begin
  Result := not Shows(AEntry);
  FEntry := AEntry;
  FHasEntry := True;
  if Result then
  begin
    FSheet := Default(TAtlasIssueFieldSheet);
    FHasSheet := False;
    FReason := '';
    FStaleId := '';
    FMissed := False;
    FKept := Default(TKept);
    ClearProblem;
  end;
end;

procedure TAtlasIssueFieldState.Show(const ASheet: TAtlasIssueFieldSheet; const AReason: string);
var
  mNow: TAtlasIssueField;
begin
  FSheet := ASheet;
  FHasSheet := True;
  FReason := AReason;
  FStaleId := '';
  FMissed := False;
  if (AReason = '') and FProblem.InDoubt and FSheet.Find(FProblem.FieldId, mNow) and
    TAtlasIssueFieldRows.Took(FProblem.Change, mNow) then
  begin
    KeepComment('', '');
    ClearProblem;
  end;
end;

procedure TAtlasIssueFieldState.Lock(const AReason: string);
begin
  FReason := AReason;
  FMissed := False;
end;

procedure TAtlasIssueFieldState.LoadCancelled(const AReason: string);
begin
  FMissed := True;
  FStaleReason := AReason;
  if not FHasSheet or (FReason <> '') then
  begin
    FReason := AReason;
  end;
end;

function TAtlasIssueFieldState.TakeMissed: Boolean;
begin
  Result := FMissed;
  FMissed := False;
end;

procedure TAtlasIssueFieldState.WriteStarted(const AFieldId: string);
begin
  ClearProblem;
  FWriting.AddOrSetValue(EntryId(FEntry), AFieldId);
end;

procedure TAtlasIssueFieldState.WriteFinished(const AEntry: TAtlasIssueHistoryEntry);
begin
  FWriting.Remove(EntryId(AEntry));
end;

procedure TAtlasIssueFieldState.Apply(const AChange: TAtlasIssueFieldChange; AMoved: Boolean);
var
  mIndex: Integer;
begin
  // Eigene Kopie: Das Array gehört auch dem, der das Blatt gelesen hat.
  FSheet.Fields := Copy(FSheet.Fields);
  for mIndex := 0 to High(FSheet.Fields) do
  begin
    if FSheet.Fields[mIndex].Id = AChange.Field.Id then
    begin
      FSheet.Fields[mIndex] := Changed(FSheet.Fields[mIndex], AChange);
    end;
  end;
  if AChange.Field.Id = FKept.FieldId then
  begin
    KeepComment('', '');
  end;
  if AMoved then
  begin
    FReason := TAtlasIssueFieldMessages.Text(TAtlasIssueFieldMessageId.Loading);
  end
  else if AChange.Field.Kind = TAtlasIssueFieldType.StateMachine then
  begin
    FStaleId := AChange.Field.Id;
    FStaleReason := TAtlasIssueFieldMessages.Text(TAtlasIssueFieldMessageId.Loading);
  end;
end;

procedure TAtlasIssueFieldState.Reject(const AFieldId, AText: string);
begin
  ClearProblem;
  FProblem.FieldId := AFieldId;
  FProblem.Text := AText;
end;

procedure TAtlasIssueFieldState.Doubt(const AChange: TAtlasIssueFieldChange; const AText: string);
begin
  Reject(AChange.Field.Id, AText);
  FProblem.InDoubt := True;
  FProblem.Change := AChange;
end;

function TAtlasIssueFieldState.ClearProblem: Boolean;
begin
  Result := FProblem.FieldId <> '';
  FProblem := Default(TProblem);
end;

procedure TAtlasIssueFieldState.KeepComment(const AFieldId, AText: string);
begin
  FKept.FieldId := AFieldId;
  FKept.Text := AText;
end;

function TAtlasIssueFieldState.KeptComment(const AFieldId: string): string;
begin
  Result := '';
  if AFieldId = FKept.FieldId then
  begin
    Result := FKept.Text;
  end;
end;

function TAtlasIssueFieldState.BusyId: string;
begin
  if not FHasEntry or not FWriting.TryGetValue(EntryId(FEntry), Result) then
  begin
    Result := '';
  end;
end;

function TAtlasIssueFieldState.RowState(const ALock: TAtlasIssueFieldsLock): TAtlasIssueFieldRowState;
var
  mLocks: TLocks;
begin
  mLocks := Default(TLocks);
  mLocks.Entry := FEntry;
  mLocks.Reason := FReason;
  mLocks.StaleId := FStaleId;
  mLocks.StaleReason := FStaleReason;
  mLocks.BusyId := BusyId;
  mLocks.Outer := ALock;
  Result := Default(TAtlasIssueFieldRowState);
  Result.LockReason := LockOf(mLocks);
  Result.BusyId := mLocks.BusyId;
  Result.ProblemId := FProblem.FieldId;
  Result.Problem := FProblem.Text;
end;

function TAtlasIssueFieldState.Rows(const AHidden: TArray<string>;
  const ALock: TAtlasIssueFieldsLock): TArray<TAtlasIssueFieldRow>;
var
  mState: TAtlasIssueFieldRowState;
begin
  mState := RowState(ALock);
  mState.Hidden := AHidden;
  Result := TAtlasIssueFieldRows.Rows(FSheet, mState);
end;

function TAtlasIssueFieldState.Blocked(const AFieldId: string; const ALock: TAtlasIssueFieldsLock): string;
var
  mField: TAtlasIssueField;
  mOnly: TAtlasIssueFieldSheet;
  mRow: TAtlasIssueFieldRow;
begin
  Result := TAtlasIssueFieldMessages.Text(TAtlasIssueFieldMessageId.FieldGone);
  if FSheet.Find(AFieldId, mField) then
  begin
    mOnly := Default(TAtlasIssueFieldSheet);
    SetLength(mOnly.Fields, 1);
    mOnly.Fields[0] := mField;
    mRow := TAtlasIssueFieldRows.Rows(mOnly, RowState(ALock))[0];
    Result := '';
    if mRow.Locked then
    begin
      Result := mRow.Hint;
    end
    else if mRow.Busy then
    begin
      Result := TAtlasIssueFieldMessages.Text(TAtlasIssueFieldMessageId.Saving);
    end;
  end;
end;

function TAtlasIssueFieldState.Editable(const AFieldId: string; const ALock: TAtlasIssueFieldsLock;
  out AField: TAtlasIssueField): Boolean;
begin
  Result := FSheet.Find(AFieldId, AField) and (Blocked(AFieldId, ALock) = '');
end;

function TAtlasIssueFieldState.Check(const AFieldId, AText: string): string;
var
  mField: TAtlasIssueField;
begin
  Result := '';
  if FSheet.Find(AFieldId, mField) then
  begin
    Result := TAtlasIssueFieldRows.Check(mField, AText);
  end;
end;

end.
