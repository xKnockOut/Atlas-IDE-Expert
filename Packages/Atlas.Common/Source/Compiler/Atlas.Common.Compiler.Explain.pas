/// <summary>Erklärt Compilermeldungen an ihrer Stelle (#2621, #2618): Katalogtext, Fallen, vorwegnehmende Atlas-Regeln
/// und sichere Korrektur.</summary>
/// <remarks>
/// Compilermeldungen an ihrer Stelle erklären (#2621, #2618): Die eine Server-Funktion hinter dem MCP-Werkzeug
/// explain_compiler_message und dem Dialog „Erklären“ im Plugin (atlas.server.explainCompilerMessage). Je Meldung die
/// allgemeine Erklärung aus TCompilerMessageCatalog, die Fallen (zuerst die mit Merkmal an der Stelle: erst die des
/// Projekts aus compiler.trapCatalog, dann die eingebauten aus TCompilerPitfalls, danach die weiteren Ursachen), die
/// Atlas-Regeln, die die Meldung schon beim Tippen bringen, und eine Korrektur, wenn sie sicher ist. Folgefehler
/// (E2250 nach E2003/E2010 in derselben Datei) sind markiert. Steht der Name aus der Meldung nicht mehr in ihrer Zeile,
/// weil die Datei seit dem Build geändert wurde, sucht die Funktion ihn in der Nähe und sagt das.
/// Was die Funktion vom Host braucht (Quelltext, sichere Korrekturen, Regeln mit Meldungsnummer), kommt als
/// Methodenreferenz herein; sie kennt weder Editing noch Rules.</remarks>
unit Atlas.Common.Compiler.Explain;

interface

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Compiler.MessageCatalog,
  Atlas.Common.Compiler.Pitfalls,
  Atlas.Common.Compiler.TrapCatalog;

