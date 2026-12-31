/// <summary>Prüft einen Dateitext ohne Editor: Syntaxfehler des Parsers und alle Prüfregeln über die Engine.</summary>
/// <remarks>
/// Prüft einen Dateitext ohne Editor: Syntaxfehler des Parsers (Regel
/// "syntax", Fehler mit hoher Konfidenz, Meldungen mit Compilercode, #1022) und alle Prüfregeln über die
/// Engine. Grundlage für den Kommandozeilen-Linter (#95).
/// Für die Baseline (#97) liefert CheckText auf Wunsch die Routinen der Datei
/// aus demselben Syntaxbaum mit, damit nicht zweimal geparst wird.
/// Gehört die Datei zu einem Package (contains einer .dpk), erfahren die Regeln
/// das über TCheckProject (queue-nil-in-package, #943). Den Symbolindex und die
/// übrigen Projektdienste bringt TCheckProject.Services mit (#1112), wie im Server.
/// Syntaxfehler und Regeln sehen nur die aktiven {$IFDEF}-Zweige (#845, #860),
/// wie im Editor: TPascalSource bringt die Symbole des Projekts (Plattform,
/// Konfiguration, .dproj-Defines), den Dateinamen und den Include-Resolver mit,
/// damit $DEFINE aus {$I datei.inc} wirken. Ohne Angabe gelten die
/// Vordefinitionen von Delphi 13 für Win32.
/// Sprachmerkmale, die der Sprachstand des Projekts nicht kennt (#109), meldet die
/// Regel "language-feature" (#1126); Maßstab ist die ältere aus delphiVersion und
/// minDelphiVersion. Editor, Linter und MCP nutzen dieselbe Funktion.
/// </remarks>
unit Rules.Internals.Checker;

interface

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Configuration.Contract,
  Rules.Contract,
  Atlas.Common.Findings.Contract.Scopes,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Checks.Contract,
  Atlas.Common.Findings.Contract;

const
  cSyntaxRuleId = 'syntax';
  cLanguageFeatureRuleId = 'language-feature';

