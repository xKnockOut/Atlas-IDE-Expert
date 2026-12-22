/// <summary>Zähler des Befund-Caches: wie viele Dateien ein Prüflauf übernommen, teilweise oder ganz geprüft hat und
/// warum.</summary>
/// <remarks>
/// Zähler des Befund-Caches (#3957) für --timings und den Serverstatus: je Datei ein Ergebnis (TCheckCacheResult).
/// TCheckProfiler sammelt sie mit den Zeiten des Laufs; Anzeige als Markdown und JSON hier, damit Linter und
/// Projektprüfung des Servers dasselbe zeigen. Ohne Cache (Total = 0) zeigt niemand etwas.</remarks>
unit Atlas.Common.Diagnostics.CheckCache;

interface

uses
  System.JSON;

type
{$SCOPEDENUMS ON}
  /// <summary>Was der Befund-Cache einer Datei gebracht hat.</summary>
  TCheckCacheResult = (
    /// <summary>Alle Befunde übernommen, nichts geprüft.</summary>
    Reused,
    /// <summary>Nur die Regeln neu, die fremde Rümpfe lesen; die Befunde blieben gleich.</summary>
    BodyRules,
    /// <summary>Nur die projektweiten Regeln neu; die Befunde blieben gleich.</summary>
    ProjectRules,
    /// <summary>Ganz geprüft: noch nicht im Cache.</summary>
    NewFile,
    /// <summary>Ganz geprüft: Datei oder Formulardatei geändert.</summary>
    FileChanged,
    /// <summary>Ganz geprüft: Der sichtbare Teil einer verwendeten Unit hat sich geändert.</summary>
    UsedUnitChanged,
    /// <summary>Ganz geprüft: Das Projekt hat sich geändert, und die Datei enthält Unterdrückungen.</summary>
    Suppressions,
    /// <summary>Ganz geprüft: Projektweite Regeln melden etwas anderes als im letzten Lauf.</summary>
    ProjectFindings,
    /// <summary>Ganz geprüft: Stichprobe (--verify-findings-cache).</summary>
    Sample);
{$SCOPEDENUMS OFF}

  /// <summary>Zahl der Dateien je Ergebnis.</summary>
  TCheckCacheCounts = record
    Files: array[TCheckCacheResult] of Integer;
    /// <summary>Alle gezählten Dateien; 0 = Lauf ohne Befund-Cache.</summary>
    function Total: Integer;
    /// <summary>Ganz geprüfte Dateien.</summary>
    function Checked: Integer;
    /// <summary>Drei Zeilen als Markdown-Liste mit Zeilenende: übernommen, teilweise und ganz geprüft (mit den Gründen,
    /// die vorkamen); '' ohne gezählte Dateien.</summary>
    function ToMarkdown: string;
    /// <summary>{"reused", "bodyRules", "projectRules", "checked": {"total", je Grund eine Zahl}}, auch Nullen; der
    /// Aufrufer übernimmt das Objekt.</summary>
    function ToJson: TJSONObject;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  TCheckCacheText = (Reused, Partly, Checked, NewFile, FileChanged, UsedUnitChanged, Suppressions, ProjectFindings,
    Sample);

const
  cTexts: array[TCheckCacheText] of TAtlasText = (
    (De: '- Befund-Cache: %d von %d Dateien ohne Prüfung übernommen';
     En: '- Findings cache: %d of %d files taken without a check'),
    (De: '- Nur projektweite Regeln neu: %d Dateien, davon %d nur mit Regeln, die fremde Rümpfe lesen';
     En: '- Only project-wide rules again: %d files, %d of them only with rules that read bodies of other units'),
    (De: '- Ganz geprüft: %d Dateien'; En: '- Checked completely: %d files'),
    (De: 'neu'; En: 'new'),
    (De: 'geändert'; En: 'changed'),
    (De: 'verwendete Unit geändert'; En: 'used unit changed'),
    (De: 'mit Unterdrückungen'; En: 'with suppressions'),
    (De: 'projektweite Befunde anders'; En: 'project-wide findings differ'),
    (De: 'Stichprobe'; En: 'sample'));

{$SCOPEDENUMS OFF}

const
  /// <summary>Erster Grund für eine ganze Prüfung.</summary>
  cFirstChecked = TCheckCacheResult.NewFile;
  /// <summary>JSON-Namen der Gründe.</summary>
  cReasonNames: array[cFirstChecked..High(TCheckCacheResult)] of string = ('new', 'changed', 'usedUnitChanged',
    'suppressions', 'projectFindings', 'sample');
  /// <summary>Texte der Gründe.</summary>
  cReasonTexts: array[cFirstChecked..High(TCheckCacheResult)] of TCheckCacheText = (TCheckCacheText.NewFile,
    TCheckCacheText.FileChanged, TCheckCacheText.UsedUnitChanged, TCheckCacheText.Suppressions,
    TCheckCacheText.ProjectFindings, TCheckCacheText.Sample);

{ TCheckCacheCounts }

function TCheckCacheCounts.Total: Integer;
var
  mResult: TCheckCacheResult;
begin
  Result := 0;
  for mResult := Low(TCheckCacheResult) to High(TCheckCacheResult) do
  begin
    Inc(Result, Files[mResult]);
  end;
end;

function TCheckCacheCounts.Checked: Integer;
var
  mResult: TCheckCacheResult;
begin
  Result := 0;
  for mResult := cFirstChecked to High(TCheckCacheResult) do
  begin
    Inc(Result, Files[mResult]);
  end;
end;

function TCheckCacheCounts.ToMarkdown: string;
var
  mReasons: string;
  mResult: TCheckCacheResult;
begin
  Result := '';
  if Total = 0 then
  begin
    Exit;
  end;
  mReasons := '';
  for mResult := cFirstChecked to High(TCheckCacheResult) do
  begin
    if Files[mResult] > 0 then
    begin
      if mReasons <> '' then
      begin
        mReasons := mReasons + ', ';
      end;
      mReasons := mReasons + Format('%s %d', [cTexts[cReasonTexts[mResult]].Text, Files[mResult]]);
    end;
  end;
  if mReasons <> '' then
  begin
    mReasons := ' (' + mReasons + ')';
  end;
  Result := cTexts[TCheckCacheText.Reused].Fmt([Files[TCheckCacheResult.Reused], Total]) + #10 +
    cTexts[TCheckCacheText.Partly].Fmt([Files[TCheckCacheResult.BodyRules] + Files[TCheckCacheResult.ProjectRules],
    Files[TCheckCacheResult.BodyRules]]) + #10 + cTexts[TCheckCacheText.Checked].Fmt([Checked]) + mReasons + #10;
end;

function TCheckCacheCounts.ToJson: TJSONObject;
var
  mChecked: TJSONObject;
  mResult: TCheckCacheResult;
begin
  Result := TJSONObject.Create;
  Result.AddPair('reused', TJSONNumber.Create(Files[TCheckCacheResult.Reused]));
  Result.AddPair('bodyRules', TJSONNumber.Create(Files[TCheckCacheResult.BodyRules]));
  Result.AddPair('projectRules', TJSONNumber.Create(Files[TCheckCacheResult.ProjectRules]));
  mChecked := TJSONObject.Create;
  Result.AddPair('checked', mChecked);
  mChecked.AddPair('total', TJSONNumber.Create(Checked));
  for mResult := cFirstChecked to High(TCheckCacheResult) do
  begin
    mChecked.AddPair(cReasonNames[mResult], TJSONNumber.Create(Files[mResult]));
  end;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Diagnostics.CheckCache', cTexts);

end.
