/// <summary>Fenster „Versionsinfo“, Kern ohne VCL und Open Tools API: Tabelle und Pläne aus dem Stand der
/// Projektoptionen.</summary>
/// <remarks>
/// Fenster „Versionsinfo“ (#790), Kern ohne VCL und Open Tools API. Aus dem Stand der Projektoptionen (je Ebene die
/// eigenen Werte) wird die Tabelle gebaut: eine Zeile je Versionsoption und je Eintrag von VerInfo_Keys, eine Spalte
/// je Basis, Konfiguration und Plattform. Der wirksame Wert einer Spalte kommt aus der Kette Basis, Basis-Plattform,
/// Konfiguration, Konfigurations-Plattform; der letzte eigene Wert gewinnt. Eine Zelle ist „eigen“, wenn ihre Ebene
/// den Wert trägt (bei Schlüsseln: wenn er vom Geerbten abweicht), sonst „geerbt“.
/// Die Pläne für Bearbeiten, „Für alle setzen“ und „Abweichung entfernen“ liefern die Schreibaufträge an die Ebenen;
/// Apply wendet sie auf den Stand an, damit das Fenster ohne neues Lesen weiterzeigt. Ein Schlüssel von VerInfo_Keys
/// lässt sich nur über die ganze Liste der Ebene schreiben: Eine eigene Liste ersetzt die geerbte; eine Liste, die
/// der geerbten gleicht, wird entfernt.
/// Nach einem Build erhöht PlanIncrement die Buildnummer, wenn Atlas zählen soll und die IDE es nicht selbst tut.
/// </remarks>
unit Atlas.IDE.Build.VersionInfo.View;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.VersionInfo.Contract;

type
  TAtlasVersionInfoView = class
  public const
    cMajor = cVerInfoMajor;
    cMinor = cVerInfoMinor;
    cRelease = cVerInfoRelease;
    cBuild = cVerInfoBuild;
    cInclude = cVerInfoInclude;
    cAutoGen = cVerInfoAutoGen;
    cLocale = cVerInfoLocale;
    cKeys = cVerInfoKeys;
    /// <summary>Einträge von VerInfo_Keys, die die Tabelle immer zeigt, in dieser Reihenfolge.</summary>
    cStandardKeys: array[0..9] of string = ('CompanyName', 'FileDescription', 'FileVersion', 'InternalName',
      'LegalCopyright', 'LegalTrademarks', 'OriginalFilename', 'ProductName', 'ProductVersion', 'Comments');
  public
    /// <summary>Optionen, die der Stand je Ebene trägt (Zahlen, Schalter, Sprache, Schlüsselliste).</summary>
    class function OptionNames: TArray<string>; static;
    /// <summary>Ebenen, aus denen die Spalte AColumn ihren Wert erbt, von der Basis bis zur Ebene selbst.</summary>
    class function Chain(const ASite: TAtlasVersionSite): TArray<TAtlasVersionSite>; static;
    /// <summary>Wirksamer Wert der Option für die Ebene; AOrigin ist die Ebene, die ihn trägt; False ohne Wert.
    /// </summary>
    class function Effective(const ASnapshot: TAtlasVersionSnapshot; const ASite: TAtlasVersionSite;
      const AOption: string; out AValue: string; out AOrigin: TAtlasVersionSite): Boolean; static;
    /// <summary>Tabelle aus dem Stand ASnapshot: eine Zeile je Versionsoption und je Schlüssel, eine Spalte je
    /// Ebene.</summary>
    class function Table(const ASnapshot: TAtlasVersionSnapshot): TAtlasVersionTable; static;
    /// <summary>Prüft eine Eingabe für die Zeile und bringt sie in die Schreibweise der Projektdatei (Zahlen ohne
    /// Leerraum, Schalter als true/false).</summary>
    class function Check(const ARow: TAtlasVersionRowRef; var AValue: string): TAtlasVersionProblem; static;
    /// <summary>Wert der Zelle setzen. Gleicht er dem Wirksamen, ändert sich nichts; leer wie „Abweichung
    /// entfernen“ (bei Schlüsseln ist leer ein gültiger Wert).</summary>
    class function PlanEdit(const ASnapshot: TAtlasVersionSnapshot; const ASite: TAtlasVersionSite;
      const ARow: TAtlasVersionRowRef; const AValue: string): TArray<TAtlasVersionWrite>; static;
    /// <summary>Wert in die Basis schreiben und alle Abweichungen der Zeile entfernen.</summary>
    class function PlanSetForAll(const ASnapshot: TAtlasVersionSnapshot; const ARow: TAtlasVersionRowRef;
      const AValue: string): TArray<TAtlasVersionWrite>; static;
    /// <summary>Die Zelle erbt wieder; die Basis hat nichts zu erben.</summary>
    class function PlanRemove(const ASnapshot: TAtlasVersionSnapshot; const ASite: TAtlasVersionSite;
      const ARow: TAtlasVersionRowRef): TArray<TAtlasVersionWrite>; static;
    /// <summary>Stand nach den Schreibaufträgen.</summary>
    class function Apply(const ASnapshot: TAtlasVersionSnapshot; const AWrites: TArray<TAtlasVersionWrite>):
      TAtlasVersionSnapshot; static;
    /// <summary>Kern für die IDE-Seite: die Pläne und die Tabelle über die Methodenreferenzen.</summary>
    class function Logic: TAtlasVersionInfoLogic; static;
    /// <summary>off, release, always (Groß-/Kleinschreibung gleich); alles andere ist off.</summary>
    class function AutoModeOf(const AName: string): TAtlasVersionAutoMode; static;
    /// <summary>Buildnummer nach einem Build von AConfig und APlatform erhöhen, wenn AMode es verlangt, der Build
    /// gelungen ist, das Projekt die Versionsinfo einbindet und die IDE nicht selbst zählt (IdeCounts).</summary>
    class function PlanIncrement(const ASnapshot: TAtlasVersionSnapshot; const AConfig, APlatform: string;
      AMode: TAtlasVersionAutoMode; ASucceeded: Boolean): TAtlasVersionIncrement; static;
  end;

