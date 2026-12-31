/// <summary>Auswahl der Feldleiste: Wertelisten laden und merken, Personen beim Tracker suchen.</summary>
/// <remarks>
/// Offene Auswahl eines Felds (#2434), zwischen Steuerung (IssueFields) und Tracker.
/// - Wertelisten kommen einmal je Projekt und Feld aus dem Hintergrund und bleiben eine Weile im Speicher
///   (FieldChoices). Eine späte Liste füllt nur die Auswahl, die noch auf sie wartet; gemerkt wird sie immer, außer
///   es fehlen Werte darin.
/// - Ist der eigene Anmeldename für „Ich“ noch unbekannt, fragt der Hintergrund mit der ersten Liste von Personen
///   danach; der Besitzer merkt ihn (KeepMe).
/// - Ein Personenfeld ohne Liste sucht beim Tracker. Es zählt die neueste Suche, ältere Antworten verfallen. Wer schon
///   einmal gefunden wurde, bleibt wählbar: Die Ansicht behält Häkchen aus früheren Suchen.
/// - Die Ansicht meldet eine Antwort über eine Nachricht. Bis dahin kann schon ein anderes Feld offen sein, deshalb
///   merkt sich die Auswahl jedes geöffnete Feld bis Take oder Close.
/// Nur im Hauptthread; in den Hintergrund gehen nur fertige Interfaces und Werte.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.FieldPrompts;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.Fields,
  Atlas.IDE.Tracker.Issues.Contract.FieldsView,
  Atlas.IDE.Tracker.Issues.Internals.CommitPulls,
  Atlas.IDE.Tracker.Issues.Internals.FieldChoices,
  Atlas.IDE.Tracker.Issues.Internals.FieldRows;

