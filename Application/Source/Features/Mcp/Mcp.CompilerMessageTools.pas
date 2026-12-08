unit Mcp.CompilerMessageTools;

// MCP-Werkzeug explain_compiler_message (#2621): erklärt Compilermeldungen an ihrer Stelle für KI-Assistenten.
// Je Meldung die allgemeine Erklärung aus TCompilerMessageCatalog, die Fallen (zuerst die mit Merkmal an der Stelle:
// die des Projekts aus compiler.trapCatalog, dann die eingebauten aus TCompilerPitfalls), die Atlas-Regeln, die die
// Meldung schon beim Tippen bringen (Falle und "compilerCodes" des Regelkatalogs), und eine Korrektur: als vereinigter
// Diff, wenn sie sicher ist (TCompilerFixes, TCompilerPitfallFixes), sonst als Text. Mehrere Meldungen in einem
// Aufruf (messages, z. B. die Ausgabe von build_project); Folgefehler (E2250 nach E2003/E2010 in derselben Datei) sind
// markiert. Steht der Name aus der Meldung nicht mehr in ihrer Zeile, weil die Datei seit dem Build geändert wurde,
// sucht das Werkzeug ihn in der Nähe und sagt das.
// Die Auswertung macht TCompilerExplainer (Atlas.Common.Compiler.Explain), dieselbe Funktion wie hinter dem Dialog
// „Erklären“ im Plugin (#2618); hier stehen nur die Argumente und die Darstellung als Markdown bzw. JSON.

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Compiler.Explain,
  Atlas.Common.Compiler.TrapCatalog,
  Mcp.Contract.CompilerFixes,
  Mcp.Contract.RuleDocs,
  Mcp.IndexTools;

type
  /// <summary>Eine Compilermeldung; Line und Column ab 1, 0 = ohne.</summary>
  TMcpCompilerMessage = Atlas.Common.Compiler.Explain.TCompilerExplainMessage;

  TMcpExplainRequest = record
    Messages: TArray<TMcpCompilerMessage>;
    /// <summary>BDS-Version für die DocWiki-Links; '' für die neueste.</summary>
    DelphiVersion: string;
    Json: Boolean;
    /// <summary>Liest den Quelltext zu FileName einer Meldung; nil oder False = ohne Stelle.</summary>
    ReadText: TMcpReadText;
    /// <summary>Sichere Korrekturen zu einer Meldung; nil = nur die Korrekturen der Fallen.</summary>
    CompilerFixes: IMcpCompilerFixes;
    /// <summary>Regelkatalog für die Regeln, die eine Meldung vorwegnehmen; nil = nur die Regeln der Fallen.
    /// </summary>
    RuleDocs: IMcpRuleDocs;
    /// <summary>Fallenkatalog des Projekts (compiler.trapCatalog); leer = nur die eingebauten Fallen.</summary>
    ProjectTraps: TProjectTrapCatalog;
  end;

  TMcpCompilerMessageTools = class
  public
    /// <summary>Meldungen aus den Argumenten: messages (Array) oder code/message/file/line/column. EMcpToolError ohne
    /// Meldung.</summary>
    class function MessagesOf(const AArguments: TJSONObject): TArray<TMcpCompilerMessage>; static;
    /// <summary>Antwort des Werkzeugs als Markdown bzw. JSON.</summary>
    class function Explain(const ARequest: TMcpExplainRequest): string; static;
    /// <summary>Kennt Atlas zu ACode eine Erklärung (Katalog oder Falle)? Für den Hinweis in build_project.
    /// </summary>
    class function Explains(const ACode: string): Boolean; static;
    /// <summary>Sichere Korrekturen über AFixes für die gemeinsame Funktion (TCompilerExplainer); nil ohne AFixes.
    /// </summary>
    class function FixesPort(const AFixes: IMcpCompilerFixes): TCompilerExplainFixes; static;
    /// <summary>Regeln mit der Meldung in "compilerCodes" über ARuleDocs; nil ohne ARuleDocs.</summary>
    class function RulesPort(const ARuleDocs: IMcpRuleDocs): TCompilerExplainRules; static;
    /// <summary>Fallen des Projekts aus der Einstellung compiler.trapCatalog (ASetting), relativ zum Ordner der
    /// atlas.json (AConfigFolder), gelesen über AReadText.</summary>
    class function ProjectTraps(const ASetting, AConfigFolder: string; const AReadText: TMcpReadText):
      TProjectTrapCatalog; static;
  end;

