/// <summary>Fingerabdruck eines Builds (#569) aus Inhalten und Optionen und Vergleich mit dem heutigen Stand,
/// unabhängig von Zeitstempeln.</summary>
/// <remarks>
/// Fingerabdruck eines Builds (#569): Was beim letzten erfolgreichen Build galt (Inhalt aller Units und Include-
/// Dateien, bedingte Symbole, codewirksame Schalter, Suchpfade, Ausgabeordner, Compilerversion) und der Vergleich mit
/// dem heutigen Stand. Der Make der IDE vergleicht nur Zeitstempel; nach einem Branch-Wechsel, einem Zurücksetzen oder
/// geänderten Projektoptionen übersetzt er zu wenig. Der Vergleich beruht auf dem Inhalt, nicht auf Zeitstempeln, und
/// geht ohne Versionsverwaltung. Aus den Unterschieden folgt, was neu zu übersetzen ist: Änderte sich eine
/// Projektoption, der Compiler oder ein Suchpfad, das ganze Projekt; sonst die geänderten Units, die Units, die eine
/// geänderte Include-Datei einbinden, und alle Units, die davon abhängen. Reine Funktionen ohne Dateizugriff (die
/// Hashes kommen vom Aufrufer), damit alles ohne IDE testbar ist.</remarks>
unit Atlas.Common.Projects.BuildFingerprint;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Projects.Contract;

type
{$SCOPEDENUMS ON}
  TFingerprintChangeKind = (Compiler, Defines, SearchPaths, Setting, FileChanged, FileAdded, FileRemoved);
  /// <summary>Wie viel neu zu übersetzen ist.</summary>
  TFingerprintScope = (None, Units, All);
{$SCOPEDENUMS OFF}

  /// <summary>Eine Datei des Builds: Unit oder Include-Datei.</summary>
  TFingerprintFile = record
    Path: string;
    /// <summary>Hash des Inhalts; '' = fehlt.</summary>
    Hash: string;
    /// <summary>Name der Unit; '' bei einer Include-Datei.</summary>
    UnitName: string;
    /// <summary>Include-Datei: Namen der Units, die sie einbinden.</summary>
    UsedBy: TArray<string>;
  end;

  TBuildFingerprint = record
    Compiler: string;
    /// <summary>Bedingte Symbole, sortiert.</summary>
    Defines: TArray<string>;
    /// <summary>Suchpfade in ihrer Reihenfolge.</summary>
    SearchPaths: TArray<string>;
    /// <summary>Codewirksame Schalter, Namensräume und Ausgabeordner als Name=Wert, nach Name sortiert.</summary>
    Settings: TArray<TPair<string, string>>;
    /// <summary>Nach Pfad sortiert.</summary>
    Files: TArray<TFingerprintFile>;
    /// <summary>Gibt es diesen Stand überhaupt (False = noch nie gespeichert)?</summary>
    function Known: Boolean;
  end;

  TFingerprintChange = record
    Kind: TFingerprintChangeKind;
    /// <summary>Name der Option, des Symbols, der Datei bzw. Unit.</summary>
    Name: string;
    /// <summary>Alter und neuer Wert, wo es einen gibt (Option, Compiler); sonst leer.</summary>
    Before: string;
    After: string;
  end;

  /// <summary>Alle Units, die AUnit (über alle Ebenen) verwenden; leer, wenn unbekannt.</summary>
  TFingerprintDependents = reference to function(const AUnit: string): TArray<string>;

  /// <summary>Übersetzt der Make der IDE die geänderte oder neue Datei AChange.Name ohnehin neu (Quelltext neuer als
  /// die .dcu jeder Unit, zu der sie gehört, oder keine .dcu)? Nur dann True; im Zweifel False.</summary>
  TFingerprintMakeSees = reference to function(const AChange: TFingerprintChange): Boolean;

  TFingerprintPlan = record
    Scope: TFingerprintScope;
    Changes: TArray<TFingerprintChange>;
    /// <summary>Scope Units: Namen der Units, deren .dcu zu löschen ist, je Name einmal, sortiert.</summary>
    Units: TArray<string>;
  end;

  TBuildFingerprints = class
  public const
    /// <summary>Optionen, die den erzeugten Code oder die Übersetzung ändern.</summary>
    cSwitches: array[0..9] of string = ('DCC_Optimize', 'DCC_RangeChecking', 'DCC_IntegerOverflowCheck',
      'DCC_GenerateStackFrames', 'DCC_Assertions', 'DCC_DebugInformation', 'DCC_Alignment', 'DCC_MinimumEnumSize',
      'DCC_WriteableConstants', 'DCC_ImportedDataReferences');
    cNamespaceKey = 'DCC_Namespace';
    cDcuOutputKey = 'DCC_DcuOutput';
  public
    /// <summary>Kopf des Fingerabdrucks aus den Optionen einer Kombination (ohne Dateien); ACompiler = Version des
    /// Compilers, z. B. "37.0".</summary>
    class function Header(const AInfo: TProjectInfo; const ACompiler: string): TBuildFingerprint; static;
    /// <summary>Verändert ABefore nicht; leer bei gleichem Stand. Zuerst die Unterschiede im Kopf, dann je Datei
    /// geändert, neu oder entfernt (nach Pfad).</summary>
    class function Compare(const ABefore, AAfter: TBuildFingerprint): TArray<TFingerprintChange>; static;
    /// <summary>Was neu zu übersetzen ist; ohne gespeicherten Stand (not ABefore.Known) nichts.</summary>
    class function Plan(const ABefore, AAfter: TBuildFingerprint; const ADependents: TFingerprintDependents):
      TFingerprintPlan; static;
    /// <summary>Wie Plan, aber ohne geänderte und neue Dateien, die der Make ohnehin übersetzt (AMakeSees; nil = alle
    /// zählen). Eine gewöhnlich bearbeitete und gespeicherte Unit ist neuer als ihre .dcu und kein Grund für einen
    /// Neubau; nur Inhalt, den der Make am Zeitstempel nicht erkennt, zählt.</summary>
    class function PlanFor(const ABefore, AAfter: TBuildFingerprint; const ADependents: TFingerprintDependents;
      const AMakeSees: TFingerprintMakeSees): TFingerprintPlan; static;
    /// <summary>Fingerabdruck als JSON-Text mit Formatnummer, Compiler, Symbolen, Suchpfaden, Einstellungen und
    /// Dateien; Gegenstück zu FromJson.</summary>
    class function ToJson(const AFingerprint: TBuildFingerprint): string; static;
    /// <summary>False bei leerem, unlesbarem oder fremdem Text (AFingerprint dann leer).</summary>
    class function FromJson(const AText: string; out AFingerprint: TBuildFingerprint): Boolean; static;
  end;

