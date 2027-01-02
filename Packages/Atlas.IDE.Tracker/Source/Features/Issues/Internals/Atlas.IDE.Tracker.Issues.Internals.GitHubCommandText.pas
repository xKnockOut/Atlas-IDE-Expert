/// <summary>Liest einen Befehl für GitHub-Issues in der Schreibweise der GitHub-Suche (#3804).</summary>
/// <remarks>
/// GitHub kennt keine Befehle. Atlas nimmt die Qualifizierer der Suche, weil
/// man sie dort schon tippt:
/// - label:bug und -label:bug: Label hinzufügen bzw. entfernen
/// - assignee:kim, assignee:@me und -assignee:kim: Zuständige
/// - milestone:"v2.6.0": Meilenstein setzen
/// - -milestone:"v2.6.0": Meilenstein entfernen, wenn es dieser ist;
///   -milestone: entfernt jeden
/// Leerraum trennt die Teile, Anführungszeichen halten Werte zusammen. Ohne
/// Netz; ob es ein Label gibt, prüft Atlas.IDE.Tracker.Issues.Internals.GitHubCommandCheck.
/// </remarks>
unit Atlas.IDE.Tracker.Issues.Internals.GitHubCommandText;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist;

type
{$SCOPEDENUMS ON}
  /// <summary>Was ein Teil ändert.</summary>
  TAtlasGitHubCommandKind = (
    /// <summary>Kein bekannter Qualifizierer.</summary>
    Unknown,
    /// <summary>label:</summary>
    LabelName,
    /// <summary>assignee:</summary>
    Assignee,
    /// <summary>milestone:</summary>
    Milestone);
  /// <summary>Mehrere Arten.</summary>
  TAtlasGitHubCommandKinds = set of TAtlasGitHubCommandKind;

  /// <summary>Warum ein Befehl so nicht geht.</summary>
  TAtlasGitHubCommandProblem = (
    /// <summary>Er geht.</summary>
    None,
    /// <summary>Er hat keine Teile.</summary>
    Empty,
    /// <summary>Ein Wort ist kein bekannter Qualifizierer.</summary>
    UnknownWord,
    /// <summary>Hinter dem Doppelpunkt fehlt der Wert.</summary>
    MissingValue,
    /// <summary>Ein Anführungszeichen ist nicht geschlossen.</summary>
    OpenQuote,
    /// <summary>Mehr als ein Meilenstein.</summary>
    SecondMilestone,
    /// <summary>Derselbe Wert wird hinzugefügt und entfernt.</summary>
    Contradiction);
{$SCOPEDENUMS OFF}

const
  /// <summary>Qualifizierer je Art, mit Doppelpunkt.</summary>
  cAtlasGitHubCommandKeys: array[TAtlasGitHubCommandKind] of string = ('', 'label:', 'assignee:', 'milestone:');

