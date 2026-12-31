/// <summary>Weg zwischen zwei Symbolen als Text für die KI (MCP-Werkzeug find_path, #1117).</summary>
/// <remarks>Gesucht wird in Atlas.Common.Architecture.SymbolPath.Search.</remarks>
unit Mcp.Internals.SymbolPathText;

interface

uses
  Atlas.Common.Architecture.SymbolPath.Search;

type
  /// <summary>Ergebnis einer Wegsuche als Text.</summary>
  TSymbolPathReport = class
  public
    /// <summary>Antwort als Text für die KI; Pfade relativ zu ARoot, wenn sie darunter liegen.</summary>
    class function Text(const AResult: TSymbolPathResult; const ARoot: string): string; static;
  end;

implementation

{$SCOPEDENUMS ON}

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  Atlas.Common.Localization.Texts;

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TSymbolPathMcpText = (IsAmbiguousMatches, PleaseQualifyTheNameTType, NoPathInAtMost, OnlyTheAllowedEdgeKinds,
    ShortestPath1Step, ShortestPathSteps, BelongsTo, NoteShorterPathsViaCalls, NoSymbolAndNoUnit, NoPathFoundInSearch,
    MoreThanPathsOfEqual, Step, Steps, SearchedNodes, PathsOfEqualLength, Inferred, Path);

const
  cTexts: array[TSymbolPathMcpText] of TAtlasText = (
    (De: '"%s" ist mehrdeutig (%d Treffer):'; En: '"%s" is ambiguous (%d matches):'),
    (De: 'Bitte qualifiziert angeben (TTyp.Name oder Unit.Name).';
     En: 'Please qualify the name (TType.Name or Unit.Name).'),
    (De: 'Kein Weg in höchstens %s.'; En: 'No path in at most %s.'),
    (De: ' Nur die erlaubten Kantenarten (via) wurden durchsucht.';
     En: ' Only the allowed edge kinds (via) were searched.'),
    (De: 'Kürzester Weg (1 Schritt'; En: 'Shortest path (1 step'),
    (De: 'Kürzester Weg (%d Schritte'; En: 'Shortest path (%d steps'),
    (De: '   gehört zu %s'; En: '   belongs to %s'),
    (De: 'Hinweis: Kürzere Wege über Aufrufe nur bis %s geprüft (Suche abgebrochen: %s).';
     En: 'Note: shorter paths via calls only checked up to %s (search stopped: %s).'),
    (De: 'Kein Symbol und keine Unit "%s" im Index.'; En: 'No symbol and no unit "%s" in the index.'),
    (De: 'Kein Weg gefunden in %s (Suche nach %d Knoten abgebrochen: %s).';
     En: 'No path found in %s (search stopped after %d nodes: %s).'),
    (De: ', mehr als %d Wege gleich lang'; En: ', more than %d paths of equal length'),
    (De: '1 Schritt'; En: '1 step'),
    (De: '%d Schritten'; En: '%d steps'),
    (De: 'Durchsucht: %d Knoten, %s'; En: 'Searched: %d nodes, %s'),
    (De: ', %d Wege gleich lang'; En: ', %d paths of equal length'),
    (De: '[erschlossen] '; En: '[inferred] '),
    (De: 'Weg %d:'; En: 'Path %d:'));

/// <summary>AWhenTrue, wenn ACondition gilt, sonst AWhenFalse.</summary>
function Either(ACondition: Boolean; const AWhenTrue, AWhenFalse: string): string;
begin
  if ACondition then
  begin
    Result := AWhenTrue;
  end
  else
  begin
    Result := AWhenFalse;
  end;
end;

function RelativePath(const AFileName, ARoot: string): string;
var
  mRoot: string;