implementation

uses
  System.StrUtils,
  Atlas.IDE.Build.VersionInfo.Keys;

const
  cNumberOptions: array[0..3] of string = (TAtlasVersionInfoView.cMajor, TAtlasVersionInfoView.cMinor,
    TAtlasVersionInfoView.cRelease, TAtlasVersionInfoView.cBuild);
  cFlagOptions: array[0..1] of string = (TAtlasVersionInfoView.cInclude, TAtlasVersionInfoView.cAutoGen);
  cTrue = 'true';
  cFalse = 'false';
  /// <summary>Längste Zahl der Versionsoptionen: neun Ziffern passen in jeden Integer.</summary>
  cMaxDigits = 9;
  /// <summary>Tiefste Ebene der Kette: Basis, Basis-Plattform, Konfiguration, Konfigurations-Plattform.</summary>
  cDeepestLevel = 3;

function BaseSite: TAtlasVersionSite;
begin
  Result := TAtlasVersionSite.Make(True, '', '');
end;

/// <summary>Eigener, nicht leerer Wert, den die Ebene selbst trägt.</summary>
function OwnValue(const ASnapshot: TAtlasVersionSnapshot; const ASite: TAtlasVersionSite; const AOption: string;
  out AValue: string): Boolean;
var
  mIndex: Integer;
begin
  AValue := '';
  mIndex := ASnapshot.LevelIndex(ASite);
  Result := (mIndex >= 0) and ASnapshot.Levels[mIndex].TryGet(AOption, AValue);
end;

/// <summary>Schlüsselliste, die die Ebene von ihren Vorgängern in der Kette erbt (ohne ihre eigene).</summary>
function ParentKeys(const ASnapshot: TAtlasVersionSnapshot; const ASite: TAtlasVersionSite): TAtlasVersionKeyList;
var
  mChain: TArray<TAtlasVersionSite>;
  mIndex: Integer;
  mValue, mText: string;
begin
  mText := '';
  mChain := TAtlasVersionInfoView.Chain(ASite);
  for mIndex := 0 to High(mChain) - 1 do
  begin
    if OwnValue(ASnapshot, mChain[mIndex], TAtlasVersionInfoView.cKeys, mValue) then
    begin
      mText := mValue;
    end;
  end;
  Result := TAtlasVersionKeyList.Parse(mText);
