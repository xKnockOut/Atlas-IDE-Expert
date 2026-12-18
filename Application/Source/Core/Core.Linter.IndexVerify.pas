/// <summary>--index-verify: vergleicht den Symbolindex mit der XML-Ausgabe von dcc.</summary>
/// <remarks>
/// Host-Rolle Core: --index-verify &lt;Ordner&gt; [--index-verify-report &lt;Datei&gt;] (#2996). Nach der Prüfung
/// vergleicht der
/// Lauf den Symbolindex mit der XML-Ausgabe von dcc (--doc, DCC_OutputXMLDocumentation): je .xml-Datei im Ordner und
/// seinen Unterordnern die Unit gleichen Namens im Index. Die XML-Dateien entstehen unter Windows mit Delphi
/// (Tools/Probe-CompilerXml.ps1 zeigt den Weg über die Bau-IDE); der Vergleich selbst läuft überall. Bericht als
/// Markdown, mit Endung .json JSON; ohne Datei auf stderr. Exit-Code: 1 bei Abweichungen (wenn die Prüfung selbst
/// sauber war), 3 ohne Index oder ohne Ordner.</remarks>
unit Core.Linter.IndexVerify;

interface

uses
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Verification,
  Core.CommandLine;

type
  TLinterIndexVerify = class
  public
    /// <summary>Liest alle .xml-Dateien aus AFolder und vergleicht jede Unit mit AIndex. Dateien ohne Deklarationen
    /// (Projektdateien mit nur contains) werden übergangen, dieselbe Unit in mehreren Dateien zählt einmal.</summary>
    class function Verify(const AFolder: string; const AIndex: ISymbolIndex): TIndexVerificationRun; static;
    /// <summary>Bericht zu ARun: JSON bei einer .json-Datei in AOptions.IndexVerifyFile, sonst Markdown.</summary>
    class function ReportText(const AOptions: TCommandLineOptions; const ARun: TIndexVerificationRun): string;
      static;
    /// <summary>Vergleich und Bericht für --index-verify; Zahl der Abweichungen, -1 ohne Index oder Ordner (die
    /// Meldung steht dann auf stderr).</summary>
    class function Write(const AOptions: TCommandLineOptions; const AIndex: ISymbolIndex): Integer; static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Generics.Collections,
  Atlas.Common.Index.Verification.Doc,
  Atlas.Common.Index.Verification.Report,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Projects.Xml,
  Core.Linter.Output;

{$SCOPEDENUMS ON}

type
  TLinterIndexVerifyText = (NoIndex, NoFolder, Written);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TLinterIndexVerifyText] of TAtlasText = (
    (De: '--index-verify braucht den Symbolindex (nicht mit --no-index, --metrics oder --todos)';
    En: '--index-verify needs the symbol index (not with --no-index, --metrics or --todos)'),
    (De: 'Ordner mit der XML-Ausgabe von dcc nicht gefunden: %s';
    En: 'Folder with the XML output of dcc not found: %s'),
    (De: 'Index-Vergleich geschrieben: %s'; En: 'Index comparison written: %s'));

type
  TVerifyRun = class
  strict private
    FIndex: ISymbolIndex;
    FSeen: TStringList;
    FResults: TList<TIndexVerificationResult>;
    FNotInIndex: TList<string>;
    FUnreadable: TList<string>;
    procedure CompareUnit(const ACompiler: TCompilerUnit);
    procedure ReadFile(const AFileName: string);
  public
    constructor Create(const AIndex: ISymbolIndex);
    destructor Destroy; override;
    function Run(const AFolder: string): TIndexVerificationRun;
  end;

constructor TVerifyRun.Create(const AIndex: ISymbolIndex);
begin
  inherited Create;
  FIndex := AIndex;
  FSeen := TStringList.Create;
  FSeen.CaseSensitive := False;
  FResults := TList<TIndexVerificationResult>.Create;
  FNotInIndex := TList<string>.Create;
  FUnreadable := TList<string>.Create;
end;