type
  /// <summary>Womit der Hintergrund Felder liest und schreibt.</summary>
  TAtlasIssueFieldsSource = record
    /// <summary>Anbieter; nil, wenn er keine Felder kann.</summary>
    Fields: IAtlasTrackerIssueFields;
    /// <summary>Personensuche des Anbieters; nil ohne.</summary>
    People: IAtlasTrackerPeople;
    /// <summary>Zugang mit Token; nil ohne Token.</summary>
    Transport: IAtlasCiTransport;
    /// <summary>Adresse, die den eigenen Anmeldenamen nennt; '' ohne.</summary>
    LoginUrl: string;
  end;

  /// <summary>Anbieter und Zugang zu ATarget; läuft im Hauptthread, liest das Token ohne Dialog.</summary>
  TAtlasIssueFieldsConnect = reference to function(const ATarget: TAtlasTrackerTarget): TAtlasIssueFieldsSource;
  /// <summary>Eigener Anmeldename bei ATarget; '' unbekannt.</summary>
  TAtlasIssueFieldsMe = reference to function(const ATarget: TAtlasTrackerTarget): string;
  /// <summary>Merkt den eigenen Anmeldenamen ALogin.</summary>
  TAtlasIssueFieldsLogin = reference to procedure(const ALogin: string);
  /// <summary>Womit der eigene Anmeldename bei ATarget gemerkt wird. Vor der Abfrage rufen: Hat sich der Zugang bis zur
  /// Antwort geändert, bleibt sie ungemerkt.</summary>
  TAtlasIssueFieldsKeepMe = reference to function(const ATarget: TAtlasTrackerTarget): TAtlasIssueFieldsLogin;

  /// <summary>Was die Auswahl von außen braucht.</summary>
  TAtlasIssueFieldPromptHooks = record
    /// <summary>Anbieter und Zugang; je Abfrage neu.</summary>
    Connect: TAtlasIssueFieldsConnect;
    /// <summary>Hintergrund, danach Hauptthread.</summary>
    Run: TAtlasCommitPullRun;
    /// <summary>Jetzt in UTC.</summary>
    Now: TFunc<TDateTime>;
    /// <summary>Eigener Anmeldename; nil = unbekannt, wird auch nicht gefragt.</summary>
    Me: TAtlasIssueFieldsMe;
    /// <summary>Eben beim Tracker erfragten Anmeldenamen merken; nil = nur für die offene Auswahl.</summary>
    KeepMe: TAtlasIssueFieldsKeepMe;
    /// <summary>Auswahl im Fenster zeigen bzw. auffrischen.</summary>
    Show: TProc<TAtlasIssueFieldPrompt>;
  end;

  /// <summary>Auswahl der Feldleiste. Rückrufe des Hintergrunds halten sie am Leben: Der Besitzer merkt sich eine
  /// Interface-Referenz und ruft Stop, statt sie freizugeben.</summary>
  TAtlasIssueFieldPrompts = class(TInterfacedObject)
  public const
    /// <summary>Zeitgrenze einer Abfrage in Millisekunden.</summary>
    cTimeoutMs = 10000;
    /// <summary>So viele Personen liefert eine Suche höchstens.</summary>
    cMaxPeople = 20;
  private type
    /// <summary>Geöffnetes Feld.</summary>
    TPrompt = record
      /// <summary>Feld und alle bisher gesehenen Werte: Aus ihnen entsteht die Änderung.</summary>
      Input: TAtlasIssueFieldPromptInput;
      /// <summary>Treffer der letzten Personensuche; nur sie stehen in der Liste.</summary>
      Hits: TArray<TAtlasIssueFieldValue>;
      /// <summary>Werteliste, auf die das Feld wartet.</summary>
      ListId: string;
    end;
    /// <summary>Eine Werteliste: Feld im Projekt eines Trackers.</summary>
    TListRef = record
      /// <summary>Tracker.</summary>
      Target: TAtlasTrackerTarget;
      /// <summary>Projekt.</summary>
      ProjectId: string;
      /// <summary>Feld im Projekt; ohne solche ID (GitHub) das Feld am Issue.</summary>
      FieldId: string;
      /// <summary>Liste zum Feld AField im Projekt AProjectId.</summary>
      class function Create(const ATarget: TAtlasTrackerTarget; const AProjectId: string;
        const AField: TAtlasIssueField): TListRef; static;
      /// <summary>Kennung der Liste, eindeutig über alle Tracker.</summary>
      function Id: string;
    end;
  private
    /// <summary>Fremdes; leer nach Stop.</summary>
    FHooks: TAtlasIssueFieldPromptHooks;
    /// <summary>Gemerkte Wertelisten; nil nach Stop.</summary>
    FChoices: TAtlasIssueFieldChoices;
    /// <summary>Geöffnete Felder (ID), deren Antwort noch kommen kann.</summary>
    FPrompts: TDictionary<string, TPrompt>;
    /// <summary>Tracker des gezeigten Issues.</summary>
    FTarget: TAtlasTrackerTarget;
    /// <summary>Zuletzt geöffnetes Feld (ID); '' = keins offen.</summary>
    FOpenId: string;
    /// <summary>Wertelisten, die gerade geladen werden, mit dem Abbrechen der Abfrage (nil ohne).</summary>
    FLoading: TDictionary<string, IAtlasCiCancel>;
    /// <summary>Zählt die Personensuchen; Antworten mit älterer Nummer verfallen.</summary>
    FSearchId: Integer;
    /// <summary>Abbrechen der laufenden Suche; nil ohne.</summary>
    FSearchCancel: IAtlasCiCancel;
    /// <summary>Angehalten: Es geschieht nichts mehr.</summary>
    FStopped: Boolean;
    /// <summary>APrompt als offene Auswahl merken und zeigen.</summary>
    procedure Show(const APrompt: TPrompt);
    /// <summary>Kann der Anbieter Personen suchen, und darf er gefragt werden?</summary>
    function CanSearch: Boolean;
    /// <summary>Werteliste AValues in APrompt eintragen; AProblem = Grund, warum sie oder ein Teil von ihr fehlt. Ein
    /// Personenfeld ohne Werte sucht stattdessen.</summary>
    procedure Fill(var APrompt: TPrompt; const AValues: TArray<TAtlasIssueFieldValue>; const AProblem: string);
    /// <summary>Werteliste AList zum Feld AField des Blatts ASheet im Hintergrund lesen; bei Personen auch den eigenen
    /// Anmeldenamen, solange er unbekannt ist.</summary>
    procedure AskChoices(const AList: TListRef; const ASheet: TAtlasIssueFieldSheet; const AField: TAtlasIssueField);
    /// <summary>Den eben erfragten eigenen Anmeldenamen ALogin mit AKeep merken (nil = nirgends) und für das offene
    /// Feld nehmen, das auf die Liste AList wartet; '' = keine Antwort.</summary>
    procedure LoginArrived(const AList: TListRef; const ALogin: string; const AKeep: TAtlasIssueFieldsLogin);
    /// <summary>Antwort zur Werteliste AList, im Hauptthread.</summary>
    procedure ChoicesArrived(const AList: TListRef; const AOutcome: TAtlasTrackerWriteResult;
      const AValues: TArray<TAtlasIssueFieldValue>);
    /// <summary>Laufende Suche abbrechen und ihre Antwort verwerfen.</summary>
    procedure DropSearch;
    /// <summary>Personen mit AText im Hintergrund suchen.</summary>
    procedure AskPeople(const ASource: TAtlasIssueFieldsSource; const AText: string);
    /// <summary>Antwort der Suche ASearchId, im Hauptthread; AError = None: gefunden.</summary>
    procedure PeopleArrived(ASearchId: Integer; const AUsers: TArray<TAtlasTrackerUser>; AError: TAtlasCiFetchError);
  public
    /// <summary>Auswahl mit den Verbindungen AHooks.</summary>
    constructor Create(const AHooks: TAtlasIssueFieldPromptHooks);
    /// <summary>Gibt Wertelisten und Verzeichnisse frei.</summary>
    destructor Destroy; override;
    /// <summary>Feld AField des Blatts ASheet öffnen. Fehlt seine Werteliste, steht die Auswahl sofort da und füllt
    /// sich später.</summary>
    procedure Open(const ATarget: TAtlasTrackerTarget; const ASheet: TAtlasIssueFieldSheet;
      const AField: TAtlasIssueField);
    /// <summary>Personen mit AText suchen, wenn das offene Feld das braucht; leerer Text: keine Treffer.</summary>
    procedure Search(const AText: string);
    /// <summary>Antwort zum Feld AFieldId ist da: AInput ist, was die Auswahl angeboten hat, danach ist sie vergessen.
    /// False, wenn das Feld nicht (mehr) offen ist.</summary>
    function Take(const AFieldId: string; out AInput: TAtlasIssueFieldPromptInput): Boolean;
    /// <summary>Alle geöffneten Felder vergessen, die Suche abbrechen; Wertelisten laden weiter.</summary>
    procedure Close;
    /// <summary>Anhalten: Abfragen abbrechen, Verbindungen lösen; danach wirkungslos.</summary>
    procedure Stop;
    /// <summary>Zuletzt geöffnetes Feld (ID); '' = keins offen.</summary>
    property OpenId: string read FOpenId;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Internals.NotifyPlan,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.IDE.Tracker.Issues.Internals.CiCancels;

