/// <summary>Beschreibt Änderungen an einer .dproj in Klartext (#561), Option für Option je Konfiguration und
/// Plattform.</summary>
/// <remarks>
/// Änderungen an einer Projektdatei (.dproj) in Klartext (#561).
///
/// Zwei Stände derselben Datei (etwa der letzte Commit und der Stand auf der Platte) werden mit TProjectOptions je
/// Konfiguration und Plattform ausgewertet und Option für Option verglichen: Bei Listen (bedingte Symbole,
/// Suchpfade, Namespaces) zählt jeder ergänzte oder entfernte Eintrag, bei den übrigen Optionen der geänderte Wert;
/// dazu kommen Units und Packages, die ins Projekt aufgenommen oder entfernt wurden, sowie neue und entfernte
/// Konfigurationen und Plattformen. Gleiche Änderungen in mehreren Spalten stehen in einer Zeile mit dem
/// Geltungsbereich („Release, alle Plattformen“).
/// Was die IDE beim Speichern nur umsortiert (DCCReference), Leerraum und Zuweisungen, die an keinem wirksamen Wert
/// etwas ändern, erscheinen nicht; sie zählt TProjectChangeSet.Hidden. Wirksam ist, was die Auswertung ändert, nicht
/// der Text.</remarks>
unit Atlas.Common.Projects.Changes;

interface

uses
  System.SysUtils;

type
  {$SCOPEDENUMS ON}
  TProjectChangeKind = (EntryAdded, EntryRemoved, ValueSet, ValueChanged, ValueRemoved, UnitAdded, UnitRemoved,
    PackageAdded, PackageRemoved, ConfigAdded, ConfigRemoved, PlatformAdded, PlatformRemoved);
  {$SCOPEDENUMS OFF}

  /// <summary>Ebene der Projektoptionen, auf der eine Option gesetzt wird: die Ebene Projekt (Base) oder eine
  /// Konfiguration, jeweils mit oder ohne Plattformebene.</summary>
  TProjectChangeSite = record
    /// <summary>Die Ebene ist bekannt; sonst bleiben die anderen Felder leer.</summary>
    Known: Boolean;
    /// <summary>Ebene Projekt (Base); Config ist dann leer.</summary>
    IsBase: Boolean;
    Config: string;
    /// <summary>Plattformebene; '' = die Ebene selbst.</summary>
    Platform: string;
  end;

  TProjectChangeColumn = record
    Config: string;
    Platform: string;
    /// <summary>Wo die Option in dieser Spalte gesetzt wird: davor bei entfernten Einträgen und Werten, sonst
    /// danach. Dort nimmt „Rückgängig“ die Änderung zurück.</summary>
    Site: TProjectChangeSite;
  end;

  TProjectChange = record
    Kind: TProjectChangeKind;
    /// <summary>Eigenschaft der Datei (DCC_Define, VerInfo_Build); '' bei Units, Packages, Konfigurationen und
    /// Plattformen.</summary>
    Option: string;
    /// <summary>Eintrag der Liste, Schlüssel der Versionsinfo, Name der Unit, des Packages, der Konfiguration oder
    /// der Plattform.</summary>
    Item: string;
    /// <summary>Wert davor und danach (nur Werte, nicht Listen); '' ohne.</summary>
    OldValue: string;
    NewValue: string;
    /// <summary>Spalten, in denen sich die Änderung zeigt; leer bei Units, Packages und Konfigurationen (gelten für
    /// das Projekt).</summary>
    Columns: TArray<TProjectChangeColumn>;
    /// <summary>„Debug, Win64“, „Release, alle Plattformen“, „alle Konfigurationen“; '' ohne Spalten.</summary>
    Scope: string;
    /// <summary>Die Zeile für den Benutzer.</summary>
    Text: string;
    /// <summary>Liste der Option: Eintrag ergänzt oder entfernt.</summary>
    function IsListChange: Boolean;
    /// <summary>Lässt sich über die Projektoptionen zurücknehmen (Optionen, nicht Units, Konfigurationen oder
    /// einzelne Schlüssel der Versionsinfo).</summary>
    function CanUndo: Boolean;
  end;

  TProjectChangeSet = record
    Changes: TArray<TProjectChange>;
    /// <summary>Unterschiede im Text ohne Wirkung, die nicht erscheinen: umsortierte DCCReference und Zuweisungen,
    /// die keinen wirksamen Wert ändern.</summary>
    Hidden: Integer;
    /// <summary>„3 Änderungen ohne Wirkung ausgeblendet“; '' ohne.</summary>
    function HiddenText: string;
  end;

  TProjectChanges = class
  public
    /// <summary>Unterschiede zwischen AOldText und ANewText der Projektdatei AFileName. EProjectError bei ungültigem
    /// XML in einem der Stände.</summary>
    class function Compare(const AFileName, AOldText, ANewText: string): TProjectChangeSet; static;
    /// <summary>Text der Änderung wie in der Liste (auch nach dem Lesen aus JSON neu zu bilden).</summary>
    class function TextOf(const AChange: TProjectChange): string; static;
    /// <summary>Anzeigename der Option („Suchpfad“, „Bedingtes Symbol“); der Name der Eigenschaft sonst.</summary>
    class function LabelOf(const AOption: string): string; static;
  end;

implementation

