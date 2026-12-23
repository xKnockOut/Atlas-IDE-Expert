/// <summary>Texte der Meldungen zu meinen Issues für die Benachrichtigungszentrale, ohne VCL.</summary>
/// <remarks>
/// Texte der Meldungen zu meinen Issues (#1271) für die
/// Benachrichtigungszentrale, ohne VCL:
///   ATL-123: neuer Kommentar von Anna Muster
///   ATL-123: 3 neue Kommentare (Anna Muster, Ben) · Zustand → Fertig
///   ATL-123 dir zugewiesen · neuer Kommentar von Ben
///   #812 geändert
///   4 weitere Issues geändert
///   ATL-301: Anna Muster hat dich erwähnt                         (#2461)
///   ATL-2052 ist wieder offen: „Die Lesezeichen fehlen.“ (Jana)   (#2127)
///   ATL-2052 ist wieder offen · Zustand → In Bearbeitung          (#2127)
/// Text der Meldung ist der Titel des Issues, bei einer Erwähnung der Kommentar
/// („@anna kannst du …“), im Verlauf (#3743) der Titel mit Zitat:
///   Lesezeichen fehlen · „Tritt auch in der 32-Bit-IDE auf.“
/// Dazu die Person, deren Bild an der Meldung steht.
/// Fehler nennen den Server, nie das Token.</remarks>
unit Atlas.IDE.Tracker.Issues.NoticeText;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Notify,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues;

type
  TAtlasTrackerNoticeText = class
  public const
    /// <summary>Trenner zwischen den Teilen einer Meldung.</summary>
    cSeparator = ' · ';
    /// <summary>So lang ist das Zitat eines Kommentars höchstens.</summary>
    cMaxQuote = 200;
  public
    /// <summary>Titel der Meldung zu einem Issue: Kennung und was neu ist (Zuweisung, Kommentare, Zustand).
    /// </summary>
    class function Title(const ANotice: TAtlasTrackerNotice): string; static;
    /// <summary>Wer die Meldung ausgelöst hat; leer, wenn ihre Änderungen von mehreren oder von Unbekannten stammen.
    /// </summary>
    class function Person(const ANotice: TAtlasTrackerNotice): TAtlasTrackerUser; static;
    /// <summary>Text der Meldung: bei einer Erwähnung (#2461) der erwähnende Text in Anführungszeichen, sonst der
    /// Titel des Issues.</summary>
    class function Body(const ANotice: TAtlasTrackerNotice): string; static;
    /// <summary>Titel der Meldung „wieder offen“ (#2127): mit dem neuesten Kommentar als Grund, sonst mit dem
    /// neuen Zustand.</summary>
    class function ReopenedTitle(const AReopen: TAtlasTrackerReopen): string; static;
    /// <summary>Zustand zur Anzeige: GitHub "open"/"closed" übersetzt, sonst wie vom Tracker.</summary>
    class function StateText(const AState: string): string; static;
    /// <summary>Sammelmeldung „n weitere Issues geändert“.</summary>
    class function MoreTitle(ACount: Integer): string; static;
    /// <summary>Titel der Fehlermeldung: Token abgelehnt, nicht erreichbar, Abfrage abgelehnt (400), Antwort nicht
    /// lesbar (200 ohne JSON) oder unerwartete Antwort von AServer, mit dem HTTP-Status AStatus (0 = ohne Antwort).
    /// </summary>
    class function ErrorTitle(AError: TAtlasCiFetchError; AStatus: Integer; const AServer: string): string; static;
    /// <summary>Text der Fehlermeldung: AMessage des Trackers (falls vorhanden) und wie Atlas weiter fragt.
    /// </summary>
    class function ErrorText(const AMessage: string): string; static;
    /// <summary>Text der Meldung im Verlauf: Titel des Issues, dahinter der neueste Kommentar als Zitat. Ohne Zitat,
    /// wenn schon der Titel der Meldung zitiert (AReopen mit Kommentar).</summary>
    class function HistoryText(const ANotice: TAtlasTrackerNotice; const AReopen: TAtlasTrackerReopen): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Lines,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Texts;

/// <summary>„Anna hat dich erwähnt“, ohne bekannten Urheber „du wurdest erwähnt“.</summary>
function MentionText(const ANotice: TAtlasTrackerNotice): string;
begin
  if ANotice.LastCommentBy = '' then
  begin
    Result := TAtlasMyIssuesMessages.Text(TAtlasMyIssuesMessageId.IssueNotifyMentionPlain);
  end
  else
  begin
    Result := TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.IssueNotifyMention, [ANotice.LastCommentBy]);
  end;
end;

{ TAtlasTrackerNoticeText }

class function TAtlasTrackerNoticeText.Body(const ANotice: TAtlasTrackerNotice): string;
begin
  Result := ANotice.Title;
  if ANotice.Mention and (ANotice.LastComment <> '') then
  begin
    Result := TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.IssueNotifyQuote, [ANotice.LastComment]);
  end;
end;

class function TAtlasTrackerNoticeText.Title(const ANotice: TAtlasTrackerNotice): string;
var
  mParts: TArray<string>;
  mPlain: Boolean;