type

  /// <summary>Herkunft einer geprüften Datei: Projekt (#943) und Symbole samt Include-Dateien (#860).</summary>
  TCheckOrigin = record
    Project: TCheckProject;
    Source: TPascalSource;
    /// <summary>Herkunft aus dem Projekt AProject und den Symbolen ASource.</summary>
    class function Make(const AProject: TCheckProject; const ASource: TPascalSource): TCheckOrigin; static;
    /// <summary>Projekt und Quelle für AFileName aus AProject und ASource; nil wie TFileChecker.ProjectOf und
    /// TFileChecker.SourceOf.</summary>
    class function ForFile(const AProject: TCheckProjectFunc; const ASource: TPascalSourceFunc;
      const AFileName: string): TCheckOrigin; static;
  end;

  /// <summary>Dateien neben der geprüften Unit, wie dcc sie findet: Unter Windows zählt die Groß-/Kleinschreibung
  /// nicht ({$R *.DFM} neben X.dfm), auf Dateisystemen, die sie unterscheiden, sucht OnDisk die Datei im Ordner
  /// ohne Rücksicht darauf.</summary>
  TRuleFolderFiles = class
  public
    /// <summary>AFileName, wenn es die Datei gibt; sonst die Datei im selben Ordner, deren Name sich nur in der
    /// Groß-/Kleinschreibung unterscheidet; sonst AFileName unverändert.</summary>
    class function OnDisk(const AFileName: string): string; static;
    /// <summary>Liest Dateien relativ zu AFolder; False, wenn sie fehlen oder nicht lesbar sind. Namen mit "\" oder
    /// "/" (in '..\Src\X.pas') gelten auf jedem System.</summary>
    class function Reader(const AFolder: string): TRuleFileReader; static;
    /// <summary>Prüft, ob es eine Datei relativ zu AFolder gibt (fehlende Dateien aus {$I} und {$R}, #1379).
    /// </summary>
    class function Exists(const AFolder: string): TRuleFileExists; static;
    /// <summary>Prüft, ob es einen Ordner relativ zu AFolder oder absolut gibt (Suchpfade der .dproj, #3127).
    /// </summary>
    class function FolderExists(const AFolder: string): TRuleFileExists; static;
    /// <summary>.pas-Dateien unter einem Ordner relativ zu AFolder oder absolut, ohne Ordner "__…" (#3124).
    /// </summary>
    class function ListUnits(const AFolder: string): TRuleListUnits; static;
  end;

  /// <summary>Grundlage der Anbieter, die mit Regeln, Projekt und Symbolen prüfen, die der Host beim Anlegen
  /// bindet (IRuleTextChecks, IRuleBulkFix).</summary>
  TBoundRuleProvider = class(TInterfacedObject)
  protected
    FRules: TArray<IRule>;
    FProject: TCheckProjectFunc;
    FSource: TPascalSourceFunc;
  public
    /// <summary>ARules: die geprüften Regeln; AProject nil = ohne Index, ASource nil = Vordefinitionen (Win32).
    /// </summary>
    constructor Create(const ARules: TArray<IRule>; const AProject: TCheckProjectFunc;
      const ASource: TPascalSourceFunc);
  end;

  TFileChecker = class
  public
    /// <summary>Beschreibung der eingebauten Syntaxprüfung.</summary>
    class function SyntaxDescriptor: TRuleDescriptor; static;
    /// <summary>Syntaxfehler als Treffer der Regel "syntax" mit Schweregrad aus ASettings und den
    /// Korrekturen des Parsers (#1022); leer, wenn die Regel oder ihre Gruppe abgeschaltet ist.
    /// Gemeinsam für Linter, Diagnosen und Schnellkorrekturen im Editor.</summary>
    class function SyntaxFindings(const ADiagnostics: TArray<TSyntaxDiagnostic>;
      const ASettings: TServerSettings): TArray<TRuleFinding>; static;
    /// <summary>Beschreibung der Regel language-feature (#1126).</summary>
    class function LanguageFeatureDescriptor: TRuleDescriptor; static;
    /// <summary>Sprachmerkmale in ATree, die ALanguageLevel nicht kennt, als Treffer der Regel
    /// language-feature (#1126) mit Schweregrad aus ASettings; ohne die in AInactive beginnenden. Leer ohne
    /// gültigen Sprachstand oder wenn die Regel oder ihre Gruppe abgeschaltet ist.</summary>
    class function LanguageFeatureFindings(ATree: TSyntaxTree; const ASettings: TServerSettings;
      const ALanguageLevel: string; const AInactive: TArray<TTextRange>): TArray<TRuleFinding>; static;
    /// <summary>Sprachstand für Prüfungen ohne Editor: die ältere aus delphiVersion und minDelphiVersion.
    /// </summary>
    class function LanguageLevelOf(const ASettings: TServerSettings): string; static;
    /// <summary>Treffer für AText; leer, wenn ARelativePath global ausgeschlossen ist.</summary>
    class function CheckText(const ARules: TArray<IRule>; const ASettings: TServerSettings;
      const ARelativePath, AText: string): TArray<TRuleFinding>; overload; static;
    /// <summary>Wie oben, dazu die Routinen und Abschnitte der Datei (Baseline, #97).</summary>
    class function CheckText(const ARules: TArray<IRule>; const ASettings: TServerSettings;
      const ARelativePath, AText: string; out AScopes: TFindingScopes): TArray<TRuleFinding>; overload; static;
    /// <summary>Wie oben für eine Datei des Projekts AProject (#943).</summary>
    class function CheckText(const ARules: TArray<IRule>; const ASettings: TServerSettings;
      const ARelativePath, AText: string; const AProject: TCheckProject): TArray<TRuleFinding>; overload; static;
    /// <summary>Wie oben mit den Symbolen und Include-Dateien aus ASource (#860).</summary>
    class function CheckText(const ARules: TArray<IRule>; const ASettings: TServerSettings;
      const ARelativePath, AText: string; const ASource: TPascalSource): TArray<TRuleFinding>; overload; static;
    /// <summary>Wie oben mit den Symbolen aus ASource; AScopes liefert die Routinen der Datei für die
    /// Baseline.</summary>
    class function CheckText(const ARules: TArray<IRule>; const ASettings: TServerSettings;
      const ARelativePath, AText: string; const ASource: TPascalSource;
      out AScopes: TFindingScopes): TArray<TRuleFinding>; overload; static;
    /// <summary>ASource(AFileName), ohne Quelle TPascalSource.Default.</summary>
    class function SourceOf(const ASource: TPascalSourceFunc; const AFileName: string): TPascalSource; static;
    /// <summary>AProject(AFileName), ohne Quelle nur der Dateiname (ohne Index).</summary>
    class function ProjectOf(const AProject: TCheckProjectFunc; const AFileName: string): TCheckProject; static;
    /// <summary>Wie oben mit Projekt (#943) und Symbolen (#860) zugleich; alle anderen Fassungen rufen diese.
    /// </summary>
    class function CheckText(const ARules: TArray<IRule>; const ASettings: TServerSettings;
      const ARelativePath, AText: string; const AOrigin: TCheckOrigin; out AScopes: TFindingScopes):
      TArray<TRuleFinding>; overload; static;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  Atlas.Common.Configuration.Exclusions,
  Atlas.Common.Documents.ConflictFiles,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Projects.Contract.Group,
  Atlas.Common.Projects.Paths,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Pascal.LanguageFeatures,
  Rules.Internals.Conflicts,
  Rules.Internals.Engine,
  Atlas.Common.Localization.Texts,
  Rules.Internals.Trees,
  Atlas.Common.Pascal.Preprocessor,
  Atlas.Common.Severity.Contract,
  Atlas.Common.Findings.Scopes;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TCheckerText = (SyntaxTitle, NewerFeatureTitle);

