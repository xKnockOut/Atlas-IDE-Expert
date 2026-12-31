/// <summary>Rollenmatrix: Unit-Namen in Feature und Rolle zerlegen und erlaubte Importe bestimmen.</summary>
/// <remarks>
/// Rollenmatrix der Architekturregeln (Rules.Internals.Builtin.Architecture): Zerlegt einen Unit-Namen nach dem Schema
/// Ausgabeartefakt.Feature.Rolle.Sache und sagt, ob eine Unit eine andere importieren darf (docs/Architektur.md,
/// „Importregeln“). Kennt weder Befunde noch Quelltext. Muss den Tabellen in Tools/Check-PackageDependencies.ps1
/// entsprechen; beide prüfen Tests/Data/Architecture/role-imports.json.
/// </remarks>
unit Rules.Internals.Builtin.Architecture.Matrix;

interface

type
  {$SCOPEDENUMS ON}
  /// <summary>Rolle einer Unit nach Ausgabeartefakt.Feature.Rolle.Sache; Host = Unit der Anwendung ohne Präfix, None =
  /// extern.</summary>
  TArchitectureRole = (None, Contract, Internals, Providers, Adapters, Root, Composition, Hosting, Host);
  {$SCOPEDENUMS OFF}
  TArchitectureRoles = set of TArchitectureRole;

  /// <summary>Einordnung eines Unit-Namens.</summary>
  TArchitectureUnit = record
    /// <summary>Präfix des Ausgabeartefakts, z. B. "Atlas.Common"; '' beim Host.</summary>
    Artefact: string;
    /// <summary>Feature, z. B. "Logging"; beim Host die Host-Rolle, z. B. "Shell".</summary>
    Feature: string;
    /// <summary>Erster Rollenbezeichner nach dem Feature, Root ohne einen; Host bzw. None siehe
    /// TArchitectureRole.</summary>
    Role: TArchitectureRole;
    /// <summary>Segmente nach dem Präfix; Segments[0] ist das Feature.</summary>
    Segments: TArray<string>;
    /// <summary>Stellen der Rollenbezeichner in Segments. Ab der zweiten eröffnet jede eine Verschachtelung;
    /// ein Bezeichner gleich dem vorigen zählt als Sache.</summary>
    Positions: TArray<Integer>;
    /// <summary>Rollen an den Stellen aus Positions.</summary>
    Roles: TArray<TArchitectureRole>;
    /// <summary>Hosted-Feature der Anwendung (Name ohne Präfix, erstes Segment aus "hostedFeatures") oder eines
    /// Fachcode-Packages.</summary>
    Hosted: Boolean;
    /// <summary>Fachcode-Package aus "domainPackages", zu dem die Unit gehört; '' sonst.</summary>
    Package: string;
    /// <summary>Bei Package &lt;&gt; '': "basePackage", das für Package zum Host gehört.</summary>
    BasePackage: string;
    /// <summary>Framework-Feature im Sammelordner "Framework" einer Anwendung oder eines Fachcode-Packages.</summary>
    InHost: Boolean;
    /// <summary>Unit eines host-spezifischen Frameworks aus "frameworks"; Role = None.</summary>
    Framework: Boolean;
    /// <summary>Role &lt;&gt; None.</summary>
    function Known: Boolean;
    /// <summary>Gleiches Ausgabeartefakt und gleiches Feature (ohne Groß-/Kleinschreibung).</summary>
    function SameFeature(const AOther: TArchitectureUnit): Boolean;
    /// <summary>True für einen Contract oder Sub-Contract: der letzte Rollenbezeichner ist Contract.</summary>
    function IsContract: Boolean;
    /// <summary>True für die Host-Rolle Foundation der Anwendung oder eines Fachcode-Packages (docs/Architektur.md,
    /// „Importregeln“).
    /// </summary>
    function IsFoundation: Boolean;
    /// <summary>True für jeden Teil einer Anwendung oder eines Fachcode-Packages (Host-Rolle, Hosted-Feature,
    /// Framework-Feature im Sammelordner), False für ein Feature eines Framework-Packages.</summary>
    function InsideHost: Boolean;
  end;

  {$SCOPEDENUMS ON}
  /// <summary>Wie ein Ziel von außerhalb einer Struktur aussieht: Plain = Rolle ohne Verschachtelung,
  /// SubContract = Contract eines Trägers, Nested = andere Teile einer Struktur (nur Composition und Shell),
  /// NestedInternals = Internals einer Struktur (nie von außen).</summary>
  TArchitectureViewKind = (Plain, SubContract, Nested, NestedInternals);
  /// <summary>Host-Rollen nach docs/Architektur.md, „Importregeln“; unbekannte Namen aus "hostRoles" gelten als
  /// Shell.</summary>
  TArchitectureHostRole = (Foundation, Core, Shell, Adapters);
  {$SCOPEDENUMS OFF}
  TArchitectureHostRoles = set of TArchitectureHostRole;

  /// <summary>Sicht auf ein Ziel relativ zu einem Träger.</summary>
  TArchitectureView = record
    Kind: TArchitectureViewKind;
    /// <summary>Rolle direkt hinter dem Träger (Root ohne eine).</summary>
    Role: TArchitectureRole;
  end;

  /// <summary>Optionen von architecture-role-import und architecture-contract-content.</summary>
  TRoleImportOptions = record
    Prefixes: TArray<string>;
    HostRoles: TArray<string>;
    /// <summary>Hosted-Features der Anwendung (erstes Segment ohne Präfix).</summary>
    HostedFeatures: TArray<string>;
    /// <summary>Genehmigte Ausnahmen; Form je Regel siehe Kopfkommentar.</summary>
    Allow: TArray<string>;
    /// <summary>Präfixe der Fachcode-Packages (docs/Architektur.md, „Fachcode-Packages des Plugins“).</summary>
    DomainPackages: TArray<string>;
    /// <summary>Fachcode-Package, das die anderen aufnimmt; gilt beim Import aus ihnen als Teil des Hosts.</summary>
    BasePackage: string;
    /// <summary>Host-spezifische Frameworks: Name oder Namensanfang vor einem Punkt.</summary>
    Frameworks: TArray<string>;
  end;

  /// <summary>Importmatrix des Rollenkonzepts (docs/Architektur.md "Importregeln").</summary>
  TArchitectureMatrix = class
  private
    /// <summary>Längstes Präfix aus APrefixes, mit dem AUnitName beginnt (gefolgt von einem Punkt); '' ohne
    /// Treffer.</summary>
    class function LongestPrefix(const AUnitName: string; const APrefixes: TArray<string>): string; static;
    /// <summary>Rolle eines Features zum Namen ARoleName; Root, wenn keine Feature-Rolle so heißt.</summary>
    class function FeatureRole(const ARoleName: string): TArchitectureRole; static;
    /// <summary>Zerlegt AUnitName hinter dem Präfix APrefix in Feature, Rollen und Segmente.</summary>
    class function ClassifyFeature(const AUnitName, APrefix: string): TArchitectureUnit; static;
    /// <summary>Zerlegt den Namen einer Unit des Hosts in Host-Rolle und aufgenommenes Feature.</summary>
    class function ClassifyHost(const AUnitName: string; const AHostRoles, AHostedFeatures: TArray<string>):
      TArchitectureUnit; static;
    /// <summary>Stimmen AUnit und ACarrier in den ersten ALength Segmenten überein?</summary>
    class function Within(const AUnit: TArchitectureUnit; ALength: Integer;
      const ACarrier: TArchitectureUnit): Boolean; static;
    /// <summary>Rollen von AUnit ab der Ebene ALength.</summary>
    class function LevelRoles(const AUnit: TArchitectureUnit; ALength: Integer): TArray<TArchitectureRole>; static;
    /// <summary>Host-Rolle der Unit AUnit; Shell, wenn ihr Feature keine Host-Rolle nennt.</summary>
    class function HostRole(const AUnit: TArchitectureUnit): TArchitectureHostRole; static;
    /// <summary>Zerlegt ein Framework-Feature im Sammelordner des Hosts APackage ('' = Anwendung); Role = None, wenn
    /// AUnitName keines ist.</summary>
    class function ClassifyInHost(const AUnitName, APackage: string): TArchitectureUnit; static;
    /// <summary>Darf eine Unit der Host-Rolle von ASource die Sicht AView eines Framework-Features
    /// importieren?</summary>
    class function HostAllows(const ASource: TArchitectureUnit; const AView: TArchitectureView): Boolean; static;
    /// <summary>Darf eine Unit des Hosts ASource die Sicht AView eines aufgenommenen Features importieren?</summary>
    class function HostToHostedAllows(const ASource: TArchitectureUnit; const AView: TArchitectureView): Boolean;
      static;
    /// <summary>Darf eine Unit mit den Rechten ARights die Sicht AView eines fremden Features importieren?</summary>
    class function ForeignAllows(ARights: TArchitectureRole; const AView: TArchitectureView): Boolean; static;
    /// <summary>Darf ASource die Unit ATarget innerhalb desselben Features importieren?</summary>
    class function OwnAllows(const ASource, ATarget: TArchitectureUnit): Boolean; static;
    /// <summary>Name der Sicht AView für die Meldung.</summary>
    class function ViewName(const AView: TArchitectureView): string; static;
    /// <summary>Zerlegt AUnitName im Fachcode-Package APackage in Rollen nach den Optionen AOptions.</summary>
    class function ClassifyDomain(const AUnitName, APackage: string;
      const AOptions: TRoleImportOptions): TArchitectureUnit; static;
    /// <summary>Ist AUnitName eine der Units aus AFrameworks oder liegt darunter?</summary>
    class function IsFramework(const AUnitName: string; const AFrameworks: TArray<string>): Boolean; static;
    /// <summary>Darf ASource ein Framework des Hosts einbinden? Nur Host-Rollen, Hosting und
    /// Framework-Packages.</summary>
    class function FrameworkAllowed(const ASource: TArchitectureUnit): Boolean; static;
    /// <summary>Gehört ATarget zum Host von ASource, also zur selben Anwendung, zu seinem Package oder dessen
    /// Basis?</summary>
    class function SameHost(const ASource, ATarget: TArchitectureUnit): Boolean; static;
    /// <summary>Darf ASource die Host-Unit ATarget desselben Hosts importieren?</summary>
    class function HostUnitAllows(const ASource, ATarget: TArchitectureUnit): Boolean; static;
    /// <summary>Name der Rolle von AUnit für die Meldung, bei Host-Units mit Host-Rolle.</summary>
    class function RoleName(const AUnit: TArchitectureUnit): string; static;
  public
    /// <summary>Ordnet AUnitName ein; Role = None für externe Units.</summary>
    class function Classify(const AUnitName: string; const APrefixes, AHostRoles,
      AHostedFeatures: TArray<string>): TArchitectureUnit; overload; static;
    /// <summary>Ordnet AUnitName mit allen Optionen ein: Fachcode-Packages nach ihrem Präfix.</summary>
    class function Classify(const AUnitName: string; const AOptions: TRoleImportOptions): TArchitectureUnit;
      overload; static;
    /// <summary>Länge des tiefsten gemeinsamen Trägers in Segmenten; 1 = nur das Feature. Kandidaten sind die
    /// Stellen verschachtelter Rollenbezeichner und der ganze Name einer Unit mit Rolle und Sache (Cache ist
    /// Träger von Cache.Store).</summary>
    class function CarrierLength(const ASource, ATarget: TArchitectureUnit): Integer; static;
    /// <summary>Importrechte von AUnit relativ zum Träger der Länge ALength: Die Struktur erbt die Rechte des
    /// Trägers, ein Sub-Contract nur die Contract-Rechte.</summary>
    class function SourceRights(const AUnit: TArchitectureUnit; ALength: Integer): TArchitectureRole; static;
    /// <summary>Sicht auf AUnit von außerhalb ihrer Struktur relativ zum Träger der Länge ALength.</summary>
    class function TargetView(const AUnit: TArchitectureUnit; ALength: Integer): TArchitectureView; static;
    /// <summary>True, wenn ASource ATarget importieren darf; unbekannte Units sind immer erlaubt.</summary>
    class function Allowed(const ASource, ATarget: TArchitectureUnit): Boolean; static;
    /// <summary>True für Internals, auch die einer Struktur: Keine genehmigte Ausnahme gibt sie frei.</summary>
    class function IsInternals(const AUnit: TArchitectureUnit): Boolean; static;
    /// <summary>Kurztext für die Meldung, z. B. "fremde Adapters aus Root".</summary>
    class function Describe(const ASource, ATarget: TArchitectureUnit): string; static;
    /// <summary>Vorgabe für "hostRoles": Foundation, Core, Shell, Adapters.</summary>
    class function DefaultHostRoles: TArray<string>; static;
  end;

