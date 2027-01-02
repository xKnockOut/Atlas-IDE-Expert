/// <summary>Prüft die Ausgabeordner der Projekte einer Gruppe (#562) auf Kombinationen, die sich gegenseitig .dcu oder
/// Binärdateien überschreiben.</summary>
/// <remarks>
/// Ausgabeordner der Projekte einer Gruppe prüfen (#562): Schreiben zwei Kombinationen aus Projekt, Konfiguration und
/// Plattform ihre .dcu in denselben Ordner, obwohl sie sich in bedingten Symbolen, der Plattform oder codewirksamen
/// Schaltern unterscheiden, überschreiben sie sich gegenseitig die Units. Ebenso, wenn zwei Projekte dieselbe
/// Ausgabedatei (exe, dll, bpl, dcp) schreiben. Verglichen wird nach dem Einsetzen von $(Platform) und $(Config) (Atlas.
/// Common.Projects.Paths); die Projekte liest AReadText, ohne IDE.</remarks>
unit Lsp.Internals.OutputDirs;

interface

uses
  System.SysUtils,
  Atlas.Common.Projects.GroupOrder;

type
{$SCOPEDENUMS ON}
  TOutputDirKind = (SharedDcu, SharedFile);
  /// <summary>Worin sich zwei Kombinationen im selben DCU-Ordner unterscheiden.</summary>
  TOutputDirDifferenceKind = (Defines, Platform, Switch);
{$SCOPEDENUMS OFF}

  /// <summary>Eine Kombination aus Projekt (.dproj), Konfiguration und Plattform.</summary>
  TOutputDirSide = record
    Project: string;
    Config: string;
    Platform: string;
  end;

  TOutputDirDifference = record
    Kind: TOutputDirDifferenceKind;
    /// <summary>Switch: Name der Option (DCC_Optimize).</summary>
    Name: string;
    /// <summary>Platform und Switch: die beiden Werte.</summary>
    ValueA: string;
    ValueB: string;
    /// <summary>Defines: Symbole, die nur A bzw. nur B definiert.</summary>
    OnlyA: TArray<string>;
    OnlyB: TArray<string>;
  end;

  TOutputDirFinding = record
    Kind: TOutputDirKind;
    /// <summary>SharedDcu: der DCU-Ordner; SharedFile: die Ausgabedatei (ohne Endung der Art, mit .exe, .dll,
    /// .bpl oder .dcp).</summary>
    Target: string;
    A: TOutputDirSide;
    B: TOutputDirSide;
    /// <summary>Nur bei SharedDcu.</summary>
    Differences: TArray<TOutputDirDifference>;
  end;

  TOutputDirs = class
  public
    /// <summary>Befunde der Projekte AMembers (je gemeinsamem Ziel und Projektpaar einer); leer bei einer sauberen
    /// Gruppe. Nicht lesbare oder ungültige Projekte bleiben außen vor.</summary>
    class function Check(const AMembers: TArray<TGroupMember>; const AReadText: TGroupReadText):
      TArray<TOutputDirFinding>; static;
  end;

implementation

uses
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.Options,
  Atlas.Common.Projects.Paths;

const
  cExeOutput = 'DCC_ExeOutput';
  cBplOutput = 'DCC_BplOutput';
  cDcpOutput = 'DCC_DcpOutput';
  cExtensionExe = '.exe';
  cExtensionDll = '.dll';
  cExtensionBpl = '.bpl';
  cExtensionDcp = '.dcp';
  cExtensionPackage = '.dpk';
  cFalse = 'false';
  cTrue = 'true';
  /// <summary>Optionen, die den Code der .dcu ändern (neben den Symbolen).</summary>
  cCodeSwitches: array[0..5] of string = ('DCC_Optimize', 'DCC_RangeChecking', 'DCC_IntegerOverflowCheck',
    'DCC_GenerateStackFrames', 'DCC_AssertionsAtRuntime', 'DCC_DebugInformation');
  /// <summary>Davon ohne Eintrag in der .dproj eingeschaltet (Vorgabe des Compilers).</summary>
  cOnByDefault: array[0..2] of string = ('DCC_Optimize', 'DCC_AssertionsAtRuntime', 'DCC_DebugInformation');

