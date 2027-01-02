/// <summary>Einen Befehl bei YouTrack prüfen und an einem Issue ausführen (#3804).</summary>
/// <remarks>
/// - Prüfen: POST &lt;url&gt;/api/commands/assist mit {"query": …, "caret": …,
///   "issues": [{"idReadable": …}]} ändert nichts und liefert je Teilbefehl
///   seine Wirkung (commands: description mit HTML, error, delete), dazu
///   Vorschläge und Fehlerstellen wie bei Abfragen (TAtlasYouTrackQueryAssist).
/// - Ausführen: POST &lt;url&gt;/api/commands mit genau einem Issue. YouTrack nähme
///   mehrere, meldete dann aber nur ein gemeinsames Ergebnis.
/// - Ein Tippfehler: Zum Wort an der Fehlerstelle nennt die Meldung den
///   ähnlichsten Vorschlag. Zu einem falschen Wort schlägt YouTrack nichts vor,
///   deshalb fragt Atlas dann einmal mit dessen ersten Zeichen nach.
/// Ein Befehl gilt nur, wenn YouTrack mindestens einen Teilbefehl darin
/// erkennt, keinen davon als Fehler kennzeichnet und keiner Issues löscht.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.YouTrackCommands;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.BulkCommands;

type
  /// <summary>Befehle eines YouTrack-Servers.</summary>
  TAtlasYouTrackCommands = class
  public
    /// <summary>Adresse zum Prüfen; '' ohne Server.</summary>
    class function AssistUrl(const ATarget: TAtlasTrackerTarget): string; static;
    /// <summary>Rumpf der Prüfung von ACommand mit Einfügemarke ACaret für die Issues AKeys.</summary>
    class function AssistBody(const AKeys: TArray<string>; const ACommand: string; ACaret: Integer): string; static;
    /// <summary>Liest die Antwort AJson auf die Prüfung von ACommand mit Einfügemarke ACaret; False, wenn sie kein
    /// Objekt ist.</summary>
    class function Parse(const AJson, ACommand: string; ACaret: Integer; out ACheck: TAtlasCommandCheck): Boolean;
      static;
    /// <summary>Siehe IAtlasTrackerBulkCommands.CheckCommand.</summary>
    class function Check(const ACall: TAtlasTrackerCall; const AKeys: TArray<string>; const ACommand: string;
      ACaret: Integer; out ACheck: TAtlasCommandCheck; out AError: TAtlasCiFetchError): Boolean; static;
    /// <summary>Siehe IAtlasTrackerBulkCommands.RunCommand.</summary>
    class function Run(const ACall: TAtlasTrackerCall; const AKey, ACommand: string): TAtlasBulkItem;
      static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Math,
  System.StrUtils,
  System.Diagnostics,
  Atlas.Text.Entities,
  Atlas.Text.Fuzzy,
  Atlas.Text.Json,
  Atlas.Text.Uris,
  Atlas.IDE.Tracker.Issues.Internals.BulkTexts,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackJson,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackApi,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackQueryAssist;

const
  /// <summary>Felder der Antwort auf die Prüfung.</summary>
  cFields = 'caret,query,commands(description,error,delete),' +
    'suggestions(option,description,prefix,suffix,completionStart,completionEnd,caret),' +
    'styleRanges(start,length,style)';
  /// <summary>Feld mit den Issues des Befehls.</summary>
  cIssues = 'issues';
  /// <summary>Kürzere Wörter bekommen keinen Vorschlag „Meintest du“: Bei ihnen ist fast alles ähnlich.</summary>
  cMinHintLength = 4;
  /// <summary>Mit so vielen Zeichen des falschen Worts fragt Atlas nach dem gemeinten.</summary>
  cHintStart = 2;

/// <summary>Ist AKeys nicht leer, und sind alles Kennungen von YouTrack?</summary>
function AllKeysValid(const AKeys: TArray<string>): Boolean;
var
  mKey: string;
begin
  Result := Length(AKeys) > 0;
  for mKey in AKeys do
  begin
    Result := Result and TAtlasYouTrackJson.ValidKey(Trim(mKey));
  end;
end;