type
  /// <summary>Eine Compilermeldung; Line und Column ab 1, 0 = ohne.</summary>
  TCompilerExplainMessage = record
    Code: string;
    Text: string;
    FileName: string;
    Line: Integer;
    Column: Integer;
  end;

  /// <summary>Meldung für die Korrekturen; Line und Column ab 0, Column -1 ohne Spalte.</summary>
  TCompilerFixQuery = record
    /// <summary>Datei der Meldung (Pfad wie in der Anfrage); '' ohne.</summary>
    FileName: string;
    Code: string;
    Line: Integer;
    Column: Integer;
    Text: string;
  end;

  /// <summary>Eine Korrektur zu einer Meldung.</summary>
  TCompilerSafeFix = record
    Title: string;
    Edits: TArray<TTextEdit>;
    /// <summary>Die bevorzugte unter mehreren Korrekturen.</summary>
    Preferred: Boolean;
  end;

  /// <summary>Sichere Korrekturen zu AQuery im Text AText; nil = nur die Korrekturen der Fallen.</summary>
  TCompilerExplainFixes = reference to function(const AText: string; const AQuery: TCompilerFixQuery):
    TArray<TCompilerSafeFix>;
  /// <summary>Kennungen der Regeln, die die Meldung ACode schon beim Tippen bringen ("compilerCodes" des
  /// Regelkatalogs); nil = nur die Regeln der Fallen.</summary>
  TCompilerExplainRules = reference to function(const ACode: string): TArray<string>;

  TCompilerExplainRequest = record
    Messages: TArray<TCompilerExplainMessage>;
    /// <summary>BDS-Version für die DocWiki-Links; '' = neueste.</summary>
    DelphiVersion: string;
    /// <summary>Sprache der Texte.</summary>
    Language: TTextLanguage;
    /// <summary>Liest den Quelltext zu FileName einer Meldung; nil oder False = ohne Stelle.</summary>
    ReadText: TDocumentReadText;
    Fixes: TCompilerExplainFixes;
    Rules: TCompilerExplainRules;
    /// <summary>Fallen des Projekts (compiler.trapCatalog); leer = nur die eingebauten.</summary>
    ProjectTraps: TArray<TProjectTrap>;
    /// <summary>Keine Korrekturen suchen: Jede kostet einen Lauf des Parsers über die ganze Datei. Für den Abgleich
    /// ganzer Bauten (Regellücken, #3933).</summary>
    WithoutFixes: Boolean;
    /// <summary>Anfrage für die Meldungen AMessages mit Texten in ALanguage; alle übrigen Felder leer.</summary>
    class function Create(const AMessages: TArray<TCompilerExplainMessage>; ALanguage: TTextLanguage):
      TCompilerExplainRequest; static;
  end;

  /// <summary>Eine Falle zu einer Meldung, in der Sprache der Anfrage.</summary>
  TCompilerExplainedTrap = record
    Id: string;
    Title: string;
    Reason: string;
    Fix: string;
    /// <summary>Atlas-Regel, die die Falle beim Tippen meldet; '' = keine.</summary>
    Rule: string;
    /// <summary>Das Merkmal steht an der Stelle; sonst nur eine weitere mögliche Ursache.</summary>
    Marked: Boolean;
    /// <summary>Was an der Stelle passt; '' bei Fallen ohne Merkmal.</summary>
    Evidence: string;
    /// <summary>Die Falle steht im Katalog des Projekts.</summary>
    FromProject: Boolean;
    /// <summary>Eingebaute Falle (nur ohne FromProject); für die sichere Korrektur.</summary>
    Pitfall: TCompilerPitfall;
  end;

  /// <summary>Was die Funktion zu einer Meldung herausfindet.</summary>
  TCompilerExplanation = record
    Message: TCompilerExplainMessage;
    Known: Boolean;
    Entry: TCompilerMessageEntry;
    /// <summary>Nummer, von der die Meldung folgt; '' = keine.</summary>
    FollowUpOf: string;
    /// <summary>Zeile (ab 1), in der der Name aus der Meldung jetzt steht; 0 = unverändert.</summary>
    LineNow: Integer;
    /// <summary>Zeile (ab 1) des Kopfes der Funktion, um die es geht, bei Meldungen, die dcc erst an ihr Ende setzt
    /// (W1035); sonst 0.</summary>
    RoutineLine: Integer;
    /// <summary>Text der Zeile der Meldung (ohne Einrückung); '' ohne Quelltext.</summary>
    SourceLine: string;
    /// <summary>Fallen: zuerst die mit Merkmal (Projekt vor eingebaut), dann die weiteren Ursachen.</summary>
    Traps: TArray<TCompilerExplainedTrap>;
    Rules: TArray<string>;
    /// <summary>Sichere Korrektur: Titel, Änderungen und vereinigter Diff; ohne Korrektur leer.</summary>
    FixTitle: string;
    FixEdits: TArray<TTextEdit>;
    FixDiff: string;
    /// <summary>Wie viele Korrekturen die Meldung hat, ehe die bevorzugte gewählt ist (#2631): 1 = keine Wahl, also
    /// sicher; mehr = der Nutzer muss wählen; 0 ohne Korrektur.</summary>
    FixAlternatives: Integer;
    DocWiki: string;
    /// <summary>Hat eine Falle ein Merkmal an der Stelle?</summary>
    function HasMarked: Boolean;
  end;

  TCompilerExplainer = class
  public
    /// <summary>Erklärung zu jeder Meldung der Anfrage (gleiche Reihenfolge).</summary>
    class function Explain(const ARequest: TCompilerExplainRequest): TArray<TCompilerExplanation>; static;
    /// <summary>Kennt Atlas zu ACode eine Erklärung (Katalog oder Falle)?</summary>
    class function Explains(const ACode: string): Boolean; static;
    /// <summary>Vereinigter Diff für AEdits in AText der Datei AFileName; '' ohne Änderung.</summary>
    class function UnifiedDiff(const AFileName, AText: string; const AEdits: TArray<TTextEdit>): string; static;
  end;

implementation

uses
  System.StrUtils,
  System.Math,
  System.Generics.Collections,
  Atlas.Text.Lines,
  Atlas.Text.Chars,
  Atlas.Text.Diff,
  Atlas.Text.PathKeys,
  Atlas.Common.Pascal.MethodText,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Compiler.MessageTexts,
  Atlas.Common.Documents.TextChanges,
  Atlas.Common.Compiler.PitfallFixes;

type
  /// <summary>Was Explain sich zu einer Datei der Anfrage merkt: Sie wird einmal gelesen und zerlegt.</summary>
  TExplainFile = record
    WasRead: Boolean;
    /// <summary>ReadText hat den Quelltext geliefert.</summary>
    Readable: Boolean;
    Text: string;
    /// <summary>Zeilen von Text; nil ohne Quelltext.</summary>
    Lines: TArray<string>;
    /// <summary>Nummern der bisherigen Meldungen in der Datei.</summary>
    Codes: TArray<string>;
  end;

  /// <summary>Quelltext einer Meldung und Zeile ab 0 (-1 ohne).</summary>
  TMessageSource = record
    Text: string;
    Lines: TArray<string>;
    Line: Integer;
  end;