end;

function EffectiveKeys(const ASnapshot: TAtlasVersionSnapshot; const ASite: TAtlasVersionSite):
  TAtlasVersionKeyList;
var
  mValue: string;
  mOrigin: TAtlasVersionSite;
begin
  mValue := '';
  TAtlasVersionInfoView.Effective(ASnapshot, ASite, TAtlasVersionInfoView.cKeys, mValue, mOrigin);
  Result := TAtlasVersionKeyList.Parse(mValue);
end;

function WriteOf(const ASite: TAtlasVersionSite; const AOption, AValue: string; ARemove: Boolean):
  TAtlasVersionWrite;
begin
  Result := Default(TAtlasVersionWrite);
  Result.Site := ASite;
  Result.Option := AOption;
  Result.Value := AValue;
  Result.Remove := ARemove;
end;

/// <summary>Schreibaufträge für die neue Liste einer Ebene: gleicht sie der geerbten (oder ist leer), entfällt die
/// eigene; sonst wird sie geschrieben, wenn sie sich ändert.</summary>
function KeyWrites(const ASite: TAtlasVersionSite; const AOwnText: string; const AParent,
  ANew: TAtlasVersionKeyList): TArray<TAtlasVersionWrite>;
var
  mNewText: string;
begin
  Result := nil;
  mNewText := ANew.Compose;
  if (ANew.Count = 0) or (mNewText = AParent.Compose) then
  begin
    if AOwnText <> '' then
    begin
      Result := [WriteOf(ASite, TAtlasVersionInfoView.cKeys, '', True)];
    end;
    Exit;
  end;
  if mNewText <> AOwnText then
  begin
    Result := [WriteOf(ASite, TAtlasVersionInfoView.cKeys, mNewText, False)];
  end;
end;

function PlanKey(const ASnapshot: TAtlasVersionSnapshot; const ASite: TAtlasVersionSite; const AName,
  AValue: string): TArray<TAtlasVersionWrite>;
var
  mOwnText: string;
  mParent, mBase: TAtlasVersionKeyList;
begin
  mParent := ParentKeys(ASnapshot, ASite);
  mBase := mParent;
  if OwnValue(ASnapshot, ASite, TAtlasVersionInfoView.cKeys, mOwnText) then
  begin
    mBase := TAtlasVersionKeyList.Parse(mOwnText);
  end;
  Result := KeyWrites(ASite, mOwnText, mParent, mBase.WithValue(AName, AValue));
end;

/// <summary>Option, in der die Zeile gespeichert wird: die eigene bei Zahlen, Schaltern und Sprache, bei Schlüsseln
/// die Liste VerInfo_Keys.</summary>
function KeyOption(const ARow: TAtlasVersionRowRef): string;
begin
  Result := ARow.Name;
  if ARow.Kind = TAtlasVersionRowKind.Key then
  begin
    Result := TAtlasVersionInfoView.cKeys;
  end;
end;

/// <summary>Tiefe der Ebene in der Kette: Basis 0, Basis-Plattform 1, Konfiguration 2, Konfigurations-Plattform 3.
/// </summary>
function DepthOf(const ASite: TAtlasVersionSite): Integer;
begin
  Result := 0;
  if not ASite.IsBase then
  begin
    Result := 2;
  end;
  if ASite.Platform <> '' then
  begin
    Inc(Result);
  end;
end;

{ TAtlasVersionInfoView }

class function TAtlasVersionInfoView.OptionNames: TArray<string>;
var
  mName: string;
begin
  Result := nil;
  for mName in cNumberOptions do
  begin
    Result := Result + [mName];
  end;
  for mName in cFlagOptions do
  begin
    Result := Result + [mName];
  end;
  Result := Result + [cLocale, cKeys];
end;

