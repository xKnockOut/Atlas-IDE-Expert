/// <summary>„Regel daraus …“ ohne VCL und Open Tools API: Vorschlag des Servers, Entwurf, Dialog und Eintrag in
/// "rules".</summary>
/// <remarks>
/// „Regel daraus …“ (#2609) im Kontextmenü des Editors und in der Palette, ohne VCL und Open Tools API: fragt den
/// Server (atlas.server.ruleExample) nach dem Symbol oder der uses-Klausel an der Stelle des Cursors, macht daraus
/// einen Entwurf (Atlas.IDE.Rules.RuleFromExample.Internals.Draft), zeigt den Dialog mit dem Probelauf des Entwurfs und
/// trägt ihn in "rules" der Projektdatei ein, ohne Projekt in die globale Datei (mit Hinweis). Auf Wunsch öffnet sich
/// danach der Regel-Editor bei der Regel. Server, Dateien, Dialog und Meldungsansicht reicht die Shell des Moduls
/// herein (TAtlasRuleFromExampleServices).</remarks>
unit Atlas.IDE.Rules.RuleFromExample.Command;

interface

uses
  Atlas.IDE.Rules.RuleFromExample.Contract;

type
  TAtlasRuleFromExampleCommand = class
  public const
    cCommand = 'atlas.server.ruleExample';
    /// <summary>Frist der Anfrage; die Auflösung liest nur eine Datei.</summary>
    cTimeoutMs = 20000;
  public
    /// <summary>Argumente für atlas.server.ruleExample als JSON-Text; Zeile und Zeichen ab 0.</summary>
    class function ArgumentsJson(const AFileName: string; ALine, ACharacter: Integer): string; static;
    /// <summary>Antwort des Servers lesen; False bei Text, der keine Antwort ist.</summary>
    class function ParseAnswer(const AAnswer: string; out AExample: TAtlasRuleExample): Boolean; static;
    /// <summary>Server nach der Stelle des Cursors fragen und mit der Antwort weitermachen (Offer).</summary>
    class procedure Run(const AServices: TAtlasRuleFromExampleServices); static;
    /// <summary>Entwurf zu AExample im Dialog zeigen und, wenn gewünscht, eintragen.</summary>
    class procedure Offer(const AServices: TAtlasRuleFromExampleServices; const AExample: TAtlasRuleExample);
      static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.IDE.Rules.RuleFromExample.Internals.Draft,
  Atlas.IDE.Rules.RuleFromExample.Internals.Texts;

const
  cKinds: array[TAtlasRuleExampleKind] of string = ('none', 'symbol', 'uses');

/// <summary>Art zum Text der Antwort; None bei unbekanntem Text.</summary>
function KindOf(const AText: string): TAtlasRuleExampleKind;
var
  mKind: TAtlasRuleExampleKind;
begin
  Result := TAtlasRuleExampleKind.None;
  for mKind := Low(TAtlasRuleExampleKind) to High(TAtlasRuleExampleKind) do
  begin
    if SameText(cKinds[mKind], AText) then
    begin
      Exit(mKind);
    end;
  end;
end;

/// <summary>Einstellungen, in die der Eintrag geht, und wie er hineinkommt: das Projekt, ohne Projekt die globale
/// Datei.</summary>
procedure TargetOf(const AServices: TAtlasRuleFromExampleServices; out ATarget: TAtlasRuleDraftTarget;
  out ARules: string; out AWrite: TAtlasRuleExampleWrite);
begin
  ATarget := Default(TAtlasRuleDraftTarget);
  ATarget.FileName := AServices.ProjectFile();
  if ATarget.FileName <> '' then
  begin
    ARules := AServices.ProjectRules();
    AWrite := AServices.WriteProject;
    Exit;
  end;
  ATarget.IsGlobal := True;
  ATarget.FileName := AServices.GlobalFile();
  ARules := AServices.GlobalRules();
  AWrite := AServices.WriteGlobal;
end;

/// <summary>Entwurf in die Datei schreiben und melden; False, wenn er nicht zu schreiben war. Die Datei und ihre
/// Regeln liest TargetOf erst jetzt: Während der Dialog offen war, kann sich die Datei geändert haben.</summary>
function WriteDraft(const AServices: TAtlasRuleFromExampleServices; const ADraft: TAtlasRuleDraft): Boolean;
var
  mTarget: TAtlasRuleDraftTarget;
  mRules, mPath, mJson, mFile: string;
  mWrite: TAtlasRuleExampleWrite;
begin
  TargetOf(AServices, mTarget, mRules, mWrite);
  mFile := ExtractFileName(mTarget.FileName);
  Result := TAtlasRuleDrafts.Merge(mRules, ADraft, mPath, mJson) and mWrite(mPath, mJson);
  if not Result then
  begin
    AServices.Message(TAtlasRuleFromExampleStrings.Fmt(TAtlasRuleFromExampleTextId.NotWritten, [mFile]));
  end
  else if mTarget.IsGlobal then
  begin
    AServices.Message(TAtlasRuleFromExampleStrings.Fmt(TAtlasRuleFromExampleTextId.AddedGlobal,
      [Trim(ADraft.Name), mFile]));
  end
  else
  begin
    AServices.Message(TAtlasRuleFromExampleStrings.Fmt(TAtlasRuleFromExampleTextId.Added,
      [Trim(ADraft.Name), ADraft.RuleId, mFile]));
  end;