implementation

uses
  System.StrUtils,
  // Inline-Funktionen von TJSONArray und TJSONObject (H2443).
  System.Generics.Collections,
  Atlas.Text.Json,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Compiler.ExplainJson,
  Atlas.Common.Compiler.MessageCatalog,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Localization.Texts,
  Mcp.Server;

type
{$SCOPEDENUMS ON}
  TExplainText = (NoMessage, FollowUp, LineShifted, Likely, SafeFix, Fix, RulesWhileTyping, OtherCauses,
    Example, ExampleGood, DocWiki, Unknown, TrapNotes);
{$SCOPEDENUMS OFF}

const
  cHeading = '## %s – %s';

  cTexts: array[TExplainText] of TAtlasText = (
    (De: 'Keine Meldung: code, message oder messages angeben.'; En: 'No message: give code, message or messages.'),
    (De: 'Folgefehler von %s weiter oben; zuerst jene Meldung beheben.';
     En: 'Follow-up error of %s further up; fix that message first.'),
    (De: 'Die Datei hat sich seit dem Build geändert: Die Stelle steht jetzt in Zeile %d.';
     En: 'The file has changed since the build: the place is now in line %d.'),
    (De: 'Wahrscheinlich: %s (%s). %s'; En: 'Likely: %s (%s). %s'),
    (De: 'Korrektur (sicher): %s'; En: 'Fix (safe): %s'),
    (De: 'Korrektur: %s'; En: 'Fix: %s'),
    (De: 'Regel beim Tippen: %s'; En: 'Rule while typing: %s'),
    (De: 'Weitere Ursachen: %s'; En: 'Other causes: %s'),
    (De: 'Beispiel falsch:'; En: 'Example wrong:'),
    (De: 'Richtig:'; En: 'Right:'),
    (De: 'DocWiki: %s'; En: 'DocWiki: %s'),
    (De: 'Zu %s kennt Atlas keine Erklärung; die Beschreibung steht im DocWiki.';
     En: 'Atlas knows no explanation for %s; the DocWiki has the description.'),
    (De: 'Hinweis zum Fallenkatalog des Projekts: %s'; En: 'Note on the project trap catalog: %s'));

{ Anbindung an die gemeinsame Funktion }

/// <summary>Sichere Korrekturen über AFixes; nil ohne.</summary>
function BuildFixesPort(const AFixes: IMcpCompilerFixes): TCompilerExplainFixes;
begin
  Result := nil;
  if AFixes = nil then
  begin
    Exit;
  end;
  Result :=
    function(const AText: string; const AQuery: TCompilerFixQuery): TArray<TCompilerSafeFix>
    var
      mMessage: TMcpFixMessage;
      mFixes: TArray<TMcpCompilerFix>;
      mIndex: Integer;
    begin
      mMessage := Default(TMcpFixMessage);
      mMessage.Code := AQuery.Code;
      mMessage.Line := AQuery.Line;
      mMessage.Column := AQuery.Column;
      mMessage.Text := AQuery.Text;
      mFixes := AFixes.Fixes(AText, mMessage);
      Result := nil;
      SetLength(Result, Length(mFixes));
      for mIndex := 0 to High(mFixes) do
      begin
        Result[mIndex].Title := mFixes[mIndex].Title;
        Result[mIndex].Edits := mFixes[mIndex].Edits;
        Result[mIndex].Preferred := mFixes[mIndex].Preferred;
      end;
    end;
end;

/// <summary>Regeln mit ACode in "compilerCodes" über ARuleDocs; nil ohne.</summary>
function BuildRulesPort(const ARuleDocs: IMcpRuleDocs): TCompilerExplainRules;
begin
  Result := nil;
  if ARuleDocs = nil then
  begin
    Exit;
  end;
  Result :=
    function(const ACode: string): TArray<string>
    var
      mRule: TFindingRuleInfo;
    begin
      Result := nil;
      for mRule in ARuleDocs.Rules(TAtlasLocale.Code(TTextLanguage.English)) do
      begin
        if IndexText(ACode, mRule.CompilerCodes) >= 0 then
        begin
          Result := Result + [mRule.Id];
        end;
      end;
    end;
