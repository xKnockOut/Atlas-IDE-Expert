/// <summary>MCP-Werkzeuge für Laufzeitberichte.</summary>
/// <remarks>
/// Hosted-Feature Mcp: MCP-Modus (--mcp, #48), Werkzeuge für Laufzeitberichte (#74): resolve_address löst Adressen
/// über die Map-Datei auf, analyze_report wertet einen Leck- oder Absturzbericht aus, ebenso das Diagnosepaket von
/// „Problem melden“ mit Hängern (#3636); mit issueDraft dazu der Entwurf eines Fehler-Issues (#2643). Hier nur Dateien (Map, EXE, Bericht, Paket, known-hangs.json) und
/// Projekt; Auswertung und Ausgabe in Mcp.Internals.ReportTools.</remarks>
unit Mcp.Internals.Tools.Report;

interface

uses
  Mcp.Internals.Tools.Context;

/// <summary>Meldet resolve_address und analyze_report an.</summary>
procedure RegisterReportTools(const AContext: TMcpToolContext);

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  Mcp.Contract.Errors,
  Mcp.Internals.Arguments,
  Mcp.Internals.Paths,
  Mcp.Internals.ReportTools,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Diagnostics.RuntimeReport,
  Atlas.Common.Diagnostics.Contract,
  Atlas.Common.Projects.Paths,
  Atlas.Text.CrashReport,
  Atlas.Text.IssueDraft,
  Atlas.Text.PortablePaths,
  Atlas.Text.Product.Version,
  Atlas.Text.HangReport.Package,
  Mcp.Contract.Workspace,
  Atlas.Common.Testing.TestProjects;

