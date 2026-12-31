/// <summary>Liest die detaillierte Map-Datei, um die tatsächlich gelinkten Units mit der Stückliste abzugleichen
/// (#3613).</summary>
/// <remarks>
/// Map-Datei und Stückliste (#3613): Welche Units hat der Linker tatsächlich eingebunden? Gelesen wird die
/// detaillierte Map-Datei (DCC_MapFile=3): die Segmentliste ("… M=System.SysUtils …") und die Zeilennummern
/// ("Line numbers for System.SysUtils(System.SysUtils.pas) segment .text"). Eine Map-Datei gilt nur, wenn sie jünger
/// ist als die letzte Änderung der Quellen; eine ältere Map beschreibt einen anderen Stand und gleicht nichts
/// ab.</remarks>
unit Atlas.Common.Sbom.Internals.MapUnits;

interface

uses
  System.SysUtils,
  Atlas.Common.Sbom.Contract;

type
  TSbomMapUnits = class
  public
    /// <summary>Unit-Name aus einer Zeile der Map; '' bei Zeilen ohne Unit.</summary>
    class function NameOfLine(const ALine: string): string; static;
    /// <summary>Alle Units der Map-Datei AFileName (ohne Doppelte, in Reihenfolge des Auftretens); False, wenn sie
    /// sich nicht lesen lässt.</summary>
    class function Read(const AFiles: ISbomFiles; const AFileName: string; out ANames: TArray<string>): Boolean;
      static;
    /// <summary>Map-Datei zum Programm: AMapFile, wenn angegeben, sonst &lt;Name&gt;.map neben der exe bzw. im
    /// Ausgabeordner; '' ohne.</summary>
    class function Find(const AFiles: ISbomFiles; const AMapFile, AOutputFolder, AProgramName: string): string;
      static;
    /// <summary>Gleicht AUnits mit AMapNames ab: Units in beiden sind Linked, Units nur im Index NotLinked, Units
    /// nur in der Map kommen als MapOnly dazu (nach Installationsgruppe, sonst Unknown).</summary>
    class procedure Reconcile(var AUnits: TArray<TSbomUnit>; const AMapNames: TArray<string>); static;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Common.Projects.Paths,
  Atlas.Common.Sbom.Internals.Groups,
  System.Generics.Collections;

const
  cModuleMarker = ' M=';
  cLinesMarker = 'Line numbers for ';
  cSkippedExtensions: array[0..6] of string = ('.res', '.obj', '.o', '.lib', '.dcp', '.bpl', '.rsm');

function IsModuleFile(const AName: string): Boolean;
var
  mExtension: string;
begin
  Result := (Pos('\', AName) > 0) or (Pos('/', AName) > 0);
  for mExtension in cSkippedExtensions do
  begin
    Result := Result or EndsText(mExtension, AName);
  end;
end;

{ TSbomMapUnits }

class function TSbomMapUnits.NameOfLine(const ALine: string): string;
var
  mStart, mStop: Integer;
begin
  Result := '';
  if StartsText(cLinesMarker, ALine) then
  begin
    mStart := Length(cLinesMarker) + 1;
    mStop := PosEx('(', ALine, mStart);
    if mStop > mStart then
    begin
      Result := Trim(Copy(ALine, mStart, mStop - mStart));
    end;
  end
  else
  begin
    mStart := Pos(cModuleMarker, ALine);
    if (mStart > 0) and (Pos('C=', ALine) > 0) then
    begin
      Inc(mStart, Length(cModuleMarker));
      mStop := PosEx(' ', ALine, mStart);
      if mStop = 0 then
      begin
        mStop := Length(ALine) + 1;
      end;
      Result := Trim(Copy(ALine, mStart, mStop - mStart));
    end;
  end;
  if IsModuleFile(Result) then
  begin
    Result := '';
  end;
end;

class function TSbomMapUnits.Read(const AFiles: ISbomFiles; const AFileName: string;
  out ANames: TArray<string>): Boolean;
var
  mSeen: TDictionary<string, Boolean>;
  mNames: TList<string>;
begin
  mSeen := TDictionary<string, Boolean>.Create;
  mNames := TList<string>.Create;
  try
    Result := AFiles.ReadLines(AFileName,
      function(const ALine: string): Boolean
      var
        mName: string;
      begin
        mName := NameOfLine(ALine);
        if (mName <> '') and not mSeen.ContainsKey(LowerCase(mName)) then
        begin
          mSeen.Add(LowerCase(mName), True);
          mNames.Add(mName);
        end;
        Result := True;
      end);
    ANames := mNames.ToArray;
  finally
    mNames.Free;
    mSeen.Free;
  end;
end;

class function TSbomMapUnits.Find(const AFiles: ISbomFiles; const AMapFile, AOutputFolder,
  AProgramName: string): string;
begin
  Result := '';
  if AMapFile <> '' then
  begin
    Exit(AMapFile);
  end;
  if (AOutputFolder <> '') and (AProgramName <> '') then
  begin
    Result := TProjectPaths.Combine(AOutputFolder, AProgramName + '.map');
    if not AFiles.FileExists(Result) then
    begin
      Result := '';
    end;
  end;
end;

class procedure TSbomMapUnits.Reconcile(var AUnits: TArray<TSbomUnit>; const AMapNames: TArray<string>);
var
  mInMap: TDictionary<string, string>;
  mKnown: TDictionary<string, Boolean>;
  mName: string;
  mIndex: Integer;
  mUnit: TSbomUnit;
begin
  mInMap := TDictionary<string, string>.Create;
  mKnown := TDictionary<string, Boolean>.Create;
  try
    for mName in AMapNames do
    begin
      mInMap.AddOrSetValue(LowerCase(mName), mName);
    end;
    for mIndex := 0 to High(AUnits) do
    begin
      mKnown.AddOrSetValue(LowerCase(AUnits[mIndex].Name), True);
      if mInMap.ContainsKey(LowerCase(AUnits[mIndex].Name)) then
      begin
        AUnits[mIndex].Link := TSbomUnitLink.Linked;
      end
      else
      begin
        AUnits[mIndex].Link := TSbomUnitLink.NotLinked;
      end;
    end;
    for mName in AMapNames do
    begin
      if mKnown.ContainsKey(LowerCase(mName)) then
      begin
        Continue;
      end;
      mUnit := Default(TSbomUnit);
      mUnit.Name := mName;
      mUnit.Link := TSbomUnitLink.MapOnly;
      mUnit.Origin := TSbomUnitOrigin.Unknown;
      // Die Gruppe ist der Name der Komponente: ohne sie entstand eine Embarcadero-Zeile ohne Namen.
      mUnit.Group := TSbomGroups.OfUnit(mName);
      if mUnit.Group <> '' then
      begin
        mUnit.Origin := TSbomUnitOrigin.Installation;
      end;
      AUnits := AUnits + [mUnit];
    end;
  finally
    mKnown.Free;
    mInMap.Free;
  end;
end;

end.
