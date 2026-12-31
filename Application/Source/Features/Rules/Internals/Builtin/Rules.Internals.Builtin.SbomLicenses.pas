/// <summary>Regeln license-not-allowed und license-review: Bibliothek mit verbotener oder zu prüfender
/// Lizenz.</summary>
/// <remarks>
/// license-not-allowed und license-review (#3615): Eine Bibliothek, die das Programm einbindet, hat eine Lizenz, die
/// sbom.licenses.deny verbietet (Fehler) oder sbom.licenses.review zur Prüfung vorsieht (Hinweis). Gemeldet wird an der
/// ersten uses-Stelle jeder Datei des Projekts, die eine Unit der Bibliothek einbindet (bei mehreren Units die
/// früheste); in der .dpr an ihren eigenen Einträgen. Die Lizenzen und ihre Stufen rechnet der Host aus derselben
/// Stückliste wie --sbom (TRuleContext.Libraries); das Ergebnis je Projekt hebt der Uses-Graph auf, weil es Dateien
/// und Git kostet. Es schweigen: Testprojekte, Dateien der Bibliothek selbst, die Prüfung beim Tippen, eine Gruppe,
/// die noch indiziert wird, und Bibliotheken ohne Lizenz (die meldet sbom-component-incomplete). Keine Rechtsberatung.
/// </remarks>
unit Rules.Internals.Builtin.SbomLicenses;

interface

uses
  Atlas.Common.Checks.Contract,
  Atlas.Common.Licenses.Contract,
  Rules.Contract,
  Rules.Internals.Registry;

const
  cLicenseNotAllowedRuleId = 'license-not-allowed';
  cLicenseReviewRuleId = 'license-review';

type
  /// <summary>Gemeinsamer Ablauf beider Regeln; sie unterscheiden sich in Stufe, Schweregrad und Text.</summary>
  TLicenseRule = class(TInterfacedObject, IRule)
  protected
    /// <summary>Stufe der Lizenz, die diese Regel meldet.</summary>
    function Level: TLicenseLevel; virtual; abstract;
    /// <summary>Meldung für die Unit AUnit, die die Bibliothek ALibrary einbindet.</summary>
    function MessageOf(const AUnit: string; const ALibrary: TCheckLibrary): string; virtual; abstract;
  private
    /// <summary>Prüft das Programm oder Package aus AContext gegen die Bibliotheken ALibraries.</summary>
    procedure CheckProgram(const AContext: TRuleContext; const AReport: IRuleReport;
      const ALibraries: TArray<TCheckLibrary>);
    /// <summary>Prüft die uses der Unit aus AContext gegen die Bibliotheken ALibraries.</summary>
    procedure CheckUnit(const AContext: TRuleContext; const AReport: IRuleReport;
      const ALibraries: TArray<TCheckLibrary>);
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor; virtual; abstract;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

  TLicenseNotAllowedRule = class(TLicenseRule)
  protected
    function Level: TLicenseLevel; override;
    function MessageOf(const AUnit: string; const ALibrary: TCheckLibrary): string; override;
  public
    function Descriptor: TRuleDescriptor; override;
  end;

  TLicenseReviewRule = class(TLicenseRule)
  protected
    function Level: TLicenseLevel; override;
    function MessageOf(const AUnit: string; const ALibrary: TCheckLibrary): string; override;
  public
    function Descriptor: TRuleDescriptor; override;
  end;

