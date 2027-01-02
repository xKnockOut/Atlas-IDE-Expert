/// <summary>Zeilen und Auswahl der Feldleiste und die Änderung aus einer Antwort, ohne VCL.</summary>
/// <remarks>
/// Logik der Feldleiste (#2434) zwischen Anbieter (Contract.Fields) und Ansicht (Contract.FieldsView): Die Ansicht
/// bekommt fertige Texte und meldet Kennungen zurück, diese Unit macht daraus wieder Werte.
/// - Kennung eines Eintrags ist die ID des Werts, ohne ID der Anmeldename, sonst Gruppe und Name; bei einer
///   Zustandsmaschine die ID des Übergangs. '' steht für „leer“.
/// - Prompt und ChangeOf müssen dieselbe Eingabe bekommen. Wer bei einer Suche (Remote) mehrere Personen ankreuzen
///   lässt, sammelt die gesehenen in Values: Eine Kennung, die dort fehlt, macht die Antwort ungültig.
/// - Gewählte Werte, die die Liste nicht mehr kennt (archiviert), hängt Prompt an; so gehen sie beim Ändern eines
///   Mehrfachwerts nicht verloren.
/// - Der Tracker ersetzt mehrere Werte als ganze Liste. Rebase überträgt eine Änderung auf den Stand unmittelbar vor
///   dem Schreiben, damit inzwischen gesetzte Werte anderer bleiben.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.FieldRows;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.Fields,
  Atlas.IDE.Tracker.Issues.Contract.FieldsView;

type
  /// <summary>Was außer den Feldern selbst in die Zeilen eingeht.</summary>
  TAtlasIssueFieldRowState = record
    /// <summary>Ausgeblendete Felder nach dem Namen, den die Leiste zeigt, ohne Groß- und Kleinschreibung.</summary>
    Hidden: TArray<string>;
    /// <summary>Grund, warum sich ein Feld gerade nicht ändern lässt; '' = änderbar. nil = keins gesperrt.</summary>
    LockReason: TFunc<TAtlasIssueField, string>;
    /// <summary>Feld (ID), das gerade geschrieben wird; '' ohne.</summary>
    BusyId: string;
    /// <summary>Feld (ID), dessen letzte Änderung abgelehnt wurde; '' ohne.</summary>
    ProblemId: string;
    /// <summary>Meldung dazu.</summary>
    Problem: string;
  end;

  /// <summary>Feld und Werteliste, aus denen Auswahl und Änderung entstehen.</summary>
  TAtlasIssueFieldPromptInput = record
    /// <summary>Feld, wie es gelesen wurde.</summary>
    Field: TAtlasIssueField;
    /// <summary>Erlaubte Werte, soweit bekannt.</summary>
    Values: TArray<TAtlasIssueFieldValue>;
    /// <summary>Anmeldename für „Ich“ oben in einer Liste von Personen; '' unbekannt.</summary>
    Me: string;
    /// <summary>Die Werte werden noch geladen.</summary>
    Loading: Boolean;
    /// <summary>Personen kommen aus einer Suche beim Tracker, Values ist also nie vollständig.</summary>
    Remote: Boolean;
    /// <summary>Fehler beim Laden der Werte; '' ohne.</summary>
    Problem: string;
  end;

  /// <summary>Feldleiste ohne Fenster.</summary>
  TAtlasIssueFieldRows = class
  public const
    /// <summary>Höchstlänge des Werts in der Zeile.</summary>
    cMaxRowText = 200;
    /// <summary>Höchstlänge des Tooltips.</summary>
    cMaxHint = 1000;
  public
    /// <summary>Zeilen zu ASheet in der Reihenfolge des Projekts.</summary>
    class function Rows(const ASheet: TAtlasIssueFieldSheet;
      const AState: TAtlasIssueFieldRowState): TArray<TAtlasIssueFieldRow>; static;
    /// <summary>Auswahl bzw. Eingabe zu AInput.Field.</summary>
    class function Prompt(const AInput: TAtlasIssueFieldPromptInput): TAtlasIssueFieldPrompt; static;
    /// <summary>Eingabe AText für ein einfaches Feld prüfen: '' = in Ordnung, sonst der Grund.</summary>
    class function Check(const AField: TAtlasIssueField; const AText: string): string; static;
    /// <summary>Änderung zur Antwort AAnswer; False, wenn es nichts zu schreiben gibt: derselbe Wert, nicht erlaubt,
    /// unlesbar oder eine Antwort auf ein anderes Feld. Den Kommentar trägt der Aufrufer nach.</summary>
    class function ChangeOf(const AInput: TAtlasIssueFieldPromptInput; const AAnswer: TAtlasIssueFieldAnswer;
      out AChange: TAtlasIssueFieldChange): Boolean; static;
    /// <summary>AChange auf den Stand ANow des Felds übertragen. Mehrere Werte ersetzt der Tracker als ganze Liste:
    /// Übernommen werden nur die Unterschiede zu ABefore, damit bleibt, was andere inzwischen gesetzt oder entfernt
    /// haben. Ein Einzelwert, ein einfacher Wert und ein Übergang gelten unverändert.</summary>
    class function Rebase(const AChange: TAtlasIssueFieldChange;
      const ABefore, ANow: TAtlasIssueField): TAtlasIssueFieldChange; static;
    /// <summary>Hat der Tracker AChange übernommen? ANow ist das Feld, wie es danach gelesen wurde. Ein Übergang nennt
    /// den neuen Zustand nicht: Dort zählt jeder andere als der, von dem er ausging.</summary>
    class function Took(const AChange: TAtlasIssueFieldChange; const ANow: TAtlasIssueField): Boolean; static;
  end;