end;

/// <summary>Quelltext über AReadText; nil ohne.</summary>
function ReadPort(const AReadText: TMcpReadText): TDocumentReadText;
begin
  Result := nil;
  if not Assigned(AReadText) then
  begin
    Exit;
  end;
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := AReadText(AFileName, AText);
    end;
end;

function SharedRequest(const ARequest: TMcpExplainRequest): TCompilerExplainRequest;
begin
  Result := TCompilerExplainRequest.Create(ARequest.Messages, TAtlasLocale.Language);
  Result.DelphiVersion := ARequest.DelphiVersion;
  Result.ReadText := ReadPort(ARequest.ReadText);
  Result.Fixes := BuildFixesPort(ARequest.CompilerFixes);
  Result.Rules := BuildRulesPort(ARequest.RuleDocs);
  Result.ProjectTraps := ARequest.ProjectTraps.Traps;
end;

{ Markdown }

function Location(const AMessage: TMcpCompilerMessage): string;
begin
  Result := '';
  if AMessage.FileName <> '' then
  begin
    Result := ' (' + ExtractFileName(AMessage.FileName.Replace('\', PathDelim).Replace('/', PathDelim));
    if AMessage.Line > 0 then
    begin
      Result := Result + ':' + IntToStr(AMessage.Line);
    end;
    Result := Result + ')';
  end;
end;

function MessageName(const AExplanation: TCompilerExplanation): string;
begin
  Result := AExplanation.Message.Text;
  if AExplanation.Known then
  begin
    Result := AExplanation.Entry.Name;
  end;
end;

procedure AddTrapLines(ALines: TStringBuilder; const AExplanation: TCompilerExplanation);
var
  mTrap: TCompilerExplainedTrap;
  mOthers: TArray<string>;
  mFirst: Boolean;
begin
  mOthers := nil;
  mFirst := True;
  for mTrap in AExplanation.Traps do
  begin
    if mTrap.Marked and mFirst then
    begin
      ALines.AppendLine(cTexts[TExplainText.Likely].Fmt([mTrap.Title, mTrap.Evidence, mTrap.Reason]));
      if AExplanation.FixDiff = '' then
      begin
        ALines.AppendLine(cTexts[TExplainText.Fix].Fmt([mTrap.Fix]));
      end;
      mFirst := False;
    end
    else
    begin
      mOthers := mOthers + [mTrap.Title];
    end;
  end;
  if AExplanation.Known then
  begin
    mOthers := mOthers + [AExplanation.Entry.Cause];
  end;
  if mOthers <> nil then
  begin
    ALines.AppendLine(cTexts[TExplainText.OtherCauses].Fmt([string.Join('; ', mOthers)]));
  end;
end;

procedure AddFixLines(ALines: TStringBuilder; const AExplanation: TCompilerExplanation);
begin
  if AExplanation.FixDiff <> '' then
  begin
    ALines.AppendLine(cTexts[TExplainText.SafeFix].Fmt([AExplanation.FixTitle]));
    ALines.AppendLine('```diff');
    ALines.AppendLine(AExplanation.FixDiff);
    ALines.AppendLine('```');
  end;
end;

procedure AddExample(ALines: TStringBuilder; const AExplanation: TCompilerExplanation);
begin
  if AExplanation.Known and not AExplanation.HasMarked then
  begin
    ALines.AppendLine(cTexts[TExplainText.Example].Text);
    ALines.AppendLine('```pascal');
    ALines.AppendLine(AExplanation.Entry.Bad);
    ALines.AppendLine('```');
    ALines.AppendLine(cTexts[TExplainText.ExampleGood].Text);
    ALines.AppendLine('```pascal');
    ALines.AppendLine(AExplanation.Entry.Good);
    ALines.AppendLine('```');
  end;
end;

procedure AddMarkdown(ALines: TStringBuilder; const AExplanation: TCompilerExplanation);
begin
  ALines.AppendLine(Format(cHeading, [AExplanation.Message.Code, MessageName(AExplanation)]) +
    Location(AExplanation.Message));
  if AExplanation.Known then
  begin
    ALines.AppendLine(AExplanation.Entry.Description);
  end
  else if AExplanation.Traps = nil then
  begin
    ALines.AppendLine(cTexts[TExplainText.Unknown].Fmt([AExplanation.Message.Code]));
  end;
  if AExplanation.FollowUpOf <> '' then
  begin
    ALines.AppendLine(cTexts[TExplainText.FollowUp].Fmt([AExplanation.FollowUpOf]));
  end;
  if AExplanation.LineNow > 0 then
  begin
    ALines.AppendLine(cTexts[TExplainText.LineShifted].Fmt([AExplanation.LineNow]));
  end;
  AddFixLines(ALines, AExplanation);
  AddTrapLines(ALines, AExplanation);
  if AExplanation.Rules <> nil then
  begin
    ALines.AppendLine(cTexts[TExplainText.RulesWhileTyping].Fmt([string.Join(', ', AExplanation.Rules)]));
  end;
  AddExample(ALines, AExplanation);
  ALines.AppendLine(cTexts[TExplainText.DocWiki].Fmt([AExplanation.DocWiki]));
end;

function Markdown(const AExplanations: TArray<TCompilerExplanation>; const ANotes: TArray<string>): string;
var
  mIndex: Integer;
  mNote: string;
  mLines: TStringBuilder;
begin
  mLines := TStringBuilder.Create;
  try
    for mIndex := 0 to High(AExplanations) do
    begin
      if mIndex > 0 then
      begin
        mLines.AppendLine;
      end;
      AddMarkdown(mLines, AExplanations[mIndex]);
    end;
    for mNote in ANotes do
    begin
      mLines.AppendLine;
      mLines.AppendLine(cTexts[TExplainText.TrapNotes].Fmt([mNote]));
    end;
    Result := TrimRight(mLines.ToString);
  finally
    mLines.Free;
  end;
end;

{ TMcpCompilerMessageTools }

class function TMcpCompilerMessageTools.MessagesOf(const AArguments: TJSONObject): TArray<TMcpCompilerMessage>;
begin
  Result := TCompilerExplainJson.MessagesOf(AArguments);
  if Result = nil then
  begin
    raise EMcpToolError.Create(cTexts[TExplainText.NoMessage].Text);
  end;
end;

class function TMcpCompilerMessageTools.Explain(const ARequest: TMcpExplainRequest): string;
var
  mExplanations: TArray<TCompilerExplanation>;
  mRoot: TJSONObject;
begin
  mExplanations := TCompilerExplainer.Explain(SharedRequest(ARequest));
  if not ARequest.Json then
  begin
    Exit(Markdown(mExplanations, ARequest.ProjectTraps.Notes));
  end;
  mRoot := TCompilerExplainJson.Answer(mExplanations, ARequest.ProjectTraps.Notes, False);
  try
    Result := mRoot.Format(2);
  finally
    mRoot.Free;
  end;
end;

class function TMcpCompilerMessageTools.Explains(const ACode: string): Boolean;
begin
  Result := TCompilerExplainer.Explains(ACode);
end;

class function TMcpCompilerMessageTools.FixesPort(const AFixes: IMcpCompilerFixes): TCompilerExplainFixes;
begin
  Result := BuildFixesPort(AFixes);
end;

class function TMcpCompilerMessageTools.RulesPort(const ARuleDocs: IMcpRuleDocs): TCompilerExplainRules;
begin
  Result := BuildRulesPort(ARuleDocs);
end;

class function TMcpCompilerMessageTools.ProjectTraps(const ASetting, AConfigFolder: string;
  const AReadText: TMcpReadText): TProjectTrapCatalog;
begin
  Result := TProjectTrapCatalogs.LoadSetting(ASetting, AConfigFolder, ReadPort(AReadText));
end;

initialization
  TAtlasTextTables.Add('Mcp.CompilerMessageTools', cTexts);

end.