type
  /// <summary>Ein Teil des Befehls.</summary>
  TAtlasGitHubCommandPart = record
    /// <summary>Was er ändert.</summary>
    Kind: TAtlasGitHubCommandKind;
    /// <summary>Entfernen statt hinzufügen bzw. setzen.</summary>
    Remove: Boolean;
    /// <summary>Wert ohne Anführungszeichen; '' ohne Wert und bei unbekannten Wörtern.</summary>
    Value: string;
    /// <summary>Stelle des ganzen Teils.</summary>
    Place: TAtlasQueryRange;
    /// <summary>Stelle des Werts samt Anführungszeichen; bei unbekannten Wörtern das Wort ohne Minus.</summary>
    ValuePlace: TAtlasQueryRange;
    /// <summary>Hebt AOther auf: gleiche Art und gleicher Wert, aber einmal hinzufügen und einmal entfernen.
    /// </summary>
    function Contradicts(const AOther: TAtlasGitHubCommandPart): Boolean;
  end;

  /// <summary>Ein gelesener Befehl.</summary>
  TAtlasGitHubCommand = record
    /// <summary>Teile in der Reihenfolge des Textes, auch unbekannte und unvollständige.</summary>
    Parts: TArray<TAtlasGitHubCommandPart>;
    /// <summary>Erster Fehler im Text.</summary>
    Problem: TAtlasGitHubCommandProblem;
    /// <summary>Teil mit dem Fehler; ohne Fehler leer.</summary>
    ProblemPlace: TAtlasQueryRange;
    /// <summary>Liest AText.</summary>
    class function Read(const AText: string): TAtlasGitHubCommand; static;
    /// <summary>Stelle des Teils, in oder an dessen Ende die Einfügemarke ACaret (ab 0) steht; -1 zwischen den
    /// Teilen und davor.</summary>
    function PartIndexAt(ACaret: Integer): Integer;
  end;

  /// <summary>Werte mit und ohne Anführungszeichen; innen steht ein Anführungszeichen als \".</summary>
  TAtlasGitHubCommandText = class
  public
    /// <summary>AValue so, wie er im Befehl stehen muss: mit Leerraum oder Anführungszeichen vorn in
    /// Anführungszeichen, sonst unverändert.</summary>
    class function Quoted(const AValue: string): string; static;
    /// <summary>Wert zum Text AText aus dem Befehl, auch wenn das schließende Anführungszeichen noch fehlt.</summary>
    class function Unquoted(const AText: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils;

const
  /// <summary>Anführungszeichen um Werte mit Leerraum.</summary>
  cQuote = '"';
  /// <summary>Steht vor einem Anführungszeichen, das zum Wert gehört.</summary>
  cEscape = '\';

/// <summary>Trennt AText[AIndex] zwei Teile (außerhalb von Anführungszeichen)?</summary>
function IsBlank(const AText: string; AIndex: Integer): Boolean;
begin
  Result := CharInSet(AText[AIndex], [' ', #9, #10, #13]);
end;

/// <summary>Beginnt mit dem Anführungszeichen AText[AIndex] ein Wert in Anführungszeichen? Nur ganz vorn in dem Teil ab
/// AStart und hinter seinem ersten Doppelpunkt; sonst gehört das Zeichen zum Wert.</summary>
function OpensQuote(const AText: string; AStart, AIndex: Integer): Boolean;
begin
  Result := (AIndex = AStart) or (Pos(':', AText, AStart) = AIndex - 1);
end;

/// <summary>Ist das Anführungszeichen AText[AIndex] mit \ maskiert?</summary>
function IsEscaped(const AText: string; AIndex: Integer): Boolean;
begin
  Result := (AIndex > 1) and (AText[AIndex - 1] = cEscape);
end;

/// <summary>Stelle des nächsten Teils ab dem Zeichen AFrom (ab 1); leer ohne weiteren. AOpen: Das letzte
/// Anführungszeichen darin ist nicht geschlossen.</summary>
function NextPlace(const AText: string; AFrom: Integer; out AOpen: Boolean): TAtlasQueryRange;
var
  mStart, mEnd: Integer;
begin
  AOpen := False;
  mStart := AFrom;
  while (mStart <= Length(AText)) and IsBlank(AText, mStart) do
  begin
    Inc(mStart);
  end;
  mEnd := mStart;
  while (mEnd <= Length(AText)) and (AOpen or not IsBlank(AText, mEnd)) do
  begin
    if AText[mEnd] = cQuote then
    begin
      AOpen := (AOpen and IsEscaped(AText, mEnd)) or (not AOpen and OpensQuote(AText, mStart, mEnd));
    end;
    Inc(mEnd);
  end;
  Result := TAtlasQueryRange.Create(mStart - 1, mEnd - mStart);
end;

/// <summary>Teil an der Stelle APlace von AText.</summary>
function PartAt(const AText: string; const APlace: TAtlasQueryRange): TAtlasGitHubCommandPart;
var
  mKind: TAtlasGitHubCommandKind;
  mWord: string;
  mStart: Integer;
begin
  Result := Default(TAtlasGitHubCommandPart);
  Result.Place := APlace;
  mWord := Copy(AText, APlace.Start + 1, APlace.Length);
  mStart := APlace.Start;
  Result.Remove := StartsStr('-', mWord);
  if Result.Remove then
  begin
    Delete(mWord, 1, 1);
    Inc(mStart);
  end;
  for mKind := Succ(TAtlasGitHubCommandKind.Unknown) to High(TAtlasGitHubCommandKind) do
  begin
    if StartsText(cAtlasGitHubCommandKeys[mKind], mWord) then
    begin
      Result.Kind := mKind;
      Inc(mStart, Length(cAtlasGitHubCommandKeys[mKind]));
      Delete(mWord, 1, Length(cAtlasGitHubCommandKeys[mKind]));
      Result.Value := TAtlasGitHubCommandText.Unquoted(mWord);
      Break;
    end;
  end;
  Result.ValuePlace := TAtlasQueryRange.Create(mStart, APlace.Finish - mStart);
end;

/// <summary>Fehler des Teils APart für sich.</summary>
function ProblemOf(const APart: TAtlasGitHubCommandPart; AOpen: Boolean): TAtlasGitHubCommandProblem;
begin
  Result := TAtlasGitHubCommandProblem.None;
  if APart.Kind = TAtlasGitHubCommandKind.Unknown then
  begin
    Result := TAtlasGitHubCommandProblem.UnknownWord;
  end
  else if AOpen then
  begin
    Result := TAtlasGitHubCommandProblem.OpenQuote;
  end
  else if (APart.Value = '') and not (APart.Remove and (APart.Kind = TAtlasGitHubCommandKind.Milestone)) then
  begin
    Result := TAtlasGitHubCommandProblem.MissingValue;
  end;
end;

/// <summary>Fehler des Teils APart zusammen mit den Teilen AParts davor.</summary>
function ProblemWith(const APart: TAtlasGitHubCommandPart; const AParts: TArray<TAtlasGitHubCommandPart>):
  TAtlasGitHubCommandProblem;
var
  mPart: TAtlasGitHubCommandPart;
begin
  Result := TAtlasGitHubCommandProblem.None;
  for mPart in AParts do
  begin
    if APart.Contradicts(mPart) then
    begin
      Exit(TAtlasGitHubCommandProblem.Contradiction);
    end;
    if (APart.Kind = TAtlasGitHubCommandKind.Milestone) and (mPart.Kind = APart.Kind) and
      not (APart.Remove or mPart.Remove) then
    begin
      Exit(TAtlasGitHubCommandProblem.SecondMilestone);
    end;
  end;
end;

{ TAtlasGitHubCommandPart }

function TAtlasGitHubCommandPart.Contradicts(const AOther: TAtlasGitHubCommandPart): Boolean;
begin
  Result := (Kind = AOther.Kind) and (Remove <> AOther.Remove) and (Value <> '') and
    AnsiSameText(Value, AOther.Value);
end;

{ TAtlasGitHubCommandText }

class function TAtlasGitHubCommandText.Quoted(const AValue: string): string;
var
  mIndex: Integer;
  mNeeded: Boolean;
begin
  mNeeded := AValue.StartsWith(cQuote);
  for mIndex := 1 to Length(AValue) do
  begin
    mNeeded := mNeeded or IsBlank(AValue, mIndex);
  end;
  Result := AValue;
  if mNeeded then
  begin
    Result := cQuote + AValue.Replace(cQuote, cEscape + cQuote) + cQuote;
  end;
end;

class function TAtlasGitHubCommandText.Unquoted(const AText: string): string;
var
  mIndex: Integer;
begin
  Result := Trim(AText);
  if not Result.StartsWith(cQuote) then
  begin
    Exit;
  end;
  mIndex := 2;
  while (mIndex <= Length(Result)) and ((Result[mIndex] <> cQuote) or IsEscaped(Result, mIndex)) do
  begin
    Inc(mIndex);
  end;
  // Steht hinter dem schließenden Zeichen noch etwas, ist es kein Wert in Anführungszeichen.
  if mIndex >= Length(Result) then
  begin
    Result := Trim(Copy(Result, 2, mIndex - 2).Replace(cEscape + cQuote, cQuote));
  end;
end;

{ TAtlasGitHubCommand }

class function TAtlasGitHubCommand.Read(const AText: string): TAtlasGitHubCommand;
var
  mPlace: TAtlasQueryRange;
  mPart: TAtlasGitHubCommandPart;
  mProblem: TAtlasGitHubCommandProblem;
  mOpen: Boolean;
begin
  Result.Parts := nil;
  Result.Problem := TAtlasGitHubCommandProblem.None;
  Result.ProblemPlace := TAtlasQueryRange.Create(0, 0);
  mPlace := NextPlace(AText, 1, mOpen);
  while mPlace.Length > 0 do
  begin
    mPart := PartAt(AText, mPlace);
    mProblem := ProblemOf(mPart, mOpen);
    if mProblem = TAtlasGitHubCommandProblem.None then
    begin
      mProblem := ProblemWith(mPart, Result.Parts);
    end;
    if (mProblem <> TAtlasGitHubCommandProblem.None) and (Result.Problem = TAtlasGitHubCommandProblem.None) then
    begin
      Result.Problem := mProblem;
      Result.ProblemPlace := mPlace;
    end;
    Result.Parts := Result.Parts + [mPart];
    mPlace := NextPlace(AText, mPlace.Finish + 1, mOpen);
  end;
  if Result.Parts = nil then
  begin
    Result.Problem := TAtlasGitHubCommandProblem.Empty;
  end;
end;

function TAtlasGitHubCommand.PartIndexAt(ACaret: Integer): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(Parts) do
  begin
    if (ACaret > Parts[mIndex].Place.Start) and (ACaret <= Parts[mIndex].Place.Finish) then
    begin
      Result := mIndex;
    end;
  end;
end;

end.
