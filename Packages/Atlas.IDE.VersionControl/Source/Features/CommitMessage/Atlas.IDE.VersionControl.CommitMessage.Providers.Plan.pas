/// <summary>TAtlasCommitMessagePlan: erste Zeile, Serverantwort, Füllen des Commit-Dialogs und Anfrage an den
/// KI-Anbieter (#2587).</summary>
/// <remarks>Reine Rechnung hinter IAtlasCommitMessagePlan; ohne Zustand.</remarks>
unit Atlas.IDE.VersionControl.CommitMessage.Providers.Plan;

interface

uses
  Atlas.IDE.Base.Foundation.AiText,
  Atlas.IDE.Base.Foundation.IssueWork,
  Atlas.IDE.VersionControl.CommitMessage.Contract;

type
  /// <summary>IAtlasCommitMessagePlan.</summary>
  TAtlasCommitMessagePlan = class(TInterfacedObject, IAtlasCommitMessagePlan)
  private
    /// <inheritdoc/>
    function FirstLine(const AIssue: TAtlasCommitIssue): string;
    /// <inheritdoc/>
    function Arguments(const AUri, AFirstLine: string): string;
    /// <inheritdoc/>
    function Read(const AJson: string): TAtlasCommitSuggestion;
    /// <inheritdoc/>
    function MayFill(const AField: string; const AIssue: TAtlasCommitIssue): Boolean;
    /// <inheritdoc/>
    function RefineRequest(const AText, AFileName: string; const AFiles: TArray<string>): TAtlasAiTextRequest;
    /// <inheritdoc/>
    function Refined(const AAnswer: string): string;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Text.Lines;

const
  /// <summary>Höchstens so viele Tokens darf die verfeinerte Nachricht haben.</summary>
  cMaxTokens = 1200;
  /// <summary>Anfang und Ende eines Codezauns.</summary>
  cFence = '```';
  /// <summary>Anweisung an den Anbieter; die Nachricht folgt als Aufgabe.</summary>
  cInstructions =
    'You improve the draft of a version control commit message for a Delphi project. The draft lists changed symbols ' +
    'per unit. Rewrite it so that a reviewer quickly understands what changed. Rules: Answer in the language of the ' +
    'draft. Keep the first line unchanged; only if it is empty, write a short summary there. Leave the second line ' +
    'empty. Keep unit, class, method and setting names exactly as written. Group related changes, use at most ten ' +
    'list items starting with "- ". State only what the draft says; do not invent reasons, effects or issue ' +
    'numbers. Answer with the commit message only, without code fences or remarks.';

{ TAtlasCommitMessagePlan }

function TAtlasCommitMessagePlan.FirstLine(const AIssue: TAtlasCommitIssue): string;
var
  mTitle: string;
begin
  mTitle := TTextLines.CollapseSpace(AIssue.Title);
  if AIssue.Prefix <> '' then
  begin
    Result := AIssue.Prefix + mTitle;
  end
  else if (mTitle <> '') and (AIssue.Key <> '') then
  begin
    Result := Format('%s (%s)', [mTitle, AIssue.Key]);
  end
  else
  begin
    Result := mTitle + AIssue.Key;
  end;
end;

function TAtlasCommitMessagePlan.Arguments(const AUri, AFirstLine: string): string;
var
  mObject: TJSONObject;
begin
  mObject := TJSONObject.Create;
  mObject.AddPair('uri', AUri);
  TJsonBuild.AddText(mObject, 'title', AFirstLine);
  Result := '[' + TJsonBuild.TextAndFree(mObject) + ']';
end;

function TAtlasCommitMessagePlan.Read(const AJson: string): TAtlasCommitSuggestion;
var
  mAnswer: TJSONObject;
begin
  Result := Default(TAtlasCommitSuggestion);
  Result.Status := TAtlasCommitSuggestionStatus.Failed;
  mAnswer := TJsonRead.ParseObject(AJson);
  if mAnswer = nil then
  begin
    Exit;
  end;
  try
    Result.Text := TTextLines.NormalizeLineBreaks(TJsonRead.Text(mAnswer, 'text'), #13#10);
    Result.Files := TJsonRead.Strings(mAnswer, 'files');
    Result.Reason := TJsonRead.Text(mAnswer, 'message');
    if not TJsonRead.Flag(mAnswer, 'vcs') then
    begin
      Result.Status := TAtlasCommitSuggestionStatus.NoVcs;
    end
    else if TJsonRead.Flag(mAnswer, 'empty') then
    begin
      Result.Status := TAtlasCommitSuggestionStatus.Empty;
    end
    else
    begin
      Result.Status := TAtlasCommitSuggestionStatus.Ready;
    end;
  finally
    mAnswer.Free;
  end;
end;

function TAtlasCommitMessagePlan.MayFill(const AField: string; const AIssue: TAtlasCommitIssue): Boolean;
var
  mField: string;
begin
  mField := Trim(AField);
  Result := (mField = '') or (mField = Trim(AIssue.Prefix));
end;

function TAtlasCommitMessagePlan.RefineRequest(const AText, AFileName: string;
  const AFiles: TArray<string>): TAtlasAiTextRequest;
begin
  Result.Instructions := cInstructions;
  Result.Task := AText;
  Result.MaxTokens := cMaxTokens;
  Result.FileName := AFileName;
  Result.Files := AFiles;
end;

function TAtlasCommitMessagePlan.Refined(const AAnswer: string): string;
var
  mText: string;
  mLines: TArray<string>;
begin
  mText := Trim(AAnswer);
  if mText.StartsWith(cFence) then
  begin
    // Die erste Zeile ist der Zaun, gegebenenfalls mit Sprache.
    mLines := TTextLines.SplitLines(mText);
    mText := Trim(TTextLines.JoinLines(Copy(mLines, 1, Length(mLines) - 1), #10));
    if mText.EndsWith(cFence) then
    begin
      mText := Trim(mText.Substring(0, mText.Length - Length(cFence)));
    end;
  end;
  Result := TTextLines.NormalizeLineBreaks(mText, #13#10);
end;

end.