implementation

uses
  System.Math,
  System.Generics.Collections,
  Atlas.Text.Lines,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.FieldText,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.IDE.Tracker.Issues.Contract.Transitions;

type
  /// <summary>Ein wählbarer Wert.</summary>
  TCandidate = record
    /// <summary>Kennung in der Auswahl.</summary>
    Key: string;
    /// <summary>Der Wert zum Schreiben.</summary>
    Value: TAtlasIssueFieldValue;
    /// <summary>Gehört zum aktuellen Wert des Felds.</summary>
    Checked: Boolean;
    /// <summary>Die eigene Person.</summary>
    Me: Boolean;
  end;

  /// <summary>Wählbare Werte eines Felds in der Reihenfolge der Auswahl, jede Kennung einmal.</summary>
  TCandidates = class
  private
    /// <summary>Aktuelle Werte des Felds.</summary>
    FCurrent: TArray<TAtlasIssueFieldValue>;
    /// <summary>Einträge in der Reihenfolge der Auswahl.</summary>
    FItems: TList<TCandidate>;
    /// <summary>Kennung → Index in FItems.</summary>
    FKeys: TDictionary<string, Integer>;
    /// <summary>Eintrag zu AValue mit Kennung und Häkchen, ohne ihn anzuhängen.</summary>
    function CandidateOf(const AValue: TAtlasIssueFieldValue; AMe: Boolean): TCandidate;
    /// <summary>AValue anhängen; ohne Kennung oder schon vorhanden: nichts.</summary>
    procedure Add(const AValue: TAtlasIssueFieldValue; AMe: Boolean);
    /// <summary>Die eigene Person anhängen: aus der Liste oder dem aktuellen Wert, bei einer Suche auch ohne
    /// Eintrag.</summary>
    procedure AddMe(const AInput: TAtlasIssueFieldPromptInput);
  public
    /// <summary>„Ich“, dann die Werte der Liste, dann die gewählten, die dort fehlen.</summary>
    constructor Create(const AInput: TAtlasIssueFieldPromptInput);
    /// <summary>Gibt Einträge und Verzeichnis frei.</summary>
    destructor Destroy; override;
    /// <summary>Wert zur Kennung AKey; False ohne.</summary>
    function Find(const AKey: string; out AValue: TAtlasIssueFieldValue): Boolean;
    /// <summary>Kennung, unter der AValue in der Auswahl steht.</summary>
    function KeyTo(const AValue: TAtlasIssueFieldValue): string;
    /// <summary>Die Einträge.</summary>
    property Items: TList<TCandidate> read FItems;
  end;

/// <summary>Kennung eines Werts: ID, sonst Anmeldename, sonst Gruppe und Name; '' ohne jede Angabe.</summary>
function KeyOf(const AValue: TAtlasIssueFieldValue): string;
begin
  Result := AValue.Id;
  if Result = '' then
  begin
    Result := AValue.Login;
  end;
  if Result = '' then
  begin
    Result := AValue.Name;
    if AValue.Group <> '' then
    begin
      Result := AValue.Group + '/' + Result;
    end;
  end;