begin
  mParts := nil;
  if ANotice.Mention then
  begin
    mParts := [MentionText(ANotice)];
  end;
  if ANotice.AssignedToMe then
  begin
    mParts := mParts + [TAtlasMyIssuesMessages.Text(TAtlasMyIssuesMessageId.IssueNotifyAssignedMe)];
  end
  else if ANotice.AssignedTo <> '' then
  begin
    mParts := mParts + [TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.IssueNotifyAssignedOther,
      [ANotice.AssignedTo])];
  end;
  if ANotice.Comments = 1 then
  begin
    mParts := mParts + [TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.IssueNotifyComment, [string.Join(', ',
      ANotice.CommentAuthors)])];
  end
  else if ANotice.Comments > 1 then
  begin
    mParts := mParts + [TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.IssueNotifyComments, [ANotice.Comments,
      string.Join(', ', ANotice.CommentAuthors)])];
  end;
  if ANotice.State <> '' then
  begin
    mParts := mParts + [TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.IssueNotifyState, 
      [StateText(ANotice.State)])];
  end;
  // „ATL-123 dir zugewiesen“, „ATL-123 geändert“ lesen sich ohne Doppelpunkt.
  mPlain := ANotice.AssignedToMe;
  if Length(mParts) = 0 then
  begin
    mParts := [TAtlasMyIssuesMessages.Text(TAtlasMyIssuesMessageId.IssueNotifyChanged)];
    mPlain := True;
  end;
  if mPlain then
  begin
    Result := ANotice.Key + ' ' + string.Join(cSeparator, mParts);
  end
  else
  begin
    Result := ANotice.Key + ': ' + string.Join(cSeparator, mParts);
  end;
end;

class function TAtlasTrackerNoticeText.Person(const ANotice: TAtlasTrackerNotice): TAtlasTrackerUser;
begin
  Result := Default(TAtlasTrackerUser);
  if (Length(ANotice.Authors) = 1) and (ANotice.Authors[0].Login <> '') then
  begin
    Result := ANotice.Authors[0];
  end;
end;

class function TAtlasTrackerNoticeText.ReopenedTitle(const AReopen: TAtlasTrackerReopen): string;
begin
  if AReopen.Comment <> '' then
  begin
    Result := TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.IssueReopenedNotice, [AReopen.Key, AReopen.Comment,
      AReopen.CommentBy]);
  end
  else
  begin
    Result := TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.IssueReopenedNoticePlain, [AReopen.Key,
      StateText(AReopen.State)]);
  end;
end;

class function TAtlasTrackerNoticeText.StateText(const AState: string): string;
begin
  if SameText(AState, 'open') then
  begin
    Result := TAtlasMyIssuesMessages.Text(TAtlasMyIssuesMessageId.IssueNotifyStateOpen);
  end
  else if SameText(AState, 'closed') then
  begin
    Result := TAtlasMyIssuesMessages.Text(TAtlasMyIssuesMessageId.IssueNotifyStateClosed);
  end
  else
  begin
    Result := AState;
  end;
end;

class function TAtlasTrackerNoticeText.MoreTitle(ACount: Integer): string;
begin
  Result := TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.IssueNotifyMore, [ACount]);
end;

class function TAtlasTrackerNoticeText.ErrorTitle(AError: TAtlasCiFetchError; AStatus: Integer;
  const AServer: string): string;
begin
  case AError of
    TAtlasCiFetchError.Unauthorized:
      Result := TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.IssueNotifyErrorToken, [AServer]);
    TAtlasCiFetchError.Network, TAtlasCiFetchError.Timeout:
      Result := TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.IssueNotifyErrorNetwork, [AServer]);
  else
    if AStatus = TAtlasHttpStatus.cBadRequest then
    begin
      Result := TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.IssueNotifyErrorQuery, [AServer, AStatus]);
    end
    else if AStatus = TAtlasHttpStatus.cOk then
    begin
      Result := TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.IssueNotifyErrorUnreadable, [AServer]);
    end
    else if AStatus <> 0 then
    begin
      Result := TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.IssueNotifyErrorStatus, [AServer, AStatus]);
    end
    else
    begin
      Result := TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.IssueNotifyErrorOther, [AServer]);
    end;
  end;
end;

class function TAtlasTrackerNoticeText.ErrorText(const AMessage: string): string;
begin
  Result := TAtlasMyIssuesMessages.Text(TAtlasMyIssuesMessageId.IssueNotifyErrorText);
  if Trim(AMessage) <> '' then
  begin
    Result := TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.IssueNotifyErrorReason, [Trim(AMessage)])
      + sLineBreak + Result;
  end;
end;

class function TAtlasTrackerNoticeText.HistoryText(const ANotice: TAtlasTrackerNotice;
  const AReopen: TAtlasTrackerReopen): string;
var
  mQuote: string;
begin
  Result := ANotice.Title;
  mQuote := TTextLines.ShortLine(ANotice.LastComment, cMaxQuote);
  if (mQuote = '') or (AReopen.Comment <> '') then
  begin
    Exit;
  end;
  mQuote := TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.IssueNotifyQuote, [mQuote]);
  if Result <> '' then
  begin
    Result := Result + cSeparator;
  end;
  Result := Result + mQuote;
end;

end.
