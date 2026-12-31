/// <summary>Schreibt die Erklärung einer Compilermeldung als JSON (#2621) für MCP und Plugin, auf Wunsch mit
/// WorkspaceEdit der Korrektur.</summary>
/// <remarks>
/// JSON zur Erklärung einer Compilermeldung (#2621, #2618): eine Form für das MCP-Werkzeug explain_compiler_message
/// (format json) und die Antwort von atlas.server.explainCompilerMessage im Plugin; beide rufen dieselbe Funktion
/// (TCompilerExplainer) und schreiben sie über diese Unit, damit sie dieselben Inhalte liefern. Das Plugin bekommt
/// zusätzlich die Änderung der sicheren Korrektur als WorkspaceEdit (AWithEdit).
/// Je Meldung: code, file, line, known (mit name, description, cause, bad, good), followUpOf, lineNow, sourceLine,
/// traps (pitfalls: id, title, marked, evidence, reason, fix, rule, project), rules, fix (title, safe, diff, edit),
/// docWiki.</remarks>
unit Atlas.Common.Compiler.ExplainJson;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Compiler.Explain;

type
  TCompilerExplainJson = class
  public
    /// <summary>Eine Meldung aus message oder text, code (sonst aus dem Text), file, line und column (ab 1).</summary>
    class function MessageOf(const AObject: TJSONObject): TCompilerExplainMessage; static;
    /// <summary>Meldungen aus messages (Array) oder die eine aus den Feldern von AArguments selbst; diese nur mit
    /// Code, sonst nil.</summary>
    class function MessagesOf(const AArguments: TJSONObject): TArray<TCompilerExplainMessage>; static;
    /// <summary>Eine Erklärung als Objekt; der Aufrufer übernimmt es.</summary>
    class function Explanation(const AExplanation: TCompilerExplanation; AWithEdit: Boolean): TJSONObject; static;
    /// <summary>{"messages": [...]} und mit ANotes (Hinweise zum Fallenkatalog des Projekts) "notes"; der Aufrufer
    /// übernimmt das Objekt.</summary>
    class function Answer(const AExplanations: TArray<TCompilerExplanation>; const ANotes: TArray<string>;
      AWithEdit: Boolean): TJSONObject; static;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray und TJSONObject (H2443)
  Atlas.Text.Json,
  Atlas.Common.Compiler.MessageCatalog,
  Atlas.Common.JsonRpc.ApplyEdit;

function TrapJson(const ATrap: TCompilerExplainedTrap): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', ATrap.Id);
  Result.AddPair('title', ATrap.Title);
  Result.AddPair('marked', TJSONBool.Create(ATrap.Marked));
  if ATrap.Marked then
  begin
    Result.AddPair('evidence', ATrap.Evidence);
  end;
  Result.AddPair('reason', ATrap.Reason);
  Result.AddPair('fix', ATrap.Fix);
  if ATrap.Rule <> '' then
  begin
    Result.AddPair('rule', ATrap.Rule);
  end;
  if ATrap.FromProject then
  begin
    Result.AddPair('project', TJSONBool.Create(True));
  end;
end;

procedure AddCatalog(AItem: TJSONObject; const AExplanation: TCompilerExplanation);
begin
  AItem.AddPair('known', TJSONBool.Create(AExplanation.Known));
  if AExplanation.Known then
  begin
    AItem.AddPair('name', AExplanation.Entry.Name);
    AItem.AddPair('description', AExplanation.Entry.Description);
    AItem.AddPair('cause', AExplanation.Entry.Cause);
    AItem.AddPair('bad', AExplanation.Entry.Bad);
    AItem.AddPair('good', AExplanation.Entry.Good);
  end;
end;