end;

/// <summary>Die Werte aus AValues, die in AOthers fehlen, in ihrer Reihenfolge.</summary>
function Without(const AValues, AOthers: TArray<TAtlasIssueFieldValue>): TArray<TAtlasIssueFieldValue>;
var
  mValue: TAtlasIssueFieldValue;
  mCount: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AValues));
  mCount := 0;
  for mValue in AValues do
  begin
    if not mValue.IsAmong(AOthers) then
    begin
      Result[mCount] := mValue;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

/// <summary>Dieselben Werte, gleich in welcher Reihenfolge.</summary>
function SameValues(const AValues, AOthers: TArray<TAtlasIssueFieldValue>): Boolean;
var
  mValue: TAtlasIssueFieldValue;
begin
  Result := Length(AValues) = Length(AOthers);
  for mValue in AValues do
  begin
    Result := Result and mValue.IsAmong(AOthers);
  end;
end;

{ TCandidates }

constructor TCandidates.Create(const AInput: TAtlasIssueFieldPromptInput);
var
  mValue: TAtlasIssueFieldValue;
begin
  inherited Create;
  FCurrent := AInput.Field.Values;
  FItems := TList<TCandidate>.Create;
  FKeys := TDictionary<string, Integer>.Create;
  if (AInput.Me <> '') and (AInput.Field.Kind = TAtlasIssueFieldType.User) then
  begin
    AddMe(AInput);
  end;
  for mValue in AInput.Values do
  begin
    Add(mValue, False);
  end;
  for mValue in FCurrent do
  begin
    Add(mValue, False);
  end;
end;

destructor TCandidates.Destroy;
begin
  FKeys.Free;
  FItems.Free;
  inherited;
end;

function TCandidates.CandidateOf(const AValue: TAtlasIssueFieldValue; AMe: Boolean): TCandidate;
var
  mCurrent: TAtlasIssueFieldValue;
begin
  Result := Default(TCandidate);
  Result.Value := AValue;
  Result.Me := AMe;
  for mCurrent in FCurrent do
  begin
    // Die Personensuche liefert keine IDs: Der gewählte Wert behält seine, sonst wechselte die Kennung beim Suchen.
    if not Result.Checked and mCurrent.SameAs(AValue) then
    begin
      Result.Checked := True;
      if mCurrent.Id <> '' then
      begin
        Result.Value.Id := mCurrent.Id;
      end;
    end;
  end;
  Result.Key := KeyOf(Result.Value);
end;

procedure TCandidates.Add(const AValue: TAtlasIssueFieldValue; AMe: Boolean);
var
  mItem: TCandidate;
begin
  mItem := CandidateOf(AValue, AMe);
  if (mItem.Key <> '') and not FKeys.ContainsKey(mItem.Key) then
  begin
    FKeys.Add(mItem.Key, FItems.Count);
    FItems.Add(mItem);
  end;
end;

procedure TCandidates.AddMe(const AInput: TAtlasIssueFieldPromptInput);
var
  mValue, mMe: TAtlasIssueFieldValue;
  mFound: Boolean;
begin
  mFound := False;
  mMe := TAtlasIssueFieldValue.Person('', AInput.Me, '');
  for mValue in AInput.Values + FCurrent do
  begin
    if not mFound and SameText(mValue.Login, AInput.Me) then
    begin
      mMe := mValue;
      mFound := True;
    end;
  end;
  if mFound or AInput.Remote then
  begin
    Add(mMe, True);
  end;
end;

function TCandidates.Find(const AKey: string; out AValue: TAtlasIssueFieldValue): Boolean;
var
  mIndex: Integer;
begin
  AValue := Default(TAtlasIssueFieldValue);
  Result := FKeys.TryGetValue(AKey, mIndex);
  if Result then
  begin
    AValue := FItems[mIndex].Value;
  end;
end;

function TCandidates.KeyTo(const AValue: TAtlasIssueFieldValue): string;
begin
  Result := CandidateOf(AValue, False).Key;
end;