/// <summary>Abbrechen von ATransport; nil, wenn er das nicht kann.</summary>
function CancelOf(const ATransport: IAtlasCiTransport): IAtlasCiCancel;
begin
  if not Supports(ATransport, IAtlasCiCancel, Result) then
  begin
    Result := nil;
  end;
end;

/// <summary>Text zum Fehler AError einer Werteliste bzw. Personensuche.</summary>
function ErrorText(AError: TAtlasCiFetchError): string;
var
  mError: TAtlasCiFetchError;
begin
  mError := AError;
  if mError = TAtlasCiFetchError.NotFound then
  begin
    // Der Text dazu hieße „Issue nicht gefunden“; hier fehlt die Liste.
    mError := TAtlasCiFetchError.Invalid;
  end;
  Result := TAtlasIssueMessages.FetchError(mError, '');
end;

/// <summary>Merkt den Anmeldenamen, der gleich bei ATarget erfragt wird; nil, wenn nicht gefragt (AAsks) oder nichts
/// gemerkt wird.</summary>
function LoginKeeper(const AHooks: TAtlasIssueFieldPromptHooks; const ATarget: TAtlasTrackerTarget; AAsks: Boolean):
  TAtlasIssueFieldsLogin;
begin
  Result := nil;
  if AAsks and Assigned(AHooks.KeepMe) then
  begin
    Result := AHooks.KeepMe(ATarget);
  end;
