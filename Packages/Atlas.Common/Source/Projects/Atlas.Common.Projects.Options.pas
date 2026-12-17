/// <summary>Tabelle der Projektoptionen über alle Konfigurationen und Plattformen nebeneinander (#525).</summary>
/// <remarks>
/// Optionen eines Projekts über alle Konfigurationen und Plattformen nebeneinander (#525).
///
/// Quelle ist die .dproj über TDprojReader: Jede Spalte ist die Datei, ausgewertet für eine Konfiguration und
/// Plattform (mit der Vererbung Basis &gt; Konfiguration &gt; Plattform), je Zeile eine Option der PropertyGroups.
/// Die Zelle trägt den wirksamen Wert und die Ebene, die ihn zuletzt gesetzt hat. Zeilen, deren Zellen
/// auseinandergehen, sind Abweichungen; bei Listen (Symbole, Suchpfade) steht in OnlyHere, welche Einträge nicht in
/// allen Spalten vorkommen. Mehrere Projekte teilen sich eine Tabelle (Vergleich zweier Projekte der Gruppe).
/// Makros der Installation ($(BDS)) bleiben im Wert stehen, $(Config) und $(Platform) setzt die Spalte ein.</remarks>
unit Atlas.Common.Projects.Options;

interface

uses
  System.SysUtils,
  Atlas.Common.Projects.Contract;

type
  {$SCOPEDENUMS ON}
  /// <summary>Gruppe einer Option in der Tabelle; die Reihenfolge ist die der Zeilen.</summary>
  TProjectOptionGroup = (Compiler, Linker, SearchPaths, Defines, Output, VersionInfo, Other);
  {$SCOPEDENUMS OFF}

  TProjectOptionColumn = record
    /// <summary>Dateiname der .dproj ohne Ordner.</summary>
    Project: string;
    /// <summary>Konfiguration; '' = Basis (nur die Ebene Base der Datei).</summary>
    Config: string;
    /// <summary>Plattform; '' = ohne Plattformebene.</summary>
    Platform: string;
    /// <summary>Keine Konfiguration und keine Plattform: der Wert der Ebene Base.</summary>
    function IsBase: Boolean;
    /// <summary>"Debug, Win64", "Debug", "Basis".</summary>
    function Caption: string;
  end;

  TProjectOptionCell = record
    /// <summary>Eine PropertyGroup dieser Spalte setzt die Option.</summary>
    Present: Boolean;
    /// <summary>Wirksamer Wert; Listen ohne leere Einträge, durch ";" getrennt.</summary>
    Value: string;
    /// <summary>Ebene der letzten Zuweisung ("Projekt", "Konfiguration Debug, Plattform Win64"); '' ohne.</summary>
    Origin: string;
    /// <summary>Der Wert weicht von dem mindestens einer anderen Spalte ab.</summary>
    Differs: Boolean;
    /// <summary>Bei Listen: Einträge dieser Zelle, die nicht in allen Spalten stehen.</summary>
    OnlyHere: TArray<string>;
  end;

  TProjectOptionRow = record
    Name: string;
    Group: TProjectOptionGroup;
    /// <summary>Wert ist eine mit ";" getrennte Liste (Symbole, Pfade, Namespaces).</summary>
    IsList: Boolean;
    /// <summary>Mindestens zwei Spalten haben verschiedene Werte.</summary>
    Differs: Boolean;
    /// <summary>Eine Zelle je Spalte in der Reihenfolge der Spalten.</summary>
    Cells: TArray<TProjectOptionCell>;
  end;

  TProjectOptionsTable = record
    Columns: TArray<TProjectOptionColumn>;
    Rows: TArray<TProjectOptionRow>;
    /// <summary>Die Zeilen mit Abweichung in der Reihenfolge der Tabelle.</summary>
    function Deviations: TArray<TProjectOptionRow>;
  end;

  TProjectOptions = class
  public const
    /// <summary>Plattform ohne Plattformebene: Mit ihr liest TDprojReader nur die Ebene Base.</summary>
    cBasePlatform = '-';
    cBaseConfig = 'Base';
  public
    /// <summary>Wertet AText für jede Konfiguration und Plattform der Datei aus (Plattformen innerhalb der
    /// Konfiguration); mit AWithBase zuerst für die Ebene Base ohne Plattform. Ohne Konfigurationen und
    /// Plattformen in der Datei genau ein Eintrag. EProjectError bei ungültigem XML.</summary>
    class function ReadAll(const AFileName, AText: string; AWithBase: Boolean): TArray<TProjectInfo>; static;
    /// <summary>Die Optionen aller AInfos nebeneinander; je Eintrag eine Spalte.</summary>
    class function Table(const AInfos: TArray<TProjectInfo>): TProjectOptionsTable; static;
    /// <summary>Gruppe der Option AName: Defines (DCC_Define), Suchpfade, Ausgabe (DCC_…Output), Linker (ILINK_…),
    /// Versionsinfo (VerInfo_…), Compiler (übrige DCC_, BRCC_, TASM_), sonst Other.</summary>
    class function GroupOf(const AName: string): TProjectOptionGroup; static;
    /// <summary>Namen aller Optionen der AInfos in der Reihenfolge, in der sie zuerst auftreten; ohne den Aufbau
    /// der Ebenen (Config, Base_*, Cfg_* …).</summary>
    class function OptionNames(const AInfos: TArray<TProjectInfo>): TArray<string>; static;
    /// <summary>Zelle der Option AName in AInfo (Wert, Herkunft); ohne Abweichungen, die kennt nur die Tabelle.</summary>
    class function Cell(const AInfo: TProjectInfo; const AName: string): TProjectOptionCell; static;
    /// <summary>Spalte, die AInfo in der Tabelle bekäme.</summary>
    class function Column(const AInfo: TProjectInfo): TProjectOptionColumn; static;
    /// <summary>Ist der Wert der Option eine Liste?</summary>
    class function IsList(const AName: string): Boolean; static;
    /// <summary>Ist AName eine Option und kein Teil des Aufbaus der Datei (Config, Base_*, Cfg_*, Kennungen)?</summary>
    class function IsOption(const AName: string): Boolean; static;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Common.Projects.DprojReader,
  Atlas.Common.Projects.Paths,
  Atlas.Common.Localization.Texts,
  System.Generics.Collections;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TProjectOptionsText = (Base);

