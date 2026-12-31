/// <summary>Liste „Offene Issues zu dieser Unit“: Titel, Issues und ihre Stellen als Text.</summary>
/// <remarks>
/// Was der Befehl Atlas.IssueMentions und „Anzeigen“ in der Leiste zeigen (#2139),
/// ohne IDE. Gleiche Stellen eines Issues stehen einmal; eine genannte Zeile kann
/// seit dem Issue verschoben sein, deshalb steht ihr Stand (Commit) dabei, wenn das
/// Issue ihn nennt.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.MentionList;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Mentions;

type
  /// <summary>Baut die Liste und findet die Zeile zu einer Stelle.</summary>
  TAtlasMentionLists = class
  public
    /// <summary>Liste zu AUnitName aus ABook (nil = noch keins), Stand in Ortszeit; AExpects: Issues oder Zuordnung
    /// kommen noch, eine leere Liste wartet dann; AError: Grund der letzten gescheiterten Abfrage.</summary>
    class function ListOf(const ABook: IAtlasMentionBook; const AUnitName: string; AExpects: Boolean;
      AError: TAtlasCiFetchError): TAtlasMentionList; static;
    /// <summary>Text der Stelle AMention.</summary>
    class function PlaceText(const AMention: TAtlasIssueMention): string; static;
    /// <summary>Zeile (ab 1) in AText zu AMention: Kopf der Klasse oder Methode, sonst die genannte Zeile, höchstens
    /// die letzte.</summary>
    class function LineOf(const AText: string; const AMention: TAtlasIssueMention): Integer; static;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  System.Math,
  Atlas.Text.Lines,
  Atlas.IDE.Tracker.Issues.Internals.MentionHeads,
  Atlas.IDE.Tracker.Issues.Internals.Texts;

const
  /// <summary>So viele Zeichen eines Commits stehen in der Liste.</summary>
  cShortCommit = 7;

/// <summary>Titel der Liste mit ACount Issues; ABook ist nil, solange noch nie Issues ankamen.</summary>
function TitleOf(const ABook: IAtlasMentionBook; const AUnitName: string; ACount: Integer;
  AError: TAtlasCiFetchError): string;
var
  mReason, mWhen: string;
begin
  mReason := TAtlasIssueMessages.FetchError(AError, AUnitName);
  if ABook = nil then
  begin
    Exit(TAtlasMentionMessages.Fmt(TAtlasMentionMessageId.Failed, [AUnitName, mReason]));
  end;
  mWhen := FormatDateTime('dd.mm.yyyy hh:nn', TTimeZone.Local.ToLocalTime(ABook.Fetched), TFormatSettings.Invariant);
  if ACount = 0 then
  begin
    Result := TAtlasMentionMessages.Fmt(TAtlasMentionMessageId.None, [AUnitName, mWhen]);
  end
  else
  begin
    Result := TAtlasMentionMessages.Fmt(TAtlasMentionMessageId.Found, [AUnitName, ACount, mWhen]);
  end;
  if AError <> TAtlasCiFetchError.None then
  begin
    Result := TAtlasMentionMessages.Fmt(TAtlasMentionMessageId.StaleReason, [Result, mReason]);
  end;
end;

/// <summary>Stellen AMentions mit Text, jeder Text einmal.</summary>
function PlacesOf(const AMentions: TArray<TAtlasIssueMention>): TArray<TAtlasMentionPlace>;
var
  mMention: TAtlasIssueMention;
  mPlace, mKnown: TAtlasMentionPlace;
  mNew: Boolean;
begin
  Result := nil;
  for mMention in AMentions do
  begin
    mPlace.Mention := mMention;
    mPlace.Text := TAtlasMentionLists.PlaceText(mMention);
    mNew := True;
    for mKnown in Result do
    begin
      mNew := mNew and (mKnown.Text <> mPlace.Text);
    end;
    if mNew then
    begin
      Result := Result + [mPlace];
    end;
  end;
end;

{ TAtlasMentionLists }

class function TAtlasMentionLists.ListOf(const ABook: IAtlasMentionBook; const AUnitName: string; AExpects: Boolean;
  AError: TAtlasCiFetchError): TAtlasMentionList;
var
  mKeys: TArray<string>;
  mIndex: Integer;
begin
  mKeys := nil;
  if ABook <> nil then
  begin
    mKeys := ABook.KeysOf(AUnitName);
  end;
  Result.Rows := nil;
  Result.Waiting := AExpects and (Length(mKeys) = 0);
  if Result.Waiting then
  begin
    Result.Title := TAtlasMentionMessages.Fmt(TAtlasMentionMessageId.Waiting, [AUnitName]);
    Exit;
  end;
  Result.Title := TitleOf(ABook, AUnitName, Length(mKeys), AError);
  SetLength(Result.Rows, Length(mKeys));
  for mIndex := 0 to High(mKeys) do
  begin
    Result.Rows[mIndex].Key := mKeys[mIndex];
    Result.Rows[mIndex].Text := Trim(mKeys[mIndex] + ' ' + ABook.TitleOf(mKeys[mIndex]));
    Result.Rows[mIndex].Places := PlacesOf(ABook.PlacesOf(AUnitName, mKeys[mIndex]));
  end;
end;

class function TAtlasMentionLists.PlaceText(const AMention: TAtlasIssueMention): string;
begin
  Result := AMention.Symbol;
  if Result = '' then
  begin
    if AMention.Line = 0 then
    begin
      Result := TAtlasMentionMessages.Fmt(TAtlasMentionMessageId.PlaceUnit, []);
    end
    else if AMention.LineTo > AMention.Line then
    begin
      Result := TAtlasMentionMessages.Fmt(TAtlasMentionMessageId.PlaceLines, [AMention.Line, AMention.LineTo]);
    end
    else
    begin
      Result := TAtlasMentionMessages.Fmt(TAtlasMentionMessageId.PlaceLine, [AMention.Line]);
    end;
  end;
  if AMention.Commit <> '' then
  begin
    Result := TAtlasMentionMessages.Fmt(TAtlasMentionMessageId.PlaceAt,
      [Result, Copy(AMention.Commit, 1, cShortCommit)]);
  end;
end;

class function TAtlasMentionLists.LineOf(const AText: string; const AMention: TAtlasIssueMention): Integer;
begin
  Result := 0;
  if AMention.Symbol <> '' then
  begin
    Result := TAtlasMentionHeads.LineOf(AText, AMention.Symbol);
  end;
  if Result = 0 then
  begin
    Result := EnsureRange(AMention.Line, 1, Max(1, Length(TTextLines.SplitLines(AText))));
  end;
end;

end.