/// <summary>Person zu AValue mit Name und Bild; ohne Anmeldenamen leer.</summary>
function PersonOf(const AValue: TAtlasIssueFieldValue): TAtlasTrackerUser;
begin
  Result := Default(TAtlasTrackerUser);
  if AValue.Login <> '' then
  begin
    Result := TAtlasTrackerUser.Create(AValue.Login, AValue.Name);
    Result.Avatar := AValue.Avatar;
  end;
end;

/// <summary>Eintrag der Auswahl zu ACandidate.</summary>
function ItemOf(const ACandidate: TCandidate): TAtlasIssueFieldItem;
begin
  Result := Default(TAtlasIssueFieldItem);
  Result.Id := ACandidate.Key;
  Result.Caption := ACandidate.Value.Name;
  if Result.Caption = '' then
  begin
    Result.Caption := ACandidate.Key;
  end;
  Result.Detail := ACandidate.Value.Login;
  if Result.Detail = '' then
  begin
    Result.Detail := ACandidate.Value.Group;
  end;
  if SameText(Result.Detail, Result.Caption) then
  begin
    Result.Detail := '';
  end;
  if ACandidate.Me then
  begin
    Result.Caption := TAtlasIssueFieldMessages.Fmt(TAtlasIssueFieldMessageId.Me, [Result.Caption]);
  end;
  Result.Color := ACandidate.Value.Color;
  Result.Person := PersonOf(ACandidate.Value);
  Result.Checked := ACandidate.Checked;
end;

/// <summary>Eintrag „leer“ zu AField.</summary>
function EmptyItem(const AField: TAtlasIssueField): TAtlasIssueFieldItem;
begin
  Result := Default(TAtlasIssueFieldItem);
  Result.Caption := TAtlasIssueFieldText.EmptyText(AField);
  Result.Checked := AField.IsEmpty;
end;

/// <summary>Einträge der Liste: „Ich“, „leer“ (nur wenn erlaubt), dann die Werte.</summary>
function ListItems(const AField: TAtlasIssueField; ACandidates: TCandidates): TArray<TAtlasIssueFieldItem>;
var
  mCandidate: TCandidate;
  mItems: TList<TAtlasIssueFieldItem>;
  mPlace: Integer;
begin
  mPlace := 0;
  mItems := TList<TAtlasIssueFieldItem>.Create;
  try
    for mCandidate in ACandidates.Items do
    begin
      mItems.Add(ItemOf(mCandidate));
      if mCandidate.Me then
      begin
        mPlace := mItems.Count;
      end;
    end;
    if AField.CanBeEmpty then
    begin
      mItems.Insert(mPlace, EmptyItem(AField));
    end;
    Result := mItems.ToArray;
  finally
    mItems.Free;
  end;
end;

/// <summary>Auswahl aus einer Werteliste in APrompt eintragen.</summary>
procedure FillList(const AInput: TAtlasIssueFieldPromptInput; var APrompt: TAtlasIssueFieldPrompt);
var
  mCandidates: TCandidates;
  mPeople: Boolean;
begin
  mPeople := AInput.Field.Kind = TAtlasIssueFieldType.User;
  APrompt.Remote := AInput.Remote and mPeople;
  mCandidates := TCandidates.Create(AInput);
  try
    APrompt.Items := ListItems(AInput.Field, mCandidates);
    if APrompt.Remote and not AInput.Loading and (Length(AInput.Values) > 0) then
    begin
      APrompt.Hit := mCandidates.KeyTo(AInput.Values[0]);
    end;
  finally
    mCandidates.Free;
  end;
  APrompt.Editor := TAtlasIssueFieldEditor.Single;
  if AInput.Field.Multi then
  begin
    APrompt.Editor := TAtlasIssueFieldEditor.Multi;
  end;
  APrompt.SearchHint := TAtlasIssueFieldMessages.Text(TAtlasIssueFieldMessageId.SearchValue);
  if mPeople then
  begin
    APrompt.SearchHint := TAtlasIssueFieldMessages.Text(TAtlasIssueFieldMessageId.SearchPerson);
  end;
  if (APrompt.Note = '') and (Length(AInput.Values) = 0) and not (APrompt.Remote or AInput.Loading) then
  begin
    APrompt.Note := TAtlasIssueFieldMessages.Text(TAtlasIssueFieldMessageId.NoValues);
  end;
end;