const
  cTexts: array[TCheckerText] of TAtlasText = (
    (De: 'Syntaxfehler des Parsers'; En: 'Syntax error of the parser'),
    (De: 'Sprachmerkmal einer neueren Delphi-Version'; En: 'Language feature of a newer Delphi version'));

{$SCOPEDENUMS OFF}

/// <summary>Formulardatei (.dfm, sonst .fmx) neben einer .pas-Datei, über AReadForm oder (nil) von der Platte; leer
/// ohne oder wenn nicht lesbar.</summary>
procedure LoadForm(var AContext: TRuleContext; const AFileName: string; const AReadForm: TProjectReadText);
var
  mExtension, mFormFile: string;
  mFileFormat: TFileFormat;
begin
  if not SameText(ExtractFileExt(AFileName), '.pas') then
  begin
    Exit;
  end;
  for mExtension in TArray<string>.Create('.dfm', '.fmx') do
  begin
    mFormFile := TRuleFolderFiles.OnDisk(ChangeFileExt(AFileName, mExtension));
    if TFile.Exists(mFormFile) then
    begin
      if Assigned(AReadForm) then
      begin
        if AReadForm(mFormFile, AContext.FormText) then
        begin
          AContext.FormFile := mFormFile;
        end;
        Exit;
      end;
      try
        AContext.FormText := TFileEncoding.LoadFromFile(mFormFile, mFileFormat);
        AContext.FormFile := mFormFile;
      except
        on EInOutError do
          AContext.FormText := '';
        on EStreamError do
          AContext.FormText := '';
      end;
      Exit;
    end;
  end;
end;

{ TRuleFolderFiles }

class function TRuleFolderFiles.OnDisk(const AFileName: string): string;
var
  mFolder, mName, mCandidate: string;