/// <summary>Trägt die Regeln TLicenseNotAllowedRule und TLicenseReviewRule in ARegistry ein.</summary>
procedure RegisterSbomLicenseRules(ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  Atlas.Common.Severity.Contract,
  Atlas.Text.PathKeys,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Common.Projects.Contract.Group,
  Atlas.Common.Projects.PackageReader,
  Rules.Internals.Builtin.ProjectUnits,
  Rules.Internals.Trees;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TSbomLicensesText = (NotAllowedTitle, NotAllowed, ReviewTitle, Review);

const
  cTexts: array[TSbomLicensesText] of TAtlasText = (
    (De: 'Bibliothek mit einer Lizenz, die dieses Projekt nicht erlaubt (sbom.licenses.deny).';
     En: 'Library with a license that this project does not allow (sbom.licenses.deny).'),
    (De: 'Unit %s gehört zu "%s" (%s). %s ist in diesem Projekt nicht erlaubt (sbom.licenses.deny).';
     En: 'Unit %s belongs to "%s" (%s). %s is not allowed in this project (sbom.licenses.deny).'),
    (De: 'Bibliothek mit einer Lizenz, die vor dem Ausliefern zu prüfen ist (sbom.licenses.review).';
     En: 'Library with a license to check before shipping (sbom.licenses.review).'),
    (De: 'Unit %s gehört zu "%s" (%s) und wird fest ins Programm gelinkt. Lizenzbedingungen prüfen ' +
      '(sbom.licenses.review).';
     En: 'Unit %s belongs to "%s" (%s), which is linked statically. Check the license terms (sbom.licenses.review).'));

{$SCOPEDENUMS OFF}

const
  cDprExtension = '.dpr';
  cKeyPrefix = 'license-libraries|';

type
  /// <summary>Die Bibliotheken eines Projekts als Wert, den der Uses-Graph aufhebt.</summary>
  ILicenseLibraries = interface
    ['{A4D1C7E2-5B39-4E80-9F26-3D8B1A70C5E4}']
    function Items: TArray<TCheckLibrary>;
  end;

  TLicenseLibraries = class(TInterfacedObject, ILicenseLibraries)
  private
    FItems: TArray<TCheckLibrary>;
  public
    constructor Create(const AItems: TArray<TCheckLibrary>);
    function Items: TArray<TCheckLibrary>;
  end;

{ TLicenseLibraries }

constructor TLicenseLibraries.Create(const AItems: TArray<TCheckLibrary>);
begin
  inherited Create;
  FItems := AItems;
end;

function TLicenseLibraries.Items: TArray<TCheckLibrary>;
begin
  Result := FItems;
end;

/// <summary>Alle Bibliotheken des Projekts AProjectFile mit ihrer Lizenzstufe; je Stand des Uses-Graphen und der
/// Einstellungen nur einmal gerechnet.</summary>
function LibrariesOf(const AContext: TRuleContext; const AProjectFile: string): TArray<TCheckLibrary>;
var
  mLibraries: ICheckLibraries;
  mDerived: ILicenseLibraries;
begin
  Result := nil;
  mLibraries := AContext.Libraries;
  if Supports(AContext.ProjectFiles.UsesDerived(cKeyPrefix + AProjectFile + '|' + mLibraries.Fingerprint,
    function(const AEdges: TArray<TGroupUsesEdge>): IInterface
    begin
      Result := TLicenseLibraries.Create(mLibraries.Used(AProjectFile));
    end), ILicenseLibraries, mDerived) then
  begin
    Result := mDerived.Items;
  end;
end;

function Contains(const ALibraries: TArray<TCheckLibrary>; const AFolder: string): Boolean;
var
  mLibrary: TCheckLibrary;
begin
  Result := False;
  for mLibrary in ALibraries do
  begin
    Result := Result or TPathKeys.Same(mLibrary.Folder, AFolder);
  end;
end;

/// <summary>Die Bibliotheken der ausgelieferten Projekte (nicht der Tests), zu denen die Datei gehört, mit der Stufe
/// ALevel; ohne die Bibliothek, in der die Datei selbst liegt.</summary>
function LibrariesAt(const AContext: TRuleContext; ALevel: TLicenseLevel): TArray<TCheckLibrary>;
var
  mProject: TGroupProject;
  mLibrary: TCheckLibrary;
begin
  Result := nil;
  for mProject in AContext.ProjectFiles.ProjectsOf(AContext.FileName, False) do
  begin
    if mProject.IsTest then
    begin
      Continue;
    end;
    for mLibrary in LibrariesOf(AContext, mProject.FileName) do
    begin
      if (mLibrary.Verdict.Level = ALevel) and not Contains(Result, mLibrary.Folder) and
        not FileInFolder(AContext.FileName, mLibrary.Folder) then
      begin
        Result := Result + [mLibrary];
      end;
    end;
  end;
end;

/// <summary>Index der Bibliothek, zu der der uses-Eintrag AName führt (nach den Kanten AEdges); -1 ohne.</summary>
function LibraryOfEntry(const AName: string; const AEdges: TArray<TGroupUsesEdge>;
  const ALibraries: TArray<TCheckLibrary>): Integer;
var
  mEdge: TGroupUsesEdge;
  mIndex: Integer;
begin
  Result := -1;
  for mEdge in AEdges do
  begin
    if not (SameText(mEdge.TargetUnit, AName) or mEdge.TargetUnit.EndsWith('.' + AName, True)) then
    begin
      Continue;
    end;
    for mIndex := 0 to High(ALibraries) do
    begin
      if FileInFolder(mEdge.TargetFileName, ALibraries[mIndex].Folder) then
      begin
        Exit(mIndex);
      end;
    end;
  end;
end;

{ TLicenseRule }

procedure TLicenseRule.CheckProgram(const AContext: TRuleContext; const AReport: IRuleReport;
  const ALibraries: TArray<TCheckLibrary>);
var
  mSource: TPackageSource;
  mEntries: TArray<Integer>;
  mIndex: Integer;
begin
  if not EntriesUsing(AContext,
    function: TArray<string>
    var
      mLibrary: TCheckLibrary;
    begin
      Result := nil;
      for mLibrary in ALibraries do
      begin
        Result := Result + [mLibrary.Folder];
      end;
    end, mSource, mEntries) then
  begin
    Exit;
  end;
  for mIndex := 0 to High(ALibraries) do
  begin
    if mEntries[mIndex] >= 0 then
    begin
      AReport.Add(mSource.Uses_[mEntries[mIndex]].Range,
        MessageOf(mSource.Uses_[mEntries[mIndex]].Name, ALibraries[mIndex]));
    end;
  end;
end;

procedure TLicenseRule.CheckUnit(const AContext: TRuleContext; const AReport: IRuleReport;
  const ALibraries: TArray<TCheckLibrary>);
var
  mEdges: TArray<TGroupUsesEdge>;
  mReported: TArray<Boolean>;
  mReference: TUsesReference;
  mIndex: Integer;
begin
  if (AContext.Tree = nil) or not OutgoingUses(AContext, AContext.FileName, mEdges) then
  begin
    Exit;
  end;
  SetLength(mReported, Length(ALibraries));
  for mReference in TPascalUses.References(AContext.Tree.Tokens) do
  begin
    if mReference.List <> TUsesListKind.UsesList then
    begin
      Continue;
    end;
    mIndex := LibraryOfEntry(mReference.Name, mEdges, ALibraries);
    if (mIndex >= 0) and not mReported[mIndex] then
    begin
      mReported[mIndex] := True;
      AReport.Add(mReference.Range, MessageOf(mReference.Name, ALibraries[mIndex]));
    end;
  end;
end;

procedure TLicenseRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mLibraries: TArray<TCheckLibrary>;
begin
  if AContext.Live or (AContext.Libraries = nil) or (AContext.ProjectFiles = nil) then
  begin
    Exit;
  end;
  mLibraries := LibrariesAt(AContext, Level);
  if mLibraries = nil then
  begin
    Exit;
  end;
  if SameText(ExtractFileExt(AContext.FileName), cDprExtension) then
  begin
    CheckProgram(AContext, AReport, mLibraries);
  end
  else
  begin
    CheckUnit(AContext, AReport, mLibraries);
  end;
end;

{ TLicenseNotAllowedRule }

function TLicenseNotAllowedRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cLicenseNotAllowedRuleId, TRuleSeverity.Error,
    cTexts[TSbomLicensesText.NotAllowedTitle].Text);
end;

function TLicenseNotAllowedRule.Level: TLicenseLevel;
begin
  Result := TLicenseLevel.Denied;
end;

function TLicenseNotAllowedRule.MessageOf(const AUnit: string; const ALibrary: TCheckLibrary): string;
begin
  Result := cTexts[TSbomLicensesText.NotAllowed].Fmt([AUnit, ALibrary.Name, ALibrary.License,
    ALibrary.Verdict.Pattern]);
end;

{ TLicenseReviewRule }

function TLicenseReviewRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cLicenseReviewRuleId, TRuleSeverity.Hint, cTexts[TSbomLicensesText.ReviewTitle].Text);
end;

function TLicenseReviewRule.Level: TLicenseLevel;
begin
  Result := TLicenseLevel.Review;
end;

function TLicenseReviewRule.MessageOf(const AUnit: string; const ALibrary: TCheckLibrary): string;
begin
  Result := cTexts[TSbomLicensesText.Review].Fmt([AUnit, ALibrary.Name, ALibrary.License]);
end;

procedure RegisterSbomLicenseRules(ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TLicenseNotAllowedRule.Create);
  ARegistry.Register(TLicenseReviewRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.SbomLicenses', cTexts);

end.