end;

/// <summary>Grund, warum die Werteliste fehlt: die Meldung des Trackers, sonst ein Text zum Fehler.</summary>
function ChoicesProblem(const AOutcome: TAtlasTrackerWriteResult): string;
begin
  Result := AOutcome.Message;
  if Result = '' then
  begin
    Result := ErrorText(AOutcome.Error);
  end;
  Result := TAtlasIssueFieldMessages.Fmt(TAtlasIssueFieldMessageId.ChoicesFailed, [Result]);
end;

/// <summary>Die gefundenen Personen als Werte.</summary>
function PersonsOf(const AUsers: TArray<TAtlasTrackerUser>): TArray<TAtlasIssueFieldValue>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AUsers));
  for mIndex := 0 to High(AUsers) do
  begin
    Result[mIndex] := TAtlasIssueFieldValue.Person('', AUsers[mIndex].Login, AUsers[mIndex].Name);
    Result[mIndex].Avatar := AUsers[mIndex].Avatar;
  end;
end;

{ TAtlasIssueFieldPrompts.TListRef }

class function TAtlasIssueFieldPrompts.TListRef.Create(const ATarget: TAtlasTrackerTarget; const AProjectId: string;
  const AField: TAtlasIssueField): TListRef;
begin
  Result.Target := ATarget;
  Result.ProjectId := AProjectId;
  Result.FieldId := AField.ProjectFieldId;
  if Result.FieldId = '' then
  begin
    Result.FieldId := AField.Id;
  end;
end;

function TAtlasIssueFieldPrompts.TListRef.Id: string;
const
  cSeparator = #10;
begin
  Result := LowerCase(Target.Server) + cSeparator + LowerCase(Target.Project) + cSeparator + ProjectId + cSeparator +
    FieldId;
end;

{ TAtlasIssueFieldPrompts }

constructor TAtlasIssueFieldPrompts.Create(const AHooks: TAtlasIssueFieldPromptHooks);
begin
  inherited Create;
  FHooks := AHooks;
  FChoices := TAtlasIssueFieldChoices.Create(AHooks.Now);
  FPrompts := TDictionary<string, TPrompt>.Create;
  FLoading := TDictionary<string, IAtlasCiCancel>.Create;
end;

destructor TAtlasIssueFieldPrompts.Destroy;
begin
  FLoading.Free;
  FPrompts.Free;
  FChoices.Free;
  inherited;
end;

procedure TAtlasIssueFieldPrompts.Show(const APrompt: TPrompt);
var
  mInput: TAtlasIssueFieldPromptInput;
begin
  FOpenId := APrompt.Input.Field.Id;
  FPrompts.AddOrSetValue(FOpenId, APrompt);
  mInput := APrompt.Input;
  if mInput.Remote then
  begin
    mInput.Values := APrompt.Hits;
  end;
  FHooks.Show(TAtlasIssueFieldRows.Prompt(mInput));
end;