begin
  Result := AFileName;
  mFolder := ExtractFileDir(AFileName);
  if (PathDelim = '\') or TFile.Exists(AFileName) or (mFolder = '') or not TDirectory.Exists(mFolder) then
  begin
    Exit;
  end;
  mName := ExtractFileName(AFileName);
  try
    for mCandidate in TDirectory.GetFiles(mFolder) do
    begin
      if SameText(ExtractFileName(mCandidate), mName) then
      begin
        Exit(mCandidate);
      end;
    end;
  except
    on EInOutError do
      Result := AFileName;
  end;
end;

class function TRuleFolderFiles.Reader(const AFolder: string): TRuleFileReader;
begin
  Result :=
    function(const AName: string; out AData: TBytes): Boolean
    var
      mFileName: string;
    begin
      mFileName := TRuleFolderFiles.OnDisk(TProjectPaths.Combine(AFolder, AName));
      Result := TFile.Exists(mFileName);
      if Result then
      try
        AData := TFile.ReadAllBytes(mFileName);
      except
        on EInOutError do
          Result := False;
        on EStreamError do
          Result := False;
      end;
    end;
end;

class function TRuleFolderFiles.Exists(const AFolder: string): TRuleFileExists;
begin
  Result :=
    function(const AName: string): Boolean
    begin
      Result := TFile.Exists(TRuleFolderFiles.OnDisk(TProjectPaths.Combine(AFolder, AName)));
    end;
end;

/// <summary>.pas unter AFolder samt Unterordnern ohne "__history", "__recovery" und andere Ordner mit "__".</summary>
procedure AddUnits(const AFolder: string; var AFiles: TArray<string>);
var
  mFolder: string;
begin
  AFiles := AFiles + TDirectory.GetFiles(AFolder, '*.pas', TSearchOption.soTopDirectoryOnly);
  for mFolder in TDirectory.GetDirectories(AFolder) do
  begin
    if not ExtractFileName(mFolder).StartsWith('__') then
    begin
      AddUnits(mFolder, AFiles);
    end;
  end;
end;

class function TRuleFolderFiles.ListUnits(const AFolder: string): TRuleListUnits;
begin
  Result :=
    function(const AName: string): TArray<string>
    var
      mFolder: string;
    begin
      Result := nil;
      mFolder := TProjectPaths.Combine(AFolder, AName);
      if TDirectory.Exists(mFolder) then
      begin
        try
          AddUnits(mFolder, Result);
        except
          // Ein Ordner ohne Leserecht: die Liste ist unvollständig, also lieber keine.
          on EInOutError do
          begin
            Result := nil;
          end;
        end;
      end;
    end;
end;

class function TRuleFolderFiles.FolderExists(const AFolder: string): TRuleFileExists;
begin
  Result :=
    function(const AName: string): Boolean
    begin
      Result := TDirectory.Exists(TProjectPaths.Combine(AFolder, AName));
    end;
end;

/// <summary>Formulardatei neben AFileName, gelesen über AReadForm (nil = von der Platte), und Dateizugriff relativ zu
/// ihrem Ordner, wie im Server (#1054).</summary>
procedure SetFiles(var AContext: TRuleContext; const AFileName: string; const AReadForm: TProjectReadText);
begin
  AContext.FileName := AFileName;
  LoadForm(AContext, AFileName, AReadForm);
  AContext.ReadFile := TRuleFolderFiles.Reader(ExtractFilePath(AFileName));
  AContext.FileExists := TRuleFolderFiles.Exists(ExtractFilePath(AFileName));
  AContext.FolderExists := TRuleFolderFiles.FolderExists(ExtractFilePath(AFileName));
  AContext.ListUnits := TRuleFolderFiles.ListUnits(ExtractFilePath(AFileName));
end;

{ TCheckOrigin }

class function TCheckOrigin.Make(const AProject: TCheckProject; const ASource: TPascalSource): TCheckOrigin;
begin
  Result.Project := AProject;
  Result.Source := ASource;
end;

class function TCheckOrigin.ForFile(const AProject: TCheckProjectFunc; const ASource: TPascalSourceFunc;
  const AFileName: string): TCheckOrigin;
begin
  Result := Make(TFileChecker.ProjectOf(AProject, AFileName), TFileChecker.SourceOf(ASource, AFileName));
end;

{ TBoundRuleProvider }

constructor TBoundRuleProvider.Create(const ARules: TArray<IRule>; const AProject: TCheckProjectFunc;
  const ASource: TPascalSourceFunc);
begin
  inherited Create;
  FRules := ARules;
  FProject := AProject;
  FSource := ASource;
end;

{ TFileChecker }

class function TFileChecker.SyntaxDescriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cSyntaxRuleId, TRuleSeverity.Error, cTexts[TCheckerText.SyntaxTitle].Text);
end;

class function TFileChecker.SyntaxFindings(const ADiagnostics: TArray<TSyntaxDiagnostic>;
  const ASettings: TServerSettings): TArray<TRuleFinding>;
var
  mDiagnostic: TSyntaxDiagnostic;
  mFinding: TRuleFinding;
  mSeverity: TRuleSeverity;
begin
  Result := nil;
  mSeverity := ASettings.RuleSeverity(cSyntaxRuleId, TRuleSeverity.Error);
  // Auch Syntaxfehler gehören zu einer Gruppe (#909, seit #1022 „Compiler vorab“).
  if (mSeverity = TRuleSeverity.Off) or TRuleEngine.GroupOff(cSyntaxRuleId, ASettings) then
  begin
    Exit;
  end;
  for mDiagnostic in ADiagnostics do
  begin
    // Ungelöste Merge-Konflikte meldet merge-conflict-marker mit Korrekturen (#1892).
    if mDiagnostic.Conflict then
    begin
      Continue;
    end;
    mFinding := Default(TRuleFinding);
    mFinding.RuleId := cSyntaxRuleId;
    mFinding.Range := TTextRange.Create(mDiagnostic.StartPos, mDiagnostic.EndPos);
    mFinding.Message := mDiagnostic.Message;
    mFinding.Severity := mSeverity;
    mFinding.Confidence := TRuleConfidence.High;
    if mDiagnostic.FixTitle <> '' then
    begin
      mFinding.Fixes := [TRuleFix.Create(mDiagnostic.FixTitle, mDiagnostic.FixEdits, mDiagnostic.FixSafe)];
    end;
    Result := Result + [mFinding];
  end;
