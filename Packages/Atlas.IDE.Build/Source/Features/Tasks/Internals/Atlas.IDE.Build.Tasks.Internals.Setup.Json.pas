/// <summary>Projektaufgaben einrichten, Teil ohne VCL: neue Aufgaben in den Abschnitt tasks einer atlas.json
/// einfügen.</summary>
/// <remarks>
/// Projektaufgaben einrichten (#2298), Teil ohne VCL: neue Aufgaben in den Abschnitt tasks einer atlas.json
/// einfügen, ohne den Rest der Datei anzufassen. Es wird nur Text eingefügt: Der Text davor und dahinter bleibt Zeichen
/// für Zeichen erhalten (Einrückung, Kommentare, Reihenfolge, Zeilenenden). Neue Zeilen nehmen den Zeilenumbruch und
/// die Einrückung, die die Datei schon hat (ohne: CRLF und zwei Leerzeichen).
/// - Mit Abschnitt tasks: die neuen Einträge kommen hinter den letzten Eintrag.
/// - Ohne tasks: der Abschnitt kommt als letztes Mitglied des Wurzelobjekts.
/// - Fehlende bzw. leere Datei: eine neue Datei mit nur diesem Abschnitt.
/// Kommentare und ein Komma am Ende (wie bei den Einstellungen erlaubt) werden gelesen. Welche Namen schon in der
/// Datei stehen, liefert TaskNames.</remarks>
unit Atlas.IDE.Build.Tasks.Internals.Setup.Json;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.Tasks.Contract,
  Atlas.IDE.Build.Tasks.Setup.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>Warum nichts eingefügt wurde (#1458: Text erst in der UI).</summary>
  TAtlasTaskJsonError = (None, Syntax, NotAnObject, TasksNotAnArray);
{$SCOPEDENUMS OFF}

  TAtlasTaskSetupJson = class
  public const
    cDefaultIndent = '  ';
    cDefaultBreak = #13#10;
  public
    /// <summary>Zeilenumbruch der Datei (der erste, der vorkommt); ohne einen CRLF.</summary>
    class function BreakOf(const AText: string): string; static;
    /// <summary>Einrückung eines Schritts: die der ersten eingerückten Zeile, die mit einem Anführungszeichen
    /// beginnt; ohne eine zwei Leerzeichen.</summary>
    class function KeyIndentOf(const AText: string): string; static;
    /// <summary>Die Einträge als JSON-Objekte, durch Komma und Zeilenumbruch getrennt, mit ALevel Einrückungen vor
    /// jeder Zeile. ABeforeBuildWarn: beforeBuild "warn" für die Gruppe check.</summary>
    class function Render(const ATasks: TAtlasTaskCandidates; ABeforeBuildWarn: Boolean; const AIndent, ABreak: string;
      ALevel: Integer): string; static;
    /// <summary>ATasks in AText einfügen; False mit AError und der Stelle (ab 1) des Fehlers.</summary>
    class function Insert(const AText: string; const ATasks: TAtlasTaskCandidates; ABeforeBuildWarn: Boolean;
      out AResult: string; out AError: TAtlasTaskJsonError; out APosition: Integer): Boolean; static;
    /// <summary>Namen der Aufgaben, die in AText schon unter tasks stehen; bei einer Datei, die sich nicht lesen
    /// lässt, leer.</summary>
    class function TaskNames(const AText: string): TArray<string>; static;
    /// <summary>Wert von group in der atlas.json: check, build, test, other.</summary>
    class function GroupName(AGroup: TAtlasTaskGroup): string; static;
    /// <summary>Wert von matcher in der atlas.json: dcc, pwsh, msbuild, generic, none.</summary>
    class function MatcherName(AKind: TAtlasTaskMatcherKind): string; static;
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.Text.Jsonc;

const
  cTasksKey = 'tasks';
  /// <summary>Stellen von \u0000 bei Steuerzeichen.</summary>
  cUnicodeEscapeDigits = 4;

type
  /// <summary>Was das Lesen eines Objekts bzw. Arrays ergibt (Stellen ab 1).</summary>
  TContainer = record
    Open: Integer;
    Close: Integer;
    /// <summary>Hinter dem letzten Wert bzw. dem Komma dahinter; 0 ohne Mitglieder.</summary>
    LastEnd: Integer;
    Trailing: Boolean;
    /// <summary>Anfang der Werte (Array: der Elemente).</summary>
    Starts: TArray<Integer>;
    /// <summary>Gesuchter Schlüssel eines Objekts: Anfang und Ende seines Werts.</summary>
    Found: Boolean;
    ValueStart: Integer;
    ValueEnd: Integer;
  end;

function ScanContainer(const AText: string; var APos: Integer; const AKey: string; out AInfo: TContainer): Boolean;
  forward;

function Unescape(const AQuoted: string): string;
begin
  Result := Copy(AQuoted, 2, Length(AQuoted) - 2);
  Result := StringReplace(Result, '\"', '"', [rfReplaceAll]);
  Result := StringReplace(Result, '\/', '/', [rfReplaceAll]);
  Result := StringReplace(Result, '\\', '\', [rfReplaceAll]);
end;

/// <summary>Einen Wert überspringen (APos steht auf seinem ersten Zeichen).</summary>
function SkipValue(const AText: string; var APos: Integer): Boolean;
var
  mInfo: TContainer;
begin
  Result := APos <= Length(AText);
  if not Result then
  begin
    Exit;
  end;
  if AText[APos] = '"' then
  begin
    TJsoncScanner.SkipString(AText, APos);
  end
  else if CharInSet(AText[APos], ['{', '[']) then
  begin
    Result := ScanContainer(AText, APos, '', mInfo);
  end
  else
  begin
    while (APos <= Length(AText)) and not CharInSet(AText[APos], [',', '}', ']', ' ', #9, #10, #13, '/']) do
    begin
      Inc(APos);
    end;
  end;
end;

/// <summary>Schlüssel und Doppelpunkt eines Objektmitglieds lesen; AKeyText ist der Schlüssel ohne Anführungszeichen.
/// </summary>
function ReadKey(const AText: string; var APos: Integer; out AKeyText: string): Boolean;
var
  mStart: Integer;
begin
  Result := False;
  if (APos > Length(AText)) or (AText[APos] <> '"') then
  begin
    Exit;
  end;
  mStart := APos;
  TJsoncScanner.SkipString(AText, APos);
  AKeyText := Unescape(Copy(AText, mStart, APos - mStart));
  Result := TJsoncScanner.SkipSpace(AText, APos) and (APos <= Length(AText)) and (AText[APos] = ':');
  if Result then
  begin
    Inc(APos);
    Result := TJsoncScanner.SkipSpace(AText, APos) and (APos <= Length(AText));
  end;
end;

/// <summary>Nach einem Mitglied: Komma (Result True, Stelle dahinter) oder Ende des Behälters.</summary>
function AfterMember(const AText: string; var APos: Integer; AClose: Char; var AInfo: TContainer): Boolean;
begin
  Result := TJsoncScanner.SkipSpace(AText, APos) and (APos <= Length(AText));
  if Result and (AText[APos] = ',') then
  begin
    Inc(APos);
    AInfo.LastEnd := APos;
    AInfo.Trailing := True;
  end
  else if Result then
  begin
    Result := AText[APos] = AClose;
  end;
end;

/// <summary>Objekt oder Array ab der öffnenden Klammer bei APos lesen; APos steht danach hinter der schließenden.
/// AKey: Schlüssel, dessen Wert AInfo meldet (nur Objekte).</summary>
function ScanContainer(const AText: string; var APos: Integer; const AKey: string; out AInfo: TContainer): Boolean;
var
  mClose: Char;
  mKeyText: string;
  mValueStart: Integer;
begin
  AInfo := Default(TContainer);
  AInfo.Open := APos;
  mClose := '}';
  if AText[APos] = '[' then
  begin
    mClose := ']';
  end;
  Inc(APos);
  Result := False;
  while TJsoncScanner.SkipSpace(AText, APos) and (APos <= Length(AText)) do
  begin
    if AText[APos] = mClose then
    begin
      AInfo.Close := APos;
      Inc(APos);
      Exit(True);
    end;
    mKeyText := '';
    if (mClose = '}') and not ReadKey(AText, APos, mKeyText) then
    begin
      Exit;
    end;
    mValueStart := APos;
    if not SkipValue(AText, APos) then
    begin
      Exit;
    end;
    AInfo.Trailing := False;
    AInfo.LastEnd := APos;
    AInfo.Starts := AInfo.Starts + [mValueStart];
    if (mClose = '}') and not AInfo.Found and (AKey <> '') and SameText(mKeyText, AKey) then
    begin
      AInfo.Found := True;
      AInfo.ValueStart := mValueStart;
      AInfo.ValueEnd := APos;
    end;
    if not AfterMember(AText, APos, mClose, AInfo) then
    begin
      Exit;
    end;
  end;
end;

/// <summary>Enthält AText zwischen den Stellen AFrom und ATo einen Zeilenumbruch?</summary>
function HasBreakBetween(const AText: string; AFrom, ATo: Integer): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  for mIndex := AFrom to ATo - 1 do
  begin
    if CharInSet(AText[mIndex], [#10, #13]) then
    begin
      Result := True;
    end;
  end;
end;

function Quote(const AText: string): string;
var
  mChar: Char;
begin
  Result := '"';
  for mChar in AText do
  begin
    case mChar of
      '"':
        Result := Result + '\"';
      '\':
        Result := Result + '\\';
      #8:
        Result := Result + '\b';
      #9:
        Result := Result + '\t';
      #10:
        Result := Result + '\n';
      #12:
        Result := Result + '\f';
      #13:
        Result := Result + '\r';
    else
      if mChar < ' ' then
      begin
        Result := Result + '\u' + IntToHex(Ord(mChar), cUnicodeEscapeDigits);
      end
      else
      begin
        Result := Result + mChar;
      end;
    end;
  end;
  Result := Result + '"';
end;

function ArgsText(const AArgs: TArray<string>): string;
var
  mArg: string;
begin
  Result := '';
  for mArg in AArgs do
  begin
    if Result <> '' then
    begin
      Result := Result + ', ';
    end;
    Result := Result + Quote(mArg);
  end;
  Result := '[' + Result + ']';
end;

/// <summary>Zeilen der Mitglieder eines Eintrags (ohne die Klammern).</summary>
function MemberLines(const ATask: TAtlasTaskCandidate; ABeforeBuildWarn: Boolean): TArray<string>;
begin
  Result := TArray<string>.Create('"name": ' + Quote(ATask.Name), '"command": ' + Quote(ATask.Command));
  if Length(ATask.Args) > 0 then
  begin
    Result := Result + ['"args": ' + ArgsText(ATask.Args)];
  end;
  if ATask.Cwd <> '' then
  begin
    Result := Result + ['"cwd": ' + Quote(ATask.Cwd)];
  end;
  Result := Result + ['"group": ' + Quote(TAtlasTaskSetupJson.GroupName(ATask.Group)), '"matcher": ' +
    Quote(TAtlasTaskSetupJson.MatcherName(ATask.Matcher))];
  if ABeforeBuildWarn and (ATask.Group = TAtlasTaskGroup.Check) then
  begin
    Result := Result + ['"beforeBuild": "warn"'];
  end;
end;

function Repeated(const AIndent: string; ACount: Integer): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 1 to ACount do
  begin
    Result := Result + AIndent;
  end;
end;

{ TAtlasTaskSetupJson }

class function TAtlasTaskSetupJson.GroupName(AGroup: TAtlasTaskGroup): string;
begin
  case AGroup of
    TAtlasTaskGroup.Check:
      Result := 'check';
    TAtlasTaskGroup.Build:
      Result := 'build';
    TAtlasTaskGroup.Test:
      Result := 'test';
  else
    Result := 'other';
  end;
end;

class function TAtlasTaskSetupJson.MatcherName(AKind: TAtlasTaskMatcherKind): string;
begin
  case AKind of
    TAtlasTaskMatcherKind.Dcc:
      Result := 'dcc';
    TAtlasTaskMatcherKind.Pwsh:
      Result := 'pwsh';
    TAtlasTaskMatcherKind.MsBuild:
      Result := 'msbuild';
    TAtlasTaskMatcherKind.Generic:
      Result := 'generic';
  else
    Result := 'none';
  end;
end;

class function TAtlasTaskSetupJson.BreakOf(const AText: string): string;
var
  mIndex: Integer;
begin
  Result := cDefaultBreak;
  for mIndex := 1 to Length(AText) do
  begin
    if AText[mIndex] = #10 then
    begin
      Result := #10;
      Break;
    end;
    if AText[mIndex] = #13 then
    begin
      Result := #13;
      if (mIndex < Length(AText)) and (AText[mIndex + 1] = #10) then
      begin
        Result := #13#10;
      end;
      Break;
    end;
  end;
end;

class function TAtlasTaskSetupJson.KeyIndentOf(const AText: string): string;
var
  mLines: TArray<string>;
  mLine: string;
  mCount: Integer;
begin
  Result := cDefaultIndent;
  mLines := StringReplace(AText, #13, '', [rfReplaceAll]).Split([#10]);
  for mLine in mLines do
  begin
    mCount := 0;
    while (mCount < Length(mLine)) and CharInSet(mLine[mCount + 1], [' ', #9]) do
    begin
      Inc(mCount);
    end;
    if (mCount > 0) and (mCount < Length(mLine)) and (mLine[mCount + 1] = '"') then
    begin
      Result := Copy(mLine, 1, mCount);
      Exit;
    end;
  end;
end;

class function TAtlasTaskSetupJson.Render(const ATasks: TAtlasTaskCandidates; ABeforeBuildWarn: Boolean;
  const AIndent, ABreak: string; ALevel: Integer): string;
var
  mTask: TAtlasTaskCandidate;
  mLines: TArray<string>;
  mIndex: Integer;
  mText: TStringBuilder;
begin
  mText := TStringBuilder.Create;
  try
    for mTask in ATasks do
    begin
      if mText.Length > 0 then
      begin
        mText.Append(',').Append(ABreak);
      end;
      mLines := MemberLines(mTask, ABeforeBuildWarn);
      mText.Append(Repeated(AIndent, ALevel)).Append('{').Append(ABreak);
      for mIndex := 0 to High(mLines) do
      begin
        mText.Append(Repeated(AIndent, ALevel + 1)).Append(mLines[mIndex]);
        if mIndex < High(mLines) then
        begin
          mText.Append(',');
        end;
        mText.Append(ABreak);
      end;
      mText.Append(Repeated(AIndent, ALevel)).Append('}');
    end;
    Result := mText.ToString;
  finally
    mText.Free;
  end;
end;

/// <summary>Ergebnis, wenn der Abschnitt tasks im Wurzelobjekt fehlt: neues Mitglied an dessen Ende.</summary>
function InsertSection(const AText: string; const ARoot: TContainer; const ASection: string;
  const ABreak, AIndent: string): string;
var
  mAt: Integer;
  mInsert: string;
begin
  if ARoot.LastEnd = 0 then
  begin
    // Leeres Objekt: unmittelbar hinter der Klammer, mit Umbruch vor der schließenden, wenn sie in einer Zeile steht.
    mAt := ARoot.Open + 1;
    mInsert := ABreak + AIndent + ASection;
    if not HasBreakBetween(AText, ARoot.Open, ARoot.Close) then
    begin
      mInsert := mInsert + ABreak;
    end;
  end
  else
  begin
    mAt := ARoot.LastEnd;
    mInsert := ABreak + AIndent + ASection;
    if not ARoot.Trailing then
    begin
      mInsert := ',' + mInsert;
    end;
  end;
  Result := Copy(AText, 1, mAt - 1) + mInsert + Copy(AText, mAt, MaxInt);
end;

/// <summary>Ergebnis, wenn tasks ein Array ist: die Einträge hinter dem letzten.</summary>
function InsertElements(const AText: string; const AArray: TContainer; const AItems: string;
  const ABreak: string): string;
var
  mAt: Integer;
  mInsert: string;
begin
  if AArray.LastEnd = 0 then
  begin
    mAt := AArray.Open + 1;
    mInsert := ABreak + AItems;
    if not HasBreakBetween(AText, AArray.Open, AArray.Close) then
    begin
      mInsert := mInsert + ABreak;
    end;
  end
  else
  begin
    mAt := AArray.LastEnd;
    mInsert := ABreak + AItems;
    if not AArray.Trailing then
    begin
      mInsert := ',' + mInsert;
    end;
  end;
  Result := Copy(AText, 1, mAt - 1) + mInsert + Copy(AText, mAt, MaxInt);
end;

/// <summary>Der Abschnitt tasks mit den Einträgen ATasks ("tasks": [ … ]), ohne Einrückung der ersten Zeile.</summary>
function SectionOf(const ATasks: TAtlasTaskCandidates; ABeforeBuildWarn: Boolean; const AIndent, ABreak: string):
  string;
begin
  Result := '"' + cTasksKey + '": [' + ABreak + TAtlasTaskSetupJson.Render(ATasks, ABeforeBuildWarn, AIndent, ABreak,
    2) + ABreak + AIndent + ']';
end;

/// <summary>Prüft AText (gültiges JSON, Wurzel ein Objekt) und sucht darin tasks; sonst AError und APosition.</summary>
function ScanRoot(const AText: string; out ARoot: TContainer; out AError: TAtlasTaskJsonError;
  out APosition: Integer): Boolean;
var
  mPos: Integer;
  mSyntax: Integer;
begin
  AError := TAtlasTaskJsonError.None;
  APosition := 0;
  Result := False;
  mPos := 1;
  mSyntax := TJsoncScanner.SyntaxError(AText);
  if mSyntax > 0 then
  begin
    AError := TAtlasTaskJsonError.Syntax;
    APosition := mSyntax;
  end
  else if not TJsoncScanner.SkipSpace(AText, mPos) or (mPos > Length(AText)) or (AText[mPos] <> '{') then
  begin
    AError := TAtlasTaskJsonError.NotAnObject;
    APosition := mPos;
  end
  else if not ScanContainer(AText, mPos, cTasksKey, ARoot) then
  begin
    AError := TAtlasTaskJsonError.Syntax;
    APosition := mPos;
  end
  else
  begin
    Result := True;
  end;
end;

class function TAtlasTaskSetupJson.Insert(const AText: string; const ATasks: TAtlasTaskCandidates;
  ABeforeBuildWarn: Boolean; out AResult: string; out AError: TAtlasTaskJsonError; out APosition: Integer): Boolean;
var
  mBreak, mIndent: string;
  mPos: Integer;
  mRoot, mArray: TContainer;
begin
  AResult := AText;
  AError := TAtlasTaskJsonError.None;
  APosition := 0;
  Result := True;
  if Length(ATasks) = 0 then
  begin
    Exit;
  end;
  mBreak := BreakOf(AText);
  mIndent := KeyIndentOf(AText);
  if Trim(AText) = '' then
  begin
    AResult := '{' + mBreak + mIndent + SectionOf(ATasks, ABeforeBuildWarn, mIndent, mBreak) + mBreak + '}' + mBreak;
    Exit;
  end;
  Result := False;
  if not ScanRoot(AText, mRoot, AError, APosition) then
  begin
    Exit;
  end;
  if not mRoot.Found then
  begin
    AResult := InsertSection(AText, mRoot, SectionOf(ATasks, ABeforeBuildWarn, mIndent, mBreak), mBreak, mIndent);
    Result := True;
  end
  else if AText[mRoot.ValueStart] <> '[' then
  begin
    AError := TAtlasTaskJsonError.TasksNotAnArray;
    APosition := mRoot.ValueStart;
  end
  else
  begin
    mPos := mRoot.ValueStart;
    ScanContainer(AText, mPos, '', mArray);
    AResult := InsertElements(AText, mArray, Render(ATasks, ABeforeBuildWarn, mIndent, mBreak, 2), mBreak);
    Result := True;
  end;
  if not Result then
  begin
    AResult := AText;
  end;
end;

/// <summary>Wurzelobjekt mit einem Mitglied tasks, das ein Array ist: ARoot beschreibt das Mitglied.</summary>
function FindTasksArray(const AText: string; out ARoot: TContainer): Boolean;
var
  mPos: Integer;
begin
  mPos := 1;
  Result := TJsoncScanner.SkipSpace(AText, mPos) and (mPos <= Length(AText)) and (AText[mPos] = '{');
  Result := Result and ScanContainer(AText, mPos, cTasksKey, ARoot) and ARoot.Found;
  Result := Result and (AText[ARoot.ValueStart] = '[');
end;

class function TAtlasTaskSetupJson.TaskNames(const AText: string): TArray<string>;
var
  mPos: Integer;
  mRoot, mArray, mTask: TContainer;
  mStart: Integer;
  mAt: Integer;
  mText: string;
begin
  Result := nil;
  if not FindTasksArray(AText, mRoot) then
  begin
    Exit;
  end;
  mPos := mRoot.ValueStart;
  if not ScanContainer(AText, mPos, '', mArray) then
  begin
    Exit;
  end;
  for mStart in mArray.Starts do
  begin
    mAt := mStart;
    if (AText[mAt] = '{') and ScanContainer(AText, mAt, 'name', mTask) and mTask.Found and
      (AText[mTask.ValueStart] = '"') then
    begin
      mText := Unescape(Copy(AText, mTask.ValueStart, mTask.ValueEnd - mTask.ValueStart));
      Result := Result + [mText];
    end;
  end;
end;

end.