begin
  Result := AFileName;
  mRoot := ARoot;
  while (mRoot <> '') and CharInSet(mRoot[Length(mRoot)], ['\', '/']) do
  begin
    Delete(mRoot, Length(mRoot), 1);
  end;
  if mRoot = '' then
  begin
    Exit;
  end;
  // Beide Trenner: Pfade aus Windows-Projekten auch im Linux-Bau.
  if StartsText(mRoot + '\', AFileName) or StartsText(mRoot + '/', AFileName) then
  begin
    Result := Copy(AFileName, Length(mRoot) + 2, MaxInt);
  end;
end;

function Seconds(AMilliseconds: Int64): string;
var
  mSettings: TFormatSettings;
begin
  mSettings := TFormatSettings.Create;
  mSettings.DecimalSeparator := ',';
  Result := FormatFloat('0.00', AMilliseconds / 1000, mSettings) + ' s';
end;

function StepsText(ACount: Integer): string;
begin
  if ACount = 1 then
  begin
    Result := cTexts[TSymbolPathMcpText.Step].Text;
  end
  else
  begin
    Result := cTexts[TSymbolPathMcpText.Steps].Fmt([ACount]);
  end;
end;

function SearchedText(const AResult: TSymbolPathResult): string;
begin
  Result := cTexts[TSymbolPathMcpText.SearchedNodes].Fmt([AResult.Visited, Seconds(AResult.ElapsedMs)]);
end;

procedure AppendAmbiguous(ALines: TStringBuilder; const AResult: TSymbolPathResult; const ARoot: string);
var
  mNode: TSymbolPathNode;
begin
  ALines.Append(cTexts[TSymbolPathMcpText.IsAmbiguousMatches].Fmt([AResult.Subject,
    Length(AResult.Candidates)]));
  for mNode in AResult.Candidates do
  begin
    ALines.Append(sLineBreak).Append(Format('  %s  %s:%d', [mNode.Caption, RelativePath(mNode.FileName, ARoot),
      mNode.Position.Line + 1]));
  end;
  ALines.Append(sLineBreak).Append(cTexts[TSymbolPathMcpText.PleaseQualifyTheNameTType].Text);
end;

procedure AppendNoPath(ALines: TStringBuilder; const AResult: TSymbolPathResult);
begin
  ALines.Append(cTexts[TSymbolPathMcpText.NoPathInAtMost].Fmt([StepsText(AResult.MaxSteps)]));
  if AResult.Restricted then
  begin
    ALines.Append(cTexts[TSymbolPathMcpText.OnlyTheAllowedEdgeKinds].Text);
  end;
  ALines.Append(sLineBreak).Append(SearchedText(AResult));
end;

/// <summary>"Kürzester Weg (3 Schritte, 2 Wege gleich lang):"</summary>
function FoundHeader(const AResult: TSymbolPathResult): string;
var
  mSteps: Integer;
begin
  mSteps := 0;
  if Length(AResult.Routes) > 0 then
  begin
    mSteps := Length(AResult.Routes[0].Steps);
  end;
  Result := Either(mSteps = 1, cTexts[TSymbolPathMcpText.ShortestPath1Step].Text,
    cTexts[TSymbolPathMcpText.ShortestPathSteps].Fmt([mSteps]));
  if AResult.MoreRoutes then
  begin
    Result := Result + cTexts[TSymbolPathMcpText.MoreThanPathsOfEqual].Fmt([AResult.RouteCount]);
  end
  else if AResult.RouteCount > 1 then
  begin
    Result := Result + cTexts[TSymbolPathMcpText.PathsOfEqualLength].Fmt([AResult.RouteCount]);
  end;
  Result := Result + '):';
end;

/// <summary>Zeile unter einem Knoten: Beschriftung des Schritts und Fundstelle.</summary>
function StepLine(const AStep: TSymbolPathStep; const AFrom: TSymbolPathNode; const ARoot: string): string;
var
  mCaption, mLocation: string;
begin
  mCaption := TSymbolPathSearch.StepCaption(AStep, AFrom);
  mLocation := Format('%s:%d', [RelativePath(AStep.FileName, ARoot), AStep.Position.Line + 1]);
  if AStep.Inferred then
  begin
    mLocation := cTexts[TSymbolPathMcpText.Inferred].Text + mLocation;
  end;
  Result := '   ' + mCaption + StringOfChar(' ', Max(1, 18 - Length(mCaption))) + mLocation;
end;

procedure AppendRoute(ALines: TStringBuilder; const ARoute: TSymbolPathRoute; const ATarget: TSymbolPathNode;
  const ARoot: string);
var
  mIndex: Integer;
  mLast: TSymbolPathNode;
begin
  for mIndex := 0 to High(ARoute.Nodes) do
  begin
    ALines.Append(sLineBreak).Append(Format('%d. %s', [mIndex + 1, ARoute.Nodes[mIndex].Caption]));
    if mIndex <= High(ARoute.Steps) then
    begin
      ALines.Append(sLineBreak).Append(StepLine(ARoute.Steps[mIndex], ARoute.Nodes[mIndex], ARoot));
    end;
  end;
  mLast := ARoute.Nodes[High(ARoute.Nodes)];
  if (mLast.UnitName <> ATarget.UnitName) or (mLast.Caption <> ATarget.Caption) then
  begin
    ALines.Append(sLineBreak).Append(cTexts[TSymbolPathMcpText.BelongsTo].Fmt([ATarget.Caption]));
  end;
end;

procedure AppendFound(ALines: TStringBuilder; const AResult: TSymbolPathResult; const ARoot: string);
var
  mIndex: Integer;
begin
  ALines.Append(FoundHeader(AResult));
  for mIndex := 0 to High(AResult.Routes) do
  begin
    if Length(AResult.Routes) > 1 then
    begin
      ALines.Append(sLineBreak).Append(cTexts[TSymbolPathMcpText.Path].Fmt([mIndex + 1]));
    end;
    AppendRoute(ALines, AResult.Routes[mIndex], AResult.Target, ARoot);
  end;
  if AResult.CallsIncomplete then
  begin
    ALines.Append(sLineBreak).Append(cTexts[TSymbolPathMcpText.NoteShorterPathsViaCalls].Fmt([
      StepsText(AResult.SearchedSteps), AResult.AbortReason]));
  end;
  ALines.Append(sLineBreak).Append(SearchedText(AResult));
end;

{ TSymbolPathReport }

class function TSymbolPathReport.Text(const AResult: TSymbolPathResult; const ARoot: string): string;
var
  mLines: TStringBuilder;
begin
  mLines := TStringBuilder.Create;
  try
    case AResult.Status of
      TSymbolPathStatus.NotFound:
        mLines.Append(cTexts[TSymbolPathMcpText.NoSymbolAndNoUnit].Fmt([AResult.Subject]));
      TSymbolPathStatus.Ambiguous:
        AppendAmbiguous(mLines, AResult, ARoot);
      TSymbolPathStatus.NoPath:
        AppendNoPath(mLines, AResult);
      TSymbolPathStatus.Aborted:
        mLines.Append(cTexts[TSymbolPathMcpText.NoPathFoundInSearch].Fmt([StepsText(AResult.SearchedSteps),
          AResult.Visited, AResult.AbortReason])).Append(sLineBreak)
          .Append(SearchedText(AResult));
    else
      AppendFound(mLines, AResult, ARoot);
    end;
    Result := mLines.ToString;
  finally
    mLines.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Mcp.Internals.SymbolPathText', cTexts);

end.