uses
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Text.PathKeys,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.Options,
  Atlas.Common.Projects.DprojReader,
  Atlas.Common.Projects.Paths,
  Atlas.Common.Projects.Internals.Xml;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458). Die Formate bekommen immer Bezeichnung, Eintrag, alten und
  /// neuen Wert (%0:s bis %3:s).</summary>
  TProjectChangesText = (EntryAdded, EntryRemoved, ValueSet, ValueChanged, ValueRemoved, UnitAdded, UnitRemoved,
    PackageAdded, PackageRemoved, ConfigAdded, ConfigRemoved, PlatformAdded, PlatformRemoved, WithScope, AllColumns,
    AllPlatforms, AllConfigs, Hidden, HiddenOne, VersionKey, Symbol, SearchPath, IncludePath, ResourcePath, ObjectPath,
    Namespace, UnitAlias, RuntimePackage, MajorVersion, MinorVersion, ReleaseVersion, BuildVersion);

const
  cTexts: array[TProjectChangesText] of TAtlasText = (
    (De: '%0:s `%1:s` ergänzt'; En: '%0:s `%1:s` added'),
    (De: '%0:s `%1:s` entfernt'; En: '%0:s `%1:s` removed'),
    (De: '%0:s gesetzt auf `%3:s`'; En: '%0:s set to `%3:s`'),
    (De: '%0:s: `%2:s` → `%3:s`'; En: '%0:s: `%2:s` → `%3:s`'),
    (De: '%0:s entfernt, war `%2:s`'; En: '%0:s removed, was `%2:s`'),
    (De: 'Unit `%1:s` ins Projekt aufgenommen'; En: 'Unit `%1:s` added to the project'),
    (De: 'Unit `%1:s` aus dem Projekt entfernt'; En: 'Unit `%1:s` removed from the project'),
    (De: 'Package `%1:s` ins Projekt aufgenommen'; En: 'Package `%1:s` added to the project'),
    (De: 'Package `%1:s` aus dem Projekt entfernt'; En: 'Package `%1:s` removed from the project'),
    (De: 'Konfiguration `%1:s` angelegt'; En: 'Configuration `%1:s` created'),
    (De: 'Konfiguration `%1:s` entfernt'; En: 'Configuration `%1:s` removed'),
    (De: 'Plattform `%1:s` ergänzt'; En: 'Platform `%1:s` added'),
    (De: 'Plattform `%1:s` entfernt'; En: 'Platform `%1:s` removed'),
    (De: ' (%s)'; En: ' (%s)'),
    (De: 'alle Konfigurationen und Plattformen'; En: 'all configurations and platforms'),
    (De: 'alle Plattformen'; En: 'all platforms'),
    (De: 'alle Konfigurationen'; En: 'all configurations'),
    (De: '%d Änderungen ohne Wirkung ausgeblendet'; En: '%d changes without effect hidden'),
    (De: '1 Änderung ohne Wirkung ausgeblendet'; En: '1 change without effect hidden'),
    (De: 'Versionsinfo %s'; En: 'Version info %s'),
    (De: 'Bedingtes Symbol'; En: 'Conditional symbol'),
    (De: 'Suchpfad'; En: 'Search path'),
    (De: 'Include-Pfad'; En: 'Include path'),
    (De: 'Ressourcenpfad'; En: 'Resource path'),
    (De: 'Objektpfad'; En: 'Object path'),
    (De: 'Namespace'; En: 'Namespace'),
    (De: 'Unit-Alias'; En: 'Unit alias'),
    (De: 'Laufzeit-Package'; En: 'Runtime package'),
    (De: 'Versionsinfo Hauptversion'; En: 'Version info major version'),
    (De: 'Versionsinfo Nebenversion'; En: 'Version info minor version'),
    (De: 'Versionsinfo Release'; En: 'Version info release'),
    (De: 'Versionsinfo Build'; En: 'Version info build'));

  cKindTexts: array[TProjectChangeKind] of TProjectChangesText = (
    TProjectChangesText.EntryAdded, TProjectChangesText.EntryRemoved, TProjectChangesText.ValueSet,
    TProjectChangesText.ValueChanged, TProjectChangesText.ValueRemoved, TProjectChangesText.UnitAdded,
    TProjectChangesText.UnitRemoved, TProjectChangesText.PackageAdded, TProjectChangesText.PackageRemoved,
    TProjectChangesText.ConfigAdded, TProjectChangesText.ConfigRemoved, TProjectChangesText.PlatformAdded,
    TProjectChangesText.PlatformRemoved);

type
  TLabelEntry = record
    Name: string;
    Text: TProjectChangesText;
  end;

const
  cLabels: array[0..11] of TLabelEntry = (
    (Name: 'DCC_Define'; Text: TProjectChangesText.Symbol),
    (Name: 'DCC_UnitSearchPath'; Text: TProjectChangesText.SearchPath),
    (Name: 'DCC_IncludePath'; Text: TProjectChangesText.IncludePath),
    (Name: 'DCC_ResourcePath'; Text: TProjectChangesText.ResourcePath),
    (Name: 'DCC_ObjPath'; Text: TProjectChangesText.ObjectPath),
    (Name: 'DCC_Namespace'; Text: TProjectChangesText.Namespace),
    (Name: 'DCC_UnitAlias'; Text: TProjectChangesText.UnitAlias),
    (Name: 'DCC_UsePackage'; Text: TProjectChangesText.RuntimePackage),
    (Name: 'VerInfo_MajorVer'; Text: TProjectChangesText.MajorVersion),
    (Name: 'VerInfo_MinorVer'; Text: TProjectChangesText.MinorVersion),
    (Name: 'VerInfo_Release'; Text: TProjectChangesText.ReleaseVersion),
    (Name: 'VerInfo_Build'; Text: TProjectChangesText.BuildVersion));

  cVerInfoKeys = 'VerInfo_Keys';
  /// <summary>Zahlen der Versionsinfo; die IDE schreibt sie beim Speichern in FileVersion und ProductVersion.</summary>
  cVersionNumbers: array[0..3] of string = ('VerInfo_MajorVer', 'VerInfo_MinorVer', 'VerInfo_Release',
    'VerInfo_Build');
  cDerivedKeys: array[0..1] of string = ('FileVersion', 'ProductVersion');