implementation

uses
  System.Math,
  System.StrUtils,
  System.SysUtils,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Kurzbeschreibung in beiden Sprachen (#1458).</summary>
  TArchitectureMatrixText = (Describe, Foreign, Own, SubContract, Nested, NestedInternals, ForeignPackage,
    ForeignHosted, FrameworkUse);

const
  cTexts: array[TArchitectureMatrixText] of TAtlasText = (
    (De: '%s %s aus %s'; En: '%s %s from %s'),
    (De: 'fremde'; En: 'foreign'),
    (De: 'eigene'; En: 'own'),
    (De: 'Sub-Contract'; En: 'sub-contract'),
    (De: 'verschachtelte %s'; En: 'nested %s'),
    (De: 'Internals einer Struktur'; En: 'internals of a nested structure'),
    (De: 'Fachcode-Package %s aus %s'; En: 'domain package %s from %s'),
    (De: 'fremdes Hosted-Feature %s aus %s'; En: 'foreign hosted feature %s from %s'),
    (De: 'Framework aus %s; nur Hosting, Host-Rollen und Framework-Packages binden es ein';
     En: 'framework from %s; only hosting, host roles and framework packages use it'));

{$SCOPEDENUMS OFF}

const
  cRoleNames: array[TArchitectureRole] of string =
    ('', 'Contract', 'Internals', 'Providers', 'Adapters', 'Root', 'Composition', 'Hosting', 'Host');
  cFeatureRoles = [TArchitectureRole.Contract, TArchitectureRole.Internals, TArchitectureRole.Providers,
    TArchitectureRole.Adapters, TArchitectureRole.Composition, TArchitectureRole.Hosting];
  // Eigenes Feature (in einer Struktur relativ zum Träger), Rolle der Quelle -> erlaubte Rollen des Ziels.
  // Hosting nach docs/Architektur.md, „Importregeln“: nur eigener Contract und eigenes Hosting; Composition auch
  // eigenes Hosting. Muss $OwnAllowed in Tools/Check-PackageDependencies.ps1 entsprechen.
  cOwnAllowed: array[TArchitectureRole] of TArchitectureRoles = (
    [],
    [TArchitectureRole.Contract],
    [TArchitectureRole.Contract, TArchitectureRole.Internals],
    [TArchitectureRole.Contract, TArchitectureRole.Internals, TArchitectureRole.Root],
    [TArchitectureRole.Contract, TArchitectureRole.Internals, TArchitectureRole.Root],
    [TArchitectureRole.Contract, TArchitectureRole.Internals, TArchitectureRole.Root],
    [TArchitectureRole.Contract, TArchitectureRole.Providers, TArchitectureRole.Adapters,
     TArchitectureRole.Root, TArchitectureRole.Composition, TArchitectureRole.Hosting],
    [TArchitectureRole.Contract, TArchitectureRole.Hosting],
    []);
  // Host-Rollen nach docs/Architektur.md, „Importregeln“: erlaubte Rollen der Framework-Features und der
  // Hosted-Features (ohne Verschachtelung) und erlaubte Host-Rollen. Den Root eines Hosted-Features sehen nur die
  // Host-Adapters. Muss $HostAllowed, $HostedAllowed und $HostHostAllowed in Tools/Check-PackageDependencies.ps1
  // entsprechen.
  cHostAllowed: array[TArchitectureHostRole] of TArchitectureRoles = (
    [TArchitectureRole.Contract],
    [TArchitectureRole.Contract, TArchitectureRole.Root],
    [TArchitectureRole.Contract, TArchitectureRole.Root, TArchitectureRole.Providers, TArchitectureRole.Adapters,
     TArchitectureRole.Composition],
    [TArchitectureRole.Contract, TArchitectureRole.Root]);
  cHostedAllowed: array[TArchitectureHostRole] of TArchitectureRoles = (
    [],
    [],
    [TArchitectureRole.Contract, TArchitectureRole.Providers, TArchitectureRole.Adapters,
     TArchitectureRole.Composition, TArchitectureRole.Hosting],
    [TArchitectureRole.Contract, TArchitectureRole.Root]);
  cHostHostAllowed: array[TArchitectureHostRole] of TArchitectureHostRoles = (
    [TArchitectureHostRole.Foundation],
    [TArchitectureHostRole.Foundation, TArchitectureHostRole.Core],
    [TArchitectureHostRole.Foundation, TArchitectureHostRole.Core, TArchitectureHostRole.Shell,
     TArchitectureHostRole.Adapters],
    [TArchitectureHostRole.Foundation, TArchitectureHostRole.Core, TArchitectureHostRole.Adapters]);
  cHostRoleNames: array[TArchitectureHostRole] of string = ('Foundation', 'Core', 'Shell', 'Adapters');
  // Sammelordner der Framework-Features eines Hosts; Platform ist der frühere Name.
  cFrameworkFolders: array[0..1] of string = ('Framework', 'Platform');

{ TArchitectureUnit }

function TArchitectureUnit.Known: Boolean;
begin
  Result := Role <> TArchitectureRole.None;
end;

function TArchitectureUnit.SameFeature(const AOther: TArchitectureUnit): Boolean;
begin
  Result := SameText(Artefact, AOther.Artefact) and SameText(Feature, AOther.Feature);
end;

function TArchitectureUnit.IsContract: Boolean;
begin
  Result := (Roles <> nil) and (Roles[High(Roles)] = TArchitectureRole.Contract);
end;

function TArchitectureUnit.IsFoundation: Boolean;
begin
  Result := (Role = TArchitectureRole.Host) and SameText(Feature, 'Foundation');
end;

function TArchitectureUnit.InsideHost: Boolean;
begin
  Result := Hosted or InHost or (Role = TArchitectureRole.Host);
end;

{ TArchitectureMatrix }

class function TArchitectureMatrix.LongestPrefix(const AUnitName: string;
  const APrefixes: TArray<string>): string;
var
  mPrefix: string;
begin
  Result := '';
  for mPrefix in APrefixes do
  begin
    if (mPrefix <> '') and (Length(mPrefix) > Length(Result)) and StartsText(mPrefix + '.', AUnitName) then
    begin
      Result := mPrefix;
    end;
  end;
end;

class function TArchitectureMatrix.FeatureRole(const ARoleName: string): TArchitectureRole;
var
  mRole: TArchitectureRole;
begin
  Result := TArchitectureRole.Root;
  for mRole := Low(TArchitectureRole) to High(TArchitectureRole) do
  begin
    if (mRole in cFeatureRoles) and SameText(cRoleNames[mRole], ARoleName) then
    begin
      Result := mRole;
    end;
  end;
end;

class function TArchitectureMatrix.ClassifyFeature(const AUnitName, APrefix: string): TArchitectureUnit;
var
  mParts: TArray<string>;
  mIndex, mCount: Integer;
  mRole: TArchitectureRole;
begin
  Result := Default(TArchitectureUnit);
  if APrefix = '' then
  begin
    mParts := AUnitName.Split(['.']);
  end
  else
  begin
    mParts := Copy(AUnitName, Length(APrefix) + 2, MaxInt).Split(['.']);
  end;
  if (Length(mParts) = 0) or (mParts[0] = '') then
  begin
    Exit;
  end;
  Result.Artefact := APrefix;
  Result.Feature := mParts[0];
  Result.Segments := mParts;
  Result.Role := TArchitectureRole.Root;
  for mIndex := 1 to High(mParts) do
  begin
    mRole := FeatureRole(mParts[mIndex]);
    // Keine Wiederholung: Providers.P.Providers.X ist Providers.P.X.
    if (mRole <> TArchitectureRole.Root) and ((Result.Roles = nil) or (Result.Roles[High(Result.Roles)] <> mRole)) then
    begin
      mCount := Length(Result.Roles);
      SetLength(Result.Roles, mCount + 1);
      SetLength(Result.Positions, mCount + 1);
      Result.Roles[mCount] := mRole;
      Result.Positions[mCount] := mIndex;
    end;
  end;
  if Result.Roles <> nil then
  begin
    Result.Role := Result.Roles[0];
  end;
end;

class function TArchitectureMatrix.ClassifyInHost(const AUnitName, APackage: string): TArchitectureUnit;
var
  mFolder, mPrefix: string;
begin
  Result := Default(TArchitectureUnit);
  for mFolder in cFrameworkFolders do
  begin
    mPrefix := mFolder;
    if APackage <> '' then
    begin
      mPrefix := APackage + '.' + mFolder;
    end;
    if StartsText(mPrefix + '.', AUnitName) then
    begin
      Result := ClassifyFeature(AUnitName, mPrefix);
      Result.InHost := True;
    end;
  end;
end;

class function TArchitectureMatrix.ClassifyHost(const AUnitName: string;
  const AHostRoles, AHostedFeatures: TArray<string>): TArchitectureUnit;
var
  mPrefix: string;
  mParts: TArray<string>;
begin
  Result := Default(TArchitectureUnit);
  mParts := AUnitName.Split(['.']);
  if Length(mParts) < 2 then
  begin
    Exit;
  end;
  for mPrefix in AHostedFeatures do
  begin
    if SameText(mPrefix, mParts[0]) then
    begin
      Result := ClassifyFeature(AUnitName, '');
      Result.Hosted := True;
      Exit;
    end;
  end;
  Result := ClassifyInHost(AUnitName, '');
  if Result.Known then
  begin
    Exit;
  end;
  for mPrefix in AHostRoles do
  begin
    if SameText(mPrefix, mParts[0]) then
    begin
      Result.Feature := mPrefix;
      Result.Role := TArchitectureRole.Host;
      Exit;
    end;
  end;
end;

class function TArchitectureMatrix.Classify(const AUnitName: string; const APrefixes, AHostRoles,
  AHostedFeatures: TArray<string>): TArchitectureUnit;
var
  mOptions: TRoleImportOptions;
begin
  mOptions := Default(TRoleImportOptions);
  mOptions.Prefixes := APrefixes;
  mOptions.HostRoles := AHostRoles;
  mOptions.HostedFeatures := AHostedFeatures;
  Result := Classify(AUnitName, mOptions);
end;

class function TArchitectureMatrix.ClassifyDomain(const AUnitName, APackage: string;
  const AOptions: TRoleImportOptions): TArchitectureUnit;
var
  mRest: TArray<string>;
  mRole: string;
begin
  Result := Default(TArchitectureUnit);
  mRest := Copy(AUnitName, Length(APackage) + 2, MaxInt).Split(['.']);
  if (Length(mRest) = 0) or (mRest[0] = '') then
  begin
    Exit;
  end;
  // Framework-Feature im Sammelordner, Host-Rolle im Package (docs/Architektur.md, „Importregeln“), sonst ein
  // Hosted-Feature des Packages.
  Result := ClassifyInHost(AUnitName, APackage);
  if Result.Known then
  begin
    Result.Package := APackage;
    Result.BasePackage := AOptions.BasePackage;
    Exit;
  end;
  for mRole in AOptions.HostRoles do
  begin
    if SameText(mRole, mRest[0]) then
    begin
      Result.Feature := mRole;
      Result.Role := TArchitectureRole.Host;
    end;
  end;
  if Result.Role <> TArchitectureRole.Host then
  begin
    Result := ClassifyFeature(AUnitName, APackage);
    Result.Hosted := True;
  end;
  Result.Artefact := APackage;
  Result.Package := APackage;
  Result.BasePackage := AOptions.BasePackage;
end;

class function TArchitectureMatrix.IsFramework(const AUnitName: string; const AFrameworks: TArray<string>): Boolean;
var
  mName: string;
begin
  for mName in AFrameworks do
  begin
    if (mName <> '') and (SameText(mName, AUnitName) or StartsText(mName + '.', AUnitName)) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

class function TArchitectureMatrix.Classify(const AUnitName: string;
  const AOptions: TRoleImportOptions): TArchitectureUnit;
var
  mBest: string;
begin
  Result := Default(TArchitectureUnit);
  if IsFramework(AUnitName, AOptions.Frameworks) then
  begin
    Result.Framework := True;
    Exit;
  end;
  mBest := LongestPrefix(AUnitName, AOptions.Prefixes + AOptions.DomainPackages);
  if mBest = '' then
  begin
    Result := ClassifyHost(AUnitName, AOptions.HostRoles, AOptions.HostedFeatures);
  end
  else if MatchText(mBest, AOptions.DomainPackages) then
  begin
    Result := ClassifyDomain(AUnitName, mBest, AOptions);
  end
  else
  begin
    Result := ClassifyFeature(AUnitName, mBest);
  end;
end;

class function TArchitectureMatrix.Within(const AUnit: TArchitectureUnit; ALength: Integer;
  const ACarrier: TArchitectureUnit): Boolean;
var
  mIndex: Integer;
begin
  Result := (Length(AUnit.Segments) >= ALength) and (Length(ACarrier.Segments) >= ALength);
  mIndex := 0;
  while Result and (mIndex < ALength) do
  begin
    Result := SameText(AUnit.Segments[mIndex], ACarrier.Segments[mIndex]);
    Inc(mIndex);
  end;
end;

/// <summary>Trägerlängen, die AUnit vorgibt: Stellen verschachtelter Rollenbezeichner und, mit Rolle und Sache,
/// die Länge des ganzen Namens.</summary>
function CarrierCandidates(const AUnit: TArchitectureUnit): TArray<Integer>;
var
  mIndex: Integer;
begin
  Result := nil;
  if AUnit.Positions = nil then
  begin
    Exit;
  end;
  SetLength(Result, Length(AUnit.Positions));
  for mIndex := 1 to High(AUnit.Positions) do
  begin
    Result[mIndex - 1] := AUnit.Positions[mIndex];
  end;
  Result[High(Result)] := 0;
  if Length(AUnit.Segments) > AUnit.Positions[High(AUnit.Positions)] + 1 then
  begin
    Result[High(Result)] := Length(AUnit.Segments);
  end;
end;

class function TArchitectureMatrix.CarrierLength(const ASource, ATarget: TArchitectureUnit): Integer;
var
  mCarrier: TArchitectureUnit;
  mLength, mLongest: Integer;
begin
  Result := 1;
  mLongest := Max(Length(ASource.Segments), Length(ATarget.Segments));
  for mCarrier in TArray<TArchitectureUnit>.Create(ASource, ATarget) do
  begin
    for mLength in CarrierCandidates(mCarrier) do
    begin
      // Ein gleicher Name ist kein Träger seiner selbst.
      if (mLength > Result) and (mLongest > mLength) and Within(ASource, mLength, mCarrier) and
        Within(ATarget, mLength, mCarrier) then
      begin
        Result := mLength;
      end;
    end;
  end;
end;

class function TArchitectureMatrix.LevelRoles(const AUnit: TArchitectureUnit;
  ALength: Integer): TArray<TArchitectureRole>;
var
  mIndex, mCount: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AUnit.Roles));
  mCount := 0;
  for mIndex := 0 to High(AUnit.Roles) do
  begin
    if AUnit.Positions[mIndex] >= ALength then
    begin
      Result[mCount] := AUnit.Roles[mIndex];
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