function FixJson(const AExplanation: TCompilerExplanation; AWithEdit: Boolean): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('title', AExplanation.FixTitle);
  Result.AddPair('safe', TJSONBool.Create(AExplanation.FixAlternatives = 1));
  Result.AddPair('diff', AExplanation.FixDiff);
  if AWithEdit then
  begin
    Result.AddPair('edit', TApplyEdit.TextEdits(AExplanation.Message.FileName, AExplanation.FixEdits));
  end;
end;

{ TCompilerExplainJson }

class function TCompilerExplainJson.MessageOf(const AObject: TJSONObject): TCompilerExplainMessage;
begin
  Result := Default(TCompilerExplainMessage);
  Result.Text := AObject.GetValue<string>('message', AObject.GetValue<string>('text', ''));
  Result.Code := UpperCase(Trim(AObject.GetValue<string>('code', '')));
  if Result.Code = '' then
  begin
    Result.Code := TCompilerMessageCatalog.CodeOf(Result.Text);
  end;
  Result.FileName := AObject.GetValue<string>('file', '');
  Result.Line := AObject.GetValue<Integer>('line', 0);
  Result.Column := AObject.GetValue<Integer>('column', 0);
end;

class function TCompilerExplainJson.MessagesOf(const AArguments: TJSONObject): TArray<TCompilerExplainMessage>;
var
  mItems: TJSONArray;
  mItem: TJSONValue;
  mMessage: TCompilerExplainMessage;
begin
  Result := nil;
  if AArguments = nil then
  begin
    Exit;
  end;
  if AArguments.TryGetValue<TJSONArray>('messages', mItems) then
  begin
    for mItem in mItems do
    begin
      if mItem is TJSONObject then
      begin
        Result := Result + [MessageOf(TJSONObject(mItem))];
      end;
    end;
    Exit;
  end;
  mMessage := MessageOf(AArguments);
  if mMessage.Code <> '' then
  begin
    Result := [mMessage];
  end;
end;

class function TCompilerExplainJson.Explanation(const AExplanation: TCompilerExplanation; AWithEdit: Boolean):
  TJSONObject;
var
  mTraps: TJSONArray;
  mTrap: TCompilerExplainedTrap;
begin
  Result := TJSONObject.Create;
  Result.AddPair('code', AExplanation.Message.Code);
  Result.AddPair('file', AExplanation.Message.FileName);
  Result.AddPair('line', TJSONNumber.Create(AExplanation.Message.Line));
  AddCatalog(Result, AExplanation);
  if AExplanation.FollowUpOf <> '' then
  begin
    Result.AddPair('followUpOf', AExplanation.FollowUpOf);
  end;
  if AExplanation.LineNow > 0 then
  begin
    Result.AddPair('lineNow', TJSONNumber.Create(AExplanation.LineNow));
  end;
  TJsonBuild.AddText(Result, 'sourceLine', AExplanation.SourceLine);
  mTraps := TJSONArray.Create;
  Result.AddPair('pitfalls', mTraps);
  for mTrap in AExplanation.Traps do
  begin
    mTraps.AddElement(TrapJson(mTrap));
  end;
  Result.AddPair('rules', TJsonBuild.Strings(AExplanation.Rules));
  if AExplanation.FixDiff <> '' then
  begin
    Result.AddPair('fix', FixJson(AExplanation, AWithEdit));
  end;
  Result.AddPair('docWiki', AExplanation.DocWiki);
end;

class function TCompilerExplainJson.Answer(const AExplanations: TArray<TCompilerExplanation>;
  const ANotes: TArray<string>; AWithEdit: Boolean): TJSONObject;
var
  mItems: TJSONArray;
  mExplanation: TCompilerExplanation;
begin
  Result := TJSONObject.Create;
  mItems := TJSONArray.Create;
  Result.AddPair('messages', mItems);
  for mExplanation in AExplanations do
  begin
    mItems.AddElement(Explanation(mExplanation, AWithEdit));
  end;
  if ANotes <> nil then
  begin
    Result.AddPair('notes', TJsonBuild.Strings(ANotes));
  end;
end;

end.
