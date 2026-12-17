/// <summary>Wählt die neu zu bauenden Projekte einer Projektgruppe (#565) aus Fingerabdrücken und
/// Abhängigkeiten.</summary>
/// <remarks>
/// Betroffene Projekte einer Projektgruppe (#565), ohne Dateizugriff: Aus dem Stand je Projekt (Fingerabdruck aus
/// #569) und den Abhängigkeiten der Gruppe (requires, DCCReference auf .dcp, DCC_UsePackage, Abhängigkeiten der
/// .groupproj) wählt Select die Projekte, die neu zu bauen sind: die mit geänderten Units oder Optionen, die noch nie
/// gebaut wurden, und jedes Projekt, das ein betroffenes Package nutzt (über mehrere Stufen). Die Antwort steht in
/// Bau-Reihenfolge: Ein Package kommt vor den Projekten, die es nutzen; sonst gilt die Reihenfolge der
/// Gruppe.</remarks>
unit Atlas.Common.Projects.GroupAffected;

interface

uses
  System.SysUtils,
  Atlas.Common.Projects.GroupOrder;

type
{$SCOPEDENUMS ON}
  /// <summary>Was der Fingerabdruck über ein Projekt sagt.</summary>
  TAffectedState = (
    /// <summary>Seit dem letzten erfolgreichen Build nichts geändert.</summary>
    Unchanged,
    /// <summary>Units oder Include-Dateien geändert (samt ihrer Abhängigen im Projekt).</summary>
    UnitsChanged,
    /// <summary>Compiler, Defines, Suchpfade oder Schalter geändert.</summary>
    OptionsChanged,
    /// <summary>Noch kein gespeicherter Stand.</summary>
    NeverBuilt,
    /// <summary>Der Index ist noch nicht fertig; das Projekt wird nicht bewertet.</summary>
    Pending);

  TAffectedReason = (UnitsChanged, OptionsChanged, NeverBuilt, DependsOn);
{$SCOPEDENUMS OFF}

  TAffectedInput = record
    Member: TGroupMember;
    State: TAffectedState;
    /// <summary>Bei UnitsChanged die geänderten Units.</summary>
    Units: TArray<string>;
  end;

  TAffectedProject = record
    /// <summary>Absoluter Pfad der .dproj.</summary>
    FileName: string;
    Include: string;
    /// <summary>Dateiname ohne Endung.</summary>
    Name: string;
    Reason: TAffectedReason;
    /// <summary>UnitsChanged: die Units; DependsOn: Name des betroffenen Packages; sonst ''.</summary>
    Detail: string;
  end;

  TGroupAffected = class
  public
    /// <summary>Betroffene Projekte in Bau-Reihenfolge; leer, wenn nichts zu tun ist.</summary>
    class function Select(const AInputs: TArray<TAffectedInput>): TArray<TAffectedProject>; static;
    /// <summary>Projekte, die der Index noch nicht bewerten konnte.</summary>
    class function PendingNames(const AInputs: TArray<TAffectedInput>): TArray<string>; static;
  end;

implementation

uses
  Atlas.Common.Projects.Paths;

const
  cMaxUnits = 3;
  cUnitSeparator = ', ';
  cMoreUnits = ', ...';

function NameOf(const AMember: TGroupMember): string;
begin
  Result := TProjectPaths.BaseName(AMember.FileName);
end;

function Listed(const AList: TArray<string>; const AValue: string): Boolean;
var
  mItem: string;
begin
  Result := False;
  for mItem in AList do
  begin
    if SameText(mItem, AValue) then
    begin
      Result := True;
    end;
  end;
end;

/// <summary>AUser braucht das Package von APackage (genutzt oder als Abhängigkeit eingetragen).</summary>
function NeedsPackage(const AUser, APackage: TGroupMember): Boolean;
var
  mDependency: string;
begin
  Result := not SameText(TProjectPaths.Normalize(AUser.FileName), TProjectPaths.Normalize(APackage.FileName));
  if Result then
  begin
    Result := (APackage.PackageName <> '') and Listed(AUser.UsedPackages, APackage.PackageName);
    for mDependency in AUser.Dependencies do
    begin
      Result := Result or SameText(TProjectPaths.Normalize(mDependency), TProjectPaths.Normalize(APackage.FileName));
    end;
  end;
end;

function UnitsText(const AUnits: TArray<string>): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to High(AUnits) do
  begin
    if mIndex >= cMaxUnits then
    begin
      Result := Result + cMoreUnits;
      Break;
    end;
    if Result <> '' then
    begin
      Result := Result + cUnitSeparator;
    end;
    Result := Result + AUnits[mIndex];
  end;
end;

function PackageLabel(const AMember: TGroupMember): string;
begin
  Result := AMember.PackageName;
  if Result = '' then
  begin
    Result := NameOf(AMember);
  end;
end;

