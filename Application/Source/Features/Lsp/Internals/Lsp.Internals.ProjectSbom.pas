/// <summary>Befehl atlas.server.sbom (#3617): Stückliste eines Projekts (CycloneDX oder SPDX) für den Release-Build der
/// IDE, vor dem Build geprüft, danach neben die exe geschrieben.</summary>
/// <remarks>
/// Befehl atlas.server.sbom (#3617): Stückliste eines Projekts (.dproj) für den Release-Build der IDE. Das Plugin ruft
/// ihn vor dem Build ohne Schreiben, um Bibliotheken ohne Version oder Lizenz, Lizenzverstöße und bekannte
/// Schwachstellen (#3616, nur mit sbom.vulnerabilities osv) zu melden, und nach dem Build mit Schreiben, damit die
/// Stückliste neben der exe liegt. Argument:
///   [{ "project": Pfad oder URI der .dproj, "config": "Release", "platform": "Win32",
///      "format": "cyclonedx" | "spdx", "write": true | false }]
/// Antwort:
///   { format: "CycloneDX 1.6", components: Anzahl, file: Zieldatei, written: true | false,
///     problems: [{ kind, component, license, licenseId, pattern, detail, file, line }] }
/// kind: versionMissing, licenseMissing, licenseDenied, licenseReview, vulnerability (detail ist die ganze Meldung),
/// vulnerabilitiesUnchecked (detail ist der Grund, ohne component). file und line nennen den ersten Eintrag im uses
/// des Programms (.dpr bzw. .dpk), der eine Unit der Bibliothek bzw. die Unit nennt, die die Laufzeitdatei lädt; ohne
/// so einen Eintrag (die Bibliothek kommt über eine andere Unit) sind sie leer bzw. 0. Die Stückliste bildet Core.Sbom,
/// die Befunde Atlas.Common.Sbom.Problems.</remarks>
unit Lsp.Internals.ProjectSbom;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Sbom.Contract,
  Lsp.Contract.Sbom,
  Lsp.Contract.Projects;

type
  TLspProjectSbom = class
  public const
    cCommand = 'atlas.server.sbom';
  public
    /// <summary>Antwort wie im Kopf beschrieben; EJsonRpcError bei fehlendem Projekt, unbekanntem Format oder wenn ARunner
    /// scheitert. AReadText liest das Programm (.dpr, sonst .dpk) neben der .dproj für file und line. Der Aufrufer
    /// übernimmt das Objekt.</summary>
    class function Run(const AArguments: TJSONArray; const ARunner: TLspSbomRunner;
      const AReadText: TLspProjectTextReader): TJSONObject; static;
    /// <summary>Kennung der Art im JSON.</summary>
    class function KindName(AKind: TSbomProblemKind): string; static;
    /// <summary>Zeile (ab 1) des ersten Eintrags im uses von AProgramText, der eine der Units ANames nennt; 0 ohne.
    /// Zeilenkommentare zählen nicht, nach dem ersten begin ist Schluss.</summary>
    class function UsesLine(const AProgramText: string; const ANames: TArray<string>): Integer; static;
  end;

implementation

uses
  System.Generics.Collections,
  System.Classes,
  Atlas.Text.Json,
  Atlas.Text.PathKeys,
  Atlas.Common.Documents.Uris,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Sbom.Report,
  Atlas.Common.Sbom.Root;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TLspProjectSbomText = (NoProject, UnknownFormat);

const
  cTexts: array[TLspProjectSbomText] of TAtlasText = (
    (De: 'Es wurde kein Projekt angegeben.'; En: 'No project was given.'),
    (De: 'Unbekanntes Format "%s" (cyclonedx oder spdx).'; En: 'Unknown format "%s" (cyclonedx or spdx).'));
  cKindNames: array[TSbomProblemKind] of string = ('versionMissing', 'licenseMissing', 'licenseDenied',
    'licenseReview', 'vulnerability', 'vulnerabilitiesUnchecked');
  cProgramExtensions: array[0..1] of string = ('.dpr', '.dpk');

{$SCOPEDENUMS OFF}

function IsNameChar(AChar: Char): Boolean;
begin
  Result := CharInSet(AChar, ['A'..'Z', 'a'..'z', '0'..'9', '_', '.']);
end;

/// <summary>Nennt die Zeile ALine eines der Wörter ANames (ganze Namen, Groß-/Kleinschreibung egal)?</summary>
function LineNamesUnit(const ALine: string; const ANames: TArray<string>): Boolean;
var
  mStart, mIndex: Integer;
  mWord, mName: string;
begin
  Result := False;
  mStart := 1;
  for mIndex := 1 to Length(ALine) + 1 do
  begin
    if (mIndex <= Length(ALine)) and IsNameChar(ALine[mIndex]) then
    begin
      Continue;
    end;
    mWord := Copy(ALine, mStart, mIndex - mStart);
    mStart := mIndex + 1;
    for mName in ANames do
    begin
      if (mWord <> '') and SameText(mWord, mName) then
      begin
        Exit(True);
      end;
    end;
  end;
end;

/// <summary>Namen der Units der Bibliothek in AFolder aus der Hülle der Stückliste.</summary>
function UnitNamesIn(const ADocument: TSbomDocument; const AFolder: string): TArray<string>;
var
  mUnit: TSbomUnit;
  mFolder: string;
begin
  Result := nil;
  mFolder := ExcludeTrailingPathDelimiter(AFolder);
  for mUnit in ADocument.Units do
  begin
    if (mUnit.Origin = TSbomUnitOrigin.Library_) and TPathKeys.Same(mUnit.Root, mFolder) then
    begin
      Result := Result + [mUnit.Name];
    end;
  end;
