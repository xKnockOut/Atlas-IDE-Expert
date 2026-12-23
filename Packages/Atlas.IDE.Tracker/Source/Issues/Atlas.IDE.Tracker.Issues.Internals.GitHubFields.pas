/// <summary>Felder eines GitHub-Issues lesen und einzeln schreiben: Zuständige, Labels und Meilenstein.</summary>
/// <remarks>
/// GitHub-Teil der Feldleiste (#2434). Das Blatt hat immer dieselben drei Felder (TAtlasIssueFieldIds):
/// - Lesen: GET …/issues/&lt;n&gt;. Kennung eines Werts ist, womit GitHub ihn schreibt: Anmeldename, Name des Labels,
///   Nummer des Meilensteins.
/// - Erlaubte Werte: …/assignees, …/labels und …/milestones?state=open, höchstens cMaxPages Seiten.
/// - Schreiben: PATCH …/issues/&lt;n&gt; mit der ganzen Liste ("assignees", "labels") bzw. "milestone" als Nummer oder
///   null. Fehlen die Schreibrechte, übergeht GitHub Zuständige, Labels und Meilenstein mit Status 200; deshalb
///   zählt, was die Antwort danach zeigt. Steht dort der alte Wert, fehlt das Recht; steht dort ein anderer als der
///   gewünschte, hat GitHub nur einen Teil übernommen.
/// - Personen bringen ihr Bild mit (#2455); welche Adresse gilt, prüft der übergebene TAtlasGitHubUserReader.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.GitHubFields;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Fields,
  Atlas.IDE.Tracker.Issues.Internals.GitHubJson;

type
  /// <summary>Felder eines Issues bei GitHub (Ablauf von IAtlasTrackerIssueFields).</summary>
  TAtlasGitHubFields = class
  public const
    /// <summary>Höchstens so viele Seiten einer Werteliste (1000 Werte).</summary>
    cMaxPages = 10;
  public
    /// <summary>Siehe IAtlasTrackerIssueFields.ReadFields; als Projekt gilt das Repository ("owner/repo"). AUserOf
    /// liest die Bilder der Zuständigen.</summary>
    class function Read(const ACall: TAtlasTrackerCall; const AKey: string; const AUserOf: TAtlasGitHubUserReader;
      out ASheet: TAtlasIssueFieldSheet): TAtlasTrackerWriteResult; static;
    /// <summary>Siehe IAtlasTrackerIssueFields.ReadChoices; NotConfigured bei einem Feld, das GitHub nicht hat.
    /// AUserOf wie bei Read.</summary>
    class function Choices(const ACall: TAtlasTrackerCall; const AField: TAtlasIssueField;
      const AUserOf: TAtlasGitHubUserReader; out AValues: TArray<TAtlasIssueFieldValue>): TAtlasTrackerWriteResult;
      static;
    /// <summary>Siehe IAtlasTrackerIssueFields.WriteField. Zuerst der Kommentar: Scheitert er, bleibt das Feld.
    /// Übernimmt GitHub den Wert nicht, ist das Ergebnis Unauthorized mit Status 403; übernimmt es ihn nur zum Teil,
    /// Invalid mit dem Status der Antwort (2xx).</summary>
    class function Write(const ACall: TAtlasTrackerCall; const AKey: string;
      const AChange: TAtlasIssueFieldChange): TAtlasTrackerWriteResult; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Diagnostics,
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.Text.Json,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Internals.GitHubApi,
  Atlas.IDE.Tracker.Issues.Internals.IssuePages;

type
  /// <summary>Woher die Bilder der Personen kommen.</summary>
  TPictures = record
    /// <summary>Liest eine Person samt Bild; nil = ohne Bilder.</summary>
    UserOf: TAtlasGitHubUserReader;
    /// <summary>Eingetragener Server, gegen den eine Adresse geprüft wird.</summary>
    Server: string;
  end;

const
  /// <summary>Länge einer Farbe bei GitHub ("d73a4a", ohne „#“).</summary>
  cColorLength = 6;

