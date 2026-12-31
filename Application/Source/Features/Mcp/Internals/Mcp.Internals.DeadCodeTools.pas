/// <summary>MCP-Werkzeug für toten Code (#64).</summary>
/// <remarks>
/// - find_unused_code: die Regeln für ungenutzten Code (unused-private-member,
///   unused-public-member, unused-declaration, unused-unit) für eine Datei oder
///   alle Projektdateien, mit dem Index und den Projekten der Gruppe wie im
///   Editor. Es gelten die Einstellungen aus atlas.json (Schweregrad, off,
///   Optionen, deadCode.keep*). Solange Projekte laden oder der Index läuft,
///   schweigen die projektweiten Regeln; der Bericht sagt das.
/// Liefert Markdown oder mit format=json die Daten.</remarks>
unit Mcp.Internals.DeadCodeTools;

interface

uses
  System.SysUtils,
  Mcp.Internals.RuleScope,
  Mcp.Contract.DeadCode;

{$SCOPEDENUMS ON}

type
  TMcpDeadCodeTools = class
  public const
    cMaxFindings = 200;
  public
    /// <summary>find_unused_code: Befunde der Regeln für ungenutzten Code aus ADeadCode in AFiles mit den
    /// Einstellungen aus AScope. Texte über ADeadCode.ReadText, Pfade im Bericht relativ zu AScope.Root.</summary>
    class function FindUnused(const AScope: TMcpRuleScope; const AFiles: TArray<string>;
      const ADeadCode: IMcpDeadCode; AJson: Boolean): string; static;
  end;

implementation

uses
  Atlas.Common.Findings.Contract,
  Atlas.Common.Findings.Output,
  System.Classes,
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Severity.Names,
  Atlas.Common.Projects.Paths;

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TDeadCodeToolsText = (NotReadable, NoteUnusedPublicMemberAnd, TheRulesForUnusedCode, LineColumnConfidence,
    FindingsInFiles, MoreFindings, UnusedCode);

const
  cTexts: array[TDeadCodeToolsText] of TAtlasText = (
    (De: '- %s: nicht lesbar'; En: '- %s: not readable'),
    (De: 'Hinweis: %s; unused-public-member und unused-unit schweigen, bis alle Projekte geladen und indiziert sind.';
     En: 'Note: %s; unused-public-member and unused-unit stay silent until all projects are loaded and indexed.'),
    (De: 'Die Regeln für ungenutzten Code sind nicht verfügbar.'; En: 'The rules for unused code are not available.'),
    (De: '- Zeile %d, Spalte %d: %s (%s, Konfidenz %s)'; En: '- Line %d, column %d: %s (%s, confidence %s)'),
    (De: '%d Befunde in %d Dateien (%s).'; En: '%d findings in %d files (%s).'),
    (De: '… %d weitere Befunde'; En: '… %d more findings'),
    (De: '# Ungenutzter Code'; En: '# Unused code'));

type
  /// <summary>Sammelt die Befunde von find_unused_code als Markdown-Zeilen und JSON.</summary>
  TUnusedCollector = class
  private
    FScope: TMcpRuleScope;
    FDeadCode: IMcpDeadCode;
    FLines: TStringList;
    /// <summary>JSON-Bericht; die Befunde stehen unter "findings".</summary>
    FRoot: TJSONObject;
    FCount: Integer;
    FChecked: Integer;
    /// <summary>Alle Projekte geladen und indiziert, beim Start ermittelt; sonst Grund in FReason.</summary>
    FComplete: Boolean;
    FReason: string;
    procedure AddFinding(const AFileName: string; const AFinding: TRuleFinding; var ACurrent: string);
    procedure AddHeader;
  public
    constructor Create(const AScope: TMcpRuleScope; const ADeadCode: IMcpDeadCode);
    destructor Destroy; override;
    procedure CheckFile(const AFileName: string);
    function Report(AJson: Boolean): string;
  end;

{ TUnusedCollector }

constructor TUnusedCollector.Create(const AScope: TMcpRuleScope; const ADeadCode: IMcpDeadCode);
begin
  inherited Create;
  FScope := AScope;
  FDeadCode := ADeadCode;
  FLines := TStringList.Create;
  FRoot := TJSONObject.Create;
  FRoot.AddPair('findings', TJSONArray.Create);
  FComplete := ADeadCode.Complete(FReason);
end;