type
  /// <summary>Eine ausgewertete Kombination mit ihren Zielen.</summary>
  TCombo = record
    Info: TProjectInfo;
    DcuDir: string;
    Files: TArray<string>;
  end;

function SideOf(const AInfo: TProjectInfo): TOutputDirSide;
begin
  Result.Project := AInfo.FileName;
  Result.Config := AInfo.Config;
  Result.Platform := AInfo.Platform;
end;

{ Ziele }

function FileIn(const ADir, ABase, AExtension: string): string;
begin
  Result := '';
  if ADir <> '' then
  begin
    Result := TProjectPaths.Combine(ADir, ABase + AExtension);
  end;
end;

/// <summary>Ist die Hauptdatei AMainSource eine Bibliothek (erstes Wort library)? False, wenn sie sich nicht lesen
/// lässt.</summary>
function IsLibrary(const AMainSource: string; const AReadText: TGroupReadText): Boolean;
var
  mText: string;
  mToken: TPascalToken;
begin
  Result := False;
  if (AMainSource = '') or not AReadText(AMainSource, mText) then
  begin
    Exit;
  end;
  for mToken in TPascalLexer.Tokenize(mText) do
  begin
    if mToken.Kind in [TPascalTokenKind.Identifier, TPascalTokenKind.Keyword] then
    begin
      Exit(mToken.IsKeyword('library'));
    end;
  end;
end;

/// <summary>Ausgabedateien einer Kombination: bei .dpk bpl und dcp, sonst die dll (ALibrary) bzw. exe (ohne Ordner
/// im Projekt neben der .dproj).</summary>
function FilesOf(const AInfo: TProjectInfo; ALibrary: Boolean): TArray<string>;
var
  mBase: string;
  mDir: string;
begin
  Result := nil;
  mBase := TProjectPaths.BaseName(AInfo.MainSource);
  if mBase = '' then
  begin
    Exit;
  end;
  if SameText(TProjectPaths.Extension(AInfo.MainSource), cExtensionPackage) then
  begin
    Result := [FileIn(TProjectPaths.OutputOf(AInfo, cBplOutput), mBase, cExtensionBpl),
      FileIn(TProjectPaths.OutputOf(AInfo, cDcpOutput), mBase, cExtensionDcp)];
    Exit;
  end;
  mDir := TProjectPaths.OutputOf(AInfo, cExeOutput);
  if mDir = '' then
  begin
    mDir := TProjectPaths.DirectoryOf(AInfo.FileName);
  end;
  if ALibrary then
  begin
    Result := [FileIn(mDir, mBase, cExtensionDll)];
  end
  else
  begin
    Result := [FileIn(mDir, mBase, cExtensionExe)];
  end;
end;

/// <summary>Alle Kombinationen der Datei; leer bei ungültigem XML.</summary>
function InfosOf(const AFileName, AText: string): TArray<TProjectInfo>;
begin
  Result := nil;
  try
    Result := TProjectOptions.ReadAll(AFileName, AText, False);
  except
    on EProjectError do
    begin
      Result := nil;
    end;
  end;
end;

function Combos(const AMembers: TArray<TGroupMember>; const AReadText: TGroupReadText): TArray<TCombo>;
var
  mMember: TGroupMember;
  mText: string;
  mInfos: TArray<TProjectInfo>;
  mInfo: TProjectInfo;
  mCombo: TCombo;
  mLibrary: Boolean;