/// <summary>Farbe AText von GitHub als #rrggbb; '' bei anderer Schreibweise.</summary>
function ColorOf(const AText: string): string;
var
  mColor: Integer;
begin
  Result := '';
  if (Length(AText) = cColorLength) and TryStrToInt('$' + AText, mColor) then
  begin
    Result := '#' + AText;
  end;
end;

/// <summary>Label aus AItem (Objekt mit "name" und "color" oder nur der Name); ohne Namen leer.</summary>
function LabelOf(AItem: TJSONValue): TAtlasIssueFieldValue;
var
  mLabel: TJSONObject;
  mName: string;
begin
  mLabel := TJsonRead.AsObject(AItem);
  mName := TJsonRead.TrimmedText(mLabel, 'name');
  if TJsonRead.IsString(AItem) then
  begin
    mName := Trim(AItem.Value);
  end;
  Result := TAtlasIssueFieldValue.Create(mName, mName);
  Result.Color := ColorOf(TJsonRead.Text(mLabel, 'color'));
end;

/// <summary>Person aus AItem mit Bild nach APictures; ohne "login" leer.</summary>
function PersonOf(AItem: TJSONValue; const APictures: TPictures): TAtlasIssueFieldValue;
var
  mLogin: string;
begin
  mLogin := TJsonRead.TrimmedText(TJsonRead.AsObject(AItem), 'login');
  Result := TAtlasIssueFieldValue.Person(mLogin, mLogin, '');
  if Assigned(APictures.UserOf) then
  begin
    Result.Avatar := APictures.UserOf(AItem, APictures.Server).Avatar;
  end;
end;

/// <summary>Meilenstein aus AItem; ohne Nummer leer.</summary>
function MilestoneOf(AItem: TJSONValue): TAtlasIssueFieldValue;
var
  mMilestone: TJSONObject;
  mNumber: Integer;
begin
  Result := Default(TAtlasIssueFieldValue);
  mMilestone := TJsonRead.AsObject(AItem);
  mNumber := TAtlasGitHubJson.IntOf(mMilestone, 'number');
  if mNumber > 0 then
  begin
    Result := TAtlasIssueFieldValue.Create(IntToStr(mNumber),
      TAtlasGitHubJson.Shorten(TJsonRead.Text(mMilestone, 'title'), TAtlasTrackerTextLimits.cTitle));
  end;
end;

/// <summary>AItem als Wert des Felds AFieldId, Personen mit Bild nach APictures; Id '' ohne lesbaren Wert.</summary>
function ValueOf(AItem: TJSONValue; const AFieldId: string; const APictures: TPictures): TAtlasIssueFieldValue;
begin
  if AFieldId = TAtlasIssueFieldIds.cAssignees then
  begin
    Result := PersonOf(AItem, APictures);
  end
  else if AFieldId = TAtlasIssueFieldIds.cLabels then
  begin
    Result := LabelOf(AItem);
  end
  else
  begin
    Result := MilestoneOf(AItem);
  end;
end;

/// <summary>Lesbare Einträge von AItems als Werte des Felds AFieldId, Personen mit Bild nach APictures; leer ohne
/// Array.</summary>
function ValuesOf(AItems: TJSONArray; const AFieldId: string;
  const APictures: TPictures): TArray<TAtlasIssueFieldValue>;
var
  mItem: TJSONValue;
  mValue: TAtlasIssueFieldValue;
  mCount: Integer;
begin
  Result := nil;
  if AItems = nil then
  begin
    Exit;
  end;
  SetLength(Result, AItems.Count);
  mCount := 0;
  for mItem in AItems do
  begin
    mValue := ValueOf(mItem, AFieldId, APictures);
    if mValue.Id <> '' then
    begin
      Result[mCount] := mValue;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