type
{$SCOPEDENUMS ON}
  TMcpReportText = (ResolveTool, ResolveAddresses, ResolveMessage, AddressOrMessage, MapArgument, ExeArgument,
    ProjectArgument, BaseArgument, AnalyzeTool, AnalyzeText, AnalyzeFile, MapMissing, ProjectUnreadable, BadBase, TextOrFile, AnalyzeKnown,
    AnalyzeVersion, KnownMissing, PackageTooLarge, AnalyzeIssueDraft);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TMcpReportText] of TAtlasText = (
    (De: 'Löst Adressen aus Absturzberichten über die Map-Datei des Linkers (DCC_MapFile=3) in Unit, Routine, ' +
      'Zeile und Datei im Projekt auf. Absolute Adressen gehen über die Basisadresse des Moduls (aus der EXE, sonst ' +
      'aus der Map, oder base), „Modul+$Offset“ über den Offset. Mit exe oder project prüft es, ob Map und EXE zum ' +
      'selben Build gehören.';
     En: 'Resolves addresses from crash reports through the linker map file (DCC_MapFile=3) into unit, routine, ' +
      'line and file in the project. Absolute addresses use the module base address (from the EXE, otherwise from ' +
      'the map, or base), "module+$offset" uses the offset. With exe or project it checks that map and EXE belong to ' +
      'the same build.'),
    (De: 'Adressen, getrennt durch Leerzeichen oder Komma: 0045A1B2, $0045A1B2, 0x0045A1B2 oder Kunden.exe+$5A1B2';
     En: 'Addresses separated by spaces or commas: 0045A1B2, $0045A1B2, 0x0045A1B2 or Customers.exe+$5A1B2'),
    (De: 'Statt addresses: Meldung des Fehlerdialogs wie „Exception ERangeError in Modul X.bpl bei 0089CDC2“ ' +
      'oder eine Adresse; Antwort mit Segment, Offset, Routine, Zeile und bei ERangeError/EIntOverflow der ' +
      'Laufzeitprüfung (@BoundErr, @IntOver). Steht nur eine absolute Adresse darin, für BPLs und Win64 die ' +
      'Ladeadresse in base angeben';
     En: 'Instead of addresses: message of the error dialog like "Exception ERangeError in module X.bpl at ' +
      '0089CDC2" or one address; answer with segment, offset, routine, line and for ERangeError/EIntOverflow ' +
      'the runtime check (@BoundErr, @IntOver). If it holds only an absolute address, pass the load address in ' +
      'base for BPLs and Win64'),
    (De: 'addresses oder message angeben'; En: 'Pass addresses or message'),
    (De: 'Map-Datei (.map); leer = neben exe bzw. der EXE des Projekts';
     En: 'Map file (.map); empty = next to exe or the project EXE'),
    (De: 'EXE, DLL oder BPL des Builds; für Vorzugsbasis und Prüfung gegen die Map';
     En: 'EXE, DLL or BPL of the build; for the preferred base and the check against the map'),
    (De: 'Projekt (.dproj); EXE und Map aus seinem Ausgabeordner';
     En: 'Project (.dproj); EXE and map from its output folder'),
    (De: 'Basisadresse, mit der das Modul geladen war (hex); leer = Vorzugsbasis';
     En: 'Base address the module was loaded at (hex); empty = preferred base'),
    (De: 'Wertet einen Leckbericht (FastMM4/5-Log, Meldung von ReportMemoryLeaksOnShutdown) oder einen ' +
      'Absturzbericht (madExcept, EurekaLog, JclDebug, Meldung einer Exception) aus: Lecks je Erzeugungsstelle bzw. ' +
      'Exception, Absturzadresse, betroffene Stelle im Projekt und Aufrufstapel. Stapelzeilen ohne ' +
      'Debug-Informationen löst es mit map, exe oder project über die Map-Datei auf. Auch das Diagnosepaket von ' +
      '„Problem melden“ (ZIP) oder atlas.log mit Hängern: gruppiert nach Ursache (längste Gesamtzeit zuerst) mit ' +
      'Urteil je Gruppe (neu, bekannt mit Issue, behoben in Version x, nicht Atlas) nach known-hangs.json, dazu ' +
      '„Nicht in Atlas lösbar“ und Hinweise.';
     En: 'Analyzes a leak report (FastMM4/5 log, ReportMemoryLeaksOnShutdown message) or a crash report ' +
      '(madExcept, EurekaLog, JclDebug, exception message): leaks per creation site or the exception, crash ' +
      'address, affected location in the project and call stack. With map, exe or project it resolves stack lines ' +
      'without debug information through the map file. Also the diagnostic package of "Report a problem" (ZIP) ' +
      'or atlas.log with hangs: grouped by cause (longest total time first) with a verdict per group (new, known ' +
      'with issue, fixed in version x, not Atlas) from known-hangs.json, plus "Not solvable in Atlas" and notes.'),
    (De: 'Text des Berichts'; En: 'Text of the report'),
    (De: 'Berichtsdatei im Arbeitsordner statt text; auch ein Diagnosepaket (ZIP) von „Problem melden“';
     En: 'Report file in the working folder instead of text; also a diagnostic package (ZIP) of "Report a problem"'),
    (De: 'Map-Datei %s fehlt (Linker-Option „Map-Datei: Detailliert“)';
     En: 'Map file %s is missing (linker option "Map file: Detailed")'),
    (De: 'Projekt %s ist nicht lesbar'; En: 'Project %s cannot be read'),
    (De: '"base" ist keine Hexzahl: %s'; En: '"base" is not a hex number: %s'),
    (De: 'text oder file angeben'; En: 'Pass text or file'),
    (De: 'Nur für Hänger: Datei mit den bekannten Ursachen (known-hangs.json) im Arbeitsordner; leer = die des ' +
      'Releases neben AtlasServer';
     En: 'Hangs only: file with the known causes (known-hangs.json) in the working folder; empty = the one of ' +
      'the release next to AtlasServer'),
    (De: 'Nur für Hänger: Version von Atlas im Paket, wenn sie nicht in atlas-info.txt steht (z. B. 2.4.0-rc.2); ' +
      'danach richtet sich „behoben in Version x“';
     En: 'Hangs only: Atlas version of the package if it is not in atlas-info.txt (e.g. 2.4.0-rc.2); decides ' +
      '"fixed in version x"'),
    (De: 'known-hangs.json %s fehlt'; En: 'known-hangs.json %s is missing'),
    (De: 'Das Paket %s ist größer als %d MB'; En: 'The package %s is larger than %d MB'),
    (De: 'Bei Absturz- und Leckberichten zusätzlich den Abschnitt „issueDraft“: Titel und Markdown eines ' +
      'Fehler-Issues mit eigenen Rahmen, vollem Stapel, Atlas-Version und Schritten, ohne Pfade und Benutzernamen';
     En: 'For crash and leak reports also the section "issueDraft": title and Markdown of a bug issue with own ' +
      'frames, full stack, Atlas version and steps, without paths and user names'));