{$SCOPEDENUMS OFF}

type
  /// <summary>Eine Änderung in einer Spalte, noch ohne Gruppierung.</summary>
  TAtom = record
    Kind: TProjectChangeKind;
    Option: string;
    Item: string;
    OldValue: string;
    NewValue: string;
    Column: TProjectChangeColumn;
    /// <summary>Folge einer anderen Änderung (FileVersion nach einer neuen Build-Nummer): zählt als wirksam, erscheint
    /// aber nicht.</summary>
    Derived: Boolean;
  end;

  TColumnData = record
    Column: TProjectChangeColumn;
    Info: TProjectInfo;
  end;

  TNameSet = TDictionary<string, Boolean>;

function UnitFileOf(const AFileName: string): string;
begin
  Result := ExtractFileName(StringReplace(StringReplace(AFileName, '/', PathDelim, [rfReplaceAll]), '\', PathDelim,
    [rfReplaceAll]));
end;

function SameColumn(const ALeft, ARight: TProjectChangeColumn): Boolean;
begin
  Result := SameText(ALeft.Config, ARight.Config) and SameText(ALeft.Platform, ARight.Platform);
end;

function ColumnsOf(const AInfos: TArray<TProjectInfo>): TArray<TColumnData>;
var
  mInfo: TProjectInfo;
  mData: TColumnData;
  mColumn: TProjectOptionColumn;
begin
  Result := nil;
  for mInfo in AInfos do
  begin
    mColumn := TProjectOptions.Column(mInfo);
    mData.Info := mInfo;
    mData.Column.Config := mColumn.Config;
    mData.Column.Platform := mColumn.Platform;
    Result := Result + [mData];
  end;
end;

function PlainColumns(const AData: TArray<TColumnData>): TArray<TProjectChangeColumn>;
var
  mData: TColumnData;
begin
  Result := nil;
  for mData in AData do
  begin
    Result := Result + [mData.Column];
  end;
end;

function FindColumn(const AColumns: TArray<TColumnData>; const AColumn: TProjectChangeColumn;
  out AIndex: Integer): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  AIndex := -1;
  for mIndex := 0 to High(AColumns) do
  begin
    if SameColumn(AColumns[mIndex].Column, AColumn) then
    begin
      AIndex := mIndex;
      Result := True;
      Break;
    end;
  end;
end;

/// <summary>Menge der AItems ohne Beachtung der Groß-/Kleinschreibung.</summary>
function SetOf(const AItems: TArray<string>): TNameSet;
var
  mItem: string;
begin
  Result := TNameSet.Create;
  for mItem in AItems do
  begin
    Result.AddOrSetValue(UpperCase(mItem), True);
  end;
end;

function HasName(const ASet: TNameSet; const AName: string): Boolean;
begin
  Result := ASet.ContainsKey(UpperCase(AName));
end;

procedure AddName(var ANames: TArray<string>; const AName: string);
begin
  if IndexText(AName, ANames) < 0 then
  begin
    ANames := ANames + [AName];
  end;
end;

function ConfigNames(const AColumns: TArray<TProjectChangeColumn>): TArray<string>;
var
  mColumn: TProjectChangeColumn;
begin
  Result := nil;
  for mColumn in AColumns do
  begin
    AddName(Result, mColumn.Config);
  end;
end;

function PlatformsOf(const AColumns: TArray<TProjectChangeColumn>; const AConfig: string): TArray<string>;
var
  mColumn: TProjectChangeColumn;
begin
  Result := nil;
  for mColumn in AColumns do
  begin
    if SameText(mColumn.Config, AConfig) and (mColumn.Platform <> '') then
    begin
      AddName(Result, mColumn.Platform);
    end;
  end;
end;

function SameNames(const ALeft, ARight: TArray<string>): Boolean;
var
  mItem: string;
begin
  Result := Length(ALeft) = Length(ARight);
  if Result then
  begin
    for mItem in ALeft do
    begin
      Result := Result and (IndexText(mItem, ARight) >= 0);
    end;
  end;
end;

/// <summary>Hat jede der AConfigs in ASelected alle Plattformen, die sie in AAll hat?</summary>
function HasAllPlatforms(const AAll, ASelected: TArray<TProjectChangeColumn>; const AConfigs: TArray<string>): Boolean;
var
  mConfig: string;
begin
  Result := True;
  for mConfig in AConfigs do
  begin
    Result := Result and SameNames(PlatformsOf(ASelected, mConfig), PlatformsOf(AAll, mConfig));
  end;
end;

/// <summary>Haben alle AConfigs in ASelected dieselben Plattformen?</summary>
function HaveSamePlatforms(const ASelected: TArray<TProjectChangeColumn>; const AConfigs: TArray<string>): Boolean;
var
  mConfig: string;
