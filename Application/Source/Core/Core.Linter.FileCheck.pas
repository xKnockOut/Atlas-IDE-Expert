/// <summary>Prüfung einer Datei, gemeinsam für --check und die Prüfung der Änderungen (#2585).</summary>
/// <remarks>
/// Host-Rolle Core: was eine Prüfung je Datei tut, unabhängig davon, woher Text, Index und Dateiliste kommen. --check
/// (Core.Linter.Check) und atlas.server.checkChanges (Core.ChangesCheck, #2585) melden so dieselben Befunde: Pfade für
/// Regeln (relativ zur atlas.json) und Baseline (relativ zum Ziel), Projekt der Datei aus den Packages und Programmen
/// des Ziels und dem Index, danach der Abgleich mit der Baseline. Nach dem Füllen nur gelesen, daher aus mehreren
/// Threads nutzbar.</remarks>
unit Core.Linter.FileCheck;

interface

uses
  Atlas.Common.Checks.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Findings.Contract.Baseline,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Findings.Contract.Scopes,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Projects.Contract.Group,
  Atlas.Common.Projects.Facts,
  Atlas.Common.Projects.PackageReader,
  Core.Linter.Host,
  Atlas.Common.Documents.Contract;

type
  /// <summary>Was für alle Dateien eines Laufs gleich ist, und die Prüfung einer Datei damit.</summary>
  TLinterFileCheck = record
    Settings: TServerSettings;
    /// <summary>Ordner der geltenden atlas.json; Regeln bekommen Pfade relativ dazu.</summary>
    RulesRoot: string;
    /// <summary>Ordner, zu dem die Pfade der Ausgabe und der Baseline relativ sind.</summary>
    Root: string;
    /// <summary>Packages des Ziels (TakeFiles).</summary>
    Packages: TArray<TPackageSource>;
    /// <summary>Programme des Ziels, einmal je Lauf gelesen (TakeFiles, #3957).</summary>
    Programs: TArray<TProgramFacts>;
    /// <summary>Index und Projekt je Datei; nil = ohne Index.</summary>
    Projects: TCheckProjectFunc;
    /// <summary>Liest die Formulardatei neben einer Unit, etwa aus dem Editor; ohne Zuweisung setzt
    /// TakeFiles den Leser von der Platte ein.</summary>
    ReadForm: TProjectReadText;
    /// <summary>Gedächtnis der Regeln für diesen Lauf (#3957): Was mehrere Dateien brauchen, etwa die Namen aller
    /// Formulare für unused-public-member, entsteht einmal.</summary>
    Memory: ICheckMemory;
    /// <summary>Bekannte Treffer; nil = keine.</summary>
    Baseline: IRuleBaseline;
    /// <summary>Liest Packages und Programme aus den Dateien AFiles des Ziels, ohne BOM mit den Vorgaben AEncodings.
    /// </summary>
    procedure TakeFiles(const AFiles: TArray<string>; const AEncodings: IFileEncodings);
    /// <summary>Pfad von AFileName relativ zu Root, wie in Ausgabe und Baseline.</summary>
    function PathOf(const AFileName: string): string;
    /// <summary>Pfad von AFileName für die Regeln und die Ausschlüsse, relativ zu RulesRoot.</summary>
    function RulePathOf(const AFileName: string): string;
    /// <summary>Treffer der Regeln ARules in AText der Datei AFileName mit den Symbolen aus ASource, vor dem Abgleich
    /// mit der Baseline; AScopes für diesen.</summary>
    function Findings(const ARules: TCoreLinterCheckText; const AFileName, AText: string;
      const ASource: TPascalSource; out AScopes: TFindingScopes): TArray<TRuleFinding>;
    /// <summary>AFindings ohne die Treffer der Baseline; AMarks der Zustand je Treffer (nil ohne Baseline). APath aus
    /// PathOf.</summary>
    function NewFindings(const APath, AText: string; const AScopes: TFindingScopes;
      const AFindings: TArray<TRuleFinding>; out AMarks: TArray<TBaselineMark>): TArray<TRuleFinding>;
  end;

implementation

uses
  System.SysUtils,
  Core.Linter.Baseline,
  Core.Linter.Files,
  Core.Linter.Index,
  Core.Bootstrap;

{ TLinterFileCheck }

procedure TLinterFileCheck.TakeFiles(const AFiles: TArray<string>; const AEncodings: IFileEncodings);
begin
  Packages := TLinterFiles.Packages(AFiles, AEncodings);
  Programs := TProjectFacts.ProgramsOf(TLinterFiles.Programs(AFiles, AEncodings));
  if not Assigned(ReadForm) then
  begin
    ReadForm := TCoreBootstrap.SourceReader(AEncodings);
  end;
end;

function TLinterFileCheck.PathOf(const AFileName: string): string;
begin
  Result := ExtractRelativePath(IncludeTrailingPathDelimiter(Root), AFileName);
end;

function TLinterFileCheck.RulePathOf(const AFileName: string): string;
begin
  Result := TLinterFiles.RulePathOf(RulesRoot, AFileName, PathOf(AFileName));
end;

function TLinterFileCheck.Findings(const ARules: TCoreLinterCheckText; const AFileName, AText: string;
  const ASource: TPascalSource; out AScopes: TFindingScopes): TArray<TRuleFinding>;
var
  mProject: TCheckProject;
begin
  mProject := TLinterIndex.ProjectWith(AFileName, Packages, Programs, Projects);
  mProject.Services.Memory := Memory;
  mProject.ReadForm := ReadForm;
  Result := ARules(Settings, RulePathOf(AFileName), AText, mProject, ASource, AScopes);
end;

function TLinterFileCheck.NewFindings(const APath, AText: string; const AScopes: TFindingScopes;
  const AFindings: TArray<TRuleFinding>; out AMarks: TArray<TBaselineMark>): TArray<TRuleFinding>;
begin
  AMarks := nil;
  Result := AFindings;
  if Baseline <> nil then
  begin
    AMarks := Baseline.Classify(APath, AText, AScopes, AFindings);
    Result := TLinterBaseline.NewFindings(AMarks);
  end;
end;

end.