end;

/// <summary>Das Programm neben der .dproj: Pfad und Text von .dpr, sonst .dpk; '' ohne.</summary>
function ReadProgram(const AProject: string; const AReadText: TLspProjectTextReader; out AText: string): string;
var
  mExtension, mFileName: string;
begin
  Result := '';
  AText := '';
  for mExtension in cProgramExtensions do
  begin
    mFileName := ChangeFileExt(AProject, mExtension);
    if AReadText(mFileName, AText) then
    begin
      Exit(mFileName);
    end;
  end;
end;

/// <summary>Units, an deren uses-Eintrag AProblem steht: die, die die Laufzeitdatei lädt, sonst die der Bibliothek.
/// </summary>
function NamesOf(const AProblem: TSbomProblem; const ADocument: TSbomDocument): TArray<string>;
begin
  if AProblem.LoadedBy <> '' then
  begin
    Result := [AProblem.LoadedBy];
  end
  else
  begin
    Result := UnitNamesIn(ADocument, AProblem.Folder);
  end;
end;

function ProblemJson(const AProblem: TSbomProblem; const ADocument: TSbomDocument; const AProgramFile,
  AProgramText: string): TJSONObject;
var
  mLine: Integer;
  mFile: string;
begin
  mLine := 0;
  mFile := '';
  if AProgramFile <> '' then
  begin
    mLine := TLspProjectSbom.UsesLine(AProgramText, NamesOf(AProblem, ADocument));
    if mLine > 0 then
    begin
      mFile := AProgramFile;
    end;
  end;
  Result := TJSONObject.Create;
  Result.AddPair('kind', TLspProjectSbom.KindName(AProblem.Kind));
  Result.AddPair('component', AProblem.Component);
  Result.AddPair('license', AProblem.License);
  Result.AddPair('licenseId', AProblem.LicenseId);
  Result.AddPair('pattern', AProblem.Pattern);
  Result.AddPair('detail', AProblem.Detail);
  Result.AddPair('file', mFile);
  Result.AddPair('line', TJSONNumber.Create(mLine));
end;

function RequestOf(const AOptions: TJSONObject): TLspSbomRequest;
var
  mFormat: string;
begin
  Result := Default(TLspSbomRequest);
  Result.Project := TDocumentUris.PathOrSelf(TJsonRead.Text(AOptions, 'project'));
  if Result.Project = '' then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TLspProjectSbomText.NoProject].Text);
  end;
  Result.Config := TJsonRead.Text(AOptions, 'config');
  Result.Platform := TJsonRead.Text(AOptions, 'platform');
  Result.Write := TJsonRead.Flag(AOptions, 'write');
  // Nach dem Build liest niemand die Befunde: Die Prüfung war davor.
  Result.CheckVulnerabilities := not Result.Write;
  mFormat := TJsonRead.Text(AOptions, 'format');
  if (mFormat <> '') and not TSbom.TryParseFormat(mFormat, Result.Format) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TLspProjectSbomText.UnknownFormat].Fmt([mFormat]));
  end;
end;

{ TLspProjectSbom }

class function TLspProjectSbom.KindName(AKind: TSbomProblemKind): string;
begin
  Result := cKindNames[AKind];
end;

class function TLspProjectSbom.UsesLine(const AProgramText: string; const ANames: TArray<string>): Integer;
var
  mLines: TStringList;
  mIndex: Integer;
  mLine: string;
begin
  Result := 0;
  if Length(ANames) = 0 then
  begin
    Exit;
  end;
  mLines := TStringList.Create;
  try
    mLines.Text := AProgramText;
    for mIndex := 0 to mLines.Count - 1 do
    begin
      mLine := Trim(mLines[mIndex]);
      if SameText(mLine, 'begin') then
      begin
        Break;
      end;
      if not mLine.StartsWith('//') and LineNamesUnit(mLine, ANames) then
      begin
        Exit(mIndex + 1);
      end;
    end;
  finally
    mLines.Free;
  end;
end;

class function TLspProjectSbom.Run(const AArguments: TJSONArray; const ARunner: TLspSbomRunner;
  const AReadText: TLspProjectTextReader): TJSONObject;
var
  mOptions: TJSONObject;
  mRequest: TLspSbomRequest;
  mResult: TLspSbomResult;
  mError, mProgramFile, mProgramText: string;
  mProblems: TJSONArray;
  mProblem: TSbomProblem;
begin
  mOptions := nil;
  if (AArguments <> nil) and (AArguments.Count > 0) then
  begin
    mOptions := TJsonRead.AsObject(AArguments.Items[0]);
  end;
  mRequest := RequestOf(mOptions);
  if not ARunner(mRequest, mResult, mError) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, mError);
  end;
  mProgramFile := ReadProgram(mRequest.Project, AReadText, mProgramText);
  mProblems := TJSONArray.Create;
  for mProblem in mResult.Problems do
  begin
    mProblems.AddElement(ProblemJson(mProblem, mResult.Document, mProgramFile, mProgramText));
  end;
  Result := TJSONObject.Create;
  Result.AddPair('format', TSbomReport.FormatLabel(mRequest.Format));
  Result.AddPair('components', TJSONNumber.Create(Length(mResult.Document.Components)));
  Result.AddPair('file', mResult.FileName);
  Result.AddPair('written', TJSONBool.Create(mResult.Written));
  Result.AddPair('problems', mProblems);
end;

initialization
  TAtlasTextTables.Add('Lsp.Internals.ProjectSbom', cTexts);

end.
