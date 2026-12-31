/// <summary>Kern des Dialogs „Atlas-Regellücken“ ohne VCL und Open Tools API: Argumente bauen, Antworten lesen, Stelle
/// in der Quellzeile finden, Issue-Entwurf mit Fall.</summary>
/// <remarks>
/// Kern des Dialogs „Atlas-Regellücken“ (#3933) ohne VCL und Open Tools API: baut die Argumente von
/// atlas.server.ruleGaps (collect, list, remove, clear) und atlas.server.minimalCase und liest ihre Antworten. Zahlen,
/// die 0 sind, fehlen in den Antworten. Der Server zählt Zeilen beim Abgleich ab 1, beim Minimalfall ab 0.</remarks>
unit Atlas.IDE.Build.RuleGaps.View;

interface

uses
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.RuleGaps.Contract;

type
  TAtlasRuleGapView = record
  public const
    cCommand = 'atlas.server.ruleGaps';
    cCaseCommand = 'atlas.server.minimalCase';
  public
    /// <summary>Meldungen mit Nummer und Datei; nur sie lassen sich vergleichen.</summary>
    class function Comparable(const AMessages: TArray<TAtlasCompilerMessage>): TArray<TAtlasCompilerMessage>; static;
    /// <summary>Argumente von "collect" ab Datei AFrom; ADate aus der Antwort davor, '' beim ersten Abschnitt.
    /// </summary>
    class function CollectArguments(const AMessages: TArray<TAtlasCompilerMessage>; const ADelphiVersion: string;
      AFrom: Integer; const ADate: string): string; static;
    /// <summary>Antwort von "collect"; False bei leerer oder unlesbarer Antwort.</summary>
    class function ReadStep(const AText: string; out AStep: TAtlasRuleGapStep): Boolean; static;
    /// <summary>Argumente von "list".</summary>
    class function ListArguments: string; static;
    /// <summary>Argumente von "clear".</summary>
    class function ClearArguments: string; static;
    /// <summary>Argumente von "remove" für ASite von ACode; ohne Datei der ganze Code.</summary>
    class function RemoveArguments(const ACode: string; const ASite: TAtlasRuleGapSite): string; static;
    /// <summary>Antwort von "list", "remove" und "clear"; False bei leerer oder unlesbarer Antwort.</summary>
    class function ReadList(const AText: string; out AList: TAtlasRuleGapList): Boolean; static;
    /// <summary>Argumente des Minimalfalls zu ASite von ACode.</summary>
    class function CaseArguments(const ACode: string; const ASite: TAtlasRuleGapSite): string; static;
    /// <summary>Antwort des Minimalfalls; False bei leerer oder unlesbarer Antwort.</summary>
    class function ReadCase(const AText: string; out ACase: TAtlasRuleGapCase): Boolean; static;
    /// <summary>Teil der Quellzeile, um den es geht: der erste in der Meldung in Hochkommas genannte Name, der in der
    /// Zeile steht. AStart ab 0; ALength 0, wenn keiner passt.</summary>
    class procedure Mark(const ASite: TAtlasRuleGapSite; out AStart, ALength: Integer); static;
    /// <summary>ADraft mit dem Fall ACase als Codeblock unter der Überschrift ATitle und dem Hinweis ANote.</summary>
    class function DraftWithCase(const ADraft, ACase, ATitle, ANote: string): string; static;
    /// <summary>Kern für die IDE-Seite.</summary>
    class function Logic: TAtlasRuleGapLogic; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.JSON,
  // Inline-Funktionen von TJSONArray (H2443).
  System.Generics.Collections,
  Atlas.Text.IssueDraft,
  Atlas.Text.Json;