end;

class function TFileChecker.LanguageFeatureDescriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cLanguageFeatureRuleId, TRuleSeverity.Warning,
    cTexts[TCheckerText.NewerFeatureTitle].Text);
end;

class function TFileChecker.LanguageFeatureFindings(ATree: TSyntaxTree; const ASettings: TServerSettings;
  const ALanguageLevel: string; const AInactive: TArray<TTextRange>): TArray<TRuleFinding>;
var
  mFeature: TLanguageFeatureFinding;
  mFinding: TRuleFinding;
  mSeverity: TRuleSeverity;
begin
  Result := nil;
  mSeverity := ASettings.RuleSeverity(cLanguageFeatureRuleId, TRuleSeverity.Warning);
  if (mSeverity = TRuleSeverity.Off) or TRuleEngine.GroupOff(cLanguageFeatureRuleId, ASettings) then
  begin
    Exit;
  end;
  for mFeature in TLanguageFeatures.Check(ATree, ALanguageLevel, AInactive + ATree.ConflictRanges) do
  begin
    // Bedingungsausdrücke meldet die Regel conditional-expression-version (#684) als Fehler mit Korrektur.
    if mFeature.Feature = TLanguageFeature.IfExpression then
    begin
      Continue;
    end;
    mFinding := Default(TRuleFinding);
    mFinding.RuleId := cLanguageFeatureRuleId;
    mFinding.Range := TTextRange.Create(mFeature.StartPos, mFeature.EndPos);
    mFinding.Message := mFeature.Message;
    mFinding.Severity := mSeverity;
    mFinding.Confidence := TRuleConfidence.High;
    Result := Result + [mFinding];
  end;
end;

class function TFileChecker.LanguageLevelOf(const ASettings: TServerSettings): string;
begin
  Result := TLanguageFeatures.LanguageLevel(ASettings.DelphiVersion, ASettings.MinDelphiVersion);
end;

/// <summary>Befunde in AText eines Formulars, eines Includes oder einer Projektdatei: Dort läuft aus ARules nur
/// merge-conflict-marker, ohne Syntaxbaum (#1892).</summary>
function CompanionFindings(const ARules: TArray<IRule>; const ASettings: TServerSettings;
  const ARelativePath, AText: string): TArray<TRuleFinding>;
var
  mRule: IRule;
  mContext: TRuleContext;
begin
  Result := nil;
  mContext := Default(TRuleContext);
  mContext.RelativePath := ARelativePath;
  mContext.Text := AText;
  for mRule in ARules do
  begin
    if mRule.Descriptor.Id = cMergeConflictRuleId then
    begin
      Exit(TRuleEngine.Run([mRule], ASettings, mContext));
    end;
  end;
end;

class function TFileChecker.CheckText(const ARules: TArray<IRule>; const ASettings: TServerSettings;
  const ARelativePath, AText: string): TArray<TRuleFinding>;
var
  mScopes: TFindingScopes;
begin
  Result := CheckText(ARules, ASettings, ARelativePath, AText, TPascalSource.Default, mScopes);
end;

class function TFileChecker.CheckText(const ARules: TArray<IRule>; const ASettings: TServerSettings;
  const ARelativePath, AText: string; out AScopes: TFindingScopes): TArray<TRuleFinding>;
begin
  Result := CheckText(ARules, ASettings, ARelativePath, AText,
    TCheckOrigin.Make(Default(TCheckProject), TPascalSource.Default), AScopes);
end;

class function TFileChecker.CheckText(const ARules: TArray<IRule>; const ASettings: TServerSettings;
  const ARelativePath, AText: string; const AProject: TCheckProject): TArray<TRuleFinding>;
var
  mScopes: TFindingScopes;
begin
  Result := CheckText(ARules, ASettings, ARelativePath, AText,
    TCheckOrigin.Make(AProject, TPascalSource.Default), mScopes);