implementation

uses
  System.Classes,
  System.JSON,
  System.Generics.Defaults,
  Atlas.Text.Arrays,
  Atlas.Text.Json,
  Atlas.Text.PathKeys,
  Atlas.Common.Projects.Paths;

const
  cFormat = 1;

type
  TFileMap = TDictionary<string, TFingerprintFile>;

function SortedCopy(const AValues: TArray<string>): TArray<string>;
var
  mList: TList<string>;
begin
  mList := TList<string>.Create;
  try
    mList.AddRange(AValues);
    mList.Sort;
    Result := mList.ToArray;
  finally
    mList.Free;
  end;
end;

function Normalized(const AValue: string): string;
begin
  Result := Trim(AValue);
end;

function Joined(const AValues: TArray<string>): string;
begin
  Result := string.Join(';', AValues);
end;

function FileMap(const AFiles: TArray<TFingerprintFile>): TFileMap;
var
  mFile: TFingerprintFile;
begin
  Result := TFileMap.Create;
  for mFile in AFiles do
  begin
    Result.AddOrSetValue(TPathKeys.KeyOf(mFile.Path), mFile);
  end;
end;

function Change(AKind: TFingerprintChangeKind; const AName, ABefore, AAfter: string): TFingerprintChange;
begin
  Result.Kind := AKind;
  Result.Name := AName;
  Result.Before := ABefore;
  Result.After := AAfter;
end;

procedure CompareHeader(const ABefore, AAfter: TBuildFingerprint; var AChanges: TArray<TFingerprintChange>);
var
  mName: string;
  mA, mB: TPair<string, string>;
  mIndex: Integer;
