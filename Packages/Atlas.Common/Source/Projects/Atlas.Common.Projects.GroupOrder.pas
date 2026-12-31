/// <summary>Prüft die Kompilierreihenfolge einer Projektgruppe (#557): Packages vor den Projekten, die sie
/// nutzen.</summary>
/// <remarks>
/// Kompilierreihenfolge einer Projektgruppe (#557), ohne VCL und Open Tools API: Ein Package muss vor den Projekten
/// gebaut werden, die es nutzen (requires in der .dpk, DCCReference auf die .dcp, Laufzeit-Package in
/// DCC_UsePackage). Das gilt als erfüllt, wenn das Projekt das Package als Abhängigkeit in der .groupproj
/// eingetragen hat (die IDE baut dann zuerst das Package) oder das Package in der Gruppe vor ihm steht. Sonst
/// meldet die Prüfung die falsche Reihenfolge samt Korrektur (Abhängigkeit eintragen). Zyklen zwischen Projekten
/// nennen ihren Weg.
/// - Lesen: TGroupOrder.Read liest die Mitglieder samt Abhängigkeiten aus dem Text der .groupproj.
/// - Laden: TGroupOrder.Load ergänzt je Mitglied Package-Name und genutzte Packages aus .dproj und .dpk.
/// - Prüfen: Check ohne Dateizugriff, auf den Mitgliedern.
/// - Korrigieren: AddDependency ändert nur den Text der .groupproj (alles Übrige bleibt).</remarks>
unit Atlas.Common.Projects.GroupOrder;

interface

uses
  System.SysUtils;

type
{$SCOPEDENUMS ON}
  TGroupOrderKind = (WrongOrder, Cycle);
{$SCOPEDENUMS OFF}

  /// <summary>Ein Projekt der Gruppe in der Reihenfolge der .groupproj.</summary>
  TGroupMember = record
    /// <summary>Absoluter Pfad der .dproj.</summary>
    FileName: string;
    /// <summary>Eintrag Include wie in der .groupproj (für die Korrektur).</summary>
    Include: string;
    /// <summary>Name des Packages (package Name;); '' bei Anwendungen.</summary>
    PackageName: string;
    /// <summary>Eingetragene Abhängigkeiten (absolute Pfade der .dproj).</summary>
    Dependencies: TArray<string>;
    /// <summary>Namen der genutzten Packages: requires, DCCReference auf .dcp, DCC_UsePackage.</summary>
    UsedPackages: TArray<string>;
  end;

  TGroupOrderFinding = record
    Kind: TGroupOrderKind;
    /// <summary>WrongOrder: das nutzende Projekt und das Package, das vor ihm gebaut werden muss (.dproj).</summary>
    Project: string;
    Package: string;
    /// <summary>Cycle: die Projekte des Zyklus in Reihenfolge; das erste steht am Ende noch einmal.</summary>
    Cycle: TArray<string>;
  end;

  TGroupReadText = reference to function(const AFileName: string; out AText: string): Boolean;

  TGroupOrder = class
  public
    /// <summary>Mitglieder aus AText der .groupproj AGroupFile in Dateireihenfolge, mit Abhängigkeiten; mit AWithCpp
    /// auch C++-Projekte (.cbproj). EProjectError bei ungültigem XML.</summary>
    class function Read(const AGroupFile, AText: string; AWithCpp: Boolean = False): TArray<TGroupMember>; static;
    /// <summary>Wie Read; ergänzt je Mitglied PackageName und UsedPackages aus den Projektdateien (AReadText;
    /// nicht lesbare Dateien bleiben ohne).</summary>
    class function Load(const AGroupFile: string; const AReadText: TGroupReadText; AWithCpp: Boolean = False):
      TArray<TGroupMember>; static;
    /// <summary>Verstöße gegen die Kompilierreihenfolge, dann Zyklen; leer bei einer korrekten Gruppe.</summary>
    class function Check(const AMembers: TArray<TGroupMember>): TArray<TGroupOrderFinding>; static;
    /// <summary>Projektdateien von AMembers so, dass jedes Projekt nach denen der Gruppe steht, die es braucht; sonst
    /// in der Reihenfolge der Gruppe. Ein Zyklus endet beim schon besuchten Projekt.</summary>
    class function BuildOrder(const AMembers: TArray<TGroupMember>): TArray<string>; static;
    /// <summary>Projektdateien der Gruppe, die AProject unmittelbar braucht (eingetragene Abhängigkeit oder genutztes
    /// Package); leer bei einem Projekt außerhalb der Gruppe.</summary>
    class function NeededProjects(const AMembers: TArray<TGroupMember>; const AProject: string): TArray<string>;
      static;
    /// <summary>Trägt in AText der .groupproj ADependency (Include-Eintrag) als Abhängigkeit von AProject (Include
    /// -Eintrag) ein; False (AText unverändert), wenn AProject fehlt oder die Abhängigkeit schon steht.</summary>
    class function AddDependency(var AText: string; const AProject, ADependency: string): Boolean; static;
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.GroupReader,
  Atlas.Common.Projects.Internals.Xml,
  Atlas.Common.Projects.Options,
  Atlas.Common.Projects.PackageReader,
  Atlas.Common.Projects.Paths;

