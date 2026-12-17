/// <summary>Ausgabe der Regellücken (#3933): lokaler Speicher als JSON, Text je Code und Issue-Entwurf als
/// Markdown.</summary>
/// <remarks>
/// Ausgabe der Regellücken (#3933): der lokale Speicher als JSON, der Text je Code für die Kommandozeile und der
/// Issue-Entwurf („Als Issue-Entwurf kopieren“) als Markdown mit Meldung, Stellen, Ausschnitt und Delphi-Version.
///
/// JSON (Format 1, Zeilen ab 1, Datum ISO 8601 in UTC):
///   {"format": 1, "gaps": [{"code": "E2010", "message": "…", "file": "C:\\Src\\Main.pas", "line": 12,
///                           "snippet": "…", "delphi": "12", "date": "2026-12-15T10:00:00.000Z"}]}</remarks>
unit Atlas.Common.Compiler.RuleGapReport;

interface

uses
  Atlas.Common.Compiler.RuleGaps;

type
  TRuleGapReport = class
  public const
    cFormat = 1;
  public
    /// <summary>Lücken als JSON wie im Kopf der Unit.</summary>
    class function Json(const AGaps: TArray<TRuleGap>): string; static;
    /// <summary>Lücken aus AJson; leer bei anderem Inhalt oder Format.</summary>
    class function Parse(const AJson: string): TArray<TRuleGap>; static;
    /// <summary>Text für Menschen: Zusammenfassung, je Code eine Zeile, darunter die Stellen.</summary>
    class function Text(const AGroups: TArray<TRuleGapGroup>): string; static;
    /// <summary>Issue-Entwurf zu einer Gruppe als Markdown.</summary>
    class function IssueDraft(const AGroup: TRuleGapGroup): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Json,
  Atlas.Text.Uris;

{$SCOPEDENUMS ON}

type
  TRuleGapReportText = (Summary, Nothing, DraftSummary, Sites, Proposal, ProposalText, UnknownVersion);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TRuleGapReportText] of TAtlasText = (
    (De: '%d Meldungen ohne passenden Atlas-Befund, %d Codes';
    En: '%d messages without a matching Atlas finding, %d codes'),
    (De: 'Keine Regellücken: Jede Meldung hat einen passenden Atlas-Befund.';
    En: 'No rule gaps: every message has a matching Atlas finding.'),
    (De: '%d Meldungen von Delphi %s ohne passenden Atlas-Befund, zuletzt am %s.';
    En: '%d messages from Delphi %s without a matching Atlas finding, last on %s.'),
    (De: 'Stellen'; En: 'Sites'),
    (De: 'Vorschlag'; En: 'Proposal'),
    (De: 'Eine Prüfregel, die diese Meldung schon beim Tippen bringt (Regellücke aus Atlas, #3933).';
    En: 'A check rule that reports this message while typing (rule gap from Atlas, #3933).'),
    (De: '(Version unbekannt)'; En: '(version unknown)'));

function Site(const AGap: TRuleGap): string;
begin
  Result := Format('%s:%d', [TTextUris.FileNameOf(AGap.FileName), AGap.Line]);
end;

function GapJson(const AGap: TRuleGap): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('code', AGap.Code);
  Result.AddPair('message', AGap.Text);
  Result.AddPair('file', AGap.FileName);
  Result.AddPair('line', TJSONNumber.Create(AGap.Line));
  TJsonBuild.AddText(Result, 'snippet', AGap.Snippet);
  TJsonBuild.AddText(Result, 'delphi', AGap.DelphiVersion);
  TJsonBuild.AddText(Result, 'date', TJsonBuild.IsoTime(AGap.Date));
end;

function GapOf(AObject: TJSONObject): TRuleGap;
begin
  Result.Code := TJsonRead.Text(AObject, 'code');
  Result.Text := TJsonRead.Text(AObject, 'message');
  Result.FileName := TJsonRead.Text(AObject, 'file');
  Result.Line := TJsonRead.IntOr(AObject, 'line', 0);
  Result.Snippet := TJsonRead.Text(AObject, 'snippet');
  Result.DelphiVersion := TJsonRead.Text(AObject, 'delphi');
  Result.Date := TJsonRead.IsoTime(AObject, 'date', True);