/// <summary>Feld AId der Art AKind mit AValues; darf leer sein.</summary>
function FieldOf(const AId: string; AKind: TAtlasIssueFieldType; AMulti: Boolean;
  const AValues: TArray<TAtlasIssueFieldValue>): TAtlasIssueField;
begin
  Result := Default(TAtlasIssueField);
  Result.Id := AId;
  Result.Kind := AKind;
  Result.Multi := AMulti;
  Result.CanBeEmpty := True;
  Result.Values := AValues;
end;

/// <summary>Blatt aus der Antwort AJson auf GET bzw. PATCH …/issues/&lt;n&gt;, Personen mit Bild nach APictures; False
/// ohne Issue.</summary>
function ParseSheet(const AJson, AProject: string; const APictures: TPictures;
  out ASheet: TAtlasIssueFieldSheet): Boolean;
var
  mIssue: TJSONObject;
  mMilestone: TAtlasIssueFieldValue;
  mMilestones: TArray<TAtlasIssueFieldValue>;
begin
  ASheet := Default(TAtlasIssueFieldSheet);
  mIssue := TJsonRead.ParseObjectOrEmpty(AJson);
  try
    Result := TAtlasGitHubJson.IntOf(mIssue, 'number') > 0;
    if not Result then
    begin
      Exit;
    end;
    ASheet.Key := '#' + IntToStr(TAtlasGitHubJson.IntOf(mIssue, 'number'));
    ASheet.ProjectId := AProject;
    ASheet.Project := AProject;
    mMilestone := MilestoneOf(TJsonRead.Obj(mIssue, 'milestone'));
    mMilestones := nil;
    if mMilestone.Id <> '' then
    begin
      mMilestones := [mMilestone];
    end;
    ASheet.Fields := [
      FieldOf(TAtlasIssueFieldIds.cAssignees, TAtlasIssueFieldType.User, True,
        ValuesOf(TJsonRead.Items(mIssue, 'assignees'), TAtlasIssueFieldIds.cAssignees, APictures)),
      FieldOf(TAtlasIssueFieldIds.cLabels, TAtlasIssueFieldType.Choice, True,
        ValuesOf(TJsonRead.Items(mIssue, 'labels'), TAtlasIssueFieldIds.cLabels, APictures)),
      FieldOf(TAtlasIssueFieldIds.cMilestone, TAtlasIssueFieldType.Choice, False, mMilestones)];
  finally
    mIssue.Free;
  end;
end;

/// <summary>Adresse der Werteliste des Felds AFieldId; '' bei einem fremden Feld, ohne Server oder Projekt.</summary>
function ChoicesUrl(const ATarget: TAtlasTrackerTarget; const AFieldId: string): string;
begin
  Result := '';
  if AFieldId = TAtlasIssueFieldIds.cAssignees then
  begin
    Result := TAtlasGitHubApi.AssigneesUrl(ATarget);
  end
  else if AFieldId = TAtlasIssueFieldIds.cLabels then
  begin
    Result := TAtlasGitHubApi.LabelsUrl(ATarget);
  end
  else if AFieldId = TAtlasIssueFieldIds.cMilestone then
  begin
    Result := TAtlasGitHubApi.MilestonesUrl(ATarget);
  end;
end;

/// <summary>Womit GitHub AValue schreibt: Kennung, bei einer Person aus der Suche der Anmeldename, sonst der Name.
/// </summary>
function SentText(const AValue: TAtlasIssueFieldValue): string;
begin
  Result := Trim(AValue.Id);
  if Result = '' then
  begin
    Result := Trim(AValue.Login);
  end;
  if Result = '' then
  begin
    Result := Trim(AValue.Name);
  end;
end;

/// <summary>AList enthält AText, ohne Groß- und Kleinschreibung.</summary>
function HasText(const AList: TArray<string>; const AText: string): Boolean;
var
  mItem: string;
begin
  Result := False;
  for mItem in AList do
  begin
    Result := Result or SameText(mItem, AText);
  end;
end;

