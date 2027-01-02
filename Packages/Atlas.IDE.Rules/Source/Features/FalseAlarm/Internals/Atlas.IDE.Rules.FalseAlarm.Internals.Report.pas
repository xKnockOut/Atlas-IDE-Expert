/// <summary>„Fehlalarm melden …“ ohne VCL und Open Tools API: Anfrage an den Server, Antwort und Text des
/// Issues.</summary>
/// <remarks>
/// „Fehlalarm melden …“ (#2604), ohne VCL und Open Tools API: Anfrage an den Server, Antwort lesen und der Text des
/// Issues.
/// - Anfrage: Argumente für atlas.server.minimalCase ([{"file", "rule", "line", "character", "neutralize"}]); der
///   Server baut den Fall aus dem Text des Editors und schreibt nichts.
/// - Antwort: der verkleinerte Fall, ob die Regel in ihm noch anschlägt und was mit ihm geschah.
/// - Issue-Text (Markdown): Regel, Meldung, Fall in einem Codeblock, Begründung des Nutzers. Ohne ersetzte Namen
///   steht auch die Routine drin; mit ersetzten Namen nie, denn der Server nennt sie aus der ungekürzten Unit.
/// - Adresse der Issue-Seite: reportUrl mit title und body; ist sie zu lang für einen Browser, trägt body nur die
///   Kurzfassung, der volle Text liegt dann in der Zwischenablage. Reicht auch das nicht, endet die Begründung in der
///   Adresse mit „…“ und demselben Hinweis.
/// Nichts davon sendet etwas; Anzeige, Zwischenablage, Datei und Browser sind Sache des Dialogs.</remarks>
unit Atlas.IDE.Rules.FalseAlarm.Internals.Report;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Rules.FalseAlarm.Contract;

type
  TAtlasFalseAlarmReport = class
  public const
    cCommand = 'atlas.server.minimalCase';
    /// <summary>Längste Adresse, die ein Browser sicher annimmt (Zeichen).</summary>
    cMaxUrlLength = 7000;
  private
    /// <summary>Abschnitt mit den Fakten: Regel, Meldung, Routine und Version.</summary>
    class function Facts(const ADraft: TAtlasFalseAlarmDraft): string; static;
    /// <summary>Abschnitt mit dem Fall; ohne AWithCase nur der Hinweis, dass er in der Zwischenablage liegt.</summary>
    class function CaseSection(const ADraft: TAtlasFalseAlarmDraft; AWithCase: Boolean): string; static;
    /// <summary>Abschnitt mit der Begründung; ohne Begründung ein Platzhalter.</summary>
    class function ReasonSection(const ADraft: TAtlasFalseAlarmDraft): string; static;
    /// <summary>Ganzer Text des Issues aus Fakten, Fall und Begründung.</summary>
    class function Compose(const ADraft: TAtlasFalseAlarmDraft; AWithCase: Boolean): string; static;
    /// <summary>AText in einem Codezaun, der länger ist als jede Folge von Backticks darin.</summary>
    class function Fence(const AText: string): string; static;
    /// <summary>ADraft mit den ersten ALength Zeichen der Begründung und dem Hinweis auf die Zwischenablage.</summary>
    class function Shortened(const ADraft: TAtlasFalseAlarmDraft; ALength: Integer): TAtlasFalseAlarmDraft; static;
    /// <summary>Adresse mit der Kurzfassung, deren Begründung so weit gekürzt ist, dass die Adresse passt.</summary>
    class function ShortenedUrl(const ABaseUrl: string; const ADraft: TAtlasFalseAlarmDraft): string; static;
    /// <summary>Adresse für ein neues Issue mit Titel und Text als Parameter.</summary>
    class function Join(const ABaseUrl, ATitle, ABody: string): string; static;
    /// <summary>Zeilenenden auf LF vereinheitlichen und Leerzeilen am Ende entfernen.</summary>
    class function Normalized(const AText: string): string; static;
  public
    /// <summary>Argumente der Anfrage; ALine und ACharacter zählen ab 0.</summary>
    class function ArgumentsJson(const AFileName, ARule: string; ALine, ACharacter: Integer;
      ANeutralize: Boolean): string; static;
    /// <summary>Antwort des Servers lesen; False ohne gültiges JSON-Objekt mit Text.</summary>
    class function ParseAnswer(const AAnswer: string; out ACase: TAtlasFalseAlarmCase): Boolean; static;
    /// <summary>Im Fall schlägt die Regel an: Er lässt sich als Minimalfall anbieten.</summary>
    class function HasCase(const ACase: TAtlasFalseAlarmCase): Boolean; static;
    /// <summary>Zeile über dem Fall im Dialog: Regel, Größe, Prüfungen.</summary>
    class function Summary(const ARule: string; const ACase: TAtlasFalseAlarmCase): string; static;
    /// <summary>Titel des Issues zur Regel ARule.</summary>
    class function Title(const ARule: string): string; static;
    /// <summary>Text des Issues mit Fall (Markdown).</summary>
    class function Body(const ADraft: TAtlasFalseAlarmDraft): string; static;
    /// <summary>Kurzfassung ohne Fall mit dem Hinweis, dass der volle Text in der Zwischenablage liegt.</summary>
    class function ShortBody(const ADraft: TAtlasFalseAlarmDraft): string; static;
    /// <summary>Vorschlag für den Dateinamen beim Speichern (ohne Ordner).</summary>
    class function FileName(const ARule: string): string; static;
    /// <summary>Adresse der Issue-Seite ABaseUrl mit title und body; die Kurzfassung, wenn die volle zu lang ist,
    /// notfalls mit gekürzter Begründung.</summary>
    class function IssueUrl(const ABaseUrl: string; const ADraft: TAtlasFalseAlarmDraft): string; static;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Text.Uris,
  Atlas.IDE.Rules.FalseAlarm.Internals.Texts;