const
  cTexts: array[TProjectOptionsText] of TAtlasText = (
    (De: 'Basis'; En: 'Base'));

{$SCOPEDENUMS OFF}

const
  /// <summary>Eigenschaften der Datei, die keine Optionen sind (Aufbau der Ebenen, Kennungen).</summary>
  cStructural: array[0..9] of string = ('CONFIG', 'PLATFORM', 'MAINSOURCE', 'PROJECTGUID', 'PROJECTVERSION',
    'FRAMEWORKTYPE', 'BASE', 'CFGPARENT', 'TARGETEDPLATFORMS', 'DCC_DCCCOMPILER');
  cListOptions: array[0..9] of string = ('DCC_DEFINE', 'DCC_UNITSEARCHPATH', 'DCC_INCLUDEPATH', 'DCC_RESOURCEPATH',
    'DCC_OBJPATH', 'DCC_NAMESPACE', 'DCC_UNITALIAS', 'DCC_USEPACKAGE', 'DCC_PACKAGENAMEPREFIX', 'DCC_LIBRARYPATH');
  cSearchPathOptions: array[0..3] of string = ('DCC_UNITSEARCHPATH', 'DCC_INCLUDEPATH', 'DCC_RESOURCEPATH',
    'DCC_OBJPATH');
  cLinkerOptions: array[0..5] of string = ('DCC_MAPFILE', 'DCC_IMAGEBASE', 'DCC_MINSTACKSIZE', 'DCC_MAXSTACKSIZE',
    'DCC_REMOTEDEBUG', 'DCC_PEFLAGS');

function InList(const AName: string; const ANames: array of string): Boolean;
begin
  Result := IndexText(AName, ANames) >= 0;