/// <summary>AHtml ohne Tags und Entities, Leerraum zu einem Leerzeichen zusammengefasst. Tags entfallen ersatzlos
/// („Set &lt;b&gt;Sprint&lt;/b&gt;“), nur ein Zeilenumbruch trennt Wörter.</summary>
function PlainText(const AHtml: string): string;
var
  mBuilder: TStringBuilder;
  mText: string;
  mPos, mClose: Integer;
begin
  mText := AHtml.Replace('<br', ' <br', [rfReplaceAll, rfIgnoreCase]).Replace('&nbsp;', ' ');
  mBuilder := TStringBuilder.Create;
  try
    mPos := 0;
    while mPos < mText.Length do
    begin
      mClose := -1;
      if mText.Chars[mPos] = '<' then
      begin
        mClose := mText.IndexOf('>', mPos);
      end;
      if mClose > mPos then
      begin
        mPos := mClose;
      end
      else
      begin
        mBuilder.Append(mText.Chars[mPos]);
      end;
      Inc(mPos);
    end;
    mText := TTextEntities.Decode(mBuilder.ToString);
  finally
    mBuilder.Free;
  end;
  Result := string.Join(' ', mText.Split([' ', #9, #10, #13], TStringSplitOptions.ExcludeEmpty));
end;

/// <summary>Wort an der ersten Fehlerstelle von AAnswer; '' ohne.</summary>
function MarkedWord(const AAnswer: TAtlasQueryAnswer): string;
begin
  Result := '';
  if Length(AAnswer.Errors) > 0 then
  begin
    Result := Trim(AAnswer.Text.Substring(AAnswer.Errors[0].Start, AAnswer.Errors[0].Length));
  end;
end;

/// <summary>Wird das Wort an der ersten Fehlerstelle gerade getippt? Dann steht die Einfügemarke darin, und ein
/// Vorschlag führt es fort.</summary>
function StillTyping(const AAnswer: TAtlasQueryAnswer): Boolean;
var
  mSuggestion: TAtlasQuerySuggestion;
  mWord: string;
begin
  Result := False;
  mWord := MarkedWord(AAnswer);
  if (mWord = '') or (AAnswer.Caret <= AAnswer.Errors[0].Start) or (AAnswer.Caret > AAnswer.Errors[0].Finish) then
  begin
    Exit;
  end;
  for mSuggestion in AAnswer.Suggestions do
  begin
    Result := Result or StartsText(mWord, mSuggestion.Option);
  end;
end;

/// <summary>Meldung zur ersten Fehlerstelle von AAnswer; '' ohne.</summary>
function MarkedProblem(const AAnswer: TAtlasQueryAnswer): string;
begin
  Result := '';
  if MarkedWord(AAnswer) <> '' then
  begin
    Result := TAtlasBulkMessages.Fmt(TAtlasBulkMessageId.UnknownToYouTrack, [MarkedWord(AAnswer)]);
  end
  else if Length(AAnswer.Errors) > 0 then
  begin
    Result := TAtlasBulkMessages.Text(TAtlasBulkMessageId.Incomplete);
  end;
end;

/// <summary>Der Vorschlag aus AAnswer, der AWord am nächsten kommt; '' ohne ähnlichen.</summary>
function ClosestOption(const AWord: string; const AAnswer: TAtlasQueryAnswer): string;
var
  mOptions: TArray<string>;
  mIndex: Integer;
begin
  SetLength(mOptions, Length(AAnswer.Suggestions));
  for mIndex := 0 to High(mOptions) do
  begin
    mOptions[mIndex] := AAnswer.Suggestions[mIndex].Option;
  end;
  Result := TTextFuzzy.Closest(AWord, mOptions);
end;

/// <summary>Warum der Teilbefehl APart mit der Wirkung AEffect nicht gilt; '' = er gilt.</summary>
function PartProblem(APart: TJSONObject; const AEffect: string): string;
begin
  Result := '';
  if TJsonRead.Flag(APart, 'error') then
  begin
    Result := AEffect;
    if Result = '' then
    begin
      Result := TAtlasBulkMessages.Text(TAtlasBulkMessageId.Incomplete);
    end;
  end;
end;

/// <summary>Trägt Wirkungen und den Grund, aus dem der Befehl nicht gilt, aus den Teilbefehlen AParts in ACheck
/// ein. Löschen geht allen anderen Gründen vor.</summary>
procedure ReadParts(const AParts: TArray<TJSONObject>; var ACheck: TAtlasCommandCheck);
var
  mPart: TJSONObject;
  mEffect: string;
  mDeletes, mUnnamed: Boolean;
begin
  mDeletes := False;
  mUnnamed := False;
  if StillTyping(ACheck.Answer) then
  begin
    ACheck.Problem := TAtlasBulkMessages.Text(TAtlasBulkMessageId.Incomplete);
  end;
  for mPart in AParts do
  begin
    mDeletes := mDeletes or TJsonRead.Flag(mPart, 'delete');
    mEffect := PlainText(TJsonRead.Text(mPart, 'description'));
    if ACheck.Problem = '' then
    begin
      ACheck.Problem := PartProblem(mPart, mEffect);
    end;
    mUnnamed := mUnnamed or (mEffect = '');
    if mEffect <> '' then
    begin
      ACheck.Effects := ACheck.Effects + [mEffect];
    end;
  end;
  if mUnnamed then
  begin
    // Die Antwort nennt den Text des Teils nicht; deshalb einmal der ganze Befehl, damit keine Wirkung fehlt.
    ACheck.Effects := ACheck.Effects + [TAtlasBulkMessages.Fmt(TAtlasBulkMessageId.UnnamedEffect,
      [Trim(ACheck.Answer.Text)])];
  end;
  if ACheck.Problem = '' then
  begin
    ACheck.Problem := MarkedProblem(ACheck.Answer);
  end;
  if mDeletes then
  begin
    ACheck.Problem := TAtlasBulkMessages.Text(TAtlasBulkMessageId.Deletes);
  end;
  ACheck.Valid := (Length(AParts) > 0) and (ACheck.Problem = '') and (Trim(ACheck.Answer.Text) <> '');
end;

/// <summary>Text von YouTrack zur abgelehnten Prüfung AResult; '', wenn er dem Benutzer nicht hilft: bei fehlendem
/// Zugang und bei einem gestörten Server.</summary>
function RefusalText(const AResult: TAtlasTrackerWriteResult): string;
begin
  Result := '';
  if AResult.Error in [TAtlasCiFetchError.NotFound, TAtlasCiFetchError.Invalid] then
  begin
    Result := AResult.Message;
  end;
end;

/// <summary>Fragt zu ACommand mit Einfügemarke ACaret; AText ist die Antwort.</summary>
function Ask(const ACall: TAtlasTrackerCall; const AKeys: TArray<string>; const ACommand: string; ACaret: Integer;
  out AText: string): TAtlasTrackerWriteResult;
begin
  Result := TAtlasYouTrackApi.PostText(ACall, TAtlasYouTrackCommands.AssistUrl(ACall.Target),
    TAtlasYouTrackCommands.AssistBody(AKeys, ACommand, ACaret), AText);
end;

/// <summary>Hängt an die Meldung von ACheck das Wort an, das wohl gemeint war. Kennt die Antwort keines, fragt
/// Atlas einmal mit den ersten Zeichen des falschen Worts nach; scheitert das, bleibt die Meldung.</summary>
procedure AddHint(const ACall: TAtlasTrackerCall; const AKeys: TArray<string>; var ACheck: TAtlasCommandCheck);
var
  mWord, mMeant, mStart, mText: string;
  mAnswer: TAtlasQueryAnswer;
begin
  mWord := MarkedWord(ACheck.Answer);
  if (Length(mWord) < cMinHintLength) or StillTyping(ACheck.Answer) then
  begin
    Exit;
  end;
  mMeant := ClosestOption(mWord, ACheck.Answer);
  if (mMeant = '') and (ACall.TimeoutMs > 0) then
  begin
    mStart := Copy(ACheck.Answer.Text, 1, ACheck.Answer.Errors[0].Start + cHintStart);
    if Ask(ACall, AKeys, mStart, Length(mStart), mText).Succeeded and
      TAtlasYouTrackQueryAssist.Parse(mText, mStart, Length(mStart), 0, mAnswer) then
    begin
      mMeant := ClosestOption(mWord, mAnswer);
    end;
  end;
  if mMeant <> '' then
  begin
    ACheck.Problem := ACheck.Problem + ' ' + TAtlasBulkMessages.Fmt(TAtlasBulkMessageId.DidYouMean, [mMeant]);
  end;
end;

{ TAtlasYouTrackCommands }

class function TAtlasYouTrackCommands.AssistUrl(const ATarget: TAtlasTrackerTarget): string;
begin
  Result := '';
  if ATarget.Server <> '' then
  begin
    Result := ATarget.Url + '/api/commands/assist?fields=' + TTextUris.PercentEncode(cFields);
  end;
end;

class function TAtlasYouTrackCommands.AssistBody(const AKeys: TArray<string>; const ACommand: string;
  ACaret: Integer): string;
var
  mObject, mIssue: TJSONObject;
  mIssues: TJSONArray;
  mKey: string;
begin
  mObject := TJSONObject.Create;
  mObject.AddPair('query', ACommand);
  mObject.AddPair('caret', TJSONNumber.Create(ACaret));
  mIssues := TJSONArray.Create;
  mObject.AddPair(cIssues, mIssues);
  for mKey in AKeys do
  begin
    mIssue := TJSONObject.Create;
    mIssues.AddElement(mIssue);
    mIssue.AddPair('idReadable', Trim(mKey));
  end;
  Result := TJsonBuild.TextAndFree(mObject);
end;

class function TAtlasYouTrackCommands.Parse(const AJson, ACommand: string; ACaret: Integer;
  out ACheck: TAtlasCommandCheck): Boolean;
var
  mRoot: TJSONObject;
begin
  ACheck := TAtlasCommandCheck.None(ACommand, ACaret);
  Result := TAtlasYouTrackQueryAssist.Parse(AJson, ACommand, ACaret, 0, ACheck.Answer);
  if not Result then
  begin
    Exit;
  end;
  mRoot := TJsonRead.ParseObjectOrEmpty(AJson);
  try
    ReadParts(TJsonRead.Objects(mRoot, 'commands'), ACheck);
  finally
    mRoot.Free;
  end;
  if not ACheck.Valid then
  begin
    ACheck.Effects := nil;
    if Trim(ACommand) = '' then
    begin
      ACheck.Problem := '';
    end
    else if ACheck.Problem = '' then
    begin
      ACheck.Problem := TAtlasBulkMessages.Text(TAtlasBulkMessageId.Incomplete);
    end;
  end;
end;

class function TAtlasYouTrackCommands.Check(const ACall: TAtlasTrackerCall; const AKeys: TArray<string>;
  const ACommand: string; ACaret: Integer; out ACheck: TAtlasCommandCheck; out AError: TAtlasCiFetchError): Boolean;
var
  mAsked: TAtlasTrackerWriteResult;
  mWatch: TStopwatch;
  mRest: TAtlasTrackerCall;
  mCaret: Integer;
  mText: string;
begin
  ACheck := TAtlasCommandCheck.None(ACommand, ACaret);
  AError := TAtlasCiFetchError.NotConfigured;
  Result := False;
  if not AllKeysValid(AKeys) then
  begin
    Exit;
  end;
  mCaret := EnsureRange(ACaret, 0, Length(ACommand));
  mWatch := TStopwatch.StartNew;
  mAsked := Ask(ACall, AKeys, ACommand, mCaret, mText);
  AError := mAsked.Error;
  if not mAsked.Succeeded then
  begin
    ACheck.Problem := RefusalText(mAsked);
    Exit;
  end;
  Result := Parse(mText, ACommand, mCaret, ACheck);
  if not Result then
  begin
    AError := TAtlasCiFetchError.Invalid;
    Exit;
  end;
  mRest := ACall;
  mRest.TimeoutMs := TAtlasYouTrackApi.Rest(mWatch, ACall.TimeoutMs);
  AddHint(mRest, AKeys, ACheck);
end;

class function TAtlasYouTrackCommands.Run(const ACall: TAtlasTrackerCall; const AKey,
  ACommand: string): TAtlasBulkItem;
var
  mIgnored: string;
begin
  if (ACall.Target.Server = '') or not TAtlasYouTrackJson.ValidKey(Trim(AKey)) or (Trim(ACommand) = '') then
  begin
    Exit(TAtlasBulkItem.Unsent(AKey, TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NotConfigured, 0, '')));
  end;
  Result := TAtlasBulkItem.Sent(AKey, TAtlasYouTrackApi.PostText(ACall, ACall.Target.Url + '/api/commands',
    TAtlasYouTrackBodies.CommandJson(AKey, ACommand, ''), mIgnored));
end;

end.