function TAtlasIssueFieldPrompts.CanSearch: Boolean;
var
  mSource: TAtlasIssueFieldsSource;
begin
  mSource := FHooks.Connect(FTarget);
  Result := (mSource.People <> nil) and (mSource.Transport <> nil);
end;

procedure TAtlasIssueFieldPrompts.Fill(var APrompt: TPrompt; const AValues: TArray<TAtlasIssueFieldValue>;
  const AProblem: string);
begin
  APrompt.Input.Loading := False;
  APrompt.Input.Values := AValues;
  APrompt.Input.Problem := AProblem;
  if (APrompt.Input.Field.Kind = TAtlasIssueFieldType.User) and (Length(AValues) = 0) and CanSearch then
  begin
    APrompt.Input.Remote := True;
    APrompt.Input.Problem := '';
  end;
end;

procedure TAtlasIssueFieldPrompts.Open(const ATarget: TAtlasTrackerTarget; const ASheet: TAtlasIssueFieldSheet;
  const AField: TAtlasIssueField);
var
  mPrompt: TPrompt;
  mList: TListRef;
  mValues: TArray<TAtlasIssueFieldValue>;
begin
  if FStopped then
  begin
    Exit;
  end;
  DropSearch;
  FTarget := ATarget;
  mPrompt := Default(TPrompt);
  mPrompt.Input.Field := AField;
  if AField.IsSimple or (AField.Kind = TAtlasIssueFieldType.StateMachine) then
  begin
    Show(mPrompt);
    Exit;
  end;
  if Assigned(FHooks.Me) then
  begin
    mPrompt.Input.Me := FHooks.Me(ATarget);
  end;
  mList := TListRef.Create(ATarget, ASheet.ProjectId, AField);
  mPrompt.ListId := mList.Id;
  if FChoices.TryGet(mList.Target, mList.ProjectId, mList.FieldId, mValues) then
  begin
    Fill(mPrompt, mValues, '');
    Show(mPrompt);
  end
  else
  begin
    mPrompt.Input.Loading := True;
    Show(mPrompt);
    AskChoices(mList, ASheet, AField);
  end;
end;

procedure TAtlasIssueFieldPrompts.AskChoices(const AList: TListRef; const ASheet: TAtlasIssueFieldSheet;
  const AField: TAtlasIssueField);
var
  mKeep: IInterface;
  mOwner: TAtlasIssueFieldPrompts;
  mSource: TAtlasIssueFieldsSource;
  mCall: TAtlasTrackerCall;
  mList: TListRef;
  mSheet: TAtlasIssueFieldSheet;
  mField: TAtlasIssueField;
  mOutcome: TAtlasTrackerWriteResult;
  mValues: TArray<TAtlasIssueFieldValue>;
  mAsksLogin: Boolean;
  mLogin: string;
  mKeepLogin: TAtlasIssueFieldsLogin;
begin
  if FLoading.ContainsKey(AList.Id) then
  begin
    // Schon unterwegs, etwa für ein anderes Issue desselben Projekts.
    Exit;
  end;
  mSource := FHooks.Connect(AList.Target);
  if (mSource.Fields = nil) or (mSource.Transport = nil) then
  begin
    ChoicesArrived(AList, TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NoCredentials, 0,
      TAtlasIssueFieldMessages.Text(TAtlasIssueFieldMessageId.NoToken)), nil);
    Exit;
  end;
  mKeep := Self;
  mOwner := Self;
  mList := AList;
  mSheet := ASheet;
  mField := AField;
  mCall := TAtlasTrackerCall.Create(AList.Target, mSource.Transport, cTimeoutMs);
  mValues := nil;
  mAsksLogin := (AField.Kind = TAtlasIssueFieldType.User) and Assigned(FHooks.Me) and (FHooks.Me(AList.Target) = '');
  mLogin := '';
  mKeepLogin := LoginKeeper(FHooks, AList.Target, mAsksLogin);
  // Bricht die Abfrage mit einer Ausnahme ab, fängt sie der Hintergrund: Dann gilt sie wie ohne Netz.
  mOutcome := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Network, 0, '');
  FLoading.Add(AList.Id, CancelOf(mSource.Transport));
  if not FHooks.Run(
    procedure
    begin
      mOutcome := mSource.Fields.ReadChoices(mCall, mSheet, mField, mValues);
      if mAsksLogin then
      begin
        mLogin := TAtlasNotifyPlan.AskLogin('', mSource.LoginUrl, mSource.Transport);
      end;
    end,
    procedure
    begin
      if mKeep <> nil then
      begin
        mOwner.LoginArrived(mList, mLogin, mKeepLogin);
        mOwner.ChoicesArrived(mList, mOutcome, mValues);
      end;
    end) then
  begin
    ChoicesArrived(AList, mOutcome, nil);
  end;