class function TAtlasVersionInfoView.Chain(const ASite: TAtlasVersionSite): TArray<TAtlasVersionSite>;
begin
  Result := [BaseSite];
  if ASite.Platform <> '' then
  begin
    Result := Result + [TAtlasVersionSite.Make(True, '', ASite.Platform)];
  end;
  if not ASite.IsBase then
  begin
    Result := Result + [TAtlasVersionSite.Make(False, ASite.Config, '')];
    if ASite.Platform <> '' then
    begin
      Result := Result + [TAtlasVersionSite.Make(False, ASite.Config, ASite.Platform)];
    end;
  end;
end;

class function TAtlasVersionInfoView.Effective(const ASnapshot: TAtlasVersionSnapshot;
  const ASite: TAtlasVersionSite; const AOption: string; out AValue: string; out AOrigin: TAtlasVersionSite): Boolean;
var
  mSite: TAtlasVersionSite;
  mValue: string;
begin
  AValue := '';
  AOrigin := Default(TAtlasVersionSite);
  Result := False;
  for mSite in Chain(ASite) do
  begin
    if OwnValue(ASnapshot, mSite, AOption, mValue) then
    begin
      AValue := mValue;
      AOrigin := mSite;
      Result := True;
    end;
  end;
end;

/// <summary>Zelle einer Option in der Spalte; ABaseValue ist der wirksame Wert der Basis.</summary>
function OptionCell(const ASnapshot: TAtlasVersionSnapshot; const ASite: TAtlasVersionSite;
  const AOption, ABaseValue: string): TAtlasVersionCell;
var
  mOrigin: TAtlasVersionSite;
  mOwn: string;
begin
  Result := Default(TAtlasVersionCell);
  Result.Present := TAtlasVersionInfoView.Effective(ASnapshot, ASite, AOption, Result.Value, mOrigin);
  Result.Own := OwnValue(ASnapshot, ASite, AOption, mOwn);
  Result.Differs := not (ASite.IsBase and (ASite.Platform = '')) and (Result.Value <> ABaseValue);
end;

function OptionRow(const ASnapshot: TAtlasVersionSnapshot; AKind: TAtlasVersionRowKind;
  const AOption: string): TAtlasVersionRow;
var
  mBaseValue: string;
  mOrigin: TAtlasVersionSite;
  mColumn: TAtlasVersionColumn;
  mCell: TAtlasVersionCell;
begin
  Result := Default(TAtlasVersionRow);
  Result.Kind := AKind;
  Result.Name := AOption;
  TAtlasVersionInfoView.Effective(ASnapshot, BaseSite, AOption, mBaseValue, mOrigin);
  for mColumn in ASnapshot.Columns do
  begin
    mCell := OptionCell(ASnapshot, mColumn.Site, AOption, mBaseValue);
    Result.Cells := Result.Cells + [mCell];
    if mCell.Differs then
    begin
      Result.Differs := True;
    end;
  end;
end;

function KeyCell(const ASnapshot: TAtlasVersionSnapshot; const ASite: TAtlasVersionSite; const AName,
  ABaseValue: string): TAtlasVersionCell;
var
  mList, mParent: TAtlasVersionKeyList;
  mOwnText, mParentValue: string;
  mInParent: Boolean;
begin
  Result := Default(TAtlasVersionCell);
  mList := EffectiveKeys(ASnapshot, ASite);
  Result.Present := mList.TryGet(AName, Result.Value);
  if OwnValue(ASnapshot, ASite, TAtlasVersionInfoView.cKeys, mOwnText) then
  begin
    mParent := ParentKeys(ASnapshot, ASite);
    mInParent := mParent.TryGet(AName, mParentValue);
    Result.Own := Result.Present and (not mInParent or (mParentValue <> Result.Value));
  end;
  Result.Differs := not (ASite.IsBase and (ASite.Platform = '')) and (Result.Value <> ABaseValue);
end;

function KeyRow(const ASnapshot: TAtlasVersionSnapshot; const AName: string): TAtlasVersionRow;
var
  mBaseValue: string;
  mColumn: TAtlasVersionColumn;
  mCell: TAtlasVersionCell;
