/// <summary>Testhilfe: git und svn für Tests suchen, Tests ohne sie zählen und gemerkte Fundorte über einen Test
/// hinweg festhalten.</summary>
/// <remarks>TAtlasVcsTools merkt sich die Fundorte für den ganzen Prozess. Verwirft ein Test sie (Configure, Preset),
/// legt der nächste Test, der git oder svn sucht, sie neu an, und der Leckmonitor schreibt sie ihm zu (#4700).
/// Tests mit echtem git oder svn holen das Programm über TNeededVcsTools (#4340) und enden ohne Prüfung, wenn es fehlt.
/// Damit das auffällt, nennt das Testprogramm am Ende auf stderr die Testunits und die Zahl dieser Tests. Mit
/// ATLAS_TESTS_REQUIRE_GIT bzw. ATLAS_TESTS_REQUIRE_SVN (CI) scheitern sie stattdessen.</remarks>
unit Atlas.Tests.VcsTools;

interface

uses
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Tools;

type
  /// <summary>Fundorte zu Beginn eines Tests; Keep im Setup, Restore im TearDown.</summary>
  TKeptVcsTools = record
  private
    FFound: array[TAtlasVcsKind] of TAtlasVcsToolLocation;
  public
    /// <summary>Hält die Fundorte fest.</summary>
    procedure Keep;
    /// <summary>Nimmt eigene Pfade zurück, setzt die festgehaltenen Fundorte wieder ein und leert sich.</summary>
    procedure Restore;
  end;

  /// <summary>Tests einer Testunit, denen git oder svn fehlte.</summary>
  TMissingVcsTool = record
    Kind: TAtlasVcsKind;
    /// <summary>Name der Testunit.</summary>
    TestUnit: string;
    Count: Integer;
  end;

  /// <summary>Zählt Tests, denen git oder svn fehlte. Belegt beim Zählen keinen Speicher, wenn AUnit ein Literal ist:
  /// Der Leckmonitor schriebe ihn dem Test zu.</summary>
  TMissingVcsTools = record
  private
    FItems: array[0..99] of TMissingVcsTool;
    FCount: Integer;
  public
    /// <summary>Zählt einen Test aus AUnit, dem AKind fehlt. Mit ARequired Exception statt zu zählen.</summary>
    procedure Miss(AKind: TAtlasVcsKind; const AUnit: string; ARequired: Boolean);
    /// <summary>Je Werkzeug eine Zeile mit der Zahl der Tests und ihren Testunits; '' wenn nichts fehlte.</summary>
    function Summary: string;
  end;

  /// <summary>git und svn für Tests mit echten Arbeitskopien.</summary>
  TNeededVcsTools = class
  private
    class var FMissing: TMissingVcsTools;
    /// <summary>True, wenn die Umgebung AKind verlangt (ATLAS_TESTS_REQUIRE_…).</summary>
    class function IsRequired(AKind: TAtlasVcsKind): Boolean; static;
  public
    /// <summary>Pfad von git; '' wenn es fehlt: Der Test endet dann ohne Prüfung und zählt als ausgelassen. AUnit:
    /// Name der Testunit als Literal.</summary>
    class function Git(const AUnit: string): string; static;
    /// <summary>Wie Git für svn; '' auch ohne svnadmin.</summary>
    class function Svn(const AUnit: string): string; static;
    /// <summary>svnadmin neben ASvn; '' ohne ASvn oder ohne die Datei.</summary>
    class function SvnAdminOf(const ASvn: string): string; static;
    /// <summary>Nennt die ausgelassenen Tests auf stderr; ohne solche und ohne Konsole geschieht nichts.</summary>
    class procedure Report; static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils;

const
  /// <summary>Programmname je Art, zugleich Ende der Umgebungsvariablen.</summary>
  cVcsTool: array[TAtlasVcsKind] of string = ('', 'git', 'svn');

{ TMissingVcsTools }

procedure TMissingVcsTools.Miss(AKind: TAtlasVcsKind; const AUnit: string; ARequired: Boolean);
var
  mIndex: Integer;