const
  cProjectsOpen = '<Projects';
  cProjectsClose = '</Projects>';
  cIncludeAttr = 'Include="';
  cDependenciesEmpty = '<Dependencies/>';
  cUsePackage = 'DCC_UsePackage';

{ Lesen }

class function TGroupOrder.Read(const AGroupFile, AText: string; AWithCpp: Boolean): TArray<TGroupMember>;
var
  mItem: TGroupProjMember;
  mMember: TGroupMember;
begin
  Result := nil;
  for mItem in TGroupProjReader.ReadMembers(AGroupFile, AText, AWithCpp) do
  begin
    mMember := Default(TGroupMember);
    mMember.Include := mItem.Include;
    mMember.FileName := mItem.FileName;
    mMember.Dependencies := mItem.Dependencies;
    Result := Result + [mMember];
  end;
end;

{ Laden }

/// <summary>Namen der Packages, die AInfo über DCCReference und DCC_UsePackage nutzt.</summary>
function ReferencedPackages(const AInfo: TProjectInfo): TArray<string>;
var
  mUnit: TProjectUnit;
  mName: string;
begin
  Result := nil;
  for mUnit in AInfo.PackageReferences do
  begin
    Result := Result + [mUnit.Name];
  end;
  for mName in TProjectPaths.SplitList(TProjectPaths.PropertyOf(AInfo, cUsePackage)) do
  begin
    Result := Result + [Trim(mName)];
  end;
end;

procedure LoadMember(var AMember: TGroupMember; const AReadText: TGroupReadText);
var
  mText: string;
  mInfos: TArray<TProjectInfo>;
  mSource: TPackageSource;
  mEntry: TPackageEntry;
begin
  if not AReadText(AMember.FileName, mText) then
  begin
    Exit;
  end;
  mInfos := TProjectOptions.ReadAll(AMember.FileName, mText, False);
  if Length(mInfos) = 0 then
  begin
    Exit;
  end;
  AMember.UsedPackages := ReferencedPackages(mInfos[0]);
  if (mInfos[0].MainSource = '') or not AReadText(mInfos[0].MainSource, mText) then
  begin
    Exit;
  end;
  mSource := TPackageReader.Read(mText);
  if mSource.IsPackage then
  begin
    AMember.PackageName := mSource.Name;
    for mEntry in mSource.Requires do
    begin
      AMember.UsedPackages := AMember.UsedPackages + [mEntry.Name];
    end;
  end;
end;