/// <summary>AValues, wie sie GitHub schreibt, ohne leere und doppelte.</summary>
function SentTexts(const AValues: TArray<TAtlasIssueFieldValue>): TArray<string>;
var
  mValue: TAtlasIssueFieldValue;
begin
  Result := nil;
  for mValue in AValues do
  begin
    if (SentText(mValue) <> '') and not HasText(Result, SentText(mValue)) then
    begin
      Result := Result + [SentText(mValue)];
    end;
  end;
end;

/// <summary>Wert des Felds AFieldId für den PATCH: Liste, Nummer oder null; nil, wenn GitHub das Feld nicht hat oder
/// der Meilenstein keine Nummer ist. Der Aufrufer gibt ihn frei.</summary>
function PatchValue(const AFieldId: string; const ATexts: TArray<string>): TJSONValue;
var
  mNumber: Integer;
begin
  Result := nil;
  if (AFieldId = TAtlasIssueFieldIds.cAssignees) or (AFieldId = TAtlasIssueFieldIds.cLabels) then
  begin
    Result := TJsonBuild.Strings(ATexts);
  end
  else if (AFieldId = TAtlasIssueFieldIds.cMilestone) and (Length(ATexts) = 0) then
  begin
    Result := TJSONNull.Create;
  end
  else if (AFieldId = TAtlasIssueFieldIds.cMilestone) and TryStrToInt(ATexts[0], mNumber) then
  begin
    Result := TJSONNumber.Create(mNumber);
  end;
end;

/// <summary>Inhalt des PATCH für AChange; '' bei einem fremden Feld oder einem Meilenstein ohne Nummer.</summary>
function PatchJson(const AChange: TAtlasIssueFieldChange): string;
var
  mRoot: TJSONObject;
  mValue: TJSONValue;
begin
  Result := '';
  mValue := PatchValue(AChange.Field.Id, SentTexts(AChange.Values));
  if mValue = nil then
  begin
    Exit;
  end;
  mRoot := TJSONObject.Create;
  // Die eigenen Kennungen heißen wie die Felder bei GitHub, mit „$“ davor.
  mRoot.AddPair(AChange.Field.Id.Substring(1), mValue);
  Result := TJsonBuild.TextAndFree(mRoot);
end;

/// <summary>AValues und AOthers sind für GitHub dieselben Werte, gleich in welcher Reihenfolge.</summary>
function SameTexts(const AValues, AOthers: TArray<TAtlasIssueFieldValue>): Boolean;
var
  mTexts, mOthers: TArray<string>;
  mText: string;
begin
  mTexts := SentTexts(AValues);
  mOthers := SentTexts(AOthers);
  Result := Length(mTexts) = Length(mOthers);
  for mText in mTexts do
  begin
    Result := Result and HasText(mOthers, mText);
  end;
end;

/// <summary>Was AResponse (2xx) am Feld von AChange zeigt: den gewünschten Wert, den alten (kein Recht) oder einen
/// dritten.</summary>
function TakenResult(const AResponse: TAtlasCiResponse; const AChange: TAtlasIssueFieldChange):
  TAtlasTrackerWriteResult;
var
  mSheet: TAtlasIssueFieldSheet;
  mField: TAtlasIssueField;
begin
  // Gilt auch für eine Antwort ohne lesbares Issue.
  Result := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Invalid, AResponse.Status, '');
  if ParseSheet(AResponse.Text, '', Default(TPictures), mSheet) and mSheet.Find(AChange.Field.Id, mField) then
  begin
    if SameTexts(mField.Values, AChange.Values) then
    begin
      Result := TAtlasTrackerWriteResult.Ok;
    end
    else if SameTexts(mField.Values, AChange.Field.Values) then
    begin
      Result := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Unauthorized, TAtlasHttpStatus.cForbidden, '');
    end;
  end;
end;

/// <summary>Bilder für ACall, gelesen mit AUserOf.</summary>
function PicturesOf(const ACall: TAtlasTrackerCall; const AUserOf: TAtlasGitHubUserReader): TPictures;
begin
  Result.UserOf := AUserOf;
  Result.Server := ACall.Target.Server;