const
  cMinFence = 3;
  cFenceChar = '`';
  cEllipsis = '…';
  /// <summary>Bereich der ersten Hälfte eines Ersatzpaars (UTF-16).</summary>
  cHighSurrogateFirst = $D800;
  cHighSurrogateLast = $DBFF;

{ TAtlasFalseAlarmReport }

class function TAtlasFalseAlarmReport.ArgumentsJson(const AFileName, ARule: string; ALine, ACharacter: Integer;
  ANeutralize: Boolean): string;
var
  mArguments: TJSONArray;
  mRequest: TJSONObject;
begin
  mArguments := TJSONArray.Create;
  try
    mRequest := TJSONObject.Create;
    mArguments.AddElement(mRequest);
    mRequest.AddPair('file', AFileName);
    mRequest.AddPair('rule', ARule);
    mRequest.AddPair('line', TJSONNumber.Create(ALine));
    mRequest.AddPair('character', TJSONNumber.Create(ACharacter));
    mRequest.AddPair('neutralize', TJSONBool.Create(ANeutralize));
    Result := mArguments.ToJSON;
  finally
    mArguments.Free;
  end;
end;

class function TAtlasFalseAlarmReport.ParseAnswer(const AAnswer: string; out ACase: TAtlasFalseAlarmCase): Boolean;
var
  mValue: TJSONValue;
  mObject: TJSONObject;
begin
  ACase := Default(TAtlasFalseAlarmCase);
  Result := False;
  mValue := TJSONObject.ParseJSONValue(AAnswer);
  try
    if not (mValue is TJSONObject) then
    begin
      Exit;
    end;
    mObject := TJSONObject(mValue);
    if mObject.GetValue('text') = nil then
    begin
      Exit;
    end;
    ACase.Text := mObject.GetValue<string>('text', '');
    ACase.FiresStill := mObject.GetValue<Boolean>('firesStill', False);
    ACase.Reduced := mObject.GetValue<Boolean>('reduced', False);
    ACase.Checks := mObject.GetValue<Integer>('checks', 0);
    ACase.OriginalLines := mObject.GetValue<Integer>('originalLines', 0);
    ACase.Lines := mObject.GetValue<Integer>('lines', 0);
    ACase.FindingLine := mObject.GetValue<Integer>('findingLine', 0);
    ACase.FindingMessage := mObject.GetValue<string>('findingMessage', '');
    ACase.Routine := mObject.GetValue<string>('routine', '');
    Result := True;
  finally
    mValue.Free;
  end;
end;

class function TAtlasFalseAlarmReport.HasCase(const ACase: TAtlasFalseAlarmCase): Boolean;
begin
  Result := ACase.FiresStill and (ACase.Text <> '');
end;

class function TAtlasFalseAlarmReport.Summary(const ARule: string; const ACase: TAtlasFalseAlarmCase): string;
begin
  if ACase.Reduced then
  begin
    Result := TAtlasRulesFalseAlarmStrings.Fmt(TAtlasRulesFalseAlarmTextId.SummaryReduced, [ARule, ACase.Lines,
      ACase.OriginalLines, ACase.Checks]);
  end
  else
  begin
    Result := TAtlasRulesFalseAlarmStrings.Fmt(TAtlasRulesFalseAlarmTextId.SummaryKept, [ARule,
      ACase.OriginalLines]);
  end;
end;

class function TAtlasFalseAlarmReport.Title(const ARule: string): string;
begin
  Result := TAtlasRulesFalseAlarmStrings.Fmt(TAtlasRulesFalseAlarmTextId.IssueTitle, [ARule]);
end;