destructor TUnusedCollector.Destroy;
begin
  FRoot.Free;
  FLines.Free;
  inherited;
end;

procedure TUnusedCollector.AddFinding(const AFileName: string; const AFinding: TRuleFinding; var ACurrent: string);
var
  mItem: TJSONObject;
begin
  Inc(FCount);
  if FCount > TMcpDeadCodeTools.cMaxFindings then
  begin
    Exit;
  end;
  if ACurrent = '' then
  begin
    ACurrent := TProjectPaths.RelativeTo(FScope.Root, AFileName);
    FLines.Add('');
    FLines.Add('## ' + ACurrent);
  end;
  FLines.Add(cTexts[TDeadCodeToolsText.LineColumnConfidence].Fmt([AFinding.Range.StartPos.Line + 1,
    AFinding.Range.StartPos.Character + 1, AFinding.Message, AFinding.RuleId,
    TFindingsOutput.ConfidenceText(AFinding.Confidence)]));
  mItem := TJSONObject.Create;
  FRoot.GetValue<TJSONArray>('findings').AddElement(mItem);
  mItem.AddPair('file', TProjectPaths.RelativeTo(FScope.Root, AFileName));
  mItem.AddPair('line', TJSONNumber.Create(AFinding.Range.StartPos.Line + 1));
  mItem.AddPair('column', TJSONNumber.Create(AFinding.Range.StartPos.Character + 1));
  mItem.AddPair('rule', AFinding.RuleId);
  mItem.AddPair('message', AFinding.Message);
  mItem.AddPair('confidence', ConfidenceName(AFinding.Confidence));
end;

procedure TUnusedCollector.AddHeader;
begin
  if FCount > TMcpDeadCodeTools.cMaxFindings then
  begin
    FLines.Add(cTexts[TDeadCodeToolsText.MoreFindings].Fmt([FCount - TMcpDeadCodeTools.cMaxFindings]));
  end;
  if not FComplete then
  begin
    FLines.Insert(0, cTexts[TDeadCodeToolsText.NoteUnusedPublicMemberAnd].Fmt([FReason]));
  end;
  if not FDeadCode.Available then
  begin
    FLines.Insert(0, cTexts[TDeadCodeToolsText.TheRulesForUnusedCode].Text);
  end;
  FLines.Insert(0, cTexts[TDeadCodeToolsText.FindingsInFiles].Fmt([FCount, FChecked, string.Join(', ', FDeadCode.RuleIds)]));
  FLines.Insert(0, cTexts[TDeadCodeToolsText.UnusedCode].Text);
end;

procedure TUnusedCollector.CheckFile(const AFileName: string);
var
  mText, mCurrent: string;
  mFinding: TRuleFinding;
begin
  if not FDeadCode.ReadText(AFileName, mText) then
  begin
    FLines.Add(cTexts[TDeadCodeToolsText.NotReadable].Fmt([TProjectPaths.RelativeTo(FScope.Root, AFileName)]));
    Exit;
  end;
  Inc(FChecked);
  mCurrent := '';
  for mFinding in FDeadCode.Check(AFileName, TProjectPaths.RelativeTo(FScope.Root, AFileName), mText,
    FScope.Settings) do
  begin
    AddFinding(AFileName, mFinding, mCurrent);
  end;
end;

function TUnusedCollector.Report(AJson: Boolean): string;
begin
  FRoot.AddPair('files', TJSONNumber.Create(FChecked));
  FRoot.AddPair('total', TJSONNumber.Create(FCount));
  if not FComplete then
  begin
    FRoot.AddPair('incomplete', FReason);
  end;
  if AJson then
  begin
    Exit(FRoot.ToJSON);
  end;
  AddHeader;
  Result := TrimRight(FLines.Text);
end;

{ TMcpDeadCodeTools }

class function TMcpDeadCodeTools.FindUnused(const AScope: TMcpRuleScope; const AFiles: TArray<string>;
  const ADeadCode: IMcpDeadCode; AJson: Boolean): string;
var
  mCollector: TUnusedCollector;
  mFileName: string;
begin
  mCollector := TUnusedCollector.Create(AScope, ADeadCode);
  try
    for mFileName in AFiles do
    begin
      mCollector.CheckFile(mFileName);
    end;
    Result := mCollector.Report(AJson);
  finally
    mCollector.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Mcp.Internals.DeadCodeTools', cTexts);

end.