end;

{ TAtlasGitHubFields }

class function TAtlasGitHubFields.Read(const ACall: TAtlasTrackerCall; const AKey: string;
  const AUserOf: TAtlasGitHubUserReader; out ASheet: TAtlasIssueFieldSheet): TAtlasTrackerWriteResult;
var
  mUrl, mText: string;
  mStatus: Integer;
begin
  ASheet := Default(TAtlasIssueFieldSheet);
  mUrl := TAtlasGitHubApi.IssueApiUrl(ACall.Target, AKey);
  if (mUrl = '') or (ACall.Transport = nil) then
  begin
    Exit(TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NotConfigured, 0, ''));
  end;
  Result := TAtlasGitHubApi.GetAnswer(ACall.Transport, mUrl, ACall.TimeoutMs, mText, mStatus);
  if Result.Succeeded and not ParseSheet(mText, ACall.Target.Project, PicturesOf(ACall, AUserOf), ASheet) then
  begin
    Result := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Invalid, mStatus, '');
  end;
end;

class function TAtlasGitHubFields.Choices(const ACall: TAtlasTrackerCall; const AField: TAtlasIssueField;
  const AUserOf: TAtlasGitHubUserReader; out AValues: TArray<TAtlasIssueFieldValue>): TAtlasTrackerWriteResult;
var
  mUrl, mFieldId: string;
  mPictures: TPictures;
  mValues: TArray<TAtlasIssueFieldValue>;
begin
  AValues := nil;
  mFieldId := AField.Id;
  mUrl := ChoicesUrl(ACall.Target, mFieldId);
  if (mUrl = '') or (ACall.Transport = nil) then
  begin
    Exit(TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NotConfigured, 0, ''));
  end;
  mValues := nil;
  mPictures := PicturesOf(ACall, AUserOf);
  Result := TAtlasIssuePages.ReadPages(ACall, TStopwatch.StartNew, cMaxPages, TAtlasIssuePages.PageUrls(mUrl),
    function(AItems: TJSONArray): Boolean
    begin
      mValues := mValues + ValuesOf(AItems, mFieldId, mPictures);
      Result := True;
    end);
  if Result.Succeeded then
  begin
    AValues := mValues;
  end;
end;

class function TAtlasGitHubFields.Write(const ACall: TAtlasTrackerCall; const AKey: string;
  const AChange: TAtlasIssueFieldChange): TAtlasTrackerWriteResult;
var
  mUrl, mBody: string;
  mSend: IAtlasCiSend;
  mWatch: TStopwatch;
  mResponse: TAtlasCiResponse;
begin
  mUrl := TAtlasGitHubApi.IssueApiUrl(ACall.Target, AKey);
  if (mUrl = '') or not Supports(ACall.Transport, IAtlasCiSend, mSend) then
  begin
    Exit(TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NotConfigured, 0, ''));
  end;
  mBody := PatchJson(AChange);
  if mBody = '' then
  begin
    Exit(TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Invalid, 0, ''));
  end;
  mWatch := TStopwatch.StartNew;
  Result := TAtlasTrackerWriteResult.Ok;
  if Trim(AChange.Comment) <> '' then
  begin
    Result := TAtlasGitHubApi.PostComment(ACall.Target, mSend, AKey, AChange.Comment, ACall.TimeoutMs);
  end;
  if not Result.Succeeded then
  begin
    Exit;
  end;
  Result := TAtlasGitHubApi.WriteResult(mSend.Send('PATCH', mUrl, mBody,
    TAtlasGitHubApi.Remaining(mWatch, ACall.TimeoutMs), mResponse), mResponse);
  if Result.Succeeded then
  begin
    Result := TakenResult(mResponse, AChange);
  end;
  Result.CommentWritten := not Result.Succeeded and (Trim(AChange.Comment) <> '');
end;

end.