/// <summary>Übergänge einer Zustandsmaschine in APrompt eintragen; einen Übergang ohne ID gibt es nicht.</summary>
procedure FillEvents(const AInput: TAtlasIssueFieldPromptInput; var APrompt: TAtlasIssueFieldPrompt);
var
  mEvent: TAtlasTrackerTransition;
  mItem: TAtlasIssueFieldItem;
begin
  APrompt.Editor := TAtlasIssueFieldEditor.Single;
  for mEvent in AInput.Field.Events do
  begin
    if mEvent.Id <> '' then
    begin
      mItem := Default(TAtlasIssueFieldItem);
      mItem.Id := mEvent.Id;
      mItem.Caption := mEvent.Caption;
      APrompt.Items := APrompt.Items + [mItem];
    end;
  end;
  if Length(APrompt.Items) > 0 then
  begin
    APrompt.Heading := TAtlasIssueFieldMessages.Text(TAtlasIssueFieldMessageId.Transitions);
    APrompt.CommentCaption := TAtlasIssueFieldMessages.Text(TAtlasIssueFieldMessageId.WithComment);
  end
  else if (APrompt.Note = '') and not AInput.Loading then
  begin
    APrompt.Note := TAtlasIssueFieldMessages.Text(TAtlasIssueFieldMessageId.NoTransitions);
  end;
end;

/// <summary>Eingabe für ein einfaches Feld in APrompt eintragen.</summary>
procedure FillInput(const AField: TAtlasIssueField; var APrompt: TAtlasIssueFieldPrompt);
begin
  APrompt.Editor := TAtlasIssueFieldEditor.Line;
  if AField.Kind = TAtlasIssueFieldType.LongText then
  begin
    APrompt.Editor := TAtlasIssueFieldEditor.Memo;
  end;
  APrompt.Text := TAtlasIssueFieldText.EditText(AField);
  APrompt.InputHint := TAtlasIssueFieldText.InputHint(AField);
end;

/// <summary>Grund der Sperre von AField; '' = änderbar.</summary>
function LockText(const AField: TAtlasIssueField; const AState: TAtlasIssueFieldRowState): string;
begin
  Result := '';
  if AField.Problem <> '' then
  begin
    Result := TAtlasIssueFieldMessages.Text(TAtlasIssueFieldMessageId.NotRead) + ': ' + AField.Problem;
  end
  else if AField.Kind = TAtlasIssueFieldType.Unknown then
  begin
    Result := TAtlasIssueFieldMessages.Text(TAtlasIssueFieldMessageId.KindLocked);
  end
  else if Assigned(AState.LockReason) then
  begin
    Result := AState.LockReason(AField);
  end;
end;

/// <summary>Tooltip mit dem Wert AText samt Umbrüchen, höchstens cMaxHint Zeichen.</summary>
function ValueHint(const AText: string): string;
begin
  Result := AText;
  if Length(Result) > TAtlasIssueFieldRows.cMaxHint then
  begin
    Result := Copy(Result, 1, TAtlasIssueFieldRows.cMaxHint - 1) + '…';
  end;
end;

/// <summary>Zeile zu AField.</summary>
function RowOf(const AField: TAtlasIssueField; const AState: TAtlasIssueFieldRowState): TAtlasIssueFieldRow;
var
  mShown: string;
begin
  Result := Default(TAtlasIssueFieldRow);
  Result.Id := AField.Id;
  Result.Caption := TAtlasIssueFieldText.Caption(AField);
  mShown := TAtlasIssueFieldText.Shown(AField);
  Result.IsEmpty := mShown = '';
  Result.Text := TTextLines.ShortLine(mShown, TAtlasIssueFieldRows.cMaxRowText);
  if Result.IsEmpty then
  begin
    Result.Text := TAtlasIssueFieldText.EmptyText(AField);
  end;
  if AField.Problem <> '' then
  begin
    // „Keine“ wäre geraten.
    Result.Text := TAtlasIssueFieldMessages.Text(TAtlasIssueFieldMessageId.NotRead);
  end;
  if Length(AField.Values) = 1 then
  begin
    Result.Color := AField.Values[0].Color;
    Result.Person := PersonOf(AField.Values[0]);
  end;
  Result.Hint := LockText(AField, AState);
  Result.Locked := Result.Hint <> '';
  if not Result.Locked then
  begin
    Result.Hint := ValueHint(mShown);
  end;
  Result.Busy := (AField.Id <> '') and (AField.Id = AState.BusyId);
  if (AField.Id <> '') and (AField.Id = AState.ProblemId) then
  begin
    Result.Problem := AState.Problem;
  end;