end;

function IsStructural(const AName: string): Boolean;
begin
  Result := InList(AName, cStructural) or StartsText('Base_', AName) or StartsText('Cfg_', AName);
end;

/// <summary>Makros der Datei, die nur die Installation kennt ($(BDS)), als Variablen mit sich selbst als Wert:
/// Der Auswerter ersetzt sonst unbekannte Namen durch ''.</summary>
function KeptMacros(const AText: string): TArray<TPair<string, string>>;
var
  mUpper, mName: string;
  mOpen, mClose: Integer;
  mNames: TDictionary<string, Boolean>;
begin
  Result := nil;
  mUpper := UpperCase(AText);
  mNames := TDictionary<string, Boolean>.Create;
  try
    mOpen := Pos('$(', AText);
    while mOpen > 0 do
    begin
      mClose := PosEx(')', AText, mOpen);
      if mClose = 0 then
      begin
        Break;
      end;
      mName := Trim(Copy(AText, mOpen + 2, mClose - mOpen - 2));
      if (mName <> '') and not mNames.ContainsKey(UpperCase(mName)) and (Pos('<' + UpperCase(mName) + '>', mUpper) = 0) and
        (Pos('<' + UpperCase(mName) + ' ', mUpper) = 0) and (IndexText(mName, ['Config', 'Platform']) < 0) then
      begin
        mNames.Add(UpperCase(mName), True);
        Result := Result + [TPair<string, string>.Create(mName, '$(' + mName + ')')];
      end;
      mOpen := PosEx('$(', AText, mClose);
    end;
  finally
    mNames.Free;
  end;
end;

function OptionsFor(const AConfig, APlatform: string; const AKept: TArray<TPair<string, string>>): TDprojOptions;
begin
  Result := Default(TDprojOptions);
  Result.Config := AConfig;
  Result.Platform := APlatform;
  Result.Variables := AKept;
end;

function OrBlank(const AItems: TArray<string>): TArray<string>;
begin
  Result := AItems;
  if Length(Result) = 0 then
  begin
    Result := TArray<string>.Create('');
  end;
end;

/// <summary>Wert der Eigenschaft AName in AInfo; False, wenn keine PropertyGroup sie setzt.</summary>
function ValueOf(const AInfo: TProjectInfo; const AName: string; out AValue, AOrigin: string): Boolean;
var
  mPair: TPair<string, string>;
begin
  Result := False;
  AValue := '';
  AOrigin := '';
  for mPair in AInfo.PropertyOrigins do
  begin
    if SameText(mPair.Key, AName) then
    begin
      AOrigin := mPair.Value;
      Result := True;
      Break;
    end;
  end;
  if not Result then
  begin
    Exit;
  end;
  AValue := TProjectPaths.PropertyOf(AInfo, AName);
end;

/// <summary>Namen aller Optionen in der Reihenfolge, in der sie zuerst auftreten.</summary>
function CollectOptionNames(const AInfos: TArray<TProjectInfo>): TArray<string>;
var
  mSeen: TDictionary<string, Boolean>;
  mInfo: TProjectInfo;
  mPair: TPair<string, string>;
begin
  Result := nil;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    for mInfo in AInfos do
    begin
      for mPair in mInfo.PropertyOrigins do
      begin
        if not IsStructural(mPair.Key) and not mSeen.ContainsKey(UpperCase(mPair.Key)) then
        begin
          mSeen.Add(UpperCase(mPair.Key), True);
          Result := Result + [mPair.Key];
        end;
      end;
    end;
  finally
    mSeen.Free;
  end;
end;

function ColumnOf(const AInfo: TProjectInfo): TProjectOptionColumn;
begin
  Result.Project := TProjectPaths.BaseName(AInfo.FileName) + Copy(AInfo.FileName,
    Length(AInfo.FileName) - Length(TProjectPaths.Extension(AInfo.FileName)) + 1, MaxInt);
  Result.Config := AInfo.Config;
  Result.Platform := AInfo.Platform;
  if SameText(Result.Config, TProjectOptions.cBaseConfig) then
  begin
    Result.Config := '';
  end;
  if Result.Platform = TProjectOptions.cBasePlatform then
  begin
    Result.Platform := '';
  end;
