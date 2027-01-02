/// <summary>Vervollständigung im uses-Abschnitt (#469): Units aus dem Index nach Gruppen (Projekt, RTL/VCL/FMX,
/// Bibliotheken), mit Pfad und Namespace im Detail.</summary>
/// <remarks>
/// Vervollständigung im uses-Abschnitt (#469), mit completion.usesDetails:
/// - Quelle ist der Unit-Index (#180). Reihenfolge nach Gruppen: Projekt-Units, RTL/VCL (Bibliotheks-Units mit
///   Embarcadero-Namespace oder aus dem Installationsordner von RAD Studio), Drittanbieter (übrige
///   Bibliotheks-Units); innerhalb der Gruppe nach Treffer, dann alphabetisch.
/// - Das Getippte passt auch ab einem späteren Namensteil: "Gener" findet System.Generics.Collections,
///   "Classes" findet System.Classes. Teile, die einer der Unit-Namespaces des Projekts sind, gehen vor
///   anderen Namensteilen. Übernommen wird immer der volle Name (textEdit vom Anfang des getippten Namens).
/// - Units der Liste am Cursor fehlen; die des anderen Abschnitts tragen den Hinweis „bereits im
///   interface-Teil“ bzw. „… implementation-Teil“. Welche fehlen, steht für die Fußzeile an jedem Eintrag.
/// - Im interface-Teil einer Unit: Bindet eine Projekt-Unit die eigene Unit über ihre interface-uses ein
///   (direkt oder über weitere Units, soweit im Index), trägt sie den Zirkelbezug mit der Kette.
/// - Detailpanel: Pfad (unter RAD Studio als $(BDS)\…) und die ersten exportierten Typen.
/// - Zweite Quelle (#4019): Units aus den Dateinamen von Projektordner, Suchpfaden, Bibliotheks- und Browsing-Pfaden
///   (TCompletionRequest.UnitFiles, Katalog der Unit-Suche im Speicher). Steht eine Unit auch im Index, gilt der
///   Index-Eintrag; Datei-Einträge tragen dieselbe Gruppe, aber nur den Pfad (bei .dcu ohne Quelltext keinen).
///   Wird eine solche Unit übernommen, lädt die Namensauflösung sie bei der nächsten Anfrage über die Pfade in den
///   Index nach (EnsureUnit, #178).</remarks>
unit Lsp.Internals.CompletionUses;

interface

{$SCOPEDENUMS ON}

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Projects.Contract.UnitLookup,
  Atlas.Common.Completion.Request,
  Lsp.Internals.CompletionCollector,
  Atlas.Common.Completion.Contract;

