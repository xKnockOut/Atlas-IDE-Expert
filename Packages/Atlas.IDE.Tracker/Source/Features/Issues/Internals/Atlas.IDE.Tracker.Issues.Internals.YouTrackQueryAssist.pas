/// <summary>Vorschläge und Fehlerstellen zu einer Abfrage von YouTrack holen (#2438).</summary>
/// <remarks>
/// POST &lt;url&gt;/api/search/assist mit {"query": …, "caret": …} liefert
/// Vorschläge samt der Stelle, die sie ersetzen, und styleRanges; der Stil
/// „error“ kennzeichnet, was YouTrack nicht versteht. YouTrack antwortet in
/// der Sprache seiner Oberfläche.
/// Gesendet wird der Text wie bei der Abfrage selbst, also mit "project: …"
/// davor, wenn er kein Projekt nennt: So schlägt YouTrack nur Werte vor, die es
/// im Projekt gibt. Das Feld „folders“ der Schnittstelle verlangt dafür die
/// interne Kennung des Projekts, die Atlas nicht kennt. Alle Stellen der
/// Antwort werden um das Vorangestellte verschoben.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.YouTrackQueryAssist;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist;

type
  /// <summary>Hilfe beim Tippen von Abfragen eines YouTrack-Servers.</summary>
  TAtlasYouTrackQueryAssist = class
  public
    /// <summary>Adresse der Hilfe; '' ohne Server.</summary>
    class function AssistUrl(const ATarget: TAtlasTrackerTarget): string; static;
    /// <summary>Was vor AText gesendet wird: "project: … " oder ''.</summary>
    class function Lead(const ATarget: TAtlasTrackerTarget; const AText: string): string; static;
    /// <summary>Liest die Antwort AJson zu AText mit Einfügemarke ACaret; ALead Zeichen gehen den Stellen voran.
    /// Unvollständige Einträge und Stellen außerhalb von AText entfallen. False, wenn AJson kein Objekt ist.
    /// </summary>
    class function Parse(const AJson, AText: string; ACaret, ALead: Integer; out AAnswer: TAtlasQueryAnswer): Boolean;
      static;
    /// <summary>Siehe IAtlasTrackerQueryAssist.AssistQuery.</summary>
    class function Ask(const ACall: TAtlasTrackerCall; const AText: string; ACaret: Integer;
      out AAnswer: TAtlasQueryAnswer; out AError: TAtlasCiFetchError): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Math,
  Atlas.Text.Json,
  Atlas.Text.Uris,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackApi,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackQueryText;

const
  /// <summary>Felder der Antwort.</summary>
  cFields = 'caret,query,suggestions(option,description,prefix,suffix,completionStart,completionEnd,caret),' +
    'styleRanges(start,length,style)';
  /// <summary>Stil der Stellen, die YouTrack nicht versteht.</summary>
  cErrorStyle = 'error';
  /// <summary>Höchstens so viele Vorschläge zeigt eine Liste.</summary>
  cMaxSuggestions = 50;

/// <summary>Ein Vorschlag aus AItem, um ALead Zeichen verschoben; False ohne Wort oder außerhalb des Textes.
/// </summary>
function ReadSuggestion(AItem: TJSONObject; const AText: string; ACaret, ALead: Integer;
  out ASuggestion: TAtlasQuerySuggestion): Boolean;
var
  mStart, mEnd, mCaret: Integer;
begin
  // Ohne Stelle wird an der Einfügemarke ergänzt.
  mStart := TJsonRead.IntOr(AItem, 'completionStart', ACaret + ALead) - ALead;
  mEnd := TJsonRead.IntOr(AItem, 'completionEnd', ACaret + ALead) - ALead;
  ASuggestion := TAtlasQuerySuggestion.Create(TJsonRead.Text(AItem, 'option'), TJsonRead.Text(AItem, 'description'),
    TAtlasQueryRange.Create(mStart, mEnd - mStart));
  ASuggestion.Prefix := TJsonRead.Text(AItem, 'prefix');
  ASuggestion.Suffix := TJsonRead.Text(AItem, 'suffix');
  mCaret := TJsonRead.IntOr(AItem, 'caret', -1);
  if mCaret >= ALead then
  begin
    ASuggestion.Caret := mCaret - ALead;
  end;
  Result := (ASuggestion.Option <> '') and (mStart >= 0) and (mEnd >= mStart) and (mEnd <= Length(AText));
