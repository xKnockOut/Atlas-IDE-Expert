/// <summary>Kern des Dialogs „Atlas-Regellücken“ ohne VCL und Open Tools API: Argumente bauen, Antworten lesen, Stelle
/// in der Quellzeile finden, Issue-Entwurf mit Fall.</summary>
/// <remarks>
/// Kern des Dialogs „Atlas-Regellücken“ (#3933) ohne VCL und Open Tools API: baut die Argumente von
/// atlas.server.ruleGaps (list, remove, clear) und atlas.server.minimalCase und liest ihre Antworten; den Schritt
/// collect baut und liest Atlas.IDE.Build.RuleGaps.Internals.Steps. Zahlen, die 0 sind, fehlen in den Antworten. Der
/// Server zählt Zeilen beim Abgleich ab 1, beim Minimalfall ab 0.</remarks>
unit Atlas.IDE.Build.RuleGaps.Providers.View;

interface

uses
  Atlas.IDE.Build.RuleGaps.Contract;

type
  TAtlasRuleGapView = class(TInterfacedObject, IAtlasRuleGapLogic)
  public const
    cCaseCommand = 'atlas.server.minimalCase';
  public
    /// <inheritdoc/>
    function ListArguments: string;
    /// <inheritdoc/>
    function ClearArguments: string;
    /// <inheritdoc/>
    function RemoveArguments(const ACode: string; const ASite: TAtlasRuleGapSite): string;
    /// <inheritdoc/>
    function Command: string;
    /// <inheritdoc/>
    function CaseCommand: string;
    /// <inheritdoc/>
    function ReadList(const AText: string; out AList: TAtlasRuleGapList): Boolean;
    /// <inheritdoc/>
    function CaseArguments(const ACode: string; const ASite: TAtlasRuleGapSite): string;
    /// <inheritdoc/>
    function ReadCase(const AText: string; out ACase: TAtlasRuleGapCase): Boolean;
    /// <inheritdoc/>
    procedure Mark(const ASite: TAtlasRuleGapSite; out AStart, ALength: Integer);
    /// <inheritdoc/>
    function DraftWithCase(const ADraft, ACase, ATitle, ANote: string): string;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.JSON,
  // Inline-Funktionen von TJSONArray (H2443).
  System.Generics.Collections,
  Atlas.Text.IssueDraft,
  Atlas.Text.Json,
  Atlas.IDE.Build.RuleGaps.Internals.Steps;

const
  /// <summary>Namen der Teile in "kept" der Antwort des Minimalfalls.</summary>
  cCaseParts: array[TAtlasRuleGapCasePart] of string = ('comments', 'strings', 'names');
  cQuotes: array[0..2, 0..1] of string = (('''', ''''), (#$2018, #$2019), ('"', '"'));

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

function TAtlasRuleGapView.ListArguments: string;
var
  mOptions: TJSONObject;
begin
  Result := TJsonBuild.TextAndFree(TAtlasRuleGapSteps.NewArguments('list', mOptions));
end;

function TAtlasRuleGapView.ClearArguments: string;
var
  mOptions: TJSONObject;
begin
  Result := TJsonBuild.TextAndFree(TAtlasRuleGapSteps.NewArguments('clear', mOptions));
end;

function TAtlasRuleGapView.RemoveArguments(const ACode: string; const ASite: TAtlasRuleGapSite): string;
var
  mArguments: TJSONArray;
  mOptions: TJSONObject;
begin
  mArguments := TAtlasRuleGapSteps.NewArguments('remove', mOptions);
  mOptions.AddPair('code', ACode);
  if ASite.FileName <> '' then
  begin
    mOptions.AddPair('file', ASite.FileName);
    TJsonBuild.AddNumber(mOptions, 'line', ASite.Line);
    mOptions.AddPair('message', ASite.Message);
  end;
  Result := TJsonBuild.TextAndFree(mArguments);
end;

function TAtlasRuleGapView.ReadList(const AText: string; out AList: TAtlasRuleGapList): Boolean;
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

function TAtlasRuleGapView.CaseArguments(const ACode: string; const ASite: TAtlasRuleGapSite): string;
var
  mArguments: TJSONArray;
  mOptions: TJSONObject;
begin
  mArguments := TAtlasRuleGapSteps.NewArguments('', mOptions);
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

function TAtlasRuleGapView.ReadCase(const AText: string; out ACase: TAtlasRuleGapCase): Boolean;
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

procedure TAtlasRuleGapView.Mark(const ASite: TAtlasRuleGapSite; out AStart, ALength: Integer);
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

function TAtlasRuleGapView.DraftWithCase(const ADraft, ACase, ATitle, ANote: string): string;
var
  mFence: string;
begin
  mFence := TIssueDrafts.Fence(ACase);
  Result := ADraft.TrimRight + sLineBreak + sLineBreak + '### ' + ATitle + sLineBreak + sLineBreak + ANote +
    sLineBreak + sLineBreak + mFence + 'pascal' + sLineBreak + ACase.TrimRight + sLineBreak + mFence + sLineBreak;
end;

function TAtlasRuleGapView.Command: string;
begin
  Result := TAtlasRuleGapSteps.cCommand;
end;

function TAtlasRuleGapView.CaseCommand: string;
begin
  Result := cCaseCommand;
end;

end.
