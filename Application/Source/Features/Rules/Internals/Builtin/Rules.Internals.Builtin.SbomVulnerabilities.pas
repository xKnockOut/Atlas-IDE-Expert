/// <summary>Regel component-known-vulnerability: Komponente mit bekannten Schwachstellen oder ohne Updates.</summary>
/// <remarks>
/// component-known-vulnerability (#3616): Zu einer Bibliothek oder Laufzeitdatei des Programms (libeay32.dll,
/// sqlite3.dll, eine Bibliothek mit Package-URL) kennt OSV.dev Schwachstellen, oder ihre Fassung bekommt keine
/// öffentlichen Updates mehr. Der Befund steht am Eintrag der .dpr, über den das Programm die Bibliothek bzw. die
/// ladende Unit zuerst erreicht, und nennt Version, Kennungen und Schweregrad (TSbomVulnerabilities.FindingText). Ab
/// Schweregrad hoch ist er ein Fehler, sonst eine Warnung; eine Warnung auch, wenn OSV.dev die Fassungen des Produkts
/// ungenau zuordnet (OpenSSL) oder die Treffer für ein ganzes Produkt samt Server gelten (PostgreSQL, MySQL). Den
/// Abgleich rechnet der Host (TRuleContext.Libraries); ohne sbom.vulnerabilities osv, live oder ohne Programm schweigt
/// die Regel. Kein Befund heißt nicht, dass eine Komponente sicher ist, nur dass OSV.dev nichts kennt.</remarks>
unit Rules.Internals.Builtin.SbomVulnerabilities;

interface

uses
  Rules.Contract,
  Rules.Internals.Registry;

const
  cComponentKnownVulnerabilityRuleId = 'component-known-vulnerability';

type
  /// <summary>Regel component-known-vulnerability.</summary>
  TComponentKnownVulnerabilityRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

/// <summary>Trägt die Regel TComponentKnownVulnerabilityRule in ARegistry ein.</summary>
procedure RegisterSbomVulnerabilityRules(ARegistry: TRuleRegistry);

implementation

uses
  Atlas.Common.Severity.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Projects.PackageReader,
  Atlas.Common.Sbom.Contract,
  Atlas.Common.Sbom.Vulnerabilities,
  Rules.Internals.Builtin.ProjectUnits;

type
  /// <summary>Texte der Regel in beiden Sprachen.</summary>
  TSbomVulnerabilitiesText = (Title);

const
  cTexts: array[TSbomVulnerabilitiesText] of TAtlasText = (
    (De: 'Komponente mit bekannten Schwachstellen oder ohne Updates.';
     En: 'Component with known vulnerabilities or without updates.'));

/// <summary>Fehler ab Schweregrad hoch, außer bei ungenauer Zuordnung und bei Treffern für ein ganzes Produkt samt
/// Server; sonst der Schweregrad der Regel.</summary>
function SeverityOf(const ACheck: TSbomComponentCheck): TRuleSeverity;
begin
  Result := TRuleSeverity.Default;
  if (ACheck.Vulnerabilities <> nil) and not ACheck.Package.Imprecise and
    not ACheck.Package.WholeProduct and (ACheck.Vulnerabilities[0].Severity >= TSbomSeverity.High) then
  begin
    Result := TRuleSeverity.Error;
  end;
end;

{ TComponentKnownVulnerabilityRule }

function TComponentKnownVulnerabilityRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cComponentKnownVulnerabilityRuleId, TRuleSeverity.Warning,
    cTexts[TSbomVulnerabilitiesText.Title].Text);
end;

procedure TComponentKnownVulnerabilityRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mChecks: TArray<TSbomComponentCheck>;
  mEntries: TArray<Integer>;
  mSource: TPackageSource;
  mRange: TTextRange;
  mIndex: Integer;
begin
  if AContext.Libraries = nil then
  begin
    Exit;
  end;
  if not EntriesReaching(AContext,
    function: TArray<string>
    var
      mCheck: TSbomComponentCheck;
    begin
      Result := nil;
      mChecks := AContext.Libraries.Vulnerable(AContext.FileName);
      for mCheck in mChecks do
      begin
        Result := Result + [mCheck.Place];
      end;
    end, mSource, mEntries) then
  begin
    Exit;
  end;
  for mIndex := 0 to High(mChecks) do
  begin
    mRange := mSource.NameRange;
    if mEntries[mIndex] >= 0 then
    begin
      mRange := mSource.Uses_[mEntries[mIndex]].Range;
    end;
    AReport.AddWithSeverity(mRange, TSbomVulnerabilities.FindingText(mChecks[mIndex]), SeverityOf(mChecks[mIndex]), nil);
  end;
end;

procedure RegisterSbomVulnerabilityRules(ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TComponentKnownVulnerabilityRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.SbomVulnerabilities', cTexts);

end.