const
  /// <summary>Umgebungsvariablen mit Benutzer- und Rechnernamen, die nicht im Issue-Entwurf stehen dürfen.</summary>
  cIdentityVariables: array[0..4] of string = ('USERNAME', 'USER', 'LOGNAME', 'COMPUTERNAME', 'HOSTNAME');

/// <summary>EXE aus exe bzw. project; '' ohne beide.</summary>
function ExecutableOf(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mProject: string;
  mInfo: TProjectInfo;
begin
  Result := TMcpArgs.OptionalString(AArguments, 'exe');
  if Result <> '' then
  begin
    Exit(AContext.Guard.Resolve(Result));
  end;
  mProject := TMcpArgs.OptionalString(AArguments, 'project');
  if mProject = '' then
  begin
    Exit;
  end;
  mProject := AContext.Guard.Resolve(mProject);
  if not TTestProjects.Load(mProject, '', '', AContext.Encodings, mInfo) then
  begin
    raise EMcpToolError.Create(cTexts[TMcpReportText.ProjectUnreadable].Fmt([mProject]));
  end;
  Result := TProjectPaths.ExecutableOf(mInfo);
end;

function BaseOf(const AArguments: TJSONObject): UInt64;
var
  mText: string;
begin
  Result := 0;
  mText := Trim(TMcpArgs.OptionalString(AArguments, 'base'));
  if (mText <> '') and not TCrashReports.TryParseHex(mText, Result) then
  begin
    raise EMcpToolError.Create(cTexts[TMcpReportText.BadBase].Fmt([mText]));
  end;
end;

/// <summary>Map und EXE aus den Argumenten; ASymbols.Map = nil, wenn keine angegeben ist. Der Aufrufer gibt
/// ASymbols.Map frei.</summary>
procedure LoadSymbols(const AContext: TMcpToolContext; const AArguments: TJSONObject; out ASymbols: TReportSymbols);
var
  mMapName: string;
begin
  mMapName := TMcpArgs.OptionalString(AArguments, 'map');
  if mMapName <> '' then
  begin
    mMapName := AContext.Guard.Resolve(mMapName);
  end;
  TRuntimeReports.LoadSymbols(mMapName, ExecutableOf(AContext, AArguments), BaseOf(AArguments), ASymbols);
  if ASymbols.MapState = TReportMapState.Missing then
  begin
    raise EMcpToolError.Create(cTexts[TMcpReportText.MapMissing].Fmt([ASymbols.MapName]));
  end;
end;

/// <summary>Datei einer Unit im Arbeitsordner über den Symbolindex (lädt sie über die Suchpfade nach); '' für
/// Bibliotheken und Unbekanntes.</summary>
function UnitFileOf(const AContext: TMcpToolContext): TReportUnitFileFunc;
var
  mIndex: ISymbolIndex;
  mWorkspace: IMcpWorkspace;
  mRoot: string;
begin
  mIndex := AContext.Index;
  mWorkspace := AContext.Workspace;
  mRoot := AContext.Root;
  Result :=
    function(const AUnitName, AFileName: string): string
    var
      mUnit: TUnitIndex;
    begin
      Result := '';
      mUnit := Default(TUnitIndex);
      if (AUnitName = '') or (mIndex = nil) then
      begin
        Exit;
      end;
      if not mIndex.FindUnit(AUnitName, mUnit) and (mWorkspace <> nil) and mWorkspace.EnsureUnit(AUnitName) then
      begin
        mIndex.FindUnit(AUnitName, mUnit);
      end;
      if TMcpPathGuard.IsInside(mRoot, mUnit.FileName) then
      begin
        Result := mUnit.FileName;
      end;
    end;
end;

function ToolResolveAddress(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mAddresses: TArray<TMcpAddress>;
  mSymbols: TReportSymbols;
  mMessage: string;
begin
  mMessage := TMcpArgs.OptionalString(AArguments, 'message');
  mAddresses := nil;
  if mMessage = '' then
  begin
    if TMcpArgs.OptionalString(AArguments, 'addresses') = '' then
    begin
      raise EMcpToolError.Create(cTexts[TMcpReportText.AddressOrMessage].Text);
    end;
    mAddresses := TMcpReportTools.ParseAddresses(TMcpArgs.OptionalString(AArguments, 'addresses'));
  end;
  LoadSymbols(AContext, AArguments, mSymbols);
  try
    if mMessage <> '' then
    begin
      Result := TMcpReportTools.ResolveMessage(mMessage, mSymbols);
    end
    else
    begin
      Result := TMcpReportTools.ResolveAddresses(mAddresses, mSymbols, UnitFileOf(AContext));
    end;
  finally
    mSymbols.Map.Free;
  end;
end;

function ReportTextOf(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mFile: string;
begin
  Result := TMcpArgs.OptionalString(AArguments, 'text');
  mFile := TMcpArgs.OptionalString(AArguments, 'file');
  // Berichte sind je nach Werkzeug UTF-8 oder ANSI: lesen wie Quelltext (BOM, sonst UTF-8 oder Codepage).
  if (Result = '') and (mFile <> '') and not AContext.ReadText(AContext.Guard.Resolve(mFile), Result) then
  begin
    Result := '';
  end;
  if Trim(Result) = '' then
  begin
    raise EMcpToolError.Create(cTexts[TMcpReportText.TextOrFile].Text);
  end;
end;

const
  /// <summary>Größe, über der ein Diagnosepaket nicht gelesen wird (es liegt ganz im Speicher).</summary>
  cMaxPackageMb = 64;
  cKnownFileName = 'known-hangs.json';

/// <summary>Pfad der Datei file, wenn sie eine ZIP-Datei ist (Kennung „PK“), und text nicht gegeben ist; sonst ''.
/// </summary>
function ZipFileOf(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mStream: TFileStream;
  mHead: array[0..3] of Byte;
begin
  Result := '';
  if (TMcpArgs.OptionalString(AArguments, 'text') <> '') or (TMcpArgs.OptionalString(AArguments, 'file') = '') then
  begin
    Exit;
  end;
  Result := AContext.Guard.Resolve(TMcpArgs.OptionalString(AArguments, 'file'));
  if not TFile.Exists(Result) then
  begin
    Exit('');
  end;
  mStream := TFileStream.Create(Result, fmOpenRead or fmShareDenyNone);
  try
    if (mStream.Read(mHead, SizeOf(mHead)) <> SizeOf(mHead)) or (mHead[0] <> Ord('P')) or (mHead[1] <> Ord('K')) or
      (mHead[2] <> 3) or (mHead[3] <> 4) then
    begin
      Result := '';
    end
    else if mStream.Size > Int64(cMaxPackageMb) * 1024 * 1024 then
    begin
      raise EMcpToolError.Create(cTexts[TMcpReportText.PackageTooLarge].Fmt([Result, cMaxPackageMb]));
    end;
  finally
    mStream.Free;
  end;
end;

/// <summary>Inhalt von known-hangs.json: aus known, sonst die des Releases neben AtlasServer; '' ohne Datei.
/// </summary>
function KnownJsonOf(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mFile: string;
begin
  Result := '';
  mFile := TMcpArgs.OptionalString(AArguments, 'known');
  if mFile <> '' then
  begin
    mFile := AContext.Guard.Resolve(mFile);
    if not TFile.Exists(mFile) then
    begin
      raise EMcpToolError.Create(cTexts[TMcpReportText.KnownMissing].Fmt([mFile]));
    end;
  end
  else
  begin
    mFile := TPath.Combine(ExtractFilePath(ParamStr(0)), cKnownFileName);
  end;
  if TFile.Exists(mFile) then
  begin
    Result := THangPackage.DecodeText(TFile.ReadAllBytes(mFile));
  end;
end;

/// <summary>Was der Issue-Entwurf aus der Umgebung des Servers braucht: Atlas-Version, Arbeitsbereich und Benutzer-
/// und Rechnername zum Anonymisieren, Sprache.</summary>
function IssueDraftBase(const AContext: TMcpToolContext): TIssueDraftInput;
var
  mVariable: TPair<string, string>;
begin
  Result := Default(TIssueDraftInput);
  Result.AtlasVersion := TAtlasVersion.cVersion;
  if AContext.Root <> '' then
  begin
    Result.Roots := [AContext.Root];
  end;
  for mVariable in TPortablePaths.FromEnvironment(cIdentityVariables) do
  begin
    Result.Identity := Result.Identity + [mVariable.Value];
  end;
  Result.English := TAtlasLocale.Language = TTextLanguage.English;
end;

/// <summary>Abschnitt issueDraft, wenn das Argument gesetzt ist; sonst ''.</summary>
function IssueDraftOf(const AContext: TMcpToolContext; const AArguments: TJSONObject; const AText: string;
  const ASymbols: TReportSymbols): string;
var
  mWanted: Boolean;
begin
  Result := '';
  if (AArguments = nil) or not AArguments.TryGetValue<Boolean>('issueDraft', mWanted) or not mWanted then
  begin
    Exit;
  end;
  Result := TMcpReportTools.IssueDraftSection(AText, ASymbols, UnitFileOf(AContext), IssueDraftBase(AContext));
  if Result <> '' then
  begin
    Result := sLineBreak + sLineBreak + Result;
  end;
end;

function ToolAnalyzeReport(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mText, mZip: string;
  mSymbols: TReportSymbols;
  mHangs: THangRequest;
begin
  mZip := ZipFileOf(AContext, AArguments);
  if mZip = '' then
  begin
    mText := ReportTextOf(AContext, AArguments);
  end;
  mHangs := Default(THangRequest);
  mHangs.KnownJson := KnownJsonOf(AContext, AArguments);
  mHangs.Version := Trim(TMcpArgs.OptionalString(AArguments, 'version'));
  LoadSymbols(AContext, AArguments, mSymbols);
  try
    if mZip <> '' then
    begin
      Result := TMcpReportTools.AnalyzeHangPackage(TFile.ReadAllBytes(mZip), mSymbols, mHangs);
    end
    else
    begin
      Result := TMcpReportTools.AnalyzeReport(mText, mSymbols, UnitFileOf(AContext), mHangs) +
        IssueDraftOf(AContext, AArguments, mText, mSymbols);
    end;
  finally
    mSymbols.Map.Free;
  end;
end;

/// <summary>Gemeinsame Argumente für Map, EXE, Projekt und Basis.</summary>
function SymbolProperties: string;
begin
  Result := SchemaWith(
    '"map":{"type":"string","description":%s},' +
    '"exe":{"type":"string","description":%s},' +
    '"project":{"type":"string","description":%s},' +
    '"base":{"type":"string","description":%s}',
    [cTexts[TMcpReportText.MapArgument].Text,
    cTexts[TMcpReportText.ExeArgument].Text,
    cTexts[TMcpReportText.ProjectArgument].Text,
    cTexts[TMcpReportText.BaseArgument].Text]);
end;

procedure RegisterReportTools(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('resolve_address', cTexts[TMcpReportText.ResolveTool].Text,
    SchemaWith('{"type":"object","properties":{"addresses":{"type":"string","description":%s},' +
      '"message":{"type":"string","description":%s},',
      [cTexts[TMcpReportText.ResolveAddresses].Text, cTexts[TMcpReportText.ResolveMessage].Text]) +
      SymbolProperties + '}}',
    ContextTool(AContext, ToolResolveAddress));
  AContext.Server.AddTool('analyze_report', cTexts[TMcpReportText.AnalyzeTool].Text,
    SchemaWith('{"type":"object","properties":{"text":{"type":"string","description":%s},' +
      '"file":{"type":"string","description":%s},"known":{"type":"string","description":%s},' +
      '"version":{"type":"string","description":%s},' +
      '"issueDraft":{"type":"boolean","default":false,"description":%s},',
      [cTexts[TMcpReportText.AnalyzeText].Text, cTexts[TMcpReportText.AnalyzeFile].Text,
      cTexts[TMcpReportText.AnalyzeKnown].Text, cTexts[TMcpReportText.AnalyzeVersion].Text,
      cTexts[TMcpReportText.AnalyzeIssueDraft].Text]) + SymbolProperties +
      '}}',
    ContextTool(AContext, ToolAnalyzeReport));
end;

initialization
  TAtlasTextTables.Add('Mcp.Internals.Tools.Report', cTexts);

end.