begin
  Result := Default(TAtlasVersionRow);
  Result.Kind := TAtlasVersionRowKind.Key;
  Result.Name := AName;
  EffectiveKeys(ASnapshot, BaseSite).TryGet(AName, mBaseValue);
  for mColumn in ASnapshot.Columns do
  begin
    mCell := KeyCell(ASnapshot, mColumn.Site, AName, mBaseValue);
    Result.Cells := Result.Cells + [mCell];
    if mCell.Differs then
    begin
      Result.Differs := True;
    end;
  end;
end;

/// <summary>Namen der Zeilen für VerInfo_Keys: die üblichen zuerst, danach die übrigen in der Reihenfolge, in der
/// sie in einer Spalte auftreten.</summary>
function KeyNames(const ASnapshot: TAtlasVersionSnapshot): TArray<string>;
var
  mName: string;
  mColumn: TAtlasVersionColumn;
  mList: TAtlasVersionKeyList;
  mIndex: Integer;
begin
  Result := nil;
  for mName in TAtlasVersionInfoView.cStandardKeys do
  begin
    Result := Result + [mName];
  end;
  for mColumn in ASnapshot.Columns do
  begin
    mList := EffectiveKeys(ASnapshot, mColumn.Site);
    for mIndex := 0 to mList.Count - 1 do
    begin
      if not MatchText(mList.Names[mIndex], Result) then
      begin
        Result := Result + [mList.Names[mIndex]];
      end;
    end;
  end;
end;

class function TAtlasVersionInfoView.Table(const ASnapshot: TAtlasVersionSnapshot): TAtlasVersionTable;
var
  mName: string;
begin
  Result := Default(TAtlasVersionTable);
  Result.Columns := ASnapshot.Columns;
  for mName in cNumberOptions do
  begin
    Result.Rows := Result.Rows + [OptionRow(ASnapshot, TAtlasVersionRowKind.Number, mName)];
  end;
  for mName in cFlagOptions do
  begin
    Result.Rows := Result.Rows + [OptionRow(ASnapshot, TAtlasVersionRowKind.Flag, mName)];
  end;
  Result.Rows := Result.Rows + [OptionRow(ASnapshot, TAtlasVersionRowKind.Locale, cLocale)];
  for mName in KeyNames(ASnapshot) do
  begin
    Result.Rows := Result.Rows + [KeyRow(ASnapshot, mName)];
  end;
end;

/// <summary>Nur Ziffern (höchstens neun), kein Vorzeichen.</summary>
function IsNumber(const AText: string): Boolean;
var
  mChar: Char;
begin
  Result := (AText <> '') and (Length(AText) <= cMaxDigits);
  for mChar in AText do
  begin
    if (mChar < '0') or (mChar > '9') then
    begin
      Exit(False);
    end;
  end;
end;

class function TAtlasVersionInfoView.Check(const ARow: TAtlasVersionRowRef; var AValue: string): TAtlasVersionProblem;
var
  mText: string;
begin
  Result := TAtlasVersionProblem.None;
  if ARow.Kind = TAtlasVersionRowKind.Key then
  begin
    Exit;
  end;
  mText := Trim(AValue);
  AValue := mText;
  if mText = '' then
  begin
    Exit;
  end;
  case ARow.Kind of
    TAtlasVersionRowKind.Flag:
      begin
        if MatchText(mText, ['true', '1', 'yes']) then
        begin
          AValue := cTrue;
        end
        else if MatchText(mText, ['false', '0', 'no']) then
        begin
          AValue := cFalse;
        end
        else
        begin
          Result := TAtlasVersionProblem.NotFlag;
        end;
      end;
  else
    if not IsNumber(mText) then
    begin
      Result := TAtlasVersionProblem.NotNumber;
    end;
  end;
end;

class function TAtlasVersionInfoView.PlanRemove(const ASnapshot: TAtlasVersionSnapshot;
  const ASite: TAtlasVersionSite; const ARow: TAtlasVersionRowRef): TArray<TAtlasVersionWrite>;
var
  mOwnText, mParentValue: string;
  mParent, mNew: TAtlasVersionKeyList;