/// <summary>Das eigene Projekt ist wegen seines Standes betroffen.</summary>
function DirectReason(const AInput: TAffectedInput; out AReason: TAffectedReason; out ADetail: string): Boolean;
begin
  Result := True;
  ADetail := '';
  case AInput.State of
    TAffectedState.UnitsChanged:
      begin
        AReason := TAffectedReason.UnitsChanged;
        ADetail := UnitsText(AInput.Units);
      end;
    TAffectedState.OptionsChanged:
      AReason := TAffectedReason.OptionsChanged;
    TAffectedState.NeverBuilt:
      AReason := TAffectedReason.NeverBuilt;
  else
    AReason := TAffectedReason.NeverBuilt;
    Result := False;
  end;
end;

type
  TAffectedTable = array of TAffectedProject;

  TSelection = class
  private
    FInputs: TArray<TAffectedInput>;
    FAffected: TArray<Boolean>;
    FResult: TAffectedTable;
    FReasons: TAffectedTable;
    FVisited: TArray<Boolean>;
    procedure Spread;
    function Pull(AUser: Integer): Boolean;
    procedure Visit(AIndex: Integer);
  public
    constructor Create(const AInputs: TArray<TAffectedInput>);
    function Run: TAffectedTable;
  end;

constructor TSelection.Create(const AInputs: TArray<TAffectedInput>);
var
  mIndex: Integer;
  mReason: TAffectedReason;
  mDetail: string;
begin
  inherited Create;
  FInputs := AInputs;
  SetLength(FAffected, Length(AInputs));
  SetLength(FVisited, Length(AInputs));
  SetLength(FReasons, Length(AInputs));
  for mIndex := 0 to High(AInputs) do
  begin
    FReasons[mIndex].FileName := AInputs[mIndex].Member.FileName;
    FReasons[mIndex].Include := AInputs[mIndex].Member.Include;
    FReasons[mIndex].Name := NameOf(AInputs[mIndex].Member);
    FAffected[mIndex] := DirectReason(AInputs[mIndex], mReason, mDetail);
    FReasons[mIndex].Reason := mReason;
    FReasons[mIndex].Detail := mDetail;
  end;
end;

/// <summary>Macht AUser betroffen, wenn es ein betroffenes Package nutzt; True bei einer Änderung.</summary>
function TSelection.Pull(AUser: Integer): Boolean;
var
  mPackage: Integer;
begin
  Result := False;
  for mPackage := 0 to High(FInputs) do
  begin
    if FAffected[mPackage] and NeedsPackage(FInputs[AUser].Member, FInputs[mPackage].Member) then
    begin
      FAffected[AUser] := True;
      FReasons[AUser].Reason := TAffectedReason.DependsOn;
      FReasons[AUser].Detail := PackageLabel(FInputs[mPackage].Member);
      Result := True;
      Break;
    end;
  end;
end;

procedure TSelection.Spread;
var
  mChanged: Boolean;
  mIndex: Integer;
begin
  mChanged := True;
  while mChanged do
  begin
    mChanged := False;
    for mIndex := 0 to High(FInputs) do
    begin
      if (not FAffected[mIndex]) and (FInputs[mIndex].State <> TAffectedState.Pending) and Pull(mIndex) then
      begin
        mChanged := True;
      end;
    end;
  end;
end;

/// <summary>Zuerst die Packages, die AIndex nutzt, dann AIndex selbst (Zyklen enden am Besuchsvermerk).</summary>
procedure TSelection.Visit(AIndex: Integer);
var
  mPackage: Integer;
begin
  if FVisited[AIndex] then
  begin
    Exit;
  end;
  FVisited[AIndex] := True;
  for mPackage := 0 to High(FInputs) do
  begin
    if NeedsPackage(FInputs[AIndex].Member, FInputs[mPackage].Member) then
    begin
      Visit(mPackage);
    end;
  end;
  if FAffected[AIndex] then
  begin
    FResult := FResult + [FReasons[AIndex]];
  end;
end;

function TSelection.Run: TAffectedTable;
var
  mIndex: Integer;
begin
  Spread;
  FResult := nil;
  for mIndex := 0 to High(FInputs) do
  begin
    Visit(mIndex);
  end;
  Result := FResult;
end;

{ TGroupAffected }

class function TGroupAffected.Select(const AInputs: TArray<TAffectedInput>): TArray<TAffectedProject>;
var
  mSelection: TSelection;
  mTable: TAffectedTable;
  mIndex: Integer;
begin
  mSelection := TSelection.Create(AInputs);
  try
    mTable := mSelection.Run;
  finally
    mSelection.Free;
  end;
  SetLength(Result, Length(mTable));
  for mIndex := 0 to High(mTable) do
  begin
    Result[mIndex] := mTable[mIndex];
  end;
end;

class function TGroupAffected.PendingNames(const AInputs: TArray<TAffectedInput>): TArray<string>;
var
  mInput: TAffectedInput;
begin
  Result := nil;
  for mInput in AInputs do
  begin
    if mInput.State = TAffectedState.Pending then
    begin
      Result := Result + [NameOf(mInput.Member)];
    end;
  end;
end;

end.