begin
  if ARequired then
  begin
    raise Exception.CreateFmt('%s fehlt, die Umgebung (ATLAS_TESTS_REQUIRE_%s) verlangt es',
      [cVcsTool[AKind], UpperCase(cVcsTool[AKind])]);
  end;
  mIndex := 0;
  while (mIndex < FCount) and ((FItems[mIndex].Kind <> AKind) or (FItems[mIndex].TestUnit <> AUnit)) do
  begin
    Inc(mIndex);
  end;
  if mIndex > High(FItems) then
  begin
    raise Exception.Create('TMissingVcsTools: mehr Testunits als Plätze');
  end;
  if mIndex = FCount then
  begin
    FItems[mIndex].Kind := AKind;
    FItems[mIndex].TestUnit := AUnit;
    FItems[mIndex].Count := 0;
    Inc(FCount);
  end;
  Inc(FItems[mIndex].Count);
end;

function TMissingVcsTools.Summary: string;
var
  mKind: TAtlasVcsKind;
  mIndex, mSum: Integer;
  mUnits: string;
begin
  Result := '';
  for mKind := Low(TAtlasVcsKind) to High(TAtlasVcsKind) do
  begin
    mSum := 0;
    mUnits := '';
    for mIndex := 0 to FCount - 1 do
    begin
      if FItems[mIndex].Kind = mKind then
      begin
        Inc(mSum, FItems[mIndex].Count);
        mUnits := mUnits + Format('  %s: %d', [FItems[mIndex].TestUnit, FItems[mIndex].Count]) + sLineBreak;
      end;
    end;
    if mSum > 0 then
    begin
      Result := Result + Format('%d Test(s) ohne Prüfung, %s fehlt:', [mSum, cVcsTool[mKind]]) + sLineBreak + mUnits;
    end;
  end;
end;

{ TNeededVcsTools }

class function TNeededVcsTools.IsRequired(AKind: TAtlasVcsKind): Boolean;
begin
  // Mit Unit-Name: Winapi.Windows kennt GetEnvironmentVariable auch.
  Result := System.SysUtils.GetEnvironmentVariable('ATLAS_TESTS_REQUIRE_' + UpperCase(cVcsTool[AKind])) <> '';
end;

class function TNeededVcsTools.Git(const AUnit: string): string;
begin
  Result := TAtlasVcsTools.Find(TAtlasVcsKind.Git);
  if Result = '' then
  begin
    FMissing.Miss(TAtlasVcsKind.Git, AUnit, IsRequired(TAtlasVcsKind.Git));
  end;
end;

class function TNeededVcsTools.Svn(const AUnit: string): string;
begin
  Result := TAtlasVcsTools.Find(TAtlasVcsKind.Svn);
  if SvnAdminOf(Result) = '' then
  begin
    Result := '';
    FMissing.Miss(TAtlasVcsKind.Svn, AUnit, IsRequired(TAtlasVcsKind.Svn));
  end;
end;

class function TNeededVcsTools.SvnAdminOf(const ASvn: string): string;
begin
  Result := '';
  if ASvn <> '' then
  begin
    Result := TPath.Combine(ExtractFilePath(ASvn), 'svnadmin' + ExtractFileExt(ASvn));
    if not TFile.Exists(Result) then
    begin
      Result := '';
    end;
  end;
end;

class procedure TNeededVcsTools.Report;
var
  mText: string;
begin
  mText := FMissing.Summary;
  if IsConsole and (mText <> '') then
  begin
    Write(ErrOutput, mText);
  end;
end;

{ TKeptVcsTools }

procedure TKeptVcsTools.Keep;
var
  mKind: TAtlasVcsKind;
begin
  for mKind := Low(TAtlasVcsKind) to High(TAtlasVcsKind) do
  begin
    FFound[mKind] := TAtlasVcsTools.Where(mKind);
  end;
end;

procedure TKeptVcsTools.Restore;
var
  mKind: TAtlasVcsKind;
begin
  for mKind := Low(TAtlasVcsKind) to High(TAtlasVcsKind) do
  begin
    TAtlasVcsTools.Configure(mKind, '');
    TAtlasVcsTools.Remember(mKind, FFound[mKind]);
    FFound[mKind] := TAtlasVcsToolLocation.Empty;
  end;
end;

initialization

finalization
  TNeededVcsTools.Report;

end.
