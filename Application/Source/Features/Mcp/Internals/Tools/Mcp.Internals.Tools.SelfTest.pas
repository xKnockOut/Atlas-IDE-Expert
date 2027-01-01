/// <summary>MCP-Werkzeug get_last_selftest.</summary>
/// <remarks>
/// Hosted-Feature Mcp: MCP-Modus (--mcp, #48), der letzte Selbsttest der IDE (get_last_selftest, #3638).</remarks>
unit Mcp.Internals.Tools.SelfTest;

interface

uses
  Mcp.Internals.Tools.Context;

/// <summary>Meldet get_last_selftest an.</summary>
procedure AddGetLastSelfTest(const AContext: TMcpToolContext);

implementation

uses
  System.SysUtils,
  System.Math,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  Mcp.Contract.Errors,
  Mcp.Internals.LastSelfTest,
  Atlas.Text.SelfTest.ResultFile,
  Atlas.Common.Index.CacheDirectory,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Documents.FileEncoding;

type
{$SCOPEDENUMS ON}
  TMcpSelfTestToolText = (Tool, SetId, Only, Max, Format);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TMcpSelfTestToolText] of TAtlasText = (
    (De: 'Ergebnis des letzten Selbsttests der IDE ohne neuen Lauf (#3638): Satz, Atlas-Version, Zeitpunkt, Dauer ' +
    'und Zählung; je Szenario Stand, Datei und Zeile, gescheiterter Schritt, Prüfpunkt mit erwartetem und erhaltenem ' +
    'Wert, Auszug aus atlas.log bei einer Ausnahme. Der Selbsttest spielt Szenarien in der laufenden IDE ab (Fenster ' +
    '„Atlas-Selbsttest“ oder ohne Bedienung mit Tools/Invoke-IdeSelfTest.ps1). Erst hier nachsehen, bevor die IDE ' +
    'noch einmal läuft. Lesend.';
    En: 'Result of the last self-test of the IDE without a new run (#3638): set, Atlas version, time, duration and ' +
    'counts; per scenario state, file and line, failed step, probe with expected and actual value, excerpt from ' +
    'atlas.log if an exception was logged. The self-test plays scenarios in the running IDE (window "Atlas ' +
    'Self-test" or unattended with Tools/Invoke-IdeSelfTest.ps1). Look here before running the IDE again. ' +
    'Read-only.'),
    (De: 'Kennung des Satzes ("set" der Szenariodatei); leer = der neueste Bericht';
    En: 'Set id ("set" of the scenario file); empty = the newest report'),
    (De: 'failed (Vorgabe): fehlgeschlagene und ungültige; passed: bestandene; manual: von Hand zu prüfende; ' +
    'notRun: nicht gelaufene; all: alle';
    En: 'failed (default): failed and invalid; passed: passed; manual: to be checked by hand; notRun: not run; ' +
    'all: all'),
    (De: 'Höchstens so viele Szenarien (Vorgabe 20, bis 500); der Rest als Zahl';
    En: 'At most this many scenarios (default 20, up to 500); the rest as a number'),
    (De: 'text oder json'; En: 'text or json'));

  /// <summary>So viele der neuesten Berichte werden gelesen; ältere bleiben liegen.</summary>
  cNewestReports = 30;

/// <summary>Die neuesten Berichte unter AFolder; unlesbare Dateien fallen weg. Die Namen sind Zeitstempel, die
/// Reihenfolge nach Namen ist die nach Zeit.</summary>
function LoadReports(const AFolder: string): TArray<TSelfTestFile>;
var
  mFiles: TArray<string>;
  mIndex: Integer;
  mText: string;
  mReport: TSelfTestFile;
begin
  Result := nil;
  if not TDirectory.Exists(AFolder) then
  begin
    Exit;
  end;
  mFiles := TDirectory.GetFiles(AFolder, '*.json');
  TArray.Sort<string>(mFiles);
  for mIndex := High(mFiles) downto Max(0, Length(mFiles) - cNewestReports) do
  begin
    // Das Plugin schreibt UTF-8 und ersetzt die Datei atomar; gesperrt oder halb geschrieben zählt wie nicht
    // vorhanden.
    if TFileEncoding.TryLoadText(mFiles[mIndex], nil, mText) and TSelfTestFiles.Parse(mText, mReport) then
    begin
      Result := Result + [mReport];
    end;
  end;
end;

function ToolGetLastSelfTest(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mFolder, mReason: string;
  mReports: TArray<TSelfTestFile>;
  mRequest: TMcpLastSelfTestRequest;
  mIndex: Integer;
begin
  mRequest := TMcpLastSelfTestRequest.FromArguments(AArguments);
  mFolder := TSelfTestFiles.Folder(TIndexCacheDirectory.DefaultRoot);
  mReports := LoadReports(mFolder);
  if Length(mReports) = 0 then
  begin
    Exit(TMcpLastSelfTest.NoReports(mFolder));
  end;
  mIndex := TMcpLastSelfTest.Pick(mReports, mRequest.SetId, mReason);
  if mIndex < 0 then
  begin
    raise EMcpToolError.Create(mReason);
  end;
  Result := TMcpLastSelfTest.Report(mReports[mIndex], mRequest);
end;

procedure AddGetLastSelfTest(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('get_last_selftest', cTexts[TMcpSelfTestToolText.Tool].Text,
    SchemaWith('{"type":"object","properties":{' +
      '"set":{"type":"string","description":%s},' +
      '"only":{"type":"string","enum":["failed","passed","manual","notRun","all"],"default":"failed",' +
      '"description":%s},' +
      '"max":{"type":"integer","minimum":1,"maximum":500,"default":20,"description":%s},' +
      '"format":{"type":"string","enum":["text","json"],"default":"text","description":%s}}}',
      [cTexts[TMcpSelfTestToolText.SetId].Text, cTexts[TMcpSelfTestToolText.Only].Text,
      cTexts[TMcpSelfTestToolText.Max].Text, cTexts[TMcpSelfTestToolText.Format].Text]),
    ContextTool(AContext, ToolGetLastSelfTest));
end;

initialization
  TAtlasTextTables.Add('Mcp.Internals.Tools.SelfTest', cTexts);

end.