begin
  Result := True;
  for mConfig in AConfigs do
  begin
    Result := Result and SameNames(PlatformsOf(ASelected, mConfig), PlatformsOf(ASelected, AConfigs[0]));
  end;
end;

/// <summary>Je Konfiguration „Release, alle Plattformen“ oder „Debug, Win64“, getrennt durch „; “.</summary>
function ConfigParts(const AAll, ASelected: TArray<TProjectChangeColumn>; const AConfigs: TArray<string>): string;
var
  mConfig: string;
  mParts: TArray<string>;
  mPlatforms: TArray<string>;
begin
  mParts := nil;
  for mConfig in AConfigs do
  begin
    mPlatforms := PlatformsOf(ASelected, mConfig);
    if SameNames(mPlatforms, PlatformsOf(AAll, mConfig)) then
    begin
      mParts := mParts + [mConfig + ', ' + cTexts[TProjectChangesText.AllPlatforms].Text];
    end
    else
    begin
      mParts := mParts + [mConfig + ', ' + string.Join(', ', mPlatforms)];
    end;
  end;
  Result := string.Join('; ', mParts);
end;

/// <summary>Geltungsbereich der Spalten ASelected unter allen Spalten AAll in Worten.</summary>
function ScopeOf(const AAll, ASelected: TArray<TProjectChangeColumn>): string;
var
  mConfigs, mAllConfigs: TArray<string>;
begin
  Result := '';
  if Length(ASelected) = 0 then
  begin
    Exit;
  end;
  mConfigs := ConfigNames(ASelected);
  mAllConfigs := ConfigNames(AAll);
  if HasAllPlatforms(AAll, ASelected, mConfigs) then
  begin
    if Length(mConfigs) = Length(mAllConfigs) then
    begin
      Result := cTexts[TProjectChangesText.AllColumns].Text;
    end
    else if Length(PlatformsOf(AAll, mConfigs[0])) <= 1 then
    begin
      // Mit höchstens einer Plattform in der Datei gibt es nichts, was „alle“ hieße.
      Result := string.Join(', ', mConfigs);
    end
    else
    begin
      Result := string.Join(', ', mConfigs) + ', ' + cTexts[TProjectChangesText.AllPlatforms].Text;
    end;
  end
  else if (Length(mConfigs) = Length(mAllConfigs)) and (Length(mAllConfigs) > 1) and
    HaveSamePlatforms(ASelected, mConfigs) then
  begin
    Result := cTexts[TProjectChangesText.AllConfigs].Text + ', ' + string.Join(', ', PlatformsOf(ASelected, mConfigs[0]));
  end
  else
  begin
    Result := ConfigParts(AAll, ASelected, mConfigs);
  end;
end;

{ Atome }

/// <summary>AColumn mit der Ebene, auf der AOrigin (Herkunft einer Zelle) die Option setzt.</summary>
function ColumnAt(const AColumn: TProjectChangeColumn; const AOrigin: string): TProjectChangeColumn;
var
  mIsBase: Boolean;
  mConfig, mPlatform: string;
begin
  Result := AColumn;
  Result.Site := Default(TProjectChangeSite);
  if TDprojReader.ParseOrigin(AOrigin, mIsBase, mConfig, mPlatform) and (mIsBase or (mConfig <> '')) then
  begin
    Result.Site.Known := True;
    Result.Site.IsBase := mIsBase;
    Result.Site.Config := mConfig;
    Result.Site.Platform := mPlatform;
  end;
end;

procedure AddAtom(var AAtoms: TArray<TAtom>; AKind: TProjectChangeKind; const AOption, AItem, AOld, ANew: string;
  const AColumn: TProjectChangeColumn);
var
  mAtom: TAtom;
begin
  mAtom := Default(TAtom);
  mAtom.Kind := AKind;
  mAtom.Option := AOption;
  mAtom.Item := AItem;
  mAtom.OldValue := AOld;
  mAtom.NewValue := ANew;
  mAtom.Column := AColumn;
  AAtoms := AAtoms + [mAtom];
end;

procedure CompareList(var AAtoms: TArray<TAtom>; const AOption: string; const AOld, ANew: TProjectOptionCell;
  const AColumn: TProjectChangeColumn);
var
  mOldItems, mNewItems: TArray<string>;
  mOldSet, mNewSet: TNameSet;
  mItem: string;
begin
  mOldItems := TProjectPaths.SplitList(AOld.Value);
  mNewItems := TProjectPaths.SplitList(ANew.Value);
  mOldSet := SetOf(mOldItems);
  mNewSet := SetOf(mNewItems);
  try
    for mItem in mNewItems do
    begin
      if not HasName(mOldSet, mItem) then
      begin
        AddAtom(AAtoms, TProjectChangeKind.EntryAdded, AOption, mItem, '', '', ColumnAt(AColumn, ANew.Origin));
      end;
    end;
    for mItem in mOldItems do
    begin
      if not HasName(mNewSet, mItem) then
      begin
        AddAtom(AAtoms, TProjectChangeKind.EntryRemoved, AOption, mItem, '', '', ColumnAt(AColumn, AOld.Origin));
      end;
    end;
  finally
    mNewSet.Free;
    mOldSet.Free;
  end;
end;

procedure CompareValue(var AAtoms: TArray<TAtom>; const AOption, AItem: string; const AOld, ANew: TProjectOptionCell;
  const AColumn: TProjectChangeColumn);
