/// <summary>Auswertung der Hänger in der IDE, ohne VCL und aus jedem Thread aufrufbar.</summary>
/// <remarks>
/// Auswertung der Hänger in der IDE (#3636), ohne VCL und aus jedem Thread aufrufbar: der Knopf „Auswerten“ im Dialog
/// „Problem melden“ und im Fenster „Atlas-Diagnose“ reicht die Dateien des Diagnosepakets (TAtlasDiagnosticPackage.
/// Build, so wie sie in die ZIP-Datei kämen) hierher; die Auswertung selbst ist dieselbe wie beim MCP-Werkzeug
/// analyze_report (Atlas.Text.HangReport.*).
/// - Bekannte Ursachen: known-hangs.json neben dem Plugin (oder eine Ebene darüber), mit jedem Release geliefert.
///   Fehlt die Datei oder ist sie nicht gültig, läuft die Auswertung ohne Urteile weiter und sagt es.
/// - Symbole: Atlas-Rahmen löst die Map neben der BPL auf, aber nur, wenn das Paket von dieser Version stammt; die
///   Offsets einer anderen Version passten nicht zur Map.
/// - Das Ergebnis nennt nur, was im Paket steht (#1478, #3373), und kommt als Text ohne Markdown samt den Nummern der
///   Issues, die das Fenster als Links zeigt.</remarks>
unit Atlas.IDE.Base.Platform.Diagnostics.HangAnalysis;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Package;

type
  /// <summary>Ergebnis einer Auswertung: der Text für ein Textfeld, die Issues dazu und, wenn nichts auszuwerten ist,
  /// der Grund.</summary>
  TAtlasHangOutcome = record
    /// <summary>Text ohne Markdown, in der Sprache der Oberfläche; '' bei einem Problem.</summary>
    Text: string;
    /// <summary>Nummern der Issues, die der Text nennt (jede einmal).</summary>
    Issues: TArray<Integer>;
    /// <summary>Warum nichts auszuwerten ist (kurz, englisch, ohne Pfade); '' sonst.</summary>
    Problem: string;
  end;

  TAtlasIdeHangAnalysis = class
  public const
    /// <summary>Datei der bekannten Ursachen im Release.</summary>
    cKnownFileName = 'known-hangs.json';
  public
    /// <summary>Pfad von known-hangs.json neben dem Plugin (AInstallFolder) oder eine Ebene darüber; '' ohne Datei.
    /// </summary>
    class function KnownFile(const AInstallFolder: string): string; static;
    /// <summary>Wertet die Dateien AFiles aus; AKnownFile aus KnownFile ('' = ohne Urteile), AEnglish wählt die
    /// Sprache. Wirft keine Ausnahme: Ein Fehler steht in Problem.</summary>
    class function Run(const AFiles: TAtlasPackageFiles; const AKnownFile: string; AEnglish: Boolean):
      TAtlasHangOutcome; static;
    /// <summary>Wie Run, baut die Dateien aber erst selbst (TAtlasDiagnosticPackage.Build aus AInput und den Teilen
    /// AParts): für den Hintergrund, wo das Lesen der Protokolle nicht den Hauptthread aufhält.</summary>
    class function RunPackage(const AInput: TAtlasPackageInput; AParts: TAtlasPackageParts;
      const AKnownFile: string; AEnglish: Boolean): TAtlasHangOutcome; static;
  end;

implementation

uses
  Atlas.Plugin.Product.Version,
  Atlas.Plugin.Files.DataFile,
  Atlas.Text.HangReport.Contract,
  Atlas.Text.HangReport.Known,
  Atlas.Text.HangReport.Analysis,
  Atlas.Text.HangReport.Render,
  Atlas.Text.HangReport.Package,
  Atlas.IDE.Base.Platform.Diagnostics.StackCapture;

const
  cParentFolder = '..';
  cFailed = 'the analysis failed (%s)';

/// <summary>Ergebnis eines Fehlers: nur die Klasse im Grund, die Meldung kann Pfade enthalten.</summary>
function Failed(AError: Exception): TAtlasHangOutcome;
begin
  Result := Default(TAtlasHangOutcome);
  Result.Problem := Format(cFailed, [AError.ClassName]);
end;

/// <summary>AFolder mit Trennzeichen am Ende, wenn dort known-hangs.json liegt; '' sonst.</summary>
function FolderWithKnown(const AFolder: string): string;
begin
  Result := IncludeTrailingPathDelimiter(AFolder);
  if not FileExists(Result + TAtlasIdeHangAnalysis.cKnownFileName) then
  begin
    Result := '';
  end;