end;

/// <summary>Probelauf zum Entwurf: der Dienst der Shell mit dem Eintrag nur aus dem Entwurf, damit die Treffer ihm
/// allein gehören; nil für einen unbrauchbaren Entwurf.</summary>
function ProbeOf(const AStart: TAtlasRuleProbeStart): TAtlasRuleDraftNewRun;
begin
  Result :=
    function(const ADraft: TAtlasRuleDraft): IAtlasRuleDraftRun
    begin
      Result := nil;
      if ADraft.IsUsable then
      begin
        Result := AStart(ADraft.RuleId, TAtlasRuleDrafts.ProbeEntry(ADraft));
      end;
    end;
end;

{ TAtlasRuleFromExampleCommand }

class function TAtlasRuleFromExampleCommand.ArgumentsJson(const AFileName: string; ALine, ACharacter: Integer): string;
var
  mArguments: TJSONObject;
  mList: TJSONArray;
begin
  mArguments := TJSONObject.Create;
  mArguments.AddPair('file', AFileName);
  mArguments.AddPair('line', TJSONNumber.Create(ALine));
  mArguments.AddPair('character', TJSONNumber.Create(ACharacter));
  mList := TJSONArray.Create;
  mList.AddElement(mArguments);
  Result := TJsonBuild.TextAndFree(mList);
end;

class function TAtlasRuleFromExampleCommand.ParseAnswer(const AAnswer: string;
  out AExample: TAtlasRuleExample): Boolean;
var
  mAnswer: TJSONObject;
begin
  AExample := Default(TAtlasRuleExample);
  mAnswer := TJsonRead.ParseObject(AAnswer);
  try
    Result := mAnswer <> nil;
    if Result then
    begin
      AExample.Kind := KindOf(TJsonRead.Text(mAnswer, 'kind'));
      AExample.Name := TJsonRead.Text(mAnswer, 'name');
      AExample.Written := TJsonRead.Text(mAnswer, 'written');
      AExample.SymbolKind := TJsonRead.Text(mAnswer, 'symbolKind');
      AExample.FirstArgument := TJsonRead.Text(mAnswer, 'firstArgument');
      AExample.Overloads := TJsonRead.IntOr(mAnswer, 'overloads', 1);
      AExample.DeclaringUnit := TJsonRead.Text(mAnswer, 'unit');
    end;
  finally
    mAnswer.Free;
  end;
end;

class procedure TAtlasRuleFromExampleCommand.Run(const AServices: TAtlasRuleFromExampleServices);
var
  mFile: string;
  mLine, mCharacter: Integer;
  mServices: TAtlasRuleFromExampleServices;
begin
  if not (Assigned(AServices.Caret) and AServices.Caret(mFile, mLine, mCharacter)) then
  begin
    AServices.Message(TAtlasRuleFromExampleStrings.Text(TAtlasRuleFromExampleTextId.NoEditor));
    Exit;
  end;
  mServices := AServices;
  if not AServices.Ask(cCommand, ArgumentsJson(mFile, mLine, mCharacter), cTimeoutMs,
    procedure(AAnswer: string)
    var
      mExample: TAtlasRuleExample;
    begin
      if not ParseAnswer(AAnswer, mExample) then
      begin
        mServices.Message(TAtlasRuleFromExampleStrings.Text(TAtlasRuleFromExampleTextId.NotAvailable));
      end
      else if mExample.Kind = TAtlasRuleExampleKind.None then
      begin
        mServices.Message(TAtlasRuleFromExampleStrings.Text(TAtlasRuleFromExampleTextId.NothingHere));
      end
      else
      begin
        Offer(mServices, mExample);
      end;
    end) then
  begin
    AServices.Message(TAtlasRuleFromExampleStrings.Text(TAtlasRuleFromExampleTextId.NotAvailable));
  end;
end;

class procedure TAtlasRuleFromExampleCommand.Offer(const AServices: TAtlasRuleFromExampleServices;
  const AExample: TAtlasRuleExample);
var
  mDraft: TAtlasRuleDraft;
  mTarget: TAtlasRuleDraftTarget;
  mRules: string;
  mWrite: TAtlasRuleExampleWrite;
  mChoice: TAtlasRuleDraftChoice;
begin
  TargetOf(AServices, mTarget, mRules, mWrite);
  if mTarget.FileName = '' then
  begin
    AServices.Message(TAtlasRuleFromExampleStrings.Text(TAtlasRuleFromExampleTextId.NoSettingsFile));
    Exit;
  end;
  mDraft := TAtlasRuleDrafts.FromExample(AExample, AServices.ActiveNamespace());
  mChoice := AServices.Show(AExample, mDraft, mTarget, ProbeOf(AServices.NewRun));
  if (mChoice <> TAtlasRuleDraftChoice.Cancel) and WriteDraft(AServices, mDraft) and
    (mChoice = TAtlasRuleDraftChoice.WriteAndOpen) then
  begin
    AServices.ShowRule(mDraft.RuleId);
  end;
end;

end.