class function TArchitectureMatrix.SourceRights(const AUnit: TArchitectureUnit;
  ALength: Integer): TArchitectureRole;
var
  mRoles: TArray<TArchitectureRole>;
  mRole: TArchitectureRole;
begin
  mRoles := LevelRoles(AUnit, ALength);
  if mRoles = nil then
  begin
    Exit(TArchitectureRole.Root);
  end;
  Result := mRoles[0];
  for mRole in mRoles do
  begin
    if mRole = TArchitectureRole.Contract then
    begin
      Result := TArchitectureRole.Contract;
    end;
  end;
end;

class function TArchitectureMatrix.TargetView(const AUnit: TArchitectureUnit;
  ALength: Integer): TArchitectureView;
var
  mRoles: TArray<TArchitectureRole>;
  mRole: TArchitectureRole;
begin
  Result := Default(TArchitectureView);
  Result.Role := TArchitectureRole.Root;
  mRoles := LevelRoles(AUnit, ALength);
  if mRoles = nil then
  begin
    Exit;
  end;
  Result.Role := mRoles[0];
  if Length(mRoles) = 1 then
  begin
    Exit;
  end;
  Result.Kind := TArchitectureViewKind.Nested;
  if mRoles[1] = TArchitectureRole.Contract then
  begin
    Result.Kind := TArchitectureViewKind.SubContract;
  end;
  for mRole in mRoles do
  begin
    if mRole = TArchitectureRole.Internals then
    begin
      Result.Kind := TArchitectureViewKind.NestedInternals;
    end;
  end;