const
  cSearchLines = 10;
  // Nummern, deren erster Name in Hochkommas in der Zeile der Meldung steht; nur dort sucht NearestLine.
  cNamesOnLine: array[0..5] of string = ('E2003', 'E2250', 'W1000', 'W1036', 'H2077', 'H2164');
  // Nummern zu einer Funktion, die dcc an deren Ende setzt; der erste Name in Hochkommas ist die Funktion.
  cAtRoutineEnd: array[0..0] of string = ('W1035');
  // Wörter, mit denen der Kopf einer Funktion beginnt.
  cFunctionWords: array[0..1] of string = ('function', 'operator');
  cDiffContext = 3;

{ TCompilerExplainRequest }

class function TCompilerExplainRequest.Create(const AMessages: TArray<TCompilerExplainMessage>;
  ALanguage: TTextLanguage): TCompilerExplainRequest;
begin
  Result := Default(TCompilerExplainRequest);
  Result.Messages := AMessages;
  Result.Language := ALanguage;
end;

{ TCompilerExplanation }

function TCompilerExplanation.HasMarked: Boolean;
var
  mTrap: TCompilerExplainedTrap;
begin
  for mTrap in Traps do
  begin
    if mTrap.Marked then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

{ Stelle }

function IsIdentifier(const AName: string): Boolean;
var
  mChar: Char;
begin
  Result := AName <> '';
  for mChar in AName do
  begin
    Result := Result and TTextChars.IsAsciiIdentChar(mChar);
  end;
end;

/// <summary>Erster Bezeichner in Hochkommas der Meldung; '' ohne.</summary>
function NameOf(const AText: string): string;
var
  mName: string;
begin
  for mName in TCompilerMessageTexts.QuotedNames(AText) do
  begin
    if IsIdentifier(mName) then
    begin
      Exit(mName);
    end;
  end;
  Result := '';
end;

/// <summary>Zeile (ab 0) nahe ALine, in der AName steht; ALine, wenn er dort steht oder nirgends in der Nähe.
/// </summary>
function NearestLine(const ALines: TArray<string>; ALine: Integer; const AName: string): Integer;
var
  mDistance: Integer;
begin
  Result := ALine;
  if (AName = '') or ContainsText(TTextLines.LineAt(ALines, ALine), AName) then
  begin
    Exit;
  end;
  for mDistance := 1 to cSearchLines do
  begin
    if ContainsText(TTextLines.LineAt(ALines, ALine - mDistance), AName) then
    begin
      Exit(ALine - mDistance);
    end;
    if ContainsText(TTextLines.LineAt(ALines, ALine + mDistance), AName) then
    begin
      Exit(ALine + mDistance);
    end;
  end;
end;

/// <summary>Letzter Namensteil der Routine, die eine Meldung als ersten Namen nennt ("TFoo<T>.Bar" → "Bar"); '' ohne.
/// </summary>
function RoutineNameOf(const AText: string): string;
var
  mNames: TArray<string>;
  mTypeArguments: Integer;
begin
  Result := '';
  mNames := TCompilerMessageTexts.QuotedNames(AText);
  if mNames <> nil then
  begin
    Result := mNames[0].Substring(mNames[0].LastIndexOf('.') + 1);
  end;
  mTypeArguments := Result.IndexOf('<');
  if mTypeArguments >= 0 then
  begin
    Result := Result.Substring(0, mTypeArguments);
  end;
  if not IsIdentifier(Result) then
  begin
    Result := '';
  end;
end;

/// <summary>Beginnt in ALineText der Kopf der Funktion AName?</summary>
function IsFunctionHead(const ALineText, AName: string): Boolean;
var
  mWord: string;
begin
  Result := False;
  if TMethodText.HasWord(ALineText, AName) then
  begin
    for mWord in cFunctionWords do
    begin
      Result := Result or TMethodText.HasWord(ALineText, mWord);
    end;
  end;
end;

/// <summary>Zeile (ab 1) des Kopfes der Funktion, an deren Ende AMessage steht: der nächste darüber; 0 ohne.</summary>
function RoutineLineOf(const AMessage: TCompilerExplainMessage; const ASource: TMessageSource): Integer;
var
  mName: string;
  mLine: Integer;
