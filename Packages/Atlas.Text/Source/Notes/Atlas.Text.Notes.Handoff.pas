/// <summary>Weitergabe einer persönlichen Notiz (#545) an das Team (#3336): als TODO-Kommentar im Stil der Datei,
/// als Issue-Entwurf oder als Kommentarentwurf an ein Issue.</summary>
/// <remarks>
/// Rein auf Zeichenketten, ohne VCL, ohne Dateisystem und ohne Netz; das Plugin (Befehle an der Notiz im Modul
/// Atlas.IDE.Bookmarks, Dialog „Issue anlegen …“ und Kommentarbereich des Trackers) setzt die Texte ein.
/// - TODO: Form nach den TODO-Kommentaren der Datei (häufigste von „// TODO: “, „// TODO “ und dem Format der
///   To-Do-Liste der IDE „{ TODO : … }“; ohne TODOs „// TODO: “), eingerückt wie die Zeile der Notiz. Mehrzeilige
///   Notizen werden mehrere Kommentarzeilen, Folgezeilen stehen unter dem Text. Liegt die Zeile in einem
///   mehrzeiligen Kommentar oder String, kommt das TODO über dessen erste Zeile.
/// - Issue-Entwurf: Titel aus der ersten Zeile der Notiz (höchstens TIssueDrafts.cMaxTitleLength Zeichen), Text aus
///   der ganzen Notiz, darunter die Stelle und Branch und Commit wie im Issue-Entwurf aus Berichten (#2643).
/// - Kommentarentwurf: Text der Notiz, darunter die Stelle.
/// - Stelle: „`Datei:Zeile` (Methode)“, Datei relativ zum Arbeitsbereich mit „/“, außerhalb nur der Dateiname; ohne
///   bekannte Zeile (verwaiste Notiz) „`Datei` (Methode)“.
/// </remarks>
unit Atlas.Text.Notes.Handoff;

interface

uses
  Atlas.Text.IssueDraft;

type
{$SCOPEDENUMS ON}
  /// <summary>Form des TODO-Kommentars: „// TODO: Text“, „// TODO Text“ oder „{ TODO : Text }“.</summary>
  TNoteTodoStyle = (
    Colon,
    Plain,
    Braces);
{$SCOPEDENUMS OFF}

  /// <summary>Einzufügende Kommentarzeilen.</summary>
  TNoteTodo = record
    /// <summary>Zeile (0-basiert), vor der die Kommentarzeilen eingefügt werden.</summary>
    Line: Integer;
    /// <summary>Kommentarzeilen mit Einrückung, ohne Zeilenende; leer bei leerer Notiz.</summary>
    Lines: TArray<string>;
  end;

  /// <summary>Notiz mit Stelle und Umgebung für Issue- und Kommentarentwurf.</summary>
  TNoteHandoffInput = record
    /// <summary>Text der Notiz, Zeilen mit #10 (oder #13#10) getrennt.</summary>
    Text: string;
    /// <summary>Absoluter Pfad der Datei.</summary>
    FileName: string;
    /// <summary>Zeile der Notiz, 0-basiert; -1 ohne bekannte Zeile.</summary>
    Line: Integer;
    /// <summary>Methode um die Zeile (TFoo.Bar); '' außerhalb einer Methode.</summary>
    Method: string;
    /// <summary>Arbeitsbereiche; die Datei steht relativ zum ersten, unter dem sie liegt.</summary>
    Roots: TArray<string>;
    Branch: string;
    Commit: string;
    /// <summary>Feste Texte englisch statt deutsch.</summary>
    English: Boolean;
  end;

  TNoteHandoff = class
  public
    /// <summary>Häufigste Form der TODO-Kommentare in ASource; ohne TODO-Kommentar Colon.</summary>
    class function TodoStyle(const ASource: string): TNoteTodoStyle; static;
    /// <summary>TODO-Kommentar für die Notiz ANote an Zeile ALine (0-basiert) von ASource: Stelle, Einrückung und
    /// Form nach der Datei.</summary>
    class function Todo(const ASource: string; ALine: Integer; const ANote: string): TNoteTodo; static;
    /// <summary>Stelle der Notiz: „`Datei:Zeile` (Methode)“, Zeile ab 1; ohne bekannte Zeile nur die Datei.
    /// </summary>
    class function Location(const AInput: TNoteHandoffInput): string; static;
    /// <summary>Issue-Entwurf aus der Notiz: Titel aus der ersten Zeile, Text, Stelle, Branch und Commit.</summary>
    class function IssueDraft(const AInput: TNoteHandoffInput): TIssueDraft; static;
    /// <summary>Kommentarentwurf an ein Issue: Text der Notiz und darunter die Stelle.</summary>
    class function CommentDraft(const AInput: TNoteHandoffInput): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Bilingual,
  Atlas.Text.Chars,
  Atlas.Text.PascalScan;