begin
  if AOld.Present and ANew.Present and not SameText(AOld.Value, ANew.Value) then
  begin
    AddAtom(AAtoms, TProjectChangeKind.ValueChanged, AOption, AItem, AOld.Value, ANew.Value,
      ColumnAt(AColumn, ANew.Origin));
  end
  else if not AOld.Present and ANew.Present then
  begin
    AddAtom(AAtoms, TProjectChangeKind.ValueSet, AOption, AItem, '', ANew.Value, ColumnAt(AColumn, ANew.Origin));
  end
  else if AOld.Present and not ANew.Present then
  begin
    AddAtom(AAtoms, TProjectChangeKind.ValueRemoved, AOption, AItem, AOld.Value, '', ColumnAt(AColumn, AOld.Origin));
  end;
end;

/// <summary>Wert des Schlüssels AKey in „Schlüssel=Wert;…“; ob er vorkommt, steht in AFound.</summary>
function KeyValue(const AEntries: TArray<string>; const AKey: string; out AFound: Boolean): string;
var
  mEntry: string;
  mPos: Integer;
begin
  Result := '';
  AFound := False;
  for mEntry in AEntries do
  begin
    mPos := Pos('=', mEntry);
    if (mPos > 0) and SameText(Copy(mEntry, 1, mPos - 1), AKey) then
    begin
      Result := Copy(mEntry, mPos + 1, MaxInt);
      AFound := True;
      Break;
    end;
  end;
end;

function KeysOf(const AEntries: TArray<string>): TArray<string>;
var
  mEntry: string;
  mPos: Integer;
begin
  Result := nil;
  for mEntry in AEntries do
  begin
    mPos := Pos('=', mEntry);
    if mPos > 1 then
    begin
      AddName(Result, Copy(mEntry, 1, mPos - 1));
    end;
  end;
end;

/// <summary>VerInfo_Keys je Schlüssel: Eine neue Build-Nummer ändert FileVersion und ProductVersion mit; sie sind
/// Folge (ADerived), nicht eigene Änderungen.</summary>
procedure CompareKeys(var AAtoms: TArray<TAtom>; const AOld, ANew: TProjectOptionCell; ADerived: Boolean;
  const AColumn: TProjectChangeColumn);
var
  mOldEntries, mNewEntries, mKeys: TArray<string>;
  mKey: string;
  mOldCell, mNewCell: TProjectOptionCell;
  mFirst, mLast: Integer;
begin
  mOldEntries := TProjectPaths.SplitList(AOld.Value);
  mNewEntries := TProjectPaths.SplitList(ANew.Value);
  mKeys := KeysOf(mOldEntries);
  for mKey in KeysOf(mNewEntries) do
  begin
    AddName(mKeys, mKey);
  end;
  for mKey in mKeys do
  begin
    mOldCell := Default(TProjectOptionCell);
    mNewCell := Default(TProjectOptionCell);
    mOldCell.Origin := AOld.Origin;
    mNewCell.Origin := ANew.Origin;
    mOldCell.Value := KeyValue(mOldEntries, mKey, mOldCell.Present);
    mNewCell.Value := KeyValue(mNewEntries, mKey, mNewCell.Present);
    mFirst := Length(AAtoms);
    CompareValue(AAtoms, cVerInfoKeys, mKey, mOldCell, mNewCell, AColumn);
    for mLast := mFirst to High(AAtoms) do
    begin
      AAtoms[mLast].Derived := ADerived and (IndexText(mKey, cDerivedKeys) >= 0);
    end;
  end;
end;

/// <summary>Hat sich eine der Zahlen der Versionsinfo zwischen AOld und ANew geändert?</summary>
function VersionNumbersChanged(const AOld, ANew: TProjectInfo): Boolean;
var
  mName: string;
  mOldCell, mNewCell: TProjectOptionCell;
begin
  Result := False;
  for mName in cVersionNumbers do
  begin
    mOldCell := TProjectOptions.Cell(AOld, mName);
    mNewCell := TProjectOptions.Cell(ANew, mName);
    Result := Result or (mOldCell.Present <> mNewCell.Present) or not SameText(mOldCell.Value, mNewCell.Value);
  end;
end;

/// <summary>Optionen in Spalte AOld gegen ANew: für jede Option die Atome der Änderung.</summary>
procedure CompareColumn(var AAtoms: TArray<TAtom>; const AOptions: TArray<string>; const AOld, ANew: TProjectInfo;
  const AColumn: TProjectChangeColumn);
var
  mOption: string;
  mOldCell, mNewCell: TProjectOptionCell;
  mDerived: Boolean;
begin
  mDerived := VersionNumbersChanged(AOld, ANew);
  for mOption in AOptions do
  begin
    mOldCell := TProjectOptions.Cell(AOld, mOption);
    mNewCell := TProjectOptions.Cell(ANew, mOption);
    if SameText(mOption, cVerInfoKeys) then
    begin
      CompareKeys(AAtoms, mOldCell, mNewCell, mDerived, AColumn);
    end
    else if TProjectOptions.IsList(mOption) then
    begin
      CompareList(AAtoms, mOption, mOldCell, mNewCell, AColumn);
    end
    else
    begin
      CompareValue(AAtoms, mOption, '', mOldCell, mNewCell, AColumn);
    end;
  end;
end;