begin
  Result := 0;
  if IndexText(AMessage.Code, cAtRoutineEnd) < 0 then
  begin
    Exit;
  end;
  mName := RoutineNameOf(AMessage.Text);
  if mName = '' then
  begin
    Exit;
  end;
  for mLine := Min(ASource.Line, High(ASource.Lines)) downto 0 do
  begin
    if IsFunctionHead(ASource.Lines[mLine], mName) then
    begin
      Exit(mLine + 1);
    end;
  end;
end;

/// <summary>Liest AFileName in AFile, beim zweiten Mal nicht mehr.</summary>
procedure ReadOnce(const ARequest: TCompilerExplainRequest; const AFileName: string; var AFile: TExplainFile);
begin
  if AFile.WasRead then
  begin
    Exit;
  end;
  AFile.WasRead := True;
  AFile.Readable := Assigned(ARequest.ReadText) and ARequest.ReadText(AFileName, AFile.Text);
  if not AFile.Readable then
  begin
    AFile.Text := '';
  end;
  if AFile.Text <> '' then
  begin
    AFile.Lines := TTextLines.SplitLines(AFile.Text);
  end;
end;

/// <summary>Stelle von AMessage in AFile; trägt LineNow, RoutineLine und SourceLine in AExplanation ein.</summary>
function SourceOf(const ARequest: TCompilerExplainRequest; const AMessage: TCompilerExplainMessage;
  var AFile: TExplainFile; var AExplanation: TCompilerExplanation): TMessageSource;
begin
  Result := Default(TMessageSource);
  Result.Line := -1;
  if (AMessage.FileName = '') or (AMessage.Line <= 0) then
  begin
    Exit;
  end;
  ReadOnce(ARequest, AMessage.FileName, AFile);
  if not AFile.Readable then
  begin
    Exit;
  end;
  Result.Text := AFile.Text;
  Result.Lines := AFile.Lines;
  Result.Line := AMessage.Line - 1;
  if IndexText(AMessage.Code, cNamesOnLine) >= 0 then
  begin
    Result.Line := NearestLine(Result.Lines, Result.Line, NameOf(AMessage.Text));
  end;
  if Result.Line <> AMessage.Line - 1 then
  begin
    AExplanation.LineNow := Result.Line + 1;
  end;
  AExplanation.RoutineLine := RoutineLineOf(AMessage, Result);
  AExplanation.SourceLine := Trim(TTextLines.LineAt(Result.Lines, Result.Line));
end;

{ Fallen }

function TrapOfPitfall(const AMatch: TPitfallMatch; ALanguage: TTextLanguage): TCompilerExplainedTrap;
var
  mInfo: TCompilerPitfallInfo;
begin
  mInfo := TCompilerPitfalls.Info(AMatch.Pitfall, ALanguage);
  Result := Default(TCompilerExplainedTrap);
  Result.Id := mInfo.Id;
  Result.Title := mInfo.Title;
  Result.Reason := mInfo.Reason;
  Result.Fix := mInfo.Fix;
  Result.Rule := mInfo.Rule;
  Result.Marked := AMatch.Marked;
  Result.Evidence := AMatch.Evidence;
  Result.Pitfall := AMatch.Pitfall;
end;

function TrapOfProject(const ATrap: TProjectTrap; ALanguage: TTextLanguage; const AEvidence: string):
  TCompilerExplainedTrap;
begin
  Result := Default(TCompilerExplainedTrap);
  Result.Id := ATrap.Id;
  Result.Title := ATrap.Title.TextIn(ALanguage);
  Result.Reason := ATrap.Reason.TextIn(ALanguage);
  Result.Fix := ATrap.Fix.TextIn(ALanguage);
  Result.Rule := ATrap.Rule;
  Result.Marked := AEvidence <> '';
  Result.Evidence := AEvidence;
  Result.FromProject := True;
end;

/// <summary>Fallen des Projekts, die zur Meldung gehören: mit Merkmal in AMarked, ohne in AOthers.</summary>
procedure ProjectTrapsOf(const ARequest: TCompilerExplainRequest; const AMessage: TCompilerExplainMessage;
  const ASource: TMessageSource; var AMarked, AOthers: TArray<TCompilerExplainedTrap>);
var
  mTrap: TProjectTrap;
  mEvidence: string;
begin
  for mTrap in ARequest.ProjectTraps do
  begin
    if TCompilerPitfalls.PatternApplies(mTrap.Pattern, AMessage.Code) then
    begin
      mEvidence := TCompilerPitfalls.EvidenceOf(mTrap.Pattern, TPitfallMessage.Create(AMessage.Code, AMessage.Text,
        ASource.Line), ASource.Lines);
      if mEvidence <> '' then
      begin
        AMarked := AMarked + [TrapOfProject(mTrap, ARequest.Language, mEvidence)];
      end
      else
      begin
        AOthers := AOthers + [TrapOfProject(mTrap, ARequest.Language, '')];
      end;
    end;
  end;