class function TGroupOrder.Load(const AGroupFile: string; const AReadText: TGroupReadText; AWithCpp: Boolean):
  TArray<TGroupMember>;
var
  mText: string;
  mIndex: Integer;
begin
  Result := nil;
  if not AReadText(AGroupFile, mText) then
  begin
    Exit;
  end;
  Result := Read(AGroupFile, mText, AWithCpp);
  for mIndex := 0 to High(Result) do
  begin
    try
      LoadMember(Result[mIndex], AReadText);
    except
      on EProjectError do
      begin
        // Eine unlesbare Projektdatei bleibt ohne Angaben; die übrigen werden trotzdem geprüft.
        Result[mIndex].UsedPackages := nil;
      end;
    end;
  end;
end;

{ Prüfen }

function IndexOfFile(const AMembers: TArray<TGroupMember>; const AFileName: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(AMembers) do
  begin
    if TProjectPaths.Same(AMembers[mIndex].FileName, AFileName) then
    begin
      Exit(mIndex);
    end;
  end;
end;

function IndexOfPackage(const AMembers: TArray<TGroupMember>; const AName: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(AMembers) do
  begin
    if (AMembers[mIndex].PackageName <> '') and SameText(AMembers[mIndex].PackageName, AName) then
    begin
      Exit(mIndex);
    end;
  end;
end;

function Declares(const AMember: TGroupMember; const AFileName: string): Boolean;
var
  mDependency: string;
begin
  Result := False;
  for mDependency in AMember.Dependencies do
  begin
    if TProjectPaths.Same(mDependency, AFileName) then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>Kanten des Zyklus-Graphen: eingetragene Abhängigkeiten und genutzte Packages der Gruppe.</summary>
function Successors(const AMembers: TArray<TGroupMember>; AIndex: Integer): TArray<Integer>;
var
  mDependency, mName: string;
  mTarget: Integer;
begin
  Result := nil;
  for mDependency in AMembers[AIndex].Dependencies do
  begin
    mTarget := IndexOfFile(AMembers, mDependency);
    if mTarget >= 0 then
    begin
      Result := Result + [mTarget];
    end;
  end;
  for mName in AMembers[AIndex].UsedPackages do
  begin
    mTarget := IndexOfPackage(AMembers, mName);
    if (mTarget >= 0) and (mTarget <> AIndex) then
    begin
      Result := Result + [mTarget];
    end;
  end;
end;

function WrongOrders(const AMembers: TArray<TGroupMember>): TArray<TGroupOrderFinding>;
var
  mIndex, mTarget: Integer;
  mName: string;
  mFinding: TGroupOrderFinding;
begin
  Result := nil;
  for mIndex := 0 to High(AMembers) do
  begin
    for mName in AMembers[mIndex].UsedPackages do
    begin
      mTarget := IndexOfPackage(AMembers, mName);
      if (mTarget > mIndex) and not Declares(AMembers[mIndex], AMembers[mTarget].FileName) then
      begin
        mFinding := Default(TGroupOrderFinding);
        mFinding.Kind := TGroupOrderKind.WrongOrder;
        mFinding.Project := AMembers[mIndex].FileName;
        mFinding.Package := AMembers[mTarget].FileName;
        Result := Result + [mFinding];
      end;
    end;
  end;
end;

type
  TCycleSearch = class
  private
    FMembers: TArray<TGroupMember>;
    /// <summary>0 = unbesucht, 1 = auf dem Weg, 2 = erledigt.</summary>
    FState: TArray<Integer>;
    FPath: TList<Integer>;
    FFound: TList<TGroupOrderFinding>;
    procedure Visit(AIndex: Integer);
    procedure AddCycle(AStart: Integer);
  public
    constructor Create(const AMembers: TArray<TGroupMember>);
    destructor Destroy; override;
    function Run: TArray<TGroupOrderFinding>;
  end;

constructor TCycleSearch.Create(const AMembers: TArray<TGroupMember>);
begin
  inherited Create;
  FMembers := AMembers;
  SetLength(FState, Length(AMembers));
  FPath := TList<Integer>.Create;
  FFound := TList<TGroupOrderFinding>.Create;
end;

destructor TCycleSearch.Destroy;
begin
  FFound.Free;
  FPath.Free;
  inherited Destroy;
end;

procedure TCycleSearch.AddCycle(AStart: Integer);
var
  mFinding: TGroupOrderFinding;
  mIndex: Integer;
begin
  mFinding := Default(TGroupOrderFinding);
  mFinding.Kind := TGroupOrderKind.Cycle;
  for mIndex := FPath.IndexOf(AStart) to FPath.Count - 1 do
  begin
    mFinding.Cycle := mFinding.Cycle + [FMembers[FPath[mIndex]].FileName];
  end;
  mFinding.Cycle := mFinding.Cycle + [FMembers[AStart].FileName];
  FFound.Add(mFinding);
end;

procedure TCycleSearch.Visit(AIndex: Integer);
var
  mTarget: Integer;
begin
  FState[AIndex] := 1;
  FPath.Add(AIndex);
  for mTarget in Successors(FMembers, AIndex) do
  begin
    if FState[mTarget] = 1 then
    begin
      AddCycle(mTarget);
    end
    else if FState[mTarget] = 0 then
    begin
      Visit(mTarget);
    end;
  end;
  FPath.Delete(FPath.Count - 1);
  FState[AIndex] := 2;
end;

function TCycleSearch.Run: TArray<TGroupOrderFinding>;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FMembers) do
  begin
    if FState[mIndex] = 0 then
    begin
      Visit(mIndex);
    end;
  end;
  Result := FFound.ToArray;
end;

class function TGroupOrder.Check(const AMembers: TArray<TGroupMember>): TArray<TGroupOrderFinding>;
var
  mSearch: TCycleSearch;
begin
  Result := WrongOrders(AMembers);
  mSearch := TCycleSearch.Create(AMembers);
  try
    Result := Result + mSearch.Run;
  finally
    mSearch.Free;
  end;
end;

{ Bauen }

type
  /// <summary>Tiefensuche über die Gruppe: erst, was ein Projekt braucht, dann das Projekt selbst.</summary>
  TBuildOrderSearch = record
    /// <summary>Projekte der Gruppe.</summary>
    Members: TArray<TGroupMember>;
    /// <summary>Schon besuchte Projekte (gleiche Stelle wie in Members).</summary>
    Visited: TArray<Boolean>;
    /// <summary>Projektdateien in Bau-Reihenfolge.</summary>
    Order: TArray<string>;
    /// <summary>Hängt das Projekt AIndex hinter alles, was es braucht.</summary>
    procedure Visit(AIndex: Integer);
  end;

procedure TBuildOrderSearch.Visit(AIndex: Integer);
var
  mTarget: Integer;
begin
  if Visited[AIndex] then
  begin
    Exit;
  end;
  Visited[AIndex] := True;
  for mTarget in Successors(Members, AIndex) do
  begin
    Visit(mTarget);
  end;
  Order := Order + [Members[AIndex].FileName];
end;

class function TGroupOrder.BuildOrder(const AMembers: TArray<TGroupMember>): TArray<string>;
var
  mSearch: TBuildOrderSearch;
  mIndex: Integer;
begin
  mSearch := Default(TBuildOrderSearch);
  mSearch.Members := AMembers;
  SetLength(mSearch.Visited, Length(AMembers));
  for mIndex := 0 to High(AMembers) do
  begin
    mSearch.Visit(mIndex);
  end;
  Result := mSearch.Order;
end;

class function TGroupOrder.NeededProjects(const AMembers: TArray<TGroupMember>;
  const AProject: string): TArray<string>;
var
  mAt, mTarget: Integer;
begin
  Result := nil;
  mAt := IndexOfFile(AMembers, AProject);
  if mAt < 0 then
  begin
    Exit;
  end;
  for mTarget in Successors(AMembers, mAt) do
  begin
    if mTarget <> mAt then
    begin
      Result := Result + [AMembers[mTarget].FileName];
    end;
  end;
end;

{ Korrigieren }

/// <summary>Stelle des Blocks &lt;Projects Include="AInclude" …&gt; in AText: Anfang und Ende hinter dem
/// schließenden Tag; False, wenn es ihn nicht gibt.</summary>
function FindBlock(const AText, AInclude: string; out AStart, AEnd: Integer): Boolean;
var
  mPos, mQuote: Integer;
  mValue: string;
begin
  Result := False;
  mPos := Pos(cProjectsOpen, AText);
  while mPos > 0 do
  begin
    mQuote := Pos(cIncludeAttr, AText, mPos);
    AEnd := Pos(cProjectsClose, AText, mPos);
    if (mQuote = 0) or (AEnd = 0) then
    begin
      Exit;
    end;
    mValue := Copy(AText, mQuote + Length(cIncludeAttr), Pos('"', AText, mQuote + Length(cIncludeAttr)) -
      mQuote - Length(cIncludeAttr));
    if TProjectPaths.Same(TXmlValues.Unescape(mValue), AInclude) then
    begin
      AStart := mPos;
      AEnd := AEnd + Length(cProjectsClose);
      Exit(True);
    end;
    mPos := Pos(cProjectsOpen, AText, AEnd + Length(cProjectsClose));
  end;
end;

/// <summary>Nennt die Liste AList (Text aus der .groupproj) das Projekt ADependency als ganzen Eintrag?</summary>
function HasDependency(const AList, ADependency: string): Boolean;
var
  mEntry: string;
begin
  for mEntry in TProjectPaths.SplitList(TXmlValues.Unescape(AList)) do
  begin
    if TProjectPaths.Same(Trim(mEntry), ADependency) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Block mit der Abhängigkeit ADependency ergänzt; '' wenn sie schon darin steht.</summary>
function WithDependency(const ABlock, ADependency: string): string;
var
  mOpen, mClose: Integer;
  mList, mEntry: string;
begin
  Result := '';
  mEntry := TXmlValues.Escape(ADependency);
  if Pos(cDependenciesEmpty, ABlock) > 0 then
  begin
    Result := StringReplace(ABlock, cDependenciesEmpty, '<Dependencies>' + mEntry + '</Dependencies>', []);
    Exit;
  end;
  mOpen := Pos('<Dependencies>', ABlock);
  mClose := Pos('</Dependencies>', ABlock);
  if (mOpen > 0) and (mClose > mOpen) then
  begin
    mList := Copy(ABlock, mOpen + Length('<Dependencies>'), mClose - mOpen - Length('<Dependencies>'));
    if not HasDependency(mList, ADependency) then
    begin
      Result := Copy(ABlock, 1, mClose - 1) + ';' + mEntry + Copy(ABlock, mClose, MaxInt);
    end;
    Exit;
  end;
  mClose := Pos(cProjectsClose, ABlock);
  Result := Copy(ABlock, 1, mClose - 1) + '<Dependencies>' + mEntry + '</Dependencies>' +
    Copy(ABlock, mClose, MaxInt);
end;

class function TGroupOrder.AddDependency(var AText: string; const AProject, ADependency: string): Boolean;
var
  mStart, mEnd: Integer;
  mBlock: string;
begin
  Result := False;
  if not FindBlock(AText, AProject, mStart, mEnd) then
  begin
    Exit;
  end;
  mBlock := WithDependency(Copy(AText, mStart, mEnd - mStart), ADependency);
  if mBlock <> '' then
  begin
    AText := Copy(AText, 1, mStart - 1) + mBlock + Copy(AText, mEnd, MaxInt);
    Result := True;
  end;
end;

end.