/// <summary>Zeilenenden als #10, ohne Leerzeilen am Ende.</summary>
class function TAtlasFalseAlarmReport.Normalized(const AText: string): string;
begin
  Result := StringReplace(AText, #13#10, #10, [rfReplaceAll]);
  Result := StringReplace(Result, #13, #10, [rfReplaceAll]);
  while (Result <> '') and (Result[Length(Result)] = #10) do
  begin
    SetLength(Result, Length(Result) - 1);
  end;
end;

/// <summary>Zaun des Codeblocks: länger als jede Reihe von Rückstrichen im Text.</summary>
class function TAtlasFalseAlarmReport.Fence(const AText: string): string;
var
  mIndex, mRun, mLongest: Integer;
begin
  mLongest := 0;
  mRun := 0;
  for mIndex := 1 to Length(AText) do
  begin
    if AText[mIndex] = cFenceChar then
    begin
      Inc(mRun);
      if mRun > mLongest then
      begin
        mLongest := mRun;
      end;
    end
    else
    begin
      mRun := 0;
    end;
  end;
  if mLongest < cMinFence then
  begin
    mLongest := cMinFence - 1;
  end;
  Result := StringOfChar(cFenceChar, mLongest + 1);
end;

/// <summary>Kopf des Issues: Einleitung und die Angaben zur Meldung.</summary>
class function TAtlasFalseAlarmReport.Facts(const ADraft: TAtlasFalseAlarmDraft): string;
begin
  Result := TAtlasRulesFalseAlarmStrings.Fmt(TAtlasRulesFalseAlarmTextId.IssueIntro, [ADraft.Rule]) + #10#10 +
    '- **' + TAtlasRulesFalseAlarmStrings.Text(TAtlasRulesFalseAlarmTextId.IssueRule) + ':** `' + ADraft.Rule + '`' +
    #10;
  if ADraft.Found.FindingMessage <> '' then
  begin
    Result := Result + '- **' + TAtlasRulesFalseAlarmStrings.Text(TAtlasRulesFalseAlarmTextId.IssueMessage) + ':** ' +
      Normalized(ADraft.Found.FindingMessage) + #10;
  end;
  // Die Routine stammt aus der ungekürzten Unit: mit ersetzten Namen bleibt sie draußen.
  if (ADraft.Found.Routine <> '') and not ADraft.NamesReplaced then
  begin
    Result := Result + '- **' + TAtlasRulesFalseAlarmStrings.Text(TAtlasRulesFalseAlarmTextId.IssueRoutine) +
      ':** `' + ADraft.Found.Routine + '`' + #10;
  end;
  if ADraft.Version <> '' then
  begin
    Result := Result + '- **' + TAtlasRulesFalseAlarmStrings.Text(TAtlasRulesFalseAlarmTextId.IssueVersion) + ':** ' +
      ADraft.Version + #10;
  end;
end;

/// <summary>Abschnitt „Minimalfall“: der Fall im Codeblock, ohne Fall die Kurzfassung bzw. der Grund.</summary>
class function TAtlasFalseAlarmReport.CaseSection(const ADraft: TAtlasFalseAlarmDraft; AWithCase: Boolean): string;
var
  mCase, mFence: string;
begin
  Result := '## ' + TAtlasRulesFalseAlarmStrings.Text(TAtlasRulesFalseAlarmTextId.IssueCase) + #10#10;
  if ADraft.Pattern then
  begin
    Result := Result + TAtlasRulesFalseAlarmStrings.Text(TAtlasRulesFalseAlarmTextId.IssuePattern) + #10;
    Exit;
  end;
  if not AWithCase then
  begin
    Result := Result + TAtlasRulesFalseAlarmStrings.Text(TAtlasRulesFalseAlarmTextId.IssueUrlShort) + #10;
    Exit;
  end;
  if not HasCase(ADraft.Found) then
  begin
    Result := Result + TAtlasRulesFalseAlarmStrings.Text(TAtlasRulesFalseAlarmTextId.IssueNoCase) + #10;
    Exit;
  end;
  mCase := Normalized(ADraft.Found.Text);
  mFence := Fence(mCase);
  if ADraft.Found.Reduced then
  begin
    Result := Result + TAtlasRulesFalseAlarmStrings.Fmt(TAtlasRulesFalseAlarmTextId.IssueReduced,
      [ADraft.Found.Lines, ADraft.Found.OriginalLines, ADraft.Found.Checks]) + ' ';
  end;
  if ADraft.NamesReplaced then
  begin
    Result := Result + TAtlasRulesFalseAlarmStrings.Text(TAtlasRulesFalseAlarmTextId.IssueNamesReplaced);
  end
  else
  begin
    Result := Result + TAtlasRulesFalseAlarmStrings.Text(TAtlasRulesFalseAlarmTextId.IssueNamesKept);
  end;
  Result := Result + #10#10 + mFence + 'pascal' + #10 + mCase + #10 + mFence + #10;
end;

/// <summary>Abschnitt „Warum ist das ein Fehlalarm?“ mit dem Text des Nutzers.</summary>
class function TAtlasFalseAlarmReport.ReasonSection(const ADraft: TAtlasFalseAlarmDraft): string;
var
  mReason: string;
begin
  mReason := Trim(Normalized(ADraft.Reason));
  if mReason = '' then
  begin
    mReason := TAtlasRulesFalseAlarmStrings.Text(TAtlasRulesFalseAlarmTextId.IssueNoReason);
  end;
  Result := '## ' + TAtlasRulesFalseAlarmStrings.Text(TAtlasRulesFalseAlarmTextId.IssueReason) + #10#10 + mReason +
    #10;
end;

class function TAtlasFalseAlarmReport.Compose(const ADraft: TAtlasFalseAlarmDraft; AWithCase: Boolean): string;
begin
  Result := Facts(ADraft) + #10 + CaseSection(ADraft, AWithCase) + #10 + ReasonSection(ADraft);
end;

class function TAtlasFalseAlarmReport.Body(const ADraft: TAtlasFalseAlarmDraft): string;
begin
  Result := Compose(ADraft, True);
end;

class function TAtlasFalseAlarmReport.ShortBody(const ADraft: TAtlasFalseAlarmDraft): string;
begin
  Result := Compose(ADraft, False);
end;

class function TAtlasFalseAlarmReport.FileName(const ARule: string): string;
var
  mIndex: Integer;
begin
  Result := ARule;
  for mIndex := 1 to Length(Result) do
  begin
    if not CharInSet(Result[mIndex], ['a'..'z', 'A'..'Z', '0'..'9', '-', '_']) then
    begin
      Result[mIndex] := '-';
    end;
  end;
  Result := 'false-alarm-' + Result + '.md';
end;

class function TAtlasFalseAlarmReport.Join(const ABaseUrl, ATitle, ABody: string): string;
begin
  Result := ABaseUrl + IfThen(Pos('?', ABaseUrl) > 0, '&', '?') + 'title=' + TTextUris.PercentEncode(ATitle) +
    '&body=' + TTextUris.PercentEncode(ABody);
end;

class function TAtlasFalseAlarmReport.Shortened(const ADraft: TAtlasFalseAlarmDraft;
  ALength: Integer): TAtlasFalseAlarmDraft;
var
  mLength: Integer;
  mReason: string;
begin
  Result := ADraft;
  mReason := Trim(Normalized(ADraft.Reason));
  mLength := ALength;
  // Kein halbes Zeichen: Ein Ersatzpaar bleibt ganz oder fällt ganz weg.
  if (mLength > 0) and (mLength <= Length(mReason)) and (Ord(mReason[mLength]) >= cHighSurrogateFirst) and
    (Ord(mReason[mLength]) <= cHighSurrogateLast) then
  begin
    Dec(mLength);
  end;
  Result.Reason := TrimRight(Copy(mReason, 1, mLength)) + cEllipsis + #10#10 +
    TAtlasRulesFalseAlarmStrings.Text(TAtlasRulesFalseAlarmTextId.IssueUrlShort);
end;

class function TAtlasFalseAlarmReport.ShortenedUrl(const ABaseUrl: string;
  const ADraft: TAtlasFalseAlarmDraft): string;
var
  mLow, mHigh, mMiddle: Integer;
  mUrl: string;
begin
  Result := Join(ABaseUrl, Title(ADraft.Rule), ShortBody(Shortened(ADraft, 0)));
  mLow := 1;
  mHigh := Length(ADraft.Reason);
  while mLow <= mHigh do
  begin
    mMiddle := (mLow + mHigh) div 2;
    mUrl := Join(ABaseUrl, Title(ADraft.Rule), ShortBody(Shortened(ADraft, mMiddle)));
    if Length(mUrl) <= cMaxUrlLength then
    begin
      Result := mUrl;
      mLow := mMiddle + 1;
    end
    else
    begin
      mHigh := mMiddle - 1;
    end;
  end;
end;

class function TAtlasFalseAlarmReport.IssueUrl(const ABaseUrl: string; const ADraft: TAtlasFalseAlarmDraft): string;
begin
  Result := Join(ABaseUrl, Title(ADraft.Rule), Body(ADraft));
  if Length(Result) > cMaxUrlLength then
  begin
    Result := Join(ABaseUrl, Title(ADraft.Rule), ShortBody(ADraft));
  end;
  if Length(Result) > cMaxUrlLength then
  begin
    Result := ShortenedUrl(ABaseUrl, ADraft);
  end;
end;

end.