const
  cEllipsis = #$2026;
  cKeyword = 'TODO';
  cLineComment = '//';
  cBrace = '{';

{$SCOPEDENUMS ON}
type
  TNoteHandoffTextId = (Location);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TNoteHandoffTextId] of TBilingualText = (
    (De: 'Stelle: %s'; En: 'Location: %s'));

{ Hilfen }

/// <summary>Zeilen der Notiz ohne Leerraum am Ende, die erste auch ohne am Anfang; leere Zeilen am Anfang und Ende
/// entfallen.</summary>
function NoteLines(const ANote: string): TArray<string>;
var
  mLines: TArray<string>;
  mFirst, mLast, mIndex: Integer;
begin
  mLines := StringReplace(ANote, #13, '', [rfReplaceAll]).Split([#10]);
  mFirst := 0;
  while (mFirst <= High(mLines)) and (mLines[mFirst].Trim = '') do
  begin
    Inc(mFirst);
  end;
  mLast := High(mLines);
  while (mLast >= mFirst) and (mLines[mLast].Trim = '') do
  begin
    Dec(mLast);
  end;
  Result := nil;
  for mIndex := mFirst to mLast do
  begin
    Result := Result + [mLines[mIndex].TrimRight];
  end;
  if Length(Result) > 0 then
  begin
    Result[0] := Result[0].TrimLeft;
  end;
end;

/// <summary>Positionen (ab 1), an denen die Zeilen von ASource beginnen.</summary>
function LineStarts(const ASource: string): TArray<Integer>;
var
  mIndex, mCount: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ASource) + 1);
  Result[0] := 1;
  mCount := 1;
  for mIndex := 1 to Length(ASource) do
  begin
    if ASource[mIndex] = #10 then
    begin
      Result[mCount] := mIndex + 1;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

/// <summary>Rückt ALine (0-basiert) bis zur Zeile der Position APos (ab 1) vor, die nicht davor liegt.</summary>
procedure AdvanceLine(const AStarts: TArray<Integer>; APos: Integer; var ALine: Integer);
begin
  while (ALine < High(AStarts)) and (AStarts[ALine + 1] <= APos) do
  begin
    Inc(ALine);
  end;
end;