begin
  Result := nil;
  for mMember in AMembers do
  begin
    if not AReadText(mMember.FileName, mText) then
    begin
      Continue;
    end;
    mInfos := InfosOf(mMember.FileName, mText);
    // Die Hauptdatei ist in allen Konfigurationen dieselbe.
    mLibrary := (Length(mInfos) > 0) and IsLibrary(mInfos[0].MainSource, AReadText);
    for mInfo in mInfos do
    begin
      mCombo.Info := mInfo;
      mCombo.DcuDir := TProjectPaths.DcuOutputOf(mInfo);
      mCombo.Files := FilesOf(mInfo, mLibrary);
      Result := Result + [mCombo];
    end;
  end;
end;

{ Unterschiede }

/// <summary>Wert der Option AName in Kleinschreibung; ohne Eintrag die Vorgabe des Compilers.</summary>
function SwitchValue(const AInfo: TProjectInfo; const AName: string): string;
begin
  Result := LowerCase(Trim(TProjectPaths.PropertyOf(AInfo, AName)));
  if Result <> '' then
  begin
    Exit;
  end;
  Result := cFalse;
  if IndexText(AName, cOnByDefault) >= 0 then
  begin
    Result := cTrue;
  end;
end;

function Without(const AList, AOther: TArray<string>): TArray<string>;
var
  mItem: string;
  mOther: string;
  mFound: Boolean;
begin
  Result := nil;
  for mItem in AList do
  begin
    mFound := False;
    for mOther in AOther do
    begin
      mFound := mFound or SameText(mItem, mOther);
    end;
    if not mFound then
    begin
      Result := Result + [mItem];
    end;
  end;
end;

function DefinesDifference(const A, B: TProjectInfo; out ADifference: TOutputDirDifference): Boolean;
begin
  ADifference := Default(TOutputDirDifference);
  ADifference.Kind := TOutputDirDifferenceKind.Defines;
  ADifference.OnlyA := Without(A.Defines, B.Defines);
  ADifference.OnlyB := Without(B.Defines, A.Defines);
  Result := (Length(ADifference.OnlyA) > 0) or (Length(ADifference.OnlyB) > 0);
end;

function Differences(const A, B: TProjectInfo): TArray<TOutputDirDifference>;
var
  mDifference: TOutputDirDifference;
  mName: string;
  mA: string;
  mB: string;
begin
  Result := nil;
  if DefinesDifference(A, B, mDifference) then
  begin
    Result := Result + [mDifference];
  end;
  if not SameText(A.Platform, B.Platform) then
  begin
    mDifference := Default(TOutputDirDifference);
    mDifference.Kind := TOutputDirDifferenceKind.Platform;
    mDifference.ValueA := A.Platform;
    mDifference.ValueB := B.Platform;
    Result := Result + [mDifference];
  end;
  for mName in cCodeSwitches do
  begin
    mA := SwitchValue(A, mName);
    mB := SwitchValue(B, mName);
    if mA <> mB then
    begin
      mDifference := Default(TOutputDirDifference);
      mDifference.Kind := TOutputDirDifferenceKind.Switch;
      mDifference.Name := mName;
      mDifference.ValueA := mA;
      mDifference.ValueB := mB;
      Result := Result + [mDifference];
    end;
  end;
end;

{ Befunde }

function SameProject(const A, B: TProjectInfo): Boolean;
begin
  Result := TProjectPaths.Same(A.FileName, B.FileName);
end;

function PairKey(const AKind: TOutputDirKind; const A, B: TProjectInfo; const ATarget: string): string;
var
  mFirst: string;
  mSecond: string;
begin
  mFirst := TProjectPaths.KeyOf(A.FileName);
  mSecond := TProjectPaths.KeyOf(B.FileName);
  if mFirst > mSecond then
  begin
    mFirst := TProjectPaths.KeyOf(B.FileName);
    mSecond := TProjectPaths.KeyOf(A.FileName);
  end;
  Result := IntToStr(Ord(AKind)) + '|' + mFirst + '|' + mSecond + '|' + TProjectPaths.KeyOf(ATarget);
end;

procedure AddDcuFindings(const ACombos: TArray<TCombo>; ASameConfig: Boolean; ASeen: TDictionary<string,
  Boolean>; var AFindings: TArray<TOutputDirFinding>);