end;

/// <summary>Steht der Name ACaption in AHidden?</summary>
function IsHidden(const ACaption: string; const AHidden: TArray<string>): Boolean;
var
  mName: string;
begin
  Result := False;
  for mName in AHidden do
  begin
    // AnsiSameText: SameText unterscheidet „Ä“ und „ä“.
    Result := Result or AnsiSameText(Trim(mName), Trim(ACaption));
  end;
end;

/// <summary>Übergang zur einzigen Kennung in AAnswer.</summary>
function EventChange(const AAnswer: TAtlasIssueFieldAnswer; var AChange: TAtlasIssueFieldChange): Boolean;
var
  mEvent: TAtlasTrackerTransition;
begin
  if (Length(AAnswer.Ids) = 1) and (AAnswer.Ids[0] <> '') then
  begin
    for mEvent in AChange.Field.Events do
    begin
      if mEvent.Id = AAnswer.Ids[0] then
      begin
        AChange.Event := mEvent;
      end;
    end;
  end;
  Result := AChange.Event.Id <> '';
end;

/// <summary>Neuer Wert eines einfachen Felds. Steht die Vorgabe unverändert da, gilt der alte Wert, auch wenn er
/// neutral anders geschrieben ist (Datum um Mitternacht, Sekunden, Tage in Minuten).</summary>
function InputChange(const AAnswer: TAtlasIssueFieldAnswer; var AChange: TAtlasIssueFieldChange): Boolean;
var
  mProblem: string;
begin
  Result := (AAnswer.Text <> TAtlasIssueFieldText.EditText(AChange.Field)) and
    TAtlasIssueFieldText.Parse(AChange.Field, AAnswer.Text, AChange.Raw, mProblem) and
    (AChange.Raw <> AChange.Field.Raw);
end;

/// <summary>Werte zu den Kennungen AIds; False, wenn eine unbekannt ist. „Leer“ ('') gibt keinen Wert.</summary>
function ValuesTo(const AInput: TAtlasIssueFieldPromptInput; const AIds: TArray<string>;
  out AValues: TArray<TAtlasIssueFieldValue>): Boolean;
var
  mCandidates: TCandidates;
  mId: string;
  mValue: TAtlasIssueFieldValue;
begin
  Result := True;
  AValues := nil;
  mCandidates := TCandidates.Create(AInput);
  try
    for mId in AIds do
    begin
      if mId <> '' then
      begin
        Result := Result and mCandidates.Find(mId, mValue);
        AValues := AValues + [mValue];
      end;
    end;
  finally
    mCandidates.Free;
  end;
end;

/// <summary>Neue Werte eines Felds mit Werteliste. Nichts gewählt heißt nur beim Mehrfachwert „alle entfernen“.
/// </summary>
function ListChange(const AInput: TAtlasIssueFieldPromptInput; const AAnswer: TAtlasIssueFieldAnswer;
  var AChange: TAtlasIssueFieldChange): Boolean;
begin
  Result := (Length(AAnswer.Ids) = 1) or AInput.Field.Multi;
  if Result then
  begin
    Result := ValuesTo(AInput, AAnswer.Ids, AChange.Values) and
      ((Length(AChange.Values) > 0) or AInput.Field.CanBeEmpty) and
      not SameValues(AChange.Values, AInput.Field.Values);
  end;
end;

{ TAtlasIssueFieldRows }

class function TAtlasIssueFieldRows.Rows(const ASheet: TAtlasIssueFieldSheet;
  const AState: TAtlasIssueFieldRowState): TArray<TAtlasIssueFieldRow>;
var
  mField: TAtlasIssueField;
begin
  Result := nil;
  for mField in ASheet.Fields do
  begin
    if not IsHidden(TAtlasIssueFieldText.Caption(mField), AState.Hidden) then
    begin
      Result := Result + [RowOf(mField, AState)];
    end;
  end;
end;

