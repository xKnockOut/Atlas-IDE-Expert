/// <summary>Branch-Namen ohne VCL, Open Tools API und Netz: Gültigkeit nach git check-ref-format und Basen eines neuen
/// Branchs.</summary>
/// <remarks>
/// Branch-Namen ohne VCL, Open Tools API und Netz (#1455):
/// Gültigkeit nach git check-ref-format und die
/// Basen eines neuen Branchs. Liegt in Base, weil „Branch anlegen“ (#1288,
/// Versionsverwaltung) beides braucht, auch ohne das Modul Tracker; „Beginnen“
/// (#765) im Tracker nutzt dieselben Regeln.
/// - Basen (#1286): issues.branchBase, sonst der Hauptbranch des Projekts
///   (vcs.projects bzw. Abschnitt vcs der .atlas), sonst geraten (Git main,
///   dann master; SVN trunk).</remarks>
unit Atlas.VersionControl.Repository.BranchNames;

interface

uses
  System.SysUtils;

type
  TAtlasVcsBranchNames = class
  public const
    cGitBase = 'main';
    /// <summary>Zweiter Versuch unter Git, wenn es main nicht gibt.</summary>
    cGitBaseFallback = 'master';
    cSvnBase = 'trunk';
    /// <summary>Höchstlänge eines Branch-Namens.</summary>
    cMaxLength = 100;
  public
    /// <summary>Name nach git check-ref-format: nicht leer, ohne Leer- und Steuerzeichen, ~ ^ : ? * [ \, "..",
    /// "@{", "//"; kein "/", "-" oder "." am Anfang, kein "/" oder "." am Ende, kein ".lock" am Ende eines Stücks.
    /// </summary>
    class function Valid(const AName: string): Boolean; static;
    /// <summary>Basen der Reihe nach: ABranchBase (issues.branchBase, ausdrücklich), sonst AMainBranch (Hauptbranch
    /// des Projekts, #1286), sonst geraten: ASvn trunk, Git main und master.</summary>
    class function Bases(ASvn: Boolean; const ABranchBase, AMainBranch: string): TArray<string>; static;
    /// <summary>Revisionen, unter denen der Stand des Integrationsbranches zu finden ist, der Reihe nach (#3855):
    /// unter Git je Basis (Bases) zuerst der Stand auf dem Server (origin/…), dann der lokale Branch; unter SVN nur
    /// '' (BASE), weil ein Branch dort ein anderer Pfad ist.</summary>
    class function MainRevisions(ASvn: Boolean; const AMainBranch: string): TArray<string>; static;
  end;

implementation

const
  /// <summary>Endung, die Git für Sperrdateien braucht; kein Teil eines Branchnamens darf so enden.</summary>
  cLockSuffix = '.lock';

{ TAtlasVcsBranchNames }

class function TAtlasVcsBranchNames.Valid(const AName: string): Boolean;
var
  mIndex: Integer;
  mPart: string;
begin
  Result := False;
  if (AName = '') or CharInSet(AName[1], ['/', '-', '.']) or CharInSet(AName[Length(AName)], ['/', '.']) then
  begin
    Exit;
  end;
  if (Pos('..', AName) > 0) or (Pos('@{', AName) > 0) or (Pos('//', AName) > 0) or (AName = '@') then
  begin
    Exit;
  end;
  for mIndex := 1 to Length(AName) do
    case AName[mIndex] of
      #0..' ', '~', '^', ':', '?', '*', '[', '\', #127:
        Exit;
    end;
  for mPart in AName.Split(['/']) do
  begin
    if (mPart = '') or (mPart[1] = '.') or mPart.EndsWith(cLockSuffix, True) then
    begin
      Exit;
    end;
  end;
  Result := True;
end;

class function TAtlasVcsBranchNames.Bases(ASvn: Boolean; const ABranchBase, AMainBranch: string): TArray<string>;
begin
  if Trim(ABranchBase) <> '' then
  begin
    Result := TArray<string>.Create(Trim(ABranchBase));
  end
  else if Trim(AMainBranch) <> '' then
  begin
    Result := TArray<string>.Create(Trim(AMainBranch));
  end
  else if ASvn then
  begin
    Result := TArray<string>.Create(cSvnBase);
  end
  else
  begin
    Result := TArray<string>.Create(cGitBase, cGitBaseFallback);
  end;
end;

class function TAtlasVcsBranchNames.MainRevisions(ASvn: Boolean; const AMainBranch: string): TArray<string>;
const
  cRemote = 'origin/';
var
  mBase: string;
begin
  if ASvn then
  begin
    Exit(TArray<string>.Create(''));
  end;
  Result := nil;
  for mBase in Bases(False, '', AMainBranch) do
  begin
    if mBase.StartsWith(cRemote) then
    begin
      Result := Result + TArray<string>.Create(mBase);
    end
    else
    begin
      Result := Result + TArray<string>.Create(cRemote + mBase, mBase);
    end;
  end;
end;

end.