begin
  if not SameText(ABefore.Compiler, AAfter.Compiler) then
  begin
    AChanges := AChanges + [Change(TFingerprintChangeKind.Compiler, '', ABefore.Compiler, AAfter.Compiler)];
  end;
  for mName in TTextArrays.WithoutTexts(AAfter.Defines, ABefore.Defines) do
  begin
    AChanges := AChanges + [Change(TFingerprintChangeKind.Defines, mName, '', mName)];
  end;
  for mName in TTextArrays.WithoutTexts(ABefore.Defines, AAfter.Defines) do
  begin
    AChanges := AChanges + [Change(TFingerprintChangeKind.Defines, mName, mName, '')];
  end;
  if Joined(ABefore.SearchPaths) <> Joined(AAfter.SearchPaths) then
  begin
    AChanges := AChanges + [Change(TFingerprintChangeKind.SearchPaths, '', Joined(ABefore.SearchPaths),
      Joined(AAfter.SearchPaths))];
  end;
  for mIndex := 0 to High(AAfter.Settings) do
  begin
    mB := AAfter.Settings[mIndex];
    mA := TPair<string, string>.Create(mB.Key, '');
    if (mIndex <= High(ABefore.Settings)) and SameText(ABefore.Settings[mIndex].Key, mB.Key) then
    begin
      mA := ABefore.Settings[mIndex];
    end;
    if mA.Value <> mB.Value then
    begin
      AChanges := AChanges + [Change(TFingerprintChangeKind.Setting, mB.Key, mA.Value, mB.Value)];
    end;
  end;
end;

procedure CompareFiles(const ABefore, AAfter: TBuildFingerprint; var AChanges: TArray<TFingerprintChange>);
var
  mOld, mNew: TFileMap;
  mFile, mOther: TFingerprintFile;
begin
  mOld := FileMap(ABefore.Files);
  mNew := FileMap(AAfter.Files);
  try
    for mFile in AAfter.Files do
    begin
      if not mOld.TryGetValue(TPathKeys.KeyOf(mFile.Path), mOther) then
      begin
        AChanges := AChanges + [Change(TFingerprintChangeKind.FileAdded, mFile.Path, '', mFile.Hash)];
      end
      else if mOther.Hash <> mFile.Hash then
      begin
        AChanges := AChanges + [Change(TFingerprintChangeKind.FileChanged, mFile.Path, mOther.Hash, mFile.Hash)];
      end;
    end;
    for mFile in ABefore.Files do
    begin
      if not mNew.ContainsKey(TPathKeys.KeyOf(mFile.Path)) then
      begin
        AChanges := AChanges + [Change(TFingerprintChangeKind.FileRemoved, mFile.Path, mFile.Hash, '')];
      end;
    end;
  finally
    mNew.Free;
    mOld.Free;
  end;
end;

procedure AddName(var ANames: TArray<string>; const AName: string);
var
  mKnown: string;
begin
  if AName = '' then
  begin
    Exit;
  end;
  for mKnown in ANames do
  begin
    if SameText(mKnown, AName) then
    begin
      Exit;
    end;
  end;
  ANames := ANames + [AName];
end;

/// <summary>Units, die zu AFile gehören: die Unit selbst oder die Units, die die Include-Datei einbinden.</summary>
function OwnersOf(const AFile: TFingerprintFile): TArray<string>;
begin
  if AFile.UnitName <> '' then
  begin
    Result := [AFile.UnitName];
  end
  else
  begin
    Result := AFile.UsedBy;
  end;
end;

function FileOf(const AFiles: TArray<TFingerprintFile>; const APath: string; out AFile: TFingerprintFile): Boolean;
var
  mFile: TFingerprintFile;
begin
  for mFile in AFiles do
  begin
    if TPathKeys.Same(mFile.Path, APath) then
    begin
      AFile := mFile;
      Exit(True);
    end;
  end;
  AFile := Default(TFingerprintFile);
  Result := False;
end;

function AffectedUnits(const ABefore, AAfter: TBuildFingerprint; const AChanges: TArray<TFingerprintChange>;
  const ADependents: TFingerprintDependents): TArray<string>;
var
  mChange: TFingerprintChange;
  mFile: TFingerprintFile;
  mOwner, mDependent: string;
  mDirect: TArray<string>;