end;

procedure TAtlasIssueFieldPrompts.LoginArrived(const AList: TListRef; const ALogin: string;
  const AKeep: TAtlasIssueFieldsLogin);
var
  mPrompt: TPrompt;
begin
  if FStopped or (ALogin = '') then
  begin
    Exit;
  end;
  if Assigned(AKeep) then
  begin
    AKeep(ALogin);
  end;
  if FPrompts.TryGetValue(FOpenId, mPrompt) and (mPrompt.ListId = AList.Id) then
  begin
    mPrompt.Input.Me := ALogin;
    FPrompts.AddOrSetValue(FOpenId, mPrompt);
  end;
end;

procedure TAtlasIssueFieldPrompts.ChoicesArrived(const AList: TListRef; const AOutcome: TAtlasTrackerWriteResult;
  const AValues: TArray<TAtlasIssueFieldValue>);
var
  mPrompt: TPrompt;
begin
  if FStopped then
  begin
    Exit;
  end;
  FLoading.Remove(AList.Id);
  // Fehlen Werte (Message), liest das nächste Öffnen die Liste neu.
  if AOutcome.Succeeded and (AOutcome.Message = '') then
  begin
    FChoices.Put(AList.Target, AList.ProjectId, AList.FieldId, AValues);
  end;
  // Nur das offene Feld wartet noch: Ein anderes schloss sich, bevor es Werte zur Wahl hatte.
  if FPrompts.TryGetValue(FOpenId, mPrompt) and mPrompt.Input.Loading and (mPrompt.ListId = AList.Id) then
  begin
    if AOutcome.Succeeded then
    begin
      Fill(mPrompt, AValues, AOutcome.Message);
    end
    else
    begin
      Fill(mPrompt, nil, ChoicesProblem(AOutcome));
    end;
    Show(mPrompt);
  end;
end;

procedure TAtlasIssueFieldPrompts.DropSearch;
begin
  TAtlasCiCancels.Cancel(FSearchCancel);
  FSearchCancel := nil;
  Inc(FSearchId);
end;

procedure TAtlasIssueFieldPrompts.Search(const AText: string);
var
  mPrompt: TPrompt;
  mSource: TAtlasIssueFieldsSource;
begin
  if FStopped or not FPrompts.TryGetValue(FOpenId, mPrompt) or not mPrompt.Input.Remote then
  begin
    Exit;
  end;
  DropSearch;
  mSource := FHooks.Connect(FTarget);
  mPrompt.Input.Problem := '';
  mPrompt.Input.Loading := False;
  if Trim(AText) = '' then
  begin
    mPrompt.Hits := nil;
    Show(mPrompt);
  end
  else if (mSource.People = nil) or (mSource.Transport = nil) then
  begin
    mPrompt.Input.Problem := TAtlasIssueFieldMessages.Text(TAtlasIssueFieldMessageId.NoToken);
    Show(mPrompt);
  end
  else
  begin
    mPrompt.Input.Loading := True;
    Show(mPrompt);
    AskPeople(mSource, Trim(AText));
  end;