const
  /// <summary>Namen der Teile in "kept" der Antwort des Minimalfalls.</summary>
  cCaseParts: array[TAtlasRuleGapCasePart] of string = ('comments', 'strings', 'names');
  cQuotes: array[0..2, 0..1] of string = (('''', ''''), (#$2018, #$2019), ('"', '"'));

/// <summary>Argumente [{"action": AAction}]; der Aufrufer ergänzt AOptions und gibt das Array frei.</summary>
function NewArguments(const AAction: string; out AOptions: TJSONObject): TJSONArray;
begin
  Result := TJSONArray.Create;
  AOptions := TJSONObject.Create;
  Result.AddElement(AOptions);
  if AAction <> '' then
  begin
    AOptions.AddPair('action', AAction);
  end;
end;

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

function SiteOf(const AEntry: TJSONObject): TAtlasRuleGapSite;
begin
  Result := Default(TAtlasRuleGapSite);
  Result.FileName := TJsonRead.Text(AEntry, 'file');
  Result.Line := TJsonRead.Int(AEntry, 'line');
  Result.Message := TJsonRead.Text(AEntry, 'message');
  Result.Snippet := TJsonRead.Text(AEntry, 'snippet');
  Result.Delphi := TJsonRead.Text(AEntry, 'delphi');
end;

function GroupOf(const AEntry: TJSONObject): TAtlasRuleGapGroup;
var
  mSites: TArray<TJSONObject>;
  mIndex: Integer;
begin
  Result := Default(TAtlasRuleGapGroup);
  Result.Code := TJsonRead.Text(AEntry, 'code');
  Result.Count := TJsonRead.Int(AEntry, 'count');
  Result.Last := TJsonRead.IsoTime(AEntry, 'last', False);
  Result.Delphi := TJsonRead.Text(AEntry, 'delphi');
  Result.Example := TJsonRead.Text(AEntry, 'example');
  Result.Draft := TJsonRead.Text(AEntry, 'draft');
  Result.CaseDraft := TJsonRead.Text(AEntry, 'caseDraft');
  mSites := TJsonRead.Objects(AEntry, 'sites');
  SetLength(Result.Sites, Length(mSites));
  for mIndex := 0 to High(mSites) do
  begin
    Result.Sites[mIndex] := SiteOf(mSites[mIndex]);
  end;
end;

{ TAtlasRuleGapView }

class function TAtlasRuleGapView.Comparable(const AMessages: TArray<TAtlasCompilerMessage>):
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

class function TAtlasRuleGapView.CollectArguments(const AMessages: TArray<TAtlasCompilerMessage>;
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

class function TAtlasRuleGapView.ReadStep(const AText: string; out AStep: TAtlasRuleGapStep): Boolean;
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

class function TAtlasRuleGapView.ListArguments: string;
var
  mOptions: TJSONObject;
begin
  Result := TJsonBuild.TextAndFree(NewArguments('list', mOptions));
end;

class function TAtlasRuleGapView.ClearArguments: string;
var
  mOptions: TJSONObject;
begin
  Result := TJsonBuild.TextAndFree(NewArguments('clear', mOptions));
end;

class function TAtlasRuleGapView.RemoveArguments(const ACode: string; const ASite: TAtlasRuleGapSite): string;
var
  mArguments: TJSONArray;
  mOptions: TJSONObject;
begin
  mArguments := NewArguments('remove', mOptions);
  mOptions.AddPair('code', ACode);
  if ASite.FileName <> '' then
  begin
    mOptions.AddPair('file', ASite.FileName);
    TJsonBuild.AddNumber(mOptions, 'line', ASite.Line);
    mOptions.AddPair('message', ASite.Message);
  end;
  Result := TJsonBuild.TextAndFree(mArguments);
end;

class function TAtlasRuleGapView.ReadList(const AText: string; out AList: TAtlasRuleGapList): Boolean;
var
  mAnswer: TJSONObject;
  mGroups: TArray<TJSONObject>;
  mIndex: Integer;
begin
  AList := Default(TAtlasRuleGapList);
  mAnswer := TJsonRead.ParseObject(AText);
  try
    Result := TJsonRead.Items(mAnswer, 'groups') <> nil;
    AList.Count := TJsonRead.Int(mAnswer, 'count');
    AList.Builds := TJsonRead.Int(mAnswer, 'builds');
    AList.Error := TJsonRead.Text(mAnswer, 'error');
    mGroups := TJsonRead.Objects(mAnswer, 'groups');
    SetLength(AList.Groups, Length(mGroups));
    for mIndex := 0 to High(mGroups) do
    begin
      AList.Groups[mIndex] := GroupOf(mGroups[mIndex]);
    end;
  finally
    mAnswer.Free;
  end;
end;

class function TAtlasRuleGapView.CaseArguments(const ACode: string; const ASite: TAtlasRuleGapSite): string;
var
  mArguments: TJSONArray;
  mOptions: TJSONObject;
begin
  mArguments := NewArguments('', mOptions);
  mOptions.AddPair('file', ASite.FileName);
  mOptions.AddPair('code', ACode);
  if ASite.Line > 0 then
  begin
    TJsonBuild.AddNumber(mOptions, 'line', ASite.Line - 1);
  end;
  // Seit dem Bau können Zeilen dazugekommen sein: Der Server sucht die Quellzeile.
  TJsonBuild.AddText(mOptions, 'snippet', ASite.Snippet);
  Result := TJsonBuild.TextAndFree(mArguments);
end;

/// <summary>Teile aus "kept" von AAnswer; die übrigen Stufen (Stummel, Verkleinern) betreffen nichts Vertrauliches.
/// </summary>
function KeptOf(const AAnswer: TJSONObject): TAtlasRuleGapCaseParts;
var
  mKept: TArray<string>;
  mPart: TAtlasRuleGapCasePart;
begin
  Result := [];
  mKept := TJsonRead.Strings(AAnswer, 'kept');
  for mPart := Low(TAtlasRuleGapCasePart) to High(TAtlasRuleGapCasePart) do
  begin
    if MatchStr(cCaseParts[mPart], mKept) then
    begin
      Include(Result, mPart);
    end;
  end;
end;

class function TAtlasRuleGapView.ReadCase(const AText: string; out ACase: TAtlasRuleGapCase): Boolean;
var
  mAnswer: TJSONObject;
begin
  ACase := Default(TAtlasRuleGapCase);
  mAnswer := TJsonRead.ParseObject(AText);
  try
    Result := TJsonRead.Value(mAnswer, 'text') <> nil;
    ACase.Text := TJsonRead.Text(mAnswer, 'text');
    ACase.Holds := TJsonRead.Flag(mAnswer, 'firesStill');
    ACase.Kept := KeptOf(mAnswer);
    ACase.Lines := TJsonRead.Int(mAnswer, 'lines');
    ACase.OriginalLines := TJsonRead.Int(mAnswer, 'originalLines');
  finally
    mAnswer.Free;
  end;
end;

/// <summary>Sucht den nächsten Namen zwischen AOpen und AClose in AText ab AFrom (1-basiert); AFrom steht danach hinter
/// ihm. False, wenn keiner folgt.</summary>
function NextQuoted(const AText, AOpen, AClose: string; var AFrom: Integer; out AName: string): Boolean;
var
  mStart, mEnd: Integer;
begin
  AName := '';
  mStart := Pos(AOpen, AText, AFrom);
  mEnd := 0;
  if mStart > 0 then
  begin
    mEnd := Pos(AClose, AText, mStart + 1);
  end;
  Result := mEnd > 0;
  if Result then
  begin
    AName := Copy(AText, mStart + 1, mEnd - mStart - 1);
    AFrom := mEnd + 1;
  end;
end;

class procedure TAtlasRuleGapView.Mark(const ASite: TAtlasRuleGapSite; out AStart, ALength: Integer);
var
  mKind, mFrom, mAt: Integer;
  mName: string;
begin
  AStart := 0;
  ALength := 0;
  for mKind := Low(cQuotes) to High(cQuotes) do
  begin
    mFrom := 1;
    while NextQuoted(ASite.Message, cQuotes[mKind, 0], cQuotes[mKind, 1], mFrom, mName) do
    begin
      mAt := Pos(LowerCase(mName), LowerCase(ASite.Snippet));
      if (mName <> '') and (mAt > 0) then
      begin
        AStart := mAt - 1;
        ALength := Length(mName);
        Exit;
      end;
    end;
  end;
end;

class function TAtlasRuleGapView.DraftWithCase(const ADraft, ACase, ATitle, ANote: string): string;
var
  mFence: string;
begin
  mFence := TIssueDrafts.Fence(ACase);
  Result := ADraft.TrimRight + sLineBreak + sLineBreak + '### ' + ATitle + sLineBreak + sLineBreak + ANote +
    sLineBreak + sLineBreak + mFence + 'pascal' + sLineBreak + ACase.TrimRight + sLineBreak + mFence + sLineBreak;
end;

class function TAtlasRuleGapView.Logic: TAtlasRuleGapLogic;
begin
  Result := Default(TAtlasRuleGapLogic);
  Result.Command := cCommand;
  Result.CaseCommand := cCaseCommand;
  Result.ReadList := ReadList;
  Result.ReadCase := ReadCase;
  Result.ListArguments := ListArguments;
  Result.ClearArguments := ClearArguments;
  Result.RemoveArguments := RemoveArguments;
  Result.CaseArguments := CaseArguments;
  Result.Mark := Mark;
  Result.DraftWithCase := DraftWithCase;
end;

end.
