/// <summary>Ablauf-Karte als Text (Markdown) und JSON, ohne VCL.</summary>
/// <remarks>
/// Ablauf-Karte als Text und JSON (#2125), ohne VCL:
/// - Markdown: Kopf (Projekt, Zeitraum, Issues, Wechsel, unvollständig, Stand), Zustände in der Reihenfolge der Karte
///   (Hauptweg, dann Abzweige) mit mittlerer Verweildauer und Zahlen, Übergänge nach Häufigkeit (gleich häufige in
///   der Reihenfolge der Karte) mit Rückwegen, Liste „Liegt lange“. Senkrechte Striche und Zeilenumbrüche in Zellen
///   werden maskiert bzw. zu Leerzeichen; leere Zellen zeigen „–“. Texte in der Sprache von Base.
/// - JSON: dieselben Teile mit Namen statt Indizes, für Werkzeuge und Weitergabe; Zahl 0, false und leere Texte
///   bleiben weg (TJsonBuild), averageDays fehlt ohne abgeschlossenen Aufenthalt.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.FlowReport;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.Flow;

type
  /// <summary>Ausgewertete Ablauf-Karte als Text bzw. JSON.</summary>
  TAtlasFlowReport = record
  public
    /// <summary>AMap als Markdown; AProject für den Kopf, AStuckDays für die Überschrift von „Liegt lange“.
    /// </summary>
    class function Markdown(const AMap: TAtlasFlowMap; const AProject: string; AStuckDays: Integer): string; static;
    /// <summary>AMap als JSON-Objekt (project, fetched, days, stuckDays, issues, changes, truncated, states,
    /// transitions, stuck).</summary>
    class function Json(const AMap: TAtlasFlowMap; const AProject: string; AStuckDays: Integer): string; static;
    /// <summary>AMap in der Form AFormat (Fenster „Atlas-Ablauf“, Zwischenablage).</summary>
    class function Text(AFormat: TAtlasFlowFormat; const AMap: TAtlasFlowMap; const AProject: string;
      AStuckDays: Integer): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Internals.Texts;

const
  cNone = '–';
  cStateRule = '| --- | ---: | ---: | ---: | ---: |';
  cTransitionRule = '| --- | --- | ---: | --- |';
  cStuckRule = '| --- | --- | --- | ---: | --- |';

/// <summary>Zustände in der Reihenfolge der Karte: Hauptweg, dann die Zeile darunter.</summary>
function MapOrder(const AMap: TAtlasFlowMap): TArray<Integer>;
begin
  Result := AMap.RowStates(0) + AMap.RowStates(1);
end;

/// <summary>Übergänge, häufigste zuerst; gleich häufige behalten ihre Reihenfolge.</summary>
function SortedTransitions(const AMap: TAtlasFlowMap): TArray<TAtlasFlowTransition>;
var
  mIndex, mPlace: Integer;
  mItem: TAtlasFlowTransition;
begin
  Result := Copy(AMap.Transitions);
  for mIndex := 1 to High(Result) do
  begin
    mItem := Result[mIndex];
    mPlace := mIndex;
    while (mPlace > 0) and (Result[mPlace - 1].Count < mItem.Count) do
    begin
      Result[mPlace] := Result[mPlace - 1];
      Dec(mPlace);
    end;
    Result[mPlace] := mItem;
  end;
end;

{ Markdown }

/// <summary>AText als Zelle einer Markdown-Tabelle, ohne dass Zeichen darin als Auszeichnung, HTML oder Link gelten;
/// '' wird „–“.</summary>
function Cell(const AText: string): string;
var
  mBuilder: TStringBuilder;
  mIndex: Integer;
