/// <summary>Abschnitte des Abgleichs nach einem Delphi-Bau (#3933): Argumente für atlas.server.ruleGaps und ihre
/// Antworten.</summary>
unit Atlas.IDE.Build.RuleGaps.Internals.Steps;

interface

uses
  System.JSON,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.RuleGaps.Contract;

type
  TAtlasRuleGapSteps = record
  public const
    cCommand = 'atlas.server.ruleGaps';
  public
    /// <summary>Argumente [{"action": AAction}]; der Aufrufer ergänzt AOptions und gibt das Array frei.</summary>
    class function NewArguments(const AAction: string; out AOptions: TJSONObject): TJSONArray; static;
    /// <summary>Meldungen mit Nummer und Datei; nur sie lassen sich vergleichen.</summary>
    class function Comparable(const AMessages: TArray<TAtlasCompilerMessage>): TArray<TAtlasCompilerMessage>; static;
    /// <summary>Argumente von "collect" ab Datei AFrom; ADate aus der Antwort davor, '' beim ersten Abschnitt.
    /// </summary>
    class function CollectArguments(const AMessages: TArray<TAtlasCompilerMessage>; const ADelphiVersion: string;
      AFrom: Integer; const ADate: string): string; static;
    /// <summary>Antwort von "collect"; False bei leerer oder unlesbarer Antwort.</summary>
    class function ReadStep(const AText: string; out AStep: TAtlasRuleGapStep): Boolean; static;
  end;

implementation

uses
  // Inline-Funktionen von TJSONArray (H2443).
  System.Generics.Collections,
  Atlas.Text.Json;

/// <summary>Eine Compilermeldung als Argument.</summary>
function MessageJson(const AMessage: TAtlasCompilerMessage): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('code', AMessage.Code);
  Result.AddPair('message', AMessage.Text);
  Result.AddPair('file', AMessage.FileName);
  TJsonBuild.AddNumber(Result, 'line', AMessage.Line);
  TJsonBuild.AddNumber(Result, 'column', AMessage.Column);
end;

{ TAtlasRuleGapSteps }

class function TAtlasRuleGapSteps.NewArguments(const AAction: string; out AOptions: TJSONObject): TJSONArray;
begin
  Result := TJSONArray.Create;
  AOptions := TJSONObject.Create;
  Result.AddElement(AOptions);
  if AAction <> '' then
  begin
    AOptions.AddPair('action', AAction);
  end;
end;

class function TAtlasRuleGapSteps.Comparable(const AMessages: TArray<TAtlasCompilerMessage>):
  TArray<TAtlasCompilerMessage>;
var
  mMessage: TAtlasCompilerMessage;
  mCount: Integer;
begin
  SetLength(Result, Length(AMessages));
  mCount := 0;
  for mMessage in AMessages do
  begin
    if (mMessage.Code <> '') and (mMessage.FileName <> '') then
    begin
      Result[mCount] := mMessage;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

class function TAtlasRuleGapSteps.CollectArguments(const AMessages: TArray<TAtlasCompilerMessage>;
  const ADelphiVersion: string; AFrom: Integer; const ADate: string): string;
var
  mArguments, mMessages: TJSONArray;
  mOptions: TJSONObject;
  mMessage: TAtlasCompilerMessage;
begin
  mArguments := NewArguments('collect', mOptions);
  mMessages := TJSONArray.Create;
  mOptions.AddPair('messages', mMessages);
  for mMessage in AMessages do
  begin
    mMessages.AddElement(MessageJson(mMessage));
  end;
  TJsonBuild.AddText(mOptions, 'delphiVersion', ADelphiVersion);
  TJsonBuild.AddNumber(mOptions, 'from', AFrom);
  TJsonBuild.AddText(mOptions, 'date', ADate);
  Result := TJsonBuild.TextAndFree(mArguments);
end;

class function TAtlasRuleGapSteps.ReadStep(const AText: string; out AStep: TAtlasRuleGapStep): Boolean;
var
  mAnswer: TJSONObject;
begin
  AStep := Default(TAtlasRuleGapStep);
  mAnswer := TJsonRead.ParseObject(AText);
  try
    Result := mAnswer <> nil;
    AStep.Found := TJsonRead.Int(mAnswer, 'new');
    AStep.Unchecked := TJsonRead.Int(mAnswer, 'unchecked');
    AStep.Compared := TJsonRead.Int(mAnswer, 'compared');
    AStep.NextFile := TJsonRead.Int(mAnswer, 'next');
    AStep.Files := TJsonRead.Int(mAnswer, 'files');
    AStep.Date := TJsonRead.Text(mAnswer, 'date');
  finally
    mAnswer.Free;
  end;
end;

end.