type
  TUsesGroup = (Project, Rtl, Library_);

  /// <summary>Abschnitt der uses-Liste am Cursor; Other in Programmen, Packages und Bibliotheken.</summary>
  TUsesSection = (Other, Interface_, Implementation_);

  TUsesSite = record
    Section: TUsesSection;
    /// <summary>Units der Liste am Cursor (auch weiterer Listen desselben Abschnitts) ohne den angefangenen
    /// Namen.</summary>
    Here: TArray<string>;
    /// <summary>Units des anderen Abschnitts einer Unit.</summary>
    Other: TArray<string>;
  end;

  TUsesMatch = record
    /// <summary>Trefferwert nach MatchScore, abzüglich der Strafpunkte für einen späteren Namensteil.</summary>
    Score: Integer;
    /// <summary>Teil des Namens, gegen den der Editor das Wort hinter dem letzten Punkt filtert.</summary>
    Filter: string;
  end;

  /// <summary>Soll die Unit AUnitName erscheinen? Filter der Datei-Einträge (#4019).</summary>
  TUsesNameFilter = reference to function(const AUnitName: string): Boolean;

  TCompletionUses = class
  public const
    cGroupNames: array[TUsesGroup] of string = ('project', 'rtl', 'library');
    cSectionNames: array[TUsesSection] of string = ('', 'interface', 'implementation');
    /// <summary>Namespaces der Units, die RAD Studio mitbringt.</summary>
    cRtlNamespaces: array[0..16] of string = ('System', 'Vcl', 'Winapi', 'Data', 'Xml', 'Soap', 'Web',
      'Datasnap', 'FMX', 'REST', 'FireDAC', 'IBX', 'Bde', 'Posix', 'Macapi', 'Androidapi', 'iOSapi');
    /// <summary>Abzug je Gruppe: Projekt vor RTL/VCL vor Drittanbietern, unabhängig vom Treffer.</summary>
    cGroupPenalty = 10000;
    /// <summary>Abzug für einen Treffer ab einem Namensteil, der ein Namespace des Projekts ist, bzw. ab einem
    /// anderen Namensteil.</summary>
    cNamespacePenalty = 5;
    cPartPenalty = 20;
    cMaxTypes = 6;
    /// <summary>Endung übersetzter Units aus dem Katalog der Unit-Dateien (#4019).</summary>
    cCompiledExtension = '.dcu';
  public
    /// <summary>Gruppe der Unit: Project für Nicht-Bibliotheks-Units, Rtl für Units unter Embarcadero\Studio oder mit
    /// bekanntem RTL-Namespace, sonst Library_.</summary>
    class function GroupOf(const AUnit: TUnitIndex): TUsesGroup; static;
    /// <summary>uses-Listen um APosition: Abschnitt, eingebundene Units hier und im anderen Abschnitt. Liest auch
    /// unvollständige Listen (ohne Semikolon) bis zum nächsten Schlüsselwort.</summary>
    class function SiteAt(const ATokens: TArray<TPascalToken>; const APosition: TTextPosition): TUsesSite; static;
    /// <summary>Passt APrefix zu AUnitName, ab dem Anfang oder einem späteren Namensteil? ANamespaces sind die
    /// Unit-Namespaces des Projekts.</summary>
    class function Match(const AUnitName, APrefix: string; const ANamespaces: TArray<string>;
      AMatching: TCompletionMatching; out AMatch: TUsesMatch): Boolean; static;
    /// <summary>Pfad für das Detailpanel: unter "…\Embarcadero\Studio\&lt;Version&gt;\" als "$(BDS)\…".</summary>
    class function ShortPath(const AFileName: string): string; static;
    /// <summary>Typen des interface-Teils in Deklarationsreihenfolge, generische mit Typparametern
    /// (TList&lt;T&gt;); höchstens AMax, ACount ist die Gesamtzahl.</summary>
    class function ExportedTypes(const AUnit: TUnitIndex; AMax: Integer; out ACount: Integer): TArray<string>;
      static;
    /// <summary>Projekt-Units, die AOwnUnit über interface-uses einbinden, je mit der Kette bis AOwnUnit
    /// ("uA → uB → Haupt"); Schlüssel in Großschreibung.</summary>
    class function Cycles(const AUnits: TArray<TUnitIndex>; const AOwnUnit: string;
      const ANamespaces: TArray<string>): TDictionary<string, string>; static;
    /// <summary>Eingebundene Units für die Fußzeile: die zum Getippten passenden, sonst alle der Liste.</summary>
    class function Hidden(const ASite: TUsesSite; const APrefix: string; const ANamespaces: TArray<string>;
      AMatching: TCompletionMatching): TArray<string>; static;
    /// <summary>Units aus AFiles, die nicht in AUnits (Index) stehen und deren Name AWanted annimmt, als Einträge
    /// ohne Symbole; jede einmal, nach Namen sortiert (#4019). Gefiltert wird vor dem Anlegen der Einträge: Große
    /// Browsing-Pfade haben Tausende Units.</summary>
    class function FileOnlyUnits(const AFiles: TArray<TUnitFileEntry>; const AUnits: TArray<TUnitIndex>;
      const AWanted: TUsesNameFilter): TArray<TUnitIndex>; static;
    /// <summary>Einträge für den uses-Abschnitt an ACollector.</summary>
    class procedure Collect(ARequest: TCompletionRequest; const AContext: TCompletionContext;
      ACollector: TCompletionCollector); static;
  end;

implementation

uses
  System.Math,
  System.StrUtils,
  System.Generics.Defaults,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Common.Completion.FuzzyMatch,
  Atlas.Text.Fuzzy,
  Atlas.Text.PathKeys,
  Atlas.Common.Pascal.TokenCursor;

/// <summary>A liegt vor B.</summary>
function Before(const A, B: TTextPosition): Boolean;
begin
  Result := (A.Line < B.Line) or (A.Line = B.Line) and (A.Character < B.Character);
end;

function JoinParts(const AParts: TArray<string>; AFrom: Integer): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := AFrom to High(AParts) do
  begin
    if Result = '' then
    begin
      Result := AParts[mIndex];
    end
    else
    begin
      Result := Result + '.' + AParts[mIndex];
    end;
  end;
end;

{ TCompletionUses }

class function TCompletionUses.GroupOf(const AUnit: TUnitIndex): TUsesGroup;
var
  mNamespace, mPath, mKnown: string;