begin
  mDirect := nil;
  for mChange in AChanges do
  begin
    if mChange.Kind in [TFingerprintChangeKind.FileChanged, TFingerprintChangeKind.FileAdded] then
    begin
      if FileOf(AAfter.Files, mChange.Name, mFile) then
      begin
        for mOwner in OwnersOf(mFile) do
        begin
          AddName(mDirect, mOwner);
        end;
      end;
    end
    else if (mChange.Kind = TFingerprintChangeKind.FileRemoved) and FileOf(ABefore.Files, mChange.Name, mFile) then
    begin
      for mOwner in OwnersOf(mFile) do
      begin
        AddName(mDirect, mOwner);
      end;
    end;
  end;
  Result := nil;
  for mOwner in mDirect do
  begin
    AddName(Result, mOwner);
    if Assigned(ADependents) then
    begin
      for mDependent in ADependents(mOwner) do
      begin
        AddName(Result, mDependent);
      end;
    end;
  end;
  Result := SortedCopy(Result);
end;

function IsHeaderChange(AKind: TFingerprintChangeKind): Boolean;
begin
  Result := AKind in [TFingerprintChangeKind.Compiler, TFingerprintChangeKind.Defines,
    TFingerprintChangeKind.SearchPaths, TFingerprintChangeKind.Setting];
end;

function PairLess(const A, B: TPair<string, string>): Integer;
begin
  Result := CompareText(A.Key, B.Key);
end;

{ TBuildFingerprint }

function TBuildFingerprint.Known: Boolean;
begin
  Result := (Compiler <> '') or (Length(Files) > 0) or (Length(Settings) > 0);
end;

{ TBuildFingerprints }

class function TBuildFingerprints.Header(const AInfo: TProjectInfo; const ACompiler: string): TBuildFingerprint;
var
  mName: string;
  mSettings: TList<TPair<string, string>>;
begin
  Result := Default(TBuildFingerprint);
  Result.Compiler := Normalized(ACompiler);
  Result.Defines := SortedCopy(AInfo.Defines);
  Result.SearchPaths := Copy(AInfo.SearchPaths);
  mSettings := TList<TPair<string, string>>.Create;
  try
    for mName in cSwitches do
    begin
      mSettings.Add(TPair<string, string>.Create(mName, LowerCase(Normalized(TProjectPaths.PropertyOf(AInfo,
        mName)))));
    end;
    mSettings.Add(TPair<string, string>.Create(cNamespaceKey, Joined(AInfo.Namespaces)));
    mSettings.Add(TPair<string, string>.Create(cDcuOutputKey, LowerCase(TProjectPaths.DcuOutputOf(AInfo))));
    mSettings.Sort(TComparer<TPair<string, string>>.Construct(PairLess));
    Result.Settings := mSettings.ToArray;
  finally
    mSettings.Free;
  end;
end;

class function TBuildFingerprints.Compare(const ABefore, AAfter: TBuildFingerprint): TArray<TFingerprintChange>;
begin
  Result := nil;
  CompareHeader(ABefore, AAfter, Result);
  CompareFiles(ABefore, AAfter, Result);
end;

class function TBuildFingerprints.Plan(const ABefore, AAfter: TBuildFingerprint;
  const ADependents: TFingerprintDependents): TFingerprintPlan;
begin
  Result := PlanFor(ABefore, AAfter, ADependents, nil);
end;

/// <summary>AChanges ohne die geänderten und neuen Dateien, die der Make ohnehin übersetzt.</summary>
function Unseen(const AChanges: TArray<TFingerprintChange>; const AMakeSees: TFingerprintMakeSees):
  TArray<TFingerprintChange>;
var
  mChange: TFingerprintChange;
begin
  Result := nil;
  for mChange in AChanges do
  begin
    if not ((mChange.Kind in [TFingerprintChangeKind.FileChanged, TFingerprintChangeKind.FileAdded]) and
      AMakeSees(mChange)) then
    begin
      Result := Result + [mChange];
    end;
  end;
end;

class function TBuildFingerprints.PlanFor(const ABefore, AAfter: TBuildFingerprint;
  const ADependents: TFingerprintDependents; const AMakeSees: TFingerprintMakeSees): TFingerprintPlan;
var
  mChange: TFingerprintChange;
begin
  Result := Default(TFingerprintPlan);
  Result.Scope := TFingerprintScope.None;
  if not ABefore.Known then
  begin
    Exit;
  end;
  Result.Changes := Compare(ABefore, AAfter);
  if Assigned(AMakeSees) then
  begin
    Result.Changes := Unseen(Result.Changes, AMakeSees);
  end;
  for mChange in Result.Changes do
  begin
    if IsHeaderChange(mChange.Kind) then
    begin
      Result.Scope := TFingerprintScope.All;
    end;
  end;
  if (Result.Scope = TFingerprintScope.None) and (Length(Result.Changes) > 0) then
  begin
    Result.Units := AffectedUnits(ABefore, AAfter, Result.Changes, ADependents);
    if Length(Result.Units) > 0 then
    begin
      Result.Scope := TFingerprintScope.Units;
    end;
  end;