end;

procedure TAtlasIssueFieldPrompts.AskPeople(const ASource: TAtlasIssueFieldsSource; const AText: string);
var
  mKeep: IInterface;
  mOwner: TAtlasIssueFieldPrompts;
  mPeople: IAtlasTrackerPeople;
  mCall: TAtlasTrackerCall;
  mText: string;
  mSearchId: Integer;
  mUsers: TArray<TAtlasTrackerUser>;
  mError: TAtlasCiFetchError;
begin
  mKeep := Self;
  mOwner := Self;
  mPeople := ASource.People;
  mCall := TAtlasTrackerCall.Create(FTarget, ASource.Transport, cTimeoutMs);
  mText := AText;
  mSearchId := FSearchId;
  mUsers := nil;
  mError := TAtlasCiFetchError.Network;
  FSearchCancel := CancelOf(ASource.Transport);
  if not FHooks.Run(
    procedure
    var
      mProblem: TAtlasCiFetchError;
    begin
      // mError erst am Ende setzen: Bis dahin gilt eine Ausnahme wie ohne Netz.
      if mPeople.Users(mCall, mText, cMaxPeople, mUsers, mProblem) then
      begin
        mError := TAtlasCiFetchError.None;
      end
      else if mProblem <> TAtlasCiFetchError.None then
      begin
        mError := mProblem;
      end;
    end,
    procedure
    begin
      if mKeep <> nil then
      begin
        mOwner.PeopleArrived(mSearchId, mUsers, mError);
      end;
    end) then
  begin
    PeopleArrived(mSearchId, nil, mError);
  end;
end;

procedure TAtlasIssueFieldPrompts.PeopleArrived(ASearchId: Integer; const AUsers: TArray<TAtlasTrackerUser>;
  AError: TAtlasCiFetchError);
var
  mPrompt: TPrompt;
begin
  if FStopped or (ASearchId <> FSearchId) or not FPrompts.TryGetValue(FOpenId, mPrompt) then
  begin
    Exit;
  end;
  FSearchCancel := nil;
  mPrompt.Input.Loading := False;
  mPrompt.Hits := PersonsOf(AUsers);
  mPrompt.Input.Values := mPrompt.Input.Values + mPrompt.Hits;
  if AError <> TAtlasCiFetchError.None then
  begin
    mPrompt.Input.Problem := ErrorText(AError);
  end
  else if Length(mPrompt.Hits) = 0 then
  begin
    mPrompt.Input.Problem := TAtlasIssueFieldMessages.Text(TAtlasIssueFieldMessageId.NoPerson);
  end;
  Show(mPrompt);
end;

function TAtlasIssueFieldPrompts.Take(const AFieldId: string; out AInput: TAtlasIssueFieldPromptInput): Boolean;
var
  mPrompt: TPrompt;
begin
  Result := FPrompts.TryGetValue(AFieldId, mPrompt);
  AInput := Default(TAtlasIssueFieldPromptInput);
  if Result then
  begin
    AInput := mPrompt.Input;
    FPrompts.Remove(AFieldId);
    if FOpenId = AFieldId then
    begin
      DropSearch;
      FOpenId := '';
    end;
  end;
end;

procedure TAtlasIssueFieldPrompts.Close;
begin
  DropSearch;
  FPrompts.Clear;
  FOpenId := '';
end;

procedure TAtlasIssueFieldPrompts.Stop;
var
  mCancel: IAtlasCiCancel;
begin
  if FStopped then
  begin
    Exit;
  end;
  FStopped := True;
  Close;
  for mCancel in FLoading.Values do
  begin
    TAtlasCiCancels.Cancel(mCancel);
  end;
  FLoading.Clear;
  FreeAndNil(FChoices);
  FHooks := Default(TAtlasIssueFieldPromptHooks);
end;

end.