end;

/// <summary>Fehlerstelle aus AItem, um ALead Zeichen verschoben und auf den Text beschränkt; False bei anderem
/// Stil oder ohne Zeichen im Text.</summary>
function ReadError(AItem: TJSONObject; const AText: string; ALead: Integer; out ARange: TAtlasQueryRange): Boolean;
var
  mStart, mEnd: Integer;
begin
  mStart := TJsonRead.IntOr(AItem, 'start', -1);
  mEnd := mStart + TJsonRead.Int(AItem, 'length') - ALead;
  Result := (mStart >= 0) and SameText(TJsonRead.Text(AItem, 'style'), cErrorStyle);
  mStart := Max(0, mStart - ALead);
  ARange := TAtlasQueryRange.Create(mStart, Min(mEnd, Length(AText)) - mStart);
  Result := Result and (ARange.Length > 0);
end;

{ TAtlasYouTrackQueryAssist }

class function TAtlasYouTrackQueryAssist.AssistUrl(const ATarget: TAtlasTrackerTarget): string;
begin
  Result := '';
  if ATarget.Server <> '' then
  begin
    Result := ATarget.Url + '/api/search/assist?fields=' + TTextUris.PercentEncode(cFields);
  end;
end;

class function TAtlasYouTrackQueryAssist.Lead(const ATarget: TAtlasTrackerTarget; const AText: string): string;
begin
  Result := TAtlasYouTrackQueryText.ProjectPart(ATarget.Project);
  if (Result <> '') and TAtlasYouTrackQueryText.NamesProject(AText) then
  begin
    Result := '';
  end;
  if Result <> '' then
  begin
    Result := Result + ' ';
  end;
end;

class function TAtlasYouTrackQueryAssist.Parse(const AJson, AText: string; ACaret, ALead: Integer;
  out AAnswer: TAtlasQueryAnswer): Boolean;
var
  mRoot, mItem: TJSONObject;
  mSuggestion: TAtlasQuerySuggestion;
  mRange: TAtlasQueryRange;
begin
  AAnswer := TAtlasQueryAnswer.None(AText, ACaret);
  mRoot := TJsonRead.ParseObject(AJson);
  Result := mRoot <> nil;
  if not Result then
  begin
    Exit;
  end;
  try
    for mItem in TJsonRead.Objects(mRoot, 'suggestions') do
    begin
      if (Length(AAnswer.Suggestions) < cMaxSuggestions) and
        ReadSuggestion(mItem, AText, ACaret, ALead, mSuggestion) then
      begin
        AAnswer.Suggestions := AAnswer.Suggestions + [mSuggestion];
      end;
    end;
    for mItem in TJsonRead.Objects(mRoot, 'styleRanges') do
    begin
      if ReadError(mItem, AText, ALead, mRange) then
      begin
        AAnswer.Errors := AAnswer.Errors + [mRange];
      end;
    end;
  finally
    mRoot.Free;
  end;
end;

class function TAtlasYouTrackQueryAssist.Ask(const ACall: TAtlasTrackerCall; const AText: string; ACaret: Integer;
  out AAnswer: TAtlasQueryAnswer; out AError: TAtlasCiFetchError): Boolean;
var
  mLead, mBody, mText: string;
  mCaret: Integer;
  mAsked: TAtlasTrackerWriteResult;
begin
  AAnswer := TAtlasQueryAnswer.None(AText, ACaret);
  mCaret := EnsureRange(ACaret, 0, Length(AText));
  mLead := Lead(ACall.Target, AText);
  mBody := '{"query":' + TJsonText.Quote(mLead + AText) + ',"caret":' + IntToStr(Length(mLead) + mCaret) + '}';
  mAsked := TAtlasYouTrackApi.PostText(ACall, AssistUrl(ACall.Target), mBody, mText);
  AError := mAsked.Error;
  Result := mAsked.Succeeded;
  if Result and not Parse(mText, AText, mCaret, Length(mLead), AAnswer) then
  begin
    AError := TAtlasCiFetchError.Invalid;
    Result := False;
  end;
end;

end.