begin
  Result := nil;
  if ASite.IsBase and (ASite.Platform = '') then
  begin
    Exit;
  end;
  if not OwnValue(ASnapshot, ASite, KeyOption(ARow), mOwnText) then
  begin
    Exit;
  end;
  if ARow.Kind <> TAtlasVersionRowKind.Key then
  begin
    Result := [WriteOf(ASite, ARow.Name, '', True)];
    Exit;
  end;
  mParent := ParentKeys(ASnapshot, ASite);
  mNew := TAtlasVersionKeyList.Parse(mOwnText);
  if mParent.TryGet(ARow.Name, mParentValue) then
  begin
    mNew := mNew.WithValue(ARow.Name, mParentValue);
  end
  else
  begin
    mNew := mNew.Without(ARow.Name);
  end;
  Result := KeyWrites(ASite, mOwnText, mParent, mNew);
end;

class function TAtlasVersionInfoView.PlanEdit(const ASnapshot: TAtlasVersionSnapshot;
  const ASite: TAtlasVersionSite; const ARow: TAtlasVersionRowRef; const AValue: string):
  TArray<TAtlasVersionWrite>;
var
  mValue, mEffective: string;
  mOrigin: TAtlasVersionSite;
begin
  Result := nil;
  mValue := AValue;
  if Check(ARow, mValue) <> TAtlasVersionProblem.None then
  begin
    Exit;
  end;
  if ARow.Kind = TAtlasVersionRowKind.Key then
  begin
    Result := PlanKey(ASnapshot, ASite, ARow.Name, mValue);
    Exit;
  end;
  if mValue = '' then
  begin
    Result := PlanRemove(ASnapshot, ASite, ARow);
    Exit;
  end;
  Effective(ASnapshot, ASite, ARow.Name, mEffective, mOrigin);
  if mEffective <> mValue then
  begin
    Result := [WriteOf(ASite, ARow.Name, mValue, False)];
  end;
end;

/// <summary>Ebenen des Stands nach Tiefe, ohne die Basis.</summary>
function DeeperLevels(const ASnapshot: TAtlasVersionSnapshot): TArray<TAtlasVersionSite>;
var
  mDepth, mIndex: Integer;
begin
  Result := nil;
  for mDepth := 1 to cDeepestLevel do
  begin
    for mIndex := 0 to High(ASnapshot.Levels) do
    begin
      if DepthOf(ASnapshot.Levels[mIndex].Site) = mDepth then
      begin
        Result := Result + [ASnapshot.Levels[mIndex].Site];
      end;
    end;
  end;
end;

/// <summary>Zahl, Schalter oder Sprache für alle: in die Basis schreiben (leer: dort entfernen) und jede Abweichung
/// der tieferen Ebenen entfernen.</summary>
function PlanOptionForAll(const ASnapshot: TAtlasVersionSnapshot; const AOption, AValue: string):
  TArray<TAtlasVersionWrite>;
var
  mCurrent: string;
  mSite: TAtlasVersionSite;
  mHasBase: Boolean;
begin
  Result := nil;
  mHasBase := OwnValue(ASnapshot, BaseSite, AOption, mCurrent);
  if (AValue <> '') and not (mHasBase and (mCurrent = AValue)) then
  begin
    Result := [WriteOf(BaseSite, AOption, AValue, False)];
  end;
  if (AValue = '') and mHasBase then
  begin
    Result := [WriteOf(BaseSite, AOption, '', True)];
  end;
  for mSite in DeeperLevels(ASnapshot) do
  begin
    if OwnValue(ASnapshot, mSite, AOption, mCurrent) then
    begin
      Result := Result + [WriteOf(mSite, AOption, '', True)];
    end;
  end;
end;

/// <summary>Schlüssel für alle: erst die Basis, dann Ebene für Ebene von oben nach unten; jede Ebene mit eigener Liste
/// bekommt den Wert und fällt weg, wenn sie danach der geerbten Liste gleicht.</summary>
function PlanKeyForAll(const ASnapshot: TAtlasVersionSnapshot; const AName, AValue: string):
  TArray<TAtlasVersionWrite>;
var
  mWork: TAtlasVersionSnapshot;
  mSite: TAtlasVersionSite;
  mOwnText: string;
  mWrites: TArray<TAtlasVersionWrite>;