begin
  mBuilder := TStringBuilder.Create;
  try
    for mIndex := 1 to Length(AText) do
    begin
      case AText[mIndex] of
        '\', '`', '*', '_', '[', ']', '<', '&', '|':
          mBuilder.Append('\').Append(AText[mIndex]);
        #10:
          // Bei #13#10 hat #13 das Leerzeichen schon gesetzt.
          if (mIndex = 1) or (AText[mIndex - 1] <> #13) then
          begin
            mBuilder.Append(' ');
          end;
        #13:
          mBuilder.Append(' ');
      else
        mBuilder.Append(AText[mIndex]);
      end;
    end;
    Result := Trim(mBuilder.ToString);
  finally
    mBuilder.Free;
  end;
  if Result = '' then
  begin
    Result := cNone;
  end;
end;

/// <summary>Mittlere Verweildauer mit einer Nachkommastelle, Dezimaltrenner nach Sprache; „–“ ohne.</summary>
function AverageText(const AState: TAtlasFlowState): string;
var
  mSettings: TFormatSettings;
begin
  if AState.AverageDays < 0 then
  begin
    Exit(cNone);
  end;
  mSettings := TFormatSettings.Invariant;
  if TAtlasStrings.Language = TAtlasLanguage.German then
  begin
    mSettings.DecimalSeparator := ',';
  end;
  Result := FormatFloat('0.0', AState.AverageDays, mSettings);
end;

function SinceText(const AStuck: TAtlasFlowStuck): string;
begin
  if AStuck.Before then
  begin
    Exit(TAtlasFlowMessages.Fmt(TAtlasFlowMessageId.FlowReportDaysBefore, [AStuck.Days]));
  end;
  Result := TAtlasFlowMessages.Fmt(TAtlasFlowMessageId.FlowReportDays, [AStuck.Days]);
end;

type
  /// <summary>Sammelt die Zeilen des Markdown-Texts.</summary>
  TReportWriter = record
    Builder: TStringBuilder;
    procedure Line(const AText: string);
    /// <summary>Tabellenzeile aus schon maskierten Zellen.</summary>
    procedure Row(const ACells: array of string);
    procedure Heading(const AText: string);
    procedure Head(const AMap: TAtlasFlowMap; const AProject: string);
    procedure States(const AMap: TAtlasFlowMap);
    procedure Transitions(const AMap: TAtlasFlowMap);
    procedure Stuck(const AMap: TAtlasFlowMap; AStuckDays: Integer);
  end;

procedure TReportWriter.Line(const AText: string);
begin
  Builder.Append(AText).Append(sLineBreak);
end;

procedure TReportWriter.Row(const ACells: array of string);
begin
  Line('| ' + string.Join(' | ', ACells) + ' |');
end;

procedure TReportWriter.Heading(const AText: string);
begin
  Line('### ' + AText);
  Line('');
end;

procedure TReportWriter.Head(const AMap: TAtlasFlowMap; const AProject: string);
var
  mSummary: string;
begin
  Line('## ' + TAtlasFlowMessages.Fmt(TAtlasFlowMessageId.FlowReportTitle, [AProject]));
  Line('');
  mSummary := TAtlasFlowMessages.Fmt(TAtlasFlowMessageId.FlowReportSummary,
    [AProject, AMap.Days, AMap.IssueCount, AMap.ChangeCount]);
  if AMap.Truncated then
  begin
    mSummary := mSummary + TAtlasFlowMessages.Text(TAtlasFlowMessageId.FlowReportTruncated);
  end;
  if AMap.Fetched > 0 then
  begin
    mSummary := mSummary + TAtlasFlowMessages.Fmt(TAtlasFlowMessageId.FlowReportFetched,
      [FormatDateTime('dd.mm.yyyy hh:nn', TTimeZone.Local.ToLocalTime(AMap.Fetched), FormatSettings)]);
  end;
  Line(mSummary);
  Line('');
end;

procedure TReportWriter.States(const AMap: TAtlasFlowMap);
var
  mIndex: Integer;
  mState: TAtlasFlowState;
  mName: string;
begin
  Heading(TAtlasFlowMessages.Text(TAtlasFlowMessageId.FlowReportStates));
  Line(TAtlasFlowMessages.Text(TAtlasFlowMessageId.FlowReportStateHeader));
  Line(cStateRule);
  for mIndex in MapOrder(AMap) do
  begin
    mState := AMap.States[mIndex];
    mName := Cell(mState.Name);
    if mState.Resolved then
    begin
      mName := mName + TAtlasFlowMessages.Text(TAtlasFlowMessageId.FlowReportEnd);
    end;
    Row([mName, AverageText(mState), mState.OpenCount.ToString, mState.MineCount.ToString,
      mState.StuckCount.ToString]);
  end;
  Line('');
end;

procedure TReportWriter.Transitions(const AMap: TAtlasFlowMap);
var
  mTransition: TAtlasFlowTransition;
  mBack: string;
begin
  if Length(AMap.Transitions) = 0 then
  begin
    Exit;
  end;
  Heading(TAtlasFlowMessages.Text(TAtlasFlowMessageId.FlowReportTransitions));
  Line(TAtlasFlowMessages.Text(TAtlasFlowMessageId.FlowReportTransitionHeader));
  Line(cTransitionRule);
  for mTransition in SortedTransitions(AMap) do
  begin
    mBack := '';
    if mTransition.Back then
    begin
      mBack := TAtlasFlowMessages.Text(TAtlasFlowMessageId.FlowReportBack);
    end;
    Row([Cell(AMap.States[mTransition.FromIndex].Name), Cell(AMap.States[mTransition.ToIndex].Name),
      mTransition.Count.ToString, mBack]);
  end;
  Line('');
end;

procedure TReportWriter.Stuck(const AMap: TAtlasFlowMap; AStuckDays: Integer);
var
  mStuck: TAtlasFlowStuck;
begin
  Heading(TAtlasFlowMessages.Fmt(TAtlasFlowMessageId.FlowReportStuck, [AStuckDays]));
  if Length(AMap.Stuck) = 0 then
  begin
    Line(TAtlasFlowMessages.Text(TAtlasFlowMessageId.FlowReportNoStuck));
    Exit;
  end;
  Line(TAtlasFlowMessages.Text(TAtlasFlowMessageId.FlowReportStuckHeader));
  Line(cStuckRule);
  for mStuck in AMap.Stuck do
  begin
    Row([Cell(mStuck.Key), Cell(mStuck.Title), Cell(mStuck.State), SinceText(mStuck), Cell(mStuck.Assignee)]);
  end;
end;

class function TAtlasFlowReport.Markdown(const AMap: TAtlasFlowMap; const AProject: string;
  AStuckDays: Integer): string;
var
  mWriter: TReportWriter;
begin
  mWriter.Builder := TStringBuilder.Create;
  try
    mWriter.Head(AMap, AProject);
    if Length(AMap.States) = 0 then
    begin
      mWriter.Line(TAtlasFlowMessages.Text(TAtlasFlowMessageId.FlowReportEmpty));
      mWriter.Line('');
    end
    else
    begin
      mWriter.States(AMap);
      mWriter.Transitions(AMap);
    end;
    mWriter.Stuck(AMap, AStuckDays);
    Result := mWriter.Builder.ToString;
  finally
    mWriter.Builder.Free;
  end;
end;

{ JSON }

function StatesJson(const AMap: TAtlasFlowMap): TJSONArray;
var
  mIndex: Integer;
  mState: TAtlasFlowState;
  mItem: TJSONObject;
begin
  Result := TJSONArray.Create;
  for mIndex in MapOrder(AMap) do
  begin
    mState := AMap.States[mIndex];
    mItem := TJSONObject.Create;
    Result.AddElement(mItem);
    TJsonBuild.AddText(mItem, 'name', mState.Name);
    TJsonBuild.AddNumber(mItem, 'row', mState.Row);
    TJsonBuild.AddNumber(mItem, 'column', mState.Column);
    TJsonBuild.AddFlag(mItem, 'resolved', mState.Resolved);
    TJsonBuild.AddNumber(mItem, 'stays', mState.Stays);
    if mState.AverageDays >= 0 then
    begin
      mItem.AddPair('averageDays', TJSONNumber.Create(mState.AverageDays));
    end;
    TJsonBuild.AddNumber(mItem, 'open', mState.OpenCount);
    TJsonBuild.AddNumber(mItem, 'mine', mState.MineCount);
    TJsonBuild.AddNumber(mItem, 'stuck', mState.StuckCount);
  end;
end;

function TransitionsJson(const AMap: TAtlasFlowMap): TJSONArray;
var
  mTransition: TAtlasFlowTransition;
  mItem: TJSONObject;
begin
  Result := TJSONArray.Create;
  for mTransition in SortedTransitions(AMap) do
  begin
    mItem := TJSONObject.Create;
    Result.AddElement(mItem);
    TJsonBuild.AddText(mItem, 'from', AMap.States[mTransition.FromIndex].Name);
    TJsonBuild.AddText(mItem, 'to', AMap.States[mTransition.ToIndex].Name);
    TJsonBuild.AddNumber(mItem, 'count', mTransition.Count);
    TJsonBuild.AddFlag(mItem, 'back', mTransition.Back);
  end;
end;

function StuckJson(const AStuck: TArray<TAtlasFlowStuck>): TJSONArray;
var
  mStuck: TAtlasFlowStuck;
  mItem: TJSONObject;
begin
  Result := TJSONArray.Create;
  for mStuck in AStuck do
  begin
    mItem := TJSONObject.Create;
    Result.AddElement(mItem);
    TJsonBuild.AddText(mItem, 'key', mStuck.Key);
    TJsonBuild.AddText(mItem, 'title', mStuck.Title);
    TJsonBuild.AddText(mItem, 'state', mStuck.State);
    TJsonBuild.AddText(mItem, 'assignee', mStuck.Assignee);
    TJsonBuild.AddText(mItem, 'since', TJsonBuild.IsoTime(mStuck.Since));
    TJsonBuild.AddFlag(mItem, 'before', mStuck.Before);
    TJsonBuild.AddNumber(mItem, 'days', mStuck.Days);
    TJsonBuild.AddFlag(mItem, 'mine', mStuck.Mine);
  end;
end;

class function TAtlasFlowReport.Json(const AMap: TAtlasFlowMap; const AProject: string; AStuckDays: Integer): string;
var
  mRoot: TJSONObject;
begin
  mRoot := TJSONObject.Create;
  try
    TJsonBuild.AddText(mRoot, 'project', AProject);
    if AMap.Fetched > 0 then
    begin
      TJsonBuild.AddText(mRoot, 'fetched', TJsonBuild.IsoTime(AMap.Fetched));
    end;
    TJsonBuild.AddNumber(mRoot, 'days', AMap.Days);
    TJsonBuild.AddNumber(mRoot, 'stuckDays', AStuckDays);
    TJsonBuild.AddNumber(mRoot, 'issues', AMap.IssueCount);
    TJsonBuild.AddNumber(mRoot, 'changes', AMap.ChangeCount);
    TJsonBuild.AddFlag(mRoot, 'truncated', AMap.Truncated);
    mRoot.AddPair('states', StatesJson(AMap));
    mRoot.AddPair('transitions', TransitionsJson(AMap));
    mRoot.AddPair('stuck', StuckJson(AMap.Stuck));
    // Umlaute lesbar statt als Escape-Folge.
    Result := mRoot.ToJSON([]);
  finally
    mRoot.Free;
  end;
end;

class function TAtlasFlowReport.Text(AFormat: TAtlasFlowFormat; const AMap: TAtlasFlowMap; const AProject: string;
  AStuckDays: Integer): string;
begin
  if AFormat = TAtlasFlowFormat.Json then
  begin
    Exit(Json(AMap, AProject, AStuckDays));
  end;
  Result := Markdown(AMap, AProject, AStuckDays);
end;

end.