end;

function FileJson(const AFile: TFingerprintFile): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('path', AFile.Path);
  Result.AddPair('hash', AFile.Hash);
  if AFile.UnitName <> '' then
  begin
    Result.AddPair('unit', AFile.UnitName);
  end;
  if Length(AFile.UsedBy) > 0 then
  begin
    Result.AddPair('usedBy', TJsonBuild.Strings(AFile.UsedBy));
  end;
end;

class function TBuildFingerprints.ToJson(const AFingerprint: TBuildFingerprint): string;
var
  mRoot, mSettings: TJSONObject;
  mFiles: TJSONArray;
  mPair: TPair<string, string>;
  mFile: TFingerprintFile;
begin
  mRoot := TJSONObject.Create;
  try
    mRoot.AddPair('format', TJSONNumber.Create(cFormat));
    mRoot.AddPair('compiler', AFingerprint.Compiler);
    mRoot.AddPair('defines', TJsonBuild.Strings(AFingerprint.Defines));
    mRoot.AddPair('searchPaths', TJsonBuild.Strings(AFingerprint.SearchPaths));
    mSettings := TJSONObject.Create;
    for mPair in AFingerprint.Settings do
    begin
      mSettings.AddPair(mPair.Key, mPair.Value);
    end;
    mRoot.AddPair('settings', mSettings);
    mFiles := TJSONArray.Create;
    for mFile in AFingerprint.Files do
    begin
      mFiles.AddElement(FileJson(mFile));
    end;
    mRoot.AddPair('files', mFiles);
    Result := mRoot.ToJSON([]);
  finally
    mRoot.Free;
  end;
end;

function ReadFile(AValue: TJSONValue; out AFile: TFingerprintFile): Boolean;
var
  mObject: TJSONObject;
begin
  AFile := Default(TFingerprintFile);
  Result := AValue is TJSONObject;
  if Result then
  begin
    mObject := TJSONObject(AValue);
    AFile.Path := TJsonRead.Text(mObject, 'path');
    AFile.Hash := TJsonRead.Text(mObject, 'hash');
    AFile.UnitName := TJsonRead.Text(mObject, 'unit');
    AFile.UsedBy := TJsonRead.Strings(TJsonRead.Value(mObject, 'usedBy'));
    Result := AFile.Path <> '';
  end;
end;

procedure ReadSettings(AValue: TJSONValue; var ASettings: TArray<TPair<string, string>>);
var
  mPair: TJSONPair;
begin
  ASettings := nil;
  if AValue is TJSONObject then
  begin
    for mPair in TJSONObject(AValue) do
    begin
      ASettings := ASettings + [TPair<string, string>.Create(mPair.JsonString.Value, mPair.JsonValue.Value)];
    end;
  end;
end;

class function TBuildFingerprints.FromJson(const AText: string; out AFingerprint: TBuildFingerprint): Boolean;
var
  mRoot: TJSONObject;
  mItem: TJSONValue;
  mFile: TFingerprintFile;
begin
  AFingerprint := Default(TBuildFingerprint);
  Result := False;
  mRoot := TJsonRead.ParseObject(AText);
  try
    if (mRoot = nil) or (TJsonRead.Int(mRoot, 'format') <> cFormat) then
    begin
      Exit;
    end;
    AFingerprint.Compiler := TJsonRead.Text(mRoot, 'compiler');
    AFingerprint.Defines := TJsonRead.Strings(TJsonRead.Value(mRoot, 'defines'));
    AFingerprint.SearchPaths := TJsonRead.Strings(TJsonRead.Value(mRoot, 'searchPaths'));
    ReadSettings(TJsonRead.Value(mRoot, 'settings'), AFingerprint.Settings);
    mItem := TJsonRead.Value(mRoot, 'files');
    if mItem is TJSONArray then
    begin
      for mItem in TJSONArray(mItem) do
      begin
        if ReadFile(mItem, mFile) then
        begin
          AFingerprint.Files := AFingerprint.Files + [mFile];
        end;
      end;
    end;
    Result := True;
  finally
    mRoot.Free;
  end;
end;

end.