end;

class function TArchitectureMatrix.HostRole(const AUnit: TArchitectureUnit): TArchitectureHostRole;
var
  mRole: TArchitectureHostRole;
begin
  Result := TArchitectureHostRole.Shell;
  for mRole := Low(TArchitectureHostRole) to High(TArchitectureHostRole) do
  begin
    if SameText(cHostRoleNames[mRole], AUnit.Feature) then
    begin
      Result := mRole;
    end;
  end;
end;

class function TArchitectureMatrix.HostAllows(const ASource: TArchitectureUnit;
  const AView: TArchitectureView): Boolean;
var
  mRole: TArchitectureHostRole;
begin
  mRole := HostRole(ASource);
  case AView.Kind of
    TArchitectureViewKind.Plain:
      Result := AView.Role in cHostAllowed[mRole];
    // Host-Adapters implementieren Sub-Contracts (docs/Architektur.md, „Verschachtelung“).
    TArchitectureViewKind.SubContract:
      Result := mRole in [TArchitectureHostRole.Shell, TArchitectureHostRole.Adapters];
    TArchitectureViewKind.Nested:
      Result := mRole = TArchitectureHostRole.Shell;
  else
    Result := False;
  end;
end;

class function TArchitectureMatrix.HostToHostedAllows(const ASource: TArchitectureUnit;
  const AView: TArchitectureView): Boolean;