end;

function CellOf(const AInfo: TProjectInfo; const AName: string; AIsList: Boolean): TProjectOptionCell;
begin
  Result := Default(TProjectOptionCell);
  Result.Present := ValueOf(AInfo, AName, Result.Value, Result.Origin);
  Result.Value := Trim(Result.Value);
  if AIsList then
  begin
    Result.Value := string.Join(';', TProjectPaths.SplitList(Result.Value));
  end;
end;

/// <summary>Trägt in ARow ein, ob und wo die Zellen auseinandergehen.</summary>
procedure MarkDifferences(var ARow: TProjectOptionRow);
var
  mIndex, mOther: Integer;
begin
  for mIndex := 0 to High(ARow.Cells) do
  begin
    for mOther := 0 to High(ARow.Cells) do
    begin
      if (mIndex <> mOther) and not SameText(ARow.Cells[mIndex].Value, ARow.Cells[mOther].Value) then
      begin
        ARow.Cells[mIndex].Differs := True;
        ARow.Differs := True;
        Break;
      end;
    end;
  end;
end;

function HasItem(const AItems: TArray<string>; const AItem: string): Boolean;
begin
  Result := IndexText(AItem, AItems) >= 0;
end;

/// <summary>Einträge der Liste in Zelle AIndex, die in mindestens einer anderen Spalte fehlen.</summary>
function ItemsOnlyHere(const ARow: TProjectOptionRow; AIndex: Integer): TArray<string>;
var
  mItem: string;
  mOther: Integer;
  mAll: Boolean;
begin
  Result := nil;
  for mItem in TProjectPaths.SplitList(ARow.Cells[AIndex].Value) do
  begin
    mAll := True;
    for mOther := 0 to High(ARow.Cells) do
    begin
      if not HasItem(TProjectPaths.SplitList(ARow.Cells[mOther].Value), mItem) then
      begin
        mAll := False;
        Break;
      end;
    end;
    if not mAll then
    begin
      Result := Result + [mItem];
    end;
  end;
end;

function RowOf(const AInfos: TArray<TProjectInfo>; const AName: string): TProjectOptionRow;
var
  mIndex: Integer;
begin
  Result := Default(TProjectOptionRow);
  Result.Name := AName;
  Result.Group := TProjectOptions.GroupOf(AName);
  Result.IsList := TProjectOptions.IsList(AName);
  SetLength(Result.Cells, Length(AInfos));
  for mIndex := 0 to High(AInfos) do
  begin
    Result.Cells[mIndex] := CellOf(AInfos[mIndex], AName, Result.IsList);
  end;
  MarkDifferences(Result);
  if Result.IsList then
  begin
    for mIndex := 0 to High(Result.Cells) do
    begin
      Result.Cells[mIndex].OnlyHere := ItemsOnlyHere(Result, mIndex);
    end;
  end;
end;

function RowLess(const ALeft, ARight: TProjectOptionRow): Integer;
begin
  Result := Ord(ALeft.Group) - Ord(ARight.Group);
  if Result = 0 then
  begin
    Result := CompareText(ALeft.Name, ARight.Name);
  end;
end;

procedure SortRows(var ARows: TArray<TProjectOptionRow>);
var
  mIndex, mOther: Integer;
  mRow: TProjectOptionRow;
begin
  // Einfügen: wenige hundert Zeilen, und das Verfahren ist stabil.
  for mIndex := 1 to High(ARows) do
  begin
    mRow := ARows[mIndex];
    mOther := mIndex - 1;
    while (mOther >= 0) and (RowLess(ARows[mOther], mRow) > 0) do
    begin
      ARows[mOther + 1] := ARows[mOther];
      Dec(mOther);
    end;
    ARows[mOther + 1] := mRow;
  end;
end;

{ TProjectOptionColumn }