/// <summary>Spalten, die in beiden Ständen vorkommen, werden verglichen; ACommon sind die Spalten des neuen
/// Stands.</summary>
procedure CompareColumns(var AAtoms: TArray<TAtom>; const AOptions: TArray<string>; const AOld, ANew: TArray<TColumnData>);
var
  mData: TColumnData;
  mIndex: Integer;
begin
  for mData in ANew do
  begin
    if FindColumn(AOld, mData.Column, mIndex) then
    begin
      CompareColumn(AAtoms, AOptions, AOld[mIndex].Info, mData.Info, mData.Column);
    end;
  end;
end;

/// <summary>Namen der Optionen aus beiden Ständen, ohne Doppelte (Groß-/Kleinschreibung gleich).</summary>
function UnionNames(const ALeft, ARight: TArray<string>): TArray<string>;
var
  mName: string;
  mAll: TArray<string>;
  mSeen: TNameSet;
begin
  Result := nil;
  mAll := ALeft + ARight;
  mSeen := TNameSet.Create;
  try
    for mName in mAll do
    begin
      if not mSeen.ContainsKey(UpperCase(mName)) then
      begin
        mSeen.Add(UpperCase(mName), True);
        Result := Result + [mName];
      end;
    end;
  finally
    mSeen.Free;
  end;
end;

{ Units und Packages }

function UnitKeys(const AUnits: TArray<TProjectUnit>): TArray<string>;
var
  mUnit: TProjectUnit;
begin
  Result := nil;
  for mUnit in AUnits do
  begin
    Result := Result + [TPathKeys.KeyOf(mUnit.FileName)];
  end;
end;

/// <summary>Wie viele der gemeinsamen Einträge stehen nach der Umsortierung anders: gemeinsame Einträge minus die
/// längste Folge, die in beiden Ständen in derselben Reihenfolge steht.</summary>
function MovedCount(const AOld, ANew: TArray<string>): Integer;
var
  mPositions: TDictionary<string, Integer>;
  mTails: TArray<Integer>;
  mItem: string;
  mIndex, mPos, mLow, mHigh, mMid, mCommon: Integer;
begin
  mPositions := TDictionary<string, Integer>.Create;
  try
    for mIndex := 0 to High(ANew) do
    begin
      mPositions.AddOrSetValue(ANew[mIndex], mIndex);
    end;
    // Stellung jedes gemeinsamen Eintrags der alten Folge in der neuen, dann die längste wachsende Teilfolge.
    mTails := nil;
    mCommon := 0;
    for mItem in AOld do
    begin
      if not mPositions.TryGetValue(mItem, mPos) then
      begin
        Continue;
      end;
      Inc(mCommon);
      mLow := 0;
      mHigh := Length(mTails);
      while mLow < mHigh do
      begin
        mMid := (mLow + mHigh) div 2;
        if mTails[mMid] < mPos then
        begin
          mLow := mMid + 1;
        end
        else
        begin
          mHigh := mMid;
        end;
      end;
      if mLow = Length(mTails) then
      begin
        mTails := mTails + [mPos];
      end
      else
      begin
        mTails[mLow] := mPos;
      end;
    end;
    Result := mCommon - Length(mTails);
  finally
    mPositions.Free;
  end;
end;

procedure AddUnitChanges(var AChanges: TArray<TProjectChange>; const AUnits: TArray<TProjectUnit>;
  const AOtherKeys: TNameSet; AKind: TProjectChangeKind);
var
  mUnit: TProjectUnit;
  mChange: TProjectChange;
begin
  for mUnit in AUnits do
  begin
    if not HasName(AOtherKeys, TPathKeys.KeyOf(mUnit.FileName)) then
    begin
      mChange := Default(TProjectChange);
      mChange.Kind := AKind;
      mChange.Item := UnitFileOf(mUnit.FileName);
      if AKind in [TProjectChangeKind.PackageAdded, TProjectChangeKind.PackageRemoved] then
      begin
        mChange.Item := ChangeFileExt(mChange.Item, '');
      end;
      AChanges := AChanges + [mChange];
    end;
  end;
end;

/// <summary>Units (oder Packages) in AOld und ANew: aufgenommene und entfernte; die Zahl der umsortierten kommt zu
/// AHidden.</summary>
procedure CompareUnits(var AChanges: TArray<TProjectChange>; var AHidden: Integer; const AOld, ANew: TArray<TProjectUnit>;
  AAdded, ARemoved: TProjectChangeKind);
var
  mOldSet, mNewSet: TNameSet;
begin
  mOldSet := SetOf(UnitKeys(AOld));
  mNewSet := SetOf(UnitKeys(ANew));
  try
    AddUnitChanges(AChanges, ANew, mOldSet, AAdded);
    AddUnitChanges(AChanges, AOld, mNewSet, ARemoved);
  finally
    mNewSet.Free;
    mOldSet.Free;
  end;
  Inc(AHidden, MovedCount(UnitKeys(AOld), UnitKeys(ANew)));
end;

{ Konfigurationen und Plattformen }

/// <summary>Spalten von ATo, die AFrom nicht kennt: eine Zeile je neuer Konfiguration, je neuer Plattform in
/// bestehenden Konfigurationen eine Zeile mit den Konfigurationen als Geltungsbereich.</summary>
procedure AddTargetChanges(var AChanges: TArray<TProjectChange>; const AFrom, ATo: TArray<TColumnData>;
  AConfigKind, APlatformKind: TProjectChangeKind);