begin
  // docs/Architektur.md, „Importregeln“: die Shell alles außer Root und Internals, Host-Adapters Contract und Root
  // (und Sub-Contracts zum Implementieren), Foundation und Core nichts.
  if AView.Kind = TArchitectureViewKind.Plain then
  begin
    Result := AView.Role in cHostedAllowed[HostRole(ASource)];
  end
  else
  begin
    Result := HostAllows(ASource, AView);
  end;
end;

class function TArchitectureMatrix.ForeignAllows(ARights: TArchitectureRole;
  const AView: TArchitectureView): Boolean;
begin
  Result := AView.Kind = TArchitectureViewKind.Plain;
  if Result and (ARights = TArchitectureRole.Contract) then
  begin
    Result := AView.Role = TArchitectureRole.Contract;
  end
  else if Result then
  begin
    Result := AView.Role in [TArchitectureRole.Contract, TArchitectureRole.Root];
  end;
end;

class function TArchitectureMatrix.OwnAllows(const ASource, ATarget: TArchitectureUnit): Boolean;
var
  mLength: Integer;
  mRights: TArchitectureRole;
  mView: TArchitectureView;
begin
  mLength := CarrierLength(ASource, ATarget);
  mRights := SourceRights(ASource, mLength);
  mView := TargetView(ATarget, mLength);
  case mView.Kind of
    // Sub-Contract: Geschwister der äußeren Rolle und die Composition (docs/Architektur.md, „Verschachtelung“).
    TArchitectureViewKind.SubContract:
      Result := (mRights = TArchitectureRole.Composition) or (TargetView(ASource, mLength).Role = mView.Role);
    TArchitectureViewKind.Nested:
      Result := mRights = TArchitectureRole.Composition;
    TArchitectureViewKind.NestedInternals:
      Result := False;
  else
    // Framework-Features haben keine Rolle Hosting.
    Result := (mView.Role in cOwnAllowed[mRights]) and
      (ASource.Hosted or (mView.Role <> TArchitectureRole.Hosting));
  end;