function TProjectOptionColumn.IsBase: Boolean;
begin
  Result := (Config = '') and (Platform = '');
end;

function TProjectOptionColumn.Caption: string;
begin
  Result := Config;
  if Config = '' then
  begin
    Result := cTexts[TProjectOptionsText.Base].Text;
  end;
  if Platform <> '' then
  begin
    Result := Result + ', ' + Platform;
  end;
end;

{ TProjectOptionsTable }

function TProjectOptionsTable.Deviations: TArray<TProjectOptionRow>;
var
  mRow: TProjectOptionRow;
begin
  Result := nil;
  for mRow in Rows do
  begin
    if mRow.Differs then
    begin
      Result := Result + [mRow];
    end;
  end;
end;

{ TProjectOptions }

class function TProjectOptions.ReadAll(const AFileName, AText: string; AWithBase: Boolean): TArray<TProjectInfo>;
var
  mKept: TArray<TPair<string, string>>;
  mFirst: TProjectInfo;
  mConfig, mPlatform: string;
begin
  mKept := KeptMacros(AText);
  mFirst := TDprojReader.Read(AFileName, AText, OptionsFor('', '', mKept));
  Result := nil;
  if AWithBase then
  begin
    Result := Result + [TDprojReader.Read(AFileName, AText, OptionsFor(cBaseConfig, cBasePlatform, mKept))];
  end;
  for mConfig in OrBlank(mFirst.Configs) do
  begin
    for mPlatform in OrBlank(mFirst.Platforms) do
    begin
      Result := Result + [TDprojReader.Read(AFileName, AText, OptionsFor(mConfig, mPlatform, mKept))];
    end;
  end;
end;

class function TProjectOptions.Table(const AInfos: TArray<TProjectInfo>): TProjectOptionsTable;
var
  mInfo: TProjectInfo;
  mName: string;
begin
  Result := Default(TProjectOptionsTable);
  for mInfo in AInfos do
  begin
    Result.Columns := Result.Columns + [ColumnOf(mInfo)];
  end;
  for mName in CollectOptionNames(AInfos) do
  begin
    Result.Rows := Result.Rows + [RowOf(AInfos, mName)];
  end;
  SortRows(Result.Rows);
end;

class function TProjectOptions.OptionNames(const AInfos: TArray<TProjectInfo>): TArray<string>;
begin
  Result := CollectOptionNames(AInfos);
end;

class function TProjectOptions.Cell(const AInfo: TProjectInfo; const AName: string): TProjectOptionCell;
begin
  Result := CellOf(AInfo, AName, IsList(AName));
end;

class function TProjectOptions.Column(const AInfo: TProjectInfo): TProjectOptionColumn;
begin
  Result := ColumnOf(AInfo);
end;

class function TProjectOptions.IsOption(const AName: string): Boolean;
begin
  Result := not IsStructural(AName);
end;

class function TProjectOptions.GroupOf(const AName: string): TProjectOptionGroup;
begin
  Result := TProjectOptionGroup.Other;
  if SameText(AName, 'DCC_Define') then
  begin
    Result := TProjectOptionGroup.Defines;
  end
  else if InList(AName, cSearchPathOptions) then
  begin
    Result := TProjectOptionGroup.SearchPaths;
  end
  else if StartsText('DCC_', AName) and EndsText('Output', AName) then
  begin
    Result := TProjectOptionGroup.Output;
  end
  else if StartsText('ILINK_', AName) or InList(AName, cLinkerOptions) then
  begin
    Result := TProjectOptionGroup.Linker;
  end
  else if StartsText('VerInfo_', AName) then
  begin
    Result := TProjectOptionGroup.VersionInfo;
  end
  else if StartsText('DCC_', AName) or StartsText('BRCC_', AName) or StartsText('TASM_', AName) then
  begin
    Result := TProjectOptionGroup.Compiler;
  end;
end;

class function TProjectOptions.IsList(const AName: string): Boolean;
begin
  Result := InList(AName, cListOptions);
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Projects.Options', cTexts);

end.