end;

/// <summary>Text der Datei der bekannten Ursachen; '' ohne Datei (dann nimmt die Auswertung keine Urteile).</summary>
function KnownText(const AKnownFile: string): string;
begin
  Result := '';
  if (AKnownFile <> '') and not TAtlasDataFile.TryRead(AKnownFile, Result) then
  begin
    Result := '';
  end;
end;

/// <summary>Das Paket, wie es in die ZIP-Datei käme, als gelesene Hänger.</summary>
function ReadPackage(const AFiles: TAtlasPackageFiles): THangPackageResult;
var
  mNames: TArray<string>;
  mContents: TArray<TBytes>;
  mIndex: Integer;
begin
  SetLength(mNames, Length(AFiles));
  SetLength(mContents, Length(AFiles));
  for mIndex := 0 to High(AFiles) do
  begin
    mNames[mIndex] := AFiles[mIndex].Name;
    mContents[mIndex] := AFiles[mIndex].Content;
  end;
  Result := THangPackage.ReadFiles(mNames, mContents);
end;

/// <summary>Löst einen Rahmen "Modul+Offset" über die Map neben der BPL auf; nur für Pakete dieser Version.</summary>
function PluginSymbolizer(const AVersion: string): THangSymbolizer;
begin
  Result := nil;
  if AVersion <> TAtlasPluginVersion.cVersion then
  begin
    Exit;
  end;
  Result :=
    function(const AFrame: string): string
    var
      mResolved: TArray<string>;
    begin
      Result := '';
      mResolved := TAtlasIdeStackCapture.Symbolize(TArray<string>.Create(AFrame));
      // Symbolize hängt " Routine (Datei:Zeile)" an den Rahmen; ohne Treffer bleibt er unverändert.
      if (Length(mResolved) = 1) and (Length(mResolved[0]) > Length(AFrame) + 1) and
        mResolved[0].StartsWith(AFrame + ' ') then
      begin
        Result := Copy(mResolved[0], Length(AFrame) + 2, MaxInt);
      end;
    end;
end;

function Evaluate(const AFiles: TAtlasPackageFiles; const AKnownFile: string; AEnglish: Boolean):
  TAtlasHangOutcome;
var
  mPackage: THangPackageResult;
  mVersion: string;
  mAnalysis: THangAnalysis;
begin
  Result := Default(TAtlasHangOutcome);
  mPackage := ReadPackage(AFiles);
  if mPackage.Problem <> '' then
  begin
    Result.Problem := mPackage.Problem;
    Exit;
  end;
  mVersion := mPackage.Version;
  if mVersion = '' then
  begin
    mVersion := mPackage.Log.Version;
  end;
  mAnalysis := THangAnalyzer.Run(mPackage.Log, TKnownHangsFile.Parse(KnownText(AKnownFile)), mVersion,
    PluginSymbolizer(mVersion));
  Result.Text := THangRender.Plain(THangRender.Text(mAnalysis, AEnglish));
  Result.Issues := THangRender.Issues(mAnalysis);
end;

{ TAtlasIdeHangAnalysis }

class function TAtlasIdeHangAnalysis.KnownFile(const AInstallFolder: string): string;
begin
  Result := '';
  if AInstallFolder = '' then
  begin
    Exit;
  end;
  Result := FolderWithKnown(AInstallFolder);
  if Result = '' then
  begin
    Result := FolderWithKnown(ExpandFileName(IncludeTrailingPathDelimiter(AInstallFolder) + cParentFolder));
  end;
  if Result <> '' then
  begin
    Result := Result + cKnownFileName;
  end;
end;

class function TAtlasIdeHangAnalysis.Run(const AFiles: TAtlasPackageFiles; const AKnownFile: string;
  AEnglish: Boolean): TAtlasHangOutcome;
begin
  try
    Result := Evaluate(AFiles, AKnownFile, AEnglish);
  except
    on E: Exception do
    begin
      Result := Failed(E);
    end;
  end;
end;

class function TAtlasIdeHangAnalysis.RunPackage(const AInput: TAtlasPackageInput; AParts: TAtlasPackageParts;
  const AKnownFile: string; AEnglish: Boolean): TAtlasHangOutcome;
begin
  try
    Result := Evaluate(TAtlasDiagnosticPackage.Build(AInput, AParts), AKnownFile, AEnglish);
  except
    on E: Exception do
    begin
      Result := Failed(E);
    end;
  end;
end;

end.
