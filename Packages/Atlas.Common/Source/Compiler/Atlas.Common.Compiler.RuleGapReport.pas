/// <summary>Ausgabe der Regellücken (#3933): lokaler Speicher als JSON, Text je Code und Issue-Entwurf als
/// Markdown.</summary>
/// <remarks>
/// Ausgabe der Regellücken (#3933): der lokale Speicher als JSON, der Text je Code für die Kommandozeile und der
/// Issue-Entwurf („Als Issue-Entwurf kopieren“) als Markdown mit Meldung, Stellen, Ausschnitt und Delphi-Version.
/// Meldungen stehen dort als Code, sonst hielte die Anzeige Typparameter (TList&lt;T&gt;) für HTML.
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
    /// <summary>So viele Stellen nennt der Issue-Entwurf; die übrigen zählt er nur.</summary>
    cMaxDraftSites = 50;
  public
    /// <summary>Lücken als JSON wie im Kopf der Unit.</summary>
    class function Json(const AGaps: TArray<TRuleGap>): string; static;
    /// <summary>Lücken aus AJson; leer bei anderem Inhalt oder Format.</summary>
    class function Parse(const AJson: string): TArray<TRuleGap>; static;
    /// <summary>Text für Menschen: Zusammenfassung, je Code eine Zeile, darunter die Stellen.</summary>
    class function Text(const AGroups: TArray<TRuleGapGroup>): string; static;
    /// <summary>Issue-Entwurf zu einer Gruppe als Markdown, mit höchstens cMaxDraftSites Stellen.</summary>
    class function IssueDraft(const AGroup: TRuleGapGroup): string; static;
    /// <summary>Issue-Entwurf zu einer Gruppe für einen neutralisierten Minimalfall, den der Aufrufer anhängt: Code
    /// mit dem Namen aus dem Meldungskatalog, Anzahl und Delphi-Version, aber nichts aus dem Projekt (Meldung,
    /// Dateien, Quellzeilen).</summary>
    class function CaseDraft(const AGroup: TRuleGapGroup): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Math,
  Atlas.Common.Compiler.MessageCatalog,
  Atlas.Common.Localization.Texts,
  Atlas.Text.IssueDraft,
  Atlas.Text.Json,
  Atlas.Text.Uris;

{$SCOPEDENUMS ON}

type
  TRuleGapReportText = (Summary, Nothing, DraftSummary, Sites, MoreSites, Proposal, ProposalText, UnknownVersion);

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
    (De: '… und %d weitere Stellen'; En: '… and %d more sites'),
    (De: 'Vorschlag'; En: 'Proposal'),
    (De: 'Eine Prüfregel, die diese Meldung schon beim Tippen bringt (Regellücke aus Atlas).';
    En: 'A check rule that reports this message while typing (rule gap from Atlas).'),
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

/// <summary>Hängt AGroup als Text an AText an: der Code mit Anzahl und Beispiel, darunter die Stellen.</summary>
procedure AddGroup(AText: TStringBuilder; const AGroup: TRuleGapGroup);
var
  mGap: TRuleGap;
begin
  AText.Append(Format('%s (%d): %s', [AGroup.Code, AGroup.Count, AGroup.Example])).Append(sLineBreak);
  for mGap in AGroup.Gaps do
  begin
    AText.Append('  ').Append(Site(mGap)).Append('  ').Append(mGap.Text).Append(sLineBreak);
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
var
  mFence: string;
begin
  Result := Format('- %s: %s', [TIssueDrafts.CodeSpan(Site(AGap)), TIssueDrafts.CodeSpan(AGap.Text)]) + sLineBreak;
  if AGap.Snippet <> '' then
  begin
    mFence := TIssueDrafts.Fence(AGap.Snippet);
    Result := Result + sLineBreak + '  ' + mFence + 'pascal' + sLineBreak + '  ' + AGap.Snippet + sLineBreak + '  ' +
      mFence + sLineBreak;
  end;
end;

/// <summary>Anfang eines Entwurfs: Überschrift aus Code und ATitle ('' = nur der Code), darunter Anzahl,
/// Delphi-Version und Datum.</summary>
function DraftHead(const AGroup: TRuleGapGroup; const ATitle: string): string;
begin
  Result := '## ' + AGroup.Code;
  if ATitle <> '' then
  begin
    Result := Result + ': ' + ATitle;
  end;
  Result := Result + sLineBreak + sLineBreak + cTexts[TRuleGapReportText.DraftSummary].Fmt([AGroup.Count,
    VersionText(AGroup.DelphiVersion), FormatDateTime('yyyy-mm-dd', AGroup.Last)]) + sLineBreak;
end;

/// <summary>Ende eines Entwurfs: der Vorschlag, daraus eine Prüfregel zu machen.</summary>
function DraftProposal: string;
begin
  Result := sLineBreak + '### ' + cTexts[TRuleGapReportText.Proposal].Text + sLineBreak + sLineBreak +
    cTexts[TRuleGapReportText.ProposalText].Text + sLineBreak;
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
  mItems: TArray<TJSONObject>;
  mIndex: Integer;
begin
  Result := nil;
  mRoot := TJsonRead.ParseObject(AJson);
  try
    if TJsonRead.IntOr(mRoot, 'format', 0) <> cFormat then
    begin
      Exit;
    end;
    mItems := TJsonRead.Objects(mRoot, 'gaps');
    SetLength(Result, Length(mItems));
    for mIndex := 0 to High(mItems) do
    begin
      Result[mIndex] := GapOf(mItems[mIndex]);
    end;
  finally
    mRoot.Free;
  end;
end;

class function TRuleGapReport.Text(const AGroups: TArray<TRuleGapGroup>): string;
var
  mGroup: TRuleGapGroup;
  mCount: Integer;
  mText: TStringBuilder;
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
  mText := TStringBuilder.Create;
  try
    mText.Append(cTexts[TRuleGapReportText.Summary].Fmt([mCount, Length(AGroups)])).Append(sLineBreak).Append(sLineBreak);
    for mGroup in AGroups do
    begin
      AddGroup(mText, mGroup);
    end;
    Result := mText.ToString;
  finally
    mText.Free;
  end;
end;

class function TRuleGapReport.IssueDraft(const AGroup: TRuleGapGroup): string;
var
  mIndex, mSites: Integer;
begin
  Result := DraftHead(AGroup, TIssueDrafts.CodeSpan(AGroup.Example)) + sLineBreak + '### ' +
    cTexts[TRuleGapReportText.Sites].Text + sLineBreak + sLineBreak;
  mSites := Min(Length(AGroup.Gaps), cMaxDraftSites);
  for mIndex := 0 to mSites - 1 do
  begin
    Result := Result + DraftSite(AGroup.Gaps[mIndex]);
  end;
  if mSites < AGroup.Count then
  begin
    Result := Result + sLineBreak + cTexts[TRuleGapReportText.MoreSites].Fmt([AGroup.Count - mSites]) + sLineBreak;
  end;
  Result := Result + DraftProposal;
end;

class function TRuleGapReport.CaseDraft(const AGroup: TRuleGapGroup): string;
var
  mEntry: TCompilerMessageEntry;
begin
  // Ohne Eintrag bleibt mEntry.Name leer: Die Meldung selbst nennt Namen des Projekts und kommt nie in den Entwurf.
  TCompilerMessageCatalog.TryFind(AGroup.Code, TAtlasLocale.Language, mEntry);
  Result := DraftHead(AGroup, mEntry.Name) + DraftProposal;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Compiler.RuleGapReport', cTexts);

end.