var
  mKnown, mAdded: TArray<string>;
  mPlatforms: TArray<TProjectChange>;
  mData: TColumnData;
  mIndex: Integer;
  mChange: TProjectChange;
begin
  mKnown := ConfigNames(PlainColumns(AFrom));
  mAdded := nil;
  mPlatforms := nil;
  for mData in ATo do
  begin
    if FindColumn(AFrom, mData.Column, mIndex) then
    begin
      Continue;
    end;
    if IndexText(mData.Column.Config, mKnown) < 0 then
    begin
      AddName(mAdded, mData.Column.Config);
    end
    else if mData.Column.Platform <> '' then
    begin
      mIndex := 0;
      while (mIndex < Length(mPlatforms)) and not SameText(mPlatforms[mIndex].Item, mData.Column.Platform) do
      begin
        Inc(mIndex);
      end;
      if mIndex = Length(mPlatforms) then
      begin
        mChange := Default(TProjectChange);
        mChange.Kind := APlatformKind;
        mChange.Item := mData.Column.Platform;
        mPlatforms := mPlatforms + [mChange];
      end;
      mPlatforms[mIndex].Scope := IfThen(mPlatforms[mIndex].Scope = '', mData.Column.Config,
        mPlatforms[mIndex].Scope + ', ' + mData.Column.Config);
    end;
  end;
  for mIndex := 0 to High(mAdded) do
  begin
    mChange := Default(TProjectChange);
    mChange.Kind := AConfigKind;
    mChange.Item := mAdded[mIndex];
    AChanges := AChanges + [mChange];
  end;
  AChanges := AChanges + mPlatforms;
end;

{ Zuweisungen im Text }

/// <summary>Zuweisungen der PropertyGroups als „Bedingung|NAME|Bedingung“ mit ihrem Wert (später gewinnt).</summary>
function Assignments(const AText: string): TDictionary<string, string>;
var
  mRoot, mGroup, mItem: TXmlElement;
  mIndex, mChild: Integer;
begin
  Result := TDictionary<string, string>.Create;
  mRoot := TXmlReader.Parse(AText);
  try
    for mIndex := 0 to mRoot.ChildCount - 1 do
    begin
      mGroup := mRoot[mIndex];
      if mGroup.Name <> 'PropertyGroup' then
      begin
        Continue;
      end;
      for mChild := 0 to mGroup.ChildCount - 1 do
      begin
        mItem := mGroup[mChild];
        Result.AddOrSetValue(mGroup.Attribute('Condition') + '|' + UpperCase(mItem.Name) + '|' +
          mItem.Attribute('Condition'), Trim(mItem.Text));
      end;
    end;
  finally
    mRoot.Free;
  end;
end;

/// <summary>Name der Eigenschaft aus „Bedingung|NAME|Bedingung“.</summary>
function NameOfAssignment(const AKey: string): string;
var
  mParts: TArray<string>;
begin
  mParts := AKey.Split(['|']);
  Result := '';
  if Length(mParts) > 1 then
  begin
    Result := mParts[1];
  end;
end;

/// <summary>Schlüssel der Zuweisungen, die sich zwischen AOld und ANew ändern (neu, anders oder weg).</summary>
function ChangedAssignments(const AOld, ANew: TDictionary<string, string>): TArray<string>;
var
  mPair: TPair<string, string>;
  mValue: string;
begin
  Result := nil;
  for mPair in ANew do
  begin
    if not AOld.TryGetValue(mPair.Key, mValue) or (mValue <> mPair.Value) then
    begin
      Result := Result + [mPair.Key];
    end;
  end;
  for mPair in AOld do
  begin
    if not ANew.ContainsKey(mPair.Key) then
    begin
      Result := Result + [mPair.Key];
    end;
  end;
end;

/// <summary>Zahl der geänderten Zuweisungen, deren Option in keiner wirksamen Änderung (AEffective) vorkommt.</summary>
function IneffectiveAssignments(const AOldText, ANewText: string; const AEffective: TNameSet): Integer;
var
  mOld, mNew: TDictionary<string, string>;
  mKey, mName: string;
begin
  Result := 0;
  mOld := Assignments(AOldText);
  mNew := Assignments(ANewText);
  try
    for mKey in ChangedAssignments(mOld, mNew) do
    begin
      mName := NameOfAssignment(mKey);
      if TProjectOptions.IsOption(mName) and not HasName(AEffective, mName) then
      begin
        Inc(Result);
      end;
    end;
  finally
    mNew.Free;
    mOld.Free;
  end;
end;

{ Gruppieren }

function AtomKey(const AAtom: TAtom): string;
begin
  Result := IntToStr(Ord(AAtom.Kind)) + '|' + UpperCase(AAtom.Option) + '|' + UpperCase(AAtom.Item) + '|' +
    AAtom.OldValue + '|' + AAtom.NewValue;
end;

/// <summary>Namen der Optionen aller Atome, auch der abgeleiteten.</summary>
function EffectiveNames(const AAtoms: TArray<TAtom>): TNameSet;
var
  mAtom: TAtom;
begin
  Result := TNameSet.Create;
  for mAtom in AAtoms do
  begin
    Result.AddOrSetValue(UpperCase(mAtom.Option), True);
  end;
end;