end;

function GroupText(const AGroup: TRuleGapGroup): string;
var
  mGap: TRuleGap;
begin
  Result := Format('%s (%d): %s', [AGroup.Code, AGroup.Count, AGroup.Example]) + sLineBreak;
  for mGap in AGroup.Gaps do
  begin
    Result := Result + Format('  %s  %s', [Site(mGap), mGap.Text]) + sLineBreak;
  end;
end;

function VersionText(const AVersion: string): string;
begin
  Result := AVersion;
  if Result = '' then
  begin
    Result := cTexts[TRuleGapReportText.UnknownVersion].Text;
  end;
end;

function DraftSite(const AGap: TRuleGap): string;
begin
  Result := Format('- `%s`: %s', [Site(AGap), AGap.Text]) + sLineBreak;
  if AGap.Snippet <> '' then
  begin
    Result := Result + sLineBreak + '  ```pascal' + sLineBreak + '  ' + AGap.Snippet + sLineBreak + '  ```' +
      sLineBreak;
  end;
end;

{ TRuleGapReport }

class function TRuleGapReport.Json(const AGaps: TArray<TRuleGap>): string;
var
  mRoot: TJSONObject;
  mItems: TJSONArray;
  mGap: TRuleGap;
begin
  mRoot := TJSONObject.Create;
  mRoot.AddPair('format', TJSONNumber.Create(cFormat));
  mItems := TJSONArray.Create;
  mRoot.AddPair('gaps', mItems);
  for mGap in AGaps do
  begin
    mItems.AddElement(GapJson(mGap));
  end;
  Result := TJsonBuild.TextAndFree(mRoot);
end;

class function TRuleGapReport.Parse(const AJson: string): TArray<TRuleGap>;
var
  mRoot: TJSONObject;
  mItem: TJSONObject;
begin
  Result := nil;
  mRoot := TJsonRead.ParseObject(AJson);
  try
    if TJsonRead.IntOr(mRoot, 'format', 0) <> cFormat then
    begin
      Exit;
    end;
    for mItem in TJsonRead.Objects(mRoot, 'gaps') do
    begin
      Result := Result + [GapOf(mItem)];
    end;
  finally
    mRoot.Free;
  end;
end;

class function TRuleGapReport.Text(const AGroups: TArray<TRuleGapGroup>): string;
var
  mGroup: TRuleGapGroup;
  mCount: Integer;
begin
  if AGroups = nil then
  begin
    Exit(cTexts[TRuleGapReportText.Nothing].Text + sLineBreak);
  end;
  mCount := 0;
  for mGroup in AGroups do
  begin
    Inc(mCount, mGroup.Count);
  end;
  Result := cTexts[TRuleGapReportText.Summary].Fmt([mCount, Length(AGroups)]) + sLineBreak + sLineBreak;
  for mGroup in AGroups do
  begin
    Result := Result + GroupText(mGroup);
  end;
end;

class function TRuleGapReport.IssueDraft(const AGroup: TRuleGapGroup): string;
var
  mGap: TRuleGap;
begin
  Result := Format('## %s: %s', [AGroup.Code, AGroup.Example]) + sLineBreak + sLineBreak +
    cTexts[TRuleGapReportText.DraftSummary].Fmt([AGroup.Count, VersionText(AGroup.DelphiVersion),
    FormatDateTime('yyyy-mm-dd', AGroup.Last)]) + sLineBreak + sLineBreak +
    '### ' + cTexts[TRuleGapReportText.Sites].Text + sLineBreak + sLineBreak;
  for mGap in AGroup.Gaps do
  begin
    Result := Result + DraftSite(mGap);
  end;
  Result := Result + sLineBreak + '### ' + cTexts[TRuleGapReportText.Proposal].Text + sLineBreak + sLineBreak +
    cTexts[TRuleGapReportText.ProposalText].Text + sLineBreak;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Compiler.RuleGapReport', cTexts);

end.