end;

class function TFileChecker.CheckText(const ARules: TArray<IRule>; const ASettings: TServerSettings;
  const ARelativePath, AText: string; const ASource: TPascalSource): TArray<TRuleFinding>;
var
  mScopes: TFindingScopes;
begin
  Result := CheckText(ARules, ASettings, ARelativePath, AText,
    TCheckOrigin.Make(Default(TCheckProject), ASource), mScopes);
end;

class function TFileChecker.CheckText(const ARules: TArray<IRule>; const ASettings: TServerSettings;
  const ARelativePath, AText: string; const ASource: TPascalSource;
  out AScopes: TFindingScopes): TArray<TRuleFinding>;
begin
  Result := CheckText(ARules, ASettings, ARelativePath, AText,
    TCheckOrigin.Make(Default(TCheckProject), ASource), AScopes);
end;

class function TFileChecker.SourceOf(const ASource: TPascalSourceFunc; const AFileName: string): TPascalSource;
begin
  Result := TPascalPreprocessor.SourceFor(ASource, AFileName);
end;

class function TFileChecker.ProjectOf(const AProject: TCheckProjectFunc; const AFileName: string): TCheckProject;
begin
  if Assigned(AProject) then
  begin
    Result := AProject(AFileName);
  end
  else
  begin
    Result := Default(TCheckProject);
    Result.FileName := AFileName;
  end;
end;

class function TFileChecker.CheckText(const ARules: TArray<IRule>; const ASettings: TServerSettings;
  const ARelativePath, AText: string; const AOrigin: TCheckOrigin; out AScopes: TFindingScopes):
  TArray<TRuleFinding>;
var
  mTree: TSyntaxTree;
  mProcessed: TPreprocessorResult;
  mContext: TRuleContext;
  mSyntax: TArray<TRuleFinding>;
  mFileName: string;
begin
  AScopes := TFindingScopeReader.FromTree(nil);
  if (ARelativePath <> '') and TExclusions.Contains(ASettings.Exclude, ARelativePath) then
  begin
    Exit(nil);
  end;
  if TConflictFiles.IsCompanion(ARelativePath) then
  begin
    Exit(CompanionFindings(ARules, ASettings, ARelativePath, AText));
  end;
  // Baum nur aus den aktiven Zweigen wie im Editor: Inaktive Zweige erzeugen keine Syntaxfehler und keine
  // Regeltreffer.
  mTree := TSyntaxTreeCache.ParseActive(AText, TPascalPreprocessor.SourceOptions(AOrigin.Source), nil, mProcessed);
  try
    AScopes := TFindingScopeReader.FromTree(mTree);
    // Der Baum enthält nur die aktiven Zweige: Inaktive erzeugen keine Syntaxfehler.
    mSyntax := SyntaxFindings(mTree.Diagnostics, ASettings) +
      LanguageFeatureFindings(mTree, ASettings, LanguageLevelOf(ASettings), nil);
    mContext := Default(TRuleContext);
    mContext.RelativePath := ARelativePath;
    mContext.UnitName := ChangeFileExt(ExtractFileName(StringReplace(ARelativePath, '/', '\', [rfReplaceAll])), '');
    mContext.Text := AText;
    mContext.Tree := mTree;
    // Inaktive Zweige für Regeln, die selbst über die Token gehen (unused-uses, #1352).
    mContext.InactiveRanges := mTree.InactiveRanges;
    mContext.Source := AOrigin.Source;
    mContext.Application := AOrigin.Project.Application;
    mContext.ProjectName := AOrigin.Project.Name;
    mContext.AutoCreateForms := AOrigin.Project.AutoCreateForms;
    mContext.ProjectMainSource := AOrigin.Project.ProjectMainSource;
    // Index und Projektdienste auf demselben Weg wie im Server (#1112).
    mContext.UseServices(AOrigin.Project.Services);
    // Pfad aus dem Projekt (#1054), sonst aus der Symbolquelle (#860): Formulardatei und Nachbardateien.
    mFileName := AOrigin.Project.FileName;
    if mFileName = '' then
    begin
      mFileName := AOrigin.Source.FileName;
    end;
    if mFileName <> '' then
    begin
      SetFiles(mContext, mFileName, AOrigin.Project.ReadForm);
    end;
    Result := mSyntax + TRuleEngine.Run(ARules, ASettings, mContext);
  finally
    mTree.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Checker', cTexts);

end.