destructor TVerifyRun.Destroy;
begin
  FUnreadable.Free;
  FNotInIndex.Free;
  FResults.Free;
  FSeen.Free;
  inherited Destroy;
end;

procedure TVerifyRun.CompareUnit(const ACompiler: TCompilerUnit);
var
  mUnit: TUnitIndex;
begin
  if FIndex.FindUnit(ACompiler.UnitName, mUnit) then
  begin
    FResults.Add(TIndexVerification.Compare(mUnit, ACompiler));
  end
  else
  begin
    FNotInIndex.Add(ACompiler.UnitName);
  end;
end;

procedure TVerifyRun.ReadFile(const AFileName: string);
var
  mUnit: TCompilerUnit;
begin
  try
    mUnit := TCompilerDoc.Parse(TFile.ReadAllText(AFileName, TEncoding.UTF8));
  except
    on E: EXmlError do
    begin
      FUnreadable.Add(ExtractFileName(AFileName) + ': ' + E.Message);
      Exit;
    end;
  end;
  if (mUnit.UnitName = '') or (Length(mUnit.Symbols) = 0) or (FSeen.IndexOf(mUnit.UnitName) >= 0) then
  begin
    Exit;
  end;
  FSeen.Add(mUnit.UnitName);
  CompareUnit(mUnit);
end;

function TVerifyRun.Run(const AFolder: string): TIndexVerificationRun;
var
  mFiles: TArray<string>;
  mFile: string;
begin
  mFiles := TDirectory.GetFiles(AFolder, '*.xml', TSearchOption.soAllDirectories);
  TArray.Sort<string>(mFiles);
  for mFile in mFiles do
  begin
    ReadFile(mFile);
  end;
  Result := Default(TIndexVerificationRun);
  Result.Results := FResults.ToArray;
  Result.NotInIndex := FNotInIndex.ToArray;
  Result.Unreadable := FUnreadable.ToArray;
end;

class function TLinterIndexVerify.Verify(const AFolder: string; const AIndex: ISymbolIndex): TIndexVerificationRun;
var
  mRun: TVerifyRun;
begin
  mRun := TVerifyRun.Create(AIndex);
  try
    Result := mRun.Run(AFolder);
  finally
    mRun.Free;
  end;
end;

class function TLinterIndexVerify.ReportText(const AOptions: TCommandLineOptions;
  const ARun: TIndexVerificationRun): string;
begin
  if SameText(ExtractFileExt(AOptions.IndexVerifyFile), '.json') then
  begin
    Result := TIndexVerificationReport.Json(ARun);
  end
  else
  begin
    Result := TIndexVerificationReport.Markdown(ARun, -1);
  end;
end;

class function TLinterIndexVerify.Write(const AOptions: TCommandLineOptions; const AIndex: ISymbolIndex): Integer;
var
  mRun: TIndexVerificationRun;
  mText: string;
begin
  Result := -1;
  if AIndex = nil then
  begin
    TLinterOutput.Error(cTexts[TLinterIndexVerifyText.NoIndex].Text);
    Exit;
  end;
  if not TDirectory.Exists(AOptions.IndexVerifyFolder) then
  begin
    TLinterOutput.Error(cTexts[TLinterIndexVerifyText.NoFolder].Fmt([AOptions.IndexVerifyFolder]));
    Exit;
  end;
  mRun := Verify(AOptions.IndexVerifyFolder, AIndex);
  mText := ReportText(AOptions, mRun);
  if AOptions.IndexVerifyFile = '' then
  begin
    TLinterOutput.Error(mText);
  end
  else
  begin
    ForceDirectories(ExtractFileDir(TPath.GetFullPath(AOptions.IndexVerifyFile)));
    TLinterOutput.SaveUtf8(AOptions.IndexVerifyFile, mText);
    TLinterOutput.Error(cTexts[TLinterIndexVerifyText.Written].Fmt([AOptions.IndexVerifyFile]));
  end;
  Result := mRun.DeviationCount;
end;

initialization
  TAtlasTextTables.Add('Core.Linter.IndexVerify', cTexts);

end.