class function TAtlasIssueFieldRows.Prompt(const AInput: TAtlasIssueFieldPromptInput): TAtlasIssueFieldPrompt;
begin
  Result := Default(TAtlasIssueFieldPrompt);
  Result.FieldId := AInput.Field.Id;
  Result.Caption := TAtlasIssueFieldText.Caption(AInput.Field);
  Result.Loading := AInput.Loading;
  Result.Note := AInput.Problem;
  if AInput.Field.IsSimple then
  begin
    FillInput(AInput.Field, Result);
  end
  else if AInput.Field.Kind = TAtlasIssueFieldType.StateMachine then
  begin
    FillEvents(AInput, Result);
  end
  else
  begin
    FillList(AInput, Result);
  end;
end;

class function TAtlasIssueFieldRows.Check(const AField: TAtlasIssueField; const AText: string): string;
var
  mRaw: string;
begin
  TAtlasIssueFieldText.Parse(AField, AText, mRaw, Result);
end;

class function TAtlasIssueFieldRows.ChangeOf(const AInput: TAtlasIssueFieldPromptInput;
  const AAnswer: TAtlasIssueFieldAnswer; out AChange: TAtlasIssueFieldChange): Boolean;
begin
  AChange := Default(TAtlasIssueFieldChange);
  AChange.Field := AInput.Field;
  Result := False;
  if (AAnswer.FieldId = AInput.Field.Id) and (AInput.Field.Kind <> TAtlasIssueFieldType.Unknown) then
  begin
    if AInput.Field.IsSimple then
    begin
      Result := InputChange(AAnswer, AChange);
    end
    else if AInput.Field.Kind = TAtlasIssueFieldType.StateMachine then
    begin
      Result := EventChange(AAnswer, AChange);
    end
    else
    begin
      Result := ListChange(AInput, AAnswer, AChange);
    end;
  end;
end;

class function TAtlasIssueFieldRows.Rebase(const AChange: TAtlasIssueFieldChange;
  const ABefore, ANow: TAtlasIssueField): TAtlasIssueFieldChange;
var
  mRemoved, mAdded, mValues: TArray<TAtlasIssueFieldValue>;
begin
  // Erst rechnen, dann zuweisen: Das Ergebnis kann im Speicher von AChange stehen.
  mValues := AChange.Values;
  if ANow.Multi then
  begin
    mRemoved := Without(ABefore.Values, AChange.Values);
    mAdded := Without(AChange.Values, ABefore.Values);
    mValues := Without(ANow.Values, mRemoved) + Without(mAdded, ANow.Values);
  end;
  Result := AChange;
  Result.Field := ANow;
  Result.Values := mValues;
end;

/// <summary>Sind ALeft und ARight dieselbe neutral geschriebene Zahl, auch mit verschieden vielen Nullen?</summary>
function SameNumber(const ALeft, ARight: string): Boolean;
var
  mLeft, mRight: Double;
begin
  Result := TryStrToFloat(ALeft, mLeft, TFormatSettings.Invariant) and
    TryStrToFloat(ARight, mRight, TFormatSettings.Invariant) and SameValue(mLeft, mRight);
end;

/// <summary>Gilt in ANow die Eingabe von AChange? Wochen und Tage rechnet nur der Tracker in Minuten um: Dann heißt
/// ein anderer Stand als vor dem Schreiben übernommen.</summary>
function TookSimple(const AChange: TAtlasIssueFieldChange; const ANow: TAtlasIssueField): Boolean;
var
  mMinutes: Integer;
begin
  Result := ANow.Raw = AChange.Raw;
  if not Result and (ANow.Kind = TAtlasIssueFieldType.Decimal) then
  begin
    Result := SameNumber(ANow.Raw, AChange.Raw);
  end
  else if not Result and (ANow.Kind = TAtlasIssueFieldType.Period) and (AChange.Raw <> '') then
  begin
    Result := not TryStrToInt(AChange.Raw, mMinutes) and (ANow.Raw <> AChange.Field.Raw);
  end;
end;

class function TAtlasIssueFieldRows.Took(const AChange: TAtlasIssueFieldChange; const ANow: TAtlasIssueField): Boolean;
begin
  if ANow.IsSimple then
  begin
    Result := TookSimple(AChange, ANow);
  end
  else if ANow.Kind = TAtlasIssueFieldType.StateMachine then
  begin
    Result := not SameValues(ANow.Values, AChange.Field.Values);
  end
  else
  begin
    Result := SameValues(ANow.Values, AChange.Values);
  end;
end;

end.