end;

class function TArchitectureMatrix.FrameworkAllowed(const ASource: TArchitectureUnit): Boolean;
var
  mRole: TArchitectureRole;
begin
  // Ein Framework des Hosts binden Host-Rollen und Hosting ein, gekapselt wird es nur in einem eigenen
  // Framework-Package (docs/bibliotheken.md).
  Result := not (ASource.Hosted or ASource.InHost);
  if ASource.Hosted then
  begin
    for mRole in ASource.Roles do
    begin
      Result := Result or (mRole = TArchitectureRole.Hosting);
    end;
  end;
end;

class function TArchitectureMatrix.SameHost(const ASource, ATarget: TArchitectureUnit): Boolean;
begin
  // docs/Architektur.md, „Importregeln“: Der Inhalt eines Packages zählt zum Host, der es aufnimmt; Base also zum Host
  // jedes Moduls. Ohne Package liegen beide in der Anwendung.
  Result := SameText(ATarget.Package, ASource.Package) or
    ((ATarget.Package <> '') and SameText(ATarget.Package, ASource.BasePackage));
end;

class function TArchitectureMatrix.HostUnitAllows(const ASource, ATarget: TArchitectureUnit): Boolean;
begin
  // Hosted-Features sehen vom Host nur die Foundation, Framework-Features nichts.
  if ASource.Role = TArchitectureRole.Host then
  begin
    Result := HostRole(ATarget) in cHostHostAllowed[HostRole(ASource)];
  end
  else
  begin
    Result := ASource.Hosted and (HostRole(ATarget) = TArchitectureHostRole.Foundation);
  end;