/// <summary>Zeile ALine (0-basiert) von ASource ohne Zeilenende; '' außerhalb.</summary>
function SourceLine(const ASource: string; const AStarts: TArray<Integer>; ALine: Integer): string;
begin
  if (ALine < 0) or (ALine > High(AStarts)) then
  begin
    Exit('');
  end;
  Result := Copy(ASource, AStarts[ALine], MaxInt);
  if Pos(#10, Result) > 0 then
  begin
    Result := Copy(Result, 1, Pos(#10, Result) - 1);
  end;
  Result := Result.TrimRight([#13]);
end;

/// <summary>Leerraum am Anfang von ALine.</summary>
function IndentOf(const ALine: string): string;
var
  mEnd: Integer;
begin
  mEnd := 1;
  while (mEnd <= Length(ALine)) and CharInSet(ALine[mEnd], [' ', #9]) do
  begin
    Inc(mEnd);
  end;
  Result := Copy(ALine, 1, mEnd - 1);
end;

/// <summary>Ist der Kommentar AComment ein TODO-Kommentar? AStyle ist dann seine Form.</summary>
function IsTodoComment(const AComment: string; out AStyle: TNoteTodoStyle): Boolean;
var
  mBody: string;
begin
  if AComment.StartsWith(cLineComment) then
  begin
    mBody := Copy(AComment, Length(cLineComment) + 1, MaxInt).TrimLeft;
    AStyle := TNoteTodoStyle.Plain;
  end
  else if AComment.StartsWith(cBrace) and not AComment.StartsWith(cBrace + '$') then
  begin
    mBody := Copy(AComment, Length(cBrace) + 1, MaxInt).TrimLeft;
    AStyle := TNoteTodoStyle.Braces;
  end
  else
  begin
    Exit(False);
  end;
  Result := SameText(Copy(mBody, 1, Length(cKeyword)), cKeyword) and ((Length(mBody) = Length(cKeyword)) or
    not TTextChars.IsIdentChar(mBody[Length(cKeyword) + 1]));
  if Result and (AStyle = TNoteTodoStyle.Plain) and (Copy(mBody, Length(cKeyword) + 1, 1) = ':') then
  begin
    AStyle := TNoteTodoStyle.Colon;
  end;
end;

/// <summary>Kommentarzeilen für ALines in der Form AStyle, jede mit AIndent davor.</summary>
function CommentLines(const ALines: TArray<string>; const AIndent: string; AStyle: TNoteTodoStyle): TArray<string>;
var
  mPrefix, mNext, mLine: string;
  mIndex: Integer;
begin
  case AStyle of
    TNoteTodoStyle.Plain:
      mPrefix := cLineComment + ' ' + cKeyword + ' ';
    TNoteTodoStyle.Braces:
      mPrefix := cBrace + ' ' + cKeyword + ' : ';
  else
    mPrefix := cLineComment + ' ' + cKeyword + ': ';
  end;
  mNext := cLineComment + StringOfChar(' ', Length(mPrefix) - Length(cLineComment));
  if AStyle = TNoteTodoStyle.Braces then
  begin
    mNext := '  ';
  end;
  SetLength(Result, Length(ALines));
  for mIndex := 0 to High(ALines) do
  begin
    mLine := ALines[mIndex];
    if AStyle = TNoteTodoStyle.Braces then
    begin
      mLine := StringReplace(mLine, '}', ')', [rfReplaceAll]);
    end;
    if mIndex = 0 then
    begin
      mLine := mPrefix + mLine;
    end
    else
    begin
      mLine := mNext + mLine;
    end;
    Result[mIndex] := (AIndent + mLine).TrimRight;
  end;
  if (AStyle = TNoteTodoStyle.Braces) and (Length(Result) > 0) then
  begin
    Result[High(Result)] := Result[High(Result)] + ' }';
  end;
end;

/// <summary>Zeile, vor der das TODO für die Notiz an ALine steht: die erste Zeile eines mehrzeiligen Kommentars
/// oder Strings, in dem ALine liegt, sonst ALine.</summary>
function InsertLine(const ASource: string; const AStarts: TArray<Integer>; ALine: Integer): Integer;
var
  mIndex, mNext, mLine, mFirst: Integer;
begin
  Result := ALine;
  mIndex := 1;
  mLine := 0;
  while (mIndex <= Length(ASource)) and (mLine < ALine) do
  begin
    mNext := TPascalScan.SkipNoise(ASource, mIndex);
    if mNext = mIndex then
    begin
      Inc(mNext);
    end
    else
    begin
      mFirst := mLine;
      AdvanceLine(AStarts, mNext - 1, mLine);
      if mLine >= ALine then
      begin
        Exit(mFirst);
      end;
    end;
    mIndex := mNext;
    AdvanceLine(AStarts, mIndex, mLine);
  end;
end;

/// <summary>APath mit „/“ als Trenner.</summary>
function Slashed(const APath: string): string;
begin
  Result := StringReplace(APath, '\', '/', [rfReplaceAll]);
end;

/// <summary>Datei von AInput relativ zum ersten Arbeitsbereich, unter dem sie liegt; sonst nur ihr Name.</summary>
function ShownFile(const AInput: TNoteHandoffInput): string;
var
  mFile, mRoot: string;
begin
  mFile := Slashed(AInput.FileName);
  for mRoot in AInput.Roots do
  begin
    if (mRoot <> '') and mFile.ToLower.StartsWith(Slashed(mRoot).TrimRight(['/']).ToLower + '/') then
    begin
      Exit(Copy(mFile, Length(Slashed(mRoot).TrimRight(['/'])) + 2, MaxInt));
    end;
  end;
  Result := Copy(mFile, LastDelimiter('/', mFile) + 1, MaxInt);
end;

{ TNoteHandoff }

class function TNoteHandoff.TodoStyle(const ASource: string): TNoteTodoStyle;
var
  mCounts: array[TNoteTodoStyle] of Integer;
  mStyle: TNoteTodoStyle;
  mIndex, mNext: Integer;
begin
  FillChar(mCounts, SizeOf(mCounts), 0);
  mIndex := 1;
  while mIndex <= Length(ASource) do
  begin
    mNext := TPascalScan.SkipNoise(ASource, mIndex);
    if mNext = mIndex then
    begin
      Inc(mIndex);
      Continue;
    end;
    if IsTodoComment(Copy(ASource, mIndex, mNext - mIndex), mStyle) then
    begin
      Inc(mCounts[mStyle]);
    end;
    mIndex := mNext;
  end;
  Result := TNoteTodoStyle.Colon;
  for mStyle := Low(TNoteTodoStyle) to High(TNoteTodoStyle) do
  begin
    if mCounts[mStyle] > mCounts[Result] then
    begin
      Result := mStyle;
    end;
  end;
end;

class function TNoteHandoff.Todo(const ASource: string; ALine: Integer; const ANote: string): TNoteTodo;
var
  mStarts: TArray<Integer>;
begin
  mStarts := LineStarts(ASource);
  Result.Line := InsertLine(ASource, mStarts, ALine);
  Result.Lines := CommentLines(NoteLines(ANote), IndentOf(SourceLine(ASource, mStarts, Result.Line)),
    TodoStyle(ASource));
end;

class function TNoteHandoff.Location(const AInput: TNoteHandoffInput): string;
begin
  Result := ShownFile(AInput);
  if AInput.Line >= 0 then
  begin
    Result := Result + ':' + IntToStr(AInput.Line + 1);
  end;
  Result := '`' + Result + '`';
  if AInput.Method <> '' then
  begin
    Result := Result + ' (' + AInput.Method + ')';
  end;
end;

class function TNoteHandoff.CommentDraft(const AInput: TNoteHandoffInput): string;
var
  mText: string;
begin
  mText := string.Join(sLineBreak, NoteLines(AInput.Text));
  if mText <> '' then
  begin
    mText := mText + sLineBreak + sLineBreak;
  end;
  Result := mText + cTexts[TNoteHandoffTextId.Location].PickFmt(AInput.English, [Location(AInput)]) +
    sLineBreak;
end;

class function TNoteHandoff.IssueDraft(const AInput: TNoteHandoffInput): TIssueDraft;
var
  mLines: TArray<string>;
  mEnvironment: TIssueDraftInput;
begin
  mLines := NoteLines(AInput.Text);
  Result.Title := '';
  if Length(mLines) > 0 then
  begin
    Result.Title := mLines[0];
  end;
  if Length(Result.Title) > TIssueDrafts.cMaxTitleLength then
  begin
    Result.Title := Copy(Result.Title, 1, TIssueDrafts.cMaxTitleLength - 1) + cEllipsis;
  end;
  Result.Markdown := CommentDraft(AInput);
  mEnvironment := Default(TIssueDraftInput);
  mEnvironment.Branch := AInput.Branch;
  mEnvironment.Commit := AInput.Commit;
  if TIssueDrafts.Environment(mEnvironment) <> '' then
  begin
    Result.Markdown := Result.Markdown + sLineBreak + TIssueDrafts.Environment(mEnvironment) + sLineBreak;
  end;
end;

end.