/// <summary>Gleiche Atome (bis auf die Spalte) zu einer Änderung mit allen ihren Spalten; abgeleitete entfallen.</summary>
function Grouped(const AAtoms: TArray<TAtom>; const AAll: TArray<TProjectChangeColumn>): TArray<TProjectChange>;
var
  mIndexes: TDictionary<string, Integer>;
  mAtom: TAtom;
  mKey: string;
  mIndex: Integer;
  mChange: TProjectChange;
begin
  Result := nil;
  mIndexes := TDictionary<string, Integer>.Create;
  try
    for mAtom in AAtoms do
    begin
      if mAtom.Derived then
      begin
        Continue;
      end;
      mKey := AtomKey(mAtom);
      if not mIndexes.TryGetValue(mKey, mIndex) then
      begin
        mChange := Default(TProjectChange);
        mChange.Kind := mAtom.Kind;
        mChange.Option := mAtom.Option;
        mChange.Item := mAtom.Item;
        mChange.OldValue := mAtom.OldValue;
        mChange.NewValue := mAtom.NewValue;
        mIndex := Length(Result);
        mIndexes.Add(mKey, mIndex);
        Result := Result + [mChange];
      end;
      Result[mIndex].Columns := Result[mIndex].Columns + [mAtom.Column];
    end;
  finally
    mIndexes.Free;
  end;
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex].Scope := ScopeOf(AAll, Result[mIndex].Columns);
  end;
end;

{ TProjectChange }

function TProjectChange.IsListChange: Boolean;
begin
  Result := Kind in [TProjectChangeKind.EntryAdded, TProjectChangeKind.EntryRemoved];
end;

function TProjectChange.CanUndo: Boolean;
begin
  Result := (Option <> '') and (IsListChange or (Item = ''));
end;

{ TProjectChangeSet }

function TProjectChangeSet.HiddenText: string;
begin
  Result := '';
  if Hidden = 1 then
  begin
    Result := cTexts[TProjectChangesText.HiddenOne].Text;
  end
  else if Hidden > 1 then
  begin
    Result := cTexts[TProjectChangesText.Hidden].Fmt([Hidden]);
  end;
end;

{ TProjectChanges }

class function TProjectChanges.LabelOf(const AOption: string): string;
var
  mEntry: TLabelEntry;
begin
  Result := AOption;
  for mEntry in cLabels do
  begin
    if SameText(mEntry.Name, AOption) then
    begin
      Result := cTexts[mEntry.Text].Text;
      Break;
    end;
  end;
end;

class function TProjectChanges.TextOf(const AChange: TProjectChange): string;
var
  mLabel: string;
begin
  mLabel := LabelOf(AChange.Option);
  if SameText(AChange.Option, cVerInfoKeys) then
  begin
    mLabel := cTexts[TProjectChangesText.VersionKey].Fmt([AChange.Item]);
  end;
  Result := cTexts[cKindTexts[AChange.Kind]].Fmt([mLabel, AChange.Item, AChange.OldValue, AChange.NewValue]);
  if AChange.Scope <> '' then
  begin
    Result := Result + cTexts[TProjectChangesText.WithScope].Fmt([AChange.Scope]);
  end;
end;

class function TProjectChanges.Compare(const AFileName, AOldText, ANewText: string): TProjectChangeSet;
var
  mOldInfos, mNewInfos: TArray<TProjectInfo>;
  mOld, mNew: TArray<TColumnData>;
  mAtoms: TArray<TAtom>;
  mEffective: TNameSet;
  mTargets, mIndex: Integer;
begin
  Result := Default(TProjectChangeSet);
  mOldInfos := TProjectOptions.ReadAll(AFileName, AOldText, False);
  mNewInfos := TProjectOptions.ReadAll(AFileName, ANewText, False);
  mOld := ColumnsOf(mOldInfos);
  mNew := ColumnsOf(mNewInfos);
  mAtoms := nil;
  CompareColumns(mAtoms, UnionNames(TProjectOptions.OptionNames(mOldInfos), TProjectOptions.OptionNames(mNewInfos)),
    mOld, mNew);
  Result.Changes := Grouped(mAtoms, PlainColumns(mNew));
  CompareUnits(Result.Changes, Result.Hidden, mOldInfos[0].Units, mNewInfos[0].Units, TProjectChangeKind.UnitAdded,
    TProjectChangeKind.UnitRemoved);
  CompareUnits(Result.Changes, Result.Hidden, mOldInfos[0].PackageReferences, mNewInfos[0].PackageReferences,
    TProjectChangeKind.PackageAdded, TProjectChangeKind.PackageRemoved);
  mTargets := Length(Result.Changes);
  AddTargetChanges(Result.Changes, mOld, mNew, TProjectChangeKind.ConfigAdded, TProjectChangeKind.PlatformAdded);
  AddTargetChanges(Result.Changes, mNew, mOld, TProjectChangeKind.ConfigRemoved, TProjectChangeKind.PlatformRemoved);
  // Eine neue oder entfernte Konfiguration bringt eigene Zuweisungen mit: dann gibt es nichts Verlässliches zu zählen.
  if Length(Result.Changes) = mTargets then
  begin
    mEffective := EffectiveNames(mAtoms);
    try
      Inc(Result.Hidden, IneffectiveAssignments(AOldText, ANewText, mEffective));
    finally
      mEffective.Free;
    end;
  end;
  for mIndex := 0 to High(Result.Changes) do
  begin
    Result.Changes[mIndex].Text := TextOf(Result.Changes[mIndex]);
  end;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Projects.Changes', cTexts);

end.