end;

/// <summary>Alle Fallen der Meldung in der Rangfolge: Projekt mit Merkmal, eingebaut mit Merkmal, dann die weiteren
/// Ursachen (Projekt, eingebaut).</summary>
function TrapsOf(const ARequest: TCompilerExplainRequest; const AMessage: TCompilerExplainMessage;
  const ASource: TMessageSource): TArray<TCompilerExplainedTrap>;
var
  mMarked, mOthers, mBuiltinMarked, mBuiltinOthers: TArray<TCompilerExplainedTrap>;
  mMatch: TPitfallMatch;
begin
  mMarked := nil;
  mOthers := nil;
  mBuiltinMarked := nil;
  mBuiltinOthers := nil;
  ProjectTrapsOf(ARequest, AMessage, ASource, mMarked, mOthers);
  for mMatch in TCompilerPitfalls.Match(TPitfallMessage.Create(AMessage.Code, AMessage.Text, ASource.Line),
    ASource.Lines) do
  begin
    if mMatch.Marked then
    begin
      mBuiltinMarked := mBuiltinMarked + [TrapOfPitfall(mMatch, ARequest.Language)];
    end
    else
    begin
      mBuiltinOthers := mBuiltinOthers + [TrapOfPitfall(mMatch, ARequest.Language)];
    end;
  end;
  Result := mMarked + mBuiltinMarked + mOthers + mBuiltinOthers;
end;

{ Regeln und Korrekturen }

procedure AddRule(var ARules: TArray<string>; const ARule: string);
begin
  if (ARule <> '') and (IndexText(ARule, ARules) < 0) then
  begin
    ARules := ARules + [ARule];
  end;
end;

/// <summary>Regeln der Fallen mit Merkmal, dann die Regeln mit ACode in "compilerCodes".</summary>
function RulesOf(const ACode: string; const ATraps: TArray<TCompilerExplainedTrap>;
  const ARules: TCompilerExplainRules): TArray<string>;
var
  mTrap: TCompilerExplainedTrap;
  mRule: string;
begin
  Result := nil;
  for mTrap in ATraps do
  begin
    if mTrap.Marked then
    begin
      AddRule(Result, mTrap.Rule);
    end;
  end;
  if not Assigned(ARules) then
  begin
    Exit;
  end;
  for mRule in ARules(ACode) do
  begin
    AddRule(Result, mRule);
  end;
end;

/// <summary>Vereinigter Diff für AEdits in AText; '' ohne Änderung.</summary>
function DiffOf(const AFileName, AText: string; const AEdits: TArray<TTextEdit>): string;
var
  mName: string;
begin
  mName := AFileName.Replace('\', '/');
  Result := string.Join(#10, TTextDiff.Unified('a/' + mName, 'b/' + mName, TTextLines.SplitLines(AText),
    TTextLines.SplitLines(TTextChanges.Apply(AText, AEdits)), cDiffContext));
end;

/// <summary>Bevorzugte Korrektur aus ARequest.Fixes; False ohne.</summary>
function CompilerFixOf(const ARequest: TCompilerExplainRequest; const AMessage: TCompilerExplainMessage;
  const ASource: TMessageSource; out AFix: TCompilerSafeFix; out AAlternatives: Integer): Boolean;
var
  mQuery: TCompilerFixQuery;
  mFix: TCompilerSafeFix;
begin
  AFix := Default(TCompilerSafeFix);
  AAlternatives := 0;
  if not Assigned(ARequest.Fixes) then
  begin
    Exit(False);
  end;
  mQuery := Default(TCompilerFixQuery);
  mQuery.FileName := AMessage.FileName;
  mQuery.Code := AMessage.Code;
  mQuery.Line := ASource.Line;
  mQuery.Column := AMessage.Column - 1;
  mQuery.Text := AMessage.Text;
  for mFix in ARequest.Fixes(ASource.Text, mQuery) do
  begin
    Inc(AAlternatives);
    if mFix.Preferred or (AFix.Edits = nil) then
    begin
      AFix := mFix;
    end;
  end;
  Result := AFix.Edits <> nil;
end;

