/// <summary>Zeilen des Reiters „Verlauf“: Texte und Filter, ohne VCL.</summary>
/// <remarks>
/// Aus den Änderungen eines Issues (#2451) werden Zeilen für das Fenster „Atlas-Issue“:
///   State: Offen → Fertig
///   Labels: → bug, ui
///   Beschreibung geändert                   (die Texte selbst wären zu lang)
///   Kommentar gelöscht: Passt.              (alter Wert durchgestrichen)
/// Namen von Feldern und Beziehungen kommen vom Tracker, alle anderen Bezeichnungen aus
/// TAtlasIssueHistoryMessages.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.HistoryText;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.History;

type
  /// <summary>Baut die Zeilen des Reiters „Verlauf“.</summary>
  TAtlasIssueHistoryText = class
  public const
    /// <summary>Höchstlänge des alten und des neuen Werts einer Zeile.</summary>
    cMaxText = 200;
  public
    /// <summary>Zeilen zu AItems in gleicher Reihenfolge; AOnlyFields: nur Änderungen an Feldern samt Labels,
    /// Zuständigkeit, Meilenstein, Sprint, Schließen und Wiederöffnen.</summary>
    class function Rows(const AItems: TArray<TAtlasIssueActivity>;
      AOnlyFields: Boolean): TArray<TAtlasIssueActivityRow>; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Internals.Texts;

const
  /// <summary>Arten, die der Filter „nur Felder“ behält.</summary>
  cFieldKinds = [TAtlasIssueActivityKind.Field, TAtlasIssueActivityKind.LabelName, TAtlasIssueActivityKind.Assignee,
    TAtlasIssueActivityKind.Milestone, TAtlasIssueActivityKind.Closed, TAtlasIssueActivityKind.Reopened,
    TAtlasIssueActivityKind.Sprint];
  /// <summary>Bezeichnung je Art, wenn der Tracker keinen Namen liefert.</summary>
  cKindTexts: array[TAtlasIssueActivityKind] of TAtlasIssueHistoryMessageId = (TAtlasIssueHistoryMessageId.Field,
    TAtlasIssueHistoryMessageId.Labels, TAtlasIssueHistoryMessageId.Assignee, TAtlasIssueHistoryMessageId.Milestone,
    TAtlasIssueHistoryMessageId.Closed, TAtlasIssueHistoryMessageId.Reopened, TAtlasIssueHistoryMessageId.Link,
    TAtlasIssueHistoryMessageId.MentionedIn, TAtlasIssueHistoryMessageId.Attachment,
    TAtlasIssueHistoryMessageId.Sprint, TAtlasIssueHistoryMessageId.Title,
    TAtlasIssueHistoryMessageId.DescriptionChanged, TAtlasIssueHistoryMessageId.Comment);

/// <summary>Werte einzeilig und mit Komma verbunden, höchstens cMaxText Zeichen; leere Werte entfallen.</summary>
function Joined(const AValues: TArray<string>): string;
var
  mValue, mLine: string;
begin
  Result := '';
  for mValue in AValues do
  begin
    mLine := string.Join(' ', mValue.Split([' ', #9, #10, #13], TStringSplitOptions.ExcludeEmpty));
    if (Result <> '') and (mLine <> '') then
    begin
      Result := Result + ', ';
    end;
    Result := Result + mLine;
  end;
  if Length(Result) > TAtlasIssueHistoryText.cMaxText then
  begin
    Result := Copy(Result, 1, TAtlasIssueHistoryText.cMaxText - 1) + '…';
  end;
end;

/// <summary>Grund des Schließens: die Gründe von GitHub übersetzt, andere wie geliefert.</summary>
function CloseReason(const AReason: string): string;
begin
  Result := AReason;
  if SameText(AReason, 'completed') then
  begin
    Result := TAtlasIssueHistoryMessages.Text(TAtlasIssueHistoryMessageId.ReasonCompleted);
  end
  else if SameText(AReason, 'not_planned') then
  begin
    Result := TAtlasIssueHistoryMessages.Text(TAtlasIssueHistoryMessageId.ReasonNotPlanned);
  end
  else if SameText(AReason, 'duplicate') then
  begin
    Result := TAtlasIssueHistoryMessages.Text(TAtlasIssueHistoryMessageId.ReasonDuplicate);
  end;
end;

/// <summary>Zeile zu einer Änderung.</summary>
function RowOf(const AItem: TAtlasIssueActivity): TAtlasIssueActivityRow;
begin
  Result := Default(TAtlasIssueActivityRow);
  Result.Time := AItem.Time;
  Result.Author := AItem.Author;
  Result.What := AItem.Field;
  if Result.What = '' then
  begin
    Result.What := TAtlasIssueHistoryMessages.Text(cKindTexts[AItem.Kind]);
  end;
  if AItem.Kind <> TAtlasIssueActivityKind.Description then
  begin
    Result.Before := Joined(AItem.Removed);
    Result.After := Joined(AItem.Added);
  end;
  if AItem.Kind = TAtlasIssueActivityKind.Closed then
  begin
    Result.After := CloseReason(Result.After);
  end
  else if (AItem.Kind = TAtlasIssueActivityKind.Comment) and (Length(AItem.Added) = 0) and
    (Length(AItem.Removed) > 0) then
  begin
    Result.What := TAtlasIssueHistoryMessages.Text(TAtlasIssueHistoryMessageId.CommentDeleted);
  end;
end;

{ TAtlasIssueHistoryText }

class function TAtlasIssueHistoryText.Rows(const AItems: TArray<TAtlasIssueActivity>;
  AOnlyFields: Boolean): TArray<TAtlasIssueActivityRow>;
var
  mItem: TAtlasIssueActivity;
  mCount: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AItems));
  mCount := 0;
  for mItem in AItems do
  begin
    if not AOnlyFields or (mItem.Kind in cFieldKinds) then
    begin
      Result[mCount] := RowOf(mItem);
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

end.