begin
  if not AUnit.Library_ then
  begin
    Exit(TUsesGroup.Project);
  end;
  mPath := TPathKeys.KeyOf(AUnit.FileName);
  if Pos('\EMBARCADERO\STUDIO\', mPath) > 0 then
  begin
    Exit(TUsesGroup.Rtl);
  end;
  mNamespace := '';
  if Pos('.', AUnit.UnitName) > 0 then
  begin
    mNamespace := Copy(AUnit.UnitName, 1, Pos('.', AUnit.UnitName) - 1);
  end;
  for mKnown in cRtlNamespaces do
  begin
    if SameText(mNamespace, mKnown) then
    begin
      Exit(TUsesGroup.Rtl);
    end;
  end;
  Result := TUsesGroup.Library_;
end;

type
  /// <summary>Liest eine uses-Liste Token für Token.</summary>
  TClauseReader = record
    Names: TArray<string>;
    Name: string;
    // Der Name, an dem getippt wird, zählt nicht als eingebunden.
    Current: Boolean;
    AfterIn: Boolean;
    procedure Flush;
    /// <summary>Nimmt AToken auf; False am Ende der Liste (Semikolon bzw. fremdes Schlüsselwort).</summary>
    function Take(const AToken: TPascalToken; const APosition: TTextPosition): Boolean;
  end;

  /// <summary>Gelesene uses-Listen je Abschnitt.</summary>
  TSectionLists = record
    Interface_, Implementation_, Others: TArray<string>;
    procedure Add(ASection: TUsesSection; const ANames: TArray<string>);
    function Site(ASection: TUsesSection): TUsesSite;
  end;

{ TClauseReader }

procedure TClauseReader.Flush;
begin
  if (Name <> '') and not Current then
  begin
    Names := Names + [Name];
  end;
  Name := '';
  Current := False;
  AfterIn := False;
end;

function TClauseReader.Take(const AToken: TPascalToken; const APosition: TTextPosition): Boolean;
begin
  Result := True;
  if AToken.IsSymbol(',') then
  begin
    Flush;
  end
  else if AToken.IsSymbol(';') or (AToken.Kind = TPascalTokenKind.Keyword) and not AToken.IsKeyword('in') then
  begin
    Result := False;
  end
  else if AToken.IsKeyword('in') then
  begin
    AfterIn := True;
  end
  else if not AfterIn and ((AToken.Kind = TPascalTokenKind.Identifier) or AToken.IsSymbol('.')) then
  begin
    Name := Name + AToken.Text;
    Current := Current or (Before(AToken.StartPos, APosition) and not Before(AToken.EndPos, APosition));
  end;
end;

{ TSectionLists }

procedure TSectionLists.Add(ASection: TUsesSection; const ANames: TArray<string>);
begin
  case ASection of
    TUsesSection.Interface_:
      Interface_ := Interface_ + ANames;
    TUsesSection.Implementation_:
      Implementation_ := Implementation_ + ANames;
  else
    Others := Others + ANames;
  end;
end;

function TSectionLists.Site(ASection: TUsesSection): TUsesSite;
begin
  Result := Default(TUsesSite);
  Result.Section := ASection;
  case ASection of
    TUsesSection.Interface_:
      begin
        Result.Here := Interface_;
        Result.Other := Implementation_;
      end;
    TUsesSection.Implementation_:
      begin
        Result.Here := Implementation_;
        Result.Other := Interface_;
      end;
  else
    Result.Here := Others;
  end;
end;

/// <summary>Namen der uses-Liste ab AIndex (hinter "uses"); AIndex steht danach auf ihrem Ende (Semikolon bzw.
/// erstes fremdes Token).</summary>
function ReadClause(const ATokens: TArray<TPascalToken>; var AIndex: Integer;
  const APosition: TTextPosition): TArray<string>;
var
  mReader: TClauseReader;
begin
  mReader := Default(TClauseReader);
  while AIndex <= High(ATokens) do
  begin
    if not IsTrivia(ATokens[AIndex]) and not mReader.Take(ATokens[AIndex], APosition) then
    begin
      Break;
    end;
    Inc(AIndex);
  end;
  mReader.Flush;
  Result := mReader.Names;
end;

/// <summary>Beginnt der Text mit "unit"?</summary>
function IsUnitText(const ATokens: TArray<TPascalToken>): Boolean;
var
  mFirst: Integer;
begin
  mFirst := 0;
  while (mFirst <= High(ATokens)) and IsTrivia(ATokens[mFirst]) do
  begin
    Inc(mFirst);
  end;
  Result := (mFirst <= High(ATokens)) and ATokens[mFirst].IsKeyword('unit');
end;

function ClauseSectionOf(AIsUnit, AInImplementation: Boolean): TUsesSection;
begin
  Result := TUsesSection.Other;
  if AIsUnit and AInImplementation then
  begin
    Result := TUsesSection.Implementation_;
  end
  else if AIsUnit then
  begin
    Result := TUsesSection.Interface_;
  end;
end;

class function TCompletionUses.SiteAt(const ATokens: TArray<TPascalToken>; const APosition: TTextPosition): TUsesSite;
var
  mIndex: Integer;
  mIsUnit, mInImplementation, mAtCursor: Boolean;
  mLists: TSectionLists;
  mSection, mClause: TUsesSection;
  mNames: TArray<string>;
begin
  mLists := Default(TSectionLists);
  mSection := TUsesSection.Other;
  mIsUnit := IsUnitText(ATokens);
  mInImplementation := False;
  mIndex := 0;
  while mIndex <= High(ATokens) do
  begin
    if ATokens[mIndex].IsKeyword('implementation') then
    begin
      mInImplementation := True;
    end
    else if ATokens[mIndex].IsKeyword('uses') or ATokens[mIndex].IsKeyword('contains') then
    begin
      mClause := ClauseSectionOf(mIsUnit, mInImplementation);
      mAtCursor := not Before(APosition, ATokens[mIndex].EndPos);
      Inc(mIndex);
      mNames := ReadClause(ATokens, mIndex, APosition);
      // Cursor in dieser Liste: hinter "uses" und vor dem Ende (Semikolon bzw. erstes fremdes Token).
      if mAtCursor and ((mIndex > High(ATokens)) or not Before(ATokens[mIndex].StartPos, APosition)) then
      begin
        mSection := mClause;
      end;
      mLists.Add(mClause, mNames);
      Continue;
    end;
    Inc(mIndex);
  end;
  Result := mLists.Site(mSection);
end;

/// <summary>Abzug für einen Treffer ab Namensteil APart: keiner am Anfang, wenig hinter einem Namespace des
/// Projekts, sonst mehr.</summary>
function PartPenaltyOf(const AParts: TArray<string>; APart: Integer; const ANamespaces: TArray<string>): Integer;
var
  mLead, mNamespace: string;
begin
  Result := 0;
  if APart = 0 then
  begin
    Exit;
  end;
  Result := TCompletionUses.cPartPenalty;
  mLead := JoinParts(Copy(AParts, 0, APart), 0);
  for mNamespace in ANamespaces do
  begin
    if SameText(mNamespace, mLead) then
    begin
      Result := TCompletionUses.cNamespacePenalty;
    end;
  end;
end;

class function TCompletionUses.Match(const AUnitName, APrefix: string; const ANamespaces: TArray<string>;
  AMatching: TCompletionMatching; out AMatch: TUsesMatch): Boolean;
var
  mParts: TArray<string>;
  mPart, mDots, mScore: Integer;
begin
  AMatch := Default(TUsesMatch);
  AMatch.Score := TFuzzyMatch.cNoMatch;
  mParts := AUnitName.Split(['.']);
  mDots := Length(APrefix) - Length(APrefix.Replace('.', ''));
  Result := False;
  for mPart := 0 to High(mParts) do
  begin
    // Ohne Eingabe nur der volle Name; sonst jede Stelle, an der ein Namensteil beginnt.
    if (APrefix = '') and (mPart > 0) then
    begin
      Break;
    end;
    mScore := MatchScore(JoinParts(mParts, mPart), APrefix, AMatching);
    if mScore = TFuzzyMatch.cNoMatch then
    begin
      Continue;
    end;
    Dec(mScore, PartPenaltyOf(mParts, mPart, ANamespaces));
    if not Result or (mScore > AMatch.Score) then
    begin
      Result := True;
      AMatch.Score := mScore;
      AMatch.Filter := JoinParts(mParts, Min(mPart + mDots, High(mParts)));
    end;
  end;
end;

class function TCompletionUses.ShortPath(const AFileName: string): string;
const
  cMarker = '\EMBARCADERO\STUDIO\';
var
  mPath: string;
  mStart, mStop: Integer;
begin
  Result := AFileName;
  mPath := AFileName.Replace('/', '\');
  mStart := Pos(cMarker, TPathKeys.KeyOf(mPath));
  if mStart = 0 then
  begin
    Exit;
  end;
  // Hinter "Studio\" steht die Version ("37.0"), dann der Rest unter $(BDS).
  mStop := PosEx('\', mPath, mStart + Length(cMarker));
  if mStop = 0 then
  begin
    Exit;
  end;
  Result := '$(BDS)' + Copy(mPath, mStop, MaxInt);
end;

class function TCompletionUses.ExportedTypes(const AUnit: TUnitIndex; AMax: Integer;
  out ACount: Integer): TArray<string>;
var
  mSymbol: TIndexSymbol;
  mName: string;
begin
  Result := nil;
  ACount := 0;
  for mSymbol in AUnit.Symbols do
  begin
    if not mSymbol.InInterface or (mSymbol.Container <> '') or not (mSymbol.Kind in cIndexTypeKinds) then
    begin
      Continue;
    end;
    Inc(ACount);
    if Length(Result) >= AMax then
    begin
      Continue;
    end;
    mName := mSymbol.Name;
    if mSymbol.TypeParams <> '' then
    begin
      mName := mName + '<' + mSymbol.TypeParams.Replace(' ', '') + '>';
    end;
    Result := Result + [mName];
  end;
end;

/// <summary>Projekt-Units und AOwnUnit, je Großschreibung der Name. Bibliotheken binden keine Projekt-Units ein.
/// </summary>
function ProjectNames(const AUnits: TArray<TUnitIndex>; const AOwnUnit: string): TDictionary<string, string>;
var
  mUnitInfo: TUnitIndex;
begin
  Result := TDictionary<string, string>.Create;
  for mUnitInfo in AUnits do
  begin
    if not mUnitInfo.Library_ then
    begin
      Result.AddOrSetValue(UpperCase(mUnitInfo.UnitName), mUnitInfo.UnitName);
    end;
  end;
  Result.AddOrSetValue(UpperCase(AOwnUnit), AOwnUnit);
end;

/// <summary>Projekt-Unit zum Namen AName in uses, auch über die Namespaces; '' ohne.</summary>
function ResolveUnit(ANames: TDictionary<string, string>; const ANamespaces: TArray<string>;
  const AName: string): string;
var
  mNamespace: string;
begin
  if ANames.TryGetValue(UpperCase(AName), Result) then
  begin
    Exit;
  end;
  for mNamespace in ANamespaces do
  begin
    if ANames.TryGetValue(UpperCase(mNamespace + '.' + AName), Result) then
    begin
      Exit;
    end;
  end;
  Result := '';
end;

/// <summary>AUser als Nutzer von ATarget in AUsers eintragen.</summary>
procedure AddUser(AUsers: TObjectDictionary<string, TList<string>>; const ATarget, AUser: string);
var
  mList: TList<string>;
begin
  if not AUsers.TryGetValue(UpperCase(ATarget), mList) then
  begin
    mList := TList<string>.Create;
    AUsers.Add(UpperCase(ATarget), mList);
  end;
  mList.Add(AUser);
end;

/// <summary>Rückwärts: Je Projekt-Unit (Großschreibung) die Projekt-Units, die sie im interface-Teil einbinden.
/// </summary>
function InterfaceUsers(const AUnits: TArray<TUnitIndex>; const AOwnUnit: string;
  ANames: TDictionary<string, string>; const ANamespaces: TArray<string>): TObjectDictionary<string, TList<string>>;
var
  mUnitInfo: TUnitIndex;
  mUsed, mTarget: string;
  mTargets: TDictionary<string, string>;
begin
  Result := TObjectDictionary<string, TList<string>>.Create([doOwnsValues]);
  // Dieselben Namen (meist RTL) stehen in fast jeder Unit: je Name nur einmal über die Namespaces suchen.
  mTargets := TDictionary<string, string>.Create;
  try
    for mUnitInfo in AUnits do
    begin
      if mUnitInfo.Library_ or SameText(mUnitInfo.UnitName, AOwnUnit) then
      begin
        Continue;
      end;
      for mUsed in mUnitInfo.InterfaceUses do
      begin
        if not mTargets.TryGetValue(mUsed, mTarget) then
        begin
          mTarget := ResolveUnit(ANames, ANamespaces, mUsed);
          mTargets.Add(mUsed, mTarget);
        end;
        if mTarget <> '' then
        begin
          AddUser(Result, mTarget, mUnitInfo.UnitName);
        end;
      end;
    end;
  finally
    mTargets.Free;
  end;
end;

/// <summary>Breitensuche ab AOwnUnit über AUsers: je erreichter Unit (Großschreibung) die nächste Unit der Kette
/// zurück zu AOwnUnit ('' für AOwnUnit selbst).</summary>
function ReachFrom(AUsers: TObjectDictionary<string, TList<string>>;
  const AOwnUnit: string): TDictionary<string, string>;
var
  mQueue: TQueue<string>;
  mCurrent, mUser: string;
  mList: TList<string>;
begin
  Result := TDictionary<string, string>.Create;
  mQueue := TQueue<string>.Create;
  try
    mQueue.Enqueue(AOwnUnit);
    Result.Add(UpperCase(AOwnUnit), '');
    while mQueue.Count > 0 do
    begin
      mCurrent := mQueue.Dequeue;
      if not AUsers.TryGetValue(UpperCase(mCurrent), mList) then
      begin
        Continue;
      end;
      for mUser in mList do
      begin
        if not Result.ContainsKey(UpperCase(mUser)) then
        begin
          Result.Add(UpperCase(mUser), mCurrent);
          mQueue.Enqueue(mUser);
        end;
      end;
    end;
  finally
    mQueue.Free;
  end;
end;

/// <summary>Kette "uA → uB → Haupt" ab AUser (Großschreibung).</summary>
function ChainOf(ANames, ANext: TDictionary<string, string>; const AUser: string): string;
var
  mStep, mNextStep: string;
begin
  if not ANames.TryGetValue(AUser, Result) then
  begin
    Result := AUser;
  end;
  if not ANext.TryGetValue(AUser, mStep) then
  begin
    mStep := '';
  end;
  while mStep <> '' do
  begin
    Result := Result + ' → ' + mStep;
    if not ANext.TryGetValue(UpperCase(mStep), mNextStep) then
    begin
      mNextStep := '';
    end;
    mStep := mNextStep;
  end;
end;

class function TCompletionUses.Cycles(const AUnits: TArray<TUnitIndex>; const AOwnUnit: string;
  const ANamespaces: TArray<string>): TDictionary<string, string>;
var
  mNames, mNext: TDictionary<string, string>;
  mUsers: TObjectDictionary<string, TList<string>>;
  mUser: string;
begin
  Result := TDictionary<string, string>.Create;
  if AOwnUnit = '' then
  begin
    Exit;
  end;
  mNames := ProjectNames(AUnits, AOwnUnit);
  mUsers := nil;
  mNext := nil;
  try
    mUsers := InterfaceUsers(AUnits, AOwnUnit, mNames, ANamespaces);
    mNext := ReachFrom(mUsers, AOwnUnit);
    for mUser in mNext.Keys do
    begin
      if not SameText(mUser, AOwnUnit) then
      begin
        Result.Add(mUser, ChainOf(mNames, mNext, mUser));
      end;
    end;
  finally
    mNext.Free;
    mUsers.Free;
    mNames.Free;
  end;
end;

class function TCompletionUses.Hidden(const ASite: TUsesSite; const APrefix: string;
  const ANamespaces: TArray<string>; AMatching: TCompletionMatching): TArray<string>;
var
  mName: string;
  mFound: TUsesMatch;
begin
  Result := nil;
  if APrefix <> '' then
  begin
    for mName in ASite.Here do
    begin
      if Match(mName, APrefix, ANamespaces, AMatching, mFound) then
      begin
        Result := Result + [mName];
      end;
    end;
  end;
  if Result = nil then
  begin
    Result := ASite.Here;
  end;
end;

type
  /// <summary>Gemeinsames für die Einträge von TCompletionUses.Collect.</summary>
  TUsesItems = record
    Request: TCompletionRequest;
    Prefix: string;
    Site: TUsesSite;
    // Units aus Site.Here samt eigener Unit und aus Site.Other, auch über die Namespaces, dazu System und SysInit.
    Here, Other: TUsedUnitSet;
    Namespaces, HiddenUnits: TArray<string>;
    Own: string;
    // Zirkelbezüge im interface-Teil; sonst nil.
    Cycles: TDictionary<string, string>;
    // Ersetzt wird der ganze getippte Name samt Punkten, auch der Rest hinter dem Cursor.
    Range: TTextRange;
    /// <summary>Soll AUnitInfo erscheinen (nicht die eigene, nicht schon hier, passend)?</summary>
    function Wanted(const AUnitInfo: TUnitIndex; out AFound: TUsesMatch): Boolean;
    /// <summary>Wie Wanted für den Namen allein.</summary>
    function WantedName(const AUnitName: string; out AFound: TUsesMatch): Boolean;
    function Item(const AUnitInfo: TUnitIndex; const AFound: TUsesMatch; AGroup: TUsesGroup): TCompletionItem;
    /// <summary>Hinweis „bereits im … -Teil“, wenn der andere Abschnitt AUnitName einbindet.</summary>
    function Elsewhere(const AUnitName: string): string;
    /// <summary>Gibt die Mengen und Zirkelbezüge frei.</summary>
    procedure Release;
  end;

{ TUsesItems }

function TUsesItems.Wanted(const AUnitInfo: TUnitIndex; out AFound: TUsesMatch): Boolean;
begin
  Result := WantedName(AUnitInfo.UnitName, AFound);
end;

function TUsesItems.WantedName(const AUnitName: string; out AFound: TUsesMatch): Boolean;
begin
  // Jeder Treffer ist eine Teilfolge des Namens: billige Vorprüfung vor Menge und Rangwert.
  Result := TTextFuzzy.IsSubsequence(Prefix, AUnitName) and not Here.Contains(AUnitName) and
    TCompletionUses.Match(AUnitName, Prefix, Namespaces, Request.Matching, AFound);
end;

procedure TUsesItems.Release;
begin
  Cycles.Free;
  Other.Free;
  Here.Free;
end;

function TUsesItems.Item(const AUnitInfo: TUnitIndex; const AFound: TUsesMatch;
  AGroup: TUsesGroup): TCompletionItem;
var
  mChain: string;
  mCount: Integer;
begin
  Result := Default(TCompletionItem);
  Result.Name := AUnitInfo.UnitName;
  Result.Kind := cKindModule;
  Result.Detail := TCompletionUses.ShortPath(AUnitInfo.FileName);
  // Nur übersetzt (#4019): Der Inhalt bleibt unbekannt, kein Pfad im Detail.
  if AUnitInfo.FileName.EndsWith(TCompletionUses.cCompiledExtension, True) then
  begin
    Result.Detail := '';
  end;
  Result.HasTextEdit := True;
  Result.TextEdit := TTextEdit.Create(Range, AUnitInfo.UnitName);
  if (Request.Matching = TCompletionMatching.Fuzzy) and not AUnitInfo.UnitName.StartsWith(Prefix, True) then
  begin
    Result.FilterText := Prefix;
  end;
  Result.UsesGroup := TCompletionUses.cGroupNames[AGroup];
  Result.UsesFilter := AFound.Filter;
  Result.UsesElsewhere := Elsewhere(AUnitInfo.UnitName);
  if (Cycles <> nil) and Cycles.TryGetValue(UpperCase(AUnitInfo.UnitName), mChain) then
  begin
    Result.UsesCycle := mChain;
  end;
  Result.UsesTypes := TCompletionUses.ExportedTypes(AUnitInfo, TCompletionUses.cMaxTypes, mCount);
  Result.UsesTypeCount := mCount;
  Result.UsesHidden := HiddenUnits;
end;

function TUsesItems.Elsewhere(const AUnitName: string): string;
begin
  Result := '';
  if not Other.Contains(AUnitName) then
  begin
    Exit;
  end;
  Result := TCompletionUses.cSectionNames[TUsesSection.Interface_];
  if Site.Section = TUsesSection.Interface_ then
  begin
    Result := TCompletionUses.cSectionNames[TUsesSection.Implementation_];
  end;
end;

/// <summary>Bereich des ganzen getippten Namens samt Punkten, auch des Rests hinter dem Cursor.</summary>
function NameRange(ARequest: TCompletionRequest; const APrefix: string): TTextRange;
var
  mLine: string;
  mStop: Integer;
begin
  mLine := ARequest.LineText(ARequest.Position.Line);
  mStop := ARequest.Position.Character;
  while (mStop < Length(mLine)) and (CharInSet(mLine[mStop + 1], ['A'..'Z', 'a'..'z', '0'..'9', '_', '.']) or
    (Ord(mLine[mStop + 1]) > 127)) do
  begin
    Inc(mStop);
  end;
  Result := TTextRange.Create(ARequest.Position.Line, Max(0, ARequest.Position.Character - Length(APrefix)),
    ARequest.Position.Line, mStop);
end;

/// <summary>Kopie von AUnits, nach Namen sortiert.</summary>
function SortedUnits(const AUnits: TArray<TUnitIndex>): TArray<TUnitIndex>;
begin
  // Eigene Kopie: Der Index gibt seinen geteilten Stand heraus, in den der Namensindex Stellen merkt und den andere
  // Threads gleichzeitig lesen.
  Result := Copy(AUnits);
  TArray.Sort<TUnitIndex>(Result, TComparer<TUnitIndex>.Construct(
    function(const ALeft, ARight: TUnitIndex): Integer
    begin
      Result := CompareText(ALeft.UnitName, ARight.UnitName);
    end));
end;

/// <summary>Ausgangswerte für die Einträge: Namespaces, eigene Unit, Listen, Fußzeile, Bereich. Der Aufrufer ruft
/// Release.</summary>
function UsesItemsFor(ARequest: TCompletionRequest; const AContext: TCompletionContext): TUsesItems;
begin
  Result := Default(TUsesItems);
  Result.Request := ARequest;
  Result.Prefix := AContext.Prefix;
  if ARequest.Resolver <> nil then
  begin
    Result.Namespaces := ARequest.Resolver.Namespaces;
  end;
  if ARequest.Tree <> nil then
  begin
    Result.Own := TPascalUses.OwnName(ARequest.Tree.Tokens);
    Result.Site := TCompletionUses.SiteAt(ARequest.Tree.Tokens, ARequest.Position);
  end;
  Result.HiddenUnits := TCompletionUses.Hidden(Result.Site, AContext.Prefix, Result.Namespaces,
    ARequest.Matching);
  Result.Range := NameRange(ARequest, AContext.Prefix);
  Result.Here := TUsedUnitSet.Create(Result.Site.Here, Result.Namespaces);
  Result.Here.Add(Result.Own);
  Result.Other := TUsedUnitSet.Create(Result.Site.Other, Result.Namespaces);
end;

/// <summary>Namen aus AUnits in Großschreibung.</summary>
function NameSet(const AUnits: TArray<TUnitIndex>): TDictionary<string, Boolean>;
var
  mUnitInfo: TUnitIndex;
begin
  Result := TDictionary<string, Boolean>.Create;
  for mUnitInfo in AUnits do
  begin
    Result.AddOrSetValue(UpperCase(mUnitInfo.UnitName), True);
  end;
end;

class function TCompletionUses.FileOnlyUnits(const AFiles: TArray<TUnitFileEntry>; const AUnits: TArray<TUnitIndex>;
  const AWanted: TUsesNameFilter): TArray<TUnitIndex>;
var
  mKnown: TDictionary<string, Boolean>;
  mResult: TList<TUnitIndex>;
  mUnitInfo: TUnitIndex;
  mEntry: TUnitFileEntry;
begin
  mKnown := NameSet(AUnits);
  mResult := TList<TUnitIndex>.Create;
  try
    for mEntry in AFiles do
    begin
      if mKnown.ContainsKey(UpperCase(mEntry.UnitName)) or not AWanted(mEntry.UnitName) then
      begin
        Continue;
      end;
      mKnown.Add(UpperCase(mEntry.UnitName), True);
      mUnitInfo := Default(TUnitIndex);
      mUnitInfo.UnitName := mEntry.UnitName;
      mUnitInfo.FileName := mEntry.FileName;
      mUnitInfo.Library_ := mEntry.Library_;
      mResult.Add(mUnitInfo);
    end;
    Result := SortedUnits(mResult.ToArray);
  finally
    mResult.Free;
    mKnown.Free;
  end;
end;

/// <summary>Die nach Namen sortierten Listen A und B zu einer sortierten Liste.</summary>
function MergeSorted(const A, B: TArray<TUnitIndex>): TArray<TUnitIndex>;
var
  mLeft, mRight, mTarget: Integer;
begin
  SetLength(Result, Length(A) + Length(B));
  mLeft := 0;
  mRight := 0;
  for mTarget := 0 to High(Result) do
  begin
    if (mRight > High(B)) or (mLeft <= High(A)) and (CompareText(A[mLeft].UnitName, B[mRight].UnitName) <= 0) then
    begin
      Result[mTarget] := A[mLeft];
      Inc(mLeft);
    end
    else
    begin
      Result[mTarget] := B[mRight];
      Inc(mRight);
    end;
  end;
end;

/// <summary>Die Units aus AUnits, die AItems verlangt, mit Gruppe an ACollector.</summary>
procedure AddWanted(const AItems: TUsesItems; const AUnits: TArray<TUnitIndex>; ACollector: TCompletionCollector);
var
  mUnitInfo: TUnitIndex;
  mFound: TUsesMatch;
  mGroup: TUsesGroup;
begin
  for mUnitInfo in AUnits do
  begin
    if AItems.Wanted(mUnitInfo, mFound) and
      (not mUnitInfo.Library_ or ACollector.LibraryUnitUsable(mUnitInfo.UnitName)) then
    begin
      mGroup := TCompletionUses.GroupOf(mUnitInfo);
      ACollector.AddItem(AItems.Item(mUnitInfo, mFound, mGroup), mFound.Score - Ord(mGroup) *
        TCompletionUses.cGroupPenalty);
    end;
  end;
end;

class procedure TCompletionUses.Collect(ARequest: TCompletionRequest; const AContext: TCompletionContext;
  ACollector: TCompletionCollector);
var
  mItems: TUsesItems;
  mUnits: TArray<TUnitIndex>;
begin
  if ARequest.Index = nil then
  begin
    Exit;
  end;
  mItems := UsesItemsFor(ARequest, AContext);
  try
    mUnits := SortedUnits(ARequest.Index.Units);
    if mItems.Site.Section = TUsesSection.Interface_ then
    begin
      mItems.Cycles := Cycles(mUnits, mItems.Own, mItems.Namespaces);
    end;
    if Assigned(ARequest.UnitFiles) then
    begin
      // Datei-Einträge zwischen die des Index: bei gleichem Treffer bleibt es alphabetisch.
      mUnits := MergeSorted(mUnits, FileOnlyUnits(ARequest.UnitFiles(), mUnits,
        function(const AUnitName: string): Boolean
        var
          mFound: TUsesMatch;
        begin
          Result := mItems.WantedName(AUnitName, mFound);
        end));
    end;
    AddWanted(mItems, mUnits, ACollector);
  finally
    mItems.Release;
  end;
end;

end.