var
  I: Integer;
  J: Integer;
  mFinding: TOutputDirFinding;
begin
  for I := 0 to High(ACombos) do
  begin
    for J := I + 1 to High(ACombos) do
    begin
      if (ACombos[I].DcuDir = '') or not TProjectPaths.Same(ACombos[I].DcuDir, ACombos[J].DcuDir) or
        (SameText(ACombos[I].Info.Config, ACombos[J].Info.Config) <> ASameConfig) then
      begin
        Continue;
      end;
      mFinding := Default(TOutputDirFinding);
      mFinding.Differences := Differences(ACombos[I].Info, ACombos[J].Info);
      if (Length(mFinding.Differences) = 0) or
        ASeen.ContainsKey(PairKey(TOutputDirKind.SharedDcu, ACombos[I].Info, ACombos[J].Info, ACombos[I].DcuDir)) then
      begin
        Continue;
      end;
      ASeen.Add(PairKey(TOutputDirKind.SharedDcu, ACombos[I].Info, ACombos[J].Info, ACombos[I].DcuDir), True);
      mFinding.Kind := TOutputDirKind.SharedDcu;
      mFinding.Target := TProjectPaths.Normalize(ACombos[I].DcuDir);
      mFinding.A := SideOf(ACombos[I].Info);
      mFinding.B := SideOf(ACombos[J].Info);
      AFindings := AFindings + [mFinding];
    end;
  end;
end;

procedure AddFileFindings(const ACombos: TArray<TCombo>; ASeen: TDictionary<string, Boolean>;
  var AFindings: TArray<TOutputDirFinding>);
var
  I: Integer;
  J: Integer;
  mFileA: string;
  mFileB: string;
  mFinding: TOutputDirFinding;
begin
  for I := 0 to High(ACombos) do
  begin
    for J := I + 1 to High(ACombos) do
    begin
      if SameProject(ACombos[I].Info, ACombos[J].Info) or
        not SameText(ACombos[I].Info.Config, ACombos[J].Info.Config) or
        not SameText(ACombos[I].Info.Platform, ACombos[J].Info.Platform) then
      begin
        Continue;
      end;
      for mFileA in ACombos[I].Files do
      begin
        for mFileB in ACombos[J].Files do
        begin
          if (mFileA = '') or not TProjectPaths.Same(mFileA, mFileB) or
            ASeen.ContainsKey(PairKey(TOutputDirKind.SharedFile, ACombos[I].Info, ACombos[J].Info, mFileA)) then
          begin
            Continue;
          end;
          ASeen.Add(PairKey(TOutputDirKind.SharedFile, ACombos[I].Info, ACombos[J].Info, mFileA), True);
          mFinding := Default(TOutputDirFinding);
          mFinding.Kind := TOutputDirKind.SharedFile;
          mFinding.Target := TProjectPaths.Normalize(mFileA);
          mFinding.A := SideOf(ACombos[I].Info);
          mFinding.B := SideOf(ACombos[J].Info);
          AFindings := AFindings + [mFinding];
        end;
      end;
    end;
  end;
end;

{ TOutputDirs }

class function TOutputDirs.Check(const AMembers: TArray<TGroupMember>; const AReadText: TGroupReadText):
  TArray<TOutputDirFinding>;
var
  mCombos: TArray<TCombo>;
  mSeen: TDictionary<string, Boolean>;
begin
  Result := nil;
  mCombos := Combos(AMembers, AReadText);
  mSeen := TDictionary<string, Boolean>.Create;
  try
    // Erst Kombinationen derselben Konfiguration: Sie sind der naheliegende Fall und stehen vorn in der Meldung.
    AddDcuFindings(mCombos, True, mSeen, Result);
    AddDcuFindings(mCombos, False, mSeen, Result);
    AddFileFindings(mCombos, mSeen, Result);
  finally
    mSeen.Free;
  end;
end;

end.