end;

class function TArchitectureMatrix.Allowed(const ASource, ATarget: TArchitectureUnit): Boolean;
begin
  if ATarget.Framework then
  begin
    Exit(FrameworkAllowed(ASource));
  end;
  if not (ASource.Known and ATarget.Known) then
  begin
    Exit(True);
  end;
  // Framework-Packages importieren keinen Host, Fachcode-Packages und die Anwendung einander nicht.
  if ATarget.InsideHost and not (ASource.InsideHost and SameHost(ASource, ATarget)) then
  begin
    Exit(False);
  end;
  if ATarget.Role = TArchitectureRole.Host then
  begin
    Result := HostUnitAllows(ASource, ATarget);
  end
  else if (ASource.Role = TArchitectureRole.Host) and ATarget.Hosted then
  begin
    // Hosted-Features von Base sieht ein Modul nie; seine Verträge mit Base liegen in Base.Foundation.
    Result := SameText(ASource.Package, ATarget.Package) and HostToHostedAllows(ASource, TargetView(ATarget, 1));
  end
  else if ASource.Role = TArchitectureRole.Host then
  begin
    Result := HostAllows(ASource, TargetView(ATarget, 1));
  end
  else if ASource.SameFeature(ATarget) then
  begin
    Result := OwnAllows(ASource, ATarget);
  end
  else
  begin
    // Hosted-Features importiert kein anderes Feature.
    Result := not ATarget.Hosted and ForeignAllows(SourceRights(ASource, 1), TargetView(ATarget, 1));
  end;