/// <summary>Sichere Korrektur der ersten eingebauten Falle mit Merkmal, die eine hat; False ohne.</summary>
function PitfallFixOf(const AExplanation: TCompilerExplanation; const ASource: TMessageSource; ATree: TSyntaxTree;
  out ATitle: string; out AEdits: TArray<TTextEdit>): Boolean;
var
  mTrap: TCompilerExplainedTrap;
begin
  ATitle := '';
  AEdits := nil;
  for mTrap in AExplanation.Traps do
  begin
    if mTrap.Marked and not mTrap.FromProject and
      TCompilerPitfallFixes.Edits(mTrap.Pitfall, ASource.Text, ATree, ASource.Line, AEdits) then
    begin
      ATitle := mTrap.Fix;
      Exit(True);
    end;
  end;
  Result := False;
end;

procedure AddSafeFix(const ARequest: TCompilerExplainRequest; var AExplanation: TCompilerExplanation;
  const ASource: TMessageSource);
var
  mTree: TSyntaxTree;
  mFix: TCompilerSafeFix;
  mEdits: TArray<TTextEdit>;
  mAlternatives: Integer;
begin
  mTree := TSyntaxTreeCache.Parse(ASource.Text);
  try
    if CompilerFixOf(ARequest, AExplanation.Message, ASource, mFix, mAlternatives) then
    begin
      AExplanation.FixTitle := mFix.Title;
      mEdits := mFix.Edits;
    end
    else if PitfallFixOf(AExplanation, ASource, mTree, AExplanation.FixTitle, mEdits) then
    begin
      mAlternatives := 1;
    end
    else
    begin
      Exit;
    end;
  finally
    mTree.Free;
  end;
  AExplanation.FixEdits := mEdits;
  AExplanation.FixAlternatives := mAlternatives;
  AExplanation.FixDiff := DiffOf(AExplanation.Message.FileName, ASource.Text, mEdits);
end;

{ Erklärung }

/// <summary>Erklärung zu AMessage; AFile ist, was zu ihrer Datei schon bekannt ist.</summary>
function ExplanationOf(const ARequest: TCompilerExplainRequest; const AMessage: TCompilerExplainMessage;
  var AFile: TExplainFile): TCompilerExplanation;
var
  mSource: TMessageSource;
begin
  Result := Default(TCompilerExplanation);
  Result.Message := AMessage;
  Result.Known := TCompilerMessageCatalog.TryFind(AMessage.Code, ARequest.Language, Result.Entry);
  TCompilerPitfalls.IsFollowUp(AMessage.Code, AFile.Codes, Result.FollowUpOf);
  mSource := SourceOf(ARequest, AMessage, AFile, Result);
  Result.Traps := TrapsOf(ARequest, AMessage, mSource);
  Result.Rules := RulesOf(AMessage.Code, Result.Traps, ARequest.Rules);
  Result.DocWiki := TCompilerMessageCatalog.DocWikiUrl(AMessage.Code, ARequest.DelphiVersion);
  if (mSource.Line >= 0) and not ARequest.WithoutFixes then
  begin
    AddSafeFix(ARequest, Result, mSource);
  end;
end;

{ TCompilerExplainer }

class function TCompilerExplainer.Explain(const ARequest: TCompilerExplainRequest): TArray<TCompilerExplanation>;
var
  mFiles: TDictionary<string, TExplainFile>;
  mFile: TExplainFile;
  mKey: string;
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ARequest.Messages));
  mFiles := TDictionary<string, TExplainFile>.Create;
  try
    for mIndex := 0 to High(ARequest.Messages) do
    begin
      mKey := TPathKeys.KeyOf(ARequest.Messages[mIndex].FileName);
      if not mFiles.TryGetValue(mKey, mFile) then
      begin
        mFile := Default(TExplainFile);
      end;
      Result[mIndex] := ExplanationOf(ARequest, ARequest.Messages[mIndex], mFile);
      mFile.Codes := mFile.Codes + [ARequest.Messages[mIndex].Code];
      mFiles.AddOrSetValue(mKey, mFile);
    end;
  finally
    mFiles.Free;
  end;
end;

class function TCompilerExplainer.UnifiedDiff(const AFileName, AText: string; const AEdits: TArray<TTextEdit>): string;
begin
  Result := DiffOf(AFileName, AText, AEdits);
end;

class function TCompilerExplainer.Explains(const ACode: string): Boolean;
var
  mEntry: TCompilerMessageEntry;
begin
  Result := (ACode <> '') and (TCompilerMessageCatalog.TryFind(ACode, TTextLanguage.English, mEntry) or
    TCompilerPitfalls.Knows(ACode));
end;

end.