begin
  Result := PlanKey(ASnapshot, BaseSite, AName, AValue);
  mWork := TAtlasVersionInfoView.Apply(ASnapshot, Result);
  for mSite in DeeperLevels(mWork) do
  begin
    if OwnValue(mWork, mSite, cVerInfoKeys, mOwnText) then
    begin
      mWrites := KeyWrites(mSite, mOwnText, ParentKeys(mWork, mSite),
        TAtlasVersionKeyList.Parse(mOwnText).WithValue(AName, AValue));
      Result := Result + mWrites;
      mWork := TAtlasVersionInfoView.Apply(mWork, mWrites);
    end;
  end;
end;

class function TAtlasVersionInfoView.PlanSetForAll(const ASnapshot: TAtlasVersionSnapshot;
  const ARow: TAtlasVersionRowRef; const AValue: string): TArray<TAtlasVersionWrite>;
var
  mValue: string;
begin
  Result := nil;
  mValue := AValue;
  if Check(ARow, mValue) <> TAtlasVersionProblem.None then
  begin
    Exit;
  end;
  if ARow.Kind = TAtlasVersionRowKind.Key then
  begin
    Result := PlanKeyForAll(ASnapshot, ARow.Name, mValue);
  end
  else
  begin
    Result := PlanOptionForAll(ASnapshot, ARow.Name, mValue);
  end;
end;

class function TAtlasVersionInfoView.Apply(const ASnapshot: TAtlasVersionSnapshot;
  const AWrites: TArray<TAtlasVersionWrite>): TAtlasVersionSnapshot;
var
  mWork: TAtlasVersionSnapshot;
  mWrite: TAtlasVersionWrite;
  mIndex: Integer;
  mLevel: TAtlasVersionLevel;
begin
  mWork := ASnapshot;
  mWork.Levels := Copy(ASnapshot.Levels);
  for mWrite in AWrites do
  begin
    mIndex := mWork.LevelIndex(mWrite.Site);
    if mIndex < 0 then
    begin
      if mWrite.Remove then
      begin
        Continue;
      end;
      mLevel := Default(TAtlasVersionLevel);
      mLevel.Site := mWrite.Site;
      mWork.Levels := mWork.Levels + [mLevel];
      mIndex := High(mWork.Levels);
    end;
    if mWrite.Remove then
    begin
      mWork.Levels[mIndex] := mWork.Levels[mIndex].Without(mWrite.Option);
    end
    else
    begin
      mWork.Levels[mIndex] := mWork.Levels[mIndex].WithValue(mWrite.Option, mWrite.Value);
    end;
  end;
  Result := mWork;
end;

class function TAtlasVersionInfoView.Logic: TAtlasVersionInfoLogic;
begin
  Result := Default(TAtlasVersionInfoLogic);
  Result.Table :=
    function(const ASnapshot: TAtlasVersionSnapshot): TAtlasVersionTable
    begin
      Result := Table(ASnapshot);
    end;
  Result.Check :=
    function(const ARow: TAtlasVersionRowRef; var AValue: string): TAtlasVersionProblem
    begin
      Result := Check(ARow, AValue);
    end;
  Result.PlanEdit :=
    function(const ASnapshot: TAtlasVersionSnapshot; const ASite: TAtlasVersionSite; const ARow: TAtlasVersionRowRef;
      const AValue: string): TArray<TAtlasVersionWrite>
    begin
      Result := PlanEdit(ASnapshot, ASite, ARow, AValue);
    end;
  Result.PlanSetForAll :=
    function(const ASnapshot: TAtlasVersionSnapshot; const ARow: TAtlasVersionRowRef; const AValue: string):
      TArray<TAtlasVersionWrite>
    begin
      Result := PlanSetForAll(ASnapshot, ARow, AValue);
    end;
  Result.PlanRemove :=
    function(const ASnapshot: TAtlasVersionSnapshot; const ASite: TAtlasVersionSite; const ARow: TAtlasVersionRowRef):
      TArray<TAtlasVersionWrite>
    begin
      Result := PlanRemove(ASnapshot, ASite, ARow);
    end;
  Result.Apply :=
    function(const ASnapshot: TAtlasVersionSnapshot; const AWrites: TArray<TAtlasVersionWrite>): TAtlasVersionSnapshot
    begin
      Result := Apply(ASnapshot, AWrites);
    end;
  Result.PlanIncrement :=
    function(const ASnapshot: TAtlasVersionSnapshot; const AConfig, APlatform: string; AMode: TAtlasVersionAutoMode;
      ASucceeded: Boolean): TAtlasVersionIncrement
    begin
      Result := PlanIncrement(ASnapshot, AConfig, APlatform, AMode, ASucceeded);
    end;