end;

class function TArchitectureMatrix.IsInternals(const AUnit: TArchitectureUnit): Boolean;
var
  mRole: TArchitectureRole;
begin
  Result := False;
  for mRole in AUnit.Roles do
  begin
    Result := Result or (mRole = TArchitectureRole.Internals);
  end;
end;

class function TArchitectureMatrix.ViewName(const AView: TArchitectureView): string;
begin
  case AView.Kind of
    TArchitectureViewKind.SubContract:
      Result := cTexts[TArchitectureMatrixText.SubContract].Text;
    TArchitectureViewKind.Nested:
      Result := cTexts[TArchitectureMatrixText.Nested].Fmt([cRoleNames[AView.Role]]);
    TArchitectureViewKind.NestedInternals:
      Result := cTexts[TArchitectureMatrixText.NestedInternals].Text;
  else
    Result := cRoleNames[AView.Role];
  end;
end;

class function TArchitectureMatrix.RoleName(const AUnit: TArchitectureUnit): string;
begin
  Result := cRoleNames[AUnit.Role];
  if AUnit.Role = TArchitectureRole.Host then
  begin
    Result := 'Host-' + cHostRoleNames[HostRole(AUnit)];
  end;
end;

/// <summary>Feature mit Ausgabeartefakt, z. B. "Atlas.Core.Settings"; bei der Anwendung nur das Feature.</summary>
function QualifiedFeature(const AUnit: TArchitectureUnit): string;
begin
  Result := AUnit.Feature;
  if AUnit.Artefact <> '' then
  begin
    Result := AUnit.Artefact + '.' + AUnit.Feature;
  end;
end;

class function TArchitectureMatrix.Describe(const ASource, ATarget: TArchitectureUnit): string;
var
  mKind, mSource, mTarget: string;
  mLength: Integer;
begin
  if ATarget.Framework then
  begin
    Exit(cTexts[TArchitectureMatrixText.FrameworkUse].Fmt([RoleName(ASource)]));
  end;
  if (ATarget.Package <> '') and not ((ASource.Package <> '') and SameHost(ASource, ATarget)) then
  begin
    Exit(cTexts[TArchitectureMatrixText.ForeignPackage].Fmt([ATarget.Package, RoleName(ASource)]));
  end;
  if ATarget.Hosted and not ASource.SameFeature(ATarget) and
    ((ASource.Role <> TArchitectureRole.Host) or not SameText(ASource.Package, ATarget.Package)) then
  begin
    Exit(cTexts[TArchitectureMatrixText.ForeignHosted].Fmt([QualifiedFeature(ATarget), RoleName(ASource)]));
  end;
  mKind := cTexts[TArchitectureMatrixText.Foreign].Text;
  mLength := 1;
  mSource := cRoleNames[ASource.Role];
  if ASource.Role = TArchitectureRole.Host then
  begin
    mSource := 'Host-' + cHostRoleNames[HostRole(ASource)];
  end
  else if (ATarget.Role <> TArchitectureRole.Host) and ASource.SameFeature(ATarget) then
  begin
    mKind := cTexts[TArchitectureMatrixText.Own].Text;
    mLength := CarrierLength(ASource, ATarget);
    mSource := cRoleNames[SourceRights(ASource, mLength)];
  end;
  mTarget := 'Host-' + cHostRoleNames[HostRole(ATarget)];
  if ATarget.Role <> TArchitectureRole.Host then
  begin
    mTarget := ViewName(TargetView(ATarget, mLength));
  end;
  Result := cTexts[TArchitectureMatrixText.Describe].Fmt([mKind, mTarget, mSource]);
end;

class function TArchitectureMatrix.DefaultHostRoles: TArray<string>;
begin
  Result := ['Foundation', 'Core', 'Shell', 'Adapters'];
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Architecture.Matrix', cTexts);

end.