end;

class function TAtlasVersionInfoView.AutoModeOf(const AName: string): TAtlasVersionAutoMode;
begin
  Result := TAtlasVersionAutoMode.Off;
  if SameText(Trim(AName), 'release') then
  begin
    Result := TAtlasVersionAutoMode.Release;
  end
  else if SameText(Trim(AName), 'always') then
  begin
    Result := TAtlasVersionAutoMode.Always;
  end;
end;

/// <summary>Soll Atlas für die Ebene zählen? Nein ohne eingebundene Versionsinfo, bei Release-Modus mit anderer
/// Konfiguration und wenn die IDE selbst zählt (AIdeCounts).</summary>
function CountsFor(const ASnapshot: TAtlasVersionSnapshot; const ASite: TAtlasVersionSite; const AConfig: string;
  AMode: TAtlasVersionAutoMode; out AIdeCounts: Boolean): Boolean;
var
  mValue: string;
  mOrigin: TAtlasVersionSite;
begin
  AIdeCounts := False;
  Result := False;
  TAtlasVersionInfoView.Effective(ASnapshot, ASite, cVerInfoInclude, mValue, mOrigin);
  if SameText(mValue, cTrue) then
  begin
    TAtlasVersionInfoView.Effective(ASnapshot, ASite, cVerInfoAutoGen, mValue, mOrigin);
    AIdeCounts := SameText(mValue, cTrue);
    Result := not AIdeCounts and ((AMode <> TAtlasVersionAutoMode.Release) or
      (Pos('release', LowerCase(AConfig)) > 0));
  end;
end;

/// <summary>Aktuelle Buildnummer der Ebene (ohne Wert 0) und die Ebene, die sie trägt (ohne Wert die Basis); False,
/// wenn der Wert keine Zahl ist.</summary>
function CurrentBuild(const ASnapshot: TAtlasVersionSnapshot; const ASite: TAtlasVersionSite; out ANumber: Integer;
  out AOrigin: TAtlasVersionSite): Boolean;
var
  mValue: string;
  mOrigin: TAtlasVersionSite;
begin
  ANumber := 0;
  AOrigin := BaseSite;
  Result := True;
  if TAtlasVersionInfoView.Effective(ASnapshot, ASite, cVerInfoBuild, mValue, mOrigin) then
  begin
    AOrigin := mOrigin;
    Result := IsNumber(mValue);
    if Result then
    begin
      ANumber := StrToInt(mValue);
    end;
  end;
end;

class function TAtlasVersionInfoView.PlanIncrement(const ASnapshot: TAtlasVersionSnapshot;
  const AConfig, APlatform: string; AMode: TAtlasVersionAutoMode; ASucceeded: Boolean): TAtlasVersionIncrement;
var
  mSite, mOrigin: TAtlasVersionSite;
  mBuild: Integer;
  mIdeCounts: Boolean;
begin
  Result := Default(TAtlasVersionIncrement);
  if (AMode = TAtlasVersionAutoMode.Off) or not ASucceeded then
  begin
    Exit;
  end;
  mSite := BaseSite;
  if AConfig <> '' then
  begin
    mSite := TAtlasVersionSite.Make(False, AConfig, APlatform);
  end;
  if CountsFor(ASnapshot, mSite, AConfig, AMode, mIdeCounts) and CurrentBuild(ASnapshot, mSite, mBuild, mOrigin) then
  begin
    Result.NewBuild := mBuild + 1;
    Result.Writes := [WriteOf(mOrigin, cVerInfoBuild, IntToStr(Result.NewBuild), False)];
  end;
  Result.IdeCounts := mIdeCounts;
end;

end.
